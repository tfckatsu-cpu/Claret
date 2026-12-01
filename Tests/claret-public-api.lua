-- Test the separately packaged example against the public v1 contract.
table.getn = table.getn or function(value) return #value end
local language = 'en'
local localization = {GetLanguage=function() return language end, Fold=string.lower, Text=function(key) return key end}
local locModule = setmetatable({WARN=function(message) error(message) end}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/PublicLocalization.lua', 't', locModule))()
local notifications = 0
local public = locModule.Create(localization, function() notifications=notifications+1 end)
assert(not public.Register('core', {en={},ru={}}), 'official namespaces must be reserved')
assert(not public.Register('broken', {en={ok='Good',bad=2},ru={}}), 'invalid batch must fail')
assert(public.Text('broken.ok')==nil, 'invalid batch must leave no partial strings')
assert(public.Register('test', {en={title='Original'},ru={title='Оригинал'}}), 'valid strings register')
assert(not public.Register('test', {en={title='Overwrite'},ru={}}), 'namespace cannot be overwritten')
assert(public.Text('test.title')=='Original', 'duplicate cannot replace existing text')
local registryModule=setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/ModuleRegistry.lua', 't', registryModule))()
local registry=registryModule.Create(localization, function(message) error(message) end, public)
local pageText
local function control()
    return {Depth=setmetatable({Set=function() end},{__call=function() return 0 end}),
        SetColor=function() end, SetText=function(_,value) pageText=value end}
end
local api={
    Localization=public,
    RegisterModule=function(definition) return registry:Register(definition) end,
    GetTheme=function() return {Metrics={text=16},Fonts={body='font'},Colors={text='white'}} end,
}
local env=setmetatable({
    ReUI={Require=function() end, ClaretCore={APIv1=api,HasCapability=function(name) return name=='module_registry_v1' end},
        UI={FloorLayouter=function()
            return function()
                return {Fill=function(self) return self end,AtLeftTopIn=function(self) return self end}
            end
        end}},
    WARN=function(message) error(message) end,
    import=function(path)
        if path=='/lua/maui/group.lua' then return {Group=control} end
        if path=='/lua/ui/uiutil.lua' then return {CreateText=function(_,text) pageText=text; return control() end} end
        if path=='/lua/maui/layouthelpers.lua' then return {GetPixelScaleFactor=function() return 1 end} end
        error('Unexpected import: '..path)
    end,
}, {__index=_G})
assert(loadfile('Tests/fixtures/ClaretExampleExtension/Main.lua','t',env))()
env.Main(false)
local entry=registry:Get('example.extension')
assert(entry and registry:Title('example.extension')=='Example extension', 'independent mod registers a tile')
local page=entry.definition.inline(control(),{scale=1})
assert(pageText=='Hello from a separate mod.', 'sample page renders its local text')
language='ru'
page.OnLanguageChanged()
assert(pageText=='Привет от отдельного мода.', 'sample page responds to language changes')
assert(registry:Title('example.extension')=='Пример расширения', 'tile uses isolated localized title')
assert(not registry:Register({id='claret.hotbuild',title='Fake'}), 'public modules cannot occupy official IDs')
assert(not registry:Register({id='example.extension',title='Again'}), 'duplicate ID must fail')
assert(not registry:Register({id='other',title='Other',priority=100}), 'module cannot set priority')
assert(not registry:Register({id='bad.list',title='Bad',toggles=true}), 'invalid nested descriptors are rejected')
local option={Get=function() return true end,Set=function() end,Save=function() end,
    OnChanged={Add=function() end,Remove=function() end}}
local descriptor={id='copy.test',title='Copy',toggles={{label='Original',option=option}}}
assert(registry:Register(descriptor), 'valid settings descriptors are accepted')
descriptor.toggles[1].label='Changed'
descriptor.toggles[1].option=nil
assert(registry:Get('copy.test').definition.toggles[1].label=='Original'
    and registry:Get('copy.test').definition.toggles[1].option==option,
    'descriptor structure is copied while the option remains live')
assert(notifications==2, 'only valid string batches publish a change')
public.Destroy()
assert(not public.Register('later',{en={},ru={}}), 'disposed localization rejects registration')
print('PASS: isolated v1 localization and standalone extension')
