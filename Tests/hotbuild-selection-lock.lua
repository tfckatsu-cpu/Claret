table.getn = table.getn or function(t) return #t end
local selected, rollover
local unitsById, jobs, notifications, writes = {}, {}, {}, {}
local focus, suppressed, mode = 1, false, false
local writeMode, delayed
local lock

local function Unit(id, x, blueprint)
    local u = { id = id, army = 1, x = x, bp = blueprint or 'tank' }
    function u:GetEntityId() return self.id end
    function u:GetArmy() return self.army end
    function u:GetPosition() return {self.x, 0, 7} end
    function u:GetUnitId() return self.bp end
    function u:IsDead() return self.dead end
    unitsById[id] = u
    return u
end

local function StockFilter(candidate) return candidate, false end
local function Stock(_, candidate)
    if candidate and table.getn(candidate) > 0 then lock:ObserveFilter(StockFilter, candidate) end
    return 'stock result'
end
local function Choose(units, stock)
    local old = selected
    selected = units
    return lock:ObserveSelection(stock or Stock, suppressed, old, units, {}, {})
end
local function RunJob()
    local job = table.remove(jobs, 1)
    assert(job, 'correction is queued for controlled scheduling')
    job()
end

local mod = setmetatable({
    IsDestroyed = function(u) return u.destroyed end,
    GetUnitById = function(id) return unitsById[id] end,
    GetFocusArmy = function() return focus end,
    GetSelectedUnits = function() return selected end,
    GetRolloverInfo = function() return rollover end,
    SelectUnits = function(units)
        table.insert(writes, units)
        if writeMode == 'defer' then delayed = units
        elseif writeMode == 'silent' then selected = units
        elseif writeMode == 'unavailable' then selected = nil
        else Choose(units) end
    end,
}, {__index = _G})
local loaded, loadError = loadfile('../mods/ClaretHotbuild/modules/SelectionLock.lua', 't', mod)
assert(loaded, loadError or 'selection lock loads')
loaded()
local cfg = {
    IsIgnored = function() return suppressed end,
    Schedule = function(job) table.insert(jobs, job) end,
    Notify = function(units) table.insert(notifications, units) end,
    Fail = function(err) error(err) end,
    CanDoubleClick = function() return not mode end,
    CanHover = function() return not mode end,
}
local function Last() return notifications[table.getn(notifications)] end
local function Reset()
    lock = mod.Create(cfg)
    selected, rollover = nil, nil
    writeMode, delayed = nil, nil
    jobs, notifications, writes = {}, {}, {}
    focus, suppressed, mode = 1, false, false
end

local a, b, c, off, different = Unit(1, 25), Unit(2, 35), Unit(3, 45), Unit(4, 150), Unit(5, 65, 'air')

Reset()
selected = {b}
rollover = {userUnit=a, entityId=1, blueprintId='tank'}
assert(lock:ToggleHovered() and lock:HasLocks() and selected[1]==b, 'hover locks without changing selection')
assert(lock:ToggleHovered() and not lock:HasLocks(), 'hover toggles the same lock off')
mode = true
assert(not lock:ToggleHovered(), 'hover outside gameplay world is ignored')
mode = false
rollover.entityId = 2
assert(not lock:ToggleHovered(), 'mismatched entity is ignored')
rollover.entityId, rollover.blueprintId = 1, 'other'
assert(not lock:ToggleHovered(), 'mismatched blueprint is ignored')
rollover.blueprintId = 'tank'
a.army = 2
assert(not lock:ToggleHovered(), 'foreign unit is ignored')
a.army = 1
a.dead = true
assert(not lock:ToggleHovered(), 'dead unit is ignored')
a.dead = false
unitsById[1] = b
assert(not lock:ToggleHovered(), 'recycled entity identity is ignored')
unitsById[1] = a

Reset()
assert(not lock:Toggle(), 'key is inert for an empty selection')
selected = {a, c}
assert(lock:Toggle() and lock:HasLocks(), 'key locks multiple owned units without changing selection')
assert(table.getn(writes) == 0, 'lock key does not write selection')
local mixed = {a,b,c}
assert(Choose(mixed) == 'stock result' and table.getn(notifications) == 0,
    'hooks preserve the stock result and withhold the transient selection from quick repeat')
RunJob()
assert(table.getn(selected) == 1 and selected[1] == b and table.getn(notifications) == 1 and Last() == selected,
    'correction keeps only unlocked units and notifies once from reentry')
Choose({a, c})
assert(not next(jobs) and Last() == selected and lock:Toggle() and not lock:HasLocks(),
    'all-locked group stays selectable, and the same key unlocks all its units')

Reset()
selected = {a}
lock:Toggle()
Choose(mixed)
Choose({c})
RunJob()
assert(selected[1] == c and not next(writes) and table.getn(notifications) == 1 and Last() == selected,
    'a newer choice cancels the queued correction without forwarding the transient candidate')
Choose(mixed)
Choose(mixed)
RunJob()
assert(not next(writes), 'a same-set callback also invalidates the older job')
RunJob()
assert(table.getn(writes) == 1, 'only the latest same-set callback applies the correction')
Choose(mixed)
lock:Restore(mixed)
RunJob()
assert(selected == mixed and table.getn(writes) == 2 and Last() == mixed and not next(jobs),
    'explicit failed-selector restore invalidates pending work and bypasses the Claret filter')
Choose(mixed)
selected = {a}
RunJob()
assert(table.getn(writes) == 2 and Last() == selected, 'live comparison catches a newer selection even without a callback')

Reset()
selected = {a}
lock:Toggle()
Choose(mixed)
local stockResult = {c}
Choose(mixed, function(_, candidate)
    local result, changed = lock:ObserveFilter(function() return stockResult, true end, candidate)
    assert(result == stockResult and changed == true, 'Claret does not change stock filter returns')
end)
RunJob()
assert(not next(writes) and not next(notifications), 'stock-owned correction supersedes Claret’s pending job')
Choose(stockResult)
assert(Last() == stockResult, 're-entry after stock correction notifies the settled set')
Choose(mixed, function() end)
assert(not next(jobs) and Last() == stockResult, 'cannot schedule a correction without observing the stock contract')
Choose(mixed, function(_, candidate)
    Choose({b})
    lock:ObserveFilter(StockFilter, candidate)
end)
assert(not next(jobs) and Last() == selected and selected[1] == b,
    'outer callback cannot create a stale job after stock re-entry')
suppressed = true
Choose(mixed)
assert(not next(jobs) and Last()[1] == b and not lock:Toggle(), 'ignored selection is not used for correction, repeat or toggle')
suppressed = false
Choose(mixed)
suppressed = true
RunJob()
assert(not next(writes) and Last()[1] == b, 'suppression at execution cancels without forwarding a temporary set')
suppressed = false
Choose(mixed)
selected = nil
RunJob()
assert(not next(writes) and Last()[1] == b, 'unknown pre-write selection cannot write or invalidate repeat')

Reset()
selected = {a}
lock:Toggle()
writeMode = 'defer'
Choose(mixed)
RunJob()
assert(not next(notifications) and selected == mixed and delayed[1] == b,
    'deferred correction does not forward the earlier mixed set')
Choose(delayed)
RunJob()
assert(table.getn(notifications) == 1 and Last() == delayed, 'late reentry notifies once and cancels fallback')
writeMode = 'unavailable'
Choose(mixed)
RunJob()
RunJob()
assert(table.getn(notifications) == 1, 'isolation does not publish an unavailable read as an empty selection')
writeMode = 'silent'
Choose(mixed)
RunJob()
assert(table.getn(notifications) == 2 and Last() == selected and selected[1] == b,
    'no-callback fallback forwards only an exact corrected set')

Reset()
selected = {a, c, off, different}
lock:Toggle()
selected = {b, a}
local view = {Width = function() return 100 end, Height = function() return 100 end}
function view:Project(p) return { x = p[1], y = p[3] } end
local event = {Type = 'ButtonDClick'}
rollover = {entityId = 1, blueprintId = 'tank', userUnit = a}
assert(lock:DoubleClick(view, event) and table.getn(selected) == 2 and selected[1] == a and selected[2] == c,
    'explicit group selection keeps target first and excludes off-view, other types and unlocked units')
assert(lock:DoubleClick(view, event) and table.getn(writes) == 1, 'handled no-change click does not write')
mode = true
assert(not lock:DoubleClick(view, event), 'command-mode gesture passes through')
mode = false
rollover.userUnit = b
assert(not lock:DoubleClick(view, event), 'mismatched target handle cannot consume a gesture')
Choose({a,b})
RunJob()
assert(selected[1] == b and table.getn(selected) == 1, 'a previous double-click has no effect on a later mixed selection')

Reset()
selected = {a,b,c}
lock:Toggle()
a.dead = true
b.army = 2
local replacement = Unit(3, 45)
local visited = 0
lock:Visit(function() visited = visited + 1 end)
assert(visited == 0 and not lock:HasLocks(), 'dead, transferred, and reused entity IDs are pruned')
selected = {replacement}
lock:Toggle()
Choose({replacement, off})
lock:Destroy()
RunJob()
assert(not next(writes) and not lock:HasLocks() and not lock:Toggle(), 'match teardown invalidates queued work and lock state')
assert(not mod.Create(cfg):HasLocks(), 'next match has an empty registry')
Reset()
selected = {replacement}
lock:Toggle()
replacement.army, focus = 2, 2
visited = 0
lock:Visit(function() visited = visited + 1 end)
assert(visited == 0 and not lock:HasLocks(), 'transfer and focus change cannot reassign an old lock to its new owner')
assert(mod.DelisActive({{uid='delis-better-selection-control-v6'}})
    and not mod.DelisActive({{uid='another-mod'}}) and not mod.DelisActive(nil),
    'only the verified UID in the active set disables lock behavior')

print('PASS: selection lock registry, guarded correction, stock coexistence, and explicit double-click')
