local logs, failLog = {}, false
local env = setmetatable({
    LOG = function(message)
        if failLog then error('log failure') end
        table.insert(logs, message)
    end,
}, {__index = _G})
env._G = env
local chunk = loadfile('../mods/ClaretQoL/modules/SelectionTrace.lua', 't', env)
assert(chunk, 'diagnostic module loads')
chunk()

local a = {GetEntityId = function() return 11 end}
local b = {GetEntityId = function() return 22 end}
local bad = {GetEntityId = function() error('id failure') end}
local old, new, added, removed = {a}, {b, bad}, {b}, {a}
local selectionCalls, deselectCalls = 0, 0
local shouldFail = false
local failure = {}
local main = {}
local function deselect(selection)
    deselectCalls = deselectCalls + 1
    assert(selection == new, 'deselect receives the original selection')
    if shouldFail then error(failure) end
    return nil, 'second'
end
local function selection(o, n, ad, r)
    selectionCalls = selectionCalls + 1
    assert(o == old and n == new and ad == added and r == removed,
        'selection receives all four original arguments')
    local first, second = main.DeselectSelens(n)
    assert(first == nil and second == 'second', 'nested returns survive')
    return 'selection result'
end
main.OnSelectionChanged, main.DeselectSelens = selection, deselect
assert(not env.Start({OnSelectionChanged = selection}), 'missing callback fails closed')
assert(main.OnSelectionChanged == selection, 'failed start leaves callbacks unchanged')
assert(env.Start(main), 'start succeeds')
local wrapper = main.OnSelectionChanged
assert(not env.Start(main) and main.OnSelectionChanged == wrapper, 'start twice does not stack')
assert(main.OnSelectionChanged(old, new, added, removed) == 'selection result',
    'selection return survives')
assert(selectionCalls == 1 and deselectCalls == 1, 'each original is called once')
assert(string.find(logs[1], 'seq=1 depth=1 enter OnSelectionChanged', 1, true)
    and string.find(logs[1], 'old=[11] new=[22,?] added=[22] removed=[11]', 1, true)
    and string.find(logs[1], 'time=unavailable', 1, true),
    'entry records identity, failed ID and missing clock')
assert(string.find(logs[2], 'seq=2 depth=2 enter DeselectSelens', 1, true)
    and string.find(logs[3], 'seq=3 depth=2 exit DeselectSelens', 1, true)
    and string.find(logs[3], 'result=nil changed=second', 1, true)
    and string.find(logs[4], 'seq=4 depth=1 exit OnSelectionChanged', 1, true),
    'nested callbacks have ordered entry and exit')
assert(env.Marker('checkpoint') and string.find(logs[5], 'depth=0 marker checkpoint', 1, true),
    'marker records label and nesting')
env.GetSystemTimeSeconds = function() return 12.5 end
assert(env.Marker('clock') and string.find(logs[#logs], 'time=12.5', 1, true),
    'available clock is included')
env.GetSystemTimeSeconds = function() error('clock failure') end
assert(env.Marker('broken clock') and string.find(logs[#logs], 'time=unavailable', 1, true),
    'broken clock falls back without affecting trace')
failLog = true
assert(main.OnSelectionChanged(old, new, added, removed) == 'selection result',
    'logging failures do not affect callbacks')
failLog = false
shouldFail = true
local ok, err = pcall(main.OnSelectionChanged, old, new, added, removed)
assert(not ok and err == failure, 'original error object propagates through nested wrappers')
shouldFail = false
assert(env.Marker('after error') and string.find(logs[#logs], 'depth=0 marker after error', 1, true),
    'nesting is restored after errors')
assert(env.Stop(), 'stop succeeds')
assert(main.OnSelectionChanged == selection and main.DeselectSelens == deselect,
    'stop restores owned callbacks')
assert(not env.Stop() and not env.Marker('off'), 'inactive stop and marker are harmless')

assert(env.Start(main), 'restart succeeds')
local retained = main.OnSelectionChanged
local external = function(o, n, ad, r) return retained(o, n, ad, r) end
main.OnSelectionChanged = external
assert(env.Stop(), 'stop with replacement succeeds')
assert(main.OnSelectionChanged == external and main.DeselectSelens == deselect,
    'stop leaves an outside replacement intact')
local count = #logs
assert(external(old, new, added, removed) == 'selection result' and #logs == count,
    'retained wrapper delegates without logging after stop')
assert(env.Start(main), 'start after outside replacement succeeds')
count = #logs
assert(main.OnSelectionChanged(old, new, added, removed) == 'selection result',
    'restart over outside replacement forwards')
assert(#logs == count + 4, 'old retained wrapper remains inert after restart')
assert(env.Stop() and main.OnSelectionChanged == external, 'restart restores outside replacement')
local slot = {OnSelectionChanged=selection, DeselectSelens=deselect}
local rejectFilter, rejectSelectionRestore = true, false
local proxy = setmetatable({}, {
    __index=function(_, key) return slot[key] end,
    __newindex=function(_, key, value)
        if key == 'DeselectSelens' and rejectFilter then error('filter install failure') end
        if key == 'OnSelectionChanged' and rejectSelectionRestore and value == selection then
            error('selection restore failure')
        end
        slot[key] = value
    end,
})
assert(not env.Start(proxy), 'second assignment failure is reported')
assert(slot.OnSelectionChanged == selection and slot.DeselectSelens == deselect,
    'partial installation rolls back owned slot')
rejectFilter = false
assert(env.Start(proxy), 'proxy install succeeds')
rejectSelectionRestore = true
assert(not env.Stop(), 'failed restore is reported')
assert(slot.DeselectSelens == deselect, 'other slot restores despite first restore failure')
local beforeInert = #logs
assert(slot.OnSelectionChanged(old, new, added, removed) == 'selection result',
    'retained wrapper is inert while restore is pending')
assert(#logs == beforeInert and not env.Marker('inactive'), 'cleanup pending cannot emit trace or marker')
assert(not env.Start(proxy), 'restart blocked while cleanup is pending')
rejectSelectionRestore = false
assert(env.Stop() and slot.OnSelectionChanged == selection, 'failed restore can be retried')
rejectFilter, rejectSelectionRestore = true, true
assert(not env.Start(proxy), 'install failure with failed rollback is reported')
beforeInert = #logs
assert(slot.OnSelectionChanged(old, new, added, removed) == 'selection result' and #logs == beforeInert,
    'failed rollback retains inert wrapper')
assert(not env.Start(proxy) and not env.Marker('inactive'), 'pending rollback blocks restart and marker')
rejectSelectionRestore = false
assert(env.Stop() and slot.OnSelectionChanged == selection, 'failed rollback can be retried')
local reentrantSlot = {OnSelectionChanged=selection, DeselectSelens=deselect}
local lifecycleCalls = 0
local reentrantProxy
reentrantProxy = setmetatable({}, {
    __index=function(_, key) return reentrantSlot[key] end,
    __newindex=function(_, key, value)
        lifecycleCalls = lifecycleCalls + 1
        assert(not env.Stop() and not env.Start(reentrantProxy) and not env.Marker('transition'),
            'setter cannot reenter lifecycle')
        reentrantSlot[key] = value
    end,
})
assert(env.Start(reentrantProxy) and lifecycleCalls == 2, 'reentrant setter cannot disrupt installation')
assert(env.Stop() and lifecycleCalls == 4, 'reentrant setter cannot disrupt cleanup')
local getterSlot = {OnSelectionChanged=selection, DeselectSelens=deselect}
local getterProxy
getterProxy = setmetatable({}, {
    __index=function(_, key)
        assert(not env.Start(getterProxy) and not env.Stop() and not env.Marker('getter'),
            'getter cannot reenter lifecycle')
        return getterSlot[key]
    end,
    __newindex=function(_, key, value) getterSlot[key] = value end,
})
assert(env.Start(getterProxy) and env.Stop(), 'reentrant getter cannot disrupt lifecycle')
local brokenProxy = setmetatable({}, {__index=function() error('getter failure') end})
assert(not env.Start(brokenProxy), 'getter failure fails closed')
assert(env.Start(main) and env.Stop(), 'getter failure releases lifecycle guard')
local crossSlot = {OnSelectionChanged=selection, DeselectSelens=deselect}
local selectionWrapper
local crossOnce = false
local crossProxy = setmetatable({}, {
    __index=function(_, key) return crossSlot[key] end,
    __newindex=function(_, key, value)
        crossSlot[key] = value
        if key == 'OnSelectionChanged' and value ~= selection then selectionWrapper = value end
        if key == 'DeselectSelens' and value == deselect and not crossOnce then
            crossOnce = true
            crossSlot.OnSelectionChanged = selectionWrapper
        end
    end,
})
assert(env.Start(crossProxy), 'cross-slot fixture starts')
assert(not env.Stop(), 'cross-slot restoration is detected')
assert(not env.Start(crossProxy) and not env.Marker('pending'), 'cleanup remains pending')
assert(env.Stop() and crossSlot.OnSelectionChanged == selection
    and crossSlot.DeselectSelens == deselect, 'cross-slot cleanup can be retried')
local reentrant = {}
reentrant.DeselectSelens = function(units) return units, false end
reentrant.OnSelectionChanged = function()
    assert(not env.Stop(), 'stop inside callback is rejected')
    assert(not env.Start(reentrant), 'restart inside callback is rejected')
    return 'ok'
end
assert(env.Start(reentrant), 'reentrant fixture starts')
assert(reentrant.OnSelectionChanged({}, {}, {}, {}) == 'ok', 'callback completes normally')
assert(env.Stop(), 'stop succeeds after callback returns')
print('PASS: opt-in selection trace forwarding, ordering, failures and lifecycle')
