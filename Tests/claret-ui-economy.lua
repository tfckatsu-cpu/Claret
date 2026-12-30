-- Exercise the live sampler, rendering and click path together. Treat an
-- inactive bitmap as insufficient to hide its children or their hit areas.
local units, selection, controls, modules = {}, {}, {}, {}
local time, writes, saves, pixel = 0, 0, 0, 1.25
local menu, capturing, command, beat, drag, tooltip, warning, zoom, sync
local pauses, switches = 0, 0
local function Noop() end
local function Property(value)
    return setmetatable({Set=function(_, v) value=v end}, {__call=function()
        if type(value)=='number' then return value end
        return value()
    end})
end
local frame
local function Control(parent)
    local c = {parent=parent, Left=Property(0), Top=Property(0), Width=Property(0),
        Height=Property(0), Depth=Property(0), SetColor=Noop, SetFont=Noop, alpha=1}
    function c:SetAlpha(alpha, recursive)
        assert(not self.dead)
        self.alpha=alpha
        if recursive then
            for _, child in ipairs(controls) do
                if child.parent==self and not child.dead then child:SetAlpha(alpha,true) end
            end
        end
    end
    function c:SetNeedsFrameUpdate(v) self.frameUpdates=v end
    function c:SetFont(name,size) self.fontSize=size end
    function c:SetDropShadow(enabled) assert(not self.dead); self.shadow=enabled end
    c.Right = Property(function() return c.Left() + c.Width() end)
    c.Bottom = Property(function() return c.Top() + c.Height() end)
    function c:DisableHitTest() self.hit=false end
    function c:EnableHitTest() self.hit=true end
    function c:GetRootFrame() return frame end
    function c:Hide() self.hidden=true end
    function c:Show() self.hidden=false end
    function c:IsHidden() return self.hidden end
    function c:SetSolidColor(color) self.fill=color end
    function c:SetTexture(path) self.texture=path end
    function c:SetUV(u,v,right,bottom) self.uv={u,v,right,bottom} end
    function c:SetText(text) self.text=text; self.Width:Set(#text*6) end
    function c:Destroy()
        self.dead=true
        for _, child in ipairs(controls) do
            if child.parent==self and not child.dead then child:Destroy() end
        end
    end
    table.insert(controls, c)
    return c
end
frame=Control()
frame.Width:Set(1920)
frame.Height:Set(1080)
local function Layout(scale)
    local L = {Scale=scale}
    function L:ScaleNumber(n) return math.floor(n*self.Scale) end
    function L:Width(n) self.item.Width:Set(function() return L:ScaleNumber(n) end); return self end
    function L:Height(n) self.item.Height:Set(function() return L:ScaleNumber(n) end); return self end
    function L:AtLeftTopIn(parent,x,y)
        self.item.Left:Set(function() return parent.Left()+L:ScaleNumber(x) end)
        self.item.Top:Set(function() return parent.Top()+L:ScaleNumber(y) end)
        return self
    end
    return setmetatable(L, {__call=function(_, c) L.item=c; return L end})
end
local function Option(value)
    local event = {}
    function event:Add(fn) self.listener=fn end
    function event:Remove(fn) assert(fn==self.listener); self.listener=nil end
    return {OnChanged=event, Get=function() return value end, Save=function(self) self.saved=value end,
        Set=function(self,v) value=v; if event.listener then event.listener(self,v) end end}
end
local options = {economyEnabled=Option(true), economyScale=Option(100), economyPosition=Option({tag=5}),
    economyPassive=Option(false), economyLocked=Option(false), economyCompact=Option(false),
    economyTooltips=Option(true), economyTransparency=Option(0)}
local env = setmetatable({
    math=setmetatable({pow=function(base, exponent) return base ^ exponent end}, {__index=math}),
    table=dofile('Tests/lua50-sizes-helper.lua')(), UnitData={}, GetInputCapture=Noop,
    GetFrame=function() return frame end, IsDestroyed=function(c) return c.dead end,
    GetSelectedUnits=function() return selection end, GetUnitById=function(id) return units[id] end,
    GetFocusArmy=function() return 1 end, IsObserver=Noop, SessionIsReplay=Noop,
    GetUIControlsAlpha=function() return 1 end, GetIdleEngineers=Noop, GetIdleFactories=Noop,
    GetArmyAvatars=function() return {units[1]} end, AddOnSyncCallback=function(fn) sync=fn end, RemoveOnSyncCallback=Noop,
    GetSystemTimeSeconds=function() return time end, GetGameTimeSeconds=function() return time end,
    PostDragger=function(root,key,d) assert(root==frame and key); drag=d end,
    SavePreferences=function() saves=saves+1 end, WARN=function(message) warning=message end,
    SelectUnits=function(list) writes=writes+1; selection=list end, UIZoomTo=function(list) zoom=list[1] end,
    GetUnitCommandData=function(list)
        local u=list[1]
        return u.canPause and {'RULEUCC_Pause'} or {}, u.cap and {u.cap} or {}
    end,
    GetIsPaused=function(list) return list[1].paused or false end,
    SetPaused=function(list,value)
        pauses=pauses+1
        for _, u in ipairs(list) do assert(u.canPause and u.army==1); u.paused=value end
    end,
    GetScriptBit=function(list,bit) assert(bit==list[1].bit); return list[1].state end,
    ToggleScriptBit=function(list,bit,old)
        switches=switches+1
        for _,u in ipairs(list) do
            assert(u.army==1 and u.bit==bit and u.state==old)
            u.state=not old
        end
    end,
    LOC=function(text) return text end,
}, {__index=_G})
function env.import(path)
    if not modules[path] then
        local m=setmetatable({}, {__index=env})
        assert(loadfile('..'..path,'t',m))()
        modules[path]=m
    end
    return modules[path]
end
modules['/lua/maui/bitmap.lua']={Bitmap=Control}
modules['/lua/maui/group.lua']={Group=Control}
modules['/lua/maui/dragger.lua']={Dragger=function() return {Destroy=function(self) self.dead=true end} end}
modules['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return pixel end}
modules['/lua/ui/uiutil.lua']={CreateText=Control}
modules['/lua/ui/game/gamecommon.lua']={GetUnitIconFileNames=function(bp) return bp.Display.IconName end}
modules['/lua/ui/game/tooltip.lua']={CreateMouseoverDisplay=function(_, hint) tooltip=hint end,
    DestroyMouseoverDisplay=function() tooltip=nil end}
modules['/lua/ui/game/commandmode.lua']={GetCommandMode=function() return {command} end}
modules['/lua/ui/game/gamemain.lua']={OriginalFocusArmy=1, GetStatusCluster=function() return frame end,
    ObserveSelection={AddObserver=Noop}, AddBeatFunction=function(fn) beat=fn end,
    RemoveBeatFunction=function(fn) assert(fn==beat); beat=nil end}
local strings = env.import('/mods/ClaretUI/modules/LocalizationStrings.lua').Strings.ru
env.ReUI={UI={FloorLayouter=Layout}, ClaretCore={IsKeyCaptureActive=function() return capturing end, IsMenuOpen=function() return menu end,
    Localization={Subscribe=Noop, Unsubscribe=Noop, Text=function(key, arg)
        local text=assert(strings[key],key)
        return arg and string.format(text,arg) or text
    end}}}
local function Unit(id, bp, rates, project)
    local u={id=id, bp={BlueprintId=bp,RuntimeData={IconFileName=bp}}, rates=rates, project=project, army=1}
    function u:GetArmy() return self.army end
    function u:GetEntityId() return id end
    function u:GetEconData() return self.rates end
    function u:GetFocus() return self.project end
    function u:GetBlueprint() return self.bp end
    function u:GetWorkProgress() return 0 end
    function u:GetFractionComplete() return 0.98 end
    u.IsDead, u.GetGuardedEntity=Noop, Noop
    units[id], env.UnitData[id]=u, {army=1}
    return u
end
local factory=Unit(3,'factory',{})
local rates={massRequested=8,massConsumed=8,massProduced=1,energyRequested=70,energyConsumed=70,energyProduced=20}
local acu=Unit(1,'acu',rates,factory)
local helper=Unit(2,'eng',{},acu)
acu.canPause, helper.canPause=true,true
local life=env.import('/mods/ClaretCore/modules/Lifecycle.lua')
local feature=env.import('/mods/ClaretUI/modules/features/Economy.lua')
local controller=life.Create(function(scope) feature:Start(scope,false,options) end,env.WARN)
assert(controller:SetEnabled(true) and beat and not warning,warning)
beat() -- first native update: stock has finished merging UnitData
local function Tick()
    time=time+1
    beat()
    assert(not warning,warning)
end
local function Find(text)
    for _, c in ipairs(controls) do if not c.dead and c.text==text then return c end end
end
local function Hits()
    local hits={}
    for _, c in ipairs(controls) do
        if not c.dead and c.hit then
            assert(c.HandleEvent and not c.hidden,'decorative control intercepted a click')
            table.insert(hits,c)
        end
    end
    return hits
end
local function Press(hit, kind, mods)
    local x,y=hit.Left()+5,hit.Top()+5
    drag=nil
    assert(hit:HandleEvent({Type=kind or 'ButtonPress',KeyCode=1,MouseX=x,MouseY=y,Modifiers=mods or {Left=true}}))
    assert(drag and not drag.dead)
    return x,y
end
local function Click(hit, kind, mods)
    local x,y=Press(hit,kind,mods)
    drag:OnRelease(x,y)
end
local function HitFor(text)
    local label=assert(Find(text),text)
    for _,hit in ipairs(Hits()) do if hit.parent==label.parent then return hit end end
    error('no input for '..text)
end
local header, project=table.unpack(Hits())
local panel=header.parent.parent
assert(#Hits()==2 and HitFor('-7')==HitFor('-50') and writes==0 and saves==0)
local selectionHint='ПКМ — выделить\nShift + ПКМ — добавить к выделению\nДвойной ПКМ — приблизить'
header:HandleEvent({Type='MouseEnter'})
assert(tooltip.text=='' and tooltip.body=='Перетащите панель за заголовок')
assert(project.parent.alpha==1 and not Find('-7').shadow)
-- Check the whole background, including the margins and rounded corner
-- tiles. A centre-only alpha check misses overlap along the right edge.
local function CheckCoverage(root,alpha)
    local area,tiles=0,{}
    for _,c in ipairs(controls) do
        local background=c.parent==root or (c.parent and c.parent.parent==root and c.Depth()==root.Depth())
        if not c.dead and background and (c.texture or c.fill and c.fill~='00000000') then
            local x,y,r,b=c.Left(),c.Top(),c.Right(),c.Bottom()
            assert(x>=root.Left() and y>=root.Top() and r<=root.Right() and b<=root.Bottom())
            assert(math.abs(c.alpha-alpha)<0.00001,'uneven transparency')
            for _,other in ipairs(tiles) do
                assert(x>=other.r or r<=other.x or y>=other.b or b<=other.y,'overlapping background tiles')
            end
            area=area+(r-x)*(b-y)
            table.insert(tiles,{x=x,y=y,r=r,b=b})
        end
    end
    assert(area==root.Width()*root.Height(),'gap in the panel background')
end
for percent=1,100 do
    options.economyTransparency:Set(percent)
    assert(math.abs(1-project.parent.alpha-percent/100)<0.00001,'incorrect background transparency at '..percent..'%')
    if percent==50 then CheckCoverage(panel,0.5) end
end
assert(Find('-7').shadow)
assert(project.parent.alpha==0 and header.parent.alpha==0 and Find('-7').alpha==1 and #Hits()==2)
for _,c in ipairs(controls) do
    if c.parent and c.parent.parent==panel and c.parent~=project.parent and c.parent~=header.parent then
        assert(c.alpha==0,'rounded fills and border must disappear with the background')
    end
    if c.texture=='factory' then assert(c.alpha==1,'project icon must stay visible') end
end
project:HandleEvent({Type='MouseEnter'})
assert(tooltip.text=='' and tooltip.body=='ЛКМ — пауза\n'..selectionHint)
local hoverFill=project.parent.fill
options.economyTooltips:Set(false)
assert(not tooltip and project.parent.fill==hoverFill, 'disabling hints closes the popup and preserves hover')
header:HandleEvent({Type='MouseEnter'})
assert(not tooltip, 'header hint stays hidden')
project:HandleEvent({Type='MouseEnter'})
assert(not tooltip, 'project hint stays hidden')
Click(project,nil,{Right=true})
assert(writes==1 and selection[1]==acu and not selection[2], 'click selects the builder, not the unfinished project')
project:HandleEvent({Type='MouseExit'})
options.economyTooltips:Set(true)
project:HandleEvent({Type='MouseEnter'})
assert(tooltip and tooltip.body=='ЛКМ — пауза\n'..selectionHint, 'enabling hints restores them on hover')
project:HandleEvent({Type='MouseExit'})
menu=true; Tick()
assert(header.hit and project.hit,'opening Claret leaves the live Spending header and rows interactive')
Click(project,'ButtonDClick',{Right=true})
assert(zoom==acu and writes==2)
local x,y=Press(header)
drag:OnMove(x+100,y+50)
Tick()
drag:OnRelease(x+100,y+50)
local pos=options.economyPosition.saved
assert(saves==1 and pos.x==92 and pos.y==212 and pos.tag==5 and panel.Left()==115 and panel.Top()==265)
options.economyScale:Set(150)
assert(panel.Left()==115 and panel.Top()==265 and header.Width()>300)
capturing=true; Tick()
assert(#Hits()==0,'recording a key disables interactions even with the panel visible')
capturing=false; command='build'; Tick()
assert(#Hits()==0)
command=nil; Tick()
assert(#Hits()==2)
x,y=Press(header)
drag:OnMove(x+80,y+40)
assert(panel.Left()==195 and panel.Top()==305)
options.economyLocked:Set(true)
assert(drag.dead and #Hits()==1 and not header.hit and project.hit)
drag:OnRelease(x+80,y+40)
assert(panel.Left()==115 and panel.Top()==265 and saves==1 and options.economyPosition.saved==pos,
    'locking mid-drag restores the saved position and ignores a late release')
assert(not header:HandleEvent({Type='ButtonPress',KeyCode=1,MouseX=x,MouseY=y,Modifiers={Left=true}}))
options.economyPassive:Set(true)
assert(#Hits()==0)
options.economyPassive:Set(false)
assert(#Hits()==1 and not header.hit and project.hit, 'pass-through does not reset the position lock')
menu=false
helper.rates={massRequested=2,massConsumed=3,massProduced=0,energyRequested=10,energyConsumed=10,energyProduced=10}
Tick()
assert(#Hits()==1 and HitFor('-10')==HitFor('-50'))
Click(project,nil,{Right=true})
assert(writes==3 and selection[1]==acu and selection[2]==helper and not selection[3])
options.economyLocked:Set(false)
assert(header.hit and #Hits()==2)
local px,py=Press(project)
drag:OnRelease(px,py+300)
assert(writes==3 and pauses==0,'release outside cancels')
px,py=Press(project)
helper.army=2
acu.project=Unit(4,'factory',{})
drag:OnRelease(px,py)
assert(writes==3 and pauses==0,'a transfer and a different project cannot steal the pending click')
Tick()
project:HandleEvent({Type='MouseEnter'})
px,py=Press(project)
acu.rates={}
Tick()
assert(not tooltip and drag.dead and project.dead and #Hits()==1 and Find('Нет расходов'))
CheckCoverage(panel,0)
drag:OnRelease(px,py)
assert(writes==3 and not Find('-7') and not Find('-50'))
for _,c in ipairs(controls) do
    if not c.dead then
        assert(c.texture~='factory' and (not c.fill or c.Bottom()<=panel.Bottom()), 'empty rows leaked below the header')
    end
end
acu.rates=rates
Tick()
assert(#Hits()==2 and Find('-7') and Find('-50'))
options.economyPassive:Set(true)
assert(#Hits()==0)
options.economyPassive:Set(false)
assert(#Hits()==2)
local other=Unit(5,'eng',{massConsumed=1,massRequested=1,massProduced=0},factory)
local prior=Unit(6,'eng',other.rates,acu)
other.canPause, prior.canPause, prior.paused=true,true,true
helper.army=1
sync({UnitData=env.UnitData})
Tick()
assert(#Hits()==3 and Find('-11') and Find('-1'), 'two factories of the same type are separate projects')
project=HitFor('-11')
local wideWidth, wideHeight = panel.Width(), panel.Height()
px,py=Press(project)
options.economyCompact:Set(true)
assert(drag.dead and project.dead and header.dead and #Hits()==3)
drag:OnRelease(px,py)
project, header=HitFor('-11'), HitFor('Расходы')
assert(project.parent.alpha==0 and Find('-11').shadow and Find('-11').alpha==1)
options.economyTransparency:Set(43)
CheckCoverage(panel,0.57)
options.economyTransparency:Set(0)
assert(project.parent.alpha==1 and not Find('-11').shadow)
assert(pauses==0 and project==HitFor('-50') and Find('×3  98%'), 'compact rows keep both rates, count and progress')
assert(panel.Width()<wideWidth and panel.Height()<wideHeight and panel.Left()==115 and panel.Top()==265)
assert(header.Bottom()<=project.Top() and project.Bottom()<=HitFor('-1').Top()
    and HitFor('-1').Bottom()<=panel.Bottom() and project.Right()<=panel.Right(), 'compact hit areas follow visible rows')
options.economyLocked:Set(true)
project:HandleEvent({Type='MouseEnter'})
Click(project)
assert(not warning and pauses==1 and acu.paused and helper.paused and not other.paused and writes==3,warning)
assert(HitFor('Пауза')==project and not Find('-50') and Find('-1'),'unrelated costs remain visible on pause')
assert(tooltip.body=='ЛКМ — продолжить\n'..selectionHint)
local previousDrag=drag
project:HandleEvent({Type='ButtonDClick',KeyCode=1,MouseX=px,MouseY=py,Modifiers={Left=true}})
assert(drag==previousDrag and pauses==1, 'a double-click must not immediately undo a pause')
acu.rates, helper.rates, prior.rates={},{},{}
Tick()
Tick()
Tick()
assert(HitFor('Пауза')==project,'a zero-cost project stays pinned after the command round trip')
options.economyCompact:Set(false)
assert(not tooltip and #Hits()==2 and panel.Width()==wideWidth and panel.Height()==wideHeight)
project=HitFor('Пауза')
local neighbor=HitFor('-1')
local pausedHits, pausedHeight, neighborTop=#Hits(), panel.Height(), neighbor.Top()
Click(project)
assert(not warning and pauses==2 and not acu.paused and not helper.paused and prior.paused and writes==3,warning)
assert(not project.dead and #Hits()==pausedHits and panel.Height()==pausedHeight and neighbor.Top()==neighborTop,
    'resume must keep the construction card and its neighbor in place immediately')
project:HandleEvent({Type='MouseExit'})
Tick()
assert(not project.dead and #Hits()==pausedHits and HitFor('-1')==neighbor and neighbor.Top()==neighborTop
    and not Find('Пауза') and not Find('-50'), 'keep the row through a zero-cost sample without showing old rates')
acu.rates=rates
Tick()
assert(HitFor('-50')==project and HitFor('-1')==neighbor, 'new rates go into the existing row')
acu.rates={}
other.rates={}
local function Building(id,name,kind,cap,bit,energy)
    local unit=Unit(id,name,{energyRequested=energy,energyConsumed=energy,energyProduced=0})
    unit.bp.CategoriesHash={STRUCTURE=true,[kind]=true}
    unit.cap,unit.bit,unit.state=cap,bit,bit==0
    unit.bp.General={ToggleCaps={[cap]=true}}
    return unit
end
local shield=Building(11,'shield','SHIELD','RULEUTC_ShieldToggle',0,200)
local radar=Building(12,'radar','RADAR','RULEUTC_IntelToggle',3,20)
local fab=Building(13,'fab','MASSFABRICATION','RULEUTC_ProductionToggle',4,100)
sync({UnitData=env.UnitData})
Tick()
local summary=HitFor('Содержание')
assert(#Hits()==1 and HitFor('-320')==summary and not Find('-200'))
summary:HandleEvent({Type='MouseEnter'})
assert(tooltip.body=='ЛКМ — развернуть')
Click(summary)
assert(#Hits()==4 and switches==0)
local expandedHeight=panel.Height()
options.economyCompact:Set(true)
summary=HitFor('Содержание')
summary:HandleEvent({Type='MouseEnter'})
assert(tooltip.body=='ЛКМ — свернуть')
assert(panel.Height()<expandedHeight and #Hits()==4 and HitFor('-320')==summary and HitFor('-200'))
CheckCoverage(panel,1)
options.economyLocked:Set(false)
assert(#Hits()==5 and HitFor('Расходы') and saves==1)
HitFor('-200'):HandleEvent({Type='MouseEnter'})
assert(tooltip.body=='ЛКМ — выключить\n'..selectionHint)
Click(HitFor('-200'))
assert(tooltip.body=='ЛКМ — включить\n'..selectionHint)
HitFor('Пауза'):HandleEvent({Type='MouseExit'})
assert(not shield.state and switches==1 and Find('-120') and not Find('-200'))
shield.rates={}
Tick()
local shieldRow=HitFor('Пауза')
local radarRow=HitFor('-20')
Click(shieldRow)
assert(shield.state and switches==2 and writes==3)
Tick()
assert(not shieldRow.dead and HitFor('-20')==radarRow and #Hits()==5 and HitFor('-120')==summary,
    'expanded upkeep keeps the same members and sums only reported spending during resume')
shield.rates={energyRequested=200,energyConsumed=200,energyProduced=0}
Tick()
assert(HitFor('-200')==shieldRow and HitFor('-20')==radarRow)
shield.rates={}
Click(radarRow)
assert(radar.state and switches==3)
Tick()
radarRow=HitFor('Пауза')
radar.state=false
local radarRates=radar.rates
radar.rates={}
Tick()
assert(not Find('Пауза') and not radarRow.dead and HitFor('-100')==summary,
    'a switch resumed outside Spending also keeps its card until rates return')
radar.rates=radarRates
Tick()
assert(not Find('Пауза') and Find('-20'), 'manual resume wins')
Click(HitFor('-100'))
assert(fab.state and switches==4)
Click(summary)
Tick()
assert(#Hits()==2 and not Find('Пауза'))
Click(summary)
local fabRow=HitFor('Пауза')
Click(fabRow)
assert(not fab.state and switches==5 and writes==3, 'expand and resume without changing selection')
radar.rates, fab.rates={},{}
local passive=Unit(14,'consumer',{energyConsumed=18})
sync({UnitData=env.UnitData})
Tick()
assert(not fabRow.dead and HitFor('-18*')==summary and #Hits()==4,
    'a placeholder contributes to the row count but not to the total')
Tick()
assert(HitFor('-18*')==summary and #Hits()==3)
HitFor('×1'):HandleEvent({Type='MouseEnter'})
assert(tooltip.body==selectionHint, 'no unavailable left-click or missing data message')
passive.rates={}
local builders={}
for i=1,7 do
    local site=Unit(30+i,'factory',{})
    local cost={massRequested=i,massConsumed=i,massProduced=0}
    builders[i]=Unit(50+i,'eng',cost,site)
    builders[i].canPause=true
end
sync({UnitData=env.UnitData})
Tick()
assert(Find('-7') and not Find('-1') and #Hits()==7)
HitFor('Страница  1/2'):HandleEvent({Type='MouseEnter'})
assert(tooltip.body=='ЛКМ — следующая страница')
Click(HitFor('Страница  1/2'))
assert(Find('-1') and not Find('-7') and #Hits()==4)
options.economyCompact:Set(false)
assert(Find('Страница  2/2') and Find('-1') and not Find('-7') and #Hits()==4, 'changing density keeps the current page')
Click(HitFor('-1'))
assert(builders[1].paused and Find('Пауза') and Find('-2'))
Click(HitFor('Страница  2/2'))
Tick()
Click(HitFor('Страница  1/2'))
assert(Find('Пауза') and Find('-2'), 'a pause remains reachable on the same page')
builders[1].army=2
Click(HitFor('Пауза'))
assert(builders[1].paused and pauses==3, 'do not resume a transferred builder')
Tick()
assert(not Find('Пауза'))
assert(not warning,warning)
controller:Destroy()
assert(not beat and panel.dead and #Hits()==0 and not warning,warning)
assert(not options.economyLocked.OnChanged.listener and not options.economyCompact.OnChanged.listener)
assert(not options.economyTransparency.OnChanged.listener)
assert(not options.economyTooltips.OnChanged.listener)
pixel=1.5
options.economyScale:Set(200)
options.economyTransparency:Set(100)
local box=Control(frame)
local preview=life.Create(function(scope)
    feature.CreatePreview(scope,box,options)
end,env.WARN)
assert(preview:SetEnabled(true) and Find('Пример') and Find('Пауза') and Find('Содержание') and #Hits()==0,warning)
assert(Find('-660').parent.alpha==0 and Find('-660').shadow)
options.economyTransparency:Set(0)
assert(Find('-660').parent.alpha==1 and not Find('-660').shadow)
local cappedWidth=box.Width()
options.economyCompact:Set(true)
assert(box.Width()<cappedWidth and box.Height()<=frame.Height(), 'compact stays narrower at 150% UI and 200% panel scale')
options.economyCompact:Set(false)
options.economyScale:Set(75)
local w,h=box.Width(),box.Height()
options.economyCompact:Set(true)
assert(box.Width()<w and box.Height()<h and Find('Пример') and Find('Пауза') and Find('Содержание'))
assert(Find('Пример').parent.parent.Width()==box.Width() and Find('-60').parent.Bottom()<=box.Bottom())
options.economyTransparency:Set(60)
CheckCoverage(Find('Пример').parent.parent,0.4)
assert(Find('-660') and not warning and #Hits()==0, 'preview has no interactive commands')
preview:Destroy()
assert(not options.economyCompact.OnChanged.listener and not options.economyTransparency.OnChanged.listener)
print('PASS: per-project pause and resume, compact upkeep, toggle polarity, selection, stale input and lifecycle')

-- A paused project can keep a visible card while a builder retargets. Drive
-- the real row handlers, not only the data model: selection, zoom, pause.
do
    units, selection, zoom, env.UnitData = {}, {}, nil, {}
    options.economyCompact:Set(false)
    options.economyPassive:Set(false)
    options.economyLocked:Set(false)
    options.economyScale:Set(100)
    options.economyTransparency:Set(0)
    local targetA, targetB = Unit(90,'factory',{}), Unit(91,'factory',{})
    local ownRates={massRequested=5,massConsumed=0,massProduced=0}
    local a,b=Unit(1,'eng',ownRates,targetA),Unit(2,'eng',ownRates,targetA)
    a.canPause,b.canPause=true,true
    local current=life.Create(function(scope) feature:Start(scope,false,options) end,env.WARN)
    assert(current:SetEnabled(true) and not warning,warning)
    beat()
    local startWrites,startPauses=writes,pauses
    Click(HitFor('-10'))
    assert(a.paused and b.paused and pauses==startPauses+1 and writes==startWrites)
    a.rates,b.rates={},{}
    local card=HitFor('Пауза')
    local x,y=Press(card,nil,{Right=true})
    b.project=targetB
    drag:OnRelease(x,y)
    assert(writes==startWrites+1 and selection[1]==a and not selection[2],
        'a paused project card cannot select a builder already on another identical project')
    Click(card,'ButtonDClick',{Right=true})
    assert(writes==startWrites+2 and zoom==a and selection[1]==a and not selection[2])
    Click(card)
    assert(not a.paused and b.paused and pauses==startPauses+2 and writes==startWrites+2,
        'only the verified retained contributor can resume')
    current:Destroy()
end
print('PASS: paused project row selection, zoom, and resume verify the original target')


-- Keep an unchanged row set mounted through a real frame-size/pixel-scale
-- change. Both input and preference writes are observed: a stale release
-- before the next game beat must not be interpreted on new geometry.
do
    units,selection,env.UnitData={},{},{}
    options.economyScale:Set(100);options.economyCompact:Set(false);options.economyLocked:Set(false)
    local pref={x=1150,y=680,opaque=99};options.economyPosition:Set(pref)
    local startSaves,startWrites=saves,writes
    frame.Left:Set(40);frame.Top:Set(30);frame.Width:Set(1920);frame.Height:Set(1080);pixel=1.25
    local target=Unit(8,'factory',{});Unit(1,'builder',{massRequested=11,massConsumed=11,massProduced=0},target).canPause=true
    local c=life.Create(function(scope) feature:Start(scope,false,options) end,env.WARN)
    assert(c:SetEnabled(true));beat()
    local h,row=table.unpack(Hits());local body=h.parent.parent
    local bigX,bigY=body.Left(),body.Top()
    assert(bigX>900 and bigY>520 and body.Right()<=frame.Right() and body.Bottom()<=frame.Bottom())
    local x,y=Press(row,nil,{Right=true})
    frame.Width:Set(900);frame.Height:Set(520)
    drag:OnRelease(x,y)
    assert(writes==startWrites and saves==startSaves and not selection[1], 'stale row release cannot select across a resize')
    beat() -- same sim time: geometry must not be blocked by the sampling timer
    assert(body.Right()<=frame.Right() and body.Bottom()<=frame.Bottom() and body.Left()>=frame.Left() and body.Top()>=frame.Top(),
        'identical rows return within a smaller, offset viewport without reopening')
    frame.Width:Set(1920);frame.Height:Set(1080);beat()
    assert(body.Left()==bigX and body.Top()==bigY and options.economyPosition:Get()==pref and saves==startSaves,
        'temporary fitting must not replace the preferred logical position or opaque fields')
    x,y=Press(h);local old=drag;old:OnMove(x+12,y+10);capturing=true;old:OnRelease(x+60,y+40);capturing=false
    assert(old.dead and body.Left()==bigX and body.Top()==bigY and saves==startSaves,'foreign input before release discards header move')
    x,y=Press(h);old=drag;options.economyLocked:Set(true);options.economyLocked:Set(false)
    x,y=Press(h);local fresh=drag;fresh:OnMove(x+30,y+20);old:OnCancel()
    assert(not fresh.dead,'retired cancel must not revoke the newer header drag');fresh:OnRelease(x+30,y+20)
    assert(saves==startSaves+1 and options.economyPosition:Get().opaque==99)
    x,y=Press(h);old=drag;frame.Width:Set(1280);frame.Height:Set(690);old:OnMove(x+60,y+20);old:OnRelease(x+70,y+30)
    assert(old.dead and saves==startSaves+1 and body.Right()<=frame.Right() and body.Bottom()<=frame.Bottom(),
        'resize inside native drag callback cancels instead of saving the temporary clamp')
    frame.Width:Set(900);frame.Height:Set(680);beat()
    local beforeClamp=options.economyPosition:Get()
    x,y=Press(h);drag:OnRelease(x,y-20)
    local afterClamp=options.economyPosition:Get()
    assert(afterClamp.x==beforeClamp.x and afterClamp.y~=beforeClamp.y and afterClamp.opaque==99,
        'vertical drag on narrow screen must not replace preferred horizontal position')
    x,y=Press(row,nil,{Right=true});local held=drag
    frame.Width:Set(0);beat();assert(held.dead,'temporarily invalid frame retires held input')
    frame.Width:Set(900);beat();held:OnRelease(x,y)
    assert(writes==startWrites and saves==startSaves+2 and body.Right()<=frame.Right(),
        'restored viewport cannot revive a release from before minimizing')
    c:Destroy()
end
do
    units,selection,env.UnitData={},{},{}
    pixel=1.5;frame.Left:Set(0);frame.Top:Set(0);frame.Width:Set(2250);frame.Height:Set(1800)
    options.economyScale:Set(200);options.economyPosition:Set({x=0,y=0})
    for i=1,7 do
        local target=Unit(100+i,'project'..i,{})
        Unit(i,'builder'..i,{massRequested=i,massConsumed=i,massProduced=0},target)
        Unit(200+i,'upkeep'..i,{energyRequested=i,energyConsumed=i,energyProduced=0})
    end
    local c=life.Create(function(scope) feature:Start(scope,false,options) end,env.WARN)
    assert(c:SetEnabled(true));beat()
    Click(HitFor('Содержание'));local h=Hits()[1];local body=h.parent.parent
    assert(#Hits()==14 and body.Width()==888 and body.Height()>1000,'healthy full-page baseline')
    frame.Width:Set(950);frame.Height:Set(540);beat()
    assert(#Hits()==14 and body.Width()<888 and body.Right()<=950 and body.Bottom()<=540,
        'same dense page scales down with the actual frame, retaining expanded rows')
    CheckCoverage(body,1)
    local oldFont=Find('-7').fontSize;pixel=1;beat()
    assert(Find('-7').fontSize>oldFont,'recompute text ratio when pixel scale changes under the same fit cap')
    frame.Width:Set(2250);frame.Height:Set(1800);pixel=1.5;beat()
    assert(body.Width()==888 and #Hits()==14,'larger frame restores fit without losing expanded page')
    c:Destroy()
    local b=Control(frame)
    local p=life.Create(function(scope) feature.CreatePreview(scope,b,options) end,env.WARN)
    assert(p:SetEnabled(true))
    local previewPanel=Find('Пример').parent.parent
    frame.Width:Set(950);frame.Height:Set(540)
    assert(previewPanel.OnFrame and previewPanel.frameUpdates,'preview owns its size observation')
    previewPanel:OnFrame(.3)
    assert(b.Width()<=950 and b.Height()<=540 and #Hits()==0,'preview refits without acquiring gameplay input')
    p:Destroy();assert(previewPanel.dead and not previewPanel.frameUpdates)
end
print('PASS: Spending fits changed frames, keeps preferred placement and rejects stale capture')

-- The real RMB release path must not be interpreted as a manual QoL map
-- selection. Use the actual host + builder filter, including its deferred
-- correction and stock callback ordering (native publishes after callback).
do
    units,selection,env.UnitData={},{},{}
    options.economyPassive:Set(false);options.economyLocked:Set(false)
    local site=Unit(101,'site',{})
    local lead=Unit(102,'lead',{massRequested=5,massConsumed=5},site)
    local assist=Unit(103,'assist',{massRequested=2,massConsumed=2},lead)
    local outsider=Unit(104,'other',{})
    lead.canPause,assist.canPause=true,true
    function assist:GetGuardedEntity() return lead end
    for _,u in ipairs({lead,assist,outsider}) do
        function u:IsInCategory(category) return category=='ENGINEER' end
        u.bp.CategoriesHash={ENGINEER=true}
    end
    local policy=env.import('/mods/ClaretQoL/modules/SmartSelectionPolicy.lua')
    local builder=policy.CreateBuilder(function()
        return {selectionSkipAssist=Option(true),selectionSkipAssistEngineers=Option(true),
            selectionFilterAssistFactories=Option(true)}
    end,function() return false end)
    local jobs, events, calls={},0,0
    local lock=env.import('/mods/ClaretHotbuild/modules/SelectionLock.lua').Create({
        Builder=builder,CanBuildSelection=function() return true end,
        IsIgnored=function() return false end,IsShiftHeld=function() return false end,
        Notify=function() end,Fail=function(err) error(err) end,
        Schedule=function(job) table.insert(jobs,job) end,
    })
    local function Stock(_,candidate)
        events=events+1
        return lock:ObserveFilter(function(s) return s,false end,candidate)
    end
    local native=env.SelectUnits
    local fail, substituting, silent, transition
    env.SelectUnits=function(roster)
        calls=calls+1
        if fail then error('native fault') end
        if silent then return end
        if transition then lock:FocusChanged(2);lock:FocusChanged(1);transition=false end
        if substituting then roster={lead,assist};substituting=false end
        local old=selection or {};local added,removed={},{}
        for _,u in ipairs(roster) do
            local present=false;for _,p in ipairs(old) do if p==u then present=true end end
            if not present then table.insert(added,u) end
        end
        for _,u in ipairs(old) do
            local present=false;for _,p in ipairs(roster) do if p==u then present=true end end
            if not present then table.insert(removed,u) end
        end
        lock:ObserveSelection(Stock,false,old,roster,added,removed)
        selection=roster
    end
    local function Drain()
        while jobs[1] do table.remove(jobs,1)() end
    end
    env.ReUI.ClaretHotbuild={SelectExplicitRosterV1=function(army,roster)
        -- Main delegates to this exact session method when a host exists.
        local method=lock.SelectExplicitRoster
        if method then return method(lock,army,roster) end
    end}
    local c=life.Create(function(scope) feature:Start(scope,false,options) end,env.WARN)
    assert(c:SetEnabled(true));beat()
    local row=HitFor('-7*')
    -- UI bridge contract runs even on a standalone UI branch with the
    -- older peer. No mocked native success is counted as a combined test.
    local realAPI=env.ReUI.ClaretHotbuild.SelectExplicitRosterV1
    local supplied
    env.ReUI.ClaretHotbuild.SelectExplicitRosterV1=function(army,roster)
        assert(army==1 and roster[1]==lead and roster[2]==assist and not roster[3],
            'the UI supplies the exact current row participants')
        supplied=true;return true
    end
    Click(row,nil,{Right=true})
    assert(supplied and calls==0,'UI delegates once, no duplicate native write')
    local hotbuild=env.ReUI.ClaretHotbuild
    env.ReUI.ClaretCore.SelectExplicitRosterV1=hotbuild.SelectExplicitRosterV1
    env.ReUI.ClaretHotbuild=nil
    supplied=false
    Click(row,nil,{Right=true})
    assert(supplied and calls==0,'Core handles explicit rosters without Hotbuild')
    env.ReUI.ClaretCore.SelectExplicitRosterV1=nil
    env.ReUI.ClaretHotbuild=hotbuild
    env.ReUI.ClaretHotbuild.SelectExplicitRosterV1=function() return false end
    local previousZoom=zoom
    Click(row,'ButtonDClick',{Right=true})
    assert(calls==0 and zoom==previousZoom,'UI refuses retry on host rejection')
    env.ReUI.ClaretHotbuild.SelectExplicitRosterV1=function() return nil end
    Click(row,nil,{Right=true});Drain()
    assert(selection[1]==lead and not selection[2],'absent capability uses actual legacy native assist filtering')
    env.SelectUnits({});calls,events=0,0
    env.ReUI.ClaretHotbuild.SelectExplicitRosterV1=realAPI
    if type(lock.SelectExplicitRoster)=='function' then
    Click(row,nil,{Right=true});Drain()
    assert(selection[1]==lead and selection[2]==assist and not selection[3],
        'explicit Spending RMB must retain both actual row participants despite active assist filtering')
    assert(events==1 and calls==1,'one native selection with stock observer')
    env.SelectUnits({});env.SelectUnits({lead,assist});Drain()
    assert(selection[1]==lead and not selection[2],'manual map selection still removes assisting additions')
    env.SelectUnits({outsider})
    Click(row,nil,{Right=true,Shift=true});Drain()
    assert(selection[1]==outsider and selection[2]==lead and selection[3]==assist,'additive RMB keeps prior selection')
    -- Selection locks remain authoritative, even on explicit rows.
    env.SelectUnits({assist});assert(lock:Toggle());env.SelectUnits({})
    Click(row,nil,{Right=true});Drain()
    assert(selection[1]==lead and not selection[2],'explicit Spending does not defeat selection locks')
    env.SelectUnits({assist});assert(lock:Toggle());env.SelectUnits({})
    local before=calls;assist.army=2
    assert(not lock:SelectExplicitRoster(1,{lead,assist}) and calls==before,'foreign selection denied')
    assist.army=1
    local getUnit=env.GetUnitById
    local changed=false
    env.GetUnitById=function(id)
        if not changed then changed=true;lock:FocusChanged(2);lock:FocusChanged(1) end
        return getUnit(id)
    end
    assert(not lock:SelectExplicitRoster(1,{lead,assist}) and calls==before,
        'focus transition during ownership validation must fail before native write')
    env.GetUnitById=getUnit
    env.SelectUnits({})
    transition=true
    assert(lock:SelectExplicitRoster(1,{lead,assist}));Drain()
    assert(not selection[2],'focus ABA between native write and notification invalidates authorization')
    env.SelectUnits({})
    fail=true
    assert(not lock:SelectExplicitRoster(1,{lead,assist}));fail=false;warning=nil
    env.SelectUnits({lead,assist});Drain()
    assert(not selection[2],'failed native call must not leak the bypass')
    env.SelectUnits({})
    silent=true;assert(lock:SelectExplicitRoster(1,{lead,assist}));silent=false
    env.SelectUnits({lead,assist});Drain()
    assert(not selection[2],'missing synchronous notification must not leave a pending bypass')
    env.SelectUnits({})
    substituting=true
    assert(lock:SelectExplicitRoster(1,{outsider}));Drain()
    assert(selection[1]==lead and not selection[2],'different actual roster does not inherit the authorization')
    local api=env.ReUI.ClaretHotbuild.SelectExplicitRosterV1
    local savedCalls,savedZoom=calls,zoom
    env.ReUI.ClaretHotbuild.SelectExplicitRosterV1=function() return false end
    Click(row,'ButtonDClick',{Right=true});assert(calls==savedCalls and zoom==savedZoom,
        'live host refusal must not retry stock selection or zoom')
    env.ReUI.ClaretHotbuild.SelectExplicitRosterV1=function() return nil end
    Click(row,nil,{Right=true});Drain()
    assert(calls>savedCalls and not selection[2],'absent host explicitly falls back to native selection')
    env.ReUI.ClaretHotbuild.SelectExplicitRosterV1=api
    print('PASS: matched Spending + Hotbuild + QoL exact roster, stock notifications and manual filters')
    else
        print('PASS: standalone UI exact roster API, refusal and actual legacy native fallback; matched peer regression requires new Hotbuild')
    end
    c:Destroy();lock:Destroy();env.SelectUnits=native;env.ReUI.ClaretHotbuild=nil
end
