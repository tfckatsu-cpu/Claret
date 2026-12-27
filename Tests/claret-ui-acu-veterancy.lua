local controls = {}
local function number(item, key)
    return setmetatable({Set = function(_, value) item[key] = value end}, {
        __call = function() return type(item[key]) == 'number' and item[key] or item[key]() end,
    })
end
local function control(parent)
    -- Solid bitmaps have no intrinsic texture dimensions. Edge anchors alone
    -- do not replace their default Width/Height bindings.
    local item = { parent = parent, visible = true, width = 0, height = 0, left = 0, top = 0 }
    item.Width, item.Height = number(item, 'width'), number(item, 'height')
    item.Left, item.Top = number(item, 'left'), number(item, 'top')
    item.Depth = { Set = function() end }
    function item:SetSolidColor(color) self.color = color end
    function item:SetColor() end
    function item:SetDropShadow() end
    function item:DisableHitTest() self.noHit = true end
    function item:EnableHitTest() self.noHit = false end
    function item:SetAlpha(alpha) self.alpha = alpha end
    function item:SetNeedsFrameUpdate() end
    function item:GetRootFrame() return self end
    function item:SetFont(_, size) self.size = size end
    function item:GetStringAdvance(text) return #text * self.size / 2 end
    function item:SetText(text) self.text = text end
    function item:SetTexture(path) self.texture = path end
    function item:Show() self.visible = true end
    function item:Hide() self.visible = false end
    function item:IsHidden() return not self.visible end
    function item:Destroy()
        assert(not self.destroyed, 'control destroyed twice')
        self.destroyed = true
        for _, child in ipairs(controls) do
            if child.parent == self and not child.destroyed then child:Destroy() end
        end
    end
    controls[#controls + 1] = item
    return item
end

local modules = {
    ['/lua/maui/bitmap.lua'] = { Bitmap = control },
    ['/lua/maui/group.lua'] = { Group = control },
    ['/lua/ui/uiutil.lua'] = { CreateText = control },
}
-- FAF's LuaPlus does not expose math.huge.
local env = setmetatable({
    import = function(path) return assert(modules[path]) end,
    LOG = function() end,
    math = { floor = math.floor, max = math.max, min = math.min },
    table = { getn = function(items) return #items end },
}, { __index = _G })
assert(loadfile('../mods/ClaretUI/modules/AcuVeterancy.lua', 't', env))()

local bp = { VetEnabled = true, VetThresholds = { 100, 300, 600, 1000, 1500 } }
local stats = {}
local unit = {
    GetBlueprint = function() return bp end,
    GetStat = function(_, key) return { Value = stats[key] } end,
}
local function check(level, xp, expectedLevel, expectedProgress)
    stats.VetLevel, stats.VetExperience = level, xp
    local shownLevel, progress = env.Read(unit)
    assert(shownLevel == expectedLevel and progress == expectedProgress, 'unexpected veterancy state')
end
check(0, 0, 0, 0)
check(0, 75, 0, 0.75)
check(1, 100, 1, 0)
check(1, 200, 1, 0.5)
check(1, 70, 1, 0)
check(1, 400, 1, 1)
check(5, nil, 5, 1)
local textures = {}
for _, faction in ipairs({ 'Seraphim', 'UEF', 'Aeon', 'Cybran' }) do
    bp.General = { FactionName = faction }
    local level, progress, texture = env.Read(unit)
    local id = faction:lower()
    assert(level == 5 and progress == 1 and texture == '/mods/ClaretUI/textures/acu/vet-' .. id .. '.png')
    textures[id] = texture
end
check(2, nil, nil, nil)
check(nil, 0, nil, nil)
check(1, math.huge, nil, nil)
check(1, -math.huge, nil, nil)
check(1, 0 / 0, nil, nil)
bp.VetThresholds[2] = 100
check(1, 100, nil, nil)
bp.VetEnabled = false
check(0, 0, nil, nil)
assert(env.Read({}) == nil, 'an unsupported unit must not interrupt the HUD')

local layoutScale = 1
local function px(value) return math.floor(value * layoutScale) end
local layout = setmetatable({Scale = 1, ScaleNumber = function(_, n) return px(n) end}, {__call = function(_, item)
    local chain = {
        Height = function(self, value) item.height = px(value); return self end,
        Width = function(self, value) item.width = px(value); return self end,
        AtLeftTopIn = function(self, parent, x, y)
            item.Left:Set(function() return parent.Left() + px(x) end)
            item.Top:Set(function() return parent.Top() + px(y) end)
            return self
        end,
        AtCenterIn = function(self, _, _, x) item.offset = x; return self end,
    }
    return setmetatable(chain, { __index = function() return function(self) return self end end })
end})
local right = 140
local track = { Left = function() return 40 end, Top = function() return 100 end, Width = function() return right - 40 end }
local panel = {}
local theme = {
    Colors = { hudShield = 'cyan', warning = 'gold', scrim = 'dark', text = 'white', raised = 'raised',
        muted = 'muted', health = 'green', danger = 'red', transparent = 'clear' },
    Metrics = { caption = 12, label = 13 }, Fonts = { body = 'font' },
}
local paint = env.Create(panel, track, layout, theme, {})
paint(nil, nil, 1)
assert(#controls == 0, 'off by default means no new HUD controls')
right = 232
paint(0, 0, 1)
local bar, trough, fill, badge, percent = table.unpack(controls)
assert(bar.parent == panel and trough.parent == bar and percent.parent == bar)
assert(not fill.visible and badge.visible and badge.text == '0/5' and percent.text == '0%')
assert(bar.Width() == 192 and bar.height == 18 and trough.Height() == 3 and fill.Height() == 3)
assert(trough.Width() == 70 and fill.color == 'cyan' and trough.Left()==126)
for i = 1, 10 do assert(controls[i].noHit) end
paint(0, 0.25, 1)
assert(fill.visible and fill.Width() == 17 and percent.text == '25%')
paint(1, 0, 1)
assert(not fill.visible and badge.text == '1/5' and percent.text == '0%', 'level-up resets the strip')
paint(1, 0.1, 1, textures.seraphim)
assert(not badge.visible and percent.text == '10%' and fill.Width()==7)
for i = 1, 5 do
    local star = controls[5+i]
    assert(star.visible and star.texture == textures.seraphim and star.width == 14)
    assert(star.Left() == 40 + (i-1)*16 and star.alpha == (i == 1 and 1 or 0.32))
end
right = 328
paint(2, 0.5, 1.5, textures.cybran)
assert(#controls == 10 and controls[7].alpha == 1 and controls[7].texture == textures.cybran)
assert(bar.height == 27 and controls[7].width == 21 and percent.size == 19.5)
assert(fill.visible and fill.Width() == 52 and percent.text=='50%', 'fill tracks the actual scaled width')
paint(5, 1, 1.5, textures.uef)
assert(percent.text=='MAX' and fill.Width()==trough.Width())
for i=6,10 do assert(controls[i].alpha==1 and controls[i].texture == textures.uef) end
paint(nil)
paint(nil)
assert(not bar.visible)
for i=1,10 do assert(controls[i].destroyed,'nothing left behind on disable') end
paint(5, 1, 1.5, textures.aeon)
assert(#controls==20 and controls[15].text=='MAX')
for i=16,20 do assert(controls[i].visible and controls[i].texture==textures.aeon) end
right = 240
paint(3, 0.4, 1)
assert(controls[14].visible and controls[14].text == '3/5', 'unknown factions keep a numeric fallback')
for i=16,20 do assert(not controls[i].visible) end

local firstCompact = #controls + 1
local paintCompact = env.CreateCompact(panel, track, layout, theme, {}, 3)
local function assertSegments(level, progress)
    local bar = controls[firstCompact]
    for i = 1, 5 do
        local segment, fill = controls[firstCompact + i * 2 - 1], controls[firstCompact + i * 2]
        assert(segment.parent == bar and fill.parent == segment and segment.noHit and fill.noHit)
        assert(segment.Height() == bar.Height() and fill.Height() == bar.Height())
        local expected = i <= level and 1 or i == level + 1 and progress or 0
        assert(fill.visible == (expected > 0))
        if expected > 0 then assert(fill.Width() == math.max(1, math.floor(segment.Width() * expected))) end
        if i < 5 then assert(controls[firstCompact + i * 2 + 1].Left() > segment.Left() + segment.Width())
        else assert(segment.Left() + segment.Width() == bar.Left() + bar.Width()) end
    end
end
paintCompact(0, 0, 1)
assertSegments(0, 0)
paintCompact(2, 0.5, 1)
assertSegments(2, 0.5)
paintCompact(5, 1, 0.5)
assertSegments(5, 1)
assert(controls[firstCompact].Height() == 1, 'thin strip remains visible at 50%')
paintCompact(nil)
for i = firstCompact, #controls do assert(controls[i].destroyed, 'no segment remains after disabling') end

local map = control(nil)
map.Left:Set(10)
map.Top:Set(20)
layoutScale, layout.Scale = 0.8, 0.8
theme.Metrics.panelRadius = 8
local saved = { x = 70, y = 110, size = 125, extra = 'keep' }
local writes, flushes = 0, 0
local drag
local screenW, screenH = 1920, 1080
local profileSlot, focus, observer = 1, 1, false
local game = {gameUIHidden = false}
local frame = { Left = function() return 0 end, Top = function() return 0 end,
    Right = function() return screenW end, Bottom = function() return screenH end }
local whenRead
modules['/lua/user/prefs.lua'] = {
    GetFromCurrentProfile = function(key) assert(key == 'ClaretUI_AcuBox'); if whenRead then whenRead() end; return saved end,
    SetToCurrentProfile = function(key, value) assert(key == 'ClaretUI_AcuBox'); saved = value; writes = writes + 1 end,
}
modules['/mods/ClaretCore/modules/Theme.lua'] = theme
modules['/mods/ClaretUI/modules/AcuVeterancy.lua'] = env
modules['/mods/ClaretUI/modules/AcuUpgradeIcons.lua'] = {Create = function() return function() end end}
modules['/lua/ui/game/borders.lua'] = {GetMapGroup = function() return map end}
modules['/lua/maui/dragger.lua'] = {Dragger = function() return {Destroy = function(self) assert(not self.dead); self.dead = true end} end}
modules['/lua/ui/game/gamemain.lua'] = game
local feature = setmetatable({
    ReUI = {UI = { FloorLayoutFor = layout }, ClaretCore = {Localization = {Text = function(key) return key end}}},
    math = setmetatable({mod = math.fmod}, {__index = math}),
    GetArmyAvatars = function() return {unit} end,
    GetPreference = function(key) assert(key == 'profile.current'); return profileSlot end,
    GetFrame = function() return frame end, IsObserver = function() return observer end,
    GetFocusArmy = function() return focus end, SavePreferences = function() flushes = flushes + 1 end,
    PostDragger = function(_, _, value) drag = value end,
    IsDestroyed = function(item) return item.destroyed end,
}, {__index = env})
assert(loadfile('../mods/ClaretUI/modules/features/AcuHealth.lua', 't', feature))()
local _, AcuHealth = debug.getupvalue(feature.Start, 1)
assert(debug.getinfo(AcuHealth.Start, 'u').nups <= 32, 'ACU feature startup exceeds the LuaPlus upvalue limit')
local function option(value)
    return {Get = function() return value end, OnChanged = {value = value}}
end
local function signal()
    local event={}
    function event:Add(fn) assert(not self.fn); self.fn=fn end
    function event:Remove(fn) assert(self.fn==fn); self.fn=nil end
    function event:Fire(...) if self.fn then self.fn(...) end end
    return event
end
local scaleValue=100
local scaleOption={Get=function() return scaleValue end,OnChanged=signal(),OnSaved=signal()}
local options = {acuCompact = option(false), acuVeterancy = option(false), acuUpgradeIcons = option(false), acuScale=scaleOption}
local changes, cleanups = {}, {}
local scope = {Own = function(_, item) return item end,
    Defer = function(_, callback) table.insert(cleanups, callback) end,
    Bind = function(_, signal, callback) changes[signal] = callback end}
unit.IsInCategory = function() return true end
unit.IsDead = function() return false end
unit.GetHealth = function() return 5000 end
unit.GetMaxHealth = function() return 10000 end
unit.GetShieldRatio = function() return 0 end
bp.Defense = {Shield = {ShieldMaxHealth = 100}}
local start = #controls + 1
feature.Start(nil, scope, false, options)
local hud = controls[start]
assert(hud.Left() == 66 and hud.Top() == 108 and hud.Height() == 24)
local label, shieldTrack
for i = start + 1, #controls do
    if controls[i].text then label = controls[i] end
    if controls[i].color == 'raised' and not controls[i].visible then shieldTrack = controls[i] end
end
assert(label.visible and shieldTrack and not shieldTrack.visible)
assert(type(shieldTrack.left) == 'function' and type(shieldTrack.top) == 'function',
    'hidden shield track must anchor both axes or the Maui defaults recurse')
assert(shieldTrack.Width() == 0 and shieldTrack.Height() == 0)
local function startDrag()
    assert(hud:HandleEvent({Type='ButtonPress', Modifiers={Left=true}, MouseX=0, MouseY=0, KeyCode='LBUTTON'}))
    return drag
end
local same = saved
startDrag():OnRelease(0, 0)
assert(writes == 0 and saved == same, 'stationary click must not save or replace the profile record')
local cancelled = startDrag()
cancelled:OnMove(8, 16)
cancelled:OnCancel()
cancelled:OnRelease(8, 16)
assert(writes == 0 and saved == same and cancelled.dead, 'late completion after cancel is inert')
local moved = startDrag()
saved.size, saved.extra, saved.future = 137, 'current', {nested='preserved'}
moved:OnMove(8, 16)
moved:OnRelease(8, 16)
assert(saved.x == 80 and saved.y == 130 and saved.size == 137 and writes == 1 and flushes == 1, 'drag saves logical position')
assert(saved.extra == 'current' and saved.future.nested == 'preserved', 'drag must merge only x and y into the current record')
screenW, screenH = 100, 100
assert(hud.Left() == 0 and hud.Top() == 76, 'oversized X pins to origin, Y still fits')
screenW, screenH = 1920, 1080
assert(hud.Left() == 74 and hud.Top() == 124 and writes == 1, 're-expansion restores preference')
-- The horizontal clamp is temporary. A vertical-only release must not persist it
-- or overwrite a newer horizontal preference from a concurrent settings writer.
screenW = 100
moved = startDrag()
saved.x = 150
moved:OnRelease(0, 8)
assert(saved.x == 150 and saved.y == 140 and saved.size == 137 and saved.extra == 'current'
    and writes == 2 and flushes == 2, 'release-only vertical movement preserves the untouched axis')
screenW = 1920
assert(hud.Left() == 130 and hud.Top() == 132)
-- A stale gesture or another profile must not publish the captured position.
local previous = saved
moved = startDrag()
game.gameUIHidden = true
moved:OnRelease(8, 16)
game.gameUIHidden = false
assert(moved.dead and writes == 2 and saved == previous)
moved = startDrag()
whenRead = function() profileSlot = 2 end
moved:OnRelease(8, 16)
whenRead = nil
profileSlot = 1
assert(moved.dead and writes == 2 and saved == previous, 'profile changed during read')
moved = startDrag()
focus = 2
moved:OnRelease(8, 16)
focus = 1
assert(moved.dead and writes == 2 and saved == previous, 'another army cannot publish the drag')
screenW,screenH=300,150
scaleValue=150
scaleOption.OnChanged:Fire(scaleOption,scaleValue)
scaleOption.OnSaved:Fire(scaleOption)
assert(hud.Width()==240 and hud.Height()==36 and hud.Left()==60 and hud.Top()==114
    and saved==previous and writes==2, 'scale slider fits the current frame without saving the preferred position')
screenW,screenH=1920,1080
scaleValue=100
scaleOption.OnChanged:Fire(scaleOption,scaleValue)
scaleOption.OnSaved:Fire(scaleOption)
assert(hud.Left()==130 and hud.Top()==132 and writes==2, 'normal scale restores the preferred position')
moved = startDrag()
saved = {x=math.huge,y=140,extra='malformed'}
moved:OnRelease(8, 16)
assert(writes == 2 and saved.x == math.huge and saved.extra == 'malformed', 'do not rewrite malformed current coordinates')
saved = previous
moved = startDrag()
screenW = 650
moved:OnRelease(8, 16)
screenW = 1920
assert(writes == 2 and saved == previous, 'resize after capture cancels the gesture')
options.acuCompact.Get = function() return true end
changes[options.acuCompact.OnChanged]()
assert(hud.Height() == 16 and not label.visible and shieldTrack.visible and shieldTrack.Height() == 2)
feature.SetVisible(nil, false)
feature.ResetPosition()
assert(not hud.visible and hud.Left() == 410 and hud.Top() == 156)
assert(saved.x == 500 and saved.y == 170 and saved.size == 137 and saved.extra == 'current' and saved.future.nested == 'preserved' and writes == 3)
feature.SetVisible(nil, true)
options.acuCompact.Get = function() return false end
changes[options.acuCompact.OnChanged]()
assert(hud.Height() == 24 and label.visible and not shieldTrack.visible)
for i = #cleanups, 1, -1 do cleanups[i]() end
hud:Destroy()
saved.x, saved.y = 90, 75
whenRead = function() profileSlot=2 end
feature.ResetPosition()
assert(saved.x==90 and saved.y==75 and writes==3, 'reset does not write into a changed profile')
whenRead=nil
profileSlot=1
feature.ResetPosition()
assert(saved.x == 500 and saved.y == 170 and writes == 4, 'reset works without a running HUD')
feature.ResetPosition()
assert(writes == 4 and flushes == 4, 'already default position does not write again')
print('PASS: ACU veterancy, compact HUD scaling, and position reset while hidden or stopped')
