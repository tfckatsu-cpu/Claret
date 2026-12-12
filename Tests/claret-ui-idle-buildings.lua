table.getn = table.getn or function(t) return #t end

local function Var(value)
    return setmetatable({Set = function(self, v) self.value = v end,
        SetValue = function(self, v) self.value = v end, value = value},
        {__call = function(self) return self.value end})
end

local function Control(parent)
    local c = {children = {}, Depth = Var(0), Left = Var(0), Top = Var(0), Width = Var(0), Height = Var(0)}
    if parent then table.insert(parent.children, c) end
    function c:DisableHitTest() self.passive = true end
    function c:SetNeedsFrameUpdate(on) self.updates = on end
    function c:SetTexture(path) self.texture = path end
    c.BitmapWidth, c.BitmapHeight = function() return 90 end, function() return 79 end
    function c:Show() self.hidden = false end
    function c:SetAlpha(alpha) self.alpha = alpha end
    function c:Hide() self.hidden = true end
    function c:IsHidden() return self.hidden end
    function c:Destroy()
        self.dead = true
        for _, child in ipairs(self.children) do child:Destroy() end
    end
    return c
end

local function View()
    local view = Control()
    view.Left:Set(50); view.Top:Set(25); view.Width:Set(200); view.Height:Set(180)
    function view:GetScreenPos(unit) return {x = unit.x, y = unit.y} end
    return view
end

local function Unit(id, category, x)
    local u = {id = id, category = category, x = x, y = 40, army = 1, complete = 1, idle = true}
    function u:GetEntityId() return self.id end
    function u:IsInCategory(value) return self.category == value or self.category == 'FACTORY' and value == 'STRUCTURE' end
    function u:IsDead() return self.dead end
    function u:GetArmy() return self.army end
    function u:GetFractionComplete() return self.complete end
    function u:GetFocus() return self.focus end
    function u:IsIdle() return self.idle end
    function u:GetCommandQueue() return self.queue end
    return u
end

local root, view, pixel, focus, now = Control(), View(), 1, 1, 1
local options = {strat_icon_scale = 1}
local world = {viewLeft = view}
local beat, onSync
local logs = {}
local game = {
    AddBeatFunction = function(fn, throttle)
        assert(not beat and throttle, 'one throttled FAF beat listener')
        beat = fn
    end,
    RemoveBeatFunction = function(fn)
        assert(beat == fn, 'remove the exact beat listener')
        beat = nil
    end,
}
local commander, factory = Unit(1, 'COMMAND', 20), Unit(2, 'FACTORY', 70)
local paused, rival, unfinished = Unit(3, 'FACTORY', 90), Unit(4, 'FACTORY', 100), Unit(5, 'FACTORY', 120)
local busy, nonFactory, sacu = Unit(6, 'FACTORY', 130), Unit(7, 'STRUCTURE', 150), Unit(8, 'SUBCOMMANDER', 155)
local fallback, engineer, newFactory = Unit(9, 'FACTORY', 105), Unit(10, 'ENGINEER', 145), Unit(11, 'FACTORY', 110)
paused.paused, rival.army, unfinished.complete, busy.queue = true, 2, 0.5, {{type = 'Build'}}
factory.focus = engineer
local avatars, factories = {commander, sacu}, {factory, paused, rival, unfinished, nonFactory}
local synced = {[9] = fallback, [6] = busy, [11] = newFactory}
local imports = {
    ['/lua/maui/bitmap.lua'] = {Bitmap = Control},
    ['/lua/maui/group.lua'] = {Group = Control},
    ['/lua/maui/layouthelpers.lua'] = {GetPixelScaleFactor = function() return pixel end, FillParent = function() end},
    ['/lua/ui/game/gamemain.lua'] = game,
    ['/lua/ui/game/worldview.lua'] = world,
    ['/lua/user/prefs.lua'] = {GetFromCurrentProfile = function() return options end},
    ['/mods/ClaretCore/modules/Theme.lua'] = {Metrics = {text = 16}},
}
local fade = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/MarkerFade.lua', 't', fade), 'load marker fade')()
imports['/mods/ClaretCore/modules/MarkerFade.lua'] = fade
local env = setmetatable({
    import = function(path) return assert(imports[path], path) end,
    GetFrame = function() return root end,
    IsDestroyed = function(c) return c.dead end,
    GetFocusArmy = function() return focus end,
    GetSystemTimeSeconds = function() return now end,
    GetArmyAvatars = function() return avatars end,
    GetIdleFactories = function() return factories end,
    GetIdleEngineers = function() error('this feature must not sample engineers') end,
    GetUnitById = function(id) return synced[id] end,
    UnitData = {[9] = {army = 1}, [6] = {army = 1}, Chat = {}},
    AddOnSyncCallback = function(fn, id)
        assert(not onSync and id == 'ClaretUI.IdleFactoryRoster', 'only one factory sync callback')
        onSync = fn
    end,
    RemoveOnSyncCallback = function(id)
        assert(onSync and id == 'ClaretUI.IdleFactoryRoster', 'remove the factory callback')
        onSync = nil
    end,
    GetIsPaused = function(units) return units[1].paused end,
    LOG = function(message) table.insert(logs, message) end,
}, {__index = _G})
assert(loadfile('../mods/ClaretUI/modules/features/IdleBuildings.lua', 't', env), 'load idle marker feature')()

local function Option(value)
    local option = {value = value, OnChanged = {}}
    function option:Get() return self.value end
    function option:Set(value) self.value = value; self.OnChanged.fn(self.OnChanged, value) end
    return option
end
local toggles = {idleBuildings = Option(false), idleFactories = Option(false), idleMarkerScale = Option(100)}
local close
local scope = {Own = function(_, c) return c end, Defer = function(_, fn) close = fn end,
    Guard = function(_, fn) return fn end,
    Bind = function(_, signal, fn) signal.fn = fn end}
env:Start(scope, false, toggles)
local driver = root.children[1]
assert(driver.passive and not driver.updates and not beat, 'feature start alone does not read or draw')
toggles.idleBuildings:Set(true)
driver:OnFrame(0.075)
local layer = view.children[1]
assert(layer.passive and #layer.children == 1 and not onSync, 'only the ACU is marked when its switch alone is on')
local function IconAt(x)
    for _, icon in ipairs(layer.children) do
        if not icon.dead and not icon.hidden and icon.Left() == x then return icon end
    end
end
local acuIcon = assert(IconAt(73), 'the ACU marker is close to and slightly right of the projected position')
assert(acuIcon.passive and acuIcon.Top() == 38 and acuIcon.Height() == 16
    and acuIcon.texture == '/mods/ClaretUI/textures/idle-zz-black-outline.png',
    'compact transparent badge sits above the strategic icon with no input interception')
assert(#logs == 1 and logs[1]:find(acuIcon.texture, 1, true) and logs[1]:find('90x79', 1, true),
    'the first marker records the actual requested texture path and bitmap dimensions')
toggles.idleFactories:Set(true)
driver:OnFrame()
local facIcon = assert(IconAt(123), 'the native idle factory still shows with a retained focus')
local fallbackIcon = assert(IconAt(158), 'a synced idle factory shows even when not on the native idle list')
assert(#layer.children == 3 and onSync, 'paused, unfinished, queued, foreign and passive buildings are excluded')
local acuBottom = acuIcon.Top() + acuIcon.Height()
toggles.idleMarkerScale:Set(50)
driver:OnFrame()
assert(acuIcon.Height() == 8 and facIcon.Height() == 8 and acuIcon.Top() + acuIcon.Height() == acuBottom,
    'the slider scales both markers without moving them over their strategic icons')
toggles.idleMarkerScale:Set(999)
driver:OnFrame()
assert(acuIcon.Height() == 16 and facIcon.Height() == 16, 'invalid stored scales revert to 100 percent')
toggles.idleMarkerScale:Set(100)

commander.focus = factory
factory.paused = true
fallback.focus = unfinished
beat()
assert(not acuIcon.hidden and not facIcon.hidden, 'rapid beats do not resample')
now = now + 0.25
beat()
assert(driver.updates and not layer.dead, 'work and pause leave time for the marks to fade')
driver:OnFrame(0.025)
assert(acuIcon.alpha > 0 and acuIcon.alpha < 1 and not acuIcon.hidden, 'the Zz fades while still on the unit')
driver:OnFrame(0.15)
assert(layer.dead and not driver.updates and fallbackIcon.dead, 'the final fade clears the controls and stops projection')

onSync({UnitData = {['11'] = {army = 1}}})
driver:OnFrame()
assert(not driver.updates, 'a sync event updates the roster without requiring a draw')
toggles.idleBuildings:Set(false)
driver:OnFrame()
layer = view.children[2]
assert(IconAt(163) and #layer.children == 1, 'new factory shows independently of the ACU')
commander.focus = nil
toggles.idleBuildings:Set(true)
driver:OnFrame()
assert(IconAt(73), 'the ACU can be enabled while factory markers are active')
onSync({ReleaseIds = {['11'] = true}})
now = now + 0.25
beat()
driver:OnFrame(0.15)
assert(not IconAt(163), 'factory release removes its marker')
toggles.idleFactories:Set(false)
assert(not onSync and beat and IconAt(73), 'turning off factories preserves the ACU without a factory subscription')

options.strat_icon_scale, pixel = 2, 1.25
now = now + 0.25
beat()
driver:OnFrame()
assert(not IconAt(77), 'a badge that would extend above the viewport is hidden')
commander.y = 70
driver:OnFrame()
local resized = assert(IconAt(77), 'enlarged badge remains slightly right of the ACU')
assert(resized.Height() == 20 and resized.Top() == 48, 'fractional UI scale and native badge enlargement preserve the gap')
toggles.idleMarkerScale:Set(200)
driver:OnFrame()
assert(resized.Height() == 40 and resized.Top() == 28 and resized.Left() == 77,
    '200 percent combines with fractional UI scale once and preserves the gap')
commander.x = 189
driver:OnFrame()
assert(resized.hidden, 'the edge does not clamp over a stock badge')
commander.x = 20
driver:OnFrame()
game.gameUIHidden = true
driver:OnFrame()
assert(layer.hidden, 'hiding the game UI hides the markers')
game.gameUIHidden = false
driver:OnFrame()
assert(not layer.hidden, 'showing the game UI restores the markers')

local second = View()
world.viewLeft = second
driver:OnFrame()
assert(layer.dead and #second.children == 1, 'view replacement moves the overlay and releases old controls')
focus = -1
driver:OnFrame()
assert(second.children[1].hidden, 'focus loss hides the overlay before another sim beat')
local stale = beat
close()
stale()
assert(second.children[1].dead and not driver.updates and not beat, 'scope cleanup removes controls and the beat listener')
env:Start(scope, true, toggles)
assert(#root.children == 1 and not beat and #logs == 1, 'replays stay disabled and texture diagnostics are once per match')
print('PASS: idle detection, badge placement, scale, view replacement and lifecycle')
