-- Lua 5.3+/texlua from the repository root; the product itself uses FAF LuaPlus.
-- Exercise the installed hooks (including handlers cached before CreateUI),
-- with high-level native camera/MAUI fixtures, not a second renderer.
local base='Experimental/ClaretReclaim/ClaretReclaim/'
local checks=0
local function check(x,msg) checks=checks+1;assert(x,msg) end
local function equal(a,b,msg) check(a==b,(msg or 'value')..': '..tostring(a)..' ~= '..tostring(b)) end
local tm,mm={},{}
for k,v in pairs(table) do tm[k]=v end
for k,v in pairs(math) do mm[k]=v end
tm.getn=function(t)return #t end;mm.mod=math.fmod;mm.huge=nil
local function fixture(conflict)
    local f={tick=0,ctrl=false,mouse={-20,-20},project=0,writes=0,controls={},unproject=0,
        cachedPackets={},stockAreas={},oldCalls=0,oldUI=0,scale=1.25,modules={},opts={}}
    local globals={table=tm,math=mm,__language='us',__active_mods={{name='Claret Exact Reclaim (experimental)'}}}
    if conflict then globals.__active_mods[2]={name='ReUI.Reclaim'} end
    globals._G=globals;setmetatable(globals,{__index=_G})
    local function module(path,env)
        local e=env or {};setmetatable(e,{__index=globals})
        assert(loadfile(base..path,'t',e))()
        return e
    end
    local function prop(v)
        return setmetatable({v=v,Set=function(self,b)self.v=b end,
            SetValue=function(self,b)self.v=b; f.writes=f.writes+1 end},
            {__call=function(self) if type(self.v)=='function' then return self.v() end return self.v end})
    end
    local function control(kind,parent)
        local c={kind=kind,parent=parent,font=10,children={}}
        table.insert(f.controls,c);if parent then table.insert(parent.children,c) end
        c.Left,c.Top,c.Width,c.Height,c.Depth=prop(0),prop(0),prop(1),prop(1),prop(1)
        c.Right,c.Bottom=prop(function()return c.Left()+c.Width()end),prop(function()return c.Top()+c.Height()end)
        function c:DisableHitTest() self.passthrough=true end
        function c:SetNeedsFrameUpdate(on)self.frames=on end
        function c:Hide() self.hidden=true; f.writes=f.writes+1 end
        function c:Show() self.hidden=false; f.writes=f.writes+1 end
        function c:IsHidden() return self.hidden or self.parent and self.parent:IsHidden() or false end
        function c:SetColor(col) self.color=col; f.writes=f.writes+1 end
        c.SetSolidColor=c.SetColor
        function c:SetText(text)self.text=text; f.writes=f.writes+1 end
        function c:SetFont(_,n)self.font=n;self.Height:SetValue(math.floor(n*f.scale)) end
        function c:GetStringAdvance(text)return #text*self.font*f.scale*.5 end
        function c:Destroy()
            if self.dead then return end
            if self.OnDestroy then self:OnDestroy() end
            for _,child in ipairs(self.children) do child:Destroy() end
            self.dead=true
        end
        return c
    end
    function f.view(l,t,w,h,pan)
        local v=control('world',nil); v.Left:Set(l);v.Top:Set(t);v.Width:Set(w);v.Height:Set(h)
        v.pan=pan or 0
        function v:Project(p)return {x=p[1]-self.pan,y=p[3]}end
        function v:ProjectMultiple(points)
            f.project=f.project+#points
            local out={}
            for i,p in ipairs(points) do out[i]={p[1]-self.pan,p[3]} end
            return out
        end
        return v
    end
    globals.UnProject=function(v,p)
        f.unproject=f.unproject+1;if f.invalid then return nil end
        return {p[1]-v.Left()+v.pan,0,p[2]-v.Top()}
    end
    globals.Vector2=function(x,y)return {x,y} end
    globals.IsDestroyed=function(c)return c.dead==true end
    globals.GameTick=function()return f.tick end
    globals.IsKeyDown=function(key)return key=='Control' and f.ctrl end
    globals.GetMouseScreenPos=function()return f.mouse end
    f.root=control('root',nil)
    local world={viewLeft=f.view(160,90,384,256),viewRight=false};f.world=world
    local game={gameUIHidden=false,CreateUI=function() f.oldUI=f.oldUI+1 end,GetGameParent=function()return f.root end}
    local mode={data={false,false},GetCommandMode=function()return f.mode.data end,
        AddStartBehavior=function(fn)f.start=fn end,AddEndBehavior=function(fn)f.ending=fn end}
    f.mode=mode
    local layout={SetDimensions=function(c,w,h)c.Width:SetValue(w*f.scale);c.Height:SetValue(h*f.scale)end,
        AtLeftTopIn=function()end,FillParent=function()end,Below=function()end,GetPixelScaleFactor=function()return f.scale end}
    f.native={UpdateReclaim=function(points)f.cachedPackets[#f.cachedPackets+1]=points end,
        SetPlayableArea=function(rect)table.insert(f.stockAreas,rect)end,ToggleReclaim=function()f.oldCalls=f.oldCalls+1 end,
        ShowReclaim=function()f.oldCalls=f.oldCalls+1 end, OnCommandGraphShow=function()f.oldCalls=f.oldCalls+1 end}
    local supplied={['/lua/maui/bitmap.lua']={Bitmap=function(p)return control('dot',p)end},
        ['/lua/maui/group.lua']={Group=function(p)return control('group',p)end},
        ['/lua/ui/uiutil.lua']={bodyFont='body',CreateText=function(p,s,n)local c=control('text',p);c.text=s;c:SetFont('body',n);return c end},
        ['/lua/maui/layouthelpers.lua']=layout,['/lua/ui/game/gamemain.lua']=game,['/lua/ui/game/worldview.lua']=world,
        ['/lua/ui/game/reclaim.lua']=f.native,['/lua/ui/game/commandmode.lua']=mode,
        ['/lua/user/prefs.lua']={GetFromCurrentProfile=function(path)return f.opts[path:match('options%.(.+)')]end}}
    globals.import=function(p)
        if supplied[p] then return supplied[p] end
        if not f.modules[p] then f.modules[p]=module(assert(p:match('^/mods/ClaretReclaim/(.*)')))end
        return f.modules[p]
    end
    module('hook/lua/ui/game/reclaim.lua',f.native)
    module('hook/lua/ui/game/gamemain.lua',game)
    local o={options={ui={items={}}}}
    module('hook/lua/options/options.lua',o)
    f.options=o.options.ui.items
    function f.set(k,val)
        for _,item in ipairs(f.options)do if item.key==k then item.set(k,val,false);return end end
        error('missing option '..k)
    end
    f.create=game.CreateUI;f.game=game;f.source=f.native.UpdateReclaim;f.area=f.native.SetPlayableArea
    function f.frame(n)
        local driver=f.root.children[1]
        for _=1,n or 1 do if driver and driver.frames and not driver.dead then driver:OnFrame(1/60) end end
    end
    function f.read(v)
        v=v or world.viewLeft
        local dots,strings={},{}
        for _,c in ipairs(f.controls) do
            if c.parent and c.parent.parent==v and not c.dead and not c:IsHidden() then
                if c.kind=='dot' then dots[#dots+1]=c end
                if c.kind=='text' then strings[#strings+1]=c.text end
            end
        end
        return dots,table.concat(strings,' / ')
    end
    return f
end
local f=fixture(false)
local a={[1001]={mass=13,position={99,7,103}},[1002]={mass=87,position={101,21,106}}}
f.source(a);equal(f.cachedPackets[1],a,'stock payload identity'); equal(#f.controls,2,'no UI before CreateUI')
f.create(true); equal(f.oldUI,1,'wrapped CreateUI'); f.native.ToggleReclaim(); f.frame(30)
local d,txt=f.read()
equal(#d,2,'separate exact dots');check(txt:find('Area: 100 M  |  dots 2/2',1,true),txt)
equal(d[1].Left(),math.floor(160+101-d[1].Width()/2+.5),'highest dot absolute x')
equal(d[1].Top(),math.floor(90+106-d[1].Height()/2+.5),'highest dot absolute y')
local oldP,oldW=f.project,f.writes;f.frame(120);equal(f.project,oldP,'no idle prop projections');equal(f.writes,oldW,'no idle control mutations')
for _,c in ipairs(f.controls) do if c.kind~='root' and c.kind~='world' then check(c.passthrough,c.kind..' can intercept clicks') end end
-- Unseen deltas change the index but do not invalidate this view.
f.source({[9999]={mass=900,position={2000,11,2200}}})
f.frame(60); equal(f.project,oldP,'offscreen change does not project the same view')
f.source({[9999]=false})
-- A real direction change during follow, including one last settled sample.
f.world.viewLeft.pan=20;f.frame(8); f.world.viewLeft.pan=30;f.frame(3)
f.world.viewLeft.pan=35;f.frame(14);d,txt=f.read()
equal(d[1].Left(),math.floor(160+101-35-d[1].Width()/2+.5),'settled camera')
check(txt:find('100 M',1,true),txt)
f.world.viewLeft.pan=0;f.frame(12)
-- Close neighbors keep their own amount and identity in the same cursor lens.
f.mouse={260,194}; f.frame(8);d,txt=f.read()
check(txt:find('#1001: 13 M',1,true) and txt:find('#1002: 87 M',1,true),txt)
f.mouse={-20,-20}
local r={98,103,109,108};f.area(r);f.frame(8);equal(f.stockAreas[1],r);d,txt=f.read();equal(#d,1);check(txt:find('87 M',1,true),txt)
f.area({0,0,2000,2000});f.frame(8);equal(#f.read(),2,'re-enter on area expansion')
local batch={[1001]=false,[1002]={mass=20.25,position={150,25,120}},[9300]={mass=300,position={200,0,175}}}
f.source(batch);f.frame(8);d,txt=f.read();equal(#d,2);check(txt:find('320.25 M',1,true),txt)
f.native.ToggleReclaim();f.frame(2);equal(#f.read(),0,'unpinned')
f.ctrl=true;f.native.OnCommandGraphShow(true);f.frame(12);equal(#f.read(),2,'Ctrl+command graph')
f.native.ToggleReclaim();f.native.OnCommandGraphShow(false);f.ctrl=false;f.frame(15);equal(#f.read(),2,'pin survives key release')
f.native.ShowReclaim(false);f.frame(2);f.mode.data={'order',{name='RULEUCC_Reclaim'}};f.start();f.frame(15);equal(#f.read(),2,'reclaim order auto')
f.mode.data={false,false};f.ending();f.frame(4);equal(#f.read(),0);f.native.ToggleReclaim();f.frame(12)
-- We never move the selection, issue an order, read SIM units or change profile data.
local many={};for i=1,103 do many[i]={mass=20+i,position={10+i,5,50}} end
f.source(many);f.set('claret_exact_markers',32);f.frame(16);d,txt=f.read();equal(#d,32);check(txt:find('dots 32/105',1,true),txt)
f.mouse={160+12,90+50};f.frame(12);d,txt=f.read();check(txt:find('Pointer: ',1,true),txt);check(txt:find('#',1,true),txt)
f.set('claret_exact_min',500);f.frame(8);d,txt=f.read();equal(#d,0);check(txt:find('dots 0/105',1,true),txt)
check(txt:find('Pointer: ',1,true),'pointer independent of filter')
f.set('claret_exact_min',0);f.set('claret_exact_probe',0);f.frame(16)
d,txt=f.read();check(not txt:find('Pointer: ',1,true),txt);equal(#d,32)
local old=f.world.viewLeft;old:Destroy();f.world.viewLeft=f.view(0,0,384,256);f.world.viewRight=f.view(400,0,384,256,130)
f.frame(20);equal(#f.read(),32,'split left');d,txt=f.read(f.world.viewRight);equal(#d,2,'split right independent footprint')
for _,dot in ipairs(d)do check(dot.Left()>=400 and dot.Left()<784,'split origin')end
f.game.gameUIHidden=true;f.frame(2);equal(#f.read(),0,'hidden HUD');f.game.gameUIHidden=false;f.frame(12);equal(#f.read(),32)
f.invalid=true;f.frame(8);d,txt=f.read();equal(#d,0);check(txt:find('view unavailable',1,true),txt)
f.invalid=false;f.frame(8);f.tick=100;f.frame(1);f.tick=20
f.source({[42]={mass=20.25,position={65,3,69}}});f.frame(8);d,txt=f.read();equal(#d,1);check(txt:find('20.25 M',1,true),txt)
check(txt:find('rewind',1,true),txt)
f.root:Destroy()
local c=fixture(true);c.create(false);c.source(a);c.native.ToggleReclaim();c.native.OnCommandGraphShow(true)
equal(c.oldCalls,2,'other mod retains all presentation hooks');equal(#c.options,0);equal(#c.root.children,0);equal(c.cachedPackets[1],a)
print(('PASS: %d UI contract assertions (stock handlers mocked; no native game or graphics).'):format(checks))
