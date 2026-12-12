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
local function Available(layout)
    local result = {}
    for _, spec in ipairs(markers) do
        if layout.Has(spec[1]) then table.insert(result, spec) end
    end
    return result
end

local function ResetY(count)
    return boardSize + GAP * 2 + math.ceil(count / 2) * (M.buttonHeight + GAP)
end

function Height(layout)
    return ResetY(table.getn(Available(layout))) + M.buttonHeight
end

function Create(parent, L, textScale, width, layout, T)
    local entries = Available(layout)
    local items = {}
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

    local function Primary(event)
        return event.Type == 'ButtonPress' and not (event.Modifiers and (event.Modifiers.Right or event.Modifiers.Middle))
    end

    local buttonWidth = (width - GAP * 3) / 2
    local function SetIcon(bitmap, spec)
        bitmap:SetTexture(spec[3])
        if spec[2] == 'engineer' or spec[2] == 'mex_tier' then bitmap:SetColorMask(C.hudValue) end
    end

    local function Button(x, y, w, click, spec)
        local button = GroupAt(parent, x, y, w, M.buttonHeight, 1)
        local fill = Graphic(button, w, M.buttonHeight)
        L(fill):AtLeftTopIn(button, 0, 0)
        local ring = Theme.Outline(button, L, w, M.buttonHeight, C.border, 2)
        local label = Label(button)
        L(label):AtCenterIn(button, spec and GAP or 0, 0)
        if spec then
            local icon = Graphic(button, M.secondaryText, M.secondaryText)
            L(icon):AtLeftTopIn(button, GAP, (M.buttonHeight - M.secondaryText) / 2)
            SetIcon(icon, spec)
        end
        local state = {}
        function state.Paint()
            local color = state.pressed and C.pressed or state.hover and C.hover or state.active and C.selected or C.surface
            fill:SetSolidColor(color)
            label:SetColor(C.text)
            ring(state.active and C.selectedBorder or C.border)
        end
        button.HandleEvent = function(_, event)
            local kind = event.Type
            if kind == 'MouseEnter' then state.hover = true
            elseif kind == 'MouseExit' then state.hover, state.pressed = false, false
            elseif kind == 'ButtonRelease' then state.pressed = false
            elseif Primary(event) then state.pressed = true; click() end
            state.Paint()
            return true
        end
        state.Label = label
        state.Paint()
        return state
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
    end
    Axis(centre, 1, 1, boardSize - 2)
    Axis(1, centre, boardSize - 2, 1)
    local unit = Graphic(board, M.buttonHeight, M.buttonHeight)
    unit.Depth:Set(function() return board.Depth() + 2 end)
    L(unit):AtCenterIn(board)
    unit:SetTexture('/textures/ui/common/game/strategicicons/icon_land1_directfire_rest.dds')

    local function Place(item, x, y)
        local half = M.markerLayoutHandle / 2
        L(item.control):AtLeftTopIn(board, centre + x * zoom - half, centre + y * zoom - half)
    end

    local function Read(item)
        local x, y = layout.Get(item.spec[1])
        return x or item.spec[4], y or item.spec[5]
    end

    local function Select(item)
        selected = item
        for _, row in ipairs(items) do
            local active = row == item
            local band = active and 6 or 3
            row.control.Depth:Set(function() return board.Depth() + band end)
            row.ring(active and C.accentText or C.transparent)
            row.button.active = active
            row.button.Paint()
        end
    end

    local resetY = ResetY(table.getn(entries))
    local status = Label(parent)
    L(status):AtLeftTopIn(parent, GAP * 2 + buttonWidth, resetY + M.label / 2)
    local function Status(err)
        failed = err ~= nil
        status:SetColor(C.warning)
        status:SetText(failed and T('claretui.marker_layout.failed') or '')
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

    local handle = M.markerLayoutHandle
    for index, spec in ipairs(entries) do
        local control = GroupAt(board, 0, 0, handle, handle, 3)
        local item = { control = control, spec = spec }
        item.ring = Theme.Outline(control, L, handle, handle, C.transparent, 2)
        local icon = Graphic(control, M.glyph, M.glyph)
        L(icon):AtCenterIn(control)
        SetIcon(icon, spec)
        control.HandleEvent = function(self, event)
            Drag(item, self, event)
            return true
        end
        local column = math.mod(index - 1, 2)
        local row = math.floor((index - 1) / 2)
        item.button = Button(GAP + column * (buttonWidth + GAP),
            boardSize + GAP * 2 + row * (M.buttonHeight + GAP), buttonWidth, function() Select(item) end, spec)
        table.insert(items, item)
        Place(item, Read(item))
    end

    local reset = Button(GAP, resetY, buttonWidth, function()
        if not selected or activeDrag then return end
        local ok, err = layout.Set(selected.spec[1])
        Status(not ok and (err or 'unable to reset') or nil)
        Place(selected, Read(selected))
    end)

    local function Refresh()
        for _, item in ipairs(items) do
            item.button.Label:SetText(T('claretui.marker_layout.' .. item.spec[2]))
        end
        reset.Label:SetText(T('claretui.marker_layout.reset'))
        status:SetText(failed and T('claretui.marker_layout.failed') or '')
    end
    Select(items[1])
    Refresh()
    local oldDestroy = parent.OnDestroy
    parent.OnDestroy = function(self)
        if activeDrag then EndDrag(activeDrag.drag, false, true) end
        if oldDestroy then oldDestroy(self) end
    end
    return Refresh, Cancel
end
