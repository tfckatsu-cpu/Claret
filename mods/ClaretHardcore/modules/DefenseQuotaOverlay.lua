local function IsCoordinate(value)
    return type(value) == 'number' and value - value == 0
end

function Create(scope, parent, frame, position, quota, localization)
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local Group = import('/lua/maui/group.lua').Group
    local Dragger = import('/lua/maui/dragger.lua').Dragger
    local UI = import('/lua/ui/uiutil.lua')
    local Theme = import('/mods/ClaretCore/modules/Theme.lua')
    local pixel = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local place = ReUI.UI.FloorLayouter(pixel)
    local panel, header, rows, drag
    local completed, limit

    local function Refresh()
        if not panel then return end
        header:SetText(localization.Text('clarethardcore.quotaTitle'))
        for tier, row in ipairs(rows) do
            row:SetText(string.format(localization.Text('clarethardcore.quotaRow'), tier, completed[tier], limit))
        end
    end

    local function Close()
        if drag then
            local current = drag
            drag = nil
            current:Destroy()
        end
        if panel then
            local current = panel
            panel, header, rows = nil, nil, nil
            if not IsDestroyed(current) then current:Destroy() end
        end
    end

    local function Show()
        if panel then return end
        panel = Group(parent)
        panel:DisableHitTest()
        local width, height = 205, 64
        place(panel):Width(width):Height(height):Over(parent, 80)
        local function Position(left, top)
            panel.Left:Set(math.floor(math.max(frame.Left(), math.min(left, frame.Right() - panel.Width()))))
            panel.Top:Set(math.floor(math.max(frame.Top(), math.min(top, frame.Bottom() - panel.Height()))))
        end
        local saved = position:Get()
        if type(saved) == 'table' and IsCoordinate(saved.x) and IsCoordinate(saved.y) then
            Position(frame.Left() + saved.x * pixel, frame.Top() + saved.y * pixel)
        else
            Position(frame.Right() - (width + 22) * pixel, frame.Top() + 180 * pixel)
        end
        local grip = Bitmap(panel)
        grip:SetSolidColor(Theme.Colors.transparent)
        place(grip):AtLeftTopIn(panel, 0, 0):Width(width):Height(22):Over(panel, 1)
        grip:EnableHitTest()
        local function Label(y, font, color)
            local text = UI.CreateText(panel, '', Theme.Metrics.secondaryText, font)
            text:SetColor(color)
            text:SetDropShadow(true)
            place(text):AtLeftTopIn(panel, 4, y):Over(panel, 2):DisableHitTest()
            return text
        end
        header = Label(1, Theme.Fonts.heading, Theme.Colors.hudValue)
        rows = {
            Label(23, Theme.Fonts.body, Theme.Colors.hudValue),
            Label(43, Theme.Fonts.body, Theme.Colors.hudValue),
        }

        grip.HandleEvent = function(_, event)
            if event.Type ~= 'ButtonPress' or not (event.Modifiers and event.Modifiers.Left)
                or not IsCoordinate(event.MouseX) or not IsCoordinate(event.MouseY) or drag then return false end
            local x, y = event.MouseX, event.MouseY
            local left, top = panel.Left(), panel.Top()
            drag = Dragger()
            function drag:OnMove(newX, newY)
                if drag == self and IsCoordinate(newX) and IsCoordinate(newY) then
                    Position(left + newX - x, top + newY - y)
                end
            end
            function drag:OnRelease(newX, newY)
                if drag ~= self then return end
                self:OnMove(newX, newY)
                drag = nil
                self:Destroy()
                if panel.Left() ~= left or panel.Top() ~= top then
                    position:Set({ x = (panel.Left() - frame.Left()) / pixel, y = (panel.Top() - frame.Top()) / pixel })
                    position:Save()
                    SavePreferences()
                end
            end
            function drag:OnCancel()
                if drag ~= self then return end
                drag = nil
                self:Destroy()
                Position(left, top)
            end
            PostDragger(frame, event.KeyCode, drag)
            return true
        end
        Refresh()
    end

    quota.Listen(function(built, maximum)
        completed, limit = built, maximum
        Refresh()
    end)
    localization.Subscribe(scope, Refresh)
    scope:Defer(function()
        localization.Unsubscribe(scope)
        Close()
    end)
    return function(visible)
        if visible then Show() else Close() end
        LOG('[ClaretHardcore][quota] enabled=' .. tostring(visible))
    end
end
