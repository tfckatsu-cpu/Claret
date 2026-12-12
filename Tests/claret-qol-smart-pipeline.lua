table.getn = table.getn or function(t) return #t end
local modules = {}
local function import(path)
    if modules[path] then return modules[path] end
    local file = string.gsub(path, '^/mods/', '../mods/')
    local env = setmetatable({import=import}, {__index=_G})
    assert(loadfile(file, 't', env), 'load staged pipeline dependency: ' .. path)()
    modules[path] = env
    return env
end
local policy = import('/mods/ClaretQoL/modules/SmartSelectionPolicy.lua')
local coordinator = import('/mods/ClaretQoL/modules/SelectionCoordinator.lua')
local function unit(classes)
    return {
        IsInCategory=function(_, category) return classes[category] == true end,
        GetBlueprint=function() return {} end,
    }
end
local prior, engineer, tank = unit({SCOUT=true}), unit({ENGINEER=true}), unit({})
local broken = {IsInCategory=function() error('unavailable') end}
local jobs, writes, live = {}, {}, {}
local service = coordinator.Create({
    Schedule=function(callback) table.insert(jobs, callback) end,
    CanCommit=function(army) return army == 1 end,
    CurrentSelection=function() return live end,
    Valid=function() return true end,
    ApplyLock=function(selection) return selection end,
    Write=function(selection) table.insert(writes, selection) end,
})
assert(service:RegisterPolicy(1, policy.ApplyBuilder), 'builder policy registers')
local function submit(units, old, added, context)
    live = units
    return service:Observe({candidate=units, old=old, added=added, army=1,
        stockChecked=true, stockChanged=false, policyEligible=true, context=context})
end
local function flush()
    local pending = jobs
    jobs = {}
    for _, job in ipairs(pending) do job() end
end
local context = policy.CaptureBuilder(true, 'shift_alt', 'shift_ctrl', true, false, true)
local old, added = {prior}, {engineer, tank}
assert(submit({prior, engineer, tank}, old, added, context), 'eligible frame schedules')
old[1], added[1], context.mode = tank, tank, 'factory'
flush()
assert(table.getn(writes) == 1 and table.getn(writes[1]) == 2
    and writes[1][1] == prior and writes[1][2] == engineer,
    'policy uses same-event copied rosters and modifier context')
context = policy.CaptureBuilder(true, 'shift_alt', 'shift_ctrl', true, false, true)
assert(submit({prior, engineer, broken, tank}, {prior}, {engineer, broken, tank}, context),
    'mixed known and unknown frame schedules')
flush()
assert(table.getn(writes) == 2 and table.getn(writes[2]) == 3
    and writes[2][1] == prior and writes[2][2] == engineer and writes[2][3] == broken,
    'known nonbuilder is filtered while unknown addition stays')
assert(submit({prior, engineer, tank}, nil, {engineer, tank}, context),
    'unknown old still permits host lock evaluation')
flush()
assert(table.getn(writes) == 2, 'unknown old cannot activate builder policy')
assert(submit({prior, engineer, tank}, {prior}, {engineer, tank}, context),
    'eligible frame schedules before invalidation')
service:Invalidate()
flush()
assert(table.getn(writes) == 2, 'invalidation cancels pipeline write')
assert(not service:Observe({candidate={prior, engineer, tank}, old={prior}, added={engineer, tank},
    army=1, stockChecked=true, stockChanged=true, policyEligible=true, context=context}),
    'stock-owned correction refuses staged policy work')
print('PASS: staged builder pipeline snapshots, unknown data and cancellation')
