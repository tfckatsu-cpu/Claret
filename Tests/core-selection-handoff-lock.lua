table.getn = table.getn or function(t) return #t end
local ownership = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/SelectionOwnership.lua', 't', ownership),
    'ownership module loads')()
local handoff = setmetatable({import=function() return ownership end}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/SelectionHandoff.lua', 't', handoff),
    'handoff module loads')()

local function scenario(useBroker, useBuilder, bounce)
    local selected, jobs, notifications, writes, trace = {}, {}, {}, {}, {}
    local units = {}
    local function unit(id)
        local value = {}
        function value:GetEntityId() return id end
        function value:GetArmy() return 1 end
        function value:IsDead() return false end
        units[id] = value
        return value
    end
    local a, b, c = unit(1), unit(2), unit(3)
    local filter, selection
    local repeatEnv = setmetatable({
        GetSelectedUnits=function() return selected end,
        GetSystemTimeSeconds=function() return 1 end,
    }, {__index=_G})
    assert(loadfile('../mods/ClaretHotbuild/modules/ContextRepeat.lua', 't', repeatEnv),
        'quick-repeat module loads')()
    local quick = repeatEnv.Create({Execute=function() error('stale quick repeat must not run') end})
    local lockEnv = setmetatable({
        IsDestroyed=function() return false end,
        GetUnitById=function(id) return units[id] end,
        GetFocusArmy=function() return 1 end,
        GetSelectedUnits=function() return selected end,
        SelectUnits=function(unitsToSelect)
            table.insert(writes, unitsToSelect)
            local old = selected
            selected = unitsToSelect
            selection(old, unitsToSelect, {}, {a})
        end,
    }, {__index=_G})
    lockEnv.import = function(path)
        assert(path == '/mods/ClaretCore/modules/SelectionService.lua')
        local core = setmetatable({}, {__index=lockEnv})
        assert(loadfile('..' .. path, 't', core))()
        return core
    end
    assert(loadfile('../mods/ClaretHotbuild/modules/SelectionLock.lua', 't', lockEnv),
        'real selection lock loads')()
    local lock = lockEnv.Create({
        Builder=useBuilder and {
            Capture=function() return {} end,
            IsCurrent=function() return true end,
            Apply=function(selection, old, added)
                assert(selection[1] == b and selection[2] == c and old[1] == a and added[2] == c)
                return {b}
            end,
        } or nil,
        CanBuildSelection=function() return true end,
        IsIgnored=function() return false end,
        Schedule=function(callback) table.insert(jobs, callback) end,
        Notify=function(value)
            table.insert(notifications, value)
            quick:SelectionChangedQuick(value)
        end,
        Fail=function(err) error(err) end,
        CanDoubleClick=function() return false end,
        CanHover=function() return false end,
    })
    local identity, gameMain = {}, {}
    local router = handoff.Create('supported-hotbuild', identity)
    local claimed, token = router:Claim(identity)
    assert(claimed, 'Hotbuild reserves match')
    local coreFilter = router:WrapFilter(function(value)
        table.insert(trace, 'stock-filter')
        return value, false
    end, gameMain)
    local coreSelection = router:WrapSelection(function(old, new, added, removed)
        table.insert(trace, 'stock-selection')
        if table.getn(new) > 0 then filter(new) end
        return 'original-result'
    end, gameMain)
    filter = function(value)
        if router:IsActive(token) then return router:Filter(token, value) end
        return lock:ObserveFilter(coreFilter, value)
    end
    selection = function(old, new, added, removed)
        if router:IsActive(token) then
            return router:Selection(token, false, old, new, added, removed)
        end
        return lock:ObserveSelection(coreSelection, false, old, new, added, removed)
    end
    assert(router:BindFilter(token, gameMain, coreFilter, filter)
        and router:BindSelection(token, gameMain, coreSelection, selection), 'actual chain binds')
    gameMain.DeselectSelens, gameMain.OnSelectionChanged = filter, selection
    if useBroker then
        assert(router:CommitFromOwner(token, lock, function() end), 'ready owner commits')
    end
    selected = {a}
    quick:RememberQuick('key', {id='test'}, {focusArmy=1}, true)
    if bounce then
        selected = {b, c}
        selection({a}, selected, {b, c}, {a})
        assert(table.getn(jobs) == 1 and notifications[1] == selected,
            'builder-only event immediately invalidates quick repeat')
        selected = {a}
        selection({b, c}, selected, {a}, {b, c})
        table.remove(jobs, 1)()
        assert(not next(writes) and table.getn(notifications) == 2,
            'A → B → A invalidates the pending builder write')
        assert(not quick:ContinueQuick('key', {focusArmy=1, selection=selected}),
            'returning to A cannot revive the old quick repeat')
        lock:Destroy()
        router:Destroy()
        return table.concat(trace, ',')
    end
    assert(lock:Toggle(), 'fixture locks first unit')
    selected = useBuilder and {a, b, c} or {a, b}
    assert(selection({a}, selected, useBuilder and {b, c} or {b}, {}) == 'original-result',
        'original result preserved')
    assert(table.getn(jobs) == 1, 'one correction scheduled')
    table.remove(jobs, 1)()
    assert(table.getn(writes) == 1 and table.getn(writes[1]) == 1 and writes[1][1] == b,
        'one correction keeps unlocked unit')
    assert(table.getn(notifications) == 1 and notifications[1][1] == b,
        'real lock sends one settled notification')
    assert(not quick:ContinueQuick('key', {focusArmy=1, selection=selected}),
        'real quick-repeat state is invalidated when the settled selection changes')
    lock:Destroy()
    router:Destroy()
    return table.concat(trace, ',')
end
assert(scenario(false) == scenario(true), 'broker and legacy have identical real-lock traces')
assert(scenario(false, true) == scenario(true, true),
    'broker and legacy each combine lock and builder in one write')
assert(scenario(false, true, true) == scenario(true, true, true),
    'broker and legacy both invalidate quick repeat across a builder-only selection change')
print('PASS: handoff matches legacy with lock and builder selection')
