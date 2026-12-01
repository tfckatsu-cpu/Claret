local texture = '/mods/ClaretCinema/textures/ui/'

-- The same track, artwork and thumb-center input for both Cinema windows.
function Create(parent, L, x, y, width, minimum, maximum, step)
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local IntegerSlider = import('/lua/maui/slider.lua').IntegerSlider
    local C = import('/mods/ClaretCore/modules/Theme.lua').Colors
    local slider = IntegerSlider(parent, false, minimum, maximum, 1, texture .. 'thumb.png',
        texture .. 'thumb-over.png', texture .. 'thumb-down.png')
    local background, thumb = slider._background, slider._thumb
    L(slider):AtLeftTopIn(parent, x, y):Width(width):Height(28)
    slider.Depth:Set(function() return parent.Depth() + 1 end)
    background.Width:Set(slider.Width)
    background.Height:Set(slider.Height)
    background.Depth:Set(function() return slider.Depth() + 1 end)
    background:SetSolidColor(C.transparent)
    L(thumb):Width(16):Height(24)
    thumb.Depth:Set(function() return background.Depth() + 3 end)

    local function Strip(owner, color)
        local bitmap = Bitmap(owner)
        bitmap:SetSolidColor(color)
        bitmap:DisableHitTest()
        bitmap.Depth:Set(function() return owner.Depth() + 1 end)
        return bitmap
    end
    local track = Strip(background, C.border)
    L(track):AtLeftTopIn(background, 8, 12):Width(width - 16):Height(4)
    local fill = Strip(track, C.selectedBorder)
    L(fill):AtLeftTopIn(track, 0, 0):Height(4)
    fill.Width:Set(function() return math.max(0, thumb.Left() + thumb.Width() / 2 - track.Left()) end)

    local calculate = slider.CalculateValueFromMouse
    local thumbEvent = thumb.HandleEvent
    local pressX, pressValue
    thumb.HandleEvent = function(self, event)
        if event.Type == 'ButtonPress' then
            pressX, pressValue = event.MouseX, slider:GetValue()
        end
        return thumbEvent(self, event)
    end
    local endChange = slider.OnEndChange
    slider.OnEndChange = function(self)
        pressX, pressValue = nil, nil
        if endChange then endChange(self) end
    end
    slider.CalculateValueFromMouse = function(self, mouseX, mouseY)
        local raw
        if pressX then
            local travel = self.Width() - thumb.Width()
            if travel <= 0 then return pressValue end
            local delta = (mouseX - pressX) * (maximum - minimum) / travel
            raw = pressValue + delta
            -- A grab alone must not round an existing off-grid profile value.
            if raw > minimum and raw < maximum and math.abs(delta) < step / 2 then return pressValue end
        else
            raw = calculate(self, mouseX - thumb.Width() / 2, mouseY)
        end
        return math.max(minimum, math.min(maximum, minimum + math.floor((raw - minimum) / step + 0.5) * step))
    end
    return slider
end
