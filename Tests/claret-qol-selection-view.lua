-- HQ-N3: The stock map split calls the installed CreateMainWorldView export.
-- The factory, game input and MAUI controls are synthetic; the QoL controller is real.
table.getn=table.getn or function(t) return #t end
local allControls, warnings={},{}
local world={viewLeft=false,viewRight=false}
local down,mouseX,mouseY=false,0,0
local reads,projects,factoryCalls=0,0,0
local duringFactory
local function metric(initial)
    return setmetatable({value=initial,Set=function(self,value) self.value=value end},
        {__call=function(self) if type(self.value)=='function' then return self.value() end; return self.value end})
end
local function control(parent,kind)
    local c={parent=parent,kind=kind,children={},Left=metric(0),Right=metric(800),Top=metric(0),Bottom=metric(600),
        Width=metric(0),Height=metric(0),Depth=metric(0)}
    if parent then parent.children[#parent.children+1]=c end
    allControls[#allControls+1]=c
    function c:DisableHitTest() self.passive=true end
    function c:EnableHitTest() self.passive=false end
    function c:SetNeedsFrameUpdate(on) self.awake=on end
    function c:Hide() self.hidden=true end
    function c:Show() self.hidden=false end
    function c:IsHidden() return self.hidden end
    function c:IsInputLocked() return false end
    function c:SetTexture() end
    function c:SetUV() end
    function c:Destroy()
        if self.destroyed then return end
        self.destroyed=true
        if self.OnDestroy then self:OnDestroy() end
        for _,child in ipairs(self.children) do child:Destroy() end
    end
    return c
end
local function view(offset)
    local v=control(nil,'view')
    v.Left:Set(offset); v.Right:Set(offset+800)
    v.original=function(self,event)
        assert(self==v and not self.destroyed,'forward to the correct live native handler')
        self.forwarded=(self.forwarded or 0)+1
        return event.handled==true
    end
    v.HandleEvent=v.original
    function v:Project(position)
        assert(not self.destroyed,'never project through a destroyed view')
        projects=projects+1
        return {x=position[1],y=position[2]}
    end
    return v
end
local factoryResult={}
local function stock(parent,left,right)
    factoryCalls=factoryCalls+1
    if left=='unchanged' then return factoryResult end
    if left=='fail-before' then error('stock before replacement',0) end
    if duringFactory then duringFactory('before') end
    if world.viewLeft then world.viewLeft:Destroy() end
    if world.viewRight then world.viewRight:Destroy() end
    world.viewLeft,world.viewRight=false,false
    if left=='fail-after' then error('stock after replacement',0) end
    world.viewLeft=view(right and 100 or 0)
    if right then world.viewRight=view(900) end
    if duringFactory then duringFactory('published') end
    if left=='fail-published' then error('stock after publication',0) end
    return factoryResult
end
world.CreateMainWorldView=stock
stock(nil,'single')
local function option(value)
    local o={value=value,listeners={}}
    o.OnChanged={Add=function(_,f) assert(not o.listeners[f]); o.listeners[f]=true end,
        Remove=function(_,f) assert(o.listeners[f],'remove only an owned listener'); o.listeners[f]=nil end}
    function o:Get() return self.value end
    function o:Set(n) self.value=n; for f in pairs(self.listeners) do f() end end
    return o
end
local options={selectionBoxMethod=option('wheel'),selectionBoxLeft=option('air'),selectionBoxLandFirst=option(true)}
local game={}
local env=setmetatable({
    import=function(path)
        if path=='/lua/ui/game/worldview.lua' then return world end
        if path=='/lua/ui/game/gamemain.lua' then return game end
        if path=='/lua/ui/game/commandmode.lua' then return {GetCommandMode=function() return {false} end} end
        if path=='/lua/maui/group.lua' then return {Group=function(parent)
            return control(parent,parent.kind=='owner' and 'driver' or 'sensor')
        end} end
        if path=='/lua/maui/bitmap.lua' then return {Bitmap=function(parent) return control(parent,'icon') end} end
        if path=='/lua/maui/layouthelpers.lua' then return {GetPixelScaleFactor=function() return 1 end} end
        error(path)
    end,
    IsDestroyed=function(x) return x and x.destroyed end,
    IsKeyDown=function(code) return code==1 and down end,
    GetInputCapture=function() return false end,
    GetFocusArmy=function() return 1 end,
    GetRolloverInfo=function() end,
    GetMouseScreenPos=function() reads=reads+1; return {mouseX,mouseY} end,
    GetIdleEngineers=function() return {} end,
    GetUnitById=function() end, UnitData={},
    WARN=function(message) warnings[#warnings+1]=message end, LOG=function() end,
},{__index=_G})
assert(loadfile('../mods/ClaretQoL/modules/SelectionBox.lua','t',env))()
local land={IsInCategory=function(_,category) return category=='MOBILE' or category=='LAND' end,
    GetInterpolatedPosition=function() return {210,150} end}
local air={IsInCategory=function(_,category) return category=='MOBILE' or category=='AIR' end,
    GetInterpolatedPosition=function() return {205,155} end}
local roster={land,air}
local function CountLive(kind)
    local count=0
    for _,c in ipairs(allControls) do if c.kind==kind and not c.destroyed then count=count+1 end end
    return count
end
local function ListenerCount(expected)
    for _,op in pairs(options) do
        local count=0; for _ in pairs(op.listeners) do count=count+1 end
        assert(count==expected,'exact option subscription count')
    end
end
local function Press(v)
    mouseX,mouseY,down=v.Left()+100,100,true
    return v:HandleEvent({Type='ButtonPress',MouseX=mouseX,MouseY=mouseY,Modifiers={Left=true}})
end
local function Scroll(v)
    mouseX,mouseY=v.Left()+210,160
    return v:HandleEvent({Type='WheelRotation',WheelRotation=120,WheelDelta=120,
        MouseX=mouseX,MouseY=mouseY,Modifiers={Left=true}})
end
local function Drag(box,v)
    assert(not Press(v) and Scroll(v),'the active primary consumes wheel only during a box')
    down=false
    local gesture=assert(box.Take(),'consume one current release')
    local filtered=assert(box.Apply(roster,gesture),'current primary applies the captured domain')
    assert(#filtered==1 and filtered[1]==air,'the chosen air domain is retained')
    assert(not box.Take(),'release is consumed only once')
    return gesture
end
-- Use the gameplay entry point here. A constant "not blocked" stub would miss
-- the launcher that stays open after the settings panel is dismissed.
local menuOpen,capturing=false,false
local startStars,groupBlocked,allowDoubleClick
local modOptions=setmetatable({selectionSkipAssist=option(true)},{__index=options})
local core={
    HasCapability=function() return true end,
    IsMenuOpen=function() return menuOpen end,
    IsKeyCaptureActive=function() return capturing end,
    APIv1={Localization={Register=function() return true end},RegisterFeature=function(id,start)
        if id=='claretqol.assist_stars' then startStars=start end
        return true
    end},
}
local main=setmetatable({
    ReUI={Require=function() end,ClaretCore=core,Options={Mods={ClaretQoL=modOptions}}},
    import=function(path)
        if path=='/mods/ClaretQoL/modules/SelectionBox.lua' then return env end
        if path=='/mods/ClaretCore/modules/OfficialModules.lua' then return {RegisterQoL=function() return true end} end
        if path=='/mods/ClaretQoL/modules/Localization.lua' then return {Strings={}} end
        if path=='/mods/ClaretQoL/modules/SelectionLockFilter.lua' then return {FilterMixed=function() end} end
        if path=='/mods/ClaretQoL/modules/SmartSelectionPolicy.lua' then return {
            InstallAssistClick=function(_,allowed) allowDoubleClick=allowed end,
            CreateBuilder=function() return {} end,
        } end
        if path=='/mods/ClaretQoL/modules/AssistStars.lua' then return {
            Start=function(scope,opts,localization,blocked) groupBlocked=blocked end,
        } end
        if path:match('/MixedEngineerAssist.lua$') or path:match('/StartupFactory.lua$') then
            return {Install=function() return function() end end}
        end
        error(path)
    end,
},{__index=env})
assert(loadfile('../mods/ClaretQoL/Main.lua','t',main))()
local owner=control(nil,'owner')
local box=assert(main.Main(false).BuilderSelectionV1.AttachBox(owner))
local old=world.viewLeft
ListenerCount(1)
Drag(box,old)
menuOpen=true
startStars({})
assert(not groupBlocked() and allowDoubleClick(),'a visible menu permits both assist actions over the map')
modOptions.selectionSkipAssist:Set(false)
assert(not allowDoubleClick(),'the assist option still controls double-click')
modOptions.selectionSkipAssist:Set(true)
options.selectionBoxMethod:Set('direction')
assert(not Press(old))
mouseX,down=10,false
local direction=assert(box.Take(),'the visible Claret menu must not suppress a world drag after editing options')
local result=assert(box.Apply(roster,direction))
assert(#result==1 and result[1]==air,'the next leftward drag uses the new method')
options.selectionBoxMethod:Set('wheel')
Drag(box,old)
capturing=true
assert(groupBlocked() and not allowDoubleClick(),'key capture blocks both assist actions')
assert(not Press(old) and not Scroll(old),'key capture still blocks a new box')
down=false; assert(not box.Take())
capturing=false
assert(not groupBlocked() and allowDoubleClick(),'ending capture restores assist actions without closing Claret')
Drag(box,old)
menuOpen=false
local stale=Drag(box,old)
assert(box.IsCurrentGesture(stale,roster),'the captured gesture is current before replacement')
assert(CountLive('sensor')==5 and CountLive('driver')==1)
assert(not Press(old) and Scroll(old),'arm old drag before rebuilding')
duringFactory=function(phase)
    down=false
    assert(not box.Take() and not box.Apply(roster,stale),'never apply or consume a release during factory replacement')
    if phase=='published' then
        assert(world.viewLeft.HandleEvent==world.viewLeft.original,'do not install into a half-created view')
    end
end
assert(world.CreateMainWorldView(nil,'left','right')==factoryResult,'preserve prior factory result')
duringFactory=nil
local left,right=world.viewLeft,world.viewRight
assert(old.destroyed and left~=old and right.HandleEvent==right.original)
assert(left.HandleEvent~=left.original,'replacement primary must immediately receive the box handler')
assert(CountLive('sensor')==0 and CountLive('driver')==1,'retire old controls while waiting for the new drag')
ListenerCount(1)
down=false
assert(not box.Take(),'old held drag cannot attach to a new view')
local beforeReads,beforeProjects=reads,projects
assert(not box.Apply(roster,stale) and not box.IsCurrentGesture(stale,roster) and not box.MissingSACUsV2(stale,roster),
    'a queued old release cannot use the new projection or cursor')
assert(reads==beforeReads and projects==beforeProjects)
assert(not Press(right) and not Scroll(right),'right-view input stays native')
down=false; assert(not box.Take(),'right-view release is not a primary gesture')
Drag(box,left)
assert(CountLive('sensor')==5)
for i=1,3 do
    local previous=world.viewLeft
    local split=i~=2 and 'right' or nil
    assert(world.CreateMainWorldView(nil,'left',split)==factoryResult)
    assert(previous.destroyed and CountLive('driver')==1 and CountLive('sensor')==0)
    ListenerCount(1)
    Drag(box,world.viewLeft)
end
local current=world.viewLeft
local sameHandler=current.HandleEvent
local sameCount=#allControls
assert(not Press(current) and Scroll(current))
assert(world.CreateMainWorldView(nil,'unchanged')==factoryResult)
assert(current.HandleEvent==sameHandler and #allControls==sameCount,'same view does not recreate controls')
down=false; assert(box.Take(),'same-view operation does not cancel the live gesture')
local ok,why=pcall(world.CreateMainWorldView,nil,'fail-before')
assert(not ok and why=='stock before replacement' and current==world.viewLeft and current.HandleEvent==sameHandler)
ok,why=pcall(world.CreateMainWorldView,nil,'fail-after')
assert(not ok and why=='stock after replacement' and not world.viewLeft)
assert(CountLive('driver')==0 and CountLive('sensor')==0)
ListenerCount(0)
assert(world.CreateMainWorldView(nil,'single')==factoryResult)
ListenerCount(1); Drag(box,world.viewLeft)
ok,why=pcall(world.CreateMainWorldView,nil,'fail-published')
local failedView=world.viewLeft
assert(not ok and why=='stock after publication' and failedView)
assert(failedView.HandleEvent==failedView.original and CountLive('driver')==0,'failed published view remains unbound')
assert(not Press(failedView) and not Scroll(failedView)); down=false
assert(not box.Take() and not box.Apply(roster,stale) and CountLive('driver')==0,'no lazy attach to failed view')
ListenerCount(0)
assert(world.CreateMainWorldView(nil,'one-more')==factoryResult)
ListenerCount(1); Drag(box,world.viewLeft)

-- A later wrapper is not ours to overwrite. Calls through retained wrappers
-- after teardown must only reach their captured native predecessor.
local capturedFactory=world.CreateMainWorldView
local function foreignFactory(parent,a,b) return capturedFactory(parent,a,b) end
world.CreateMainWorldView=foreignFactory
current=world.viewLeft
local capturedHandler=current.HandleEvent
local function foreignHandler(self,event) return capturedHandler(self,event) end
current.HandleEvent=foreignHandler
box.Destroy(); box.Destroy()
assert(world.CreateMainWorldView==foreignFactory and current.HandleEvent==foreignHandler)
ListenerCount(0)
assert(CountLive('driver')==0 and CountLive('sensor')==0)
assert(not Press(current) and not Scroll(current),'late handler only forwards native input')
down=false
local calls=factoryCalls
assert(world.CreateMainWorldView(nil,'single')==factoryResult and factoryCalls==calls+1)
assert(world.viewLeft.HandleEvent==world.viewLeft.original and CountLive('driver')==0)
assert(not box.Take() and #warnings==0)

-- Fresh owner destroyed normally: release the factory hook if still owned.
world.CreateMainWorldView=stock
local lastOwner=control(nil,'owner')
world.viewLeft:Destroy(); world.viewLeft=false
local late=assert(env.Create(lastOwner,options,function() return false end))
assert(CountLive('driver')==0)
assert(world.CreateMainWorldView(nil,'single')==factoryResult)
Drag(late,world.viewLeft)
lastOwner.OnDestroy=function() late.Destroy() end
lastOwner:Destroy()
assert(world.CreateMainWorldView==stock and world.viewLeft.HandleEvent==world.viewLeft.original)
ListenerCount(0)
assert(CountLive('driver')==0 and CountLive('sensor')==0)
-- Replacement acquisition must roll back even when a subscription is installed
-- and only then throws. The native factory succeeds; our optional input retires.
local faultOwner=control(nil,'owner')
local fault=assert(env.Create(faultOwner,options,function() return false end))
local signal=options.selectionBoxLandFirst.OnChanged
local originalAdd=signal.Add
signal.Add=function(self,callback)
    originalAdd(self,callback)
    error('injected listener failure after registration',0)
end
assert(world.CreateMainWorldView(nil,'new','right')==factoryResult)
signal.Add=originalAdd
assert(world.CreateMainWorldView==stock and world.viewLeft.HandleEvent==world.viewLeft.original,
    'an incomplete replacement cannot keep an input hook')
assert(CountLive('driver')==0 and CountLive('sensor')==0,'rollback the incomplete controller')
ListenerCount(0)
assert(not fault.Take() and #warnings>0)
fault.Destroy()

-- Independent cleanup steps still run if one removal reports failure.
local cleanupOwner=control(nil,'owner')
local cleanup=assert(env.Create(cleanupOwner,options,function() return false end))
Drag(cleanup,world.viewLeft)
local originalRemove=signal.Remove
signal.Remove=function(self,callback)
    originalRemove(self,callback)
    error('injected failure after removal',0)
end
assert(world.CreateMainWorldView(nil,'normal')==factoryResult)
signal.Remove=originalRemove
assert(world.CreateMainWorldView==stock and world.viewLeft.HandleEvent==world.viewLeft.original)
assert(CountLive('driver')==0 and CountLive('sensor')==0)
ListenerCount(0)
cleanup.Destroy()
print('PASS: QoL primary view replacement, old gesture ownership, native split/unsplit and teardown')
