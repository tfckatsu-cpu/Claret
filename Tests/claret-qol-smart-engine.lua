table.getn = table.getn or function(t) return #t end
local env = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretQoL/modules/SmartSelectionEngine.lua', 't', env),
    'engine adapter module loads')()
local function unit(classes, target, blueprint)
    return {
        IsInCategory=function(_, category) return classes[category] == true end,
        GetGuardedEntity=function() return target end,
        GetBlueprint=function() return blueprint end,
    }
end
local bp = {SelectionPriority=3}
local engineer = unit({ENGINEER=true, SUBCOMMANDER=true}, {}, bp)
assert(env.Classify(engineer, 'engineer') == true
    and env.Classify(engineer, 'sacu') == true
    and env.Classify(engineer, 'acu') == false, 'builder categories use unit API')
assert(env.Classify(unit({EXTERNALFACTORY=true}), 'factory') == true,
    'external factories count as factories')
assert(env.Classify(unit({}), 'factory') == false, 'non-factory is rejected')
local shortCircuit = {IsInCategory=function(_, category)
    if category == 'FACTORY' then return true end
    error('external query must not run')
end}
assert(env.Classify(shortCircuit, 'factory') == true, 'known factory short circuits')
local unclear = {IsInCategory=function(_, category)
    if category == 'FACTORY' then return nil end
    return false
end}
assert(env.Classify(unclear, 'factory') == nil, 'unknown factory with false external stays unknown')
local malformed = {IsInCategory=function() return 'unexpected' end,
    GetGuardedEntity=function() return false end}
assert(env.Classify(malformed, 'engineer') == nil and env.Classify(malformed, 'sacu') == nil,
    'malformed category results remain unknown')
assert(env.Guarding(malformed) == nil, 'false is not a guarded entity')
assert(env.Classify(engineer, 'unknown') == nil, 'unsupported class stays unknown')
assert(env.Blueprint(engineer) == bp and env.Guarding(engineer) == true,
    'blueprint and guarded entity are forwarded')
assert(env.Guarding(unit({})) == nil, 'no guard target does not prove absence of all assist')
local filters = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretQoL/modules/SmartSelectionFilters.lua', 't', filters),
    'filter module loads')()
local broken = {IsInCategory=function() error('unavailable') end}
local roster = {broken, engineer}
assert(filters.Builders(roster, {mode='engineer', classify=env.Classify, blueprint=env.Blueprint}) == roster,
    'classification failure retains unknown alongside a confirmed builder')
local missing = {}
local priorityMissing = unit({ENGINEER=true, SUBCOMMANDER=true})
local known = unit({ENGINEER=true})
local nonbuilder = unit({})
local filtered = filters.Builders({missing, priorityMissing, known, nonbuilder}, {
    mode='engineer', classify=env.Classify, blueprint=env.Blueprint,
})
assert(table.getn(filtered) == 3 and filtered[1] == missing
    and filtered[2] == priorityMissing and filtered[3] == known,
    'missing category and blueprint data stay while a known nonbuilder is filtered')
local assistBroken = unit({SCOUT=true})
assistBroken.GetGuardedEntity = function() error('missing guard API') end
local assistKnown = unit({SCOUT=true}, {})
local retained = filters.Apply({assistBroken, assistKnown, known}, {
    classify=function(u, class) if class == 'scout' then return u ~= known end return false end,
    isAssisting=env.Guarding, assistGroups={scout=true},
})
assert(table.getn(retained) == 2 and retained[1] == assistBroken and retained[2] == known,
    'throwing guard query is retained while known guard target is filtered')
print('PASS: staged selection engine category and guard adapters')
