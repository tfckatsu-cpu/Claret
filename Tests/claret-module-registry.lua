-- Registration is independent of the game UI and must not depend on load order.
table.getn = table.getn or function(value) return #value end
local env = setmetatable({}, {__index = _G})
assert(loadfile('../mods/ClaretCore/modules/ModuleRegistry.lua', 't', env))()
local localization = {
    Text = function(key) return key end,
    Fold = function(value) return string.lower(value) end,
}
local integration = setmetatable({}, {__index = _G})
assert(loadfile('../mods/ClaretCore/modules/OfficialModules.lua', 't', integration))()
local integrationRegistry = env.Create(localization, function(message) error(message) end)
local owner = assert(integration.Bind(function(definition)
    return integrationRegistry:RegisterOfficial(definition)
end, function() return true end))
assert(integration.RegisterCinema({title='Cinema'}))
assert(integration.RegisterQoL({title='QoL'}))
local integrated = integrationRegistry:List()
assert(integrated[1].definition.id == 'claret.qol' and integrated[1].kind == 'official'
    and integrated[2].definition.id == 'claret.cinema', 'QoL precedes Cinema as an official module')
integration.Unbind(owner)
integrationRegistry:Destroy()
local function run(order)
    local warnings = {}
    local registry = env.Create(localization, function(message) warnings[#warnings + 1] = message end)
    local callbacks = 0
    registry:OnChanged(function() callbacks = callbacks + 1 end)
    for _, entry in ipairs(order) do
        local ok, message
        if entry.official then ok, message = registry:RegisterOfficial(entry)
        else ok, message = registry:Register(entry) end
        assert(ok, tostring(message))
    end
    local result = {}
    for _, entry in ipairs(registry:List()) do result[#result + 1] = entry.definition.id end
    assert(callbacks == #order, 'successful registrations must notify listeners')
    assert(not registry:Register({id='claret.ui', title='Impostor'}), 'reserved ID must be rejected')
    assert(not registry:Register({id='other', title='Other', priority=1}), 'extension cannot supply priority')
    assert(not registry:Register({id='ui', title='Duplicate'}), 'duplicate legacy ID must be rejected')
    assert(not registry:RegisterOfficial({id='claret.fake', title='Fake'}), 'unknown official ID must be rejected')
    registry:Destroy()
    assert(not registry:Register({id='after', title='After'}), 'disposed registry rejects registration')
    return table.concat(result, ',')
end
local definitions = {
    {id='zeta', title='Alpha'},
    {id='claret.cinema', title='Cinema', official=true},
    {id='ui', title='Old UI'},
    {id='claret.ui', title='UI', official=true},
    {id='claret.hotbuild', title='Hotbuild', official=true},
    {id='alpha', title='Alpha'},
}
local reverse = {}
for i = #definitions, 1, -1 do reverse[#reverse + 1] = definitions[i] end
local expected = 'claret.hotbuild,claret.ui,claret.cinema,alpha,zeta,ui'
assert(run(definitions) == expected, 'official and extension sorting must be deterministic')
assert(run(reverse) == expected, 'registration order must not affect sorting')
local official = {
    {id='claret.hotbuild', title='Hotbuild'},
    {id='claret.ui', title='UI'},
    {id='claret.qol', title='QoL'},
    {id='claret.cinema', title='Cinema'},
    {id='claret.hardcore', title='Hardcore'},
}
for mask=0,31 do
    local registry=env.Create(localization,function(message) error(message) end)
    local expectedIds={}
    for index=1,5 do
        if math.floor(mask / (2 ^ (index-1))) % 2 == 1 then
            expectedIds[#expectedIds+1]=official[index].id
        end
    end
    for index=5,1,-1 do
        if math.floor(mask / (2 ^ (index-1))) % 2 == 1 then
            assert(registry:RegisterOfficial(official[index]), 'each official registration succeeds')
        end
    end
    local actual={}
    for _,entry in ipairs(registry:List()) do actual[#actual+1]=entry.definition.id end
    assert(table.concat(actual,',')==table.concat(expectedIds,','), 'all official subsets retain Core order')
end
local locale='en'
local titles={en={first='Alpha',second='Zulu'},ru={first='Zulu',second='Alpha'}}
local localized={Text=function(key) return titles[locale][key] end,Fold=string.lower}
local changing=env.Create(localized,function(message) error(message) end)
assert(changing:RegisterLegacy({id='first',title='First',titleKey='first'}))
assert(changing:RegisterLegacy({id='second',title='Second',titleKey='second'}))
assert(changing:List()[1].definition.id=='first', 'extension ordering uses the current title')
locale='ru'
assert(changing:List()[1].definition.id=='second', 'language changes update extension ordering')
local reports={}
local inherited=env.Create(localization,function(message) reports[#reports+1]=message end)
local definition=setmetatable({}, {__index={id='inherited.id',title='Inherited'}})
assert(inherited:RegisterLegacy(definition), 'legacy definitions may supply required fields via a metatable')
local stored=inherited:Get('inherited.id')
assert(stored and stored.definition.id=='inherited.id' and stored.definition.title=='Inherited',
    'validated inherited ID and title are copied into the stored definition')
stored.definition.id=nil
local list,count=inherited:List()
assert(count==0 and #list==0 and #reports==1, 'invalid stored definitions are rejected before sorting')
assert(inherited:Register({id='valid.id',title='Valid'}), 'a corrupt entry does not prevent another registration')
list,count=inherited:List()
assert(count==1 and list[1].definition.id=='valid.id', 'valid entries survive beside invalid stored entries')
print('PASS: module registry order, legacy aliases, conflicts and disposal')
