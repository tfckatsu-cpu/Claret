-- Actual display input handlers with fake MAUI geometry, camera and preferences.
-- An old native dragger callback may be delivered independently of row visibility.
local function Noop() end
local function Property(value)
    return setmetatable({Set=function(_, nextValue) value=nextValue end}, {__call=function()
        if type(value)=='number' then return value end
        return value()
    end})
end
local function Setup(compact)
    local controls, warnings, posted, snapshots = {}, {}, {}, {}
    local saves, selectionCalls, focusCalls = 0, 0, 0
    local current, badValidation, badCapture, badDestroy, cameraRead
    local eligible = { A=true, B=true }
    local function Control(parent)
        local c={parent=parent, Left=Property(0),Top=Property(0),Width=Property(0),Height=Property(0),Depth=Property(0)}
        c.Right=Property(function() return c.Left()+c.Width() end)
        c.Bottom=Property(function() return c.Top()+c.Height() end)
        c.SetClipToWidth,c.SetDropShadow=Noop,Noop
        function c:SetColor(color) self.color=color end
        c.SetSolidColor=c.SetColor
        function c:SetTexture(path) self.path=path end
        function c:GetStringAdvance(value) return utf8.len(value)*6 end
        function c:SetText(text) self.text=text;self.Width:Set(string.len(text)*6) end
        function c:SetFont() end
        function c:SetAlpha(alpha) self.alpha=alpha end
        function c:DisableHitTest() self.hit=false end
        function c:EnableHitTest() self.hit=true end
        function c:Show() self.hidden=false end
        function c:Hide() self.hidden=true end
        function c:SetNeedsFrameUpdate(on) self.updating=on end
        function c:Destroy()
            assert(not self.dead, 'no duplicate control destruction')
            self.dead=true
            for _,child in ipairs(controls) do if child.parent==self and not child.dead then child:Destroy() end end
        end
        controls[#controls+1]=c
        return c
    end
    local frame=Control();frame.Width:Set(1920);frame.Height:Set(1080)
    local map=Control(frame);map.Width:Set(1920);map.Height:Set(1080)
    local view=Control(map);view.Width:Set(1920);view.Height:Set(1080)
    function view:Project(p) return {x=p[1],y=p[3]} end
    local function Layout(scale)
        local L={}
        function L:ScaleNumber(n) return math.floor(n*scale) end
        function L:Width(w) self.item.Width:Set(self:ScaleNumber(w));return self end
        function L:Height(h) self.item.Height:Set(self:ScaleNumber(h));return self end
        function L:AtLeftTopIn(owner,x,y)
            self.item.Left:Set(function() return owner.Left()+math.floor(x*scale) end)
            self.item.Top:Set(function() return owner.Top()+math.floor(y*scale) end)
            return self
        end
        function L:Fill(owner)
            self.item.Left:Set(owner.Left);self.item.Top:Set(owner.Top)
            self.item.Width:Set(owner.Width);self.item.Height:Set(owner.Height);return self
        end
        return setmetatable(L,{__call=function(self,c) self.item=c;return self end})
    end
    local function Option(value)
        local event={}
        function event:Add(fn) assert(not self.fn);self.fn=fn end
        function event:Remove(fn) assert(self.fn==fn);self.fn=nil end
        local option={OnChanged=event,Get=function() return value end}
        function option:Set(nextValue) value=nextValue;if event.fn then event.fn(nil,nextValue) end end
        function option:Save() self.saved=value end
        return option
    end
    local initial={x=18,y=190}
    local options={infoShareCompact=Option(compact==true),infoSharePosition=Option(initial),infoShareLocked=Option(false),infoShareScale=Option(100),
        infoShareTransparency=Option(0),infoShareLabelScale=Option(100),infoShareExperimentalIcon=Option(false),
        infoShareSmdIcon=Option(false),infoShareWorkNames=Option(true)}
    local function Validate(row, rows)
        if badValidation then error("roster read failed") end
        if row then return eligible[row.key] == true end
        for _, r in ipairs(rows or {}) do if eligible[r.key] then return true end end
        return false
    end
    local camera={SaveSettings=function() if cameraRead then cameraRead() end;return { Focus={-1,-1,-1} } end}
    function camera:RestoreSettings(s) focusCalls=focusCalls+1;snapshots[#snapshots+1]=s.Focus end
    local env=setmetatable({table=dofile('Tests/lua50-sizes-helper.lua')(),GetFrame=function() return frame end,
        GetCamera=function(name) assert(name=='WorldCamera');return camera end,
        Vector=function(x,y,z) return {x,y,z} end,IsDestroyed=function(c) return c.dead end,
        SavePreferences=function() saves=saves+1 end,SelectUnits=function() selectionCalls=selectionCalls+1 end,
        DiskGetFileInfo=function(path) return path=='/icons/units/ueb4302_icon.dds' end,WARN=function(message) warnings[#warnings+1]=message end,
        PostDragger=function(root,key,drag) assert(root==frame and key=='LBUTTON');current=drag;posted[#posted+1]=drag;if badCapture then error('native PostDragger failed after acquisition') end end,
        ReUI={UI={FloorLayouter=Layout},ClaretCore={Localization={Text=function(key) return key end,Subscribe=Noop,Unsubscribe=Noop}}},
    },{__index=_G})
    env.math=setmetatable({mod=math.fmod},{__index=math})
    local modules={
        ['/lua/maui/group.lua']={Group=Control},['/lua/maui/bitmap.lua']={Bitmap=Control},
        ['/lua/maui/dragger.lua']={Dragger=function()
            local d={destroyCount=0}
            function d:Destroy() self.destroyCount=self.destroyCount+1;assert(self.destroyCount==1,'release only its own dragger');if badDestroy then error('native Destroy failed') end end
            return d
        end},
        ['/lua/ui/uiutil.lua']={CreateText=function(parent,text,size) local c=Control(parent);c:SetText(text);c.Height:Set(size);return c end,
            UIFile=function(path) return path end},['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return 1 end},
        ['/lua/ui/game/borders.lua']={GetMapGroup=function() return map end},['/lua/ui/game/worldview.lua']={viewLeft=view},
        ['/lua/ui/game/construction.lua']={},
    }
    function env.import(path)
        if not modules[path] then
            local module=setmetatable({}, {__index=env});assert(loadfile('..'..path,'t',module))();modules[path]=module
        end
        return modules[path]
    end
    local display
    local life=env.import('/mods/ClaretCore/modules/Lifecycle.lua')
    local controller=life.Create(function(scope)
        display=env.import('/mods/ClaretUI/modules/InfoShareDisplay.lua').Create(scope,options,Validate)
    end,env.WARN)
    assert(controller:SetEnabled(true),warnings[1])
    local root,panel
    for _,c in ipairs(controls) do if c.parent==map and c~=view then root=c end end
    for _,c in ipairs(controls) do if c.parent==root then panel=c;break end end
    assert(root and panel and panel.HandleEvent,'actual control tree')
    local A={key='A',position={100,0,110},player='A',name='SMD',kind='smd',phase='active',progress=42,status='42%'}
    local B={key='B',position={200,0,220},player='B',name='SMD',kind='smd',phase='active',progress=60,status='60%'}
    local test={A=A,B=B,eligible=eligible,display=display,controller=controller,options=options,
        Count=function() return saves,focusCalls,selectionCalls end, panel=panel, warnings=warnings,
        controls=controls, colors=env.import('/mods/ClaretCore/modules/Theme.lua').Colors}
    function test.Render(rows,showList,showWorld)
        display:Render(rows,showList,showWorld,{},rows)
        root:OnFrame(0.3)
    end
    function test.Click(rowOffset)
        local header,height=34,40
        if options.infoShareCompact:Get() then header,height=14,32 end
        return panel:HandleEvent({Type='ButtonPress',Modifiers={Left=true},MouseX=panel.Left()+15,
            MouseY=panel.Top()+(header+rowOffset*height+5)*options.infoShareScale:Get()/100,KeyCode='LBUTTON'})
    end
    function test.Press()
        current=nil
        local x,y=panel.Left()+10,panel.Top()+10
        panel:HandleEvent({Type='ButtonPress',Modifiers={Left=true},MouseX=x,MouseY=y,KeyCode='LBUTTON'})
        return current,x,y
    end
    function test.FailValidation(on) badValidation=on end
    function test.FailCapture(on) badCapture=on end
    function test.FailDestroy(on) badDestroy=on end
    function test.CameraRead(fn) cameraRead=fn end
    function test.WorldVisible()
        local count=0
        for _,c in ipairs(controls) do if c.parent==view and not c.dead and not c.hidden then count=count+1 end end
        return count
    end
    function test.Focus() return snapshots[#snapshots] end
    return test
end
local failures, count={},0
local function Case(name,fn)
    count=count+1;local ok,err=pcall(fn)
    if not ok then failures[#failures+1]=name .. ': ' .. tostring(err) end
end
Case('classic on upgrade, opt in and return without changing saved preferences',function()
    local t=Setup()
    local function visible(text, color)
        for _,c in ipairs(t.controls) do
            if not c.dead and not c.hidden and c.text==text and (not color or color==c.color) then return c end
        end
    end
    local o=t.options
    t.A.blueprint,t.A.eta='ueb4302',83
    t.B.kind,t.B.name,t.B.blueprint='hq','HQ T2','ueb4302'
    t.Render({t.A,t.B},true,true)
    local title=assert(visible('claretui.infoshare.title'))
    local player,work,status=visible('A',t.colors.muted),visible('SMD',t.colors.text),visible('42%',t.colors.accentText)
    assert(player and work and status and player.Top()<work.Top() and player.Left()==work.Left())
    assert(title.Top()<player.Top() and t.panel.Width()==352 and t.panel.Height()==114)
    local fill
    for _,c in ipairs(t.controls) do
        if c.color==t.colors.accent and c.Width()==144 then fill=c end
    end
    assert(fill and fill.Height()==38 and fill.Left()==t.panel.Left()+4)
    local smdLabel=assert(visible('42% · 01:23',t.colors.hudValue))
    local hqLabel=assert(visible('HQ T2 · 60%',t.colors.hudValue))
    o.infoShareTransparency:Set(100)
    o.infoShareWorkNames:Set(false)
    assert(fill.alpha==1 and work.hidden and player.Top()==status.Top())
    local drag,x,y=t.Press()
    drag:OnMove(x+90,y+8)
    o.infoShareCompact:Set(true)
    drag:OnRelease(x+90,y+8)
    assert(drag.destroyCount==1 and t.Count()==0 and t.panel.Left()==18 and t.panel.Top()==190)
    assert(t.panel.Width()==232 and t.panel.Height()==78 and title.hidden and player.dead and fill.dead)
    assert(smdLabel.text=='42% · 01:23' and hqLabel.text=='HQ T2 · 60%', 'list style does not change map labels')
    assert(visible('A',t.colors.hudValue) and visible('B',t.colors.hudValue), 'compact list retains player names')
    assert(t.Click(1) and t.Focus()[1]==200)
    o.infoShareScale:Set(125)
    o.infoShareCompact:Set(false)
    assert(t.panel.Width()==440 and t.panel.Height()==142 and not title.hidden and t.Click(1))
    assert(visible('HQ T2 · 60%',t.colors.hudValue) and not visible('SMD'))
    assert(not o.infoShareWorkNames:Get() and o.infoShareTransparency:Get()==100 and not o.infoSharePosition.saved)
    t.Render({t.A},false,true)
    o.infoShareCompact:Set(true)
    assert(t.panel.hidden and visible('42% · 01:23',t.colors.hudValue))
    t.controller:Destroy()
    assert(not o.infoShareCompact.OnChanged.fn)
end)
Case('map captions keep work details without the player',function()
    local style={math=setmetatable({mod=math.fmod},{__index=math}),string=string}
    assert(loadfile('../mods/ClaretUI/modules/InfoShareStyle.lua','t',style))()
    local row={kind='acu',player='Nova',name='Gun',status='81%'}
    assert(style.MapCaption(row)=='Gun · 81%')
    row.kind,row.eta='experimental',125
    assert(style.MapCaption(row)=='81% · 02:05')
    row.kind,row.player,row.stock='silo','Me',2
    assert(style.MapCaption(row)=='81% · 02:05 · ×2')
end)
Case('compact work list and map caption',function()
    local t=Setup(true)
    t.A.blueprint='ueb4302'
    t.A.eta=83
    t.Render({t.A},true,true)
    assert(t.panel.Width()==232 and t.panel.Height()==46)
    local title,status,bar,icon,world
    for _,c in ipairs(t.controls) do
        if c.text=='A · SMD' then title=c end
        if c.text=='42%' then status=c end
        if c.color==t.colors.health then bar=c end
        if c.path then icon=c end
        if c.text=='42% · 01:23' and c.color==t.colors.hudValue then world=c end
        assert(c.text~='claretui.infoshare.title' or c.hidden)
    end
    assert(world and not world.hidden and icon and icon.Width()==24)
    assert(title.Top()==status.Top() and title.Left()>icon.Right() and title.Right()<status.Left())
    assert(bar.Height()==2 and bar.Width()==92 and bar.Top()>title.Bottom())
    t.options.infoShareTransparency:Set(100)
    t.options.infoShareWorkNames:Set(false)
    assert(title.text=='A' and bar.alpha==1 and status.color==t.colors.hudValue)
    local drag,x,y=t.Press()
    local before=bar.Left()
    drag:OnMove(x+23,y+5)
    assert(bar.Left()==before+23 and bar.Width()==92)
    drag:OnCancel()
    t.options.infoShareScale:Set(150)
    assert(bar.Width()==138 and bar.Height()==3 and icon.Width()==36)
    t.options.infoShareWorkNames:Set(true)
    t.B.name=string.rep('Улучшение БМК ',10)
    t.B.player=string.rep('Игрок',12)
    t.B.phase,t.B.status='done','Done'
    t.Render({t.B,t.A},true,false)
    assert(icon.hidden and title.Right()<status.Left() and status.text=='Done')
    assert(utf8.len(title.text) and title.text:find('… · У',1,true) and title.text:sub(-3)=='…')
    assert(title:GetStringAdvance(title.text)<=title.Width())
    assert(bar.color==t.colors.success and bar.Width()==330)
    assert(t.Click(1) and t.Focus()[1]==100)
    t.controller:Destroy()
end)
Case('stale row versus another valid row',function()
    local t=Setup();t.Render({t.A,t.B},true,true)
    assert(t.Click(0) and t.Focus()[1]==100)
    t.eligible.A=false
    t.Click(0)
    local _,focus,select=t.Count();assert(focus==1 and select==0,'old A must not move camera or select units')
    assert(t.Click(1) and t.Focus()[1]==200,'independent eligible B still clickable')
    t.controller:Destroy()
end)
for _,reason in ipairs({'disabled','empty','defeated','locked','disposed'}) do
    Case('drag revoked: '..reason,function()
        local t=Setup();t.Render({t.A},true,true)
        local drag,x,y=t.Press();assert(drag,'normal header drag')
        drag:OnMove(x+80,y+30)
        if reason=='disabled' then t.Render({t.A},false,true);assert(t.WorldVisible()==1,'world label independent of list')
        elseif reason=='empty' then t.Render({},true,true)
        elseif reason=='defeated' then t.eligible.A=false
        elseif reason=='locked' then t.options.infoShareLocked:Set(true)
        else t.controller:Destroy() end
        drag:OnRelease(x+90,y+50)
        assert(t.Count()==0 and drag.destroyCount==1,'revoked or late release cannot write preferences')
        if reason~='disposed' then
            assert(t.panel.Left()==18 and t.panel.Top()==190,'cancel restores saved position')
            t.controller:Destroy()
        end
    end)
end
Case('old cancel does not revoke fresh drag and final coordinates save',function()
    local t=Setup();t.Render({t.A},true,true)
    local old=t.Press();t.Render({},true,false);t.Render({t.B},true,true)
    local fresh,x,y=t.Press();assert(fresh and fresh~=old,'new drag after reopening')
    old:OnCancel();old:OnMove(x+200,y+100);old:OnRelease(x+200,y+100)
    assert(t.panel.Left()==18 and t.panel.Top()==190, 'a retired drag cannot move the reopened list')
    fresh:OnRelease(x+35,y+40)
    assert(t.Count()==1 and fresh.destroyCount==1 and old.destroyCount==1,'only fresh drag writes once')
    assert(t.options.infoSharePosition.saved.x==53 and t.options.infoSharePosition.saved.y==230,'release-only final displacement saved')
    t.controller:Destroy()
end)
Case('ordinary no-movement release and no eligible rows',function()
    local t=Setup();t.Render({t.A},true,true)
    local d,x,y=t.Press();assert(d);d:OnRelease(x,y)
    assert(t.Count()==0 and d.destroyCount==1)
    t.eligible.A=false
    assert(not t.Press(),'stale list cannot start a new drag')
    t.controller:Destroy()
end)
Case('roster failure and reentry during camera read fail closed',function()
    local t=Setup();t.Render({t.A,t.B},true,true)
    t.FailValidation(true);t.Click(0);assert(not t.Press(),'unreadable roster prevents new drag')
    t.FailValidation(false);t.CameraRead(function() t.eligible.A=false end);t.Click(0)
    local saves,focus,select=t.Count();assert(saves==0 and focus==0 and select==0,'no stale camera action after reading current settings')
    t.CameraRead(nil);assert(t.Click(1) and t.Focus()[1]==200)
    t.controller:Destroy()
end)
Case('native capture error retires attempted drag, independent world label survives',function()
    local t=Setup();t.Render({t.A},true,true)
    t.FailCapture(true);local d,x,y=t.Press();assert(d and d.destroyCount==1 and #t.warnings==1)
    d:OnRelease(x+60,y+30);assert(t.Count()==0 and t.WorldVisible()==1)
    t.FailCapture(false);local new,nx,ny=t.Press();assert(new and new~=d);new:OnRelease(nx+5,ny+3)
    assert(t.Count()==1);t.controller:Destroy()
end)
Case('native cleanup failure prevents save and does not strand world labels',function()
    local t=Setup();t.Render({t.A},true,true)
    local d,x,y=t.Press();assert(d);d:OnMove(x+80,y+30)
    t.FailDestroy(true);t.Render({t.A},false,true);d:OnRelease(x+80,y+30)
    assert(t.Count()==0 and d.destroyCount==1 and #t.warnings==1 and t.WorldVisible()==1)
    t.controller:Destroy();assert(t.WorldVisible()==0,'own world label independently cleaned')
end)
Case('failed native release cleanup saves nothing',function()
    local t=Setup();t.Render({t.A},true,true)
    local d,x,y=t.Press();assert(d);t.FailDestroy(true);d:OnRelease(x+80,y+30)
    assert(t.Count()==0 and d.destroyCount==1 and #t.warnings==1)
    assert(t.panel.Left()==18 and t.panel.Top()==190,'uncertain native release restores old anchor')
    t.controller:Destroy()
end)
Case('camera read replaces the displayed row while participant stays eligible',function()
    local t=Setup();t.Render({t.A,t.B},true,true)
    t.CameraRead(function() t.Render({t.B},true,true) end);t.Click(0)
    local saves,focus,select=t.Count()
    assert(saves==0 and focus==0 and select==0 and t.eligible.A,'stale row must not survive list redraw during camera read')
    t.CameraRead(nil);assert(t.Click(0) and t.Focus()[1]==200)
    t.controller:Destroy()
end)
assert(#failures==0,table.concat(failures,'\n'))
print('PASS: InfoShare actual display ownership ('..count..' input/cleanup cases)')
