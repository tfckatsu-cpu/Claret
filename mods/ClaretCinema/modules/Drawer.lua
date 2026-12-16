local tabs = {
    {'general', 'cinema.drawer_general'},
    {'move', 'cinema.drawer_move'},
    {'pan', 'cinema.drawer_pan'},
    {'spin', 'cinema.drawer_spin'},
}
local texture = '/mods/ClaretCinema/textures/ui/'

function PixelSpan(origin, first, last, scale)
    local start = math.floor(origin + first * scale)
    local finish = math.floor(origin + last * scale)
    return start, math.max(1, finish - start + 1)
end

function Create(parent, director, runtime)
    local Group = import('/lua/maui/group.lua').Group
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local UI = import('/lua/ui/uiutil.lua')
    local Slider = import('/mods/ClaretCinema/modules/Slider.lua')
    local specs = import('/mods/ClaretCinema/modules/Director.lua')
    local Theme = import('/mods/ClaretCore/modules/Theme.lua')
    local Tooltip = import('/lua/ui/game/tooltip.lua')
    local localization = ReUI.ClaretCore.Localization
    local T, C, M = localization.Text, Theme.Colors, Theme.Metrics
    local pixel = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local width, top, dockWidth, dockGap = 432, 152, 8, 8
    local inset = M.panelGap
    local contentWidth, pageTop, footerHeight = width - 2 * inset, 112, 32
    local sliderStep, buttonStep = 44, 40
    local generalActionsTop = table.getn(specs.Visual) * sliderStep + 8
    local generalHeight = generalActionsTop + 3 * buttonStep + 36 + 2 * M.buttonHeight + 8
    local maxHeight = pageTop + math.max(generalHeight, 656) + footerHeight
    local groupWidth = width + dockWidth + dockGap
    local scale = math.min(pixel, (parent.Height() - inset) / (maxHeight + top + inset),
        (parent.Width() - inset) / (groupWidth + inset))
    local ratio = scale / pixel
    local L = ReUI.UI.FloorLayouter(scale)
    local state = {tab = 'general', opened = false, slide = 0}
    local activeDrag, activeDragIcon
    local function CancelDrag()
        if activeDrag then
            local drag = activeDrag
            activeDrag = nil
            if activeDragIcon then activeDragIcon:SetTexture(texture .. 'thumb.png'); activeDragIcon = nil end
            drag:Destroy()
        end
    end
    local tooltipOwner
    local function DismissButtonTooltip()
        if tooltipOwner then Tooltip.DestroyMouseoverDisplay(); tooltipOwner = nil end
    end
    local owner = Group(parent)
    owner:DisableHitTest()
    L(owner):AtLeftTopIn(parent, 0, 0)
    owner.Width:Set(function() return parent.Width() end)
    owner.Height:Set(function() return parent.Height() end)
    owner.Depth:Set(function() return parent.Depth() + 30 end)

    local function Text(host, value, x, y, size, color, bold)
        local control = UI.CreateText(host, value, size * ratio, bold and Theme.Fonts.heading or Theme.Fonts.body)
        control:SetColor(color or C.text)
        control:DisableHitTest()
        control.Depth:Set(function() return host.Depth() + 2 end)
        L(control):AtLeftTopIn(host, x, y)
        return control
    end

    local function Block(host, color, x, y, w, h, depth)
        local control = Bitmap(host)
        control:SetSolidColor(color)
        control:DisableHitTest()
        control.Depth:Set(function() return host.Depth() + depth end)
        L(control):AtLeftTopIn(host, x, y):Width(w):Height(h)
        return control
    end

    local function Button(host, value, x, y, w, h, click, tab)
        local control = Bitmap(host)
        L(control):AtLeftTopIn(host, x, y):Width(w):Height(h)
        control.Depth:Set(function() return host.Depth() + 1 end)
        local edge, resizeEdge, indicator
        if tab then
            indicator = Block(control, C.accentText, 8, h - 2, w - 16, 2, 1)
        else
            edge, resizeEdge = Theme.Outline(control, L, w, h)
        end
        local button = {control = control}
        button.Resize = resizeEdge
        if value ~= nil then
            button.label = Text(control, value, 0, 0, M.buttonText)
            L(button.label):AtCenterIn(control)
        end
        local function Paint()
            control:SetSolidColor(button.disabled and C.surface or button.pressed and C.pressed or button.selected and (button.hover and C.accentPressed or C.selected)
                or button.hover and C.hover or tab and C.surface or C.raised)
            if indicator then
                indicator:SetHidden(not button.selected)
                button.label:SetColor(button.selected and C.text or C.muted)
            else
                edge(not button.disabled and (button.hover or button.selected) and C.selectedBorder or C.border)
                if button.label then button.label:SetColor(button.disabled and C.disabledText or C.text) end
            end
        end
        button.SetBound = function(key, id)
            local chord, blocked
            if id then chord, blocked = runtime.GetChord(id) end
            local base = T(key)
            local full = base .. (chord and ' · ' .. chord or '')
                .. (blocked and ' · ' .. T('cinema.bind_blocked') or '')
            local display = base .. (chord and ' · ' .. chord .. (blocked and ' !' or '') or '')
            if button.label:GetStringAdvance(display) > (w - 16) * scale then
                display = base .. (chord and (blocked and ' · … !' or ' · …') or '')
            end
            button.label:SetText(display)
            button.tooltip = chord and full or nil
            if tooltipOwner == control then
                DismissButtonTooltip()
                if button.tooltip and state.opened then
                    Tooltip.CreateMouseoverDisplay(control, {text = button.tooltip})
                    tooltipOwner = control
                end
            end
        end
        button.Select = function(value) button.selected = value; Paint() end
        button.Enable = function(value) button.disabled = not value; Paint() end
        control.HandleEvent = function(self, event)
            if event.Type == 'MouseEnter' then
                button.hover = true; Paint()
                if button.tooltip and state.opened then
                    DismissButtonTooltip()
                    Tooltip.CreateMouseoverDisplay(self, {text = button.tooltip})
                    tooltipOwner = self
                end
            elseif event.Type == 'MouseExit' then
                button.hover, button.pressed = false, false; Paint()
                if tooltipOwner == self then DismissButtonTooltip() end
            elseif event.Type == 'ButtonRelease' then button.pressed = false; Paint()
            elseif event.Type == 'ButtonPress' and not button.disabled and not (event.Modifiers and event.Modifiers.Right) then
                button.pressed = true; Paint(); click()
            end
            return true
        end
        Paint()
        return button
    end

    local pane, title, status, mode, resize, buildPage, refreshPage
    local tabButtons = {}
    local edgeTab, dock
    local function Position()
        local remaining = 1 - state.slide
        pane.Left:Set(function()
            if runtime.GetDockSettings().side == 'right' then
                return dock.Left() - math.floor(dockGap * scale) - pane.Width()
            end
            return dock.Left() + dock.Width() + math.floor(dockGap * scale)
        end)
        pane.Top:Set(function()
            local desired = dock.Top() - math.floor((8 + 8 * remaining * remaining) * scale)
            return math.max(parent.Top(), math.min(desired, parent.Top() + parent.Height() - pane.Height()))
        end)
    end

    local function Report(ok, message)
        state.error = not ok and message or nil
        if status then
            status:SetColor(state.error and C.danger or C.muted)
            local key = state.error or state.motion
            status:SetText(key and T(key) or '')
        end
    end

    local function RefreshMode()
        if not mode then return end
        local active, chord = runtime.GetState()
        local text = T(active and 'cinema.state_on' or 'cinema.state_off')
        local full = chord and text .. ' · ' .. chord or text
        mode.tooltip = full
        if mode.label:GetStringAdvance(full) > 152 * scale then
            full = chord and text .. ' · …' or text
        end
        mode.label:SetText(full)
        mode.Select(active)
    end

    local function SliderRow(host, spec, y, read, write)
        Text(host, T(spec.label), 0, y, M.buttonText)
        local value = Text(host, '', 0, y, M.buttonText, C.accentText, true)
        value.Left:Set(function() return host.Right() - value.Width() end)
        local steps = math.floor((spec.max - spec.min) / spec.step + 0.5)
        local slider = Slider.Create(host, L, 0, y + 16, contentWidth, 0, steps, 1)
        local updating = false
        local function Display()
            updating = true
            local number = read()
            value:SetText(string.format('%.5g', number))
            slider:SetValue(math.floor((number - spec.min) / spec.step + 0.5))
            updating = false
        end
        Display()
        local original = slider.OnValueChanged
        slider.OnValueChanged = function(self, index)
            if original then original(self, index) end
            if updating then return end
            local ok, message = write(math.min(spec.max, spec.min + spec.step * index))
            value:SetText(string.format('%.5g', read()))
            Report(ok, message)
        end
        return Display
    end

    local function General(page)
        local refresh = {}
        for index, spec in ipairs(specs.Visual) do
            local field = spec
            refresh[index] = SliderRow(page, field, (index - 1) * sliderStep,
                function() return director.GetVisual(field.id) end,
                function(value) return director.SetVisual(field, value) end)
        end
        Block(page, C.border, 0, generalActionsTop - 8, contentWidth, 1, 1)
        local switches = {
            {'boxes', 'cinema.boxes_short', true},
            {'decals', 'cinema.decals_short', true},
        }
        for index, entry in ipairs(switches) do
            local id, inverted = entry[1], entry[3]
            local row = Group(page)
            L(row):AtLeftTopIn(page, 0, generalActionsTop + (index - 1) * buttonStep)
                :Width(contentWidth):Height(M.rowHeight)
            row.Depth:Set(function() return page.Depth() + 1 end)
            Text(row, T(entry[2]), 0, 10, M.secondaryText)
            local paint = Theme.SettingsSwitch(row, L, contentWidth, M.rowHeight, ratio, true)
            local function Update()
                local value = runtime.GetCommandChanged(id)
                paint(inverted and not value or not inverted and value)
            end
            table.insert(refresh, Update)
            Update()
            row.HandleEvent = function(self, event)
                if event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                    Report(runtime.RunDrawer(id))
                    Update()
                end
                return true
            end
        end
        local hudTop = generalActionsTop + 2 * buttonStep + 4
        Text(page, T('cinema.flight_view'), 0, hudTop, M.secondaryText)
        local cell = (contentWidth - 16) / 3
        for index, option in ipairs({{false, 'cinema.view_normal'}, {'icons', 'cinema.view_icons'}, {true, 'cinema.view_none'}}) do
            local value = option[1]
            local button = Button(page, T(option[2]), (index - 1) * (cell + 8), hudTop + 24, cell, M.buttonHeight,
                function() Report(runtime.SetAutoHideHud(value)) end)
            local function Update() button.Select(runtime.GetAutoHideHud() == value) end
            table.insert(refresh, Update)
            Update()
        end
        Button(page, T('cinema.reset'), 0, generalHeight - 2 * M.buttonHeight - 8, contentWidth, M.buttonHeight,
            function() Report(runtime.RunDrawer('reset')) end)
        Button(page, T('cinema.reset_visual'), 0, generalHeight - M.buttonHeight, contentWidth, M.buttonHeight, function()
            Report(director.ResetVisual())
            for _, update in ipairs(refresh) do update() end
        end)
        refreshPage = function() for _, update in ipairs(refresh) do update() end end
        return generalHeight
    end

    local function Route(page, updates)
        local last = director.LastPoint()
        local selected = state.point or last
        if not director.Point(selected) then selected = last end
        local count = last
        if last > 0 and not director.Point(1) then count = last - 1 end
        Text(page, T('cinema.route') .. '   ' .. count .. ' / ' .. specs.MaxPoints, 0, 8, M.text)
        local add = Button(page, '', contentWidth - 224, 0, 224, M.buttonHeight, function()
            Report(runtime.RunDrawer(director.Point(1) and 'move_append' or 'move_origin'))
        end)
        local function UpdateAdd()
            if director.Point(1) then add.SetBound('cinema.route_append', 'move_append')
            else add.SetBound('cinema.capture_origin', 'move_origin') end
            add.Enable(last < specs.MaxPoints)
        end
        table.insert(updates, UpdateAdd)
        local row = buttonStep + 4
        if last > 0 then
            local confirm, slots, update = false, {}, nil
            local slotWidth = (contentWidth - 7 * 4) / 8
            for index = 1, last do
                local slot = index
                if director.Point(slot) then
                    local x = math.mod(slot - 1, 8) * (slotWidth + 4)
                    local y = row + math.floor((slot - 1) / 8) * buttonStep
                    slots[slot] = Button(page, string.char(64 + slot), x, y, slotWidth, M.buttonHeight, function()
                        state.point, selected, confirm = slot, slot, false
                        update()
                    end)
                end
            end
            row = row + math.ceil(last / 8) * buttonStep
            local w = (contentWidth - 12) / 4
            Button(page, T('cinema.jump_pose'), 0, row, w, M.buttonHeight, function()
                confirm = false
                Report(director.JumpPoint(selected))
                update()
            end)
            Button(page, T('cinema.route_replace'), w + 4, row, w, M.buttonHeight, function()
                confirm = false
                Report(director.SavePoint(selected))
                update()
            end)
            local insert = Button(page, T('cinema.route_insert'), 2 * (w + 4), row, w, M.buttonHeight, function()
                local ok, message = director.InsertAfter(selected)
                Report(ok, message)
                if ok then state.point = selected + 1; buildPage() end
            end)
            insert.tooltip = T('cinema.insert_hint')
            local remove = Button(page, '', 3 * (w + 4), row, w, M.buttonHeight, function()
                if not confirm then confirm = true; update(); return end
                local ok, message = director.RemovePoint(selected)
                Report(ok, message)
                if ok then state.point = math.min(selected, director.LastPoint()); buildPage() end
            end)
            row = row + buttonStep
            local summary = Text(page, '', 0, row, M.label, C.muted)
            update = function()
                for index, button in pairs(slots) do button.Select(index == selected) end
                insert.Enable(last < specs.MaxPoints and selected < last)
                remove.label:SetText(T(confirm and 'cinema.route_confirm' or 'cinema.route_remove'))
                local pose = director.Point(selected)
                local p = pose.Focus
                summary:SetText(string.format('%s   ·   XYZ %.0f / %.0f / %.0f   ·   %s %.2f',
                    string.char(64 + selected), p.x, p.y, p.z, T('cinema.zoom_short'), pose.Zoom))
            end
            table.insert(updates, update)
            row = row + 24
        end
        local half = (contentWidth - 8) / 2
        for index, key in ipairs({'cinema.continuous', 'cinema.stepped'}) do
            local stepped = index == 2
            local option = Button(page, T(key), (index - 1) * (half + 8), row, half, M.buttonHeight, function()
                if (director.Get('move', 'stepped') == true) ~= stepped then director.ToggleSteps(); refreshPage() end
            end)
            table.insert(updates, function() option.Select((director.Get('move', 'stepped') == true) == stepped) end)
        end
        return row + buttonStep
    end

    local function MotionPage(page, tab)
        local y = 0
        local updates = {}
        local function Pose(slot, captureKey)
            local row = y
            local id = tab .. '_' .. slot
            local button = Button(page, '', 0, row, contentWidth - 140, M.buttonHeight,
                function() Report(runtime.RunDrawer(id)) end)
            Button(page, T('cinema.jump_pose'), contentWidth - 132, row, 132, M.buttonHeight,
                function() Report(director.Jump(tab, slot)) end)
            local summary = Text(page, '', 0, row + 40, M.secondaryText, C.muted)
            table.insert(updates, function()
                button.SetBound(captureKey, id)
                local pose = director.Get(tab, slot)
                local detail = pose and pose.Focus
                summary:SetText(detail and string.format('XYZ %.0f / %.0f / %.0f   ·   %s %.2f',
                    detail.x, detail.y, detail.z, T('cinema.zoom_short'), pose.Zoom) or T('cinema.pose_empty'))
            end)
            y = y + 64
        end
        if tab == 'move' then y = Route(page, updates)
        else Pose('origin', 'cinema.capture_origin') end
        local switch = Group(page)
        L(switch):AtLeftTopIn(page, 0, y):Width(contentWidth):Height(M.rowHeight)
        switch.Depth:Set(function() return page.Depth() + 1 end)
        Text(switch, T('cinema.use_origin'), 0, 10, M.secondaryText)
        local paint = Theme.SettingsSwitch(switch, L, contentWidth, M.rowHeight, ratio, true)
        local function UpdateSwitch() paint(director.Get(tab, 'useOrigin') == true) end
        table.insert(updates, UpdateSwitch)
        UpdateSwitch()
        switch.HandleEvent = function(self, event)
            if event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                Report(director.ToggleOrigin(tab)); UpdateSwitch()
            end
            return true
        end
        y = y + 48
        for _, spec in ipairs(specs.Motion[tab]) do
            local field = spec
            SliderRow(page, field, y, function() return director.Get(tab, field.id) end,
                function(value) return director.Set(tab, field, value) end)
            y = y + sliderStep
        end
        local updateCurve, paintPresets
        if tab == 'move' then
            Text(page, T('cinema.curve_title'), 0, y + 4, M.secondaryText, C.text)
            local curveState = Text(page, '', 0, y + 4, M.label, C.muted)
            curveState.Left:Set(function() return page.Right() - curveState.Width() end)
            y = y + 28
            local presets = {
                {'smooth', 'cinema.curve_smooth'}, {'linear', 'cinema.curve_linear'},
                {'easeIn', 'cinema.curve_in'}, {'easeOut', 'cinema.curve_out'},
            }
            local buttons = {}
            local curveNames = {smooth = 'cinema.curve_smooth', linear = 'cinema.curve_linear',
                easeIn = 'cinema.curve_in', easeOut = 'cinema.curve_out', custom = 'cinema.curve_custom'}
            local presetWidth = (contentWidth - 12) / 4
            for index, pair in ipairs(presets) do
                local id = pair[1]
                buttons[id] = Button(page, T(pair[2]), (index - 1) * (presetWidth + 4), y,
                    presetWidth, M.buttonHeight, function()
                        director.SetCurvePreset(id)
                        updateCurve()
                    end)
            end
            y = y + M.buttonHeight + 8
            Button(page, T(state.graph and 'cinema.hide_graph' or 'cinema.show_graph'), 0, y, contentWidth, M.buttonHeight,
                function() state.graph = not state.graph; buildPage() end)
            y = y + buttonStep
            paintPresets = function()
                local _, _, preset = director.GetCurve()
                for id, button in pairs(buttons) do button.Select(id == preset) end
                curveState:SetText(T(curveNames[preset]))
            end
            updateCurve = paintPresets
        end
        if tab == 'move' and state.graph then
            local plot = Bitmap(page)
            local graphInset, graphSpan = 12, 96
            plot:SetSolidColor(C.surface)
            L(plot):AtLeftTopIn(page, 0, y):Width(contentWidth):Height(120)
            plot.Depth:Set(function() return page.Depth() + 1 end)
            plot:DisableHitTest()
            local span = contentWidth - 2 * graphInset
            local axisY = Block(plot, C.border, graphInset, graphInset, 1, graphSpan, 1)
            local axisX = Block(plot, C.border, graphInset, graphInset + graphSpan, span, 1, 1)
            axisY.Left:Set(function() return math.floor(plot.Left() + graphInset * scale) end)
            axisY.Top:Set(function() return (PixelSpan(plot.Top(), graphInset, graphInset + graphSpan, scale)) end)
            axisY.Height:Set(function()
                local _, height = PixelSpan(plot.Top(), graphInset, graphInset + graphSpan, scale)
                return height
            end)
            axisX.Left:Set(function() return (PixelSpan(plot.Left(), graphInset, graphInset + span, scale)) end)
            axisX.Top:Set(function() return math.floor(plot.Top() + (graphInset + graphSpan) * scale) end)
            axisX.Width:Set(function()
                local _, width = PixelSpan(plot.Left(), graphInset, graphInset + span, scale)
                return width
            end)
            axisY.Width:Set(math.max(1, math.floor(scale)))
            axisX.Height:Set(math.max(1, math.floor(scale)))
            local segments = {}
            local function CreateSegment(index)
                local segment = Block(plot, C.accentText, 0, 0, 1, 2, 1)
                local first = graphInset + span * index / 128
                local last = graphInset + span * (index + 1) / 128
                segment.Left:Set(function() return (PixelSpan(plot.Left(), first, last, scale)) end)
                segment.Width:Set(function()
                    local _, width = PixelSpan(plot.Left(), first, last, scale)
                    return width
                end)
                return segment
            end
            for index = 0, 127 do
                segments[index] = CreateSegment(index)
            end
            local handles = {}
            local function CreateHandle(slot)
                local handle = Bitmap(plot)
                handle:SetSolidColor(C.transparent)
                L(handle):Width(24):Height(24)
                handle.Depth:Set(function() return plot.Depth() + 3 end)
                handles[slot] = handle
                local icon = Bitmap(handle, texture .. 'thumb.png')
                icon:DisableHitTest()
                icon.Depth:Set(function() return handle.Depth() + 1 end)
                L(icon):Width(16):Height(24):AtCenterIn(handle)
                handle.HandleEvent = function(self, event)
                    if event.Type == 'MouseEnter' then icon:SetTexture(texture .. 'thumb-over.png'); return true end
                    if event.Type == 'MouseExit' then icon:SetTexture(texture .. 'thumb.png'); return true end
                    if event.Type ~= 'ButtonPress' or event.Modifiers and event.Modifiers.Right then return true end
                    CancelDrag()
                    icon:SetTexture(texture .. 'thumb-down.png')
                    local first, second = director.GetCurve()
                    local initial = slot == 1 and first or second
                    local startY = event.MouseY
                    local Dragger = import('/lua/maui/dragger.lua').Dragger
                    local drag = Dragger()
                    activeDrag = drag
                    activeDragIcon = icon
                    local function Apply(mouseY)
                        if activeDrag ~= drag or state.page ~= page or not state.opened then return end
                        if type(mouseY) ~= 'number' then return end
                        local travel = math.floor(plot.Top() + (graphInset + graphSpan - 12) * scale)
                            - math.floor(plot.Top() + (graphInset - 12) * scale)
                        if travel <= 0 then return end
                        local value = math.max(0, math.min(1, initial - (mouseY - startY) / travel))
                        local a, b = director.GetCurve()
                        local oldA, oldB = a, b
                        if slot == 1 then a = math.min(value, b) else b = math.max(value, a) end
                        if a == oldA and b == oldB then return end
                        director.SetCurve(a, b)
                        updateCurve()
                    end
                    drag.OnMove = function(_, x, mouseY) Apply(mouseY) end
                    drag.OnRelease = function(control, x, mouseY)
                        if activeDrag ~= control then return end
                        Apply(mouseY)
                        activeDrag, activeDragIcon = nil, nil
                        icon:SetTexture(texture .. 'thumb.png')
                        control:Destroy()
                    end
                    drag.OnCancel = function(control)
                        if activeDrag ~= control then return end
                        activeDrag, activeDragIcon = nil, nil
                        icon:SetTexture(texture .. 'thumb.png')
                        control:Destroy()
                    end
                    local ok = pcall(PostDragger, self:GetRootFrame(), event.KeyCode, drag)
                    if not ok then CancelDrag() end
                    return true
                end
            end
            CreateHandle(1)
            CreateHandle(2)
            updateCurve = function()
                local first, second = director.GetCurve()
                paintPresets()
                for index = 0, 127 do
                    local startValue = specs.CurveValue(index / 128, first, second)
                    local endValue = specs.CurveValue((index + 1) / 128, first, second)
                    local high = graphInset + graphSpan * (1 - endValue)
                    local low = graphInset + graphSpan * (1 - startValue)
                    local segment = segments[index]
                    segment.Top:Set(function() return math.floor(plot.Top() + high * scale) end)
                    segment.Height:Set(math.max(1, math.ceil((low - high) * scale) + 1))
                end
                L(handles[1]):AtLeftTopIn(plot, graphInset + span / 3 - 12, graphInset + graphSpan * (1 - first) - 12)
                L(handles[2]):AtLeftTopIn(plot, graphInset + 2 * span / 3 - 12, graphInset + graphSpan * (1 - second) - 12)
            end
            Text(page, T('cinema.curve_drag'), 0, y + 124, M.label, C.muted)
            y = y + 144
        end
        if updateCurve then updateCurve() end
        y = y + 8
        local transportWidth = (contentWidth - 8) / 2
        Button(page, T('cinema.preview'), 0, y, transportWidth, M.buttonHeight, function() Report(director.Play(tab, true)) end)
        local play = Button(page, '', transportWidth + 8, y, transportWidth, M.buttonHeight,
            function() Report(runtime.RunDrawer(tab == 'move' and director.IsWaiting() and 'move_next' or tab .. '_play')) end)
        table.insert(updates, function()
            if tab == 'move' and director.IsWaiting() then play.SetBound('cinema.next', 'move_next')
            else play.SetBound('cinema.play', tab .. '_play') end
        end)
        refreshPage = function() for _, update in ipairs(updates) do update() end end
        refreshPage()
        return y + M.buttonHeight
    end

    buildPage = function()
        CancelDrag()
        DismissButtonTooltip()
        refreshPage = nil
        if state.page then state.page:Destroy() end
        local page = Group(pane)
        page:DisableHitTest()
        L(page):AtLeftTopIn(pane, inset, pageTop):Width(contentWidth)
        page.Depth:Set(function() return pane.Depth() + 2 end)
        state.page = page
        local pageHeight
        if state.tab == 'general' then pageHeight = General(page)
        else pageHeight = MotionPage(page, state.tab) end
        local height = pageTop + pageHeight + footerHeight
        L(page):Height(pageHeight)
        L(pane):Height(height)
        L(status):AtLeftTopIn(pane, inset, pageTop + pageHeight + 8)
        resize(width, height)
        Position()
        for id, button in pairs(tabButtons) do button.Select(id == state.tab) end
    end

    local function Build()
        pane = Bitmap(owner)
        L(pane):Width(width):Height(maxHeight)
        Position()
        pane.Depth:Set(function() return owner.Depth() + 1 end)
        pane.HandleEvent = function() return true end
        resize = Theme.RoundedPanel(pane, L, width, maxHeight, C.canvas, C.border, true)
        title = Text(pane, T('cinema.drawer_title'), inset, 18, M.heading, C.text, true)
        local modeWidth = 248
        local modeRow = Group(pane)
        L(modeRow):AtLeftTopIn(pane, width - inset - modeWidth, 12):Width(modeWidth):Height(M.buttonHeight)
        modeRow.Depth:Set(function() return pane.Depth() + 1 end)
        local modePaint = Theme.SettingsSwitch(modeRow, L, modeWidth, M.buttonHeight, ratio, true)
        mode = {label = Text(modeRow, '', 0, 10, M.secondaryText), Select = modePaint}
        modeRow.HandleEvent = function(self, event)
            if event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                DismissButtonTooltip()
                Report(runtime.Toggle())
                RefreshMode()
            elseif event.Type == 'MouseEnter' and mode.tooltip then
                DismissButtonTooltip()
                Tooltip.CreateMouseoverDisplay(self, {text = mode.tooltip})
                tooltipOwner = self
            elseif event.Type == 'MouseExit' and tooltipOwner == self then
                DismissButtonTooltip()
            end
            return true
        end
        Block(pane, C.border, inset, 56, contentWidth, 1, 3)
        local tabWidth = (contentWidth - 24) / 4
        for index, pair in ipairs(tabs) do
            local id = pair[1]
            tabButtons[id] = Button(pane, T(pair[2]), inset + (index - 1) * (tabWidth + 8), 64, tabWidth, M.buttonHeight, function()
                if state.tab == id then return end
                state.tab = id
                Report(true)
                buildPage()
            end, true)
        end
        status = Text(pane, '', inset, 0, M.label, C.muted)
        RefreshMode()
        Report(not state.error, state.error)
        buildPage()
        local previous = pane.OnFrame
        pane.OnFrame = function(self, elapsed)
            if previous then previous(self, elapsed) end
            local goal = state.opened and 1 or 0
            if state.opened then state.slide = math.min(1, state.slide + elapsed / 0.16)
            else state.slide = math.max(0, state.slide - elapsed / 0.16) end
            Position()
            if state.fading then self:SetAlpha(state.slide, true) end
            if state.slide == goal then
                self:SetNeedsFrameUpdate(false)
                if not state.opened then
                    self:Hide()
                    self:SetAlpha(1, true)
                end
                state.fading = false
            end
        end
    end

    edgeTab = Button(owner, nil, 0, top + 8, dockWidth, M.rowHeight, function()
        if not pane then
            local ok, message = pcall(Build)
            if not ok then
                if pane then pane:Destroy() end
                pane, title, mode, status, resize, state.page = nil, nil, nil, nil, nil, nil
                tabButtons = {}
                WARN('[ClaretCinema] Could not open the shooting drawer: ' .. tostring(message))
                return
            end
        end
        state.opened = not state.opened
        if not state.opened then CancelDrag() end
        if not state.opened then DismissButtonTooltip() end
        edgeTab.Select(state.opened)
        if state.opened then
            if state.refreshOnShow then state.refreshOnShow = nil; buildPage() end
            pane:Show()
        end
        if UI.GetAnimationPrefs() then
            state.fading = not state.opened or state.slide > 0 and state.slide < 1
            pane:SetNeedsFrameUpdate(true)
        else
            state.slide = state.opened and 1 or 0
            state.fading = false
            pane:SetNeedsFrameUpdate(false)
            pane:SetAlpha(1, true)
            Position()
            if not state.opened then pane:Hide() end
        end
    end)
    dock = edgeTab.control
    dock.Depth:Set(function() return owner.Depth() + 12 end)
    dock:SetAlpha(0.55, true)
    local dockDrag, previewY, previewTop
    local function DockTop()
        local config = runtime.GetDockSettings()
        local travel = math.max(0, parent.Height() - dock.Height())
        if previewTop ~= nil then return parent.Top() + previewTop end
        local y = previewY
        if y == nil then y = config.y end
        if y == nil then return parent.Top() + math.min(travel, math.floor((top + 8) * scale)) end
        return parent.Top() + math.floor(travel * y + 0.5)
    end
    local function ApplyDock()
        local config = runtime.GetDockSettings()
        local available = (parent.Width() - inset * scale) / scale - width - dockGap
        local factor = math.max(0.1, math.min(config.scale / 100, available / dockWidth))
        local w, h = dockWidth * factor, M.rowHeight * factor
        L(dock):Width(w):Height(h)
        edgeTab.Resize(w, h)
        dock.Left:Set(function()
            return config.side == 'right' and parent.Left() + parent.Width() - dock.Width() or parent.Left()
        end)
        dock.Top:Set(DockTop)
        if pane then Position() end
    end
    local function CancelDockDrag()
        if dockDrag then
            local drag = dockDrag
            dockDrag = nil
            previewY, previewTop = nil, nil
            drag:Destroy()
            dock.Top:Set(DockTop)
        end
    end
    ApplyDock()
    local dockEvent = dock.HandleEvent
    dock.HandleEvent = function(self, event)
        local handled
        if event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
            if runtime.GetDockSettings().locked then
                handled = dockEvent(self, event)
            elseif type(event.MouseX) == 'number' and type(event.MouseY) == 'number' and not dockDrag then
                CancelDrag()
                local startX, startY, initialTop = event.MouseX, event.MouseY, dock.Top()
                local drag = import('/lua/maui/dragger.lua').Dragger()
                local moved, swiped = false, false
                dockDrag = drag
                local function Move(x, y)
                    if dockDrag ~= drag or type(x) ~= 'number' or type(y) ~= 'number' then return end
                    if math.abs(x - startX) >= 4 then swiped = true end
                    if math.abs(y - startY) >= 4 then moved = true end
                    if moved then
                        local travel = math.max(0, parent.Height() - dock.Height())
                        if travel > 0 then
                            previewTop = math.max(0, math.min(travel,
                                math.floor(initialTop + y - startY - parent.Top() + 0.5)))
                            previewY = previewTop / travel
                            dock.Top:Set(DockTop)
                        end
                    end
                end
                drag.OnMove = function(_, x, y) Move(x, y) end
                drag.OnRelease = function(control, x, y)
                    if dockDrag ~= control then return end
                    Move(x, y)
                    local yValue = previewY
                    local finalTop = dock.Top()
                    dockDrag, previewY, previewTop = nil, nil, nil
                    control:Destroy()
                    dock.Top:Set(DockTop)
                    if moved and yValue ~= nil and finalTop ~= initialTop then
                        local config = runtime.GetDockSettings()
                        config.y = yValue
                        local ok = runtime.SetDockSettings(config)
                        if not ok then WARN('[ClaretCinema] Could not save dock position') end
                    elseif not moved and not swiped then
                        dockEvent(self, event)
                        dockEvent(self, {Type = 'ButtonRelease'})
                    end
                end
                drag.OnCancel = function(control)
                    if dockDrag == control then CancelDockDrag() end
                end
                local ok = pcall(PostDragger, self:GetRootFrame(), event.KeyCode, drag)
                if not ok then CancelDockDrag() end
                handled = true
            else
                handled = true
            end
        else
            handled = dockEvent(self, event)
        end
        if event.Type == 'MouseEnter' then
            self:SetAlpha(1, true)
            Tooltip.CreateMouseoverDisplay(self, {text = T(state.opened and 'cinema.drawer_hide' or 'cinema.drawer_show')})
        elseif event.Type == 'MouseExit' or event.Type == 'ButtonPress' then
            if event.Type == 'MouseExit' then self:SetAlpha(0.55, true) end
            Tooltip.DestroyMouseoverDisplay()
        end
        return handled
    end

    director.Listen(function(statusKey)
        if statusKey == 'cinema.camera_unavailable' then
            state.error = statusKey
            state.motion = nil
        else
            state.motion = statusKey
        end
        Report(not state.error, state.error)
        if refreshPage then refreshPage() end
    end)
    runtime.Subscribe(owner, function(kind, ok, message)
        if kind == 'visibility' then
            if not ok then
                CancelDrag()
                CancelDockDrag()
                DismissButtonTooltip()
                if edgeTab.hover then Tooltip.DestroyMouseoverDisplay() end
            end
            owner:SetHidden(not ok)
            return
        end
        if kind == 'pose' then
            state.point = message or director.LastPoint()
            if pane and state.tab == 'move' then buildPage(); return end
        end
        RefreshMode()
        if kind == 'action' then Report(ok, message) end
        if refreshPage then refreshPage() end
    end)
    runtime.SubscribeDock(owner, function()
        CancelDockDrag()
        ApplyDock()
    end)
    localization.Subscribe(owner, function()
        if not pane then return end
        title:SetText(T('cinema.drawer_title'))
        for _, pair in ipairs(tabs) do tabButtons[pair[1]].label:SetText(T(pair[2])) end
        RefreshMode()
        Report(not state.error, state.error)
        if state.opened then buildPage() else state.refreshOnShow = true end
    end)
    local previousDestroy = owner.OnDestroy
    owner.OnDestroy = function(self)
        CancelDrag()
        CancelDockDrag()
        DismissButtonTooltip()
        if edgeTab.hover then Tooltip.DestroyMouseoverDisplay() end
        runtime.Unsubscribe(owner)
        runtime.UnsubscribeDock(owner)
        localization.Unsubscribe(owner)
        director.Listen(nil)
        previousDestroy(self)
    end
    return owner
end
