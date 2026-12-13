local choices = {'none', 'shift', 'shift_ctrl', 'shift_alt', 'shift_ctrl_alt'}
local sliderAssets = '/mods/ClaretQoL/textures/slider-thumb'

function Create(parent, layout, api, options)
    local Group = import('/lua/maui/group.lua').Group
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local IntegerSlider = import('/lua/maui/slider.lua').IntegerSlider
    local UI = import('/lua/ui/uiutil.lua')
    local pixel = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local Theme = import('/mods/ClaretCore/modules/Theme.lua')
    local box = import('/mods/ClaretQoL/modules/SelectionBox.lua')
    local priority = options.selectionBoxLandFirst
    local modifiers = import('/mods/ClaretQoL/modules/SelectionModifiers.lua')
    local scale = import('/mods/ClaretQoL/modules/AssistStarScale.lua')
    local starScale = scale.Read
    local tokens = api.GetTheme()
    local layouter = ReUI.UI.FloorLayouter(layout.scale)
    local root = Group(parent)
    root:DisableHitTest()
    root.Depth:Set(function() return parent.Depth() + 1 end)
    local closed, failed = false, false
    local labels, switches, actions, buttons = {}, {}, {}, {}
    local active = 1
    local function localized(key)
        return api.Localization.Text('claretqol.' .. key)
    end
    local function text(owner, key, x, y, color)
        local control = UI.CreateText(owner, '', tokens.Metrics.secondaryText * layout.scale / pixel, tokens.Fonts.body)
        control:DisableHitTest()
        control.Depth:Set(function() return owner.Depth() + 2 end)
        control:SetColor(color or tokens.Colors.text)
        layouter(control):AtLeftTopIn(owner, x, y)
        if key then table.insert(labels, {control=control, key=key}) end
        return control
    end
    local function card(y, inset, height)
        local width = 384 - inset
        height = height or 40
        local group = Group(root)
        group.Depth:Set(function() return root.Depth() + 1 end)
        layouter(group):AtLeftTopIn(root, inset, y):Width(width):Height(height)
        local background = Bitmap(group)
        background:DisableHitTest()
        background.Depth:Set(function() return group.Depth() end)
        layouter(background):Fill(group)
        local outline = Theme.Outline(background, layouter, width, height, tokens.Colors.border)
        return group, background, outline
    end
    local function switchRow(y, key, option, parentOption, inverted, ancestor)
        local inset = ancestor and 32 or parentOption and 16 or 0
        local group, background = card(y, inset)
        local label = text(group, key, 16, 11)
        local paint = Theme.SettingsSwitch(group, layouter, 384 - inset, 40, layout.scale / pixel, true)
        table.insert(switches, {group=group, background=background, label=label, option=option,
            parentOption=parentOption, ancestor=ancestor, paint=paint, inverted=inverted})
        return group
    end
    switchRow(0, 'selection_skip_assist', options.selectionSkipAssist)
    switchRow(44, 'selection_exempt_factories', options.selectionFilterAssistFactories, options.selectionSkipAssist, true)
    switchRow(88, 'selection_exempt_engineers', options.selectionSkipAssistEngineers, options.selectionSkipAssist, true)
    switchRow(132, 'selection_assist_stars', options.selectionAssistStars, options.selectionSkipAssist)
    local scaleRow, scaleBackground = card(176, 32, 60)
    switchRow(240, 'selection_assist_targets', options.selectionAssistTargets,
        options.selectionAssistStars, false, options.selectionSkipAssist)
    switchRow(284, 'selection_assist_helpers', options.selectionAssistHelpers,
        options.selectionAssistStars, false, options.selectionSkipAssist)
    switchRow(328, 'selection_assist_links', options.selectionAssistLinks,
        options.selectionAssistStars, false, options.selectionSkipAssist)
    local alwaysLinksRow = switchRow(372, 'selection_assist_links_always', options.selectionAssistLinksAlways,
        options.selectionAssistStars, false, options.selectionSkipAssist)
    local performanceWarning
    local warningBadge = rawget(Theme, 'HelpBadge')
    if warningBadge then
        performanceWarning = warningBadge(alwaysLinksRow, layouter, layout.scale / pixel, {
            x=224, y=8, popupX=0, popupY=44, popupWidth=352,
            text=function() return localized('selection_assist_performance'), localized('selection_assist_links_always_help') end,
        })
    end
    local economyRow = switchRow(416, 'selection_assist_economy', options.selectionAssistEconomy,
        options.selectionAssistStars, false, options.selectionSkipAssist)
    local economyInfo
    local makeHelp = rawget(Theme, 'InfoBadge')
    if makeHelp then
        economyInfo = makeHelp(economyRow, layouter, layout.scale / pixel, {
            x=224, y=8, popupX=0, popupY=44, popupWidth=352,
            text=function() return localized('selection_assist_economy'), localized('selection_assist_economy_help') end,
        })
    end
    switchRow(460, 'selection_assist_hide_far', options.selectionAssistHideFar,
        options.selectionAssistStars, false, options.selectionSkipAssist)
    local scaleLabel = text(scaleRow, 'selection_assist_star_scale', 16, 6)
    local scaleValue = text(scaleRow, nil, 0, 6)
    local slider = IntegerSlider(scaleRow, false, 50, 200, 5,
        sliderAssets .. '.png', sliderAssets .. '-over.png', sliderAssets .. '-down.png')
    local sliderWidth = 320
    layouter(slider):AtLeftTopIn(scaleRow, 16, 24):Width(sliderWidth):Height(28)
    slider.Depth:Set(function() return scaleRow.Depth() + 1 end)
    scaleValue.Left:Set(function() return slider.Right() - scaleValue.Width() end)
    local hit, thumb = slider._background, slider._thumb
    hit.Width:Set(slider.Width)
    hit.Height:Set(slider.Height)
    hit.Depth:Set(function() return slider.Depth() + 1 end)
    hit:SetSolidColor(tokens.Colors.transparent)
    layouter(thumb):Width(16):Height(24)
    thumb.Depth:Set(function() return hit.Depth() + 3 end)
    local track = Bitmap(hit)
    track:DisableHitTest()
    track:SetSolidColor(tokens.Colors.border)
    track.Depth:Set(function() return hit.Depth() + 1 end)
    layouter(track):AtLeftTopIn(hit, 8, 12):Width(sliderWidth - 16):Height(4)
    local fill = Bitmap(track)
    fill:DisableHitTest()
    fill.Depth:Set(function() return track.Depth() + 1 end)
    layouter(fill):AtLeftTopIn(track, 0, 0):Height(4)
    fill.Width:Set(function() return math.max(0, thumb.Left() + thumb.Width() / 2 - track.Left()) end)
    local pressX, pressValue, canceled
    local function connector(x, y, width, height)
        local line = Bitmap(root)
        line:DisableHitTest()
        line:SetSolidColor(tokens.Colors.muted)
        line.Depth:Set(function() return root.Depth() + 1 end)
        layouter(line):AtLeftTopIn(root, x, y)
        line.Width:Set(math.max(1, layouter:ScaleNumber(width)))
        line.Height:Set(math.max(1, layouter:ScaleNumber(height)))
    end
    connector(8, 40, 1, 113)
    connector(8, 64, 9, 1)
    connector(8, 108, 9, 1)
    connector(8, 152, 9, 1)
    connector(24, 172, 1, 309)
    connector(24, 206, 9, 1)
    connector(24, 260, 9, 1)
    connector(24, 304, 9, 1)
    connector(24, 348, 9, 1)
    connector(24, 392, 9, 1)
    connector(24, 436, 9, 1)
    connector(24, 480, 9, 1)
    text(root, 'selection_method', 0, 510, tokens.Colors.muted)
    local methodHelp
    if makeHelp then
        methodHelp = makeHelp(root, layouter, layout.scale / pixel, {
            x=200, y=506, popupX=8, popupY=536, popupWidth=368, popupBottom=940,
            text=function() return localized('selection_method'), localized('selection_method_help') end,
        })
    end
    local priorityRow = switchRow(664, 'selection_method_priority', priority)
    local priorityHelp
    if makeHelp then
        priorityHelp = makeHelp(priorityRow, layouter, layout.scale / pixel, {
            x=224, y=8, popupX=0, popupY=44, popupWidth=384,
            text=function() return localized('selection_method_priority'), localized('selection_method_priority_help') end,
        })
    end
    local leftLabel = text(root, 'selection_left', 0, 719)
    text(root, 'selection_chords', 0, 752, tokens.Colors.muted)
    local help
    if makeHelp then
        help = makeHelp(root, layouter, layout.scale / pixel, {
            x=180, y=748, popupX=8, popupY=776, popupWidth=368, popupBottom=940,
            text=function() return localized('selection_chords'), localized('selection_chords_help') end,
        })
    end
    local function actionRow(y, key, option, legacy)
        local group, background, outline = card(y, 0)
        text(group, key, 16, 11)
        local marker = text(group, nil, 4, 11, tokens.Colors.accentText)
        local value = text(group, nil, 172, 11)
        local function read()
            return modifiers.BuilderChoice(options.builderEnabled:Get(), legacy:Get(), option:Get())
        end
        table.insert(actions, {group=group, background=background, outline=outline,
            option=option, value=value, marker=marker, read=read})
    end
    actionRow(776, 'builder_engineer', options.builderEngineerChoice, options.builderEngineerModifier)
    actionRow(820, 'builder_factory', options.builderFactoryChoice, options.builderFactoryModifier)
    local warning
    local function owned(id)
        if id == 'none' then return false end
        for index, item in ipairs(actions) do
            if index ~= active and modifiers.Normalize(item.read()) == id then return true end
        end
        return false
    end
    local function blockedChoice(item)
        if item.left then return options.selectionBoxMethod:Get() ~= 'direction' end
        return owned(item.id)
    end
    local function needsSave(chord)
        if actions[active].read() ~= chord then return true end
        if chord == 'none' then return false end
        -- Re-selecting a valid inherited chord can make it usable when a
        -- malformed legacy sibling still blocks the original pair.
        local _, edited = actions[active].read()
        local other, otherEdited = actions[3 - active].read()
        return not edited and not otherEdited and not modifiers.IsBuilderInput(other)
    end
    local function switchAvailable(item)
        return (not item.parentOption or item.parentOption:Get() == true)
            and (not item.ancestor or item.ancestor:Get() == true)
    end
    local function switchValue(option)
        if option == priority then return box.LandFirst(options) end
        return option:Get() == true
    end
    local function paintSwitch(item)
        local available = switchAvailable(item)
        if not available then item.hover, item.pressed = false, false end
        item.label:SetColor(available and tokens.Colors.text or tokens.Colors.disabledText)
        item.background:SetSolidColor(not available and tokens.Colors.canvas
            or item.pressed and tokens.Colors.pressed or item.hover and tokens.Colors.hover or tokens.Colors.surface)
        local on = switchValue(item.option)
        if item.inverted then on = not on end
        item.paint(on, not available)
    end
    local function scaleAvailable()
        return options.selectionSkipAssist:Get() == true and options.selectionAssistStars:Get() == true
    end
    local function cancelScaleDrag()
        if pressX then canceled = true end
        scale.SetPreview(nil)
    end
    local function paintScale()
        local available = scaleAvailable()
        local value = starScale(options.selectionAssistStarScale:Get())
        scaleBackground:SetSolidColor(available and tokens.Colors.surface or tokens.Colors.canvas)
        scaleLabel:SetColor(available and tokens.Colors.text or tokens.Colors.disabledText)
        scaleValue:SetColor(available and tokens.Colors.accentText or tokens.Colors.disabledText)
        fill:SetSolidColor(available and tokens.Colors.selectedBorder or tokens.Colors.border)
        thumb:SetAlpha(available and 1 or 0.4)
        if not available and pressX then cancelScaleDrag() end
        if not pressX or canceled then slider:SetValue(value) end
    end
    local methodCards
    local function refresh()
        if closed then return end
        methodCards.Paint()
        for _, item in ipairs(labels) do item.control:SetText(localized(item.key)) end
        for _, item in ipairs(switches) do paintSwitch(item) end
        paintScale()
        local seen, invalid, conflict = {}, false, false
        for index, item in ipairs(actions) do
            local id = modifiers.Normalize(item.read())
            item.value:SetText(id and localized('chord_' .. id) or '?')
            item.marker:SetText(index == active and '›' or '')
            item.background:SetSolidColor(item.pressed and tokens.Colors.pressed
                or item.hover and tokens.Colors.hover or index == active and tokens.Colors.selected or tokens.Colors.surface)
            item.outline(index == active and tokens.Colors.selectedBorder or tokens.Colors.border)
            if not id then invalid = true
            elseif id ~= 'none' then
                if seen[id] then conflict = true end
                seen[id] = true
            end
        end
        local current = modifiers.Normalize(actions[active].read())
        local left = options.selectionBoxLeft:Get() == 'naval' and 'naval' or 'air'
        leftLabel:SetColor(options.selectionBoxMethod:Get() == 'direction' and tokens.Colors.text or tokens.Colors.disabledText)
        for _, item in ipairs(buttons) do
            local blocked = blockedChoice(item)
            local selected = item.id == (item.left and left or current)
            local caption = localized((item.left and 'selection_left_' or 'chord_') .. item.id)
            if item.left then caption = (selected and '●  ' or '○  ') .. caption end
            item.label:SetText(caption)
            item.label:SetColor(blocked and tokens.Colors.disabledText or tokens.Colors.text)
            if blocked then item.hover, item.pressed, selected = false, false, false end
            item.background:SetSolidColor(item.pressed and tokens.Colors.pressed
                or item.hover and tokens.Colors.hover or selected and tokens.Colors.selected or tokens.Colors.surface)
            item.outline(selected and tokens.Colors.selectedBorder or tokens.Colors.border)
        end
        local key = failed and 'builder_save_failed' or invalid and 'builder_invalid'
            or conflict and 'selection_conflict'
        if key then
            if not warning then warning = text(root, nil, 0, 928, tokens.Colors.warning) end
            warning:SetText(localized(key))
        elseif warning then
            local previous = warning
            warning = nil
            previous:Destroy()
        end
    end
    local function save(option, target)
        local previous = option:Get()
        if previous == target then return end
        -- Freeze the inherited setting before a method change can alter it.
        -- Persist both together and restore both if the write fails.
        local inherited = option == options.selectionBoxMethod and priority:Get() == 'legacy'
        local touched, attempted = false, false
        local ok, err = pcall(function()
            touched = true
            if inherited then priority:Set(box.LandFirst(options)) end
            option:Set(target)
            attempted = true
            if inherited then priority:Save() end
            option:Save()
            SavePreferences()
        end)
        failed = not ok
        if not ok then
            WARN('[ClaretQoL] Could not save selection setting: ' .. tostring(err))
            local restored = true
            if touched then
                restored = pcall(function() option:Set(previous) end)
                if not restored then
                    local readOk, current = pcall(function() return option:Get() end)
                    restored = readOk and current == previous
                end
            end
            if inherited then restored = pcall(function() priority:Set('legacy') end) and restored end
            if restored and attempted then
                restored = pcall(function()
                    if inherited then priority:Save() end
                    option:Save()
                    SavePreferences()
                end)
            end
            if not restored then WARN('[ClaretQoL] Could not restore selection setting') end
        end
        refresh()
    end
    local calculate = slider.CalculateValueFromMouse
    slider.CalculateValueFromMouse = function(self, x, y)
        if canceled or not scaleAvailable() then return starScale(options.selectionAssistStarScale:Get()) end
        local value
        if pressX then
            local travel = self.Width() - thumb.Width()
            if travel <= 0 then return pressValue end
            value = pressValue + (x - pressX) * 150 / travel
        else
            value = calculate(self, x - thumb.Width() / 2, y)
        end
        return starScale(math.max(50, math.min(200, value)))
    end
    local thumbEvent, hitEvent = thumb.HandleEvent, hit.HandleEvent
    thumb.HandleEvent = function(self, event)
        if not scaleAvailable() or (event.Modifiers and event.Modifiers.Right) then return true end
        if event.Type == 'ButtonPress' then pressX, pressValue, canceled = event.MouseX, slider:GetValue(), false end
        return thumbEvent(self, event)
    end
    hit.HandleEvent = function(self, event)
        if not scaleAvailable() or (event.Modifiers and event.Modifiers.Right) then return true end
        return hitEvent(self, event)
    end
    slider.OnValueChanged = function(_, value)
        if closed then return end
        scaleValue:SetText(tostring(value) .. '%')
        if pressX and not canceled and scaleAvailable() then scale.SetPreview(value) end
    end
    slider.OnValueSet = function(_, value)
        scale.SetPreview(nil)
        if not closed and not canceled and scaleAvailable() then save(options.selectionAssistStarScale, value) end
    end
    slider.OnEndChange = function()
        pressX, pressValue, canceled = nil, nil, nil
        if not closed then paintScale() end
    end
    for _, item in ipairs(switches) do
        local entry = item
        entry.group.HandleEvent = function(self, event)
            if not switchAvailable(entry) then
                return event.Type == 'ButtonPress' or event.Type == 'ButtonRelease'
            end
            if event.Type == 'MouseEnter' then entry.hover = true
            elseif event.Type == 'MouseExit' then entry.hover, entry.pressed = false, false
            elseif event.Type == 'ButtonRelease' then entry.pressed = false
            elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                entry.pressed = true
                save(entry.option, not switchValue(entry.option))
                return true
            end
            paintSwitch(entry)
            return false
        end
    end
    for index, item in ipairs(actions) do
        local target = index
        -- LuaPlus callbacks must capture a local copy of the loop entry.
        local entry = item
        entry.group.HandleEvent = function(self, event)
            if event.Type == 'MouseEnter' then entry.hover = true
            elseif event.Type == 'MouseExit' then entry.hover, entry.pressed = false, false
            elseif event.Type == 'ButtonRelease' then entry.pressed = false
            elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                entry.pressed = true
                active = target; refresh(); return true
            end
            refresh()
            return false
        end
    end
    methodCards = import('/mods/ClaretQoL/modules/SelectionMethodCards.lua').Create(
        root, layouter, layout.scale / pixel, localized, options, save)
    local function choice(id, x, y, left)
        local width, height = left and 104 or 124, left and 32 or 28
        local group = Group(root)
        group.Depth:Set(function() return root.Depth() + 1 end)
        layouter(group):AtLeftTopIn(root, x, y):Width(width):Height(height)
        local background = Bitmap(group)
        background:DisableHitTest()
        background.Depth:Set(function() return group.Depth() end)
        layouter(background):Fill(group)
        local outline = Theme.Outline(background, layouter, width, height, tokens.Colors.border, 2)
        local label = UI.CreateText(group, '', tokens.Metrics.secondaryText * layout.scale / pixel, tokens.Fonts.body)
        label:DisableHitTest()
        label.Depth:Set(function() return group.Depth() + 1 end)
        layouter(label):AtCenterIn(group)
        local item = {id=id, left=left, group=group, background=background, outline=outline, label=label}
        table.insert(buttons, item)
        group.HandleEvent = function(self, event)
            if blockedChoice(item) then
                return event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right)
            end
            if event.Type == 'MouseEnter' then item.hover = true
            elseif event.Type == 'MouseExit' then item.hover, item.pressed = false, false
            elseif event.Type == 'ButtonRelease' then item.pressed = false
            elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                item.pressed = true
                if left then save(options.selectionBoxLeft, id)
                elseif needsSave(id) then save(actions[active].option, id)
                else refresh() end
                return true
            end
            refresh()
            return false
        end
    end
    choice('air', 172, 712, true)
    choice('naval', 280, 712, true)
    for index, id in ipairs(choices) do
        choice(id, math.mod(index - 1, 3) * 130, 864 + math.floor((index - 1) / 3) * 32)
    end
    local watched = {options.selectionBoxMethod, options.selectionBoxLeft}
    for _, item in ipairs(switches) do table.insert(watched, item.option) end
    for _, item in ipairs(actions) do table.insert(watched, item.option) end
    table.insert(watched, options.builderEnabled)
    table.insert(watched, options.builderEngineerModifier)
    table.insert(watched, options.builderFactoryModifier)
    table.insert(watched, options.selectionAssistStarScale)
    for _, option in ipairs(watched) do option.OnChanged:Add(refresh) end
    local previousDestroy = root.OnDestroy
    root.OnDestroy = function(self)
        closed = true
        cancelScaleDrag()
        for _, option in ipairs(watched) do
            local ok = pcall(function() option.OnChanged:Remove(refresh) end)
            if not ok then WARN('[ClaretQoL] Could not remove selection settings listener') end
        end
        if previousDestroy then previousDestroy(self) end
    end
    root.CloseHelp = function()
        methodCards.Close()
        if methodHelp then methodHelp.Close() end
        if priorityHelp then priorityHelp.Close() end
        if help then help.Close() end
        if performanceWarning then performanceWarning.Close() end
        if economyInfo then economyInfo.Close() end
        cancelScaleDrag()
        paintScale()
    end
    local previousHide = root.OnHide
    root.OnHide = function(self, hidden)
        if hidden then methodCards.Close() end
        if previousHide then return previousHide(self, hidden) end
    end
    root.OnLanguageChanged = function()
        methodCards.Refresh()
        refresh()
        if methodHelp then methodHelp.Refresh() end
        if priorityHelp then priorityHelp.Refresh() end
        if help then help.Refresh() end
        if performanceWarning then performanceWarning.Refresh() end
        if economyInfo then economyInfo.Refresh() end
    end
    refresh()
    return root
end
