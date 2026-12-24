-- Broadcast graphics live outside the drawer, which Icons only hides.
local function Fit(label, value, pixels)
    if label:GetStringAdvance(value) <= pixels then return value end
    local endByte = 0
    while endByte < string.len(value) do
        local nextByte = endByte + 1
        while nextByte < string.len(value) do
            local byte = string.byte(value, nextByte + 1)
            if byte < 128 or byte >= 192 then break end
            nextByte = nextByte + 1
        end
        if label:GetStringAdvance(string.sub(value, 1, nextByte) .. '…') > pixels then break end
        endByte = nextByte
    end
    return string.sub(value, 1, endByte) .. '…'
end

-- Broadcast graphics have a separate palette from the Claret settings UI.
local flash, dim = 'fff1f4f4', 'ffd0d5d4'
local rule = '607c8586'
local art = '/mods/ClaretCinema/textures/ui/caster-'
local scrim = art .. 'scrim.png'
local teamColors = {'fff18473', 'ff75ded7', 'ffb6bc9d', 'ffc3b1cf'}
local symbols = {[0] = 'uef', 'aeon', 'cybran', 'seraphim'}
local function Faction(value)
    -- FAF armyData uses zero-based faction IDs. Also accept actual names.
    if type(value) == 'number' then return symbols[value] end
    if type(value) == 'string' then
        local name = string.lower(value)
        for _, symbol in pairs(symbols) do if symbol == name then return symbol end end
    end
end

local function Accent(team)
    return teamColors[math.mod(team - 1, table.getn(teamColors)) + 1]
end

local function Scale(parent, percent)
    local pixel = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    return math.min(pixel, parent.Width() / 1060, parent.Height() / 650) * (percent or 100) / 100
end

local function Surface(root, parent, scale, view)
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local UI = import('/lua/ui/uiutil.lua')
    local pixel = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local screen = view and view.screen or parent
    local drawScale = scale * (view and view.factor or 1)
    local L = ReUI.UI.FloorLayouter(drawScale)
    root:DisableHitTest()
    root.Depth:Set(function() return parent.Depth() + 40 end)
    local function Fill(x, y, w, h, color, depth, texture)
        local box = Bitmap(root)
        box:DisableHitTest()
        if texture then box:SetTexture(texture) else box:SetSolidColor(color) end
        box.Depth:Set(function() return root.Depth() + depth end)
        L(box):AtLeftTopIn(root, x, y):Width(w):Height(h)
        return box
    end
    local function Label(value, size, color, limit, strong, preserve)
        local font = strong and 'Arial Bold' or UI.bodyFont
        local label = UI.CreateText(root, '', size * scale / pixel, font, true)
        label:SetColor(color)
        label:DisableHitTest()
        label.Depth:Set(function() return root.Depth() + 3 end)
        local text = value
        if limit then
            local available = limit * scale
            if preserve then
                local advance = label:GetStringAdvance(value)
                if advance > available then
                    local fontPixels = math.max(1, math.floor(size * scale * available / advance))
                    repeat
                        size = fontPixels / scale
                        label:SetFont(font, fontPixels / pixel)
                        fontPixels = fontPixels - 1
                    until fontPixels == 0 or label:GetStringAdvance(value) <= available
                end
            else
                text = Fit(label, value, available)
            end
        end
        local width = math.ceil(label:GetStringAdvance(text) / scale)
        -- Measure with the live font before shrinking; tiny glyph rounding
        -- must not change the miniature's panel width.
        if view then label:SetFont(font, math.max(1, size * drawScale) / pixel) end
        label:SetText(text)
        return label, width, size
    end
    local function Name(value, size, limit)
        return Label(value, size, flash, limit, true, true)
    end
    local function Measure(values, size, strong)
        if not values[1] then return 0 end
        local font = strong and 'Arial Bold' or UI.bodyFont
        local probe = UI.CreateText(root, '', size * scale / pixel, font, true)
        local width = 0
        for _, value in ipairs(values) do width = math.max(width, probe:GetStringAdvance(value)) end
        probe:Destroy()
        return math.ceil(width / scale)
    end
    local function Icon(faction, x, y, size)
        local name = Faction(faction)
        if name then
            return Fill(x, y, size, size, nil, 2, '/textures/ui/common/faction_icon-lg/' .. name .. '_ico.dds')
        end
    end
    return {Fill = Fill, Label = Label, Name = Name, Measure = Measure, Icon = Icon, L = L,
        w = screen.Width() / scale, h = screen.Height() / scale,
        scale = scale, animate = not view and UI.GetAnimationPrefs(),
        T = ReUI.ClaretCore.Localization.Text}
end

local function Ease(t, start, finish)
    local p = math.max(0, math.min(1, (t - start) / (finish - start)))
    return p * p * (3 - 2 * p)
end

local function Animate(root, animate, paint, enter, exit)
    local phase = animate and 0 or 1
    local function Paint()
        local amount = Ease(phase, 0, 1)
        root:SetAlpha(amount, true)
        paint(amount, phase)
    end
    Paint()
    root.OnFrame = function(self, dt)
        -- Texture creation or a late arrival frame must not skip the reveal.
        phase = math.min(1, phase + math.min(dt, 0.08) / (enter or 0.24))
        Paint()
        if phase == 1 then self:SetNeedsFrameUpdate(false) end
    end
    if animate then root:SetNeedsFrameUpdate(true) end
    return {
        Fade = function()
            if not animate or phase == 0 then return nil end
            root:SetNeedsFrameUpdate(false)
            local initial = phase
            return function(elapsed)
                phase = math.max(0, initial - elapsed / (exit or 0.18))
                Paint()
                return phase == 0
            end
        end,
        Destroy = function() root:Destroy() end,
    }
end

local function Badge(ui, w, h, accent)
    local Fill = ui.Fill
    local line = math.max(1, 1 / ui.scale)
    local background = Fill(0, 0, w + 23, h + 18, nil, 1, scrim)
    Fill(12, 8, 3, 14, accent, 2)
    Fill(12, 26, w - 24, line, rule, 2)
    local bottom = Fill(12, h - 5, w - 24, line, rule, 2)
    return Fill(12, h - 5, math.min(88, w - 24), 2, accent, 2), background, bottom
end

local function Bounds(ui, x, y, w, h)
    return x / ui.w, y / ui.h, (w + 23) / ui.w, (h + 18) / ui.h
end

local function DrawPlayer(root, parent, player, index, count, percent, pane, position, view)
    -- Keep even a two-line card and its shadow within the lower half.
    local screen = view and view.screen or parent
    local ui = Surface(root, parent, math.min(Scale(screen, percent), screen.Width() / 440, screen.Height() / 224), view)
    local L, Fill, Label = ui.L, ui.Fill, ui.Label
    local accent = Accent(player.team)
    local meta = ui.T('cinema.caster_team') .. ' ' .. player.team .. '  ·  ' .. string.format('%02d/%02d', index, count)
    local header, mw = Label(meta, 15, flash, 228, true)
    local badge = Faction(player.faction) and 38 or 0
    local nameX = 12 + badge
    local rating, rw = nil, 0
    if player.rating then rating, rw = Label(tostring(player.rating), 19, dim, 74) end
    local scoreW = rating and rw + 29 or 0
    local name, nw, font = ui.Name(player.nick, 30, ui.w - 48 - nameX - scoreW - 16)
    local clan, cw = nil, 0
    if player.clan then clan, cw = Label('[' .. player.clan .. ']', 14, dim, 180) end
    local w, h = math.max(178, mw + 30, nameX + nw + scoreW + 16, nameX + cw + 16), clan and 88 or 71
    local defaultX = math.min(ui.w * 0.5 + 58, ui.w - w - 24)
    local defaultY = math.min(ui.h * 0.5 + 10, ui.h - h - 24)
    if pane then
        root.Depth:Set(function() return parent.Depth() + 18 end)
        local right = (pane.Left() - parent.Left()) / ui.scale
        local bottom = (pane.Bottom() - parent.Top()) / ui.scale
        if right > ui.w / 2 then defaultX = math.max(16, right - w - 32) end
        if bottom + h + 30 <= ui.h then defaultY = math.max(defaultY, bottom + 8) end
    end
    local x, y
    local function Position(value)
        x, y = defaultX, defaultY
        if value then
            x = math.max(15, math.min(value.x * ui.w, ui.w - w - 23))
            y = math.max(0, math.min(value.y * ui.h, ui.h - h - 18))
        end
    end
    Position(position)
    L(root):Width(w):Height(h)
    local rail = Badge(ui, w, h, accent)
    if badge > 0 then ui.Icon(player.faction, 12, 33, 30) end
    if rating then
        local scoreX = w - rw - 12
        Fill(scoreX - 10, 39, 1, 19, rule, 2)
        L(rating):AtLeftTopIn(root, scoreX, 37)
    end
    if clan then L(clan):AtLeftTopIn(root, nameX, 64) end
    L(header):AtLeftTopIn(root, 22, 6)
    L(name):AtLeftTopIn(root, nameX, 30 + (30 - font) / 2)
    local card = Animate(root, not pane and ui.animate, function(amount)
        L(root):AtLeftTopIn(parent, x - 15 * (1 - amount), y)
        L(rail):Width(math.max(1, math.min(88, w - 24) * amount))
    end)
    card.defaultLeft = defaultX * ui.scale
    card.scale = ui.scale
    if view then
        card.SetPosition = function(value)
            Position(value)
            L(root):AtLeftTopIn(parent, x, y)
        end
        card.Position = function() return x / ui.w, y / ui.h end
        card.Bounds = function() return Bounds(ui, x, y, w, h) end
    end
    return card
end

local function Overlap(a, b)
    return a.x < b.x + b.w + 5 and a.x + a.w + 5 > b.x
        and a.y < b.y + b.h + 5 and a.y + a.h + 5 > b.y
end

-- Seed each callout with its own projected spawn; try successively more
-- separated cells without relocating an off-screen/unknown world position.
local function LabelCell(x, y, w, h, bounds, reserved, range)
    for _, distance in ipairs({24, 37, 53, 72, 98, 126}) do
        if distance > range then return nil end
        for _, vertical in ipairs({0, -1, 1}) do
            local top = y - h / 2 + vertical * distance
            for _, left in ipairs({x + distance, x - w - distance}) do
                local cell = {x = left, y = top, w = w, h = h}
                if left >= bounds.left and top >= bounds.top and left + w <= bounds.right and top + h <= bounds.bottom then
                    local taken = false
                    for _, other in ipairs(reserved) do
                        if Overlap(cell, other) then taken = true; break end
                    end
                    if not taken then return cell end
                end
            end
        end
    end
end

local function Projector(ui, parent)
    local ok, view, ox, oy, width, height = pcall(function()
        local main = import('/lua/ui/game/worldview.lua').GetWorldViews().WorldCamera
        if main and not main:IsHidden() then
            return main, (main.Left() - parent.Left()) / ui.scale, (main.Top() - parent.Top()) / ui.scale,
                main.Width() / ui.scale, main.Height() / ui.scale
        end
    end)
    if not ok or not view then return nil end
    local bounds = {left = math.max(12, ox + 8), top = math.max(12, oy + 8),
        right = math.min(ui.w - 12, ox + width - 8), bottom = math.min(ui.h - 12, oy + height - 8)}
    local function Position(player)
        if not player.knownStart or not player.x then return end
        local projected, x, y = pcall(function()
            local p = view:Project({player.x, player.y, player.z})
            if p then return p.x / ui.scale, p.y / ui.scale end
        end)
        if projected and type(x) == 'number' and type(y) == 'number'
            and x >= 0 and x <= width and y >= 0 and y <= height then return ox + x, oy + y end
    end
    return Position, bounds
end

local function SpawnCards(ui, root, teams, reserved, Position, bounds)
    if not Position then return end
    local players = {}
    -- Reserve a clear circle around every visible spawn before placing a label.
    for i, team in ipairs(teams) do
        for row, player in ipairs(team) do
            local x, y = Position(player, i, row)
            if x then
                table.insert(players, {x = x, y = y, player = player, team = i})
                table.insert(reserved, {x = x - 18, y = y - 18, w = 36, h = 36})
            end
        end
    end
    local sizes = {
        {font = 23, h = 37, icon = 26, margin = 10, limit = 164, range = 72},
        {font = 18, h = 29, icon = 19, margin = 8, limit = 116, range = 126},
    }
    for _, item in ipairs(players) do
        local player, faction = item.player, Faction(item.player.faction)
        for _, spec in ipairs(sizes) do
            local text, tw, font = ui.Name(player.nick, spec.font, spec.limit)
            local inset = spec.margin + (faction and spec.icon + 7 or 0)
            local cell = LabelCell(item.x, item.y, inset + tw + spec.margin + 2, spec.h, bounds, reserved, spec.range)
            if cell then
                table.insert(reserved, cell)
                local accent = Accent(item.team)
                ui.Fill(cell.x, cell.y, cell.w, cell.h, 'eb101416', 1)
                ui.Fill(cell.x, cell.y, 3, cell.h, accent, 2)
                ui.Fill(cell.x + 3, cell.y + cell.h - 2, cell.w - 3, 2, accent, 2)
                if faction then ui.Icon(player.faction, cell.x + spec.margin, cell.y + (cell.h - spec.icon) / 2, spec.icon) end
                ui.L(text):AtLeftTopIn(root, cell.x + inset, cell.y + (cell.h - font) / 2 - 1)
                break
            else text:Destroy() end
        end
    end
end

local function PreviewSpawnPositions(ui, parent, pane, reserved)
    local scale = ui.scale
    table.insert(reserved, {x = (pane.Left() - parent.Left()) / scale, y = (pane.Top() - parent.Top()) / scale,
        w = (pane.Right() - pane.Left()) / scale, h = (pane.Bottom() - pane.Top()) / scale})
    local board = reserved[1]
    local bottom = board.y + board.h
    local y = board.y >= ui.h - bottom and board.y / 2 or (bottom + ui.h) / 2
    local function Position(_, team, row)
        if row == 1 then return board.x + board.w * (team == 1 and 0.25 or 0.75), y end
    end
    return Position, {left = 12, top = 12, right = ui.w - 12, bottom = ui.h - 12}
end

local function Layer(root, parent, scale, view)
    local group = import('/lua/maui/group.lua').Group(root)
    local ui = Surface(group, parent, scale, view)
    group.Depth:Set(function() return root.Depth() + 1 end)
    return group, ui
end

local function Roster(root, parent, team, left, step, scale)
    local group, ui = Layer(root, parent, scale)
    local L, Label = ui.L, ui.Label
    -- The two 351-unit wings and outer 78-unit rating gutters are part of caster-row.png.
    local width = 351
    L(group):Width(width):Height(step * table.getn(team))
    local icon = math.min(32, step - 6)
    local font = math.min(23, step - 9)
    for j, player in ipairs(team) do
        local cy = (j - 0.5) * step
        ui.Icon(player.faction, (left and width - 28 or 28) - icon / 2, cy - icon / 2, icon)
        local inset = Faction(player.faction) and 55 or 14
        local name, nw, size = ui.Name(player.nick, font, width - 90 - inset)
        L(name):AtLeftTopIn(group, left and width - inset - nw or inset, cy - size / 2 - 1)
        if player.rating then
            local rating, rw = Label(tostring(player.rating), 16, 'ffb6c5d6', 68)
            L(rating):AtLeftTopIn(group, (left and 39 or width - 39) - rw / 2, cy - 9)
        end
    end
    return function(cx, y, slide)
        local x = left and cx - 400 or cx + 49
        L(group):AtLeftTopIn(root, x + (left and -1 or 1) * 10 * (1 - slide), y)
        group:SetAlpha(slide, true)
    end
end

local function ClassicRoster(root, parent, team, left, step, scale)
    local group, ui = Layer(root, parent, scale)
    local L, Label = ui.L, ui.Label
    local width, side = 324, left and 1 or 2
    local function Outer(inset, w) return left and inset or width - inset - w end
    local function Inner(inset, w) return left and width - inset - w or inset end
    L(group):Width(width):Height(40 + step * table.getn(team))
    local ratings = false
    for _, player in ipairs(team) do if player.rating then ratings = true end end
    local title, tw = Label(ui.T('cinema.caster_team') .. ' ' .. side, 19, Accent(side), width - 130, true)
    L(title):AtLeftTopIn(group, Outer(12, tw), 6)
    if ratings then
        local heading, hw = Label(ui.T('cinema.caster_rating'), 13, dim, 82, true)
        L(heading):AtLeftTopIn(group, Inner(10, hw), 10)
    end
    local rail = ui.Fill(0, 34, width, 2, Accent(side), 2)
    local icon, font = math.min(27, step - 6), math.min(21, step - 8)
    for j, player in ipairs(team) do
        local y = 40 + (j - 1) * step
        if j > 1 then ui.Fill(0, y, width, math.max(1, 1 / scale), '343f6078', 2) end
        ui.Icon(player.faction, Outer(12, icon), y + (step - icon) / 2, icon)
        local inset = 22 + icon
        local name, nw, size = ui.Name(player.nick, font, width - inset - (ratings and 96 or 12))
        L(name):AtLeftTopIn(group, Outer(inset, nw), y + (step - size) / 2 - 1)
        if player.rating then
            local rating, rw = Label(tostring(player.rating), 17, 'ffb2c7d7', 78, true)
            L(rating):AtLeftTopIn(group, Inner(10, rw), y + (step - 17) / 2 - 1)
        end
    end
    return function(cx, y, slide, reveal)
        local x = left and cx - 54 - width or cx + 54
        L(group):AtLeftTopIn(root, x + (left and -1 or 1) * 14 * (1 - slide), y)
        local length = math.max(1, width * reveal)
        L(rail):AtLeftTopIn(group, Inner(0, length), 34):Width(length)
        group:SetAlpha(slide, true)
    end
end

local function DrawTeam(root, parent, team, roster, anchor, percent, pane, position, view)
    local screen = view and view.screen or parent
    local total = table.getn(roster)
    local ui = Surface(root, parent, math.min(Scale(screen, percent), screen.Width() / 320,
        screen.Height() / (2 * (84 + 32 * total))), view)
    if pane then
        ui.animate = false
        root.Depth:Set(function() return parent.Depth() + 18 end)
    end
    local L = ui.L
    local step = math.min(42, math.floor((ui.h / 2 - 84) / total))
    local icon, font = math.min(30, step - 4), math.min(24, step - 6)
    local names, ratings, hasFaction = {}, {}, false
    for _, player in ipairs(roster) do
        table.insert(names, player.nick)
        if player.rating then table.insert(ratings, tostring(player.rating)) end
        if Faction(player.faction) then hasFaction = true end
    end
    local meta = ui.T('cinema.caster_team') .. ' ' .. team .. '  ·'
    local headerW = 42 + ui.Measure({meta}, 15, true) + ui.Measure({string.format('%02d/%02d', total, total)}, 15, true)
    local nameX = 12 + (hasFaction and icon + 8 or 0)
    local ratingW = ui.Measure(ratings, 19)
    local scoreW = ratingW > 0 and ratingW + 24 or 0
    local w = math.min(ui.w - 56, math.max(headerW, nameX + ui.Measure(names, font, true) + scoreW + 12))
    local h, count = 36, 0
    local function Align(left)
        local limit = ui.w
        if pane and pane.Left() > parent.Left() + parent.Width() / 2 then
            limit = (pane.Left() - parent.Left()) / ui.scale
        end
        return math.max(24, math.min(left / ui.scale, limit - w - 32))
    end
    local x, baseline
    local function Position(value)
        x, baseline = Align(anchor), ui.h / 2 - 30
        if value then
            x = math.max(28, math.min(value.x * ui.w, ui.w - w - 23))
            -- Save the bottom edge so new rows still grow upwards. Leave room
            -- for all of this team's rows, not just the ones already shown.
            baseline = math.max(36 + step * total, math.min(value.y * ui.h, ui.h - 18))
        end
    end
    Position(position)
    L(root):AtLeftTopIn(parent, x, baseline - h):Width(w):Height(h)
    local rail, background, bottom = Badge(ui, w, h, Accent(team))
    local title, tw = ui.Label(meta, 15, flash, nil, true)
    L(title):AtLeftTopIn(root, 22, 6)
    local counter = ui.Label('', 15, flash, 86, true)
    local shown
    local line = math.max(1, 1 / ui.scale)
    local fromX, targetX = x, x
    local move, reveal, newest = 1, 1, nil
    local function Paint(movingOnly)
        local enter = count == 1 and Ease(reveal, 0, 0.75) or 1
        x = fromX + (targetX - fromX) * Ease(move, 0, 1)
        local grow = Ease(reveal, 0, 0.78)
        local height = h - step * (1 - grow)
        L(root):AtLeftTopIn(parent, x - 24 * (1 - enter), baseline - height)
        if movingOnly then return end
        local row = Ease(reveal, 0.22, 1)
        L(root):Height(height)
        if count == 1 then root:SetAlpha(enter, true) end
        L(background):Height(height + 18)
        L(bottom):AtLeftTopIn(root, 12, height - 5)
        L(rail):AtLeftTopIn(root, 12, height - 5):Width(math.max(1, (w - 24) * (count - 1 + row) / total))
        L(newest):AtLeftTopIn(root, -16 * (1 - row), h - step - 8)
        newest:SetAlpha(row, true)
        local flip = Ease(reveal, 0, 0.65)
        local old = count > 1 and flip < 0.5
        local number = old and count - 1 or count
        if shown ~= number then
            shown = number
            counter:SetText(string.format('%02d/%02d', shown, total))
        end
        local shift = old and -flip or (1 - flip)
        L(counter):AtLeftTopIn(root, 30 + tw, 6 + 10 * shift)
        counter:SetAlpha(count == 1 and flip or math.abs(2 * flip - 1), true)
    end
    root.OnFrame = function(self, dt)
        local delta = math.min(dt, 0.08)
        local movingOnly = reveal == 1
        reveal = math.min(1, reveal + delta / 0.36)
        move = math.min(1, move + delta / 0.22)
        Paint(movingOnly)
        if reveal == 1 and move == 1 then self:SetNeedsFrameUpdate(false) end
    end
    local function MoveTo(left)
        fromX, targetX = x, left
        move = ui.animate and fromX ~= targetX and 0 or 1
        Paint()
        root:SetNeedsFrameUpdate(move < 1 or reveal < 1)
    end
    local function Add(player)
        if reveal < 1 then reveal = 1; Paint() end
        count, h = count + 1, h + step
        local group, layer = Layer(root, parent, ui.scale, view)
        L(group):Width(w):Height(step)
        if count > 1 then layer.Fill(12, 0, w - 24, line, rule, 2) end
        layer.Icon(player.faction, 12, (step - icon) / 2, icon)
        if player.rating then
            local score, rw = layer.Label(tostring(player.rating), 19, dim)
            L(score):AtLeftTopIn(group, w - 12 - rw, (step - 19) / 2)
            layer.Fill(w - 12 - ratingW - 12, (step - 19) / 2, line, 19, rule, 2)
        end
        local name, _, size = layer.Name(player.nick, font, w - nameX - scoreW - 12)
        L(name):AtLeftTopIn(group, nameX, (step - size) / 2 - 1)
        newest, reveal = group, ui.animate and 0 or 1
        MoveTo(targetX)
    end
    return {
        Add = Add,
        scale = ui.scale,
        Align = function(card) if not position then MoveTo(Align(card.defaultLeft)) end end,
        SetPosition = view and function(value)
            Position(value)
            MoveTo(x)
        end,
        Position = view and function() return x / ui.w, baseline / ui.h end,
        Bounds = view and function() return Bounds(ui, x, baseline - h, w, h) end,
        Depart = function(progress)
            if progress < 0.5 then return false end
            if progress >= 0.8 or not ui.animate then return true end
            if reveal < 1 or move < 1 then
                reveal, move = 1, 1
                Paint()
                root:SetNeedsFrameUpdate(false)
            end
            local out = Ease(progress, 0.5, 0.8)
            L(root):AtLeftTopIn(parent, x - 28 * out, baseline - h)
            L(rail):Width(math.max(1, (w - 24) * (1 - out)))
            root:SetAlpha(1 - out, true)
            return false
        end,
        Destroy = function() root:Destroy() end,
    }
end

local function BoardPosition(ui, parent, width, height, pane)
    local cx, cy = ui.w / 2, ui.h / 2
    if pane then
        -- Use the same dimensions as playback. Only move the sample around the open drawer.
        local left = (pane.Left() - parent.Left()) / ui.scale
        local right = (pane.Right() - parent.Left()) / ui.scale
        local bottom = (pane.Bottom() - parent.Top()) / ui.scale
        local top = (pane.Top() - parent.Top()) / ui.scale
        if ui.w - right >= width + 24 then cx = (right + ui.w) / 2
        elseif left >= width + 24 then cx = left / 2
        elseif ui.h - bottom >= height + 24 then cy = (bottom + ui.h) / 2
        elseif top >= height + 24 then cy = top / 2
        else cy = ui.h - height / 2 - 12 end
    end
    return cx, cy - height / 2
end

local function Board(root, ui, parent, width, height, pane)
    local cx, y = BoardPosition(ui, parent, width, height, pane)
    local x = cx - width / 2
    ui.Fill(x, y, width, height, nil, 1, art .. 'wing.png')
    local logo = ui.Fill(cx - 129, y + 12, 258, 37, nil, 3, art .. 'faf.png')
    local length = width / 2 - 164
    local line = math.max(1, 1 / ui.scale)
    ui.Fill(x + 24, y + 30, length, line, '805c809a', 2)
    ui.Fill(cx + 140, y + 30, length, line, '805c809a', 2)
    return cx, y, logo
end

local function ClassicBoard(root, ui, parent, pane, count)
    local step = math.min(42, math.floor((ui.h - 152) / count))
    local height = 116 + count * step
    local cx, top, logo = Board(root, ui, parent, 800, height, pane)
    local mid = top + (height + 40) / 2
    local line = math.max(1, 1 / ui.scale)
    if mid > top + 92 then ui.Fill(cx, top + 64, line, mid - top - 92, '805c809a', 2) end
    if top + height > mid + 52 then ui.Fill(cx, mid + 28, line, top + height - mid - 52, '805c809a', 2) end
    return cx, top, height, top + 58, step, mid, logo, 68
end

local function BroadcastBoard(root, ui, parent, pane, count, teams)
    local step = math.min(48, math.floor((ui.h - 140) / count))
    local height = 104 + count * step
    local cx, top = BoardPosition(ui, parent, 800, height, pane)
    local x, rows = cx - 400, top + 75
    local mid = rows + count * step / 2
    local language = ReUI.ClaretCore.Localization.GetLanguage() == 'ru' and 'ru' or 'en'
    local ink = 'ff0a1019'
    ui.Fill(x, top, 800, height, ink, 1)
    ui.Fill(x, top, 800, 72, nil, 2, art .. 'header.png')
    local titles = ui.Fill(x, top, 800, 72, nil, 3, art .. 'titles-' .. language .. '.png')
    ui.Fill(x, top + height - 26, 800, 26, nil, 2, art .. 'base.png')
    for i = 1, count do
        local y = rows + (i - 1) * step
        ui.Fill(x, y, 800, step, nil, 2, art .. 'row.png')
        -- Avoid empty slots when alliances have different numbers of players.
        if not teams[1][i] then ui.Fill(x, y, 351, step, ink, 3) end
        if not teams[2][i] then ui.Fill(x + 449, y, 351, step, ink, 3) end
    end
    local line = math.max(1, 1 / ui.scale)
    local length = mid - rows - 44
    if length > 0 then
        ui.Fill(cx - line / 2, rows + 8, line, length, 'ff354455', 3)
        ui.Fill(cx - line / 2, mid + 36, line, length, 'ff354455', 3)
    end
    return cx, top, height, rows, step, mid, titles, math.min(66, count * step * 1.5)
end

local function Versus(root, ui, parent, teams, pane, count, classic, showSpawnCards)
    local background = classic and ClassicBoard or BroadcastBoard
    local roster = classic and ClassicRoster or Roster
    local cx, top, height, rows, step, mid, titles, badgeWidth = background(root, ui, parent, pane, count, teams)
    local left = roster(root, parent, teams[1], true, step, ui.scale)
    local right = roster(root, parent, teams[2], false, step, ui.scale)
    local badge = ui.Fill(cx, mid, 1, 1, nil, 4, art .. 'vs.png')
    local labels
    if showSpawnCards ~= false then
        local layer
        labels, layer = Layer(root, parent, ui.scale)
        ui.L(labels):AtLeftTopIn(root, 0, 0):Width(ui.w):Height(ui.h)
        local reserved = {{x = cx - 400, y = top, w = 800, h = height}}
        local position, bounds
        if pane then position, bounds = PreviewSpawnPositions(layer, parent, pane, reserved)
        else position, bounds = Projector(layer, parent) end
        SpawnCards(layer, labels, teams, reserved, position, bounds)
    end
    return Animate(root, ui.animate, function(_, phase)
        local slide = Ease(phase, 0, 0.65)
        local reveal = classic and Ease(phase, 0.12, 0.76)
        left(cx, rows, slide, reveal)
        right(cx, rows, slide, reveal)
        local size = badgeWidth * (0.82 + 0.18 * Ease(phase, 0.22, 0.76))
        local h = size * 38 / 72
        ui.L(badge):AtLeftTopIn(root, cx - size / 2, mid - h / 2):Width(size):Height(h)
        badge:SetAlpha(Ease(phase, 0.24, 0.74))
        titles:SetAlpha(Ease(phase, 0, 0.55))
        if labels then labels:SetAlpha(Ease(phase, 0.58, 1), true) end
    end, 0.86, 0.44)
end

local function DrawMatchup(root, parent, teams, percent, pane, classic, showSpawnCards)
    local number, count, players = table.getn(teams), 0, 0
    for _, team in ipairs(teams) do
        count = math.max(count, table.getn(team))
        players = players + table.getn(team)
    end
    local columns = number > 2 and 2 or 1
    local rows = math.ceil(players / columns)
    local width = number == 2 and 800 or 368 * columns + 32
    local scale = math.min(Scale(parent, percent), parent.Width() / (width + 48),
        parent.Height() / (number == 2 and (classic and 152 or 140) + 32 * count or 116 + 32 * rows))
    local ui = Surface(root, parent, scale)
    if pane then
        ui.animate = false
        root.Depth:Set(function() return parent.Depth() + 18 end)
    end
    local L, Label, T = ui.L, ui.Label, ui.T
    L(root):AtLeftTopIn(parent, 0, 0):Width(ui.w):Height(ui.h)
    if number == 2 then
        local board = Versus(root, ui, parent, teams, pane, count, classic, showSpawnCards)
        board.scale = scale
        return board
    end
    -- One entry per player keeps mixed teams and FFA within the same fitted frame.
    local stride = math.min(40, math.floor((ui.h - 116) / rows))
    local height = 80 + rows * stride
    local cx, top = Board(root, ui, parent, width, height, pane)
    local left, index = cx - width / 2, 0
    for i, team in ipairs(teams) do
        for _, player in ipairs(team) do
            local x = left + 24 + math.floor(index / rows) * 368
            local y = top + 60 + math.mod(index, rows) * stride + stride / 2
            local title = Label(T('cinema.caster_team') .. ' ' .. i, 14, Accent(i), 116, true)
            L(title):AtLeftTopIn(root, x, y - 7)
            ui.Icon(player.faction, x + 120, y - 12, 24)
            local name, _, size = ui.Name(player.nick, 19, 196)
            L(name):AtLeftTopIn(root, x + 152, y - size / 2)
            index = index + 1
        end
    end
    if not pane and showSpawnCards ~= false then
        SpawnCards(ui, root, teams, {{x = left, y = top, w = width, h = height}}, Projector(ui, parent))
    end
    return Animate(root, ui.animate, function() end, 0.54, 0.32)
end

local function CreateControl(attach, parent, value, index, count, percent, pane, position, view)
    local root = import('/lua/maui/group.lua').Group(parent)
    local ok, card = pcall(attach, root, parent, value, index, count, percent, pane, position, view)
    if not ok then root:Destroy(); error(card) end
    return card
end

function Create(parent, player, index, count, percent, position)
    return CreateControl(DrawPlayer, parent, player, index, count, percent, nil, position)
end

local samples = {
    {
        {team = 1, nick = 'Orion', faction = 0, rating = 2041},
        {team = 1, nick = 'NorthWind', faction = 2, rating = 1750},
        {team = 1, nick = 'Echo', faction = 1, rating = 1530},
        {team = 1, nick = 'Vega', clan = 'FAF', faction = 3, rating = 1260},
    },
    {
        {team = 2, nick = 'Helix', faction = 1, rating = 1995},
        {team = 2, nick = 'RedShift', faction = 3, rating = 1812},
        {team = 2, nick = 'Falcon', faction = 0, rating = 1576},
        {team = 2, nick = 'Sol', faction = 2, rating = 1198},
    },
}

local function IntroSample(parent, playerPercent, teamPercent, pane, playerPosition, teamPosition, view)
    local card = CreateControl(DrawPlayer, parent, samples[1][4], 4, 8, playerPercent, pane, playerPosition, view)
    local list
    local ok, reason = pcall(function()
        list = CreateControl(DrawTeam, parent, 1, samples[1], card.defaultLeft, teamPercent, pane, teamPosition, view)
        for i = 1, 3 do list.Add(samples[1][i]) end
    end)
    local function Destroy()
        card.Destroy()
        if list then list.Destroy() end
    end
    if not ok then Destroy(); error(reason) end
    return card, list, Destroy
end

function Miniature(board, screen, playerPercent, teamPercent, playerPosition, teamPosition)
    return IntroSample(board, playerPercent, teamPercent, nil, playerPosition, teamPosition,
        {screen = screen, factor = board.Width() / screen.Width()})
end

function Preview(parent, percent, pane, teamPercent, matchupPercent, kind, classic, playerPosition, teamPosition, showSpawnCards)
    local function Fitted(control, selected)
        local size = math.floor(control.scale * 100 / Scale(parent) + 0.5)
        if size < selected then return size end
    end
    if kind == 'matchup' then
        local board = CreateControl(DrawMatchup, parent, samples, matchupPercent, pane, classic, showSpawnCards)
        board.fitted = Fitted(board, matchupPercent)
        return board
    end
    local card, list, Destroy = IntroSample(parent, percent, teamPercent, pane, playerPosition, teamPosition)
    local fitted
    if kind == 'team' then fitted = Fitted(list, teamPercent)
    else fitted = Fitted(card, percent) end
    return {Destroy = Destroy, fitted = fitted}
end

function Team(parent, team, roster, anchor, percent, position)
    return CreateControl(DrawTeam, parent, team, roster, anchor, percent, nil, position)
end

function Matchup(parent, teams, percent, classic, showSpawnCards)
    return CreateControl(DrawMatchup, parent, teams, percent, nil, classic, showSpawnCards)
end
