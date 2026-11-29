function Create(parent, layout, api, options, available, reason, ctrlAvailable, ctrlReason)
    local Group = import('/lua/maui/group.lua').Group
    local UI = import('/lua/ui/uiutil.lua')
    local pixel = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local tokens = api.GetTheme()
    local page = Group(parent)
    page.Depth:Set(function() return parent.Depth() + 1 end)
    local layouter = ReUI.UI.FloorLayouter(layout.scale)
    layouter(page):Fill(parent)
    local Theme = import('/mods/ClaretCore/modules/Theme.lua')
    local row = Group(page)
    row.Depth:Set(function() return page.Depth() + 1 end)
    layouter(row):AtLeftTopIn(page, 0, 0):Width(384):Height(40)
    local labelKey = available and 'claretqol.assist' or 'claretqol.' .. (reason or 'roster')
    local label = UI.CreateText(row, api.Localization.Text(labelKey),
        tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
    label.Depth:Set(function() return row.Depth() + 1 end)
    label:SetColor(available and tokens.Colors.text or tokens.Colors.warning)
    layouter(label):AtLeftTopIn(row, 16, 10)
    local paint
    local sync
    if available then
        paint = Theme.SettingsSwitch(row, layouter, 384, 40, layout.scale / pixel, true)
        sync = function() paint(options.instantAssist:Get()) end
        options.instantAssist.OnChanged:Add(sync)
        row.HandleEvent = function(self, event)
            if event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                local previous = options.instantAssist:Get()
                local saved = pcall(function()
                    options.instantAssist:Set(not previous)
                    options.instantAssist:Save()
                    SavePreferences()
                end)
                if not saved then
                    local restored = pcall(function()
                        options.instantAssist:Set(previous)
                        options.instantAssist:Save()
                        SavePreferences()
                    end)
                    if not restored then WARN('[ClaretQoL] Could not restore Instant Assist setting') end
                    label:SetText(api.Localization.Text('claretqol.save_failed'))
                else
                    label:SetText(api.Localization.Text(labelKey))
                end
                return true
            end
            return false
        end
        local previous = row.OnDestroy
        row.OnDestroy = function(self)
            options.instantAssist.OnChanged:Remove(sync)
            if previous then previous(self) end
        end
        sync()
    end
    local ctrlRow = Group(page)
    ctrlRow.Depth:Set(function() return page.Depth() + 1 end)
    layouter(ctrlRow):AtLeftTopIn(page, 0, 48):Width(384):Height(40)
    local ctrlKey = ctrlAvailable and 'claretqol.ctrl' or 'claretqol.' .. (
        ctrlReason == 'replay' and 'ctrl_replay' or ctrlReason == 'roster' and 'ctrl_roster' or ctrlReason or 'ctrl_roster')
    local ctrlLabel = UI.CreateText(ctrlRow, api.Localization.Text(ctrlKey),
        tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
    ctrlLabel.Depth:Set(function() return ctrlRow.Depth() + 1 end)
    ctrlLabel:SetColor(ctrlAvailable and tokens.Colors.text or tokens.Colors.warning)
    layouter(ctrlLabel):AtLeftTopIn(ctrlRow, 16, 10)
    if ctrlAvailable then
        local ctrlPaint = Theme.SettingsSwitch(ctrlRow, layouter, 384, 40, layout.scale / pixel, true)
        local ctrlSync = function() ctrlPaint(options.ctrlLock:Get()) end
        options.ctrlLock.OnChanged:Add(ctrlSync)
        ctrlRow.HandleEvent = function(self, event)
            if event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                local previous = options.ctrlLock:Get()
                local saved = pcall(function()
                    options.ctrlLock:Set(not previous); options.ctrlLock:Save(); SavePreferences()
                end)
                if not saved then
                    local restored = pcall(function()
                        options.ctrlLock:Set(previous); options.ctrlLock:Save(); SavePreferences()
                    end)
                    if not restored then WARN('[ClaretQoL] Could not restore Ctrl setting') end
                    ctrlLabel:SetText(api.Localization.Text('claretqol.ctrl_save_failed'))
                else
                    ctrlLabel:SetText(api.Localization.Text(ctrlKey))
                end
                return true
            end
            return false
        end
        local previous = ctrlRow.OnDestroy
        ctrlRow.OnDestroy = function(self)
            options.ctrlLock.OnChanged:Remove(ctrlSync)
            if previous then previous(self) end
        end
        ctrlSync()
    end
    local fpsRow = Group(page)
    fpsRow.Depth:Set(function() return page.Depth() + 1 end)
    layouter(fpsRow):AtLeftTopIn(page, 0, 96):Width(384):Height(40)
    local fpsLabel = UI.CreateText(fpsRow, api.Localization.Text('claretqol.fps'),
        tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
    fpsLabel.Depth:Set(function() return fpsRow.Depth() + 1 end)
    fpsLabel:DisableHitTest()
    fpsLabel:SetColor(tokens.Colors.text)
    layouter(fpsLabel):AtLeftTopIn(fpsRow, 16, 10)
    local fpsRate = import('/mods/ClaretQoL/modules/FpsRate.lua')
    local fpsValue = UI.CreateText(fpsRow, '', tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
    fpsValue.Depth:Set(function() return fpsRow.Depth() + 1 end)
    fpsValue:DisableHitTest()
    fpsValue:SetColor(tokens.Colors.text)
    layouter(fpsValue):AtLeftTopIn(fpsRow, 284, 10)
    local fpsClosed = false
    local fpsSync = function()
        if fpsClosed then return end
        local value = options.fpsLimit:Get()
            and tostring(fpsRate.Normalize(options.fpsRate:Get())) .. ' FPS'
            or api.Localization.Text('claretqol.fps_off')
        fpsValue:SetText(value .. '  >')
    end
    local fpsDestroy = fpsRow.OnDestroy
    fpsRow.OnDestroy = function(self)
        fpsClosed = true
        local ok1 = pcall(function() options.fpsLimit.OnChanged:Remove(fpsSync) end)
        local ok2 = pcall(function() options.fpsRate.OnChanged:Remove(fpsSync) end)
        if not ok1 or not ok2 then WARN('[ClaretQoL] Could not remove FPS settings listeners') end
        if fpsDestroy then fpsDestroy(self) end
    end
    options.fpsLimit.OnChanged:Add(fpsSync)
    options.fpsRate.OnChanged:Add(fpsSync)
    fpsRow.HandleEvent = function(self, event)
        if event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
            local previous = options.fpsLimit:Get()
            local previousRate = options.fpsRate:Get()
            local rate = fpsRate.Normalize(previousRate)
            local limitTouched, rateTouched, limitSaved, rateSaved = false, false, false, false
            local saved = pcall(function()
                if not previous then
                    if previousRate ~= 90 then
                        rateTouched = true; options.fpsRate:Set(90)
                        rateSaved = true; options.fpsRate:Save()
                    end
                    limitTouched = true; options.fpsLimit:Set(true)
                    limitSaved = true; options.fpsLimit:Save()
                elseif rate == 144 then
                    limitTouched = true; options.fpsLimit:Set(false)
                    limitSaved = true; options.fpsLimit:Save()
                else
                    rateTouched = true; options.fpsRate:Set(rate == 90 and 120 or 144)
                    rateSaved = true; options.fpsRate:Save()
                end
                SavePreferences()
            end)
            if not saved then
                local function restore(option, value, touched, saveAttempted)
                    if not touched then return true end
                    local setOk = pcall(function() option:Set(value) end)
                    if not setOk then
                        local getOk, current = pcall(function() return option:Get() end)
                        if not getOk or current ~= value then return false end
                    end
                    if saveAttempted then return pcall(function() option:Save() end) end
                    return true
                end
                local ok1, ok2
                if previous then
                    ok1 = restore(options.fpsRate, previousRate, rateTouched, rateSaved)
                    ok2 = restore(options.fpsLimit, previous, limitTouched, limitSaved)
                else
                    ok1 = restore(options.fpsLimit, previous, limitTouched, limitSaved)
                    ok2 = restore(options.fpsRate, previousRate, rateTouched, rateSaved)
                end
                local flushed = true
                if ok1 and ok2 and (limitSaved or rateSaved) then
                    flushed = pcall(SavePreferences)
                end
                if not ok1 or not ok2 or not flushed then WARN('[ClaretQoL] Could not restore FPS setting') end
                fpsLabel:SetText(api.Localization.Text('claretqol.fps_save_failed'))
            else
                fpsLabel:SetText(api.Localization.Text('claretqol.fps'))
            end
            fpsSync()
            return true
        end
        return false
    end
    fpsSync()
    local startupRow = Group(page)
    startupRow.Depth:Set(function() return page.Depth() + 1 end)
    layouter(startupRow):AtLeftTopIn(page, 0, 144):Width(384):Height(40)
    local startupLabel = UI.CreateText(startupRow, api.Localization.Text('claretqol.startup'),
        tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
    startupLabel.Depth:Set(function() return startupRow.Depth() + 1 end)
    startupLabel:SetColor(tokens.Colors.text)
    layouter(startupLabel):AtLeftTopIn(startupRow, 16, 10)
    local startupPaint = Theme.SettingsSwitch(startupRow, layouter, 384, 40, layout.scale / pixel, true)
    local startupSync = function() startupPaint(options.startupFactory:Get()) end
    options.startupFactory.OnChanged:Add(startupSync)
    startupRow.HandleEvent = function(self, event)
        if event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
            local previous = options.startupFactory:Get()
            local saved = pcall(function()
                options.startupFactory:Set(not previous); options.startupFactory:Save(); SavePreferences()
            end)
            if not saved then
                local restored = pcall(function()
                    options.startupFactory:Set(previous); options.startupFactory:Save(); SavePreferences()
                end)
                if not restored then WARN('[ClaretQoL] Could not restore startup setting') end
                startupLabel:SetText(api.Localization.Text('claretqol.startup_save_failed'))
            else
                startupLabel:SetText(api.Localization.Text('claretqol.startup'))
            end
            return true
        end
        return false
    end
    local startupDestroy = startupRow.OnDestroy
    startupRow.OnDestroy = function(self)
        options.startupFactory.OnChanged:Remove(startupSync)
        if startupDestroy then startupDestroy(self) end
    end
    startupSync()
    local mixedRow = Group(page)
    mixedRow.Depth:Set(function() return page.Depth() + 1 end)
    layouter(mixedRow):AtLeftTopIn(page, 0, 192):Width(384):Height(40)
    local mixedLabel = UI.CreateText(mixedRow, api.Localization.Text('claretqol.mixed_test'),
        tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
    mixedLabel.Depth:Set(function() return mixedRow.Depth() + 1 end)
    mixedLabel:SetColor(tokens.Colors.text)
    layouter(mixedLabel):AtLeftTopIn(mixedRow, 16, 10)
    local mixedPaint = Theme.SettingsSwitch(mixedRow, layouter, 384, 40, layout.scale / pixel, true)
    local mixedSync = function() mixedPaint(options.mixedEngineerAssist:Get()) end
    options.mixedEngineerAssist.OnChanged:Add(mixedSync)
    mixedRow.HandleEvent = function(self, event)
        if event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
            local previous = options.mixedEngineerAssist:Get()
            local saved = pcall(function()
                options.mixedEngineerAssist:Set(not previous)
                options.mixedEngineerAssist:Save()
                SavePreferences()
            end)
            if not saved then
                pcall(function()
                    options.mixedEngineerAssist:Set(previous)
                    options.mixedEngineerAssist:Save()
                    SavePreferences()
                end)
            end
            mixedLabel:SetText(api.Localization.Text(saved and 'claretqol.mixed_test' or 'claretqol.mixed_test_failed'))
            return true
        end
        return false
    end
    local mixedDestroy = mixedRow.OnDestroy
    mixedRow.OnDestroy = function(self)
        options.mixedEngineerAssist.OnChanged:Remove(mixedSync)
        if mixedDestroy then mixedDestroy(self) end
    end
    mixedSync()
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local mixedHelp = Group(mixedRow)
    mixedHelp.Depth:Set(function() return mixedRow.Depth() + 3 end)
    layouter(mixedHelp):AtLeftTopIn(mixedRow, 256, 8):Width(24):Height(24)
    local mixedHelpBackground = Bitmap(mixedHelp)
    mixedHelpBackground:DisableHitTest()
    mixedHelpBackground.Depth:Set(function() return mixedHelp.Depth() end)
    mixedHelpBackground:SetSolidColor(tokens.Colors.warningSurface)
    layouter(mixedHelpBackground):AtLeftTopIn(mixedHelp, 0, 0):Width(24):Height(24)
    Theme.Outline(mixedHelpBackground, layouter, 24, 24, tokens.Colors.warningBorder)
    local function Mark(width, y, height, color)
        local mark = Bitmap(mixedHelp)
        mark:DisableHitTest()
        mark.Depth:Set(function() return mixedHelp.Depth() + 1 end)
        mark:SetSolidColor(color)
        layouter(mark):AtLeftTopIn(mixedHelp, (24 - width) / 2, y):Width(width):Height(height)
    end
    Mark(4, 4, 3, tokens.Colors.warning)
    Mark(8, 7, 3, tokens.Colors.warning)
    Mark(12, 10, 3, tokens.Colors.warning)
    Mark(16, 13, 6, tokens.Colors.warning)
    Mark(2, 8, 5, tokens.Colors.warningSurface)
    Mark(2, 15, 2, tokens.Colors.warningSurface)

    local popup
    local lines = {
        {'mixed_help_title', 10, tokens.Colors.warning},
        {'mixed_help_standard', 33, tokens.Colors.warning},
        {'mixed_help_selection', 50, tokens.Colors.warning},
        {'mixed_help_action', 74, tokens.Colors.text},
        {'mixed_help_target', 91, tokens.Colors.text},
    }
    local function closeHelp()
        local card = popup
        popup = nil
        if card then card:Destroy() end
    end
    local function openHelp()
        closeHelp()
        local card = Group(page)
        popup = card
        card:DisableHitTest()
        card.Depth:Set(function() return mixedRow.Depth() + 60 end)
        layouter(card):AtLeftTopIn(page, 16, 66):Width(352):Height(118)
        local background = Bitmap(card)
        background:DisableHitTest()
        background.Depth:Set(function() return card.Depth() + 1 end)
        background:SetSolidColor(tokens.Colors.surface)
        layouter(background):Fill(card)
        Theme.Outline(background, layouter, 352, 118, tokens.Colors.warningBorder)
        for _, line in ipairs(lines) do
            local text = UI.CreateText(card, api.Localization.Text('claretqol.' .. line[1]),
                tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
            text:DisableHitTest()
            text.Depth:Set(function() return card.Depth() + 4 end)
            text:SetColor(line[3])
            layouter(text):AtLeftTopIn(card, 14, line[2])
        end
    end
    mixedHelp.HandleEvent = function(self, event)
        if event.Type == 'MouseEnter' then
            mixedHelpBackground:SetSolidColor(tokens.Colors.hover)
            openHelp()
        elseif event.Type == 'MouseExit' then
            mixedHelpBackground:SetSolidColor(tokens.Colors.warningSurface)
            closeHelp()
        elseif event.Type == 'ButtonPress' or event.Type == 'ButtonRelease' then
            return true
        end
        return false
    end
    local pageHidden = page.OnHide
    page.OnHide = function(self, hidden)
        if hidden then
            mixedHelpBackground:SetSolidColor(tokens.Colors.warningSurface)
            closeHelp()
        end
        if pageHidden then return pageHidden(self, hidden) end
    end
    local function Decorate(control, enabled)
        local background = Bitmap(control)
        background:DisableHitTest()
        background.Depth:Set(function() return control.Depth() end)
        background:SetSolidColor(enabled and tokens.Colors.surface or tokens.Colors.warningSurface)
        layouter(background):AtLeftTopIn(control, 0, 0):Width(384):Height(40)
        Theme.Outline(background, layouter, 384, 40, enabled and tokens.Colors.border or tokens.Colors.warningBorder)
        local oldHandler = control.HandleEvent
        control.HandleEvent = function(self, event)
            if enabled then
                if event.Type == 'MouseEnter' then background:SetSolidColor(tokens.Colors.hover)
                elseif event.Type == 'MouseExit' then background:SetSolidColor(tokens.Colors.surface)
                elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                    background:SetSolidColor(tokens.Colors.pressed)
                elseif event.Type == 'ButtonRelease' then background:SetSolidColor(tokens.Colors.hover) end
            end
            if oldHandler then return oldHandler(self, event) end
            return false
        end
    end
    Decorate(row, available)
    Decorate(ctrlRow, ctrlAvailable)
    Decorate(fpsRow, true)
    Decorate(startupRow, true)
    Decorate(mixedRow, true)
    local function ApplySize()
        layout.setSize(384, 232)
    end
    page.AfterParentShow = ApplySize
    page.OnLanguageChanged = function()
        ApplySize()
        label:SetText(api.Localization.Text(labelKey))
        ctrlLabel:SetText(api.Localization.Text(ctrlKey))
        fpsLabel:SetText(api.Localization.Text('claretqol.fps'))
        fpsSync()
        startupLabel:SetText(api.Localization.Text('claretqol.startup'))
        mixedLabel:SetText(api.Localization.Text('claretqol.mixed_test'))
        if popup then openHelp() end
    end
    return page
end
