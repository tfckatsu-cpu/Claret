local ui = '../mods/ClaretUI/'
local feature = loadfile(ui .. 'modules/features/Rally.lua')
if not feature then
    print('Rally integration is not in this mod tree')
    return
end

local function Load(path, env)
    assert(loadfile(path, 't', setmetatable(env, {__index=_G})))()
    return env
end

local settings = Load(ui .. 'modules/rally/Settings.lua', {_G={}})
local reuiOptions = {Mods={}, OptionValue=function(value) return value end}
local legacy = settings.RegisterOptions(reuiOptions)
assert(legacy == reuiOptions.Mods.ClaretRally and not legacy.enabled
    and legacy.opacity == 70 and legacy.width == 2 and legacy.flow and legacy.style == 1)
assert(settings.RegisterOptions(reuiOptions) == legacy, 'reuse the same registered profile group')
settings._G.__active_mods = {{uid='68badd4a-fca0-41e6-bfcb-51cb09334bed'}}
assert(not settings.RegisterOptions(reuiOptions) and reuiOptions.Mods.ClaretRally == legacy,
    'the enabled standalone mod retains its profile group')

local lifecycle = Load('../mods/ClaretCore/modules/Lifecycle.lua', {table=dofile('Tests/lua50-sizes-helper.lua')()})
local listener, value
local enabled = {
    Get=function() return value end,
    OnChanged={
        Add=function(_, fn) assert(not listener); listener=fn end,
        Remove=function(_, fn) assert(listener == fn); listener=nil end,
    },
}
local function Enable(wanted)
    value = wanted
    if listener then listener(enabled, wanted) end
end
local starts, stops = 0, 0
local finish, wanted
local theme, language = {}, {}
local fakeRuntime = {
    Start=function(scope, options, sharedTheme, sharedLanguage, retired)
        assert(options.enabled == enabled and sharedTheme == theme and sharedLanguage == language)
        starts = starts + 1
        wanted, finish = true, retired
        scope:Defer(function() stops = stops + 1; finish=nil end)
        return function(show) wanted=show; return not show end
    end,
}
local paths = {
    ['/mods/ClaretCore/modules/Lifecycle.lua']=lifecycle,
    ['/mods/ClaretCore/modules/Theme.lua']=theme,
    ['/mods/ClaretUI/modules/rally/Runtime.lua']=fakeRuntime,
}
local function unexpected(message) error(message) end
local rally = Load(ui .. 'modules/features/Rally.lua', {
    import=function(path) return assert(paths[path], path) end,
    ReUI={ClaretCore={Localization=language}},
    WARN=unexpected,
})
local function Host(isReplay, options)
    local host = lifecycle.Create(function(scope) rally:Start(scope, isReplay, options) end, unexpected)
    assert(host:SetEnabled(true))
    return host
end

local options = {rally={enabled=enabled}}
Enable(true)
Host(true, options):Destroy()
Host(false, {}):Destroy()
assert(not listener and starts == 0, 'replays and standalone coexistence leave the integrated runtime dormant')
Enable(false)
local host = Host(false, options)
assert(listener and starts == 0, 'disabled overlay does not start callbacks or layers')
Enable(true)
assert(wanted and starts == 1 and stops == 0)
Enable(false)
assert(not wanted and stops == 0, 'a visible overlay retains its scope while fading out')
Enable(true)
assert(wanted and starts == 1 and stops == 0, 'rapid enable reverses the existing fade')
Enable(false)
finish()
assert(stops == 1 and listener and not finish)
Enable(true)
host:Destroy()
assert(not listener and starts == 2 and stops == 2, 'UI teardown owns the child schedule')

local graph
graph = Load(ui .. 'hook/lua/ui/game/commandgraph.lua', {
    OnCommandGraphShow=function(show)
        assert(type(show) == 'boolean' and graph.ClaretUIRallyGraphReason() == 'dispatch')
    end,
    OnCommandDragBegin=function() assert(graph.ClaretUIRallyGraphReason() == 'dispatch') end,
    OnCommandDragEnd=function(event, id)
        assert(graph.ClaretUIRallyGraphReason() == 'dispatch' and event.MouseX == 24)
        if id == 41 then error('stock failure') end
        assert(id == 42)
    end,
    WARN=unexpected,
})
local observed
local off = graph.ClaretUIRallyWatchGraph(function(busy) observed=busy end)
graph.OnCommandGraphShow(true)
assert(observed and graph.ClaretUIRallyGraphReason() == 'shown')
graph.OnCommandDragBegin()
graph.OnCommandGraphShow(false)
assert(observed and graph.ClaretUIRallyGraphReason() == 'dragging')
local ok, failure = pcall(graph.OnCommandDragEnd, {MouseX=24}, 41)
assert(not ok and failure:find('stock failure', 1, true) and observed
    and graph.ClaretUIRallyGraphReason() == 'fault')
graph.OnCommandDragEnd({MouseX=24}, 42)
assert(not observed and not graph.ClaretUIRallyGraphBusy())
off()
graph.OnCommandGraphShow(true)
assert(not observed, 'removing the observer leaves the stock notification chained')

print('PASS: Rally profile identity, lifecycle, fade retirement, and command-graph safety')

local math50 = setmetatable({mod=math.fmod}, {__index=function(_, key)
    if key=='huge' then error('LuaPlus has no math.huge') end
    return math[key]
end})
local table50 = dofile('Tests/lua50-sizes-helper.lua')()
local function Vector(x,y,z) return {x,y,z} end
local geometry = Load(ui .. 'modules/rally/Geometry.lua', {math=math50, table=table50, Vector=Vector})

local function Near(a,b)
    return math.abs(a-b) < 0.00001
end
local function Waypoint(x,z,kind) return {position=Vector(x,0,z),kind=kind or 'Move'} end
local route = geometry.Build(Vector(40,0,50), {Waypoint(80,50),Waypoint(80,80)},
    {Footprint={SizeX=28,SizeZ=12}})
local period = math.min(1.65,70/65+.52)
local junction = period*40/70
local before = geometry.Flow(route,junction-.01,7)
local after = geometry.Flow(route,junction+.01,7)
assert(before[1] and not before[2] and before[1].leg==route.links[1] and before[1].last==1,
    'the only visible packet reaches the waypoint on the incoming leg')
assert(after[1] and not after[2] and after[1].leg==route.links[2] and after[1].first==0,
    'the outgoing packet begins at that same waypoint')

local patrol = geometry.Build(Vector(40,0,50), {Waypoint(80,50,'Patrol'),Waypoint(80,80,'Patrol')})
local sawApproach, sawOutbound, sawReturn
for sample=1,200 do
    local flow = geometry.Flow(patrol,sample/100,7)
    if flow[1] then
        assert(flow[1].leg==patrol.links[1])
        sawApproach=true
    end
    if flow[2] then
        local pulse=flow[2]
        assert(pulse.leg~=patrol.links[1] and pulse.first<pulse.last and not flow[3])
        sawOutbound=sawOutbound or pulse.leg==patrol.links[2]
        sawReturn=sawReturn or pulse.leg==patrol.links[3]
    end
end
assert(sawApproach and sawOutbound and sawReturn, 'patrol still follows the real closing leg')

assert(Near(route.start[1],54.5) and Near(route.start[3],50),
    'the start position is fixed just beyond the footprint')
local south=geometry.Build(Vector(40,0,50),{Waypoint(40,80)}, {Footprint=true,Physics={SkirtSizeZ=12}})
assert(Near(south.start[1],40) and Near(south.start[3],56.5), 'the perpendicular edge can use the fallback blueprint size')
assert(not geometry.Build(Vector(40,0,50),{Waypoint(41,50)}).start,
    'a waypoint inside the footprint does not create an origin mark')
print('PASS: Rally start clearance and sequential highlight through waypoints')

local function Noop() end
local function Control()
    return {Hide=Noop,Show=Noop,SetRenderPass=Noop,DisableHitTest=Noop,Depth={Set=Noop}}
end
local marks, lines, screenRoute = {}, {}, nil
local function DrawLine(a,b,color,width)
    table.insert(lines,{a=a,b=b,color=color,width=width})
end
local palette = Load(ui .. 'modules/rally/Palette.lua', {})
local sources = {
    ['/lua/maui/group.lua']={Group=Control},
    ['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return 1.25 end,FillParent=Noop},
    ['/lua/ui/uiutil.lua']={UIRP_PostGlow=8},
    ['/mods/ClaretUI/modules/rally/Ledger.lua']={RenderValid=function() return true end},
    ['/mods/ClaretUI/modules/rally/Geometry.lua']=geometry,
    ['/mods/ClaretUI/modules/rally/FerryArrows.lua']=Load(ui .. 'modules/rally/FerryArrows.lua',{math=math50}),
    ['/mods/ClaretUI/modules/rally/Palette.lua']=palette,
    ['/mods/ClaretUI/modules/rally/ScreenLines.lua']={
        Frame=function(_, routes) screenRoute=routes[1]; return true,{} end,
        RetireDeath=Noop,
    },
    ['/mods/ClaretUI/modules/rally/RoleTexture.lua']={
        New=Control,
        Retire=Noop,
        Matches=function() return true end,
        MatchesRaster=function() return true end,
        Publish=function(_, icon, kind, _, color, _, _, box)
            icon._rallyColor=color
            marks[kind]=box
        end,
    },
    ['/mods/ClaretUI/modules/rally/DeathReceipts.lua']={New=function() return {receipts={}} end,Retire=Noop},
}
local zoom=2
local view = {
    Left=function() return 200 end, Top=function() return 100 end,
    Right=function() return 500 end, Bottom=function() return 400 end,
    Project=function(_, p) return {x=p[1]*zoom,y=p[3]*zoom} end,
    Shapes={}, AddShape=function(self, shape, id) self.Shapes[id]=shape end,
    RemoveShape=function(self, id) self.Shapes[id]=nil end,
}
local viewModule = Load(ui .. 'modules/rally/View.lua', {
    table=table50,
    import=function(path) return assert(sources[path],path) end,
    IsDestroyed=function() return false end,
    UI_DrawLine=DrawLine,
    WARN=unexpected,
})
local record = {id=1,domain='LAND',tier='TECH1',geometry=route}
local owner = {
    config={style=2,width=2,opacity=1}, plan={record},
    theme={Colors={canvas='ff000000',accentText='ffffffff'}},
    ledger={records={[1]=record},unknown=0,limited=0}, omitted=0,
    canDraw=function() return true end,
}
local slot = assert(viewModule.Attach(owner,view))
assert(viewModule.Frame(slot,.016,0))
local origin = assert(marks.origin)
assert(math.abs((origin.l+origin.r)/2-(200+54.5*2))<=1 and Near(screenRoute.points[1].x,309),
    'start badge and screen line agree beside the icon at scaled zoom')
assert(Near(screenRoute.points[2].x,360) and Near(screenRoute.points[3].y,260),
    'real waypoints stay in place')
zoom=3
assert(viewModule.Frame(slot,.016,0) and Near((screenRoute.points[1].x-200)/zoom,54.5))
zoom=1
marks={}
assert(viewModule.Frame(slot,.016,0) and not marks.origin and Near((screenRoute.points[1].x-200)/zoom,54.5),
    'zooming out hides a crowded origin badge without relocating the anchor')
zoom=2
assert(viewModule.Frame(slot,.016,0))
owner.config.style=1
local native = assert(viewModule.Attach(owner,view))
native.shape:Render()
assert(#lines==4 and Near(lines[1].a[1],54.5) and Near(lines[1].b[1],80)
    and Near(lines[2].a[1],80) and Near(lines[2].b[3],80),
    'both native line passes start at the displaced point and keep the following waypoints')
print('PASS: rally origin badge and the two line renderers share the inset')

local clock, glints = 0, {}
local textures = sources['/mods/ClaretUI/modules/rally/RoleTexture.lua']
textures.Matches=function() return true end
textures.Publish=function(_, _, _, _, _, _, stage, box)
    if stage=='glint' then table.insert(glints,box) end
end
local screen = Load(ui .. 'modules/rally/ScreenLines.lua', {
    table=table50, math=math50,
    import=function(path) return assert(sources[path],path) end,
    IsDestroyed=function() return false end,
    GetSystemTimeSeconds=function() return clock end,
})
local function Project(p) return {x=200+p[1]*2,y=100+p[3]*2} end
owner.config.flow=true
record.serial=7
local function PaintGlow(time)
    clock,glints=time,{}
    assert(screen.Frame(slot,{screenRoute},200,100,500,400,1.25,Project,false))
    return glints
end
for _,style in ipairs({1,2}) do
    owner.config.style=style
    assert(#PaintGlow(junction*.12)==0, 'highlight cannot paint between the factory and displaced start')
    local incoming=PaintGlow(junction-.04)
    local outgoing=PaintGlow(junction+.04)
    assert(#incoming==1 and (incoming[1].l+incoming[1].r)/2<360
        and #outgoing==1 and (outgoing[1].t+outgoing[1].b)/2>200,
        'both materials paint one visible packet at a time through the turn')
end
print('PASS: screen highlight clears the factory and crosses a turn in both styles')

local rasterBirths=0
local bitmaps={}
local ferryIcon='/textures/ui/common/game/waypoints/ferry_btn_up.dds'
local ferryArrows='/mods/ClaretUI/textures/rally/line-ferry-arrows.png'
local beforeBitmapCreate
local forceTintFailure=false
local tintWarnings=0
local function Property()
    return setmetatable({SetValue=function(self,value) self.value=value end},
        {__call=function(self) return self.value end})
end
local function Bitmap()
    if beforeBitmapCreate then beforeBitmapCreate() end
    rasterBirths=rasterBirths+1
    local bitmap={
        Left=Property(), Top=Property(), Right=Property(), Bottom=Property(),
        Width=Property(), Height=Property(), Depth={Set=Noop}, pass=8,
        SetTiled=Noop, DisableHitTest=Noop,
    }
    function bitmap:SetUV(u0,v0,u1,v1) self.u0,self.v0,self.u1,self.v1=u0,v0,u1,v1 end
    function bitmap:SetColorMask()
        if forceTintFailure then error('unavailable tint') end
    end
    function bitmap:SetTexture(path,border)
        self.texture=path
        local name=path:match('/([^/]+)%.png$')
        local marker=name=='origin' or name=='step' or name=='terminal'
        local side=path:find('line-ribbon-',1,true) and 96 or 64
        local width,height=16,16
        if path==ferryIcon then width,height=128,128
        elseif path==ferryArrows then width,height=1024,1024
        elseif marker then width,height=64,64
        elseif name=='line-ribbon-sheen' then width,height=2048,256
        elseif name:find('-diagonal$') then width,height=1024,1024
        elseif name:find('-horizontal$') then height=side
        elseif name:find('-vertical$') then width=side end
        bitmap.BitmapWidth=function() return width-2*border end
        bitmap.BitmapHeight=function() return height-2*border end
    end
    function bitmap:SetAlpha(alpha) self.alpha=alpha end
    function bitmap:GetAlpha() return self.alpha end
    function bitmap:Hide() self.shown=false end
    function bitmap:Show() self.shown=true end
    function bitmap:SetRenderPass(pass) self.pass=pass end
    function bitmap:Destroy()
        assert(self.alpha==0 and not self.shown and self.pass==0, 'old raster still draws at retirement')
        self.dead=true
    end
    table.insert(bitmaps,bitmap)
    return bitmap
end
local function Destroyed(control) return not control or control.dead end
local roleTexturePath='/mods/ClaretUI/modules/rally/RoleTexture.lua'
sources[roleTexturePath]=Load(ui .. 'modules/rally/RoleTexture.lua',{
    import=function(path) assert(path=='/lua/maui/bitmap.lua'); return {Bitmap=Bitmap} end,
    IsDestroyed=Destroyed,
    WARN=function(message)
        assert(message:find('optional color mask unavailable',1,true),message)
        tintWarnings=tintWarnings+1
    end,
})
local simClock,gamePaused=0,false
local clipped=Load(ui .. 'modules/rally/ScreenLines.lua',{
    import=function(path) return assert(sources[path],path) end,
    IsDestroyed=Destroyed,
    GetSystemTimeSeconds=function() return clock end,
    GetGameTimeSeconds=function() return simClock end,
    SessionIsPaused=function() return gamePaused end,
    table=table50,
})
local routeA=geometry.Build(Vector(10,0,30),{Waypoint(45,30)})
local routeB=geometry.Build(Vector(-50,0,60),{Waypoint(150,60)})
local moving={geometry=routeA}
local crossing={geometry=routeB}
local phase='normal'
local function Camera(p)
    if p[3]==30 then
        if phase=='folded' and Near(p[1],(routeA.start[1]+45)/2) then return {x=220,y=30} end
        if phase=='shallow-fold' and Near(p[1],(routeA.start[1]+45)/2) then return {x=routeA.start[1]-.02,y=30} end
        if phase=='offscreen' then return {x=p[1]-80,y=30} end
        if phase=='large' then return {x=1000000000*p[1],y=30} end
        if phase=='zoom' then return {x=3*p[1],y=30} end
    end
    return {x=p[1],y=p[3]}
end
local function ProjectRoute(rec)
    local g=rec.geometry
    return {record=rec,geometry=g,points={Camera(g.start),Camera(g.markers[2].point)}}
end
local rasterSlot={
    owner={
        config={style=2,width=2,opacity=1,flow=false},theme=owner.theme,canDraw=function() return true end,
        ledger={records={moving=moving,crossing=crossing}},
    },
    layer={},rasterBounds={l=0,t=0,r=100,b=100},strokePools={{},{}},
}
moving.id,crossing.id='moving','crossing'
local function Refresh()
    return clipped.Frame(rasterSlot,{ProjectRoute(moving),ProjectRoute(crossing)},0,0,100,100,1,Camera,false)
end
local center=rasterSlot.strokePools[2]
local legA,legB=routeA.links[1],routeB.links[1]
assert(Refresh())
local old,stable=center[moving][legA],center[crossing][legB]
assert(stable.Left()==0 and stable.Right()==100,'a legitimate crossing with both endpoints offscreen is visible')
local firstBirths=rasterBirths
assert(Refresh() and rasterBirths==firstBirths and center[moving][legA]==old, 'stationary rasters are reused')
phase='offscreen'
assert(Refresh() and old.dead and not center[moving] and center[crossing][legB]==stable,
    'a leaving leg is destroyed without rebinding or retiring its neighbour')
phase='normal'
assert(Refresh())
old=center[moving][legA]
phase='folded'
assert(Refresh() and old.dead and not center[moving] and center[crossing][legB]==stable,
    'finite endpoints cannot draw a segment across a folded perspective projection')
phase='shallow-fold'
assert(Refresh() and not center[moving] and center[crossing][legB]==stable,
    'a pole near one end is rejected even if the midpoint lands a fraction of a pixel outside')
phase='normal'
assert(Refresh())
old=center[moving][legA]
phase='zoom'
assert(Refresh() and old.dead and center[moving][legA]~=old and center[moving][legA].Right()==100,
    'zoom creates a clipped raster after retiring the old geometry')
phase='large'
assert(Refresh() and not center[moving] and center[crossing][legB]==stable,
    'an extreme projection cannot leave a previous stroke or invalidate a good neighbour')
print('PASS: Rally clips real crossings, rejects folded projection, and retires old MAUI rasters')

local markOffset=0
local otherRoute=geometry.Build(Vector(20,0,110),{Waypoint(60,110)})
local activeRoute={id='pan',domain='LAND',geometry=route}
local stationaryRoute={id='stationary',domain='LAND',geometry=otherRoute}
local markerRight=500
local markerView={
    Left=view.Left, Top=view.Top, Right=function() return markerRight end, Bottom=view.Bottom, Shapes={},
    AddShape=view.AddShape,RemoveShape=view.RemoveShape,
    Project=function(_, p)
        return {x=p[1]*2+(p[3]<100 and markOffset or 0),y=p[3]*2}
    end,
}
sources['/lua/maui/group.lua'].Group=function()
    local group=Control()
    function group:Destroy() self.dead=true end
    return group
end
sources['/mods/ClaretUI/modules/rally/ScreenLines.lua'].RetireGlints=Noop
local realMarkerView=Load(ui .. 'modules/rally/View.lua',{
    import=function(path) return assert(sources[path],path) end,
    IsDestroyed=Destroyed,
    UI_DrawLine=DrawLine,
    table=table50,
    WARN=unexpected,
})
local markerOwner={
    config={style=2,width=2,opacity=1},theme=owner.theme,omitted=0,
    ledger={records={pan=activeRoute,stationary=stationaryRoute},unknown=0,limited=0},
    plan={activeRoute,stationaryRoute},canDraw=function() return true end,
}
local markerSlot=assert(realMarkerView.Attach(markerOwner,markerView))
local function MarkersFrame()
    assert(realMarkerView.Frame(markerSlot,.016,0))
end
local function TerminalNear(x,y)
    for _,bitmap in ipairs(bitmaps) do
        if bitmap.texture and bitmap.texture:find('/terminal.png',1,true) and not bitmap.dead
            and math.abs((bitmap.Left()+bitmap.Right())/2-x)<=1
            and math.abs((bitmap.Top()+bitmap.Bottom())/2-y)<=1 then return bitmap end
    end
end
MarkersFrame()
local previous=assert(TerminalNear(360,260))
local neighbour=assert(TerminalNear(320,320))
local stationaryBirths=rasterBirths
MarkersFrame()
assert(rasterBirths==stationaryBirths and TerminalNear(360,260)==previous, 'unchanged waypoints keep their bitmap')
beforeBitmapCreate=function()
    assert(previous.dead and previous.pass==0 and previous.alpha==0,
        'the old waypoint must be deactivated before its replacement is created')
end
markOffset=25
MarkersFrame()
beforeBitmapCreate=nil
assert(previous.dead and not TerminalNear(360,260), 'camera pan cannot leave a marker in its original place')
local moved=assert(TerminalNear(385,260))
assert(TerminalNear(320,320)==neighbour, 'a stationary waypoint keeps its own bitmap during reprojection')
markOffset=500
MarkersFrame()
assert(moved.dead and TerminalNear(320,320)==neighbour, 'offscreen pins retire without disturbing other routes')
markOffset=0
MarkersFrame()
assert(TerminalNear(360,260)~=previous and TerminalNear(360,260)~=nil, 'returning pins have one fresh bitmap')
forceTintFailure=true
markOffset=25
MarkersFrame()
assert(neighbour.dead and tintWarnings==1 and TerminalNear(320,320).texture:find('/fallback/',1,true),
    'a switch to baked textures retires a retained marker before rebinding its material')
forceTintFailure=false
markerRight=206
markOffset=-160
MarkersFrame()
local cropped=assert(TerminalNear(203,260))
local u0=cropped._rallyU0
markOffset=-158
MarkersFrame()
local recropped=assert(TerminalNear(203,260))
assert(cropped.dead and recropped._rallyU0~=u0 and recropped.Left()==200 and recropped.Right()==206,
    'a UV-only crop change retires the old bitmap even when its screen bounds match')
realMarkerView.Destroy(markerSlot)
assert(markerSlot.layer.dead and recropped.pass==0 and recropped.alpha==0 and not recropped.shown,
    'teardown silences marker children before the owning layer is destroyed')
local reentrantSlot=assert(realMarkerView.Attach(markerOwner,markerView))
beforeBitmapCreate=function()
    beforeBitmapCreate=nil
    realMarkerView.Destroy(reentrantSlot)
end
assert(not realMarkerView.Frame(reentrantSlot,.016,0) and bitmaps[#bitmaps].dead and not bitmaps[#bitmaps].shown,
    'a bitmap created across native teardown is retired without being published')
print('PASS: camera movement retires old waypoint bitmaps before drawing replacements')

local units={}
local ledgerModule=Load(ui .. 'modules/rally/Ledger.lua',{
    table=table50,IsDestroyed=Destroyed,GetUnitById=function(id) return units[id] end,
})
local function Order(kind,x,z,y)
    return {type=kind,position=Vector(x,y or 0,z)}
end
local function Unit(id,army,categories,queue)
    local unit={queue=queue}
    function unit:GetEntityId() return id end
    function unit:GetArmy() return army end
    function unit:IsInCategory(category) return categories[category]==true end
    function unit:IsDead() return self.dead==true end
    function unit:GetInterpolatedPosition() return Vector(10,0,10) end
    function unit:GetBlueprint() return {} end
    function unit:GetCommandQueue() return self.queue end
    units[id]=unit
    return unit
end
local function PatrolQueue(count)
    local queue={Order('Move',20,20)}
    for i=1,count do
        table.insert(queue,Order('Patrol',i+20,30))
        table.insert(queue,Order('Move',i+20,40))
    end
    return queue
end
local factory=Unit(1,1,{FACTORY=true,STRUCTURE=true},PatrolQueue(8))
local transport=Unit(2,1,{TRANSPORTATION=true},{Order('Ferry',20,40,4),Order('Ferry',65,45),Order('Ferry',65,80)})
local other=Unit(3,1,{TRANSPORTATION=true},{Order('Ferry',20,40,4),Order('Ferry',50,90)})
local enemy=Unit(4,2,{TRANSPORTATION=true},{Order('Ferry',20,40,4),Order('Ferry',80,70)})
local fleet=ledgerModule.New(1)
for _,unit in ipairs({factory,transport,enemy}) do ledgerModule.Observe(fleet,unit) end
local record=fleet.records[1]
ledgerModule.Sample(fleet)
assert(fleet.routes[1]==record and #record.queue==17 and fleet.patrolLimited==0, 'eight Patrol orders need not be consecutive')
record.geometry=geometry.Build(record.origin,record.queue)
factory.queue=PatrolQueue(9)
ledgerModule.Sample(fleet)
assert(fleet.patrolLimited==1 and fleet.unknown==0 and fleet.limited==0 and not fleet.routes[1]
    and not record.geometry and not record.queue, 'the ninth Patrol order suppresses the entire route without an unavailable warning')
factory.queue=PatrolQueue(8)
ledgerModule.Sample(fleet)
assert(fleet.routes[1]==record and fleet.patrolLimited==0, 'shortening the queue restores its whole route')

factory.queue={Order('Move',20,20),Order('TransportLoadUnits',20,40)}
table.insert(transport.queue,Order('Move',90,90))
ledgerModule.Sample(fleet)
assert(fleet.transportCount==1 and #record.queue==4 and fleet.ferry.loadOrders==1 and fleet.ferry.joined==1,
    'the stock beacon load order uses the exact pickup in a known own transport’s Ferry prefix')
assert(record.queue[1].kind=='Move' and record.queue[2].kind=='Ferry'
    and Near(record.queue[2].position[2],0) and Near(record.queue[4].position[3],80)
    and factory.queue[2].type=='TransportLoadUnits', 'exclude the unrelated tail without changing the engine queue or duplicating the pickup')
local ferryGeometry=geometry.Build(record.origin,record.queue)
local patrolColor=select(2,palette.Style(owner.theme.Colors,'LAND','Patrol'))
local ferryRole,ferryColor=palette.Style(owner.theme.Colors,'LAND',ferryGeometry.links[3].kind)
assert(ferryRole=='ferry' and ferryColor~=patrolColor
    and select(2,palette.Style(owner.theme.Colors,'LAND',ferryGeometry.markers[5].command))==ferryColor,
    'ferry line and terminal share a distinct violet role, not the patrol palette')
factory.queue={Order('TransportLoadUnits',20.01,40)}
ledgerModule.Sample(fleet)
assert(not record.queue and fleet.ferry.loadOrders==1 and fleet.ferry.joined==0
    and fleet.queueFaults['command-TransportLoadUnits']==1, 'a load elsewhere is not reinterpreted as a ferry')
factory.queue={Order('Guard',20,40)}
ledgerModule.Sample(fleet)
assert(#record.queue==3 and record.queue[1].kind=='Ferry', 'the existing exact Guard join still works')
factory.queue={Order('Move',20.01,40)}
ledgerModule.Sample(fleet)
assert(#record.queue==1 and record.queue[1].kind=='Move', 'a nearby waypoint must not infer a pickup')
factory.queue={Order('Move',20,40)}
ledgerModule.Sample(fleet)
assert(#record.queue==3 and record.queue[1].kind=='Ferry', 'an exact Move pickup also connects')
factory.queue={Order('Ferry',20,40)}
ledgerModule.Sample(fleet)
assert(#record.queue==3, 'a lone explicit Ferry pickup can also extend into the transport route')
factory.queue={Order('Move',20,40)}
ledgerModule.Observe(fleet,other)
ledgerModule.Sample(fleet)
assert(#record.queue==1 and record.queue[1].kind=='Move', 'conflicting routes at one pickup do not connect')
other.dead=true
transport.queue={Order('Move',15,15),Order('Ferry',20,40),Order('Ferry',50,80)}
ledgerModule.Sample(fleet)
assert(#record.queue==1 and fleet.transportCount==1, 'a pending ferry is not an active route')
factory.queue={Order('Ferry',20,40),Order('Ferry',60,60)}
ledgerModule.Sample(fleet)
assert(#record.queue==2 and record.queue[1].kind=='Ferry', 'explicit Ferry commands need no transport join')
print('PASS: whole-route Patrol cap and violet Ferry queues with safe pickup matching')

markerRight=500
markOffset=0
sources['/mods/ClaretUI/modules/rally/ScreenLines.lua'].Frame=clipped.Frame
local ferryRecord={id='ferry',serial=7,domain='LAND',tier='TECH3',geometry=ferryGeometry}
local function ArrowAt(slot,x,y)
    for _,c in pairs(slot.strokePools[2][ferryRecord]) do
        if c.texture==ferryArrows and c.shown and not c.dead
            and c.Left()<=x and x<c.Right() and c.Top()<=y and y<c.Bottom() then return c end
    end
    error('missing Ferry arrows at '..x..','..y)
end
local function FerryPins(slot)
    local pins=slot.icons[ferryRecord]
    assert(pins[3].texture==ferryIcon and pins[4].texture==ferryIcon and pins[5].texture==ferryIcon
        and pins[5].Width()>pins[3].Width() and pins[2].texture~=ferryIcon,
        'stock Ferry pickup, intermediate and larger destination icons only on the Ferry section')
    return pins[5]
end
local compactOwner={
    alpha=.1,config={style=2,width=2,opacity=.45,flow=true},theme=owner.theme,omitted=0,
    ledger={records={ferry=ferryRecord},unknown=2,limited=0},plan={ferryRecord},canDraw=function() return true end,
}
clock,simClock=1,1
local compact=assert(realMarkerView.Attach(compactOwner,markerView,true))
assert(realMarkerView.Frame(compact,.016,0) and compact.backend=='screen' and not compact.status)
assert(not next(compact.glintRecords) and not compact.strokePools[3], 'minimap has neither flow animation nor a flow pool')
local miniTerminal=FerryPins(compact)
local miniLine=ArrowAt(compact,330,225)
local miniV=miniLine.v0
assert(miniTerminal.Width()==palette.MarkerSize('ferry-terminal',1.25,true) and miniTerminal.alpha==1
    and miniLine.alpha==1 and miniLine.v1>miniV and ArrowAt(compact,285,185).alpha==1
    and not compact.strokePools[1][ferryRecord][ferryGeometry.links[4]],
    'full-opacity minimap icons and directional arrows without a shadow stroke')
compact.noTint=true
clock,simClock=1.1,1.1
assert(realMarkerView.Frame(compact,.016,0))
assert(ArrowAt(compact,330,225)==miniLine and miniLine.v0==miniV and FerryPins(compact)==miniTerminal,
    'minimap arrows stay still and Ferry art survives tint fallback without retargeting the controls')
realMarkerView.Destroy(compact)
assert(compact.layer.dead and miniTerminal.pass==0 and miniLine.pass==0,
    'minimap frame silences its own markers and lines before destroying their layer')
compactOwner.ledger.unknown=0
for _,style in ipairs({1,2}) do
    compactOwner.config.style,compactOwner.config.flow=style,true
    compactOwner.plan={ferryRecord}
    clock,simClock,gamePaused=1,1,false
    local worldSlot=assert(realMarkerView.Attach(compactOwner,markerView))
    if style==1 then
        lines={}
        worldSlot.shape:Render()
        assert(#lines==4,'only the ordinary TECH3 approach keeps its native rails')
        for _,line in ipairs(lines) do assert(line.b==ferryGeometry.links[1].b) end
    end
    assert(realMarkerView.Frame(worldSlot,.016,0))
    local arrow=ArrowAt(worldSlot,330,225)
    local v=arrow.v0
    assert(arrow.v1>v and Near(arrow.alpha,.045) and Near(FerryPins(worldSlot).alpha,.045)
        and Near(ArrowAt(worldSlot,285,185).alpha,.045) and not next(worldSlot.glintRecords),
        'Ferry arrows and stock icons respect world opacity and fade without a second highlight')
    clock=1.04
    assert(realMarkerView.Frame(worldSlot,.04,0))
    assert(ArrowAt(worldSlot,330,225)==arrow and arrow.v0<v,
        'arrows scroll toward the lower destination between simulation ticks on the same bitmap')
    v=arrow.v0
    gamePaused,clock=true,1.08
    assert(realMarkerView.Frame(worldSlot,.04,0) and arrow.v0==v,'pause freezes the Ferry animation')
    gamePaused,compactOwner.config.flow=false,false
    assert(realMarkerView.Frame(worldSlot,.016,0))
    v=ArrowAt(worldSlot,330,225).v0
    clock,simClock=1.2,1.2
    assert(realMarkerView.Frame(worldSlot,.016,0) and ArrowAt(worldSlot,330,225)==arrow and arrow.v0==v,
        'turning off the moving highlight keeps stationary Ferry arrows')
    compactOwner.plan={}
    assert(realMarkerView.Frame(worldSlot,.016,0) and arrow.dead and not next(worldSlot.strokePools[2]),
        'removing the route retires its arrow batches even on the native backend with flow off')
    realMarkerView.Destroy(worldSlot)
end
print('PASS: native and Ribbon Ferry motion, stationary minimap, stock waypoints and tint fallback')

local focus,shift,nativeBusy=1,false,false
local parent,driver,beat,graphWatch={}
local attached={}
local function WorldView()
    return {IsHidden=function(self) return self.hidden==true end}
end
local left,right,mini,display=WorldView(),WorldView(),WorldView(),WorldView()
local world={viewLeft=left,viewRight=right}
local minimap={controls={displayGroup=display,miniMap=mini}}
local runtimeGraph={
    ClaretUIRallyWatchGraph=function(fn) graphWatch=fn;return function() graphWatch=nil end end,
    ClaretUIRallyGraphBusy=function() return nativeBusy end,
    ClaretUIRallyGraphReason=function() return 'shown' end,
}
local fakeView={
    Attach=function(owner,view,compactView)
        assert(not attached[view])
        local slot={owner=owner,view=view,minimap=compactView}
        attached[view]=slot
        return slot
    end,
    Owns=function(slot) return attached[slot.view]==slot end,
    Destroy=function(slot) attached[slot.view]=nil end,
    Frame=function(slot)
        slot.lastPlan=slot.owner.plan
        return true
    end,
    HasDeath=function() return false end,HasNativeDraw=function() return false end,
}
local runtimePaths={
    ['/mods/ClaretUI/modules/rally/Ledger.lua']=ledgerModule,
    ['/mods/ClaretUI/modules/rally/Geometry.lua']=geometry,
    ['/mods/ClaretUI/modules/rally/View.lua']=fakeView,
    ['/mods/ClaretUI/modules/rally/Settings.lua']=settings,
    ['/lua/maui/group.lua']={Group=function()
        driver={DisableHitTest=Noop,Destroy=Noop,SetNeedsFrameUpdate=Noop}
        return driver
    end},
    ['/lua/maui/layouthelpers.lua']={SetDimensions=Noop,AtLeftTopIn=Noop},
    ['/lua/ui/game/gamemain.lua']={
        OriginalFocusArmy=1,GetGameParent=function() return parent end,
        ObserveSelection={AddObserver=Noop},
        AddBeatFunction=function(fn) beat=fn end,RemoveBeatFunction=function() beat=nil end,
    },
    ['/lua/ui/game/worldview.lua']=world,
    ['/lua/ui/game/minimap.lua']=minimap,
    ['/lua/ui/game/commandgraph.lua']=runtimeGraph,
}
local runtime=Load(ui .. 'modules/rally/Runtime.lua',{
    import=function(path) return assert(runtimePaths[path],path) end,table=table50,
    GetFocusArmy=function() return focus end,IsDestroyed=Destroyed,
    SessionIsReplay=function() return false end,IsObserver=function() return false end,
    IsKeyDown=function() return shift end,
    GetSelectedUnits=function() return {factory} end,GetIdleFactories=function() return {} end,
    AddOnSyncCallback=Noop,RemoveOnSyncCallback=Noop,LOG=Noop,WARN=unexpected,
})
local function Option(value) return {Get=function() return value end} end
local runtimeOptions={opacity=Option(70),style=Option(1),flow=Option(true),width=Option(2)}
local minimapShown,minimapChanged=true
local minimapOption={
    Get=function() return minimapShown end,
    OnChanged={
        Add=function(_,fn) minimapChanged=fn end,
        Remove=function(_,fn) assert(minimapChanged==fn);minimapChanged=nil end,
    },
}
local runtimeHost=lifecycle.Create(function(scope)
    runtime.Start(scope,runtimeOptions,owner.theme,{Text=function(key) return key end},nil,minimapOption)
end,unexpected)
assert(runtimeHost:SetEnabled(true))
local function Frame() driver:OnFrame(.16) end
Frame()
assert(attached[left] and attached[right] and attached[mini].minimap
    and not attached[left].minimap and attached[left].lastPlan==attached[mini].lastPlan,
    'minimap consumes the same admitted route plan as the world views')
local oldLeft=attached[left]
minimapShown=false
minimapChanged()
assert(not attached[mini] and attached[left]==oldLeft, 'the option retires the minimap immediately')
Frame()
assert(not attached[mini], 'the stock minimap can stay open with routes disabled there')
minimapShown=true
minimapChanged()
Frame()
assert(attached[mini] and attached[left]==oldLeft, 'reenabling restores only the minimap layer')
display.hidden=true
Frame()
assert(not attached[mini] and attached[left]==oldLeft, 'hiding the stock window retires only its overlay')
display.hidden=false
local replacement=WorldView()
minimap.controls.miniMap=replacement
Frame()
assert(not attached[mini] and attached[replacement], 'new stock minimap attaches with the current plan')
nativeBusy=true
graphWatch()
assert(not next(attached), 'native waypoint editing retires every overlay immediately')
factory.queue=PatrolQueue(9)
nativeBusy=false
graphWatch()
Frame()
assert(not next(attached), 'no view gets a plan or warning for a Patrol queue over the cap')
factory.queue=PatrolQueue(8)
beat()
Frame()
assert(attached[left] and attached[right] and attached[replacement], 'every view restores the route at eight Patrol waypoints')
focus=2
Frame()
assert(not next(attached), 'focus loss also retires the minimap without touching the stock window')
runtimeHost:Destroy()
assert(not graphWatch and not beat and not minimapChanged)
print('PASS: shared route admission and minimap lifecycle across editor, window recreation, and focus loss')
