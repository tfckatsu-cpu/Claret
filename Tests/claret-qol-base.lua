table.getn = function(value) return #value end
local moduleDefinition, dictionary, features
local missingLockFilter, lockFilterWarning
local builderOption, builderProvider = {}, {}
local official = {RegisterQoL=function(definition) moduleDefinition=definition; return true end}
features = {}
local api = {
    Localization = {
        Register = function(namespace, strings)
            assert(namespace == 'claretqol', 'QoL localization namespace')
            dictionary = strings
            return true
        end,
        Text = function(key) return key end,
    },
    RegisterModule = function(definition)
        moduleDefinition = definition
        return true
    end,
    RegisterFeature = function(id, start, option)
        features[id] = {start=start, option=option}
        return true
    end,
}
local registeredBuilder
local environment = setmetatable({
    ReUI = {
        Require = function() end,
        Options = {OptionValue=function() return {} end,
             Mods={ClaretQoL={fpsLimit={},startupFactory={},builderEnabled=builderOption,selectionAssistStars={}}}},
        ClaretCore = {
            HasCapability = function(name) return name == 'module_registry_v1' end,
            APIv1 = api,
            RegisterSelectionPolicyV1 = function(policy) registeredBuilder = policy; return true end,
        },
    },
    import = function(path)
        if path == '/mods/ClaretCore/modules/OfficialModules.lua' then return official end
        if path == '/mods/ClaretQoL/modules/MixedEngineerAssist.lua' then return {Install=function() return function() end end} end
        if path == '/mods/ClaretQoL/modules/StartupFactory.lua' then
            return {Install=function() return function() end end}
        end
        if path == '/mods/ClaretQoL/modules/SelectionLockFilter.lua' then
            if missingLockFilter then error('optional filter load fault') end
            local env = setmetatable({}, {__index=_G})
            assert(loadfile('..' .. path, 't', env))()
            return env
        end
        if path == '/mods/ClaretQoL/modules/SmartSelectionPolicy.lua' then
            return {CreateBuilder=function(getOptions, key)
                assert(type(getOptions) == 'function' and type(key) == 'function')
                builderProvider.Ready = function() return getOptions().builderEnabled == builderOption and key(16) end
                return builderProvider
            end}
        end
        assert(path == '/mods/ClaretQoL/modules/Localization.lua', 'only expected modules load at registration')
        local env = setmetatable({}, {__index=_G})
        assert(loadfile('../mods/ClaretQoL/modules/Localization.lua', 't', env))()
        return env
    end,
    WARN = function(message)
        if not string.find(message, 'Selection lock filter unavailable', 1, true) then error(message) end
        lockFilterWarning = message
    end,
    LOG = function() end,
    IsKeyDown = function(code) return code == 16 end,
}, {__index=_G})
local mod = setmetatable({}, {__index=environment})
assert(loadfile('../mods/ClaretQoL/Main.lua', 't', mod))()
local result = mod.Main(false)
assert(registeredBuilder == builderProvider, 'QoL hands the same builder to Core without Hotbuild')
assert(result.BuilderSelectionV1 == builderProvider, 'builder provider is exported in gameplay')
assert(result.BuilderSelectionV1.Ready(), 'export uses the live options and native key reader')
local filter = result.SelectionLockFilterV1
local function locked(unit, army)
    assert(army == 3)
    return unit == 'locked'
end
local original = {'first', 'locked', 'last'}
local mixed = filter(original, locked, 3)
assert(#mixed == 2 and mixed[1] == 'first' and mixed[2] == 'last' and original[2] == 'locked')
assert(filter({'locked', 'locked'}, locked, 3) == nil and filter({'first'}, locked, 3) == nil
    and filter({}, locked, 3) == nil, 'only a mixed roster is pruned')
assert(moduleDefinition.title == 'QoL' and type(moduleDefinition.inline) == 'function',
    'QoL registers an official settings section without creating controls')
for key, value in pairs(dictionary.en) do
    assert(type(value) == 'string' and type(dictionary.ru[key]) == 'string',
        'each English localization key has a Russian translation')
end
for key in pairs(dictionary.ru) do
    assert(dictionary.en[key], 'Russian localization has no extra keys')
end
 assert(features['claretqol.fps_limit'], 'FPS component is registered')
assert(features['claretqol.assist_stars'].option == environment.ReUI.Options.Mods.ClaretQoL.selectionAssistStars,
    'one option controls the assist star component')
local startA, startB = function() end, function() end
local optionA, optionB = {}, {}
assert(result.RegisterComponent('a', startA, optionA), 'first component registers')
assert(result.RegisterComponent('b', startB, optionB), 'second component registers')
assert(features['claretqol.a'].start == startA and features['claretqol.a'].option == optionA,
    'first component retains its own scope callback and option')
assert(features['claretqol.b'].start == startB and features['claretqol.b'].option == optionB,
    'second component retains its own scope callback and option')
assert(not result.RegisterComponent('', startA, optionA), 'empty component ID rejected')
local oldRegister = official.RegisterQoL
official.RegisterQoL = function() return false, 'collision' end
local loaded, failure = pcall(mod.Main, false)
assert(not loaded and string.find(failure, 'collision', 1, true),
    'mandatory registration failure aborts module loading')
official.RegisterQoL = oldRegister

local language = 'en'
local labels = {}
local groups = {}
local flushes = 0
local failFlush = false
local function control(parent)
    local value = {parent=parent, children={}, Depth={Set=function() end}}
    value.Left = function() return (parent and parent.Left() or 0) + (value.x or 0) end
    if parent then table.insert(parent.children, value) end
    value.DisableHitTest = function() end
    value.SetSolidColor = function() end
    value.Destroy = function(self)
        if self.destroyed then return end
        self.destroyed = true
        if self.OnDestroy then self:OnDestroy() end
        for _, child in ipairs(self.children) do child:Destroy() end
    end
    value.Show = function(self) self.hidden = false end
    value.Hide = function(self) self.hidden = true end
    table.insert(groups, value)
    return value
end
local function makeBadge(row, layout, textScale, spec, warning)
    local badge = control(row)
    badge.x, badge.y, badge.width, badge.height = spec.x, spec.y, 24, 24
    badge.glyph = warning and '!' or 'i'
    badge.spec = spec
    local popup, hovered, dead
    local function close()
        hovered = false
        if popup then popup:Destroy(); popup = nil end
    end
    local function open()
        local title, body = spec.text()
        popup = control(badge)
        popup.anchor, popup.x, popup.width, popup.height = row, spec.popupX, spec.popupWidth, 64
        popup.y = spec.popupBottom and math.min(spec.popupY, spec.popupBottom - popup.height) or spec.popupY
        popup.bottom = spec.popupBottom
        local heading, description = control(popup), control(popup)
        heading.text, description.text = title, body
        table.insert(labels, heading)
        table.insert(labels, description)
    end
    badge.HandleEvent = function(_, event)
        if event.Type == 'MouseEnter' and not hovered and not dead then
            hovered = true
            open()
        elseif event.Type == 'MouseExit' then
            close()
        elseif event.Type == 'ButtonPress' or event.Type == 'ButtonRelease' then
            return true
        end
        return false
    end
    badge.OnDestroy = function() dead, hovered, popup = true, false, nil end
    return {
        Close=close,
        Refresh=function()
            if hovered and not dead then
                if popup then popup:Destroy(); popup = nil end
                open()
            end
        end,
    }
end
local themeModule = {
    SettingsSwitch=function(row, _, width, height)
        row.switchWidth, row.switchHeight = width, height
        return function() end
    end,
    Outline=function() return function() end end,
}
local function setBadgeMode(mode)
    themeModule.HelpBadge = mode ~= 'none' and function(row, layout, scale, spec)
        return makeBadge(row, layout, scale, spec, true)
    end or nil
    themeModule.InfoBadge = mode == 'all' and function(row, layout, scale, spec)
        return makeBadge(row, layout, scale, spec, false)
    end or nil
end
setBadgeMode('all')
local markerScale = {}
local markerContent
local settingsEnv = setmetatable({
    ReUI = {ClaretUI={MarkerScalePageV1=true}, UI={FloorLayouter=function(scale)
        return setmetatable({ScaleNumber=function(_, n) return math.floor(n * scale) end}, {__call=function(_, control)
            local chain = {}
            chain.Fill=function() return chain end
            chain.AtLeftTopIn=function(_, parent, x, y) control.x=x; control.y=y; return chain end
            chain.AtCenterIn=function() return chain end
            chain.Width=function(_, width) control.width=width; return chain end
            chain.Height=function(_, height) control.height=height; return chain end
            return chain
        end})
    end}},
    import = function(path)
        if path == '/mods/ClaretQoL/modules/SmartSelectionSettings.lua' then
            return {Create=function(parent, layout, pageApi)
                local item = control(parent)
                local key = 'builder_host'
                 item.text = pageApi.Localization.Text('claretqol.' .. key)
                 item.CloseHelp = function() item.helpClosed = true end
                item.SetColor = function() end
                item.SetText = function(self, value) self.text = value end
                item.OnLanguageChanged = function()
                     item:SetText(pageApi.Localization.Text('claretqol.' .. key))
                end
                table.insert(labels, item)
                return item
            end}
        end
        if path == '/mods/ClaretQoL/modules/MarkerScaleSettings.lua' then
            return {Create=function(parent, layout, pageApi, scaleOption, lockScale)
                assert(scaleOption == markerScale, 'pass the saved assist marker scale to the fallback page')
                local item = control(parent)
                markerContent = item
                item.CloseHelp = function() item.helpClosed = true end
                item.OnLanguageChanged = function() end
                return item
            end}
        end
        if path == '/mods/ClaretQoL/modules/FpsRate.lua' then
            local rate = setmetatable({}, {__index=_G})
            assert(loadfile('../mods/ClaretQoL/modules/FpsRate.lua', 't', rate))()
            return rate
        end
        if path == '/lua/maui/group.lua' then return {Group=function(parent) return control(parent) end} end
        if path == '/lua/maui/bitmap.lua' then return {Bitmap=function(parent) return control(parent) end} end
        if path == '/lua/maui/layouthelpers.lua' then return {GetPixelScaleFactor=function() return 1 end} end
        if path == '/mods/ClaretCore/modules/Theme.lua' then
            return themeModule
        end
        if path == '/lua/ui/uiutil.lua' then return {CreateText=function(parent, text)
            local item = control(parent)
            item.text = text
            item.SetColor = function() end
            item.SetText = function(self, value) self.text = value end
            table.insert(labels, item)
            return item
        end} end
        error('unexpected settings import ' .. path)
    end,
    SavePreferences=function()
        flushes=flushes+1
        if failFlush then failFlush=false; error('flush failed') end
    end,
    WARN=function() end,
}, {__index=_G})
assert(loadfile('../mods/ClaretQoL/modules/Settings.lua', 't', settingsEnv))()
local fps = {Get=function() return false end, OnChanged={Add=function() end,Remove=function() end}}
local rate = {Get=function() return 144 end, OnChanged={Add=function() end,Remove=function() end}}
local function theme()
    return {Metrics={text=16,heading=18,secondaryText=14,launcherText=18}, Fonts={body='font',heading='heading'}, Colors={text='color'}}
end
local width,height,split
local function label(text, ancestor)
    for _, item in ipairs(labels) do
        local node = item
        while node and node ~= ancestor do node = node.parent end
        if not item.destroyed and node and item.text == text then return item end
    end
end
local function child(parent, x, y)
    for _, item in ipairs(parent.children) do
        if not item.destroyed and item.x == x and item.y == y then return item end
    end
end
local function nav(root, name)
    return assert(label(dictionary[language][name], root), 'navigation label ' .. name).parent
end
local function detail(root)
    return child(root, 240, 0)
end
local function generalContent(root)
    local d = assert(detail(root), 'detail mounted')
    return assert(child(d, 0, 68), 'general content mounted')
end
local page = settingsEnv.Create(control(), {scale=1,setSize=function(w,h,s) width=w;height=h;split=s end}, {
    GetTheme=theme,
    Localization={Text=function(key) return dictionary[language][string.sub(key, 11)] end},
}, {fpsLimit=fps,fpsRate=rate,startupFactory=fps,mixedEngineerAssist=fps})
local general, smart = nav(page, 'general'), nav(page, 'smart_selection')
assert(not detail(page) and not label(dictionary.en.roster, page)
    and not label(dictionary.en.builder_host, page), 'collapsed page creates no detail or inactive content')
page.AfterParentShow()
assert(width == 224 and height == 88 and not label(dictionary.en.marker_scale, page),
    'the UI marker page leaves only two QoL categories')
general:HandleEvent({Type='ButtonPress'})
assert(width == 664 and height == 300 and split.split == 232 and split.left == 88 and split.right == 300,
    'General expands to fit five compact cards with split hit area')
local firstDetail, generalPage = detail(page), generalContent(page)
local roster = assert(label(dictionary.en.roster, generalPage))
assert(label(dictionary.en.general, firstDetail) and not label(dictionary.en.builder_host, page),
    'General alone shows its title and settings')
assert(firstDetail.width == 424 and generalPage.width == 424, 'General detail and content are 424 wide')
local keys = {'assist', 'ctrl', 'fps', 'startup', 'mixed_test'}
local helps = {'assist_help', 'ctrl_help', 'fps_help', 'startup_help', 'mixed_test_help'}
local rowLabels = {'roster', 'ctrl_roster', 'fps', 'startup', 'mixed_test'}
local rowBadges = {}
for index, key in ipairs(keys) do
    local row = assert(label(dictionary.en[rowLabels[index]], generalPage), 'row ' .. key).parent
    local badge = assert(child(row, 384, 8), 'badge for ' .. key)
    rowBadges[index] = badge
    assert(row.width == 424 and badge.width == 24 and badge.height == 24,
        'card and badge geometry for ' .. key)
    assert(badge.glyph == (index == 5 and '!' or 'i'), 'badge variant for ' .. key)
    assert(badge.spec.popupX == 8 and badge.spec.popupWidth == 368
        and type(badge.spec.popupY) == 'number' and type(badge.spec.popupBottom) == 'number',
        'row-relative bounded popup geometry for ' .. key)
    if row.switchWidth then
        assert(badge.x >= row.switchWidth, 'badge does not overlap switch hit area')
    end
    assert(not label(dictionary.en[helps[index]], generalPage), 'help is lazy for ' .. key)
    local before = flushes
    assert(badge:HandleEvent({Type='ButtonPress'}) and badge:HandleEvent({Type='ButtonRelease'})
        and flushes == before, 'badge clicks are consumed without saving')
    badge:HandleEvent({Type='MouseEnter'})
    local title = assert(label(dictionary.en[key], badge), 'localized title for ' .. key)
    local popup = title.parent
    assert(popup.anchor == row and popup.x == 8 and popup.width == 368
        and popup.y == math.min(badge.spec.popupY, badge.spec.popupBottom - popup.height)
        and popup.bottom == badge.spec.popupBottom
        and label(dictionary.en[helps[index]], popup), 'popup title, body and row anchor for ' .. key)
    badge:HandleEvent({Type='MouseExit'})
    assert(popup.destroyed, 'popup dismissed on exit for ' .. key)
end
local fpsRowGeometry = assert(label(dictionary.en.fps, generalPage)).parent
for _, value in ipairs({dictionary.en.fps_off, '90', '120', '144'}) do
    local button = assert(label(value, fpsRowGeometry)).parent
    assert(button.x + button.width <= rowBadges[3].x, 'FPS selector does not overlap badge')
end
local help = rowBadges[5]
help:HandleEvent({Type='MouseEnter'})
local helpPopup = assert(label(dictionary.en.mixed_test_help, help)).parent
language = 'ru'
width,height=nil,nil
page.OnLanguageChanged()
assert(width == 664 and height == 300, 'language refresh keeps expanded QoL panel fitted')
assert(roster.text == dictionary.ru.roster and nav(page, 'general') == general
    and nav(page, 'smart_selection') == smart and label(dictionary.ru.general, firstDetail),
    'mounted page refreshes all text in Russian')
local rebuilt = assert(label(dictionary.ru.mixed_test_help, help)).parent
assert(helpPopup.destroyed and rebuilt ~= helpPopup and label(dictionary.ru.mixed_test, rebuilt),
    'refresh retains hover and rebuilds localized popup')
page.BeforeParentHide()
assert(rebuilt.destroyed and not generalPage.destroyed and detail(page) == firstDetail,
    'hiding host closes popup while retaining General page')
help:HandleEvent({Type='MouseEnter'})
rebuilt = assert(label(dictionary.ru.mixed_test_help, help)).parent
smart:HandleEvent({Type='ButtonPress'})
assert(rebuilt.destroyed and firstDetail.destroyed and generalPage.destroyed and roster.destroyed and help.destroyed,
    'switching pages recursively destroys general controls and open popup')
assert(width == 624 and height == 920 and split.left == 88 and split.right == 920,
    'Smart Selection fits its settings detail and split hit area')
local smartDetail = assert(detail(page))
local smartContent = assert(child(smartDetail, 0, 36))
assert(smartDetail ~= firstDetail and label(dictionary.ru.smart_selection, smartDetail)
    and smartContent.text == dictionary.ru.builder_host and not label(dictionary.ru.roster, page),
    'only fresh Smart Selection content is mounted in current language')
page.BeforeParentHide()
assert(smartContent.helpClosed and not smartContent.destroyed, 'hiding the host dismisses help without losing page state')
smart:HandleEvent({Type='ButtonPress'})
assert(smartDetail.destroyed and smartContent.destroyed and not detail(page)
    and width == 224 and height == 88, 'clicking selected category destroys detail')
general:HandleEvent({Type='ButtonPress'})
assert(generalContent(page) ~= generalPage and label(dictionary.ru.roster, page)
    and not label(dictionary.ru.builder_host, page) and height == 300, 'General remounts in current language')
for _, mode in ipairs({'warning', 'none'}) do
    settingsEnv.ReUI.ClaretUI = nil
    setBadgeMode(mode)
    local oldPage = settingsEnv.Create(control(), {scale=1,setSize=function() end}, {
        GetTheme=theme,
        Localization={Text=function(key) return dictionary[language][string.sub(key, 11)] end},
    }, {fpsLimit=fps,fpsRate=rate,startupFactory=fps,mixedEngineerAssist=fps,selectionAssistStarScale=markerScale})
    local markerButton = nav(oldPage, 'marker_scale')
    markerContent = nil
    markerButton:HandleEvent({Type='ButtonPress'})
    local mountedMarker = assert(markerContent, 'QoL mounts the marker fallback without the UI page')
    assert(mountedMarker.parent == detail(oldPage))
    oldPage.BeforeParentHide()
    assert(mountedMarker.helpClosed and not mountedMarker.destroyed, 'marker help closes without losing the page')
    nav(oldPage, 'general'):HandleEvent({Type='ButtonPress'})
    assert(mountedMarker.destroyed, 'switching from the marker page destroys its controls')
    local content = assert(generalContent(oldPage), 'General mounts with older Core ' .. mode)
    for index, key in ipairs(rowLabels) do
        local row = assert(label(dictionary.ru[key], content), 'older Core row ' .. key).parent
        local badge = child(row, 384, 8)
        if mode == 'warning' and index == 5 then
            assert(badge and badge.glyph == '!', 'older Core keeps warning badge')
        else
            assert(not badge, 'older Core does not fabricate unavailable badges')
        end
    end
    if mode == 'none' then
        assert(label(dictionary.ru.mixed_help_hotbuild, content), 'translated warning fallback is visible')
    end
    oldPage:Destroy()
end
setBadgeMode('all')
local option = {value=false, OnChanged={Add=function() end, Remove=function() end}}
option.Get=function(self) return self.value end
option.Set=function(self, value) self.value=value end
option.Save=function() end
local assistPage = settingsEnv.Create(control(), {scale=1,setSize=function() end}, {
    GetTheme=theme,
    Localization={Text=function(key) return dictionary[language][string.sub(key, 11)] end},
}, {instantAssist=option, fpsLimit=fps,fpsRate=rate,startupFactory=fps,mixedEngineerAssist=fps}, true)
nav(assistPage, 'general'):HandleEvent({Type='ButtonPress'})
local row=assert(label(dictionary.ru.assist, generalContent(assistPage))).parent
assert(type(row.HandleEvent) == 'function', 'available setting mounts a clickable switch')
assert(row:HandleEvent({Type='ButtonPress', MouseX=row.Left()+384})
    and row:HandleEvent({Type='ButtonRelease', MouseX=row.Left()+415})
    and not option.value and flushes == 0, 'blank help gutter cannot toggle a setting')
row:HandleEvent({Type='ButtonPress', MouseX=row.Left()+383})
assert(option.value and flushes == 1, 'enabling flushes preferences')
row:HandleEvent({Type='ButtonPress'})
assert(not option.value and flushes == 2, 'disabling flushes preferences')
failFlush=true
row:HandleEvent({Type='ButtonPress'})
assert(not option.value and flushes == 4, 'failed save rolls the option back and flushes restoration')
local function reactive(initial)
    local obj = {value=initial, listeners={}, saves=0}
    obj.OnChanged = {
        Add=function(_, fn) obj.listeners[fn]=true end,
        Remove=function(_, fn) obj.listeners[fn]=nil end,
    }
    function obj:Get() return self.value end
    function obj:Set(value)
        self.value=value
        for fn in pairs(self.listeners) do fn(self,value) end
    end
    function obj:Save()
        self.saves=self.saves+1
        if self.failSave then self.failSave=false; error('save failed') end
        if self.failSaves and self.failSaves > 0 then self.failSaves=self.failSaves-1; error('save failed') end
    end
    return obj
end
local enabled, selected = reactive(false), reactive(144)
local fpsPage = settingsEnv.Create(control(), {scale=1,setSize=function() end}, {
    GetTheme=theme,
    Localization={Text=function(key) return dictionary[language][string.sub(key, 11)] end},
}, {fpsLimit=enabled, fpsRate=selected, startupFactory=fps,mixedEngineerAssist=fps})
assert(next(enabled.listeners)==nil and next(selected.listeners)==nil, 'collapsed FPS options have no listeners')
nav(fpsPage, 'general'):HandleEvent({Type='ButtonPress'})
local fpsRow = assert(label(dictionary.ru.fps, generalContent(fpsPage))).parent
local valueLabel = assert(label(dictionary.ru.fps_off, fpsRow))
local off = valueLabel.parent
local n90 = assert(label('90', fpsRow)).parent
local n120 = assert(label('120', fpsRow)).parent
local n144 = assert(label('144', fpsRow)).parent
assert(valueLabel.text == 'Выкл.', 'FPS selector displays localized off state')
n90:HandleEvent({Type='ButtonPress'})
assert(enabled.value and selected.value==90, 'off to 90')
n120:HandleEvent({Type='ButtonPress'})
assert(selected.value==120, '90 to 120')
n144:HandleEvent({Type='ButtonPress'})
assert(selected.value==144, '120 to 144')
off:HandleEvent({Type='ButtonPress'})
assert(not enabled.value, '144 to off')
failFlush=true
n90:HandleEvent({Type='ButtonPress'})
assert(not enabled.value and selected.value==144 and valueLabel.text=='Выкл.',
    'failed enable restores both options and visible state')
selected.failSave=true
n90:HandleEvent({Type='ButtonPress'})
assert(not enabled.value and selected.value==144, 'failed rate save restores previous values')
enabled.failSave=true
n90:HandleEvent({Type='ButtonPress'})
assert(not enabled.value and selected.value==144, 'failed enable save restores both values')
n90:HandleEvent({Type='ButtonPress'})
assert(enabled.value and selected.value==90, 'enable before rate failure')
failFlush=true
n120:HandleEvent({Type='ButtonPress'})
assert(enabled.value and selected.value==90, 'failed rate flush restores rate')
n120:HandleEvent({Type='ButtonPress'})
n144:HandleEvent({Type='ButtonPress'})
local rateSaves=selected.saves
failFlush=true
off:HandleEvent({Type='ButtonPress'})
assert(enabled.value and selected.value==144 and selected.saves==rateSaves,
    'failed disable restores only the touched option')
enabled.value=false
selected.failSaves=2
local beforeFlush=flushes
n90:HandleEvent({Type='ButtonPress'})
assert(flushes==beforeFlush, 'failed restoration does not flush partially restored settings')
local oldFpsRow, oldValueLabel = fpsRow, valueLabel
local oldFpsDetail = detail(fpsPage)
nav(fpsPage, 'smart_selection'):HandleEvent({Type='ButtonPress'})
assert(oldFpsDetail.destroyed and oldFpsRow.destroyed and oldValueLabel.destroyed
    and next(enabled.listeners)==nil and next(selected.listeners)==nil,
    'navigation destroys FPS controls and removes their listeners')
language = 'en'
fpsPage.OnLanguageChanged()
nav(fpsPage, 'general'):HandleEvent({Type='ButtonPress'})
fpsRow = assert(label(dictionary.en.fps, generalContent(fpsPage))).parent
valueLabel = assert(label(dictionary.en.fps_off, fpsRow))
assert(fpsRow ~= oldFpsRow and next(enabled.listeners) and next(selected.listeners)
    and valueLabel.text == dictionary.en.fps_off, 'remount uses current options and language with fresh listeners')
local retained
for fn in pairs(enabled.listeners) do retained=fn end
enabled.OnChanged.Remove=function() error('remove failed') end
fpsRow:OnDestroy()
assert(next(selected.listeners)==nil, 'selector independently removes rate listener')
valueLabel.SetText=function() error('destroyed label accessed') end
retained()
local savedRoster = rawget(_G, '__active_mods')
_G.__active_mods = {[7]={uid='instant-assist-v01'}, [9]={uid='ctrl-v02'}}
features = {}
missingLockFilter = true
local noProvider = mod.Main(false)
assert(noProvider.SelectionLockFilterV1 == nil and type(noProvider.RegisterComponent) == 'function'
    and features['claretqol.fps_limit'] and lockFilterWarning,
    'optional filter failure does not abort QoL Main or its independent features')
missingLockFilter = false
assert(not features['claretqol.instant_assist'] and not features['claretqol.ctrl_lock'],
    'sparse roster with conflicts blocks both listener registrations')
_G.__active_mods = {}
local replay = mod.Main(true)
assert(replay.SelectionLockFilterV1 == nil and replay.BuilderSelectionV1 == nil,
    'replay never advertises selection filters')
assert(not features['claretqol.instant_assist'] and not features['claretqol.ctrl_lock'],
    'replay does not register gameplay listeners')
_G.__active_mods = savedRoster
print('PASS: QoL registration, bilingual status and independent component delegation')
