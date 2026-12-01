table.getn = function(value) return #value end
local moduleDefinition, dictionary, features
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
local environment = setmetatable({
    ReUI = {
        Require = function() end,
        Options = {OptionValue=function() return {} end, Mods={ClaretQoL={fpsLimit={},startupFactory={}}}},
        ClaretCore = {
            HasCapability = function(name) return name == 'module_registry_v1' end,
            APIv1 = api,
        },
    },
    import = function(path)
        if path == '/mods/ClaretCore/modules/OfficialModules.lua' then return official end
        if path == '/mods/ClaretQoL/modules/MixedEngineerAssist.lua' then return {Install=function() end} end
        if path == '/mods/ClaretQoL/modules/StartupFactory.lua' then
            return {Install=function() return function() end end}
        end
        assert(path == '/mods/ClaretQoL/modules/Localization.lua', 'only localization loads at registration')
        local env = setmetatable({}, {__index=_G})
        assert(loadfile('../mods/ClaretQoL/modules/Localization.lua', 't', env))()
        return env
    end,
    WARN = function(message) error(message) end,
    LOG = function() end,
}, {__index=_G})
local mod = setmetatable({}, {__index=environment})
assert(loadfile('../mods/ClaretQoL/Main.lua', 't', mod))()
local result = mod.Main(false)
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
local function control()
    local value = {Depth={Set=function() end}}
    value.DisableHitTest = function() end
    value.SetSolidColor = function() end
    value.Destroy = function(self) self.destroyed = true end
    table.insert(groups, value)
    return value
end
local settingsEnv = setmetatable({
    ReUI = {UI={FloorLayouter=function()
        return function()
            local chain = {}
            chain.Fill=function() return chain end
            chain.AtLeftTopIn=function() return chain end
            chain.Width=function() return chain end
            chain.Height=function() return chain end
            return chain
        end
    end}},
    import = function(path)
        if path == '/mods/ClaretQoL/modules/FpsRate.lua' then
            local rate = setmetatable({}, {__index=_G})
            assert(loadfile('../mods/ClaretQoL/modules/FpsRate.lua', 't', rate))()
            return rate
        end
        if path == '/lua/maui/group.lua' then return {Group=function() return control() end} end
        if path == '/lua/maui/bitmap.lua' then return {Bitmap=function() return control() end} end
        if path == '/lua/maui/layouthelpers.lua' then return {GetPixelScaleFactor=function() return 1 end} end
        if path == '/mods/ClaretCore/modules/Theme.lua' then
            return {SettingsSwitch=function() return function() end end, Outline=function() end}
        end
        if path == '/lua/ui/uiutil.lua' then return {CreateText=function(_, text)
            local item = control()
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
local width,height
local page = settingsEnv.Create(control(), {scale=1,setSize=function(w,h) width=w;height=h end}, {
    GetTheme=function() return {Metrics={text=16}, Fonts={body='font'}, Colors={text='color'}} end,
    Localization={Text=function(key) return dictionary[language][string.sub(key, 11)] end},
}, {fpsLimit=fps,fpsRate=rate,startupFactory=fps,mixedEngineerAssist=fps})
assert(labels[1].text == dictionary.en.roster, 'mounted page initially displays English')
page.AfterParentShow()
assert(width == 384 and height == 232, 'QoL settings fit five compact cards')
local help = groups[14]
local nextPopup = #groups + 1
assert(#labels == 6, 'custom help does not create text before hover')
help:HandleEvent({Type='MouseEnter'})
local helpPopup = groups[nextPopup]
assert(helpPopup and labels[7].text == dictionary.en.mixed_help_title
    and labels[11].text == dictionary.en.mixed_help_target, 'warning precedes the description in the custom popup')
assert(help:HandleEvent({Type='ButtonPress'}), 'warning click does not toggle the setting')
help:HandleEvent({Type='MouseExit'})
assert(helpPopup.destroyed, 'warning popup is destroyed on exit')
language = 'ru'
width,height=nil,nil
page.OnLanguageChanged()
assert(width == 384 and height == 232, 'language refresh keeps QoL panel compact')
assert(labels[1].text == dictionary.ru.roster,
    'mounted page refreshes all text in Russian')
nextPopup = #groups + 1
help:HandleEvent({Type='MouseEnter'})
local rebuilt = groups[nextPopup]
assert(rebuilt and rebuilt ~= helpPopup and labels[12].text == dictionary.ru.mixed_help_title,
    'next hover creates a new popup in the current language')
page:OnHide(true)
assert(rebuilt.destroyed, 'warning popup is destroyed when the page hides')
local option = {value=false, OnChanged={Add=function() end, Remove=function() end}}
option.Get=function(self) return self.value end
option.Set=function(self, value) self.value=value end
option.Save=function() end
local beforeGroups=table.getn(groups)
settingsEnv.Create(control(), {scale=1}, {
    GetTheme=function() return {Metrics={text=16}, Fonts={body='font'}, Colors={text='color'}} end,
    Localization={Text=function(key) return dictionary[language][string.sub(key, 11)] end},
}, {instantAssist=option, fpsLimit=fps,fpsRate=rate,startupFactory=fps,mixedEngineerAssist=fps}, true)
local row=groups[beforeGroups+3]
assert(type(row.HandleEvent) == 'function', 'available setting mounts a clickable switch')
row:HandleEvent({Type='ButtonPress'})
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
beforeGroups=table.getn(groups)
settingsEnv.Create(control(), {scale=1}, {
    GetTheme=function() return {Metrics={text=16}, Fonts={body='font'}, Colors={text='color'}} end,
    Localization={Text=function(key) return dictionary[language][string.sub(key, 11)] end},
}, {fpsLimit=enabled, fpsRate=selected, startupFactory=fps,mixedEngineerAssist=fps})
local fpsRow = groups[beforeGroups+7]
local valueLabel = groups[beforeGroups+9]
assert(valueLabel.text == 'Выкл.  >', 'FPS selector displays localized off state')
fpsRow:HandleEvent({Type='ButtonPress'})
assert(enabled.value and selected.value==90 and valueLabel.text=='90 FPS  >', 'off to 90')
fpsRow:HandleEvent({Type='ButtonPress'})
assert(selected.value==120 and valueLabel.text=='120 FPS  >', '90 to 120')
fpsRow:HandleEvent({Type='ButtonPress'})
assert(selected.value==144 and valueLabel.text=='144 FPS  >', '120 to 144')
fpsRow:HandleEvent({Type='ButtonPress'})
assert(not enabled.value and valueLabel.text=='Выкл.  >', '144 to off')
failFlush=true
fpsRow:HandleEvent({Type='ButtonPress'})
assert(not enabled.value and selected.value==144 and valueLabel.text=='Выкл.  >',
    'failed enable restores both options and visible state')
selected.failSave=true
fpsRow:HandleEvent({Type='ButtonPress'})
assert(not enabled.value and selected.value==144, 'failed rate save restores previous values')
enabled.failSave=true
fpsRow:HandleEvent({Type='ButtonPress'})
assert(not enabled.value and selected.value==144, 'failed enable save restores both values')
fpsRow:HandleEvent({Type='ButtonPress'})
assert(enabled.value and selected.value==90, 'enable before rate failure')
failFlush=true
fpsRow:HandleEvent({Type='ButtonPress'})
assert(enabled.value and selected.value==90, 'failed rate flush restores rate')
fpsRow:HandleEvent({Type='ButtonPress'})
fpsRow:HandleEvent({Type='ButtonPress'})
local rateSaves=selected.saves
failFlush=true
fpsRow:HandleEvent({Type='ButtonPress'})
assert(enabled.value and selected.value==144 and selected.saves==rateSaves,
    'failed disable restores only the touched option')
enabled.value=false
selected.failSaves=2
local beforeFlush=flushes
fpsRow:HandleEvent({Type='ButtonPress'})
assert(flushes==beforeFlush, 'failed restoration does not flush partially restored settings')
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
mod.Main(false)
assert(not features['claretqol.instant_assist'] and not features['claretqol.ctrl_lock'],
    'sparse roster with conflicts blocks both listener registrations')
_G.__active_mods = {}
mod.Main(true)
assert(not features['claretqol.instant_assist'] and not features['claretqol.ctrl_lock'],
    'replay does not register gameplay listeners')
_G.__active_mods = savedRoster
print('PASS: QoL registration, bilingual status and independent component delegation')
