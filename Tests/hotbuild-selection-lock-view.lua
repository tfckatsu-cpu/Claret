local controls = {}
local function Property(initial)
    local v = initial
    return setmetatable({Set = function(_, x) v = x end},
        {__call = function() if type(v) == 'function' then return v() end; return v end})
end
local function Control(parent)
    local c = {parent = parent, Left = Property(0), Right = Property(200),
        Top = Property(0), Bottom = Property(100), Depth = Property(0),
        Width = Property(200), Height = Property(100)}
    function c:DisableHitTest() self.inert = true end
    function c:SetSolidColor(color) self.color = color end
    function c:SetTexture(texture) self.texture = texture end
    function c:SetAlpha(alpha) self.alpha = alpha end
    function c:SetNeedsFrameUpdate(on) self.updating = on end
    function c:Hide() self.hidden = true end
    function c:Show() self.hidden = false end
    function c:IsHidden() return self.hidden end
    function c:Destroy()
        if self.destroyed then return end
        self.destroyed = true
        if self.OnDestroy then self:OnDestroy() end
    end
    table.insert(controls, c)
    return c
end
local owner, view = Control(), Control()
local previousReturn, previousCalls, clicks, visits, failures, projection = nil, 0, 0, 0, 0, 0
local focus, focusListeners = 1, {}
local markerVisible, clickFailure, updateFailure, willConsume = true, false, false, true
local markerPosition = {40, 0, 70}
local function Previous()
    previousCalls = previousCalls + 1
    return previousReturn
end
view.HandleEvent = Previous
view.Left:Set(100)
view.Right:Set(500)
function view:Project(p) projection = projection + 1; return {x=p[1], y=p[3]} end
local world = {viewLeft = view}
local gameMain = {gameUIHidden = false}
local deps = {
    ['/lua/maui/group.lua'] = {Group = Control},
    ['/lua/maui/bitmap.lua'] = {Bitmap = Control},
    ['/lua/maui/layouthelpers.lua'] = {GetPixelScaleFactor = function() return 1.5 end},
    ['/lua/ui/game/worldview.lua'] = world,
    ['/mods/ClaretCore/modules/Theme.lua'] = {Colors = {warning='gold', canvas='dark'}, Metrics = {secondaryText=14}},
}
local fade = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/MarkerFade.lua', 't', fade), 'load marker fade')()
deps['/mods/ClaretCore/modules/MarkerFade.lua'] = fade
local env = setmetatable({
    import = function(path) return deps[path] end,
    IsDestroyed = function(c) return c.destroyed end,
    GetFocusArmy = function() return focus end,
    AddOnSyncHashedCallback = function(cb,cat,id)
        assert(cat=='FocusArmyChanged' and not focusListeners[id]);focusListeners[id]=cb
    end,
    RemoveOnSyncHashedCallback = function(cat,id)
        assert(cat=='FocusArmyChanged' and focusListeners[id]);focusListeners[id]=nil
    end,
}, {__index=_G})
env._G=env
local loaded, loadError = loadfile('../mods/ClaretHotbuild/modules/SelectionLockView.lua', 't', env)
assert(loaded, loadError or 'selection lock view loads')
loaded()
local lock = {
    HasLocks = function() return markerVisible and focus==1 end,
    CanFade = function() return focus==1 end,
    FocusChanged = function() end,
    DoubleClick = function()
        clicks = clicks + 1
        if clickFailure then error('test click failure') end
        return willConsume
    end,
    Visit = function(_, callback)
        visits = visits + 1
        if updateFailure then error('test update failure') end
        if markerVisible and focus==1 then
            callback(9, {GetInterpolatedPosition=function() return markerPosition end, IsDead=function() return false end})
        end
    end,
}
local result
local function Fail()
    failures = failures + 1
    result:Destroy()
end
result = env.Create(owner, gameMain, lock, Fail)
local root = controls[3]
assert(root.inert and not root.updating and view.HandleEvent == Previous, 'idle overlay does not poll or hook the view')
result:Wake()
local marker = controls[4]
assert(root.updating and marker.inert and marker.Width() == 21 and marker.Left() == 129 and marker.Top() == 76,
    'view-relative position receives one origin offset and marker dimensions scale once')
assert(marker.texture == '/mods/ClaretHotbuild/textures/selection-lock.png',
    'padlock uses the supplied transparent texture')
markerPosition = {399, 0, 99}
root:OnFrame()
assert(marker.Left() == 479 and marker.Top() == 79, 'marker stays inside right and bottom viewport edges')
markerPosition = {40, 0, 70}
root:OnFrame()
assert(marker.Left() == 129 and marker.Top() == 76, 'marker follows the latest interpolated position each frame')
local dbl = {Type='ButtonDClick'}
local press = {Type='ButtonPress'}
previousReturn = true
assert(view:HandleEvent(dbl) == true and clicks == 0 and previousCalls == 1, 'earlier handler keeps priority')
previousReturn = nil
assert(view:HandleEvent(press) == nil and clicks == 0, 'unrelated events preserve earlier nil return')
assert(view:HandleEvent(dbl) == true and clicks == 1, 'accepted double-click consumes the event')
willConsume, previousReturn = false, false
assert(view:HandleEvent(dbl) == false, 'declined double-click preserves earlier false return')
gameMain.gameUIHidden = true
local lastVisits, lastProjection = visits, projection
local liveWrapper = view.HandleEvent
root:OnFrame()
root:OnFrame()
assert(marker.hidden and visits == lastVisits and projection == lastProjection and view.HandleEvent == liveWrapper
    and view:HandleEvent(dbl) == false and clicks == 2,
    'hidden UI hides once and leaves the stable wrapper inert without scanning or projecting units')
gameMain.gameUIHidden = false
root:OnFrame()
clickFailure = true
assert(view:HandleEvent(dbl) == false and failures == 1 and root.destroyed and view.HandleEvent == Previous,
    'click failure detaches safely and preserves the earlier return')
assert(view:HandleEvent(dbl) == false and failures == 1, 'destroyed overlay cannot report another failure')

result = env.Create(owner, gameMain, lock, Fail)
root = controls[#controls]
result:Wake()
local wrapper = view.HandleEvent
local function Later(self, event) return wrapper(self, event) end
view.HandleEvent = Later
for _=1,3 do
    gameMain.gameUIHidden = true
    root:OnFrame()
    gameMain.gameUIHidden = false
    root:OnFrame()
    assert(view.HandleEvent == Later, 'visibility changes never add another wrapper over a later mod')
end
markerVisible = false
result:Wake()
assert(view.HandleEvent == Later and not root.updating, 'no locks leave the wrapper inert without a frame updater')
markerVisible = true
result:Wake()
assert(view.HandleEvent == Later, 'relocking reuses the wrapper rather than wrapping the later handler')
updateFailure = true
root:OnFrame()
assert(root.destroyed and failures == 2 and view.HandleEvent == Later, 'update failure does not clobber a later handler')
local lastClicks = clicks
assert(view:HandleEvent(dbl) == false and clicks == lastClicks, 'wrapper under a later handler becomes inert')

updateFailure = false
local customX, customY = 20, -14
result = env.Create(owner, gameMain, lock, Fail, nil, {Get=function(id)
    assert(id == 'hotbuild:lock', 'view reads only the padlock position')
    return customX, customY
end})
root = controls[#controls]
result:Wake()
marker = controls[#controls]
assert(marker.Left() == 159 and marker.Top() == 38, 'custom position moves the marker centre and applies UI scale once')
customX, customY = nil, nil
root:OnFrame()
assert(marker.Left() == 129 and marker.Top() == 76, 'reset uses the original position without recreating the marker')
root:OnFrame(0.075)
assert(marker.alpha == 0.5, 'padlock fades in over the same time as the engineer indicator')
root:OnFrame(0.075)
assert(marker.alpha == 1, 'padlock reaches full opacity')
markerVisible = false
result:Wake()
root:OnFrame(0.075)
assert(marker.alpha == 0.5 and root.updating and not marker.destroyed, 'unlocking leaves time for the padlock to fade out')
root:OnFrame(0.075)
assert(marker.destroyed and not root.updating, 'last padlock releases its control and stops updating')
result:Destroy()

-- Changing focus must drop the old army's drawable immediately. Returning
-- must wake a sleeping view through the stock sync callback, not a poll.
markerVisible=true
result=env.Create(owner,gameMain,lock,Fail);root=controls[#controls];result:Wake()
marker=controls[#controls];root:OnFrame(.15)
local id,notify=next(focusListeners)
assert(id and type(notify)=='function','live lock view subscribes to focus changes')
local wasProjected=projection
notify({old=1,new=2})
assert(marker.destroyed and root.updating and projection==wasProjected)
local clickedBefore=clicks
for i=1,2 do root:OnFrame(.02);result:Wake() end
assert(projection==wasProjected and not view:HandleEvent(dbl) and clicks==clickedBefore,
    'an announced, delayed handoff never repaints old units or passes a stale lock gesture')
focus=2;root:OnFrame(.02)
assert(marker.destroyed and not root.updating and projection==wasProjected,'never project or fade an old army on focus handoff')
focus=-1;notify({old=2,new=-1});assert(not root.updating and projection==wasProjected)
focus=1;notify({old=-1,new=1})
assert(root.updating and projection>wasProjected and not controls[#controls].destroyed,'returning focus wakes a parked lock without a new key')
notify({old=1,new=2})
for i=1,8 do root:OnFrame(.02) end
assert(not root.updating,'bounded idle wait even if native getter never matches announced focus')
notify({old=2,new=1});assert(root.updating,'a superseding confirmed event can wake after an incomplete handoff')
result:Destroy();assert(not next(focusListeners),'remove only this view focus callback')
local after=projection;notify({old=1,new=2});assert(projection==after,'retired callback cannot rearm a view')

-- Stock hashed sync does not isolate a throwing consumer. Retire only our view.
markerVisible=true
result=env.Create(owner,gameMain,lock,Fail);root=controls[#controls];result:Wake()
id,notify=next(focusListeners);local originalFocus=lock.FocusChanged;local beforeFailures=failures
lock.FocusChanged=function() error('focus read failed') end
local delivered=pcall(notify,{old=1,new=2})
lock.FocusChanged=originalFocus
assert(delivered and failures==beforeFailures+1 and root.destroyed and not next(focusListeners),
    'a focus read fault does not escape into unrelated stock sync callbacks')

print('PASS: view marker geometry, custom position, visibility, chaining, and failure isolation')
