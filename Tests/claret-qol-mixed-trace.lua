local decorator, logs, calls = nil, {}, 0
local failLog = false
local unit = {
    GetEntityId = function() return 12 end,
    GetUnitId = function() return 'uel0309' end,
}
local env = setmetatable({
    GetSelectedUnits = function() return {unit} end,
    LOG = function(message) if failLog then error('log failure') end; table.insert(logs, message) end,
    WARN = function(message) table.insert(logs, message) end,
}, {__index = _G})
assert(loadfile('Tests/fixtures/MixedEngineerTrace.lua', 't', env))()
env.Install({Core={Hook=function(_, _, hook) decorator = hook end}})
local issue = decorator(function() calls = calls + 1; return 'forwarded' end)
assert(issue({CommandType='BuildMobile', Clear=true, Blueprint='ueb0301',
    Units={unit}, Target={Type='Position'}}) == 'forwarded', 'original return is preserved')
assert(string.find(logs[1], '12:uel0309', 1, true), 'trace identifies selected unit')
issue({CommandType='Stop', Units={unit}})
assert(calls == 2 and #logs == 2, 'following command is forwarded and logged')
unit.GetEntityId = function() error('bad unit') end
issue({CommandType='Reclaim', Units={unit}})
assert(calls == 3 and #logs == 2, 'trace error does not block the original command')
unit.GetEntityId = function() return 12 end
failLog = true
issue({CommandType='Stop', Units={}})
failLog = false
issue({CommandType='Stop', Units={}})
assert(calls == 5 and #logs == 2, 'logger failure and exhausted window preserve forwarding')
issue({CommandType='Build', Units={}, Target={Position={1,2,3}}})
assert(calls == 6 and #logs == 3 and string.find(logs[3], 'pos=1,2,3', 1, true),
    'new build restarts trace window with position')
print('PASS: mixed engineer diagnostic forwarding and error containment')
