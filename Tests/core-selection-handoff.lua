local ownershipEnv = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/SelectionOwnership.lua', 't', ownershipEnv),
    'ownership module loads')()
local env = setmetatable({import=function(path)
    assert(path == '/mods/ClaretCore/modules/SelectionOwnership.lua', 'expected private dependency')
    return ownershipEnv
end}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/SelectionHandoff.lua', 't', env),
    'handoff module loads')()

local identity = {}
local calls, fail, downgradeDuring = {}, false, false
local candidate = {}
local gameMain = {}
local router = env.Create('supported-hotbuild', identity)
local claimed, token = router:Claim(identity)
assert(claimed, 'expected participant reserves handoff')
assert(not router:BindFilter(token, nil, nil, function() end), 'cannot bind before core factories')
local lock = {}
local hbFilter
local function stockFilter(selection)
    table.insert(calls, 'stock-filter')
    if fail then error('stock failed') end
    return selection, false
end
local function stockSelection(old, new, added, removed)
    table.insert(calls, 'stock-selection')
    if downgradeDuring then router:Downgrade(token) end
    local returned, changed = hbFilter(new)
    assert(returned == new and changed == false, 'nested filter returns preserved')
    return 'selected'
end
function lock:ObserveFilter(original, selection)
    table.insert(calls, 'lock-filter')
    return original(selection)
end
function lock:ObserveSelection(original, ignored, old, new, added, removed)
    table.insert(calls, ignored and 'lock-ignored' or 'lock-selection')
    return original(old, new, added, removed)
end
local coreFilter = router:WrapFilter(stockFilter, gameMain)
local coreSelection = router:WrapSelection(stockSelection, gameMain)
hbFilter = function(selection)
    if router:IsActive(token) then return router:Filter(token, selection) end
    return lock:ObserveFilter(coreFilter, selection)
end
local hbSelection = function(old, new, added, removed)
    if router:IsActive(token) then
        return router:Selection(token, false, old, new, added, removed)
    end
    return lock:ObserveSelection(coreSelection, false, old, new, added, removed)
end
assert(not router:BindFilter(token, {}, coreFilter, hbFilter), 'decoy module cannot bind')
assert(not router:BindFilter(token, gameMain, coreFilter, coreFilter), 'core wrapper cannot alias outer')
assert(not router:BindFilter(token, gameMain, coreFilter, coreSelection), 'opposite core wrapper cannot alias outer')
assert(not router:BindFilter(token, gameMain, stockFilter, hbFilter), 'wrong predecessor cannot bind')
assert(router:BindFilter(token, gameMain, coreFilter, hbFilter), 'outer filter registered')
assert(not router:BindSelection(token, gameMain, coreSelection, hbFilter), 'two slots cannot share one outer')
assert(not router:BindSelection(token, gameMain, coreSelection, coreFilter), 'opposite core alias rejected')
assert(router:BindSelection(token, gameMain, coreSelection, hbSelection), 'outer selection registered')
gameMain.DeselectSelens, gameMain.OnSelectionChanged = hbFilter, hbSelection
assert(router:Audit(token), 'complete exact chain passes audit')
assert(hbSelection({}, candidate, {}, {}) == 'selected', 'legacy selection dispatch works')
local legacy = table.concat(calls, ',')
assert(legacy == 'lock-selection,stock-selection,lock-filter,stock-filter',
    'legacy path invokes each predecessor once')
calls = {}
assert(router:CommitFromOwner(token, lock, function() error('sink is not invoked') end),
    'complete match-ready chain commits')
assert(router:IsActive(token), 'broker gate is active')
assert(hbSelection({}, candidate, {}, {}) == 'selected'
    and table.concat(calls, ',') == legacy, 'broker dispatch matches legacy nested trace')
calls, fail = {}, true
local ok = pcall(hbFilter, candidate)
assert(not ok and table.concat(calls, ',') == 'lock-filter,stock-filter',
    'a throwing predecessor with side effects is never retried')
fail, calls, downgradeDuring = false, {}, true
assert(hbSelection({}, candidate, {}, {}) == 'selected'
    and table.concat(calls, ',') == legacy and not router:IsActive(token),
    'downgrade during callback preserves same lock for nested filter')
assert(not router:Downgrade(token), 'downgrade is terminal')
assert(not pcall(router.Filter, router, token, candidate), 'inactive route cannot bypass the legacy lock')
calls, downgradeDuring = {}, false
assert(hbSelection({}, candidate, {}, {}) == 'selected'
    and table.concat(calls, ',') == legacy, 'same lock remains after downgrade')
router:Destroy()
assert(not router:IsActive(token), 'destroy revokes old gate')

local second = env.Create('supported-hotbuild', identity)
local _, secondToken = second:Claim(identity)
local changedFields = {}
local cf = second:WrapFilter(stockFilter, changedFields)
local cs = second:WrapSelection(stockSelection, changedFields)
local outerF, outerS = function() end, function() end
assert(second:BindFilter(secondToken, changedFields, cf, outerF)
    and second:BindSelection(secondToken, changedFields, cs, outerS), 'second pair binds')
changedFields.DeselectSelens, changedFields.OnSelectionChanged = outerF, outerS
assert(second:Audit(secondToken), 'second chain passes initial audit')
changedFields.OnSelectionChanged = function() end
assert(not second:CommitFromOwner(secondToken, lock, function() end),
    'slot replacement before commit rejects handoff')
assert(not second:IsActive(secondToken), 'failed audit leaves legacy active')
changedFields.OnSelectionChanged = outerS
assert(not second:CommitFromOwner(secondToken, lock, function() end), 'failed commit is terminal')
print('PASS: staged audited selection handoff and differential routing')
