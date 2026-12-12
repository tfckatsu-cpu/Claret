local env = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/SelectionPreflight.lua', 't', env),
    'roster preflight module loads')()
local hotbuild = {name='Claret Hotbuild', uid='claret-hotbuild-111'}
local other = {name='Other', uid='other-1'}
local core = {name='Claret Core', uid='claret-core-004'}
local function inspect(mods, replay) return env.Inspect(mods, replay, 'claret-core-004') end
local result, identity = inspect({core, other, hotbuild}, false)
assert(result == 'supported-hotbuild' and rawequal(identity, hotbuild),
    'one matching participant returns its exact roster identity')
assert(inspect({core, other}, false) == 'none', 'known roster without Hotbuild reports none')
assert(inspect({core, other, hotbuild}, true) == 'unknown', 'replay cannot claim')
assert(inspect({core, other, hotbuild}, nil) == 'unknown', 'unknown replay state fails closed')
assert(inspect(nil, false) == 'unknown', 'missing roster fails closed')
assert(inspect({other}, false) == 'unknown', 'roster without this Core is not authoritative')
assert(env.Inspect({core}, false, nil) == 'unknown', 'missing self identity fails closed')
assert(inspect({core, other, hotbuild, hotbuild}, false) == 'unknown', 'duplicate participant fails closed')
assert(inspect({core, {name='Claret Hotbuild', uid='older-format'}}, false) == 'unknown',
    'unexpected Hotbuild UID fails closed')
assert(inspect({core, {name='Other', uid='claret-hotbuild-111'}}, false) == 'unknown',
    'Hotbuild UID under wrong name fails closed')
assert(inspect({core, {name='Claret hotbuild', uid='Claret-Hotbuild-111'}}, false) == 'unknown',
    'case variants are suspicious, not absence')
assert(inspect({core, {name='Other', uid='Claret-Hotbuild-111'}}, false) == 'unknown',
    'mixed-case UID alone is suspicious')
assert(inspect({core, {name='ClaretHotbuild', uid='older-format'}}, false) == 'unknown',
    'name variants are suspicious, not absence')
assert(inspect({core, other, {}}, false) == 'unknown', 'missing UID makes roster ambiguous')
assert(inspect({core, {uid='other-2'}}, false) == 'unknown', 'missing name makes roster ambiguous')
assert(inspect({core, {uid='other-2', name=42}}, false) == 'unknown', 'non-string name is ambiguous')
assert(inspect({core, {uid='', name='Other'}}, false) == 'unknown', 'empty UID is ambiguous')
assert(inspect({core, {uid='   ', name='Other'}}, false) == 'unknown', 'blank UID is ambiguous')
assert(inspect({core, {uid='other-2', name='  '}}, false) == 'unknown', 'blank name is ambiguous')
assert(inspect({core, core}, false) == 'unknown', 'duplicate Core UID is ambiguous')
assert(inspect({core, other, other}, false) == 'unknown', 'duplicate unrelated UID is ambiguous')
assert(inspect({core, other, {name='Other two', uid='OTHER-1'}}, false) == 'unknown',
    'case-variant duplicate UID is ambiguous')
assert(inspect({core, hotbuild, {name='Claret Hotbuild', uid='claret-hotbuild-110'}}, false) == 'unknown',
    'multiple distinct candidates are ambiguous')
assert(inspect({}, false) == 'unknown', 'empty roster is not authoritative')
local hostile = setmetatable({}, {__index=function() error('unsafe roster getter') end})
assert(inspect({core, hostile}, false) == 'unknown', 'roster metadata ignores metatable getters')
local hostileRoster = setmetatable({core, hotbuild}, {
    __pairs=function() error('unsafe roster iterator') end,
})
local hostileResult, hostileIdentity = inspect(hostileRoster, false)
assert(hostileResult == 'supported-hotbuild' and rawequal(hostileIdentity, hotbuild),
    'roster traversal ignores a hostile __pairs metamethod')
local older = {name='Claret Hotbuild', uid='claret-hotbuild-110'}
local olderResult, olderIdentity = inspect({core, older}, false)
assert(olderResult == 'supported-hotbuild' and rawequal(olderIdentity, older),
    'matching older participant is only a candidate, not protocol proof')
local ownership = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/SelectionOwnership.lua', 't', ownership),
    'ownership module loads')()
local state = ownership.Create(olderResult, olderIdentity)
assert(state:Seal(), 'older participant without claim seals')
local branch, eligible, reason = state:Status()
assert(branch == 'passthrough' and not eligible and reason == 'missing-claim',
    'older unclaimed candidate cannot enable handshake')
print('PASS: staged selection roster preflight fails closed')
