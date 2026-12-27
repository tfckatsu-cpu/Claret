-- One row per project, with a collapsible total for recurring upkeep.
local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local Group = import('/lua/maui/group.lua').Group
local Dragger = import('/lua/maui/dragger.lua').Dragger
local Helpers = import('/lua/maui/layouthelpers.lua')
local UI = import('/lua/ui/uiutil.lua')
local Tooltip = import('/lua/ui/game/tooltip.lua')
local Common = import('/lua/ui/game/gamecommon.lua')
local C, M = Theme.Colors, Theme.Metrics
local LIMIT = 5
local regular = {
    width = M.launcherWidth + M.coreRowStep, title = M.buttonHeight,
    step = M.rowHeight, small = M.markerLayoutHandle, pad = M.panelGap / 2, gap = M.helpLineGap,
    inset = { mass = 104, energy = 32 },
}
local compact = {
    width = M.launcherWidth, title = M.markerLayoutHandle,
    step = M.markerLayoutHandle, small = M.padding, pad = M.helpLineGap, gap = M.helpLineGap / 2,
    inset = { mass = 90, energy = 22 },
}
local channels = { 'mass', 'energy' }
local colors = { mass = C.hudMass, energy = C.hudEnergy }

local function T(key)
    return ReUI.ClaretCore.Localization.Text('claretui.economy.' .. key)
end

local function Amount(value)
    if value < 0.1 then return '<0.1' end
    if value < 100 then return (string.gsub(string.format('%.1f', value), '%.0$', '')) end
    if value < 999.5 then return string.format('%.0f', value) end
    if value < 9999.5 then return string.format('%.2fk', value / 1000) end
    if value < 999950 then return string.format('%.1fk', value / 1000) end
    if value < 999950000 then return string.format('%.1fM', value / 1000000) end
    return '>999M'
end

local function Icon(bp)
    if bp.RuntimeData and bp.RuntimeData.IconFileName then return bp.RuntimeData.IconFileName end
    if bp.Display and type(bp.Display.IconName) == 'string' then
        local path = Common.GetUnitIconFileNames(bp)
        if path then return path end
    end
    return UI.UIFile('/icons/units/default_icon.dds')
end

local function Hint(slot)
    if slot.action == 'summary' then return T(slot.expanded and 'collapse' or 'expand') end
    if slot.action then return T('next_hint') end
    local row = slot.row
    if not row then return T('discovery') end
    if not row.controllable then return T('controls') end
    local action
    if row.lead.work then action = row.paused > 0 and 'resume' or 'pause'
    else action = row.paused > 0 and 'switch_on' or 'switch_off' end
    return T(action) .. '\n' .. T('controls')
end

local function ShowHint(slot)
    Tooltip.CreateMouseoverDisplay(slot.control, { text = '', body = Hint(slot) }, nil, true, nil, nil, M.helpLineGap)
    slot.tooltip = true
end

local function HideHint(slot)
    if not slot.tooltip then return end
    Tooltip.DestroyMouseoverDisplay()
    slot.tooltip = nil
end

local function Placement(scope, owner, options, getPixel)
    local panel, frame = owner.panel, GetFrame(0)
    local drag, option = nil, options.economyPosition
    local function Position(x, y)
        panel.Left:Set(math.max(frame.Left(), math.min(x, frame.Right() - panel.Width())))
        panel.Top:Set(math.max(frame.Top(), math.min(y, frame.Bottom() - panel.Height())))
    end
    function owner.Restore()
        if drag then return end
        local saved = option:Get()
        if type(saved) ~= 'table' or type(saved.x) ~= 'number' or type(saved.y) ~= 'number'
            or saved.x - saved.x ~= 0 or saved.y - saved.y ~= 0 then saved = { x = 12, y = 172 } end
        local pixel = getPixel()
        Position(frame.Left() + math.floor(saved.x * pixel + 0.5), frame.Top() + math.floor(saved.y * pixel + 0.5))
    end
    function owner.Cancel()
        if not drag then return end
        local current = drag
        drag = nil
        current:Destroy()
        if not IsDestroyed(panel) then
            owner.header.background:SetSolidColor(C.canvas)
            owner.Restore()
        end
    end
    scope:Defer(owner.Cancel)
    function owner.Drag(event)
        local x, y = event.MouseX, event.MouseY
        if drag or type(x) ~= 'number' or type(y) ~= 'number' then return end
        local left, top = panel.Left(), panel.Top()
        drag = Dragger()
        owner.header.background:SetSolidColor(C.pressed)
        local function CanContinue(current)
            if current ~= drag then return false end
            if owner.CheckGeometry() or not owner.live or not owner.interactive() or owner.header.locked then
                if current == drag then owner.Cancel() end
                return false
            end
            return true
        end
        function drag:OnMove(newX, newY)
            if CanContinue(self) and type(newX) == 'number' and type(newY) == 'number' then
                Position(left + newX - x, top + newY - y)
            end
        end
        function drag:OnRelease(newX, newY)
            if not CanContinue(self) then return end
            if type(newX) == 'number' and type(newY) == 'number' then Position(left + newX - x, top + newY - y) end
            drag = nil
            self:Destroy()
            owner.header.background:SetSolidColor(C.canvas)
            if panel.Left() ~= left or panel.Top() ~= top then
                local saved, nextValue = option:Get(), {}
                if type(saved) == 'table' then
                    for k, v in pairs(saved) do nextValue[k] = v end
                end
                local pixel = getPixel()
                -- A temporary clamp on the other axis is not a user move.
                if panel.Left() ~= left or type(nextValue.x) ~= 'number' then nextValue.x = (panel.Left() - frame.Left()) / pixel end
                if panel.Top() ~= top or type(nextValue.y) ~= 'number' then nextValue.y = (panel.Top() - frame.Top()) / pixel end
                option:Set(nextValue)
                option:Save()
                SavePreferences()
            end
        end
        function drag:OnCancel() if self == drag then owner.Cancel() end end
        PostDragger(panel:GetRootFrame(), event.KeyCode, drag)
    end
end

local function PaintSurface(owner, slot)
    if not slot.surface or IsDestroyed(slot.surface) then return end
    if slot == owner.header then
        slot.background:SetSolidColor(owner.hover == slot and C.hover or C.canvas)
        return
    end
    slot.surface:SetSolidColor(slot.invalid and C.raised or slot.pressed and C.pressed
        or owner.hover == slot and C.hover or slot.row and slot.row.paused > 0 and C.selected
        or slot.action and C.raised or slot.row and C.surface or C.transparent)
end

local function ClearHover(owner)
    local slot = owner.hover
    if not slot then return end
    owner.hover = nil
    slot.targets = nil
    HideHint(slot)
    PaintSurface(owner, slot)
end

local function ClearPress(owner)
    local slot = owner.pressed
    if not slot then return end
    local press = slot.pressed
    owner.pressed, slot.pressed = nil, nil
    press.drag:Destroy()
    PaintSurface(owner, slot)
end

local function Targets(row)
    local targets = {}
    for _, item in ipairs(row.items) do targets[item.id] = item.target end
    return targets
end

local function Overlaps(row, targets)
    if not row or not targets then return false end
    for _, item in ipairs(row.items) do
        if targets[item.id] == item.target then return true end
    end
    return false
end

local function Within(control, x, y)
    return type(x) == 'number' and type(y) == 'number'
        and x >= control.Left() and x < control.Right() and y >= control.Top() and y < control.Bottom()
end

-- Use the same release path as a MAUI button. A native drag may consume
-- ButtonRelease before it reaches the original bitmap.
local function Press(owner, slot, event)
    local row, mods = slot.row, event.Modifiers
    local press = { drag = Dragger(), row = row, targets = row and Targets(row),
        action = { zoom = event.Type == 'ButtonDClick', Right = mods.Right, Shift = mods.Shift } }
    owner.pressed, slot.pressed = slot, press
    PaintSurface(owner, slot)
    function press.drag:OnCancel()
        if slot.pressed == press then ClearPress(owner) end
    end
    function press.drag:OnRelease(x, y)
        if slot.pressed ~= press or owner.CheckGeometry() then return end
        ClearPress(owner)
        if not owner.live or not owner.interactive() or slot.invalid or not Within(slot.control, x, y) then return end
        if slot.action then
            owner.navigate(slot.action)
        elseif slot.row and slot.row.key == row.key and Overlaps(slot.row, press.targets)
            and (slot.row.paused > 0) == (row.paused > 0) then
            owner.activate(row, press.action)
        end
    end
    PostDragger(slot.control:GetRootFrame(), event.KeyCode, press.drag)
end

local function Bind(owner, slot, isHeader)
    local control = slot.control
    local previous = control.HandleEvent
    control.HandleEvent = function(self, event)
        local kind = event.Type
        if kind == 'MouseExit' then
            if owner.hover == slot then ClearHover(owner) end
            return false
        end
        if not slot.enabled or not owner.live or not owner.interactive() or self:IsHidden() then return false end
        if (kind == 'ButtonPress' or kind == 'ButtonDClick' or kind == 'MouseEnter') and owner.CheckGeometry() then return false end
        local mods = event.Modifiers or {}
        if kind == 'MouseEnter' then
            ClearHover(owner)
            owner.hover = slot
            if slot.invalid then return false end
            if slot.row then slot.targets = Targets(slot.row) end
            PaintSurface(owner, slot)
            if owner.showTooltips then ShowHint(slot) end
        elseif (kind == 'ButtonPress' or kind == 'ButtonDClick') and (mods.Left or mods.Right) then
            if mods.Ctrl or mods.Alt or not Within(control, event.MouseX, event.MouseY) then return false end
            if isHeader then
                if kind == 'ButtonPress' and mods.Left then
                    ClearPress(owner)
                    ClearHover(owner)
                    owner.Drag(event)
                    return true
                end
                return false
            end
            ClearPress(owner)
            if slot.invalid or kind == 'ButtonDClick' and not mods.Right then return true end
            if slot.action then
                if not mods.Left then return true end
            elseif not slot.row or not mods.Right and not slot.row.controllable then return true end
            Press(owner, slot, event)
            return true
        end
        return previous and previous(self, event) or false
    end
end

local function SetHit(slot, enabled)
    -- Input is a leaf above all artwork. Never recursively enable the icons,
    -- captions or empty area when restoring interaction after the menu closes.
    if not slot.control or slot.enabled == enabled then return end
    slot.enabled = enabled
    if enabled then slot.control:EnableHitTest() else slot.control:DisableHitTest() end
end

local function Rates(slot, row)
    for _, channel in ipairs(channels) do
        local text, stat = slot[channel], row and row[channel]
        text:SetColor(stat and colors[channel] or C.border)
        text:SetText(stat and '-' .. Amount(stat.rate) .. (stat.partial and '*' or '') or '–')
    end
end

local function PaintSlot(owner, slot, row)
    -- A new winner must never take the previous group's click under a still pointer.
    local stale = owner.hover == slot and slot.row
        and (slot.invalid or slot.row.key ~= row.key or not Overlaps(row, slot.targets))
    local press = slot.pressed
    if press and (stale or press.row.key ~= row.key or not Overlaps(row, press.targets)
        or (press.row.paused > 0) ~= (row.paused > 0)) then
        ClearPress(owner)
    end
    slot.invalid = stale
    local lead = row.lead
    if stale then
        HideHint(slot)
        slot.detail:SetText(T('ended'))
        slot.glyph(nil)
        Rates(slot, nil)
        if slot.bar then slot.bar.Width:Set(0) end
        slot.detail:SetColor(C.muted)
        slot.icon:SetAlpha(0)
        PaintSurface(owner, slot)
        return
    end
    local changed = slot.row and (slot.row.controllable ~= row.controllable
        or (slot.row.paused > 0) ~= (row.paused > 0))
    slot.row = row
    if slot.bp ~= lead.bp then
        slot.icon:SetTexture(Icon(lead.bp))
        slot.bp = lead.bp
    end
    slot.icon:SetAlpha(1)
    local paused = row.paused > 0
    local count = '×' .. table.getn(row.items)
    local info = count
    if paused then info = T('paused')
    elseif row.short then info = T('short')
    elseif lead.work then info = count .. '  ' .. math.floor(lead.progress * 100) .. '%' end
    slot.detail:SetColor(paused and C.accentText or row.short and C.warning or C.text)
    slot.detail:SetText(info)
    Rates(slot, row)
    if slot.detail.Right() + 2 > slot.mass.Left() then slot.detail:SetText(count) end
    slot.glyph(paused and 'resume' or row.controllable and 'pause' or nil)
    if slot.bar then
        slot.bar:SetSolidColor(paused and C.accentText or row.short and C.warning or C.success)
        slot.bar.Width:Set(math.floor(slot.track.Width() * lead.progress))
    end
    if changed and slot.tooltip then ShowHint(slot) end
    PaintSurface(owner, slot)
end

-- Adjacent translucent pieces must share their rounded pixel boundaries.
-- In particular, never put a second fill under a row or a corner.
local function Rect(item, parent, x, y, right, bottom)
    item.Left:Set(function() return parent.Left() + x end)
    item.Top:Set(function() return parent.Top() + y end)
    item.Width:Set(right - x)
    item.Height:Set(bottom - y)
end

local function Frame(panel, L, layout)
    local frame = Group(panel)
    frame:DisableHitTest()
    frame.Depth:Set(panel.Depth)
    frame.Left:Set(panel.Left)
    frame.Top:Set(panel.Top)
    frame.Width:Set(panel.Width)
    frame.Height:Set(panel.Height)
    local function Fill(border)
        local part = Bitmap(frame)
        part:DisableHitTest()
        part.Depth:Set(function() return frame.Depth() + (border and 1 or 0) end)
        part:SetSolidColor(border and C.border or C.canvas)
        return part
    end
    local function Corner(name, u, v)
        -- Use only the curved quadrant of each Core mask.
        local face, ring = Fill(), Fill(true)
        face:SetTexture('/mods/ClaretCore/textures/ui/panel-corner-' .. name .. '.png')
        ring:SetTexture('/mods/ClaretCore/textures/ui/panel-ring-' .. name .. '.png')
        face:SetUV(u, v, u + 0.5, v + 0.5)
        ring:SetUV(u, v, u + 0.5, v + 0.5)
        return function(x, y, right, bottom)
            Rect(face, frame, x, y, right, bottom)
            Rect(ring, frame, x, y, right, bottom)
        end
    end
    local tl, tr = Corner('tl', 0, 0), Corner('tr', 0.5, 0)
    local bl, br = Corner('bl', 0, 0.5), Corner('br', 0.5, 0.5)
    local top, bottom, left, right = Fill(), Fill(), Fill(), Fill()
    local north, south, west, east = Fill(true), Fill(true), Fill(true), Fill(true)
    local function Resize(height)
        local w, h = L:ScaleNumber(layout.width), L:ScaleNumber(height)
        local pad = L:ScaleNumber(layout.pad)
        local x, y = w - pad, L:ScaleNumber(height - layout.pad)
        local stop = height == layout.title and y or L:ScaleNumber(layout.title - layout.gap)
        tl(0, 0, pad, pad)
        tr(x, 0, w, pad)
        bl(0, y, pad, h)
        br(x, y, w, h)
        Rect(top, frame, pad, 0, x, stop)
        Rect(bottom, frame, pad, y, x, h)
        Rect(left, frame, 0, pad, pad, y)
        Rect(right, frame, x, pad, w, y)
        local line = math.max(1, L:ScaleNumber(1))
        Rect(north, frame, pad, 0, x, line)
        Rect(south, frame, pad, h - line, x, h)
        Rect(west, frame, 0, pad, line, y)
        Rect(east, frame, w - line, pad, w, y)
    end
    Resize(layout.title)
    return frame, Resize, Fill, top
end

local function Build(owner, scope, parent, options, preview)
    local pixel = Helpers.GetPixelScaleFactor()
    local frame = GetFrame(0)
    local frameWidth, frameHeight, frameX, frameY = frame.Width(), frame.Height(), frame.Left(), frame.Top()
    local layout = options.economyCompact:Get() and compact or regular
    -- Share the fit limit so a height-constrained panel never grows wider
    -- when switching to the shorter layout.
    local maxHeight = regular.title + LIMIT * (regular.step + regular.small) + 3 * regular.small + regular.pad
    local function Scale()
        local cap = math.min(math.max(1, frameWidth) / regular.width, math.max(1, frameHeight) / maxHeight)
        local value = options.economyScale:Get()
        if type(value) ~= 'number' or value ~= value or value < 50 or value > 200 then value = 100 end
        return math.min(pixel * value / 100, cap)
    end
    local scale = Scale()
    local L = ReUI.UI.FloorLayouter(scale)
    local panel = scope:Own(Group(parent))
    panel:DisableHitTest()
    panel.Depth:Set(function() return parent.Depth() + (preview and 1 or 80) end)
    L(panel):AtLeftTopIn(parent, 0, 0):Width(layout.width):Height(layout.title)
    local backdrop, resize, fill, titleFill = Frame(panel, L, layout)
    owner.panel = panel
    local fonts, slots = {}, {}
    local alpha, shadow
    local function ApplyTransparency()
        local value = options.economyTransparency:Get()
        if type(value) ~= 'number' or value ~= value or value < 0 or value > 100 then value = 0 end
        alpha = 1 - value / 100
        shadow = value >= 35
        backdrop:SetAlpha(alpha, true)
        if owner.header then owner.header.surface:SetAlpha(alpha, false) end
        for _, slot in pairs(slots) do slot.surface:SetAlpha(alpha, false) end
        for item in pairs(fonts) do item:SetDropShadow(shadow) end
    end
    scope:Bind(options.economyTransparency.OnChanged, ApplyTransparency)
    ApplyTransparency()
    local function Tile(container, x, y, w, h, color)
        local item = Bitmap(container)
        item:DisableHitTest()
        item.Depth:Set(function() return container.Depth() + (container == panel and 3 or 1) end)
        L(item):AtLeftTopIn(container, x, y):Width(w):Height(h)
        if color then item:SetSolidColor(color) end
        if container == panel then item:SetAlpha(alpha, false) end
        return item
    end
    local function Text(container, x, y, size, color, right)
        local item = UI.CreateText(container, '', size * scale / pixel, Theme.Fonts.heading)
        item:SetColor(color)
        item:SetDropShadow(shadow)
        item:DisableHitTest()
        item.Depth:Set(function() return container.Depth() + (container == panel and 4 or 2) end)
        L(item):AtLeftTopIn(container, x, y)
        if right then item.Left:Set(function() return container.Right() - L:ScaleNumber(x) - item.Width() end) end
        fonts[item] = size
        return item
    end
    local function Input(slot, isHeader)
        if preview then return end
        local surface = slot.surface
        local hit = Group(surface)
        hit:DisableHitTest()
        hit.Left:Set(surface.Left)
        hit.Top:Set(surface.Top)
        hit.Width:Set(surface.Width)
        hit.Height:Set(surface.Height)
        hit.Depth:Set(function() return surface.Depth() + 3 end)
        slot.control, slot.enabled = hit, false
        Bind(owner, slot, isHeader)
    end
    local function CreateHeader()
        local pad, gap = layout.pad, layout.gap
        local height = layout.title - 2 * gap
        local top = (height - M.markerLayoutHandle) / 2
        local surface = Tile(panel, gap, gap, layout.width - 2 * gap, height, C.transparent)
        local header = { surface = surface, background = titleFill, dots = {}, top = top + 3 }
        header.title = Text(surface, pad, header.top, M.text, C.text)
        header.stat = Text(surface, pad, top + 5, M.secondaryText, C.muted, true)
        for _, channel in ipairs(channels) do
            header[channel] = Text(surface, layout.inset[channel] + pad - gap, top + 5, M.label, colors[channel], true)
        end
        if not preview then
            for i = 0, 2 do
                table.insert(header.dots, Tile(surface, pad, top + 8 + i * 5, 2, 2, C.muted))
                table.insert(header.dots, Tile(surface, pad + 5, top + 8 + i * 5, 2, 2, C.muted))
            end
            Input(header, true)
        end
        owner.header = header
        return header
    end
    local header = CreateHeader()
    local function ApplyLock()
        local locked = preview or options.economyLocked:Get() or options.economyPassive:Get()
        if header.locked == locked then return end
        header.locked = locked
        if locked and not preview then
            owner.Cancel()
            if owner.hover == header then ClearHover(owner) end
        end
        for _, dot in ipairs(header.dots) do dot:SetAlpha(locked and 0 or 1) end
        L(header.title):AtLeftTopIn(header.surface, layout.pad + (locked and 0 or M.panelGap), header.top)
        SetHit(header, not locked and owner.live and owner.interactive() or false)
    end
    if not preview then Placement(scope, owner, options, function() return pixel end) end
    ApplyLock()
    -- Nunito SemiBold lacks the pause and play glyphs. Draw them at the
    -- same scale as the row and retire the old shape on state changes.
    local function ActionGlyph(cell, width, height)
        local mark, state
        return function(nextState)
            if state == nextState then return end
            if mark then mark:Destroy(); mark = nil end
            state = nextState
            if not state then return end
            mark = Tile(cell, width - layout.pad - 12, (height - 12) / 2, 12, 12, C.transparent)
            if state == 'pause' then
                Tile(mark, 1, 0, 3, 12, C.muted)
                Tile(mark, 8, 0, 3, 12, C.muted)
            else
                for i = 0, 4 do
                    local x = 1 + i * 2
                    local strip = Tile(mark, x, i + 1, 2, 10 - 2 * i, C.accentText)
                    strip.Width:Set(function() return math.max(1, L:ScaleNumber(x + 2) - L:ScaleNumber(x)) end)
                end
            end
        end
    end
    local function CreateSlot(key, y, height, action)
        local pad = layout.pad
        local width, h = layout.width - 2 * pad, height - layout.gap
        local cell = Tile(panel, pad, y, width, h, C.surface)
        local slot = { surface = cell, action = action, gap = fill() }
        slot.gap:SetAlpha(alpha)
        slots[key] = slot
        local project = height == layout.step
        local tall = project and layout == regular
        local iconSize = tall and M.markerLayoutHandle or M.glyph
        local detailX = action and pad or 2 * pad + iconSize
        if action then
            slot.actionText = Text(cell, pad, 2, M.secondaryText, C.muted, true)
        else
            slot.glyph = ActionGlyph(cell, width, h)
            slot.icon = Tile(cell, pad, (h - iconSize) / 2, iconSize, iconSize)
            if project then
                slot.track = Tile(cell, detailX, h - layout.gap - 2, 60, 2, C.border)
                slot.bar = Tile(slot.track, 0, 0, 1, 2, C.success)
            end
        end
        slot.detail = Text(cell, detailX, tall and 5 or layout == compact and 2 or 3, M.label, C.text)
        if not action or action == 'summary' then
            for _, channel in ipairs(channels) do
                slot[channel] = Text(cell, layout.inset[channel], tall and 6 or 2,
                    tall and M.text or M.secondaryText, colors[channel], true)
            end
        end
        Input(slot, false)
        return slot
    end
    local function RemoveSlot(key, slot)
        if owner.hover == slot then ClearHover(owner) end
        if owner.pressed == slot then ClearPress(owner) end
        SetHit(slot, false)
        fonts[slot.detail] = nil
        if slot.actionText then fonts[slot.actionText] = nil end
        if slot.mass then fonts[slot.mass], fonts[slot.energy] = nil, nil end
        slot.gap:Destroy()
        slot.surface:Destroy()
        slots[key] = nil
    end
    local function Hide()
        owner.live = false
        ClearPress(owner)
        ClearHover(owner)
        if owner.Cancel then owner.Cancel() end
        SetHit(header, false)
        for key, slot in pairs(slots) do RemoveSlot(key, slot) end
        panel:Hide()
    end
    scope:Defer(function()
        owner.live = false
        ClearPress(owner)
        ClearHover(owner)
    end)
    local last, input, lastHeight
    local function SyncInput(force)
        local enabled = owner.live and owner.interactive() or false
        if not force and input == enabled then return end
        input = enabled
        if not enabled then
            if owner.Cancel then owner.Cancel() end
            ClearPress(owner)
            ClearHover(owner)
        end
        SetHit(header, enabled and not header.locked)
        for _, slot in pairs(slots) do
            SetHit(slot, enabled)
        end
    end
    local expanded, pages, y = preview, { projects = 1, upkeep = 1 }
    local function Place(key, height, action)
        local slot = slots[key] or CreateSlot(key, y, height, action)
        if slot.y ~= y or slot.scale ~= scale then
            if owner.pressed == slot then ClearPress(owner) end
            local pad, top = L:ScaleNumber(layout.pad), L:ScaleNumber(y)
            local right = L:ScaleNumber(layout.width) - pad
            Rect(slot.gap, panel, pad, L:ScaleNumber(y - layout.gap), right, top)
            Rect(slot.surface, panel, pad, top, right, L:ScaleNumber(y + height - layout.gap))
            slot.y, slot.scale = y, scale
        end
        slot.used = true
        y = y + height
        return slot
    end
    local function List(section, height)
        local list = last[section]
        local count = table.getn(list)
        local total = math.max(1, math.ceil(count / LIMIT))
        pages[section] = math.min(pages[section], total)
        local start = (pages[section] - 1) * LIMIT
        local stop = math.min(count, start + LIMIT)
        local held = owner.hover
        local pin = held and held.section == section and held.rank <= stop - start and last.byKey[held.row.key]
        local index = start + 1
        for rank = 1, stop - start do
            local slot = Place(section .. rank, height)
            slot.section, slot.rank = section, rank
            local row
            if pin and slot == held then
                row = pin
            else
                if pin and list[index] == pin then index = index + 1 end
                row = list[index]
                index = index + 1
            end
            PaintSlot(owner, slot, row)
        end
        if total > 1 then
            local more = Place(section, layout.small, section)
            more.detail:SetText(T('page') .. '  ' .. pages[section] .. '/' .. total)
            more.actionText:SetText(T('next') .. '  >')
            PaintSurface(owner, more)
        end
    end
    local function Update(result)
        last = result
        owner.live = not preview
        y = layout.title
        List('projects', layout.step)
        if result.upkeep[1] then
            local summary = Place('summary', layout.small, 'summary')
            summary.expanded = expanded
            summary.detail:SetText(T('upkeep'))
            summary.actionText:SetText(expanded and '−' or '+')
            summary.actionText:SetColor(C.accentText)
            Rates(summary, result.total)
            PaintSurface(owner, summary)
            if expanded then List('upkeep', layout.small) end
        end
        for key, slot in pairs(slots) do
            if slot.used then slot.used = nil else RemoveSlot(key, slot) end
        end
        local visible = y > layout.title
        header.title:SetText(T(preview and 'preview' or 'title'))
        header.stat:SetText(visible and '' or T('empty'))
        for _, channel in ipairs(channels) do header[channel]:SetText(visible and T(channel) or '') end
        local height = visible and y + layout.pad - layout.gap or layout.title
        if height ~= lastHeight then
            lastHeight = height
            L(panel):Height(height)
            resize(height)
            if preview then L(parent):Width(layout.width):Height(height)
            else owner.Restore() end
        end
        if panel:IsHidden() then panel:Show() end
        SyncInput(true)
    end
    owner.navigate = function(action)
        ClearHover(owner)
        if action == 'summary' then
            expanded = not expanded
        else
            local count = math.ceil(table.getn(last[action]) / LIMIT)
            pages[action] = pages[action] < count and pages[action] + 1 or 1
        end
        Update(last)
    end
    local function Refresh(geometry)
        ClearPress(owner)
        ClearHover(owner)
        if owner.Cancel then owner.Cancel() end
        local nextLayout = options.economyCompact:Get() and compact or regular
        if nextLayout ~= layout then
            -- Rebuild only the artwork and hit areas. Keep the roster, pages
            -- and expanded state, including paused groups with no current cost.
            for key, slot in pairs(slots) do RemoveSlot(key, slot) end
            SetHit(header, false)
            header.surface:Destroy()
            backdrop:Destroy()
            layout, fonts, lastHeight = nextLayout, {}, nil
            L(panel):Width(layout.width)
            backdrop, resize, fill, titleFill = Frame(panel, L, layout)
            backdrop:SetAlpha(alpha, true)
            header = CreateHeader()
        end
        ApplyLock()
        local nextScale = Scale()
        if nextScale ~= scale or geometry == true then
            scale = nextScale
            L.Scale = scale
            lastHeight = nil
            for item, size in pairs(fonts) do item:SetFont(Theme.Fonts.heading, size * scale / pixel) end
        end
        if last and (owner.live or preview) then Update(last) end
    end
    local geometryInvalid
    function owner.CheckGeometry()
        local w, h, x, y, p = frame.Width(), frame.Height(), frame.Left(), frame.Top(), Helpers.GetPixelScaleFactor()
        -- A minimized/transitioning native frame has no usable geometry.
        if w <= 0 or h <= 0 or p <= 0 then
            if not geometryInvalid then
                geometryInvalid = true
                ClearPress(owner)
                ClearHover(owner)
                if owner.Cancel then owner.Cancel() end
            end
            return true
        end
        if not geometryInvalid and w == frameWidth and h == frameHeight and x == frameX and y == frameY and p == pixel then return false end
        geometryInvalid = false
        frameWidth, frameHeight, frameX, frameY, pixel = w, h, x, y, p
        Refresh(true)
        return true
    end
    local function OptionRefresh()
        if not owner.CheckGeometry() then Refresh() end
    end
    scope:Bind(options.economyScale.OnChanged, OptionRefresh)
    scope:Bind(options.economyCompact.OnChanged, OptionRefresh)
    if not preview then
        scope:Bind(options.economyLocked.OnChanged, ApplyLock)
        scope:Bind(options.economyPassive.OnChanged, OptionRefresh)
        local tooltips = options.economyTooltips
        owner.showTooltips = tooltips:Get()
        scope:Bind(tooltips.OnChanged, function()
            owner.showTooltips = tooltips:Get()
            if not owner.showTooltips and owner.hover then HideHint(owner.hover) end
        end)
        local loc = ReUI.ClaretCore.Localization
        scope:Defer(function() loc.Unsubscribe(panel) end)
        loc.Subscribe(panel, scope:Guard(OptionRefresh))
        owner.Restore()
    else
        -- The static menu sample has no economy beat of its own.
        scope:Every(panel, 0.25, owner.CheckGeometry)
    end
    panel:Hide()
    return { Update = Update, Hide = Hide, Refresh = OptionRefresh, SyncInput = function()
        if not owner.CheckGeometry() then SyncInput() end
    end }
end

function Create(scope, parent, options, interactive, activate)
    return Build({ interactive = interactive, activate = activate }, scope, parent, options, false)
end

function Preview(scope, box, options)
    local display = Build({}, scope, box, options, true)
    local function Example(id, count, progress, mass, energy, paused)
        local items = {}
        for i = 1, count do table.insert(items, true) end
        return { mass = mass and {rate = mass}, energy = energy and {rate = energy},
            paused = paused and count or 0, controllable = true,
            items = items, lead = { bp = { Display = { IconName = id } },
            progress = progress, work = progress ~= nil } }
    end
    display.Update({
        projects = { Example('ueb0201', 4, 0.72, 42.8, 480), Example('ueb1202', 2, 0.34, nil, nil, true),
            Example('uel0105', 1, 0.18, 4.1, 36) },
        upkeep = { Example('ueb4202', 3, nil, nil, 600), Example('ueb3101', 3, nil, nil, 60) },
        total = { energy = {rate = 660} },
    })
    return display.Refresh
end
