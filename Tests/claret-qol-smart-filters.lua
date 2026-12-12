table.getn = table.getn or function(t) return #t end
local env = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretQoL/modules/SmartSelectionFilters.lua', 't', env))()
local function unit(name, classes, extra)
    return {name=name, classes=classes, extra=extra or {}}
end
local function classify(u, class)
    if u.extra.badClass then error('unavailable') end
    return u.classes[class] == true
end
local function assist(u)
    if u.extra.badAssist then error('target unavailable') end
    return u.extra.assist
end
local function same(actual, expected, message)
    assert(#actual == #expected, message .. ' count')
    for i, value in ipairs(expected) do
        assert(actual[i] == value, message .. ' order ' .. i)
    end
end
local tank = unit('tank', {land=true})
local scout = unit('scout', {scout=true, land=true}, {assist=true})
local shield = unit('shield', {shield=true, land=true}, {assist=true})
local stealth = unit('stealth', {stealth=true, land=true}, {assist=true})
local station = unit('station', {station=true, land=true}, {assist=true})
local eng = unit('eng', {engineer=true, land=true}, {assist=true})
local unknown = unit('unknown', {scout=true, land=true}, {badAssist=true})
local air = unit('air', {air=true})
local hover = unit('hover', {hover=true})
local naval = unit('naval', {naval=true})
local function special(u) return u == shield or u == stealth end
local input = {scout, tank, shield, stealth, station, eng, unknown}
same(env.Apply(input, {classify=classify, special={special}}),
    {scout, tank, station, eng, unknown}, 'mixed special stable')
local allSpecial = {shield, stealth}
assert(env.Apply(allSpecial, {special={special}}) == allSpecial, 'all special retains input')
same(env.Apply(input, {classify=classify, isAssisting=assist,
    assistGroups={scout=true, shield=true, stealth=true}, engineering='stations'}),
    {tank, eng, unknown}, 'groups and station assist')
same(env.Apply(input, {classify=classify, isAssisting=assist, engineering='all'}),
    {scout, tank, shield, stealth, unknown}, 'all engineering assist')
same(env.Apply(input, {classify=classify, isAssisting=assist, engineering='off'}),
    input, 'engineering off')
same(env.Apply({air, hover, naval, tank}, {classify=classify, domain='naval', navalHover=true}),
    {hover, naval}, 'naval includes hover')
same(env.Apply({air, hover, naval, tank}, {classify=classify, domain='naval', navalHover=false}),
    {naval}, 'naval excludes hover')
local onlyAir = {air}
assert(env.Apply(onlyAir, {classify=classify, domain='land'}) == onlyAir, 'domain fallback')
same(env.Apply({scout, tank, air}, {classify=classify, isAssisting=assist,
    assistGroups={scout=true}, domain='land', special={function(u) return u == tank end}}),
    {tank}, 'stages applied assist then domain then special with fallback')
same(env.Apply({tank, air}, {classify=classify, domain='land',
    special={function() error('missing data') end}}), {tank}, 'predicate errors retained')
local bad = unit('bad', {}, {badClass=true})
same(env.Apply({bad, air}, {classify=classify, domain='land'}), {bad, air}, 'unknown alone cannot trigger domain filtering')
same(env.Apply({bad, tank, air}, {classify=classify, domain='land'}), {bad, tank}, 'unknown retained with positive domain match')
same(env.Apply({tank, air}, {classify=function(u, class) if u == tank then return nil end return classify(u, class) end,
    domain='land'}), {tank, air}, 'nil classification without a match preserves selection')
same(env.Apply({bad, tank, air}, {classify=function(u, class)
    if u == bad then return 'invalid' end
    return classify(u, class)
end, domain='land'}), {bad, tank}, 'malformed domain data remains unknown beside a confirmed match')
same(env.Apply({bad, naval, tank}, {classify=function(u, class)
    if u == bad and class == 'naval' then return false end
    if u == bad and class == 'hover' then return 'invalid' end
    return classify(u, class)
end, domain='naval', navalHover=true}), {bad, naval},
    'malformed hover data remains unknown beside a confirmed naval match')

local acu = unit('acu', {engineer=true, acu=true})
local sacu3 = unit('sacu3', {engineer=true, sacu=true}, {bp={SelectionPriority=3}})
local sacuGeneral = unit('sacuGeneral', {engineer=true, sacu=true}, {bp={General={SelectionPriority=3}}})
local sacuOnly = unit('sacuOnly', {sacu=true}, {bp={SelectionPriority=3}})
local sacu2 = unit('sacu2', {engineer=true, sacu=true}, {bp={SelectionPriority=2}})
local sacuMissing = unit('sacuMissing', {engineer=true, sacu=true})
local factory = unit('factory', {factory=true})
local builders = {acu, sacu3, eng, sacuGeneral, sacuOnly, sacu2, sacuMissing, factory, bad}
local opts = {classify=classify, mode='engineer', blueprint=function(u) return u.extra.bp end}
same(env.Builders(builders, opts), {sacu3, eng, sacuGeneral, sacuOnly, sacuMissing, bad},
    'engineer priority and ACU retain unknown data')
opts.mode = 'factory'
same(env.Builders(builders, opts), {factory, bad}, 'factory mode retains unknown data')
opts.mode = 'engineer'
opts.blueprint = function() error('blueprint unavailable') end
same(env.Builders(builders, opts), {sacu3, eng, sacuGeneral, sacuOnly, sacu2, sacuMissing, bad},
    'blueprint errors retain uncertain SACUs')
local rejected = {acu, sacuMissing}
assert(env.Builders(rejected, opts) == rejected, 'empty builder match retains input')
local hostileSacu = unit('hostile', {sacu=true}, {
    bp=setmetatable({}, {__index=function() error('unsafe blueprint getter') end}),
})
local inheritedSacu = unit('inherited', {sacu=true}, {
    bp=setmetatable({}, {__index={SelectionPriority=2}}),
})
local invalidSacu = unit('invalid', {sacu=true}, {bp={SelectionPriority='2'}})
local infiniteSacu = unit('infinite', {sacu=true}, {bp={SelectionPriority=math.huge}})
local nestedHostile = unit('nestedHostile', {sacu=true}, {
    bp={General=setmetatable({}, {__index=function() error('unsafe nested getter') end})},
})
local partial = {name='partial'}
local partialClassifier = function(u, class)
    if u == partial then
        if class == 'engineer' then return true end
        if class == 'sacu' then return nil end
        return false
    end
    return classify(u, class)
end
same(env.Builders({eng, tank, hostileSacu, inheritedSacu, invalidSacu, infiniteSacu, nestedHostile, partial}, {
    mode='engineer', classify=partialClassifier, blueprint=function(u) return u.extra and u.extra.bp end,
}), {eng, hostileSacu, inheritedSacu, invalidSacu, infiniteSacu, nestedHostile, partial},
    'malformed priorities and partial categories stay while known nonbuilder is removed')
local additions = {scout, eng, tank}
same(env.BuildersAdded(additions, {scout}, {eng, tank}, opts), {scout, eng},
    'builder filters only confirmed additions and preserves previous scout')
same(env.BuildersAdded({scout, tank, eng}, {scout}, {eng}, opts), {scout, tank, eng},
    'unconfirmed members are preserved in candidate order')
same(env.BuildersAdded({scout, shield, eng, tank}, {scout}, {eng, tank}, opts),
    {scout, shield, eng}, 'unconfirmed survivor remains while a confirmed addition is removed')
same(env.BuildersAdded({scout, tank}, {scout}, {tank}, opts), {scout, tank},
    'no builder match retains all additions')
assert(env.BuildersAdded(additions, nil, {eng}, opts) == additions,
    'unknown prior selection fails closed')
assert(env.BuildersAdded(additions, {[2]=scout}, {eng, tank}, opts) == additions,
    'sparse prior selection fails closed')
local sparseCandidate = {[1]=eng, [2]=tank, [4]=scout}
assert(env.BuildersAdded(sparseCandidate, {}, {eng, tank}, opts) == sparseCandidate,
    'sparse candidate fails closed')
local sparseAdditions = {[1]=eng, [2]=tank, [4]=scout}
assert(env.BuildersAdded(additions, {}, sparseAdditions, opts) == additions,
    'sparse additions fail closed')
same(env.ApplyAdded({scout, shield, tank, eng}, {scout}, {shield, tank}, {
    special={function(u) return u == scout or u == shield or u == eng end},
}), {scout, tank, eng}, 'generic filter preserves prior and unconfirmed members')
local genericInput = {scout, tank}
assert(env.ApplyAdded(genericInput, nil, {tank}, {}) == genericInput,
    'generic filter rejects unknown prior selection')
local assistOptions = {skipAssisting=true, skipAssistingEngineers=true,
    isAssisting=function(unit) return unit == shield end}
same(env.ApplyAdded({tank, shield}, {tank}, {shield}, assistOptions), {tank},
    'skip an assisting addition even when it is the only new unit')
same(env.ApplyAdded({shield}, {}, {shield}, assistOptions), {shield},
    'keep the original selection when the assist filter would leave it empty')
print('PASS: smart selection filters, fallback, ordering and builder safety')
