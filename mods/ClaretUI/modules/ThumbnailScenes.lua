-- Illustrative values only. These scenes never query armies, selection or orders.
local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local C, M = Theme.Colors, Theme.Metrics
local UI = import('/lua/ui/uiutil.lua')
local fields = import('/mods/ClaretUI/modules/SelectionHudFields.lua').Fields
local textures = '/mods/ClaretUI/textures/'
local range = textures .. 'preview/range.png'
local arrow = textures .. 'mexes/upgrade-arrow.png'
local idle = textures .. 'idle-zz-black-outline.png'
local function Tier(n) return textures .. 'engineers/tier-' .. n .. '.png' end
local function Unit(id) return UI.UIFile('/icons/units/' .. id .. '_icon.dds', true) end
local function Strategic(id) return '/textures/ui/common/game/strategicicons/icon_' .. id .. '_rest.dds' end

local function Percent(option, low, high, fallback)
    local n = option and option:Get()
    if type(n) ~= 'number' or n ~= n or n < low or n > high then return fallback end
    return n
end

-- Compress the HUD's 50–200% interval into the space available in the sample.
local function Size(option)
    local n = Percent(option, 50, 200, 100)
    return 1 + (n - 100) * (n < 100 and 0.006 or 0.003)
end

local function Opacity(option, fallback)
    return 1 - Percent(option, 0, 100, fallback or 0) / 100
end

local function Lock(d, option)
    if option:Get() then return d.T('claretui.preview.locked') end
end

local function Bar(d, x, y, w, h, fraction, color)
    d.rect(x, y, w, h, C.raised, 1, 5)
    if fraction > 0 then d.rect(x, y, w * fraction, h, color, 1, 6) end
end

local function Portrait(d, id, x, y, size)
    d.rect(x - size / 2 - 2, y - size / 2 - 2, size + 4, size + 4, C.canvas, 0.85)
    d.image(Unit(id), x, y, size, size)
end

Pages = {}

Pages['claretui.tab.commander'] = function(d, o)
    local s, compact = Size(o.acuScale), o.acuCompact:Get()
    local x, y = 216 - 100 * s, o.acuUpgradeIcons:Get() and 84 or 98
    local vet = import('/mods/ClaretUI/modules/AcuVeterancy.lua')
    local vetHeight = o.acuVeterancy:Get() and (compact and 6 or vet.StripHeight) or 0
    local h, w = compact and 6 or 22, 192 * s
    local top = y - h * s / 2
    d.rect(x, top - (vetHeight + 4) * s, 200 * s, (vetHeight + h + 8 + (compact and 6 or 0)) * s, C.scrim)
    x = x + 4 * s
    Bar(d, x, top, w, h * s, 0.79, C.health)
    if compact then
        Bar(d, x, top + 9 * s, w, 3 * s, 0.58, 'ff245a91')
    else
        d.rect(x, top + 17 * s, w * 0.58, 5 * s, 'ff245a91', 1, 7)
        local hp = '9470 HP +15' .. d.T('claretui.acu.per_second') .. ' | 58% ' .. d.T('claretui.acu.shield')
        d.label(hp, 216, y - 2.5 * s, 186 * s, M.label * s, C.text)
    end
    if vetHeight > 0 then
        local level, progress = 1, 0.1
        local strip, cy = vet.Strip, top - vetHeight * s / 2
        for i = 1, 5 do
            if compact then
                Bar(d, x + (i - 1) * 39 * s, top - 6 * s, 36 * s, 3 * s,
                    i <= level and 1 or i == level + 1 and progress or 0, C.warning)
            else
                d.image(textures .. 'acu/vet-uef.png', x + ((i-1)*strip.step + strip.icon/2)*s, cy,
                    strip.icon*s, strip.icon*s, nil, i <= level and 1 or strip.dim)
            end
        end
        if not compact then
            Bar(d, x + strip.left*s, cy - strip.height*s/2, w - (strip.left + strip.right)*s,
                strip.height*s, progress, C.hudShield)
            d.label(vet.ProgressText(level, progress), x+w-14*s, cy, strip.right*s, M.label*s)
        end
    end
    if o.acuUpgradeIcons:Get() then
        for i, id in ipairs({ 'hamc', 'psg' }) do
            local icon = UI.UIFile('/game/uef-enhancements/' .. id .. '_btn_up.dds', true)
            d.image(icon, x + (24 * i - 17) * s, top + (compact and 29 or 39) * s, 22 * s, 22 * s)
        end
    end
    return o.acuHealth:Get(), Lock(d, o.acuLocked)
end

local values = { count='12', health='18.6k', shield='4.2k', buildPower='45',
    massRate='−24', energyRate='−360', massCost='5.3k', energyCost='41k',
    massKilled='836', massReclaimed='0' }

Pages['claretui.selection.title'] = function(d, o)
    local s, labels = Size(o.selectionScale), o.selectionLabels:Get()
    local groups = { summary={}, resources={}, cost={}, results={} }
    for _, field in ipairs(fields) do
        if o['selection_' .. field.key]:Get() and (not o.selectionDynamic:Get() or values[field.key] ~= '0') then
            table.insert(groups[field.group], field)
        end
    end
    local columns, lines = {}, 0
    for _, name in ipairs({ 'resources', 'cost', 'results' }) do
        if groups[name][1] then table.insert(columns, groups[name]) end
        lines = math.max(lines, table.getn(groups[name]))
    end
    local count = table.getn(groups.summary)
    if count == 0 and lines == 0 then
        d.label(d.T('claretui.preview.empty'), 216, 96, 352, M.secondaryText)
    else
        local w = (labels and 288 or 208) * s
        local head = count > 0 and 30 or 0
        local h = (head + lines * 22 + 12) * s
        local left, top = 216 - w / 2, 96 - h / 2
        d.rect(left - 10, top, w + 20, h, C.canvas, Opacity(o.selectionTransparency))
        local function Metric(field, x, y, width)
            local value = values[field.key]
            if labels then value = d.T('claretui.selection.' .. (field.caption or field.key)) .. '  ' .. value end
            d.label(value, x, y, width - 10, (field.group == 'summary' and M.text or M.secondaryText) * s, C[field.color])
        end
        for i, field in ipairs(groups.summary) do
            Metric(field, left + (i - 0.5) * w / count, top + 19 * s, w / count)
        end
        if count > 0 and lines > 0 then d.rect(left + 8, top + 34 * s, w - 16, 1, C.border, 1, 5) end
        for i, column in ipairs(columns) do
            local width = w / table.getn(columns)
            for j, field in ipairs(column) do
                Metric(field, left + (i - 0.5) * width, top + (head + j * 22 - 4) * s, width)
            end
        end
    end
    return o.selectionHud:Get(), Lock(d, o.selectionLocked)
end

Pages['claretui.economy.title'] = function(d, o)
    local compact = o.economyCompact:Get()
    local s = Size(o.economyScale)
    local w, row = (compact and 184 or 248) * s, (compact and 20 or 24) * s
    local left, top = 216 - w / 2, 81 - row * 1.5
    d.rect(left, top, w, 3 * row, C.canvas, Opacity(o.economyTransparency))
    for i, key in ipairs({ 'mass', 'energy' }) do
        d.label(d.T('claretui.economy.' .. key), left + (i == 1 and 0.54 or 0.84) * w,
            top + row / 2, w * 0.28, M.label * s, C.text)
    end
    for i, item in ipairs({ { 'ueb0201', '×4', '42.8', '480', 0.72 }, { 'uel0105', '×1', '4.1', '36', 0.18 } }) do
        local y = top + (i + 0.5) * row
        d.image(Unit(item[1]), left + 0.5 * row, y, row * 0.82, row * 0.82)
        d.label(item[2], left + 0.25 * w, y, 0.15 * w, M.secondaryText * s)
        d.label(item[3], left + 0.54 * w, y, 0.26 * w, M.text * s, C.hudMass)
        d.label(item[4], left + 0.84 * w, y, 0.26 * w, M.text * s, C.hudEnergy)
        Bar(d, left + row, y + row / 2 - 3, w - row - 6, 2, item[5], C.health)
    end
    local passive = o.economyPassive:Get()
    if o.economyTooltips:Get() and not passive then
        d.image('/textures/ui/common/game/cursors/selectable.dds',
            left + 0.38 * w, top + 1.5 * row, 16, 16, nil, 1, 7)
        local width = 212
        local x, y = 216 - width / 2, top + 3 * row + M.helpLineGap
        local lineY = y + 9
        local body = d.T('claretui.economy.pause') .. '\n' .. d.T('claretui.economy.controls')
        string.gsub(body, '[^\n]+', function(line)
            d.label(line, x + 8, lineY, width - 16, M.caption, C.text, true, Theme.Fonts.body)
            lineY = lineY + 12
        end)
        local height = lineY - y - 5
        d.rect(x, y, width, height, C.border, 1, 7)
        d.rect(x + 1, y + 1, width - 2, height - 2, C.canvas, 1, 8)
    end
    local note = Lock(d, o.economyLocked)
    if passive then note = d.T('claretui.economy.passive') end
    if note then d.label(note, 216, 23, 248, M.label) end
    return o.economyEnabled:Get()
end

Pages['claretui.positions.title'] = function(d, o)
    local s, a = Size(o.revealPositionsScale), Opacity(o.revealPositionsFillTransparency, 20)
    local plate = textures .. 'spawn-plate.png'
    local font = 'Arial Bold'
    for i, entry in ipairs({ { 111, 115, 'uef', 'Nova', '1500', C.hudShield },
            { 321, 68, 'cybran', 'Vega', '1720', C.hudDamage } }) do
        local x, y = entry[1], entry[2]
        d.image(plate, x, y, 108 * s, 44 * s, nil, a, 4)
        d.rect(x - 48 * s, y - 7 * s, 2 * s, 14 * s, entry[6], 1, 5)
        d.image(textures .. 'factionmarks/' .. entry[3] .. '.dds', x - 27 * s, y, 31 * s, 31 * s)
        d.label(entry[5], x + 17 * s, y - 9 * s, 50 * s, M.caption * s, C.text, nil, font)
        d.label(entry[4], x + 17 * s, y + 8 * s, 50 * s, M.text * s, C.hudValue, nil, font)
    end
    local seconds = Percent(o.revealPositionsDuration, 0, 600, 0)
    if seconds > 0 then d.label(string.format('%d:00', math.floor(seconds / 60)), 216, 24, 76, M.label) end
    return o.revealPositions:Get()
end

local function Mini(d, x, y, size, border)
    if border then d.rect(x - size/2 - 4, y - size/2 - 4, size+8, size+8, C.border) end
    d.image(textures .. 'preview/valley.png', x, y, size, size, nil, 1, 5,
        { u0=0.36, u1=0.78, v0=0, v1=1 })
    for i, spot in ipairs({ { -0.29, -0.25 }, { -0.22, -0.2 }, { 0.28, 0.32 }, { 0.21, 0.26 } }) do
        local side = math.max(3, size * 0.05)
        d.rect(x+spot[1]*size, y+spot[2]*size, side, side, i<=2 and C.hudShield or C.hudDamage, 1, 6)
    end
end

Pages['claretui.tab.minimap'] = function(d, o, core)
    local border = not core.minimapBorderless:Get()
    for i, x in ipairs({ 115, 317 }) do
        if i == 1 or not core.minimapAutoHide:Get() then
            Mini(d, x, 92, 102, border)
            if i == 1 then
                for _, offset in ipairs({ -1, 1 }) do
                    d.rect(x - 33, 75 + offset * 11, 33, 1, C.hudValue, 1, 7)
                    d.rect(x - 17 + offset * 16, 64, 1, 23, C.hudValue, 1, 7)
                end
            end
        else
            d.label(d.T('claretui.preview.hidden'), x, 92, 144, M.secondaryText)
        end
        d.label(d.T(i == 1 and 'claretui.preview.near' or 'claretui.preview.far'), x, 163, 164, M.label)
    end
end

-- One use case at a time. The selection, rollover and build previews can
-- share a shortcut, but only units with the corresponding range contribute.
local ranges = {
    { 'ringsDirectFire', 'direct_fire', 'AllMilitary' },
    { 'ringsIndirectFire', 'indirect_fire', 'IndirectFire' },
    { 'ringsAntiAir', 'anti_air', 'AntiAir' },
    { 'ringsAntiNavy', 'anti_navy', 'AntiNavy' },
    { 'ringsCountermeasure', 'countermeasure', 'Defense' },
    { 'ringsRadar', 'radar', 'Radar' },
    { 'ringsOmni', 'omni', 'Omni' },
    { 'ringsSonar', 'sonar', 'Sonar' },
    { 'ringsCounterIntel', 'counter_intel', 'CounterIntel' },
    { 'ringsRegenAura', 'regen_aura', 'RegenAura' },
}

local function AttackRange(o, focus)
    local first
    for _, spec in ipairs(ranges) do
        local option = o[spec[1]]
        if option == focus then return spec end
        if not first and option:Get() then first = spec end
    end
    return first
end

Pages['claretui.tab.rings'] = function(d, o, core, focus)
    local data = import('/mods/ClaretUI/modules/features/AllRingsData.lua')
    local function Hint(key) return d.T('claretui.range.' .. key) end
    local function Setting(key) return d.T('claretui.setting.rings_' .. key) end
    local function Key(option)
        return d.T(option:Get() == 'CONTROL' and 'claretui.key.control' or 'claretui.key.shift')
    end
    -- Keep the current example when changing only its minimap visibility.
    if focus and focus ~= o.ringsMinimap then d.rangeFocus = focus end
    local choice = d.rangeFocus
    local title, hint, detail, color, anchor, key
    local shown, center, diameter = true, 'cursor', 134
    if choice == o.ringBuildKey or choice == o.ringsActualBuild then
        title, color = Setting('build_key'), data.Style('Miscellaneous').color
        if choice == o.ringsActualBuild then
            -- During placement the queued destination uses Shift, even if
            -- the independent cursor shortcut is Ctrl.
            hint, anchor, key = Hint('placement'), Hint('waypoint'), d.T('claretui.key.shift')
            center, diameter = 'waypoint', o.ringsActualBuild:Get() and 140 or 112
        else
            hint, anchor, key = Hint('builder'), Hint('cursor'), Key(o.ringBuildKey)
        end
    elseif choice == o.allRings then
        title, hint, color = Hint('reclaim'), Hint('reclaimers'), data.Style('AllMilitary').color
        key, anchor = 'ALT', Hint('cursor')
    elseif choice == o.ringsRegenAuraAlways then
        title, hint, color = Setting('regen_aura_always'), Hint('aura'), data.Style('RegenAura').color
        center, anchor, shown = 'commander_generic', Hint('permanent'), choice:Get()
    elseif choice == o.ringsTransportTest then
        title, hint, color = Hint('transport'), Hint('cargo'), 'ffaa55ff'
        detail = Hint('board')
        center, anchor, shown = 'gunship1_transport', Hint('target'), choice:Get()
    else
        local spec = AttackRange(o, choice)
        if spec then
            title, color, shown = Setting(spec[2]), data.Style(spec[3]).color, o[spec[1]]:Get()
            hint = Hint(spec[3] == 'RegenAura' and 'aura' or 'weapon')
            if spec[3] ~= 'RegenAura' then detail = Hint('hover') end
        else
            title, hint, shown = Setting('attack_key'), Hint('none'), false
        end
        key, anchor = Key(o.ringSelectionKey), Hint('cursor')
    end

    local mini = o.ringsMinimap:Get()
    local x, y = mini and 135 or 113, 104
    if shown then d.image(range, x, y, diameter, diameter, color, 1, 4) end
    if center == 'waypoint' then
        d.image(textures .. 'rally/terminal.png', x, y, 18, 18, C.hudValue)
    elseif center ~= 'cursor' then
        d.image(Strategic(center), x, y, 28, 28)
    end
    if center == 'cursor' or center == 'gunship1_transport' then
        d.image('/textures/ui/common/game/cursors/selectable.dds', x+10, y+10, 24, 24, nil, 1, 7)
    end
    if mini then
        Mini(d, 40, 146, 44, true)
        if shown then d.image(range, 40, 146, diameter / 6, diameter / 6, color, 1, 7) end
    end

    local cx = 313
    d.rect(213, 36, 200, 136, C.canvas, 0.79)
    d.label(title, cx, 55, 188, M.text)
    d.label(hint, cx, detail and 79 or 88, 186, M.secondaryText)
    if detail then d.label(detail, cx, 96, 186, M.secondaryText) end
    if key then
        d.rect(cx-27, 111, 54, 22, C.raised, 1, 5)
        d.label(key, cx, 122, 50, M.label, C.hudValue)
    end
    d.label(shown and anchor or Hint('disabled'), cx, key and 151 or 134, 184,
        M.secondaryText, shown and C.hudValue or C.accentText)
    return o.allRings:Get()
end

Pages['claretui.rally.title'] = function(d, o)
    local palette = import('/mods/ClaretUI/modules/rally/Palette.lua')
    local lines = import('/mods/ClaretUI/modules/rally/ScreenLines.lua')
    local cfg = import('/mods/ClaretUI/modules/rally/Settings.lua').Read(o.rally, o.rallyMinimap)
    local ribbon = cfg.style == 2
    local width = palette.ScreenWidth(cfg.width, 1, cfg.style, false)
    local dir = textures .. 'rally/'
    local route = { { 82, 122, 'origin' }, { 161, 67, 'step' }, { 248, 103, 'step' }, { 358, 56, 'terminal' } }
    local function Line(a, b, weight, tint, alpha, layer, style)
        local q = lines.Quad(a[1], a[2], b[1], b[2], weight, 8, 8, 424, 184, 1, style)
        d.image(dir .. 'line-' .. q.kind .. '.png', (q.l+q.r)/2, (q.t+q.b)/2, q.r-q.l, q.b-q.t, tint, alpha, layer, q)
    end
    Portrait(d, 'ueb0101', 49, 132, 42)
    for i = 2, table.getn(route) do
        local a, b = route[i-1], route[i]
        Line(a, b, width * 1.25, C.canvas, cfg.opacity * 0.45, 4, ribbon)
        Line(a, b, width, C.accentText, cfg.opacity, 5, ribbon)
    end
    for _, point in ipairs(route) do
        local size = palette.MarkerSize(point[3], 1, false)
        d.image(dir .. point[3] .. '.png', point[1], point[2], size, size, C.accentText, cfg.opacity, 7)
    end
    if cfg.flow then
        local pulse = d.image(textures .. 'preview/pulse.png', 82, 122, 18, 18, C.hudValue, cfg.opacity, 6)
        d.flow(pulse, route)
    end
    if cfg.minimap then
        Mini(d, 370, 138, 64, true)
        Line({ 346, 154 }, { 365, 131 }, 4, C.accentText, 1, 6)
        Line({ 365, 131 }, { 392, 121 }, 4, C.accentText, 1, 6)
        d.image(dir .. 'terminal.png', 392, 121, 13, 13, C.accentText, 1, 7)
    end
    return o.rally.enabled:Get()
end

Pages['claretui.mex.title'] = function(d, o)
    local panel, overlay = o.mexPanel:Get(), o.mexOverlay:Get()
    -- Keep the panel available for adjusting its sliders with only map markers on.
    do
        local s = Size(o.mexPanelScale)
        local cells = {}
        for i, n in ipairs({ 8, 1, 3, 5, 0, 0, 2 }) do
            if n > 0 or o.mexPanelMode:Get() ~= 'dynamic' then
                table.insert(cells, { tier=math.ceil(i/3), count=n, paused=i==2, active=i==3 })
            end
        end
        local w, y = table.getn(cells) * 40 * s, (overlay or not panel) and 72 or 96
        local a = Opacity(o.mexPanelTransparency)
        d.rect(216-w/2-3, y-28*s, w+6, 56*s, C.canvas, a)
        for i, cell in ipairs(cells) do
            local x = 216 - w/2 + (i-0.5)*40*s
            if a == 1 then d.rect(x-19*s, y-26*s, 38*s, 52*s, C.raised, 1, 5) end
            d.label(tostring(cell.count), x, y-15*s, 32*s, M.secondaryText*s)
            local path = textures .. 'mexes/icon_structure' .. cell.tier .. '_mass_rest.dds'
            d.image(path, x, y+5*s, 23*s, 23*s, nil, cell.count == 0 and 0.35 or 1)
            if cell.paused then d.image('/textures/ui/common/game/strategicicons/pause_rest.dds', x,y+5*s,14*s,14*s,nil,1,7) end
            if cell.active or cell.paused then Bar(d, x-14*s,y+19*s,28*s,3*s,cell.paused and 0.32 or 0.75,C.health) end
        end
    end
    if overlay or not panel then
        local y = 133
        local size = 20 * Percent(o.mexOverlayScale, 50, 200, 100) / 100
        for i = 1, 3 do
            local x = 216 + (i-2) * 92
            d.image(Strategic('structure' .. i .. '_mass'), x, y, 42, 42)
            d.image(Tier(i), x, y, size, size, C.hudValue, 1, 7)
            if i == 2 then
                d.image(textures .. 'mexes/tier-progress-2.png', x, y+size/4, size, size/2, C.health, 1, 8,
                    { u0=0, v0=0.5, u1=1, v1=1 })
            end
        end
    end
    local note = Lock(d, o.mexPanelLocked)
    if not panel and overlay then
        d.label(d.T('claretui.preview.panelOff'), 362, 23, 106, M.label, C.accentText)
    end
    return panel or overlay, note
end

local upgrades = { { 'upgradeFactories', 'ueb0101' }, { 'mexNumbers', 'ueb1103' },
    { 'upgradeShields', 'ueb4202' }, { 'upgradeRadar', 'ueb3101' }, { 'upgradeSonar', 'ueb3202' } }

Pages['claretui.upgrade.title'] = function(d, o)
    local any = false
    for _, pair in ipairs(upgrades) do if o[pair[1]]:Get() then any = true end end
    local size = 22 * Percent(o.upgradeMarkerScale, 50, 200, 100) / 100
    for i, pair in ipairs(upgrades) do
        local x = 60 + (i-1) * 78
        Portrait(d, pair[2], x, 103, 44)
        if not any or o[pair[1]]:Get() then d.image(arrow, x+19, 81, size, size, nil, 1, 7) end
    end
    return any
end

Pages['claretui.engineers.title'] = function(d, o)
    local size = 22 * Percent(o.engineerIndicatorsScale, 50, 200, 100) / 100
    for i, id in ipairs({ 'uel0105', 'uel0208', 'uel0309' }) do
        local x = 56 + (i-1) * 81
        Portrait(d, id, x, 92, 42)
        if i ~= 2 or not o.engineerIndicatorsIdleOnly:Get() then
            d.image(Tier(i), x, 115, size, size, i == 2 and C.hudValue or C.hudDamage, 1, 7)
        end
    end
    for i = 1, 3 do
        local x, y = 301 + (i-1)*36, i==2 and 76 or 95
        d.image(Strategic('land' .. i .. '_engineer'), x, y, 22, 22)
        if not o.engineerIndicatorsHideFar:Get() and (i ~= 2 or not o.engineerIndicatorsIdleOnly:Get()) then
            d.image(Tier(i), x, y+14, size*0.74, size*0.74, i == 2 and C.hudValue or C.hudDamage, 1, 7)
        end
    end
    d.label(d.T('claretui.preview.near'), 137, 156, 210, M.label)
    d.label(d.T('claretui.preview.far'), 337, 156, 142, M.label)
    if o.engineerIndicatorsOptimize:Get() then d.label('≤ 128', 216, 23, 80, M.label, C.accentText) end
    return o.engineerIndicators:Get()
end

Pages['claretui.idle_buildings.title'] = function(d, o)
    local acu, factory = o.idleBuildings:Get(), o.idleFactories:Get()
    local size = 30 * Percent(o.idleMarkerScale, 50, 200, 100) / 100
    for i, id in ipairs({ 'uel0001', 'ueb0101' }) do
        local x = i == 1 and 133 or 299
        Portrait(d, id, x, 103, 60)
        if (i == 1 and acu) or (i == 2 and factory) or not (acu or factory) then
            d.image(idle, x+28, 68, size, size, nil, 1, 7)
        end
    end
    return acu or factory
end

local function ClassicList(d, o, layout, rows, showMap)
    local names, count = o.infoShareWorkNames:Get(), table.getn(rows)
    local s = Size(o.infoShareScale) * (showMap and 0.62 or 0.86)
    local w = math.min(showMap and 250 or 396, layout.width * s)
    local header = math.min(24, layout.header * s)
    local h = math.min(layout.row * s, (122 - header) / count)
    local left, top = (showMap and 141 or 216) - w/2, 96 - (h*count + header)/2
    local alpha = Opacity(o.infoShareTransparency)
    d.rect(left, top, w, header + h*count, C.canvas, alpha)
    d.rect(left, top, w, 2*s, C.accent, alpha, 5)
    d.label(d.T('claretui.infoshare.title'), left+10*s, top+header/2, w-20*s,
        math.min(header*0.68, M.heading*s), C.text, true)
    for i, row in ipairs(rows) do
        local y = top + header + (i-1)*h
        local side = math.min(layout.icon*s, h-4)
        local inset, iconX = layout.inset*s, left+8*s
        local cy = y+h/2-1
        local font = math.min(h*0.43, math.max(10, M.secondaryText*s))
        d.rect(left+inset, y, w-2*inset, h-2, C.surface, alpha, 5)
        d.rect(left+inset, y, (w-2*inset)*row.progress/100, h-2, C.accent, 1, 6)
        d.rect(iconX, cy-side/2, side, side, C.raised, 1, 7)
        d.image(row.icon, iconX+side/2, cy, side, side, nil, 1, 8)
        local x = iconX+side+6*s
        local width = left+w-x-42*s
        d.label(row.player, x, names and cy-h*0.21 or cy, width, font, C.muted, true)
        if names then d.label(row.name, x, cy+h*0.21, width, font, C.text, true) end
        d.label(row.status, left+w-24*s, cy, 36*s, font, C.accentText)
    end
end

Pages['claretui.infoshare.title'] = function(d, o)
    local style = import('/mods/ClaretUI/modules/InfoShareStyle.lua')
    local layout = style.Layout(o)
    local list, world = o.infoShareList:Get(), o.infoShareWorld:Get()
    local own, allies = o.infoShareOwn:Get(), o.infoShareAllies:Get()
    local rows = {}
    local function Add(visible, key, icon, progress, mapIcon, mine)
        if visible and ((mine and own) or (not mine and allies)) then
            local player = mine and d.T('claretui.infoshare.me') or 'Nova'
            local path = icon and Unit(icon) or UI.UIFile('/game/uef-enhancements/hamc_btn_up.dds', true)
            table.insert(rows, { kind=key == 'hqT2' and 'hq' or key, icon=path, name=d.T('claretui.infoshare.' .. key), progress=progress,
                status=progress .. '%', player=player, mapIcon=mapIcon })
        end
    end
    Add(o.infoShareExperimental:Get(), 'experimental', 'uel0401', 62, o.infoShareExperimentalIcon:Get())
    Add(o.infoShareSmd:Get(), 'smd', 'ueb4302', 34, o.infoShareSmdIcon:Get(), true)
    Add(o.infoShareAcu:Get(), 'acu', nil, 81, true)
    Add(o.infoShareHq:Get(), 'hqT2', 'ueb0201', 76, true, true)
    local count = table.getn(rows)
    local showList, showMap = list or not world, world or not list
    if showList and count > 0 and layout == style.Classic then
        ClassicList(d, o, layout, rows, showMap)
    elseif showList and count > 0 then
        local names, s = o.infoShareWorkNames:Get(), Size(o.infoShareScale)
        if showMap then s = s * 0.86 end
        local w = layout.width * s
        local h = math.min(layout.row * s, 116 / count)
        local x, top = showMap and 143 or 216, 99 - h * count / 2
        local inset, header = layout.inset*s, layout.header*s
        local left, line = x-w/2+inset, layout.line*s
        d.rect(x-w/2, top-header, w, h*count+header, C.canvas, Opacity(o.infoShareTransparency))
        if not o.infoShareLocked:Get() then d.rect(x-18*s, top-header/2, 36*s, 2*s, C.muted, 0.8, 5) end
        for i, row in ipairs(rows) do
            local y = top + (i-0.5)*h - line/2
            local side = math.min(layout.icon*s, h-4)
            d.image(row.icon, left+side/2, y, side, side)
            d.label(style.ListCaption(row, names), x+side/2-16*s, y, w-side-56*s, M.secondaryText*s, C.hudValue)
            d.label(row.status, x+w/2-21*s, y, 32*s, M.secondaryText*s, C.hudValue)
            Bar(d, left, top+i*h-line, w-inset*2, line, row.progress/100, C.health)
        end
    end
    if showMap then
        if o.infoShareSilo:Get() then Add(true, 'silo', 'ueb2305', 48, false, true) end
        local total, s = table.getn(rows), Size(o.infoShareLabelScale)
        local x = showList and 349 or 216
        local h = math.min(36, 124 / math.max(1, total))
        for i, row in ipairs(rows) do
            local y = 96 + (i-0.5-total/2)*h
            local side = math.min(22*s, h-2)
            local upgrade = row.kind == 'acu' or row.kind == 'hq'
            if row.mapIcon then d.image(row.icon, x-(upgrade and 62 or 49), y, side, side) end
            local font = upgrade and M.secondaryText or M.caption
            local width = upgrade and (showList and 108 or 170) or 92
            local center = upgrade and not showList and x+42 or x+(row.mapIcon and 12 or 0)
            d.label(style.MapCaption(row), center, y, width, font*s, C.hudValue)
        end
    end
    if not rows[1] then d.label(d.T('claretui.preview.empty'), 216, 96, 352, M.secondaryText) end
    return list or world, showList and Lock(d, o.infoShareLocked) or nil
end

local alerts = {
    { 'notificationsHQ', 'hq_land', 'ueb0201' },
    { 'notificationsACU', 'upgrade.AdvancedEngineering', 'uel0001' },
    { 'notificationsNuke', 'nuke' },
    { 'notificationsExperimental', 'experimental', 'uel0401' },
    { 'notificationsSmd', 'smd', 'ueb4302' },
}

Pages['claretui.notifications.title'] = function(d, o)
    local active = {}
    -- Keep a newly enabled event visible even in the one-message style.
    local previous = d.alerts
    d.alerts = {}
    for _, alert in ipairs(alerts) do
        if o[alert[1]]:Get() then
            d.alerts[alert] = true
            if previous and not previous[alert] then d.latest = alert end
            if alert == d.latest then
                table.insert(active, 1, alert)
            else
                table.insert(active, alert)
            end
        end
    end
    local enabled = active[1] ~= nil
    if not enabled then active = { alerts[1], alerts[3], alerts[5] } end
    local center = o.notificationsMode:Get() == 'center'
    local s = center and 1 or Size(o.notificationsScale)
    local count = center and 1 or math.min(3, table.getn(active))
    for i = 1, count do
        local alert = active[i]
        local text = d.T('claretui.notifications.' .. alert[2])
        local warning = alert[2] == 'smd' or alert[2] == 'nuke'
        if alert[2] == 'hq_land' then text = string.format(text, '2')
        elseif alert[2] == 'smd' then text = string.format(text, 1, 3)
        elseif alert[2] == 'experimental' then text = string.format(text, 'Fatboy') end
        local w, h = center and 356 or 252*s, center and 46 or 30*s
        local y = 99 + (i-0.5-count/2)*(h+4)
        if not center then
            d.rect(216-w/2, y-h/2, w, h, C.surface, 0.96)
            d.rect(216-w/2, y-h/2, 4*s, h, warning and C.warning or C.accent, 1, 5)
        end
        local path = alert[3] and Unit(alert[3]) or textures .. 'notifications/nuke-silo.png'
        d.image(path, 216-w/2+h*0.68, y, h*0.78, h*0.78)
        d.label(text, 216+h/2, y, w-h*1.6, center and M.title or M.buttonText*s)
    end
    -- All category switches stay visible even when the style shows one alert.
    for i, alert in ipairs(alerts) do
        d.rect(216 + (i-3)*20 - 7, 170, 14, 3, o[alert[1]]:Get() and C.accentText or C.disabled)
    end
    return enabled
end
