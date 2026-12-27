local function CreateText(host, UI, text, size, ratio, color, font)
    local control = UI.CreateText(host, text, size * ratio, font)
    control:SetColor(color)
    control:DisableHitTest()
    control.Depth:Set(function() return host.Depth() + 2 end)
    return control
end

function Create(parent, layout, runtime)
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local UI = import('/lua/ui/uiutil.lua')
    local Theme = import('/mods/ClaretCore/modules/Theme.lua')
    local Slider = import('/mods/ClaretCinema/modules/Slider.lua')
    local pixel = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local T = ReUI.ClaretCore.Localization.Text
    local C, M = Theme.Colors, Theme.Metrics
    local ratio = layout.scale / pixel
    local L = ReUI.UI.FloorLayouter(layout.scale)
    local panelWidth, gap = 344, 8
    local width = panelWidth - 2 * M.panelGap
    local rowHeight, rowStep = M.coreRowHeight, M.coreRowStep
    local headerHeight = rowStep
    local scaleRowHeight = rowHeight + M.panelGap
    local statusTop = headerHeight + 2 * rowStep + scaleRowHeight
    local height = statusTop + M.padding
    local rightEdge = width - M.panelGap
    local root = Bitmap(parent)
    root.Depth:Set(function() return parent.Depth() + 1 end)
    L(root):AtLeftTopIn(parent, 0, 0):Width(panelWidth):Height(height)
    Theme.RoundedPanel(root, L, panelWidth, height, C.canvas, C.border, true)
    root.HandleEvent = function() return true end
    local title = CreateText(root, UI, '', M.heading, ratio, C.text, Theme.Fonts.heading)
    L(title):AtLeftTopIn(root, M.panelGap, 12)

    local function Row(index, h, interactive)
        local row = Bitmap(root)
        row.Depth:Set(function() return root.Depth() + 3 end)
        L(row):AtLeftTopIn(root, M.panelGap, headerHeight + index * rowStep):Width(width):Height(h)
        row:SetSolidColor(C.surface)
        Theme.Outline(row, L, width, h, C.border, 2)
        if not interactive then row:DisableHitTest() end
        return row, CreateText(row, UI, '', M.text, ratio, C.text, Theme.Fonts.body)
    end

    local function Button(row, x, w, click)
        local control = Bitmap(row)
        local h = row == root and headerHeight or rowHeight
        L(control):Width(w):Height(M.coreControlButtonHeight):AtLeftTopIn(row, x, (h - M.coreControlButtonHeight) / 2)
        control.Depth:Set(function() return row.Depth() + (row == root and 3 or 1) end)
        local edge = Theme.Outline(control, L, w, M.coreControlButtonHeight, C.border, 2)
        local label = CreateText(control, UI, '', M.buttonText, ratio, C.text, Theme.Fonts.body)
        L(label):AtCenterIn(control)
        local state = {}
        local function Paint()
            control:SetSolidColor(state.pressed and C.pressed
                or state.selected and (state.hover and C.accent or C.selected)
                or state.hover and C.hover or C.raised)
            edge(state.selected and C.selectedBorder or C.border)
        end
        control.HandleEvent = function(self, event)
            if event.Type == 'WheelRotation' then return false end
            if event.Type == 'MouseEnter' then state.hover = true
            elseif event.Type == 'MouseExit' then state.hover, state.pressed = false, false
            elseif event.Type == 'ButtonRelease' then state.pressed = false
            elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                state.pressed = true
                click()
            end
            Paint()
            return true
        end
        return {label = label, state = state, Paint = Paint}
    end

    local sideRow, sideLabel = Row(0, rowHeight)
    local lockRow, lockLabel = Row(1, rowHeight, true)
    local scaleRow, scaleLabel = Row(2, scaleRowHeight)
    L(sideLabel):AtLeftCenterIn(sideRow, M.panelGap)
    L(lockLabel):AtLeftCenterIn(lockRow, M.panelGap)
    L(scaleLabel):AtLeftTopIn(scaleRow, M.panelGap, 8)
    local paintSwitch = Theme.SettingsSwitch(lockRow, L, width, rowHeight, ratio, true)
    local errorText = CreateText(root, UI, '', M.caption, ratio, C.danger, Theme.Fonts.body)
    L(errorText):AtLeftTopIn(root, M.panelGap, statusTop + 4):Width(width)
    local highlightWidth = 116
    local highlight = Button(root, panelWidth - M.panelGap - highlightWidth, highlightWidth, function()
        errorText:SetText(runtime.HighlightDock() and '' or T('cinema.dock_unavailable'))
    end)
    highlight.Paint()

    local Refresh
    local function Change(key, value)
        local candidate = runtime.GetDockSettings()
        if candidate[key] == value then return end
        candidate[key] = value
        local ok, message = runtime.SetDockSettings(candidate)
        errorText:SetText(ok and '' or T(message or 'cinema.dock_save_failed'))
        Refresh()
    end

    local choiceWidth = 88
    local left = Button(sideRow, rightEdge - 2 * choiceWidth - gap, choiceWidth,
        function() Change('side', 'left') end)
    local right = Button(sideRow, rightEdge - choiceWidth, choiceWidth,
        function() Change('side', 'right') end)
    local scaleSlider = Slider.Create(scaleRow, L, M.panelGap, 24, width - 2 * M.panelGap, 50, 200, 10)
    local scaleValue = CreateText(scaleRow, UI, '', M.buttonText, ratio, C.accentText, Theme.Fonts.heading)
    L(scaleValue):AtTopIn(scaleRow, 8)
    scaleValue.Left:Set(function() return scaleSlider.Right() - scaleValue.Width() end)
    scaleSlider.OnValueChanged = function(self, value)
        scaleValue:SetText(tostring(value) .. '%')
    end
    scaleSlider.OnValueSet = function(self, value)
        Change('scale', value)
    end

    local lockHover, lockPressed = false, false
    lockRow.HandleEvent = function(self, event)
        if event.Type == 'WheelRotation' then return false end
        if event.Type == 'MouseEnter' then lockHover = true
        elseif event.Type == 'MouseExit' then lockHover, lockPressed = false, false
        elseif event.Type == 'ButtonRelease' then lockPressed = false
        elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
            lockPressed = true
            Change('locked', not runtime.GetDockSettings().locked)
        end
        self:SetSolidColor(lockPressed and C.pressed or lockHover and C.hover or C.surface)
        return true
    end

    Refresh = function()
        local current = runtime.GetDockSettings()
        left.state.selected = current.side == 'left'
        right.state.selected = current.side == 'right'
        left.label:SetText((left.state.selected and '● ' or '') .. T('cinema.dock_left'))
        right.label:SetText((right.state.selected and '● ' or '') .. T('cinema.dock_right'))
        left.Paint()
        right.Paint()
        paintSwitch(current.locked)
        scaleSlider:SetValue(current.scale)
    end
    root.OnLanguageChanged = function()
        title:SetText(T('cinema.dock_settings'))
        highlight.label:SetText(T('cinema.dock_highlight'))
        sideLabel:SetText(T('cinema.dock_side'))
        lockLabel:SetText(T('cinema.dock_lock'))
        scaleLabel:SetText(T('cinema.dock_scale'))
        errorText:SetText('')
        Refresh()
    end
    local oldDestroy = root.OnDestroy
    root.OnDestroy = function(self)
        runtime.UnsubscribeDock(self)
        if oldDestroy then oldDestroy(self) end
    end
    runtime.SubscribeDock(root, function(kind)
        if kind ~= 'highlight' then Refresh() end
    end)
    root.OnLanguageChanged()
    return root
end
