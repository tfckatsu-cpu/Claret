local controls = {}
local function control(parent)
    -- Solid bitmaps have no intrinsic texture dimensions. Edge anchors alone
    -- do not replace their default Width/Height bindings.
    local item = { parent = parent, visible = true, width = 0, height = 0 }
    item.Width = setmetatable({
        Set = function(_, value) item.width = value end,
    }, { __call = function() return type(item.width) == 'function' and item.width() or item.width end })
    item.Depth = { Set = function() end }
    function item:SetSolidColor() end
    function item:SetColor() end
    function item:SetDropShadow() end
    function item:DisableHitTest() self.noHit = true end
    function item:SetFont(_, size) self.size = size end
    function item:SetText(text) self.text = text end
    function item:SetTexture(path) self.texture = path end
    function item:Show() self.visible = true end
    function item:Hide() self.visible = false end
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

local function layout(item)
    local chain = {
        Height = function(self, value) item.height = value; return self end,
        Width = function(self, value) item.width = value; return self end,
        AtCenterIn = function(self, _, _, x) item.offset = x; return self end,
    }
    return setmetatable(chain, { __index = function() return function(self) return self end end })
end
local right = 140
local track = { Left = function() return 40 end, Right = function() return right end }
local panel = {}
local paint = env.Create(panel, track, layout, {
    Colors = { warning = 'gold', scrim = 'dark', text = 'white' },
    Metrics = { caption = 12, label = 13 }, Fonts = { body = 'font' },
}, {})
paint(nil, nil, 1)
assert(#controls == 0, 'off by default means no new HUD controls')
paint(0, 0, 1)
local bar, fill, badge = table.unpack(controls)
assert(bar.parent == panel and fill.parent == bar and badge.parent == bar)
assert(bar.visible and not fill.visible and badge.visible and badge.text == '0')
assert(bar.Width() == 100 and bar.height == 14 and fill.height == bar.height, 'solid bitmaps need explicit dimensions')
assert(bar.noHit and fill.noHit and badge.noHit)
paint(0, 0.25, 1)
assert(fill.visible and fill.Width() == 25 and badge.text == '0')
paint(0, 0.75, 1)
assert(fill.Width() == 75 and badge.text == '0', 'XP grows within the same level')
paint(1, 0, 1)
assert(not fill.visible and badge.text == '1', 'level-up resets the strip')
right = 240
paint(1, 0.5, 1.5)
assert(fill.visible and fill.Width() == 100, 'fill tracks the actual scaled width')
assert(bar.height == 21 and fill.height == 21 and badge.size == 19.5)
paint(nil, nil, 1.5)
assert(not bar.visible and not fill.visible and not badge.visible, 'hide all layers on toggle off or missing ACU')
assert(bar.destroyed and fill.destroyed and badge.destroyed, 'disable destroys the whole strip')
paint(nil)
paint(5, 1, 1.5)
bar, fill, badge = controls[4], controls[5], controls[6]
assert(bar.visible and badge.visible and badge.text == '5' and fill.Width() == bar.Width())
assert(#controls == 6 and not bar.destroyed, 're-enabling creates a fresh strip')
paint(0, 0, 1, textures.seraphim)
assert(not badge.visible and #controls == 6)
paint(2, 0.1, 1, textures.seraphim)
local first, second = controls[7], controls[8]
assert(first.visible and second.visible and first.parent == bar and second.parent == bar)
assert(first.texture == textures.seraphim and second.texture == textures.seraphim)
assert(first.noHit and second.noHit and first.offset == -second.offset and first.width == 12)
paint(2, 0.2, 1, textures.uef)
assert(first.texture == textures.uef and second.texture == textures.uef and #controls == 8)
paint(1, 0, 1.5, textures.cybran)
assert(first.texture == textures.cybran and first.offset == 0 and first.width == 18 and not second.visible)
paint(5, 1, 1, textures.aeon)
for index = 7, 11 do assert(controls[index].visible and controls[index].texture == textures.aeon) end
paint(nil)
assert(not bar.visible and not fill.visible and not badge.visible)
assert(bar.destroyed and fill.destroyed and badge.destroyed)
for index = 7, 11 do assert(not controls[index].visible and controls[index].destroyed, 'no icon remains while disabled') end
paint(5, 1, 1, textures.aeon)
bar, fill, badge = controls[12], controls[13], controls[14]
assert(bar.visible and fill.visible and not badge.visible and #controls == 19)
for index = 15, 19 do assert(controls[index].visible, 'same level and faction reappear after enabling') end
paint(3, 0.4, 1)
assert(badge.visible and badge.text == '3', 'unknown factions keep a numeric fallback')
for index = 15, 19 do assert(not controls[index].visible) end

local feature = {}
assert(loadfile('../mods/ClaretUI/modules/features/AcuHealth.lua', 't', feature))()
local _, AcuHealth = debug.getupvalue(feature.Start, 1)
assert(debug.getinfo(AcuHealth.Start, 'u').nups <= 32, 'ACU feature startup exceeds the LuaPlus upvalue limit')
print('PASS: ACU veterancy thresholds, optional HUD, scaling and missing data')
