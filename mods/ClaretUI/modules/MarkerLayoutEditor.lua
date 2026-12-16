local Group = import('/lua/maui/group.lua').Group
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local Dragger = import('/lua/maui/dragger.lua').Dragger
local UI = import('/lua/ui/uiutil.lua')
local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local C, M = Theme.Colors, Theme.Metrics
local boardSize = M.markerLayoutBoard
local tier = '/mods/ClaretUI/textures/engineers/tier-2.png'
-- Default preview uses the normal size and strategic icon scale. The owning
-- renderer still supplies context-dependent defaults in the world view.
local markers = {
    { 'ui.idle', 'idle', '/mods/ClaretUI/textures/idle-zz-black-outline.png', 12, -19 },
    { 'ui.engineer', 'engineer', tier, 0, 11 },
    { 'ui.mex_tier', 'mex_tier', tier, 0, 0 },
    { 'ui.mex_upgrade', 'mex_upgrade', '/mods/ClaretUI/textures/mexes/upgrade-arrow.png', 9, -5 },
    { 'qol.assist_target', 'assist_target', '/mods/ClaretQoL/textures/assist-gold.png', -9, -19 },
    { 'qol.assist_helper', 'assist_helper', '/mods/ClaretQoL/textures/assist-silver.png', 9, -19 },
    { 'hotbuild:lock', 'lock', '/mods/ClaretHotbuild/textures/selection-lock.png', 0, 11 },
}

local GAP = 8
local function SetIcon(bitmap, spec)
    bitmap:SetTexture(spec[3])
    if spec[2] == 'engineer' or spec[2] == 'mex_tier' then bitmap:SetColorMask(C.hudValue) end
end

local function Primary(event)
    return event.Type == 'ButtonPress' and not (event.Modifiers and (event.Modifiers.Right or event.Modifiers.Middle))
end

-- Keep hit areas fixed while the thumbnails grow. The stars share a slider
-- but each has its own target, even at the smallest size.
function CreateSizePreview(row, L, key, width, height, positions)
    local icons = {}
    for _, spec in ipairs(markers) do
        if spec[2] == key or (key == 'stars' and (spec[2] == 'assist_target' or spec[2] == 'assist_helper')) then
            table.insert(icons, { spec = spec, position = positions and positions[spec[2]] })
        end
    end
    local count = table.getn(icons)
    local side = count == 1 and M.buttonHeight + GAP or M.buttonHeight
    local left = (width - count * side) / 2
    for _, item in ipairs(icons) do
        local target = Group(row)
        L(target):AtLeftTopIn(row, left, (height - side) / 2):Width(side):Height(side)
        target.Depth:Set(function() return row.Depth() + 1 end)
        left = left + side
        local position = item.position
        if position then
            local ring = Theme.Outline(target, L, side, side, C.transparent, 2)
            local hover = false
            position.paint = function()
                ring(position.active and C.selectedBorder or hover and C.muted or C.transparent)
            end
            target.HandleEvent = function(_, event)
                if event.Type == 'MouseEnter' then hover = true
                elseif event.Type == 'MouseExit' then hover = false
                elseif Primary(event) then position.select() end
                position.paint()
                return true
            end
            position.paint()
        else
            target:DisableHitTest()
        end
        local icon = Bitmap(target)
        icon:DisableHitTest()
        icon.Depth:Set(function() return target.Depth() + 2 end)
        L(icon):AtCenterIn(target)
        SetIcon(icon, item.spec)
        item.control = icon
    end
    local function Focus()
        for _, item in ipairs(icons) do
            if item.position and item.position.active then return end
        end
        for _, item in ipairs(icons) do
            if item.position then item.position.select(); return end
        end
    end
    if positions then
        row.HandleEvent = function(_, event)
            if Primary(event) then Focus(); return true end
            return false
        end
    end
    local function Resize(percent)
        local size = (count == 1 and M.glyph or M.secondaryText) * percent / 100
        for _, item in ipairs(icons) do
            L(item.control):Width(size):Height(size)
            if item.position then item.position.resize(percent) end
        end
    end
    return Resize, Focus
end

function Height()
    return boardSize + GAP + M.buttonHeight
end

function Create(parent, L, textScale, width, layout, T, available)
    local items, positions = {}, {}
    local selected, activeDrag, failed = nil, nil, false
    local centre = boardSize / 2
    local zoom = (centre - M.markerLayoutHandle / 2 - GAP) / layout.Limit

    local function GroupAt(owner, x, y, w, h, depth)
        local group = Group(owner)
        L(group):AtLeftTopIn(owner, x, y):Width(w):Height(h)
        group.Depth:Set(function() return owner.Depth() + depth end)
        return group
    end

    local function Graphic(owner, w, h)
        local b = Bitmap(owner)
        b:DisableHitTest()
        L(b):Width(w):Height(h)
        b.Depth:Set(function() return owner.Depth() + 1 end)
        return b
    end

    local function Label(owner)
        local label = UI.CreateText(owner, '', M.buttonText * textScale, Theme.Fonts.body)
        label:DisableHitTest()
        label.Depth:Set(function() return owner.Depth() + 2 end)
        return label
    end

    local board = GroupAt(parent, (width - boardSize) / 2, 0, boardSize, boardSize, 1)
    local surface = Graphic(board, boardSize, boardSize)
    L(surface):AtLeftTopIn(board, 0, 0)
    surface:SetSolidColor(C.canvas)
    Theme.Outline(board, L, boardSize, boardSize, C.border, 2)
    local function Axis(x, y, w, h)
        local line = Graphic(board, w, h)
        L(line):AtLeftTopIn(board, x, y)
        if w == 1 then line.Width:Set(math.max(1, L:ScaleNumber(1))) end
        if h == 1 then line.Height:Set(math.max(1, L:ScaleNumber(1))) end
        line:SetSolidColor(C.border)
        line:SetAlpha(0.55)
    end
    Axis(centre, 1, 1, boardSize - 2)
    Axis(1, centre, boardSize - 2, 1)
    local unit = Graphic(board, M.buttonHeight, M.buttonHeight)
    unit.Depth:Set(function() return board.Depth() + 2 end)
    L(unit):AtCenterIn(board)
    unit:SetTexture('/textures/ui/common/game/strategicicons/icon_land1_directfire_rest.dds')

    local function Place(item, x, y)
        local half = item.side / 2
        L(item.control):AtLeftTopIn(board, centre + x * zoom - half, centre + y * zoom - half)
    end

    local function Read(item)
        local x, y = layout.Get(item.spec[1])
        return x or item.spec[4], y or item.spec[5]
    end

    local resetY, buttonWidth = boardSize + GAP, boardSize / 2 - GAP
    local status = Label(parent)
    L(status):AtLeftTopIn(parent, 0, resetY + GAP)
    local reset = GroupAt(parent, width - buttonWidth, resetY, buttonWidth, M.buttonHeight, 1)
    local fill = Graphic(reset, buttonWidth, M.buttonHeight)
    L(fill):AtLeftTopIn(reset, 0, 0)
    local outline = Theme.Outline(reset, L, buttonWidth, M.buttonHeight, C.border, 2)
    local caption = Label(reset)
    L(caption):AtCenterIn(reset)
    local canReset, hover = false, false
    local function PaintReset()
        fill:SetSolidColor(canReset and (hover and C.hover or C.surface) or C.transparent)
        caption:SetColor(canReset and C.text or C.disabledText)
        outline(canReset and C.border or C.transparent)
    end
    local function Refresh()
        local name = selected and T('claretui.marker_layout.' .. selected.spec[2]) or ''
        status:SetColor(failed and C.warning or C.text)
        status:SetText(failed and T('claretui.marker_layout.failed') or name)
        canReset = selected and layout.Get(selected.spec[1]) ~= nil
        caption:SetText(T('claretui.marker_layout.reset'))
        PaintReset()
    end
    local function Select(item)
        if activeDrag then return end
        failed = false
        selected = item
        for _, row in ipairs(items) do
            local active = row == item
            local band = active and 6 or 3
            row.control.Depth:Set(function() return board.Depth() + band end)
            row.ring(active and C.accentText or C.transparent)
            row.icon:SetAlpha(active and 1 or 0.45)
            row.active = active
            if row.paint then row.paint() end
        end
        Refresh()
    end

    local function Status(err)
        failed = err ~= nil
        Refresh()
        if err then WARN('[ClaretUI] Marker layout: ' .. tostring(err)) end
    end

    local function EndDrag(drag, save, destroying)
        local state = activeDrag
        if not state or state.drag ~= drag then return end
        activeDrag = nil
        drag:Destroy()
        if save and (state.x ~= state.initialX or state.y ~= state.initialY) then
            local ok, err = layout.Set(state.item.spec[1], state.x, state.y)
            Status(not ok and (err or 'unable to save') or nil)
        end
        if not destroying then Place(state.item, Read(state.item)) end
    end

    local function Cancel()
        if activeDrag then EndDrag(activeDrag.drag, false) end
    end

    local function Drag(item, control, event)
        if not Primary(event) or activeDrag then return end
        Select(item)
        local mx, my = event.MouseX, event.MouseY
        if type(mx) ~= 'number' or type(my) ~= 'number' then return end
        local pxPerUnit = board.Width() / boardSize * zoom
        if pxPerUnit <= 0 then return end
        local drag = Dragger()
        local x, y = Read(item)
        local state = { drag = drag, item = item, initialX = x, initialY = y, x = x, y = y }
        activeDrag = state
        local function Clamp(n)
            return math.max(-layout.Limit, math.min(layout.Limit, math.floor(n + 0.5)))
        end
        drag.OnMove = function(_, mouseX, mouseY)
            if activeDrag ~= state then return end
            state.x, state.y = Clamp(x + (mouseX - mx) / pxPerUnit), Clamp(y + (mouseY - my) / pxPerUnit)
            Place(item, state.x, state.y)
        end
        drag.OnRelease = function(self) EndDrag(self, true) end
        drag.OnCancel = function(self) EndDrag(self, false) end
        local ok, err = pcall(PostDragger, control:GetRootFrame(), event.KeyCode, drag)
        if not ok then
            EndDrag(drag, false)
            Status(err)
        end
    end

    local function Add(spec)
        local handle = M.markerLayoutHandle
        local control = GroupAt(board, 0, 0, handle, handle, 3)
        local item = { control = control, spec = spec, side = handle }
        local resizeRing
        item.ring, resizeRing = Theme.Outline(control, L, handle, handle, C.transparent, 2)
        item.icon = Graphic(control, M.glyph, M.glyph)
        L(item.icon):AtCenterIn(control)
        SetIcon(item.icon, spec)
        item.select = function() Select(item) end
        item.resize = function(percent)
            local size = M.glyph * percent / 100
            L(item.icon):Width(size):Height(size)
            local side = math.max(handle, size + GAP / 2)
            if side == item.side then return end
            item.side = side
            L(control):Width(side):Height(side)
            resizeRing(side, side)
            Place(item, Read(item))
        end
        control.HandleEvent = function(self, event)
            Drag(item, self, event)
            return true
        end
        table.insert(items, item)
        positions[spec[2]] = item
        Place(item, Read(item))
    end
    for _, spec in ipairs(markers) do
        if layout.Has(spec[1]) and (not available or available[spec[2]]) then Add(spec) end
    end
    reset.HandleEvent = function(_, event)
        if event.Type == 'MouseEnter' then hover = true
        elseif event.Type == 'MouseExit' then hover = false
        elseif Primary(event) and canReset and not activeDrag then
            local ok, err = layout.Set(selected.spec[1])
            Status(not ok and (err or 'unable to reset') or nil)
            Place(selected, Read(selected))
        end
        PaintReset()
        return true
    end
    Select(items[1])
    local oldDestroy = parent.OnDestroy
    parent.OnDestroy = function(self)
        if activeDrag then EndDrag(activeDrag.drag, false, true) end
        if oldDestroy then oldDestroy(self) end
    end
    return Refresh, Cancel, positions
end
