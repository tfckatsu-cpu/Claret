table.getn = table.getn or function(t) return #t end
local env = setmetatable({}, {__index = _G})
assert(loadfile('../mods/ClaretQoL/modules/SelectionCoordinator.lua', 't', env))()

local a, b, c, d = {}, {}, {}, {}
local jobs, live, writes = {}, {}, {}
local gate, lock = true, function(units) return units end
local validate = function(unit) return unit ~= d end
local service = env.Create({
    Schedule = function(fn) table.insert(jobs, fn) end,
    CanCommit = function(army) return gate and army == 1 end,
    CurrentSelection = function() return live end,
    Valid = function(unit) return validate(unit) end,
    ApplyLock = function(units) return lock(units) end,
    Write = function(units) table.insert(writes, units) end,
})
local function flush()
    local pending = jobs
    jobs = {}
    for _, fn in ipairs(pending) do fn() end
end
local function frame(units, extra)
    live = units
    local value = {candidate=units, old={}, added=units, army=1,
        stockChecked=true, stockChanged=false, policyEligible=true}
    for key, item in pairs(extra or {}) do value[key] = item end
    return value
end
local function count(n, message) assert(#writes == n, message) end
local function policy(units) return {units[1]} end
assert(service:RegisterPolicy(1, policy), 'supported policy registered')
assert(not service:RegisterPolicy(2, policy), 'unknown contract rejected')
assert(service:Observe(frame({a,b})), 'unchanged stock allows scheduling')
flush()
assert(#writes == 1 and writes[1][1] == a and #writes[1] == 1, 'policy makes one subset write')
assert(not service:Observe(frame({a,b}, {stockChanged=true})), 'stock change owns correction')
assert(not service:Observe(frame({a,b}, {stockChecked=false})), 'unknown stock result fails closed')
assert(not service:Observe(frame({a,b}, {context={nested={enabled=true}}})),
    'nested mutable context rejected')
assert(not service:Observe(frame({a,b}, {context={[1]=true}})),
    'non-string context key rejected')
flush()
count(1, 'stock-owned and unknown do not write')
service:Observe(frame({a,b}, {added={}}))
flush()
count(1, 'removal only skips policy')
local filters = setmetatable({}, {__index = _G})
assert(loadfile('../mods/ClaretQoL/modules/SmartSelectionFilters.lua', 't', filters))()
service:RegisterPolicy(1, function(units, old, added)
    return filters.BuildersAdded(units, old, added, {
        mode='engineer',
        classify=function(unit, class) return unit == b and class == 'engineer' end,
    })
end)
local unknownOld = frame({a,b})
unknownOld.old = nil
service:Observe(unknownOld)
flush()
count(1, 'unknown prior roster cannot be reinterpreted as empty for builder policy')
local lockJobs, lockWrites, lockLive = {}, {}, {a,b}
local lockOnly = env.Create({
    Schedule=function(fn) table.insert(lockJobs, fn) end,
    CanCommit=function() return true end,
    CurrentSelection=function() return lockLive end,
    Valid=function() return true end,
    ApplyLock=function() return {b} end,
    Write=function(units) table.insert(lockWrites, units) end,
})
local unknownPolicyCalls = 0
lockOnly:RegisterPolicy(1, function() unknownPolicyCalls = unknownPolicyCalls + 1; return {a} end)
lockOnly:Observe({candidate=lockLive, old=nil, added=lockLive, army=1,
    stockChecked=true, stockChanged=false, policyEligible=true})
for _, job in ipairs(lockJobs) do job() end
assert(#lockWrites == 1 and lockWrites[1][1] == b and unknownPolicyCalls == 0,
    'unknown prior roster still permits lock-only correction')
service:RegisterPolicy(1, policy)
service:Observe(frame({a,b}))
service:Observe(frame({a,c}))
service:Observe(frame({a,b}, {ignored=true}))
flush()
count(1, 'A B A invalidates stale work even when selection matches again')
service:Observe(frame({a,b}))
gate = false
flush()
gate = true
count(1, 'closed commit gate rejects pending correction')
service:Observe(frame({a,d}))
flush()
count(1, 'invalid unit rejects correction')
local checks = 0
validate = function()
    checks = checks + 1
    if checks == 3 then service:Invalidate() end
    return true
end
service:Observe(frame({a,b}))
flush()
validate = function(unit) return unit ~= d end
count(1, 'reentrant final validation invalidates the pending write')
lock = function() return {b} end
service:RegisterPolicy(1, function() error('policy failure') end)
service:Observe(frame({a,b}))
flush()
assert(#writes == 2 and writes[2][1] == b, 'policy failure keeps post-lock selection')
service:RegisterPolicy(1, function() return {a} end)
service:Observe(frame({a,b}))
flush()
assert(#writes == 3 and writes[3][1] == b, 'policy cannot resurrect locked member')
lock = function(units) return units end
for _, bad in ipairs({{[1]=a,[3]=c}, {[1]=a, extra=c}, {a,a}, {b,a}, {c}, {}}) do
    service:RegisterPolicy(1, function() return bad end)
    service:Observe(frame({a,b}))
    flush()
    count(3, 'invalid policy subset must not write')
    lock = function() return bad end
    service:Observe(frame({a,b}))
    flush()
    count(3, 'invalid lock subset must not write')
    lock = function(units) return units end
end
service:RegisterPolicy(1, function() return {b} end)
service:Observe(frame({a,b}, {old={a}, added={b}, context={builder=true}}))
flush()
count(3, 'builder must preserve previously selected survivors')
service:Observe(frame({a,b}, {old={a}, added={b}, context={}}))
flush()
count(3, 'generic policy must also preserve previously selected survivors')
local mutableContext = {builder=true}
service:RegisterPolicy(1, function(units, old, added, context)
    old[1] = nil
    added[1] = units[1]
    context.builder = false
    return {units[2]}
end)
service:Observe(frame({a,b}, {old={a}, added={b}, context=mutableContext}))
mutableContext.builder = false
flush()
count(3, 'policy and host cannot mutate protected builder state')
service:RegisterPolicy(1, function() return {a} end)
service:Observe(frame({a,b,c}, {old={a}, added={b}, context={builder=true}}))
flush()
count(3, 'unconfirmed additions must remain selected')
service:RegisterPolicy(1, function() return {a} end)
service:Observe(frame({a,b}, {old={a}, added={b}, context={builder=true}}))
flush()
assert(#writes == 4 and writes[4][1] == a, 'builder may remove only a confirmed addition')
local externallyHeld = {b}
lock = function() return externallyHeld end
service:RegisterPolicy(1, function()
    externallyHeld[1] = c
    error('policy failure after mutation')
end)
service:Observe(frame({a,b}))
flush()
assert(#writes == 5 and writes[5][1] == b, 'validated lock fallback is private')
local suppressedPolicyCalls = 0
service:RegisterPolicy(1, function(units) suppressedPolicyCalls = suppressedPolicyCalls + 1; return {units[1]} end)
lock = function() return {b} end
local scoped = service:Suppress('qol', function()
    service:Observe(frame({a,b}))
end)
assert(scoped, 'QoL-only scope completes')
flush()
assert(#writes == 6 and writes[6][1] == b and suppressedPolicyCalls == 0,
    'QoL-only scope retains deferred lock correction without calling policy')
lock = function(units) return units end
service:RegisterPolicy(1, policy)
service:Observe(frame({a,b}))
service:RegisterPolicy(1, policy)
flush()
count(6, 'policy revision cancels pending correction')
local ok = service:Suppress('all', function()
    assert(not service:Observe(frame({a,b})), 'all suppression skips selection')
    local nested = service:Suppress('qol', function() error('scope error') end)
    assert(not nested, 'nested error reported')
end)
assert(ok, 'outer scope succeeds despite handled inner error')
service:Observe(frame({a,b}))
flush()
count(7, 'scope errors do not leave suppression stuck')
service:Observe(frame({a,b}))
service:Destroy()
flush()
count(7, 'teardown cancels pending correction')
print('PASS: staged coordinator generation, stock, lock, subsets, suppression and teardown')
