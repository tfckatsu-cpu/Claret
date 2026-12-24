-- Fallback for players without the Claret UI marker size page.
local sliderAssets = '/mods/ClaretQoL/textures/slider-thumb'
local Scale = import('/mods/ClaretQoL/modules/AssistStarScale.lua')
local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local Group = import('/lua/maui/group.lua').Group
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local IntegerSlider = import('/lua/maui/slider.lua').IntegerSlider
local UI = import('/lua/ui/uiutil.lua')
local Helpers = import('/lua/maui/layouthelpers.lua')

function Create(parent, layout, api, stars, lock)
    local tokens = api.GetTheme()
    local C = tokens.Colors
    local L = ReUI.UI.FloorLayouter(layout.scale)
    local fontSize = tokens.Metrics.secondaryText * layout.scale / Helpers.GetPixelScaleFactor()
    local root = Group(parent)
    root:DisableHitTest()
    root.Depth:Set(function() return parent.Depth() + 1 end)
    local closed, failed, cancel
    local labels = {}
    local function Text(owner, x, y, color)
        local text = UI.CreateText(owner, '', fontSize, tokens.Fonts.body)
        text:DisableHitTest()
        text.Depth:Set(function() return owner.Depth() + 2 end)
        text:SetColor(color)
        L(text):AtLeftTopIn(owner, x, y)
        return text
    end
    local warning = Text(root, 0, lock and 128 or 64, C.warning)
    root.OnLanguageChanged = function()
        for key, label in pairs(labels) do label:SetText(api.Localization.Text('claretqol.' .. key)) end
        warning:SetText(failed and api.Localization.Text('claretqol.builder_save_failed') or '')
    end
    local function Add(y, key, option)
        local row = Group(root)
        row.Depth:Set(function() return root.Depth() + 1 end)
        L(row):AtLeftTopIn(root, 0, y):Width(384):Height(60)
        local bg = Bitmap(row)
        bg:DisableHitTest()
        bg:SetSolidColor(C.surface)
        bg.Depth:Set(function() return row.Depth() end)
        L(bg):Fill(row)
        Theme.Outline(bg, L, 384, 60, C.border)
        labels[key] = Text(row, 16, 6, C.text)
        local value = Text(row, 0, 6, C.accentText)
        local slider = IntegerSlider(row, false, 50, 200, 5,
            sliderAssets .. '.png', sliderAssets .. '-over.png', sliderAssets .. '-down.png')
        L(slider):AtLeftTopIn(row, 16, 24):Width(352):Height(28)
        slider.Depth:Set(function() return row.Depth() + 1 end)
        value.Left:Set(function() return slider.Right() - value.Width() end)
        local hit, thumb = slider._background, slider._thumb
        hit.Width:Set(slider.Width)
        hit.Height:Set(slider.Height)
        hit.Depth:Set(function() return slider.Depth() + 1 end)
        hit:SetSolidColor(C.transparent)
        L(thumb):Width(16):Height(24)
        thumb.Depth:Set(function() return hit.Depth() + 3 end)
        local track = Bitmap(hit)
        track:DisableHitTest()
        track:SetSolidColor(C.border)
        track.Depth:Set(function() return hit.Depth() + 1 end)
        L(track):AtLeftTopIn(hit, 8, 12):Width(336):Height(4)
        local fill = Bitmap(track)
        fill:DisableHitTest()
        fill:SetSolidColor(C.selectedBorder)
        fill.Depth:Set(function() return track.Depth() + 1 end)
        L(fill):AtLeftTopIn(track, 0, 0):Height(4)
        fill.Width:Set(function() return math.max(0, thumb.Left() + thumb.Width() / 2 - track.Left()) end)

        local pressX, pressValue, canceled
        local calculate = slider.CalculateValueFromMouse
        slider.CalculateValueFromMouse = function(self, x, y)
            if canceled or closed then return Scale.Read(option:Get()) end
            local n
            if pressX then
                local travel = self.Width() - thumb.Width()
                if travel <= 0 then return pressValue end
                n = pressValue + (x - pressX) * 150 / travel
            else
                n = calculate(self, x - thumb.Width() / 2, y)
            end
            return Scale.Read(math.max(50, math.min(200, n)))
        end
        local function Cancel()
            canceled, cancel = true, nil
            if option == stars then Scale.SetPreview(nil) else option:Restore() end
            if not closed then slider:SetValue(Scale.Read(option:Get())) end
        end
        local thumbEvent, hitEvent = thumb.HandleEvent, hit.HandleEvent
        thumb.HandleEvent = function(self, event)
            if closed or (event.Modifiers and event.Modifiers.Right) then return true end
            if event.Type == 'ButtonPress' then
                pressX, pressValue, canceled = event.MouseX, slider:GetValue(), false
                cancel = Cancel
            end
            return thumbEvent(self, event)
        end
        hit.HandleEvent = function(self, event)
            if closed or (event.Modifiers and event.Modifiers.Right) then return true end
            return hitEvent(self, event)
        end
        slider.OnValueChanged = function(_, n)
            if closed then return end
            value:SetText(tostring(n) .. '%')
            if pressX and not canceled then
                if option == stars then Scale.SetPreview(n) else option:Set(n) end
            end
        end
        slider.OnValueSet = function(_, n)
            if closed or canceled then return end
            cancel = nil
            if option == stars then Scale.SetPreview(nil) end
            local previous = pressValue or option:Get()
            pressX, pressValue = nil, nil
            local ok, err = pcall(function()
                option:Set(n)
                option:Save()
                SavePreferences()
            end)
            failed = not ok
            if not ok then
                WARN('[ClaretQoL] Could not save marker size: ' .. tostring(err))
                local restored = pcall(function()
                    option:Set(previous)
                    option:Save()
                    SavePreferences()
                end)
                if not restored then WARN('[ClaretQoL] Could not restore marker size') end
                slider:SetValue(Scale.Read(option:Get()))
            end
            root.OnLanguageChanged()
        end
        local endChange = slider.OnEndChange
        slider.OnEndChange = function(self)
            if cancel == Cancel then Cancel() end
            pressX, pressValue, canceled = nil, nil, nil
            if endChange then endChange(self) end
        end
        slider:SetValue(Scale.Read(option:Get()))
    end
    Add(0, 'selection_assist_star_scale', stars)
    if lock then Add(64, 'selection_lock_scale', lock) end
    root.OnLanguageChanged()
    root.CloseHelp = function()
        if cancel then cancel() end
    end
    local previousDestroy = root.OnDestroy
    root.OnDestroy = function(self)
        closed = true
        root.CloseHelp()
        if previousDestroy then previousDestroy(self) end
    end
    return root
end
