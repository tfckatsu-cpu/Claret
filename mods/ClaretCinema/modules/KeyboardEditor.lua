local width, keyboardTop, numPadTop = 1014, 104, 370
local dialogHeight = 920

local function KeyboardHeight(padOpen)
    return keyboardTop + (padOpen and 650 or 360) + 56
end

local function AnchorDock(root, dock, L, M, padOpen)
    local screen = GetFrame(0)
    -- Core insets the inline editor by 24 on the sides and 100 at the top.
    local inset, header, gap = L:ScaleNumber(M.padding), L:ScaleNumber(100), L:ScaleNumber(M.panelGap)
    local function Position()
        local lastX, lastY = screen.Right() - dock.Width(), screen.Bottom() - dock.Height()
        local x, y = root.Right() + inset + gap, root.Top() - header
        if x > lastX then
            local below = root.Bottom() + inset + gap
            local above = y - gap - dock.Height()
            x = root.Right() + inset - dock.Width()
            if below <= lastY then
                y = below
            elseif padOpen and above < screen.Top() then
                -- The number pad occupies only the left end of its rows.
                x, y = root.Right() - dock.Width(), root.Top() + L:ScaleNumber(keyboardTop + numPadTop)
            else
                y = above
            end
        end
        return math.max(screen.Left(), math.min(lastX, x)), math.max(screen.Top(), math.min(lastY, y))
    end
    dock.Left:Set(function() local x = Position(); return x end)
    dock.Top:Set(function() local _, y = Position(); return y end)
end

local function Build(root, layout, memory)
    local base = '/mods/ClaretCinema/modules/'
    local runtime = import(base .. 'Runtime.lua')
    local keys = import(base .. 'KeyboardLayout.lua')
    local palette = import(base .. 'KeyboardPalette.lua')
    local theme = import('/mods/ClaretCore/modules/Theme.lua')
    local Group = import('/lua/maui/group.lua').Group
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local UI = import('/lua/ui/uiutil.lua')
    local Tooltip = import('/lua/ui/game/tooltip.lua')
    local loc = ReUI.ClaretCore.Localization
    local T, C, M = loc.Text, theme.Colors, theme.Metrics
    local L = ReUI.UI.FloorLayouter(layout.scale)
    local ratio = layout.scale / import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local state = {mods = {}, held = {}, colors = palette.Read()}
    local refresh, rebuild
    local dock = import(base .. 'DockSettings.lua').Create(root, layout, runtime)

    local function Position(control, parent, x, y, w, h)
        L(control):AtLeftTopIn(parent, x, y):Width(w):Height(h)
        control.Depth:Set(function() return parent.Depth() + 1 end)
    end

    local function Panel(parent, x, y, w, h, color)
        local surface = Bitmap(parent)
        Position(surface, parent, x, y, w, h)
        surface:SetSolidColor(color)
        return surface
    end

    local function Text(parent, text, x, y, size)
        local label = UI.CreateText(parent, text, size * ratio, theme.Fonts.body)
        L(label):AtLeftTopIn(parent, x, y)
        label.Depth:Set(function() return parent.Depth() + 2 end)
        label:SetColor(C.text)
        label:DisableHitTest()
        return label
    end

    local function Fit(label, text, logicalWidth)
        local available = logicalWidth * layout.scale
        if label:GetStringAdvance(text) > available then
            local length = string.len(text)
            repeat
                length = length - 1
                while length > 0 and string.byte(text, length + 1) >= 128
                    and string.byte(text, length + 1) < 192 do
                    length = length - 1
                end
            until length <= 0 or label:GetStringAdvance(string.sub(text, 1, length) .. '…') <= available
            text = string.sub(text, 1, math.max(0, length)) .. '…'
        end
        label:SetText(text)
    end

    local function Tip(owner, text, body)
        if state.tip then Tooltip.DestroyMouseoverDisplay() end
        state.tip = owner
        if owner then
            Tooltip.CreateMouseoverDisplay(owner, {text = text, body = body or ''}, false, body and body ~= '', 360, true)
        end
    end

    local function Button(parent, x, y, w, value, click, height)
        height = height or M.buttonHeight
        local surface = Panel(parent, x, y, w, height, C.raised)
        local edge = theme.Outline(surface, L, w, height, C.border)
        local label = Text(surface, '', 0, 0, height > M.buttonHeight and M.secondaryText or M.buttonText)
        L(label):AtCenterIn(surface)
        local item = {control = surface, label = label, enabled = true}
        local function Paint()
            local fill = item.fill or item.selected and C.selected or C.raised
            surface:SetSolidColor(not item.enabled and C.surface or item.pressed and C.pressed
                or item.hover and (item.hoverFill or C.hover) or fill)
            edge(item.blocked and C.danger or (item.selected or item.hover or item.fill) and C.selectedBorder or C.border)
            label:SetColor(not item.enabled and C.disabledText or item.muted and C.muted or C.text)
        end
        function item.Set(text, enabled, selected)
            item.enabled, item.selected = enabled ~= false, selected
            Fit(label, text, w - 12)
            Paint()
        end
        surface.HandleEvent = function(_, event)
            if event.Type == 'MouseEnter' then
                item.hover = true
                if item.describe then item.describe(true) end
            elseif event.Type == 'MouseExit' then
                item.hover, item.pressed = false, false
                if item.describe then item.describe(false) end
            elseif event.Type == 'ButtonRelease' then
                item.pressed = false
            elseif event.Type == 'ButtonPress' and item.enabled then
                local mods = event.Modifiers or {}
                if mods.Right then
                    if item.clear then item.clear(mods) end
                elseif not mods.Middle then
                    item.pressed = true
                    Paint()
                    click(mods)
                end
                return true
            elseif event.Type == 'WheelRotation' then
                if item.wheel then return item.wheel(event) end
                return false
            end
            Paint()
            return true
        end
        item.Set(value)
        return item
    end

    local function Report(reason, success)
        if not state.status then return end
        state.status:SetColor(success and C.success or C.warning)
        Fit(state.status, reason and T(reason) or '', width)
    end

    local function Resize(height)
        L(root):Width(width):Height(height)
        layout.setSize(width, height)
    end

    local function Label(choice)
        return choice.label and T(choice.label) or choice.name or choice.id
    end

    local function Chord(key, event)
        local mods, held = state.mods, state.held
        event = event or {}
        return keys.Chord(key, mods.Ctrl or held.Ctrl or event.Ctrl,
            mods.Shift or held.Shift or event.Shift, mods.Alt or held.Alt or event.Alt)
    end

    local function Describe(cap)
        if state.dialog then return end
        local chord = Chord(cap.key)
        local choice = state.byId[runtime.GetAssignment(chord)]
        local reason = runtime.Reservation(chord) or choice and choice.reason
        local title = chord
        if choice and (state.colors or choice.group == 'caster') then
            local _, _, kind = palette.Get(palette.Kind(choice), C)
            title = title .. '   ·   ' .. T(kind)
        end
        local detail = choice and Label(choice) or not reason and T('cinema.unassigned') or ''
        if reason then detail = detail ~= '' and detail .. '\n' .. T(reason) or T(reason) end
        local switchReason = runtime.Reservation(chord, true)
        if switchReason == 'cinema.enter_switch_reserved' and switchReason ~= reason then
            detail = detail ~= '' and detail .. '\n' .. T(switchReason) or T(switchReason)
        end
        Tip(cap.button.control, title, detail)
    end

    local function ResetHover()
        Tip()
        state.hover = nil
        for _, cap in ipairs(state.caps or {}) do
            cap.button.hover, cap.button.pressed = false, false
        end
    end

    local function ClosePicker(teardown)
        local dialog = state.dialog
        if not dialog then return end
        state.dialog = nil
        ResetHover()
        dialog.Destroy()
        if not teardown then
            Resize(state.height)
            dock:Show()
            refresh()
        end
    end

    local widgets = {Position = Position, Panel = Panel, Button = Button, Text = Text, Fit = Fit,
        Tip = Tip, Label = Label, theme = theme, L = L, ratio = ratio, loc = loc, runtime = runtime}
    local function OpenPicker(chord, caption)
        local reason = runtime.Reservation(chord)
        if reason and not runtime.GetAssignment(chord) then Report(reason); return end
        ResetHover()
        Report()
        dock:Hide()
        Resize(dialogHeight)
        local overlay = Panel(root, 0, 0, width, dialogHeight, C.transparent)
        overlay.Depth:Set(function() return root.Depth() + 80 end)
        overlay.HandleEvent = function() return true end
        state.dialog = import(base .. 'ActionPicker.lua').Create(overlay, widgets, chord, caption,
            function(saved)
                ClosePicker()
                if saved then Report('cinema.saved', true) end
            end)
    end

    local function Clear(chord)
        state.confirm = false
        if not runtime.GetAssignment(chord) then
            Report(runtime.Reservation(chord) or 'cinema.no_shortcut')
        else
            local ok, reason = runtime.Clear(chord)
            Report(ok and 'cinema.cleared' or reason, ok)
        end
        refresh()
    end

    local function ColorControls()
        local paint
        local switch = Button(state.body, 168, 48, 240, '', function()
            state.confirm = false
            if not palette.Save(not state.colors) then
                Report('cinema.color_error')
                refresh()
                return
            end
            state.colors = not state.colors
            paint(state.colors)
            Report()
            refresh()
        end)
        Text(switch.control, T('cinema.colors'), 12, 9, M.secondaryText)
        paint = theme.SettingsSwitch(switch.control, L, 240, 36, ratio, true)
        paint(state.colors)
        state.legend = {}
        for _, kind in ipairs(palette.Order) do
            local color, _, key = palette.Get(kind, C)
            local chip = Panel(state.body, 0, 0, 14, 14, color)
            chip:DisableHitTest()
            local text = T(key)
            local label = Text(chip, text, 20, -2, M.label)
            state.legend[kind] = {chip = chip, width = 36 + math.ceil(label:GetStringAdvance(text) / layout.scale)}
        end
    end

    local function Legend(used)
        local x, y = 428, 48
        for _, kind in ipairs(palette.Order) do
            local item = state.legend[kind]
            item.chip:SetHidden(not used[kind])
            if used[kind] then
                if x + item.width > width then x, y = 428, y + 22 end
                L(item.chip):AtLeftTopIn(state.body, x, y)
                x = x + item.width
            end
        end
    end

    local function Grid()
        state.caps, state.byId = {}, {}
        for _, choice in ipairs(runtime.GetChoices()) do state.byId[choice.id] = choice end
        local bottom = state.height - 56
        local hint = Text(state.body, '', 0, bottom, M.secondaryText)
        Fit(hint, T('cinema.grid_hint'), width)
        hint:SetColor(C.muted)
        state.status = Text(state.body, '', 0, bottom + 26, M.secondaryText)
        local captions = {PageUp = 'PgUp', PageDown = 'PgDn', Delete = 'Del', Insert = 'Ins',
            PrintScreen = 'PrtSc', NumLock = 'Num', ScrollLock = 'ScrLk', Equals = '= +',
            MiddleMouse = T('cinema.mouse_middle'), XButton1 = T('cinema.mouse4'), XButton2 = T('cinema.mouse5')}
        local function Key(x, y, spec)
            local key, field = spec[2], spec[5] and spec[1]
            local caption = captions[key] or spec[1]
            local cap = {key = key, field = field, caption = caption}
            local button = Button(state.body, x, y, (spec[3] or 1) * 56 - 4, caption, function(held)
                state.confirm = false
                if field then
                    state.mods[field] = not state.mods[field]
                    Report()
                else
                    OpenPicker(Chord(key, held), caption)
                end
                refresh()
            end, spec[6] or 50)
            cap.button = button
            if key and key ~= 'Esc' then
                button.clear = function(held) Clear(Chord(key, held)) end
                button.describe = function(hover)
                    if hover and not state.dialog then
                        state.hover = cap
                        Describe(cap)
                    elseif state.hover == cap then
                        state.hover = nil
                        Tip()
                    end
                end
            end
            table.insert(state.caps, cap)
        end
        for _, row in ipairs(keys.Rows) do
            local x, y = row[1], row[2]
            if y < numPadTop or memory.cinemaPad then
                for _, spec in ipairs(row[3]) do
                    x = x + (spec[4] or 0) * 56
                    Key(x, keyboardTop + y, spec)
                    x = x + (spec[3] or 1) * 56
                end
            end
        end
        Button(state.body, 0, 48, 160, T(memory.cinemaPad and 'cinema.numpad_open' or 'cinema.numpad_closed'),
            function() memory.cinemaPad = not memory.cinemaPad; rebuild() end)
        ColorControls()
        state.mode = Button(state.body, 0, 0, 292, '', function()
            state.confirm = false
            local ok, message = runtime.Toggle()
            Report(not ok and message or nil)
            refresh()
        end)
        state.defaults = Button(state.body, width - 248, 0, 248, '', function()
            if not state.confirm then
                state.confirm = true
                Report('cinema.defaults_hint')
            else
                state.confirm = false
                local ok, message = runtime.ApplyDefaults()
                Report(ok and 'cinema.defaults_done' or message, ok)
            end
            refresh()
        end)
        local watcher = Group(state.body)
        watcher:DisableHitTest()
        local function UpdateHeld(ctrl, shift, alt)
            local held = state.held
            if held.Ctrl == ctrl and held.Shift == shift and held.Alt == alt then return end
            held.Ctrl, held.Shift, held.Alt = ctrl, shift, alt
            refresh()
        end
        watcher.OnFrame = function() UpdateHeld(IsKeyDown(17), IsKeyDown(16), IsKeyDown(18)) end
        local oldHide = state.body.OnHide
        state.body.OnHide = function(self, hidden)
            watcher:SetNeedsFrameUpdate(not hidden)
            if hidden then
                ResetHover()
                UpdateHeld(false, false, false)
            else
                watcher:OnFrame()
            end
            if oldHide then return oldHide(self, hidden) end
        end
        watcher:SetNeedsFrameUpdate(true)
        watcher:OnFrame()
    end

    refresh = function()
        if not state.status then return end
        local bindings, used = {}, {}
        for _, choice in ipairs(runtime.GetChoices()) do
            local chord = runtime.GetChord(choice.id)
            if chord then bindings[chord] = choice end
        end
        for _, cap in ipairs(state.caps) do
            local item, field = cap.button, cap.field
            local chord = cap.key and Chord(cap.key)
            local choice = bindings[chord]
            item.blocked = chord and (runtime.Reservation(chord) or choice and choice.reason)
            local kind = item.blocked and 'reserved' or choice and palette.Kind(choice)
            item.fill, item.hoverFill = nil, nil
            if kind and state.colors then
                item.fill, item.hoverFill = palette.Get(kind, C)
                used[kind] = true
            elseif kind then
                item.fill, item.hoverFill = C.accent, C.accentHover
            end
            item.Set(cap.caption, cap.key ~= 'Esc', field and (state.mods[field] or state.held[field]))
        end
        Legend(used)
        state.defaults.Set(T(state.confirm and 'cinema.confirm_defaults' or 'cinema.apply_defaults'), true, state.confirm)
        local active, switch = runtime.GetState()
        state.mode.Set(T(active and 'cinema.mode_on' or 'cinema.mode_off')
            .. (switch and ' · ' .. switch or ''), switch ~= nil, active)
        if state.hover then Describe(state.hover) end
    end

    rebuild = function()
        ClosePicker(true)
        ResetHover()
        state.status, state.caps, state.confirm = nil, nil, false
        if state.body then state.body:Destroy() end
        state.height = KeyboardHeight(memory.cinemaPad)
        state.body = Group(root)
        state.body:DisableHitTest()
        Position(state.body, root, 0, 0, width, state.height)
        Grid()
        refresh()
        Resize(state.height)
        AnchorDock(root, dock, L, M, memory.cinemaPad)
        dock:Show()
    end

    root.CanLeave = function(_, continuation)
        if state.dialog then
            state.dialog.Back()
        elseif state.confirm then
            state.confirm = false
            Report()
            refresh()
        else
            return true
        end
        if continuation then continuation(false) end
        return false
    end
    root.BeforeParentHide = function()
        ClosePicker()
        ResetHover()
    end
    root.OnLanguageChanged = function()
        dock.OnLanguageChanged()
        rebuild()
    end
    local oldDestroy = root.OnDestroy
    root.OnDestroy = function(self)
        runtime.Unsubscribe(root)
        ClosePicker(true)
        Tip()
        if oldDestroy then oldDestroy(self) end
    end
    rebuild()
    runtime.Subscribe(root, function(kind)
        if kind == nil or kind == 'bindings' then
            refresh()
            if state.dialog then state.dialog.Refresh() end
        end
    end)
end

function Create(parent, layout, memory)
    local root = import('/lua/maui/group.lua').Group(parent)
    root:DisableHitTest()
    root.Depth:Set(function() return parent.Depth() + 1 end)
    ReUI.UI.FloorLayouter(layout.scale)(root):AtLeftTopIn(parent, 0, 0):Width(width):Height(KeyboardHeight(memory.cinemaPad))
    local opened = false
    root.AfterParentShow = function(self)
        if opened then return end
        opened = true
        local ok, message = pcall(Build, self, layout, memory)
        if not ok then
            self:Destroy()
            error(message)
        end
    end
    return root
end
