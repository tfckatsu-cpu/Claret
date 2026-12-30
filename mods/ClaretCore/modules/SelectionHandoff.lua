-- Direct hook handoff. Core's wrappers always forward.
-- Only the trusted host factories may supply the actual game module. The
-- Hotbuild owner must verify its live lock, view and sink before committing.
local ownershipModule = import('/mods/ClaretCore/modules/SelectionOwnership.lua')

function Create(roster, expected)
    local ownership = ownershipModule.Create(roster, expected)
    local token, active, lock = nil, false, nil
    local target, terminal = nil, false
    local coreFilter, coreSelection, outerFilter, outerSelection
    local filterPredecessor, selectionPredecessor
    local invalid = false
    local service = {}

    local function isActive(value)
        return not terminal and active and token ~= nil and rawequal(value, token)
    end

    local function audit(value)
        return not terminal and not invalid and token ~= nil and rawequal(value, token)
            and type(target) == 'table' and coreFilter ~= nil and coreSelection ~= nil
            and rawequal(filterPredecessor, coreFilter) and rawequal(selectionPredecessor, coreSelection)
            and rawequal(rawget(target, 'DeselectSelens'), outerFilter)
            and rawequal(rawget(target, 'OnSelectionChanged'), outerSelection)
            and outerFilter ~= nil and outerSelection ~= nil
    end

    function service:Claim(identity)
        if terminal then return false, 'terminal' end
        if token ~= nil then return false, 'duplicate' end
        local ok, value = ownership:Claim(1, identity)
        if ok then token = value end
        return ok, value
    end

    function service:WrapFilter(original, module)
        if terminal or active then return original end
        if coreFilter ~= nil or type(original) ~= 'function' or type(module) ~= 'table'
            or (target ~= nil and not rawequal(module, target)) then invalid = true; return original end
        target = module
        coreFilter = function(selection) return original(selection) end
        return coreFilter
    end

    function service:WrapSelection(original, module)
        if terminal or active then return original end
        if coreSelection ~= nil or type(original) ~= 'function' or type(module) ~= 'table'
            or (target ~= nil and not rawequal(module, target)) then invalid = true; return original end
        target = module
        coreSelection = function(old, new, added, removed)
            return original(old, new, added, removed)
        end
        return coreSelection
    end

    function service:BindFilter(value, module, predecessor, wrapper)
        if terminal or active or not token or not rawequal(value, token)
            or target == nil or coreFilter == nil or coreSelection == nil
            or not rawequal(module, target) or not rawequal(predecessor, coreFilter)
            or outerFilter ~= nil or type(wrapper) ~= 'function'
            or rawequal(wrapper, coreFilter) or rawequal(wrapper, coreSelection)
            or (outerSelection ~= nil and rawequal(wrapper, outerSelection)) then return false end
        filterPredecessor, outerFilter = predecessor, wrapper
        return true
    end

    function service:BindSelection(value, module, predecessor, wrapper)
        if terminal or active or not token or not rawequal(value, token)
            or target == nil or coreFilter == nil or coreSelection == nil
            or not rawequal(module, target) or not rawequal(predecessor, coreSelection)
            or outerSelection ~= nil or type(wrapper) ~= 'function'
            or rawequal(wrapper, coreFilter) or rawequal(wrapper, coreSelection)
            or (outerFilter ~= nil and rawequal(wrapper, outerFilter)) then return false end
        selectionPredecessor, outerSelection = predecessor, wrapper
        return true
    end

    function service:Audit(value)
        return audit(value)
    end

    -- Caller is responsible for verifying the exact live lock, view and real
    -- quick-repeat sink in PostCreateUI. Method shape alone is not readiness.
    -- Any failed commit permanently retires broker authorization.
    function service:CommitFromOwner(value, candidate, sink)
        if not rawequal(value, token) or token == nil then return false, 'token' end
        if terminal or active then return false, 'terminal' end
        if not audit(value) then terminal = true; ownership:Fail(value); return false, 'audit' end
        if type(candidate) ~= 'table' or type(rawget(candidate, 'ObserveFilter')) ~= 'function'
            or type(rawget(candidate, 'ObserveSelection')) ~= 'function'
            or type(sink) ~= 'function' then
            terminal = true; ownership:Fail(value); return false, 'adapter'
        end
        local ok, reason = ownership:RegisterSink(value, sink)
        if not ok then terminal = true; ownership:Fail(value); return false, reason end
        ok, reason = ownership:ReportLock(value, 'active')
        if not ok then terminal = true; ownership:Fail(value); return false, reason end
        ok, reason = ownership:FinishInit(value)
        if not ok then terminal = true; ownership:Fail(value); return false, reason end
        local branch, eligible = ownership:Status()
        if branch ~= 'claimed' or not eligible or not audit(value) then
            terminal = true
            ownership:Fail(value)
            return false, 'audit'
        end
        lock = candidate
        active = true
        return true
    end

    function service:IsActive(value)
        return isActive(value)
    end

    function service:Filter(value, selection)
        if not isActive(value) then error('inactive selection handoff', 0) end
        return lock:ObserveFilter(filterPredecessor, selection)
    end

    function service:Selection(value, ignored, old, new, added, removed)
        if not isActive(value) then error('inactive selection handoff', 0) end
        return lock:ObserveSelection(selectionPredecessor, ignored, old, new, added, removed)
    end

    function service:Downgrade(value)
        if terminal or not token or not rawequal(value, token) then return false end
        active, lock, terminal = false, nil, true
        ownership:Fail(value)
        return true
    end

    function service:Destroy()
        active, lock, token, terminal = false, nil, nil, true
        target, coreFilter, coreSelection, outerFilter, outerSelection = nil, nil, nil, nil, nil
        filterPredecessor, selectionPredecessor = nil, nil
        ownership:Destroy()
    end
    return service
end

-- A match can grant the gate only before ReUI applies its hook factories.
-- Missing or incompatible participants leave the existing hook path alone.
function Install(core, isReplay, isReady)
    if isReplay ~= false then return end
    local roster = rawget(_G, '__active_mods')
    if type(roster) ~= 'table' then return end
    local manifest = {}
    doscript('/mods/ClaretCore/mod_info.lua', manifest)
    local inspect = import('/mods/ClaretCore/modules/SelectionPreflight.lua').Inspect
    local branch, expected = inspect(roster, isReplay, manifest.uid)
    if branch == 'none' then
        return import('/mods/ClaretCore/modules/SelectionStandalone.lua').Install(core, function()
            return rawequal(rawget(_G, '__active_mods'), roster)
                and inspect(roster, isReplay, manifest.uid) == 'none'
        end)
    end
    if branch ~= 'supported-hotbuild' then return end
    local expectedUid = rawget(expected, 'uid')
    local broker = Create(branch, expected)
    local sealed, claimed, closed = false, false, false

    local function Matches(currentRoster, identity)
        if not rawequal(currentRoster, roster) or not rawequal(rawget(_G, '__active_mods'), roster)
            or not rawequal(identity, expected) or rawget(expected, 'uid') ~= expectedUid then return false end
        local currentBranch, current = inspect(roster, isReplay, manifest.uid)
        return currentBranch == branch and rawequal(current, expected)
    end

    core.Hook('/lua/ui/game/gamemain.lua', 'DeselectSelens', function(original, module)
        sealed = true
        if not closed and claimed then return broker:WrapFilter(original, module) end
        return original
    end)
    core.Hook('/lua/ui/game/gamemain.lua', 'OnSelectionChanged', function(original, module)
        sealed = true
        if not closed and claimed then return broker:WrapSelection(original, module) end
        return original
    end)

    return {
        Claim = function(currentRoster, identity)
            if closed or sealed or claimed or not Matches(currentRoster, identity) then return end
            local ok, token = broker:Claim(identity)
            if not ok then return end
            claimed = true
            return {
                BindFilter = function(module, original, wrapper)
                    return broker:BindFilter(token, module, original, wrapper)
                end,
                BindSelection = function(module, original, wrapper)
                    return broker:BindSelection(token, module, original, wrapper)
                end,
                Commit = function(current, lock, sink)
                    if closed or not isReady() or not Matches(current, identity) then return false end
                    return broker:CommitFromOwner(token, lock, sink)
                end,
                IsActive = function() return broker:IsActive(token) end,
                Filter = function(selection) return broker:Filter(token, selection) end,
                Selection = function(ignored, old, new, added, removed)
                    return broker:Selection(token, ignored, old, new, added, removed)
                end,
                Revoke = function() return broker:Downgrade(token) end,
            }
        end,
        Destroy = function()
            closed = true
            broker:Destroy()
        end,
    }
end
