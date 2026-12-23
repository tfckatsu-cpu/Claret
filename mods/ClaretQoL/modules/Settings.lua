local controlsWidth = 384
local generalSize = { width = controlsWidth + 40, height = 300, top = 68 }

local function PopulateGeneral(page, layout, api, options, available, reason, ctrlAvailable, ctrlReason)
    local Group = import('/lua/maui/group.lua').Group
    local UI = import('/lua/ui/uiutil.lua')
    local pixel = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local tokens = api.GetTheme()
    local layouter = ReUI.UI.FloorLayouter(layout.scale)
    local Theme = import('/mods/ClaretCore/modules/Theme.lua')
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local row = Group(page)
    row.Depth:Set(function() return page.Depth() + 1 end)
    layouter(row):AtLeftTopIn(page, 0, 0):Width(generalSize.width):Height(40)
    local labelKey = available and 'claretqol.assist' or 'claretqol.' .. (reason or 'roster')
    local label = UI.CreateText(row, api.Localization.Text(labelKey),
        tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
    label.Depth:Set(function() return row.Depth() + 1 end)
    label:SetColor(available and tokens.Colors.text or tokens.Colors.warning)
    layouter(label):AtLeftTopIn(row, 16, 10)
    local paint
    local sync
    if available then
        paint = Theme.SettingsSwitch(row, layouter, controlsWidth, 40, layout.scale / pixel, true)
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
    layouter(ctrlRow):AtLeftTopIn(page, 0, 48):Width(generalSize.width):Height(40)
    local ctrlKey = ctrlAvailable and 'claretqol.ctrl' or 'claretqol.' .. (
        ctrlReason == 'replay' and 'ctrl_replay' or ctrlReason == 'roster' and 'ctrl_roster' or ctrlReason or 'ctrl_roster')
    local ctrlLabel = UI.CreateText(ctrlRow, api.Localization.Text(ctrlKey),
        tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
    ctrlLabel.Depth:Set(function() return ctrlRow.Depth() + 1 end)
    ctrlLabel:SetColor(ctrlAvailable and tokens.Colors.text or tokens.Colors.warning)
    layouter(ctrlLabel):AtLeftTopIn(ctrlRow, 16, 10)
    if ctrlAvailable then
        local ctrlPaint = Theme.SettingsSwitch(ctrlRow, layouter, controlsWidth, 40, layout.scale / pixel, true)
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
    layouter(fpsRow):AtLeftTopIn(page, 0, 96):Width(generalSize.width):Height(40)
    local fpsLabel = UI.CreateText(fpsRow, api.Localization.Text('claretqol.fps'),
        tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
    fpsLabel.Depth:Set(function() return fpsRow.Depth() + 1 end)
    fpsLabel:DisableHitTest()
    fpsLabel:SetColor(tokens.Colors.text)
    layouter(fpsLabel):AtLeftTopIn(fpsRow, 16, 10)
    local fpsRate = import('/mods/ClaretQoL/modules/FpsRate.lua')
    local fpsChoices = {}
    local fpsClosed = false
    local fpsSync = function()
        if fpsClosed then return end
        local value = options.fpsLimit:Get() and fpsRate.Normalize(options.fpsRate:Get()) or 0
        for _, choice in ipairs(fpsChoices) do
            choice.label:SetText(choice.value == 0 and api.Localization.Text('claretqol.fps_off') or tostring(choice.value))
            choice.background:SetSolidColor(choice.value == value and tokens.Colors.selected or tokens.Colors.surface)
            choice.outline(choice.value == value and tokens.Colors.selectedBorder or tokens.Colors.border)
        end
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
    local function selectFps(target)
            local previous = options.fpsLimit:Get()
            local previousRate = options.fpsRate:Get()
            if (target == 0 and not previous) or (previous and target == fpsRate.Normalize(previousRate)) then return end
            local limitTouched, rateTouched, limitSaved, rateSaved = false, false, false, false
            local saved, saveError = pcall(function()
                if target == 0 then
                    limitTouched = true; options.fpsLimit:Set(false)
                    limitSaved = true; options.fpsLimit:Save()
                else
                    if previousRate ~= target then
                        rateTouched = true; options.fpsRate:Set(target)
                        rateSaved = true; options.fpsRate:Save()
                    end
                    if not previous then
                        limitTouched = true; options.fpsLimit:Set(true)
                        limitSaved = true; options.fpsLimit:Save()
                    end
                end
                SavePreferences()
            end)
            if not saved then
                WARN('[ClaretQoL] Could not save FPS setting: ' .. tostring(saveError))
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
    end
    local function addFpsChoice(index, value)
        local button = Group(fpsRow)
        button.Depth:Set(function() return fpsRow.Depth() + 2 end)
        layouter(button):AtLeftTopIn(fpsRow, 180 + (index - 1) * 47, 6):Width(43):Height(28)
        local background = Bitmap(button)
        background:DisableHitTest()
        background.Depth:Set(function() return button.Depth() end)
        layouter(background):AtLeftTopIn(button, 0, 0):Width(43):Height(28)
        local outline = Theme.Outline(background, layouter, 43, 28, tokens.Colors.border)
        local text = UI.CreateText(button, '', tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
        text.Depth:Set(function() return button.Depth() + 1 end)
        text:DisableHitTest()
        text:SetColor(tokens.Colors.text)
        layouter(text):AtCenterIn(button)
        table.insert(fpsChoices, {value=value, background=background, label=text, outline=outline})
        button.HandleEvent = function(self, event)
            if event.Type == 'MouseEnter' then background:SetSolidColor(tokens.Colors.hover)
            elseif event.Type == 'MouseExit' or event.Type == 'ButtonRelease' then fpsSync()
            elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                selectFps(value)
                background:SetSolidColor(tokens.Colors.pressed)
                return true
            end
            return false
        end
    end
    for index, value in ipairs({0, 90, 120, 144}) do
        addFpsChoice(index, value)
    end
    fpsSync()
    local startupRow = Group(page)
    startupRow.Depth:Set(function() return page.Depth() + 1 end)
    layouter(startupRow):AtLeftTopIn(page, 0, 144):Width(generalSize.width):Height(40)
    local startupLabel = UI.CreateText(startupRow, api.Localization.Text('claretqol.startup'),
        tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
    startupLabel.Depth:Set(function() return startupRow.Depth() + 1 end)
    startupLabel:SetColor(tokens.Colors.text)
    layouter(startupLabel):AtLeftTopIn(startupRow, 16, 10)
    local startupPaint = Theme.SettingsSwitch(startupRow, layouter, controlsWidth, 40, layout.scale / pixel, true)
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
    layouter(mixedRow):AtLeftTopIn(page, 0, 192):Width(generalSize.width):Height(40)
    local mixedLabel = UI.CreateText(mixedRow, api.Localization.Text('claretqol.mixed_test'),
        tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
    mixedLabel.Depth:Set(function() return mixedRow.Depth() + 1 end)
    mixedLabel:SetColor(tokens.Colors.text)
    layouter(mixedLabel):AtLeftTopIn(mixedRow, 16, 10)
    local mixedPaint = Theme.SettingsSwitch(mixedRow, layouter, controlsWidth, 40, layout.scale / pixel, true)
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
    local helps = {}
    local infoBadge, warningBadge = rawget(Theme, 'InfoBadge'), rawget(Theme, 'HelpBadge')
    local function addHelp(factory, owner, y, key)
        if not factory then return end
        local name = 'claretqol.' .. key
        local help = factory(owner, layouter, layout.scale / pixel, {
            x=controlsWidth, y=8, popupX=8, popupY=math.min(y + 44, 88) - y,
            popupWidth=368, popupBottom=generalSize.height - generalSize.top - y,
            text=function() return api.Localization.Text(name), api.Localization.Text(name .. '_help') end,
        })
        table.insert(helps, help)
    end
    addHelp(infoBadge, row, 0, 'assist')
    addHelp(infoBadge, ctrlRow, 48, 'ctrl')
    addHelp(infoBadge, fpsRow, 96, 'fps')
    addHelp(infoBadge, startupRow, 144, 'startup')
    addHelp(warningBadge, mixedRow, 192, 'mixed_test')
    local mixedFallback
    if not warningBadge then
        layouter(mixedLabel):AtLeftTopIn(mixedRow, 16, 2)
        mixedFallback = UI.CreateText(mixedRow, api.Localization.Text('claretqol.mixed_help_hotbuild'),
            tokens.Metrics.secondaryText * layout.scale / pixel, tokens.Fonts.body)
        mixedFallback:DisableHitTest()
        mixedFallback.Depth:Set(function() return mixedRow.Depth() + 1 end)
        mixedFallback:SetColor(tokens.Colors.warning)
        layouter(mixedFallback):AtLeftTopIn(mixedRow, 16, 20)
    end
    page.CloseHelp = function()
        for _, help in ipairs(helps) do help.Close() end
    end
    local pageHidden = page.OnHide
    page.OnHide = function(self, hidden)
        if hidden then page.CloseHelp() end
        if pageHidden then return pageHidden(self, hidden) end
    end
    local function Decorate(control, enabled)
        local background = Bitmap(control)
        background:DisableHitTest()
        background.Depth:Set(function() return control.Depth() end)
        background:SetSolidColor(enabled and tokens.Colors.surface or tokens.Colors.warningSurface)
        layouter(background):AtLeftTopIn(control, 0, 0):Width(generalSize.width):Height(40)
        Theme.Outline(background, layouter, generalSize.width, 40, enabled and tokens.Colors.border or tokens.Colors.warningBorder)
        local oldHandler = control.HandleEvent
        control.HandleEvent = function(self, event)
            if (event.Type == 'ButtonPress' or event.Type == 'ButtonRelease')
                and type(event.MouseX) == 'number'
                and event.MouseX >= self.Left() + layouter:ScaleNumber(controlsWidth) then
                if enabled and event.Type == 'ButtonRelease' then background:SetSolidColor(tokens.Colors.surface) end
                return true
            end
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
    page.OnLanguageChanged = function()
        label:SetText(api.Localization.Text(labelKey))
        ctrlLabel:SetText(api.Localization.Text(ctrlKey))
        fpsLabel:SetText(api.Localization.Text('claretqol.fps'))
        fpsSync()
        startupLabel:SetText(api.Localization.Text('claretqol.startup'))
        mixedLabel:SetText(api.Localization.Text('claretqol.mixed_test'))
        if mixedFallback then mixedFallback:SetText(api.Localization.Text('claretqol.mixed_help_hotbuild')) end
        for _, help in ipairs(helps) do help.Refresh() end
    end
end

function Create(parent, layout, api, options, available, reason, ctrlAvailable, ctrlReason)
    local Group = import('/lua/maui/group.lua').Group
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local UI = import('/lua/ui/uiutil.lua')
    local Theme = import('/mods/ClaretCore/modules/Theme.lua')
    local pixel = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local tokens = api.GetTheme()
    local layouter = ReUI.UI.FloorLayouter(layout.scale)
    local detailSizes = {
        general = generalSize,
        smart_selection = { width = controlsWidth, height = 920, top = 36 },
    }
    local pages = {'general', 'smart_selection'}
    -- Check the running UI's menu capability, not its installation or HUD switch.
    local loaded, hosted = pcall(function() return rawget(ReUI.ClaretUI, 'MarkerScalePageV1') end)
    local lockScale
    if not loaded or not hosted then
        local ok, lock = pcall(function() return rawget(ReUI.ClaretHotbuild, 'SelectionLockScaleV1') end)
        if ok then lockScale = lock end
        table.insert(pages, 'marker_scale')
        detailSizes.marker_scale = { width = controlsWidth, height = lockScale and 188 or 124, top = 36 }
    end
    local listHeight = table.getn(pages) * 48 - 8
    local root = Group(parent)
    root:DisableHitTest()
    root.Depth:Set(function() return parent.Depth() + 1 end)
    layouter(root):Fill(parent)
    local list = Group(root)
    list:DisableHitTest()
    list.Depth:Set(function() return root.Depth() + 1 end)
    layouter(list):AtLeftTopIn(root, 0, 0):Width(224):Height(listHeight)

    local active
    local rows = {}
    local function ApplySize()
        if not active then
            layout.setSize(224, listHeight)
        else
            local height = active.size.height
            layout.setSize(240 + active.size.width, math.max(listHeight, height),
                { split = 232, left = listHeight, right = height })
        end
    end
    local function PaintRows()
        for _, nav in ipairs(rows) do
            local selected = active and active.id == nav.id
            local fill = nav.pressed and tokens.Colors.pressed or nav.hover and tokens.Colors.hover
                or selected and tokens.Colors.selected or tokens.Colors.canvas
            for _, part in ipairs(nav.fills) do part:SetSolidColor(fill) end
            nav.outline(selected and tokens.Colors.selectedBorder or tokens.Colors.border)
        end
    end
    local function DisposeDetail()
        local previous = active
        active = nil
        if previous then previous.detail:Destroy() end
    end
    local function MountDetail(id)
        local size = detailSizes[id]
        local detail = Group(root)
        active = {id = id, detail = detail, size = size}
        detail:DisableHitTest()
        detail.Depth:Set(function() return root.Depth() + 1 end)
        layouter(detail):AtLeftTopIn(root, 240, 0):Width(size.width):Height(size.height)
        local title = UI.CreateText(detail, api.Localization.Text('claretqol.' .. id),
            tokens.Metrics.heading * layout.scale / pixel, tokens.Fonts.heading)
        title:DisableHitTest()
        title.Depth:Set(function() return detail.Depth() + 2 end)
        title:SetColor(tokens.Colors.text)
        layouter(title):AtLeftTopIn(detail, 0, 0)
        active.title = title
        local content
        if id == 'general' then
            content = Group(detail)
            content.Depth:Set(function() return detail.Depth() + 1 end)
            layouter(content):AtLeftTopIn(detail, 0, size.top):Width(size.width):Height(size.height - size.top)
            PopulateGeneral(content, layout, api, options, available, reason, ctrlAvailable, ctrlReason)
        elseif id == 'marker_scale' then
            content = import('/mods/ClaretQoL/modules/MarkerScaleSettings.lua').Create(
                detail, layout, api, options.selectionAssistStarScale, lockScale)
            layouter(content):AtLeftTopIn(detail, 0, size.top):Width(size.width):Height(size.height - size.top)
        else
            content = import('/mods/ClaretQoL/modules/SmartSelectionSettings.lua').Create(detail, layout, api, options)
            layouter(content):AtLeftTopIn(detail, 0, size.top):Width(size.width):Height(size.height - size.top)
        end
        active.content = content
    end
    local function Navigate(id)
        local opening = not active or active.id ~= id
        -- MAUI can leave descendants of a hidden detail visible. Own exactly one detail.
        DisposeDetail()
        if opening then
            local ok, err = pcall(MountDetail, id)
            if not ok then
                DisposeDetail()
                WARN('[ClaretQoL] Could not open settings page: ' .. tostring(err))
            end
        end
        ApplySize()
    end
    for index, id in ipairs(pages) do
        local navId = id
        local control = Group(list)
        control.Depth:Set(function() return list.Depth() + 1 end)
        layouter(control):AtLeftTopIn(list, 0, (index - 1) * 48):Width(224):Height(40)
        local function Part(x, y, width, height)
            local part = Bitmap(control)
            part:DisableHitTest()
            part.Depth:Set(function() return control.Depth() + 1 end)
            layouter(part):AtLeftTopIn(control, x, y):Width(width):Height(height)
            return part
        end
        local name = UI.CreateText(control, api.Localization.Text('claretqol.' .. navId),
            tokens.Metrics.launcherText * layout.scale / pixel, tokens.Fonts.body)
        name:DisableHitTest()
        name.Depth:Set(function() return control.Depth() + 2 end)
        name:SetColor(tokens.Colors.text)
        layouter(name):AtCenterIn(control)
        local nav = {
            id = navId, name = name,
            fills = {Part(2, 0, 220, 40), Part(0, 2, 224, 36)},
            outline = Theme.Outline(control, layouter, 224, 40, tokens.Colors.border, 2),
        }
        control.HandleEvent = function(self, event)
            if event.Type == 'MouseEnter' then nav.hover = true
            elseif event.Type == 'MouseExit' then nav.hover, nav.pressed = false, false
            elseif event.Type == 'ButtonRelease' then nav.pressed = false
            elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                nav.pressed = true
                Navigate(navId)
            end
            PaintRows()
            return true
        end
        table.insert(rows, nav)
    end
    PaintRows()
    root.AfterParentShow = ApplySize
    root.BeforeParentHide = function()
        if active and active.content then active.content.CloseHelp() end
    end
    root.OnLanguageChanged = function()
        ApplySize()
        for _, nav in ipairs(rows) do
            nav.name:SetText(api.Localization.Text('claretqol.' .. nav.id))
        end
        if active then
            active.title:SetText(api.Localization.Text('claretqol.' .. active.id))
            active.content.OnLanguageChanged()
        end
    end
    return root
end
