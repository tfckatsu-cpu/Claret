table.getn = table.getn or function(t) return #t end
local optionsEnv = {ReUI={Options={Mods={}, OptionValue=function(value) return value end}}}
assert(loadfile('../mods/ClaretQoL/Options.lua', 't', optionsEnv), 'load option definitions')()
local defaults = optionsEnv.ReUI.Options.Mods.ClaretQoL
assert(defaults.builderEnabled == false and defaults.builderEngineerModifier == 'shift_alt'
    and defaults.builderFactoryModifier == 'shift_ctrl' and defaults.builderEngineerChoice == 'legacy'
    and defaults.builderFactoryChoice == 'legacy', 'builder starts off and preserves legacy option definitions')

local localization = {}
assert(loadfile('../mods/ClaretQoL/modules/Localization.lua', 't', localization), 'load translations')()
local language = 'en'
local flushes, failFlush = 0, false
local warnings = {}
local function option(initial)
    local o = {value=initial, saved=initial, listeners={}, saves=0}
    o.OnChanged = {
        Add=function(_, fn) o.listeners[fn]=true end,
        Remove=function(_, fn) o.listeners[fn]=nil end,
    }
    function o:Get() return self.value end
    function o:Set(value)
        self.value = value
        for fn in pairs(self.listeners) do fn() end
        if self.failSet then self.failSet=false; error('set failed') end
    end
    function o:Save()
        self.saves = self.saves + 1
        if self.failSave then self.failSave=false; error('save failed') end
        self.saved = self.value
    end
    return o
end
local enabled, engineer, factory = option(false), option('shift_alt'), option('shift_ctrl')
local engineerChoice, factoryChoice = option('legacy'), option('legacy')
local controls, texts = {}, {}
local helpEnabled, helpSpec, helpCloses, helpRefreshes = true, nil, 0, 0
local methodHelp
local economySpec, economyCloses, economyRefreshes = nil, 0, 0
local warningSpec, warningCloses, warningRefreshes = nil, 0, 0
local scaleModule
local function metric()
    return setmetatable({Set=function(self, value) self.value=value end},
        {__call=function(self) return tonumber(self.value) or 0 end})
end
local function control(parent)
    local c = {parent=parent, children={}, Depth=metric(), Width=metric(),
        Height=metric(), Left=metric(), Right=metric()}
    if parent then table.insert(parent.children, c) end
    function c:DisableHitTest() self.passive=true end
    function c:SetSolidColor(value) self.color=value end
    function c:SetColor(value) self.color=value end
    function c:SetAlpha(value) self.alpha=value end
    function c:SetText(value) self.text=value end
    function c:GetStringAdvance(value) return #value * 7 end
    function c:SetTexture(path) self.texture=path end
    function c:SetUV(x,y,r,b)
        assert(x>=0 and y>=0 and r<=1 and b<=1 and x<r and y<b)
        self.uv={x,y,r,b}
    end
    function c:SetNeedsFrameUpdate(value) self.awake=value end
    function c:Show() self.hidden=false end
    function c:Hide() self.hidden=true end
    function c:Destroy()
        if self.destroyed then return end
        self.destroyed=true
        if self.OnDestroy then self:OnDestroy() end
        for _, child in ipairs(self.children) do child:Destroy() end
    end
    table.insert(controls, c)
    return c
end
local env = setmetatable({}, {__index=_G})
local hasDemo = true
env.DiskGetFileInfo = function(path)
    return hasDemo and (path:find('box-direction.png',1,true) or path:find('box-wheel-demo.png',1,true)
        or path:find('box-all-demo.png',1,true))
end
local tokens = {Metrics={secondaryText=14, text=16, helpLineGap=4}, Fonts={body='font', heading='bold'}, Colors={
    text='text', warning='warning', muted='muted', surface='surface', accentText='accentText',
    border='border', hover='hover', pressed='pressed', selected='selected', canvas='canvas',
    selectedBorder='selectedBorder', disabledText='disabled'}}
env.ReUI = {UI={FloorLayouter=function(scale)
    return setmetatable({ScaleNumber=function(_, n) return math.floor(n * scale) end}, {__call=function(_, c)
        local chain = {}
        function chain:AtLeftTopIn(parent, x, y) c.x=x; c.y=y; return self end
        function chain:AtCenterIn() return self end
        function chain:Fill() return self end
        function chain:Width(n) c.Width:Set(n); return self end
        function chain:Height(n) c.Height:Set(n); return self end
        return chain
    end})
end}}
env.SavePreferences = function()
    flushes=flushes+1
    if failFlush then failFlush=false; error('flush failed') end
end
env.WARN = function(message) table.insert(warnings, message) end
env.import = function(path)
    if path == '/lua/maui/group.lua' then return {Group=control} end
    if path == '/lua/maui/bitmap.lua' then return {Bitmap=control} end
    if path == '/lua/maui/text.lua' then return {WrapText=function(value, width, advance)
        assert(width > 0 and advance(value) > 0)
        return {value}
    end} end
    if path == '/lua/maui/slider.lua' then return {IntegerSlider=function(row, _, min, max)
        local slider = control(row)
        slider._thumb, slider._background = control(slider), control(slider)
        slider.isScaleSlider = true
        function slider:GetValue() return self.value end
        function slider:SetValue(value)
            self.value = math.max(min, math.min(max, value))
            self:OnValueChanged(self.value)
        end
        function slider:CalculateValueFromMouse(x)
            return min + x / (self.Width() - self._thumb.Width()) * (max - min)
        end
        slider._thumb.HandleEvent = function() return true end
        slider._background.HandleEvent = function(_, event)
            local value = slider:CalculateValueFromMouse(event.MouseX)
            slider:SetValue(value)
            slider:OnValueSet(value)
            return true
        end
        return slider
    end} end
    if path == '/lua/maui/layouthelpers.lua' then return {GetPixelScaleFactor=function() return 1 end} end
    if path == '/lua/ui/uiutil.lua' then return {CreateText=function(parent, value)
        local c=control(parent)
        c.text=value
        table.insert(texts, c)
        return c
    end} end
    if path == '/mods/ClaretCore/modules/Theme.lua' then
        return {Colors=tokens.Colors, Metrics=tokens.Metrics, Fonts=tokens.Fonts,
            RoundedPanel=function(panel) panel.popup=true end,
            Outline=function() return function() end end, SettingsSwitch=function(parent)
            return function(value, disabled) parent.painted=value; parent.disabled=disabled end
         end, InfoBadge=helpEnabled and function(row, _, _, spec)
             if spec.x == 200 then
                 methodHelp = spec
                 return {Close=function() end, Refresh=function() end}
             end
             if row.y == 600 then
                 row.help = spec
                 return {Close=function() end, Refresh=function() end}
             end
             if row.y == 352 then
                 economySpec = spec
                 row.hasHelp = true
                 return {Close=function() economyCloses=economyCloses+1 end,
                     Refresh=function() economyRefreshes=economyRefreshes+1 end}
             end
            helpSpec = spec
            row.hasHelp = true
            return {Close=function() helpCloses=helpCloses+1 end, Refresh=function() helpRefreshes=helpRefreshes+1 end}
         end or nil, HelpBadge=helpEnabled and function(row, _, _, spec)
             warningSpec = spec
             row.hasWarning = true
             return {Close=function() warningCloses=warningCloses+1 end,
                 Refresh=function() warningRefreshes=warningRefreshes+1 end}
         end or nil}
    end
    if path == '/mods/ClaretQoL/modules/SelectionModifiers.lua' or path == '/mods/ClaretQoL/modules/AssistStarScale.lua'
        or path == '/mods/ClaretQoL/modules/SelectionMethodCards.lua' or path == '/mods/ClaretQoL/modules/SelectionBox.lua' then
        if path:find('AssistStarScale', 1, true) and scaleModule then return scaleModule end
        local m=setmetatable({}, {__index=env})
        assert(loadfile('..' .. path, 't', m), 'load nested module ' .. path)()
        if path:find('AssistStarScale', 1, true) then scaleModule = m end
        return m
    end
    error('unexpected nested import: ' .. path)
end
assert(loadfile('../mods/ClaretQoL/modules/SmartSelectionSettings.lua', 't', env), 'load settings module')()
local api = {
    GetTheme=function() return tokens end,
    Localization={Text=function(key)
        local value=localization.Strings[language][string.sub(key, 11)]
        assert(value, 'translation exists: ' .. key)
        return value
    end},
}
local skip, engineers, factories = option(false), option(false), option(false)
local stars, starScale = option(defaults.selectionAssistStars), option(defaults.selectionAssistStarScale)
local targets, helpers = option(defaults.selectionAssistTargets), option(defaults.selectionAssistHelpers)
local links, alwaysLinks = option(defaults.selectionAssistLinks), option(defaults.selectionAssistLinksAlways)
local economy, hideFar = option(defaults.selectionAssistEconomy), option(defaults.selectionAssistHideFar)
local legacyFactories = option(true)
local land, air, naval = option('shift'), option('shift_ctrl'), option('shift_alt')
local method = option(defaults.selectionBoxMethod)
local left = option(defaults.selectionBoxLeft)
local landFirst = option(defaults.selectionBoxLandFirst)
local all = {enabled, skip, engineers, factories, engineer, factory, engineerChoice, factoryChoice,
    land, air, naval, stars, starScale, targets, helpers, links, alwaysLinks, economy, hideFar, method, left, landFirst}
local host = control()
local settings = {
    builderEnabled=enabled, builderEngineerModifier=engineer, builderFactoryModifier=factory,
    builderEngineerChoice=engineerChoice, builderFactoryChoice=factoryChoice,
    selectionSkipAssist=skip, selectionSkipAssistEngineers=engineers,
    selectionAssistStars=stars, selectionAssistStarScale=starScale,
    selectionAssistTargets=targets, selectionAssistHelpers=helpers, selectionAssistLinks=links,
    selectionAssistLinksAlways=alwaysLinks,
    selectionAssistEconomy=economy, selectionAssistHideFar=hideFar,
    selectionSkipAssistFactories=legacyFactories, selectionFilterAssistFactories=factories,
    selectionLandModifier=land, selectionAirModifier=air, selectionNavalModifier=naval,
    selectionBoxMethod=method, selectionBoxLeft=left, selectionBoxLandFirst=landFirst,
}
local root = env.Create(host, {scale=0.75}, api, settings)
local rows, grid = {}, {}
local economyToggle, farToggle
local methods, leftChoices = {}, {}
for _, c in ipairs(controls) do
    if c.parent == root and c.HandleEvent then
        if c.y == 472 or c.y == 516 then
            assert(c.Width()==(c.y==472 and 384 or 188) and c.Height()==(c.y==472 and 40 or 80) and c.x + c.Width() <= 384)
            methods[c.y .. ':' .. c.x] = c
        elseif c.y == 648 then
            assert(c.Height()==32 and c.x + c.Width() <= 384)
            leftChoices[c.x]=c
        elseif c.y >= 800 then
            grid[c.y .. ':' .. c.x] = c
        elseif c.y == 352 then
            economyToggle = c
        elseif c.y == 396 then
            farToggle = c
        else
            rows[c.y] = c
        end
    end
end
local parent, factoryToggle, engineerToggle, starToggle = rows[0], rows[44], rows[88], rows[132]
local targetToggle, helperToggle = rows[176], rows[220]
local linksToggle, alwaysToggle = rows[264], rows[308]
local engineerRow, factoryRow = rows[712], rows[756]
assert(parent and factoryToggle and engineerToggle and starToggle and engineerRow and factoryRow)
for y in pairs(rows) do assert(y < 500 or y == 600 or y == 712 or y == 756, 'priority switch and only two builder rows') end
assert(not next(land.listeners) and not next(air.listeners) and not next(naval.listeners))
assert(targetToggle and helperToggle and targetToggle.x == 32 and helperToggle.x == 32,
    'the role switches are nested under assist display')
assert(linksToggle and linksToggle.x == 32 and linksToggle.disabled and not linksToggle.painted,
    'hover links are nested and default to off')
assert(alwaysToggle and alwaysToggle.x == 32 and alwaysToggle.disabled and defaults.selectionAssistLinksAlways == false,
    'always links are nested and default to off')
assert(economyToggle.disabled and farToggle.disabled and economy.value == false and hideFar.value == false,
    'display performance options default to off and follow the display parent')
local optimizationTitle, optimizationBody = economySpec.text()
assert(economyToggle.hasHelp and optimizationTitle == 'Optimization' and optimizationBody:find('0.3 s', 1, true),
    'optimization info belongs to its row and explains the longer sampling interval')
local warningTitle, warningBody = warningSpec.text()
assert(alwaysToggle.hasWarning and not linksToggle.hasWarning
    and warningTitle == localization.Strings.en.selection_assist_performance
    and warningBody == localization.Strings.en.selection_assist_links_always_help,
    'the performance warning belongs to always links only and uses localized copy')
for _, c in ipairs(controls) do assert(not c.isScaleSlider, 'marker size has its own page') end
local markerPage = setmetatable({}, {__index=env})
assert(loadfile('../mods/ClaretQoL/modules/MarkerScaleSettings.lua', 't', markerPage))()
local markerRoot = markerPage.Create(host, {scale=0.75}, api, starScale)
local slider
for _, c in ipairs(controls) do
    if c.isScaleSlider then assert(not slider); slider = c end
end
assert(slider and slider.parent.parent == markerRoot and slider.Width() == 352, 'one shared assist star slider')
local function trackClick(x) slider._background:HandleEvent({Type='ButtonPress', MouseX=x}) end
assert(not parent.hasHelp and not factoryToggle.hasHelp and factoryToggle.x == 16 and engineerToggle.x == 16,
    'no assist help badge, visual indentation for both children')
assert(root.hasHelp and helpSpec.text() == localization.Strings.en.selection_chords,
    'selection shortcuts header has a localized help badge')
engineerRow:HandleEvent({Type='MouseEnter'})
assert(engineerRow.children[1].color == 'hover', 'selection action highlights on hover')
engineerRow:HandleEvent({Type='MouseExit'})
assert(engineerRow.children[1].color == 'selected', 'selected action returns to selected color')
local lines = {}
for _, c in ipairs(root.children) do
    if c.x == 8 then
        assert(c.passive, 'connector does not intercept clicks')
        lines[c.y] = c
    end
end
assert(lines[40] and lines[64] and lines[108] and lines[40].Width.value == 1
    and lines[64].Height.value == 1 and lines[108].Height.value == 1,
    'tree connects the parent to both children with hairlines visible below scale one')
local ids = {'none','shift','shift_ctrl','shift_alt','shift_ctrl_alt'}
local buttons = {}
local gridCount = 0
for _ in pairs(grid) do gridCount = gridCount + 1 end
assert(gridCount == #ids, 'only Shift chords and None are offered')
for i, id in ipairs(ids) do
    local x, y = ((i-1)%3)*130, 800+math.floor((i-1)/3)*32
    local button = grid[y .. ':' .. x]
    assert(button, 'visible choice ' .. id)
    buttons[id] = button
    local found
    for _, label in ipairs(texts) do if label.parent == button then found=label end end
    assert(found and found.text == localization.Strings.en['chord_' .. id], 'translated choice ' .. id)
end
assert(flushes == 0 and engineer.saves == 0 and factory.saves == 0, 'mount never writes')
assert(not parent:HandleEvent({Type='ButtonPress', Modifiers={Right=true}}) and not skip.value,
     'right click does not toggle')
assert(factoryToggle.disabled and engineerToggle.disabled and factoryToggle.painted and engineerToggle.painted,
     'both default exemptions are on even with the legacy factory default present')
factoryToggle:HandleEvent({Type='ButtonPress'})
engineerToggle:HandleEvent({Type='ButtonPress'})
starToggle:HandleEvent({Type='ButtonPress'})
economyToggle:HandleEvent({Type='ButtonPress'})
farToggle:HandleEvent({Type='ButtonPress'})
assert(economy.saves == 0 and hideFar.saves == 0, 'disabled performance options never save')
linksToggle:HandleEvent({Type='ButtonPress'})
alwaysToggle:HandleEvent({Type='ButtonPress'})
assert(not links.saved and not linksToggle.painted, 'disabled hover links ignore clicks')
assert(alwaysLinks.saves == 0 and not alwaysToggle.painted, 'disabled always links ignore clicks')
assert(flushes == 0 and factories.saves == 0 and engineers.saves == 0, 'disabled clicks cannot write')
assert(starToggle.disabled and not stars.value and starScale.value == 100, 'stars and scale default to off and 100%')
parent:HandleEvent({Type='ButtonPress'})
assert(skip.saved and not factoryToggle.disabled and not engineerToggle.disabled, 'parent enables both children')
trackClick(176)
assert(starScale.saved == 125 and not stars.value and stars.saves == 0,
    'marker size is independent of the display switch and never saves it')
targetToggle:HandleEvent({Type='ButtonPress'})
assert(targetToggle.disabled and helperToggle.disabled and targets.saved and helpers.saved and targets.saves == 0,
    'a disabled display locks both role settings while keeping their defaults')
starToggle:HandleEvent({Type='ButtonPress'})
economyToggle:HandleEvent({Type='ButtonPress'})
assert(economy.saved and not hideFar.saved, 'economy can be saved without hiding at far zoom')
farToggle:HandleEvent({Type='ButtonPress'})
assert(hideFar.saved and economy.saved, 'far zoom switch is independent')
alwaysToggle:HandleEvent({Type='ButtonPress'})
assert(alwaysLinks.saved and alwaysToggle.painted and not links.saved, 'always links save independently of hover links')
linksToggle:HandleEvent({Type='ButtonPress'})
assert(links.saved and linksToggle.painted, 'hover links can be enabled separately')
targetToggle:HandleEvent({Type='ButtonPress'})
assert(not targets.saved and helpers.saved and not targetToggle.painted and helperToggle.painted,
    'the target can be switched off without changing helpers')
trackClick(142)
assert(stars.saved and starScale.saved == 110, 'one toggle enables the overlay and one shared scale saves')
slider._thumb:HandleEvent({Type='ButtonPress', MouseX=130})
local dragValue = slider:CalculateValueFromMouse(150)
slider:SetValue(dragValue)
assert(dragValue == 120 and starScale.saved == 110 and scaleModule.Display(starScale:Get()) == 120,
    'drag previews the current value without writing the preference')
slider:OnValueSet(dragValue)
slider:OnEndChange()
assert(starScale.saved == 120, 'drag applies on release')
trackClick(0)
assert(starScale.saved == 50, 'track click reaches the lower endpoint')
trackClick(344)
assert(starScale.saved == 200, 'track click reaches the upper endpoint')
trackClick(142)
slider._thumb:HandleEvent({Type='ButtonPress', MouseX=130})
slider:SetValue(slider:CalculateValueFromMouse(150))
markerRoot.CloseHelp()
assert(scaleModule.Display(starScale:Get()) == 110, 'hiding the page cancels drag preview')
slider:OnValueSet(120)
slider:OnEndChange()
assert(starScale.saved == 110, 'a canceled drag does not save on release')
factoryToggle:HandleEvent({Type='ButtonPress'})
engineers.failSave=true
engineerToggle:HandleEvent({Type='ButtonPress'})
assert(not engineers.saved and engineerToggle.painted, 'failed save leaves the engineer exemption on')
engineerToggle:HandleEvent({Type='ButtonPress'})
assert(factories.saved and engineers.saved and not factoryToggle.painted and not engineerToggle.painted
    and legacyFactories.saves == 0, 'turning either exemption off independently saves inclusion in the filter')
parent:HandleEvent({Type='ButtonPress'})
assert(starToggle.disabled and stars.saved and starScale.saved == 110, 'main switch preserves marker size')
markerRoot:Destroy()
assert(targetToggle.disabled and helperToggle.disabled and not targets.saved and helpers.saved,
    'the main filter locks both roles and preserves their saved states')
assert(alwaysToggle.disabled and alwaysLinks.saved, 'the main filter locks always links without resetting the option')
assert(factoryToggle.disabled and engineerToggle.disabled and not factoryToggle.painted and not engineerToggle.painted,
     'turning off the parent disables children without resetting either choice')
parent:HandleEvent({Type='ButtonPress'})
assert(not factoryToggle.disabled and not engineerToggle.disabled and not factoryToggle.painted and not engineerToggle.painted,
     'enabling again restores the previous choices')
engineerToggle:HandleEvent({Type='ButtonPress'})
assert(not engineers.saved and engineerToggle.painted and not factoryToggle.painted,
    'turning the engineer exemption on again keeps the existing raw preference polarity')
assert(not enabled.value and engineerChoice.value == 'legacy' and factoryChoice.value == 'legacy',
    'assist toggles do not affect legacy builder choices')
local before, saves = flushes, engineerChoice.saves
buttons.none:HandleEvent({Type='ButtonPress'})
assert(flushes == before and engineerChoice.saves == saves, 'inherited inactive assignment is shown as None')
enabled:Set(true)
buttons.shift_ctrl:HandleEvent({Type='ButtonPress'})
assert(engineerChoice.value == 'legacy' and flushes == before and engineerChoice.saves == saves,
    'active legacy assignment blocks conflicts')
buttons.shift_alt:HandleEvent({Type='ButtonPress'})
assert(flushes == before and engineerChoice.saves == saves, 'same effective legacy choice does not write')
assert(not buttons.shift:HandleEvent({Type='ButtonPress', Modifiers={Right=true}})
    and engineerChoice.value == 'legacy', 'right click does not assign')
buttons.shift:HandleEvent({Type='ButtonPress'})
assert(engineerChoice.value == 'shift' and engineerChoice.saved == 'shift' and engineer.saved == 'shift_alt'
    and factoryChoice.saves == 0, 'one action writes its override only, retaining the old assignment')
factoryRow:HandleEvent({Type='ButtonPress'})
before, saves = flushes, factoryChoice.saves
buttons.shift:HandleEvent({Type='ButtonPress'})
assert(factoryChoice.value == 'legacy' and flushes == before and factoryChoice.saves == saves, 'duplicate blocked')
engineerRow:HandleEvent({Type='ButtonPress'})
buttons.none:HandleEvent({Type='ButtonPress'})
assert(engineerChoice.saved == 'none' and engineer.saved == 'shift_alt', 'None is an explicit override')
buttons.shift:HandleEvent({Type='ButtonPress'})
assert(engineerChoice.saved == 'shift' and land.saves == 0, 'retired chords are neither reserved nor rewritten')
local function liveWarning()
    local warning
    for _, c in ipairs(texts) do
        if c.parent == root and c.y == 864 and not c.destroyed then
            assert(not warning, 'at most one live warning')
            warning = c
        end
    end
    return warning
end
assert(not liveWarning(), 'valid initial settings create no warning')
before, saves = flushes, factory.saves
factory:Set('alt')
local warning = assert(liveWarning(), 'invalid setting creates warning')
assert(factory.value == 'alt' and flushes == before and factory.saves == saves
    and warning.text == localization.Strings.en.builder_invalid,
    'legacy non-Shift choice is warned about but not rewritten')
factory:Set('shift')
assert(engineerChoice.value == 'shift' and factory.value == 'shift' and liveWarning()
    and liveWarning().text == localization.Strings.en.selection_conflict, 'legacy duplicate retained and warned')
factoryRow:HandleEvent({Type='ButtonPress'})
buttons.none:HandleEvent({Type='ButtonPress'})
assert(factoryChoice.saved == 'none' and factory.value == 'shift' and not liveWarning(),
    'legacy duplicate can be resolved without rewriting the legacy assignment')
language='ru'; root.OnLanguageChanged()
assert(helpRefreshes == 1 and helpSpec.text() == localization.Strings.ru.selection_chords,
    'shortcut help refreshes on language change')
local ruOptimizationTitle, ruOptimizationBody = economySpec.text()
assert(economyRefreshes == 1 and ruOptimizationTitle == 'Оптимизация' and ruOptimizationBody:find('0,3 с', 1, true),
    'optimization info refreshes in Russian')
local _, russianWarning = warningSpec.text()
assert(warningRefreshes == 1 and russianWarning == localization.Strings.ru.selection_assist_links_always_help,
    'the performance warning refreshes on language change')
local previousCloses = helpCloses
local previousEconomyCloses = economyCloses
local previousWarningCloses = warningCloses
root.CloseHelp()
assert(helpCloses == previousCloses + 1, 'host hide closes shortcut help')
assert(economyCloses == previousEconomyCloses + 1, 'host hide closes optimization info')
assert(warningCloses == previousWarningCloses + 1, 'host hide closes the performance warning')
local label
for _, c in ipairs(texts) do if c.parent == buttons.none then label=c end end
assert(label.text == localization.Strings.ru.chord_none, 'grid refreshes on language change')
factoryChoice.failSave=true
buttons.shift_ctrl:HandleEvent({Type='ButtonPress'})
assert(factoryChoice.value == 'none' and factoryChoice.saved == 'none'
    and liveWarning() and liveWarning().text == localization.Strings.ru.builder_save_failed, 'failed save rolls back')
failFlush=true
before=flushes
buttons.shift_alt:HandleEvent({Type='ButtonPress'})
assert(factoryChoice.value == 'none' and factoryChoice.saved == 'none' and flushes == before+2,
    'failed preference flush restores and flushes previous option')
factoryChoice.failSet=true
before=flushes
buttons.shift_ctrl:HandleEvent({Type='ButtonPress'})
assert(factoryChoice.value == 'none' and flushes == before, 'failed Set restores without flushing')
buttons.shift_ctrl:HandleEvent({Type='ButtonPress'})
assert(factoryChoice.value == 'shift_ctrl' and not liveWarning(), 'successful save clears error')
assert(method.value == 'off' and method.saves == 0 and methodHelp.text() == localization.Strings.ru.selection_method)
local standard, priority, wheel, direction = methods['472:0'], rows[600], methods['516:0'], methods['516:196']
local aircraft, ships = leftChoices[172], leftChoices[280]
assert(priority.help.text()==localization.Strings.ru.selection_method_priority and not priority.painted
    and not priority.disabled and landFirst.saves==0, 'standard starts unfiltered with a separate switch')
method.failSave=true
wheel:HandleEvent({Type='ButtonPress'})
assert(method.saved=='off' and landFirst.value=='legacy' and landFirst.saved=='legacy' and liveWarning(),
    'a failed first edit restores both the method and inheritance')
wheel:HandleEvent({Type='ButtonPress'})
wheel:HandleEvent({Type='ButtonRelease'})
assert(method.saved=='wheel' and wheel.children[1].color=='selected' and landFirst.saved==false and not priority.painted)
priority:HandleEvent({Type='ButtonPress'})
priority:HandleEvent({Type='ButtonRelease'})
assert(method.saved=='wheel' and landFirst.saved==true and priority.painted, 'priority does not replace Wheel')
ships:HandleEvent({Type='ButtonPress'})
assert(left.value=='air' and left.saves==0, 'left priority defaults to air and is disabled for Wheel')
direction:HandleEvent({Type='ButtonPress'})
assert(method.saved == 'direction' and factoryChoice.saved == 'shift_ctrl' and engineerChoice.saved == 'shift')
assert(land.saves + air.saves + naval.saves == 0 and air.saved == 'shift_ctrl' and naval.saved == 'shift_alt')
landFirst.failSave = true
priority:HandleEvent({Type='ButtonPress'})
assert(method.saved=='direction' and landFirst.saved==true and priority.painted and liveWarning(), 'priority save rolls back')
standard:HandleEvent({Type='ButtonPress'})
assert(method.saved=='off' and priority.painted and not liveWarning(), 'priority survives switching to Standard')
local function popup()
    local panel, image, copy, badge
    for _, c in ipairs(root.children) do
        if c.popup and not c.destroyed then
            assert(not panel and c.passive and c.y>=0 and c.y+c.Height()<=440, 'one popup above the cards')
            panel, copy = c, ''
            for _, child in ipairs(c.children) do
                assert(child.passive, 'popup must not intercept clicks')
                if child.texture and child.texture:find('box-wheel.png',1,true) then badge = child
                elseif child.texture then image = child end
                if child.text then copy=copy .. child.text end
            end
        end
    end
    return panel, image, copy, badge
end
before = flushes
do
    local card = standard
    card:HandleEvent({Type='MouseEnter'})
    card:OnFrame(0.1)
    assert(card.awake and not popup(), 'passing over a card does not flash help')
    card:OnFrame(0.2)
    local panel, image, copy = popup()
    assert(panel and image and copy:find('Сначала наземные юниты',1,true) and card.awake,
        'standard preview shows the land-first result')
    card:HandleEvent({Type='MouseExit'})
    assert(panel.destroyed)
end
wheel:HandleEvent({Type='MouseEnter'})
wheel:OnFrame(0.23)
local wheelPanel, wheelImage, wheelText, badge = popup()
assert(wheel.awake and wheelImage.texture:find('box-wheel-demo.png',1,true)
    and wheelText:find('Без прокрутки',1,true) and badge.uv[1]==0.25)
local wheelStart = wheelImage.uv
wheel:OnFrame(1)
local openBox = wheelImage.uv
wheel:OnFrame(0.7)
assert(wheelImage.uv[1]>openBox[1], 'the open box gives way to the land result')
wheel:OnFrame(0.8)
assert(select(3,popup()):find('Колесо вверх',1,true) and badge.uv[1]==0.5)
wheel:OnFrame(2.5)
assert(select(3,popup()):find('Колесо вниз',1,true) and badge.uv[1]==0)
wheel:OnFrame(2.5)
assert(wheelImage.uv[1]==wheelStart[1] and wheelImage.uv[2]==wheelStart[2] and badge.uv[1]==0.25)
direction:HandleEvent({Type='MouseEnter'})
assert(wheelPanel.destroyed and not wheel.awake and not popup(), 'moving between previews stops the old clip')
direction:OnFrame(0.23)
local panel, image, copy = popup()
assert(direction.awake and image.texture:find('box-direction.png',1,true) and copy:find('Слева направо',1,true))
local firstUV = image.uv
direction:OnFrame(2)
assert(image.uv[2] > firstUV[2], 'preview reaches the land result')
direction:OnFrame(1)
assert(select(3,popup()):find('Справа налево',1,true))
language='en'; root.OnLanguageChanged()
assert(panel.destroyed and select(3,popup()):find('Right to left',1,true), 'new language keeps the current pass')
direction:OnFrame(3)
local loop, loopImage = popup()
assert(loopImage.uv[2] == firstUV[2] and loopImage.uv[1] == firstUV[1], 'both passes loop')
root.CloseHelp()
assert(loop.destroyed and not direction.awake and not popup() and flushes==before, 'hover never saves or survives close')
hasDemo=false
direction:HandleEvent({Type='MouseEnter'})
direction:OnFrame(0.4)
local fallback, missing, description=popup()
assert(fallback and not missing and description:find('Drag right',1,true) and not direction.awake)
root:OnHide(true)
assert(fallback.destroyed and not popup(), 'hiding closes even text-only previews')
wheel:HandleEvent({Type='MouseEnter'})
wheel:OnFrame(0.4)
local wheelFallback, noClip, wheelHelp, noBadge=popup()
assert(wheelFallback and not noClip and not noBadge and wheelHelp:find('down for ships',1,true) and not wheel.awake)
wheel:HandleEvent({Type='MouseExit'})
hasDemo=true
direction:HandleEvent({Type='ButtonPress'})
left.failSave=true
ships:HandleEvent({Type='ButtonPress'})
assert(liveWarning() and left.saved=='air' and left.value=='air', 'failed priority change restores aircraft')
ships:HandleEvent({Type='ButtonPress'})
ships:HandleEvent({Type='ButtonRelease'})
assert(not liveWarning() and left.saved=='naval' and ships.children[1].color=='selected')
wheel:HandleEvent({Type='ButtonPress'})
aircraft:HandleEvent({Type='ButtonPress'})
direction:HandleEvent({Type='ButtonPress'})
assert(left.value=='naval' and method.saved=='direction', 'switching methods preserves the left preference')
direction:HandleEvent({Type='MouseEnter'})
direction:OnFrame(0.3)
local navalPanel, navalImage, navalText, wheelBadge=popup()
assert(navalPanel and navalText:find('Left to right: land units',1,true) and direction.awake
    and navalImage.texture==wheelImage.texture and not wheelBadge, 'ships show the mixed group without wheel prompts')
direction:OnFrame(4.1)
assert(select(3,popup()):find('Right to left: ships',1,true) and navalImage.uv[1]<openBox[1],
    'the leftward pass holds before the recorded wheel badge')
local shipBox = navalImage.uv
direction:OnFrame(0.6)
assert(navalImage.uv[1]>shipBox[1] and navalImage.uv[2]==shipBox[2], 'show the ship result')
aircraft:HandleEvent({Type='ButtonPress'})
local _, aircraftImage, aircraftText=popup()
assert(left.saved=='air' and navalPanel.destroyed and direction.awake and aircraftImage.texture==image.texture
    and aircraftText:find('Right to left: aircraft',1,true), 'switching back restores the matching aircraft pass')
priority:HandleEvent({Type='ButtonPress'})
local _, allImage, allHelp = popup()
assert(method.saved=='direction' and landFirst.saved==false and not priority.painted
    and allHelp:find('Drag right to select all',1,true) and allImage.texture:find('box-all-demo.png',1,true)
    and allHelp:find('Right to left: aircraft',1,true))
ships:HandleEvent({Type='ButtonPress'})
assert(select(3,popup()):find('Right to left: ships',1,true))
direction:OnFrame(1.5)
assert(select(3,popup()):find('Left to right: all unit types',1,true))
wheel:HandleEvent({Type='MouseEnter'})
wheel:OnFrame(0.3)
local _, neutralImage, allWheel, neutralBadge = popup()
assert(allWheel:find('No scrolling: all unit types',1,true) and neutralBadge.uv[1]==0.75
    and neutralImage.texture==allImage.texture, 'priority off shows all types with the neutral badge')
wheel:OnFrame(2.5)
assert(neutralBadge.uv[1]==0.5 and select(3,popup()):find('Scroll up: aircraft',1,true))
wheel:OnFrame(2.5)
assert(neutralBadge.uv[1]==0 and select(3,popup()):find('Scroll down: ships',1,true))
standard:HandleEvent({Type='MouseEnter'})
standard:OnFrame(0.3)
assert(select(3,popup()):find('All unit types together',1,true) and select(2,popup()).texture==allImage.texture)
root.CloseHelp()
local refreshed = helpRefreshes
local retained
for fn in pairs(enabled.listeners) do retained=fn end
host:Destroy()
assert(root.destroyed, 'host destruction recursively destroys settings')
for _, o in ipairs(all) do assert(next(o.listeners)==nil, 'destroy removes listener') end
label.SetText=function() error('destroyed control accessed') end
retained()
assert(#warnings >= 3, 'save failures logged')
helpEnabled=false
local oldCore = env.Create(control(), {scale=1}, api, settings)
assert(oldCore and helpRefreshes == refreshed, 'settings still mount with older Core lacking help')
oldCore:Destroy()
for _, oldMethod in ipairs({'priority','wheel','direction'}) do
    method.value, method.saved = oldMethod, oldMethod
    landFirst.value, landFirst.saved = 'legacy', 'legacy'
    local savedCount = flushes
    local page = env.Create(control(), {scale=1}, api, settings)
    local toggle, normal, scroll
    for _, c in ipairs(page.children) do
        if c.y==600 then toggle=c end
        if c.y==472 then normal=c end
        if c.y==516 and c.x==0 then scroll=c end
    end
    assert(toggle.painted and flushes==savedCount, 'legacy filters retain land priority without writing on mount')
    if oldMethod=='priority' then
        assert(normal.children[1].color=='selected', 'old standalone priority maps to Standard')
        scroll:HandleEvent({Type='ButtonPress'})
    else
        normal:HandleEvent({Type='ButtonPress'})
    end
    assert(landFirst.saved==true and toggle.painted, 'editing the method keeps inherited priority')
    page:Destroy()
end
engineerChoice:Set('legacy')
factoryChoice:Set('legacy')
engineer:Set('invalid')
factory:Set('shift_ctrl')
local legacyRoot = env.Create(control(), {scale=1}, api, settings)
local factoryAction, currentChord
for _, c in ipairs(legacyRoot.children) do
    if c.y == 756 and c.HandleEvent then factoryAction=c end
    if c.y == 800 and c.x == 260 and c.HandleEvent then currentChord=c end
end
assert(factoryAction and currentChord, 'legacy factory action and displayed chord are available')
factoryAction:HandleEvent({Type='ButtonPress'})
currentChord:HandleEvent({Type='ButtonPress'})
assert(factoryChoice.saved == 'shift_ctrl' and engineer.value == 'invalid' and engineerChoice.value == 'legacy',
    'confirming a blocked legacy chord saves an override without rewriting the malformed sibling')
legacyRoot:Destroy()
assert(defaults.selectionSkipAssist == false and defaults.selectionSkipAssistEngineers == false
    and defaults.selectionSkipAssistFactories == true and defaults.selectionFilterAssistFactories == false
    and defaults.selectionLandModifier == 'none' and defaults.selectionAirModifier == 'none'
    and defaults.selectionNavalModifier == 'none', 'filter defaults are disabled')
print('PASS: QoL smart settings grid, conflicts, persistence, rollback, localization and cleanup')
