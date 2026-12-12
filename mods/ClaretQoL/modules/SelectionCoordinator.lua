-- Staged selection coordinator. This module installs no hooks and does not
-- start itself; its host owns stock dispatch, roster verification and teardown.
local empty = {}

local function Dense(selection)
    if type(selection) ~= 'table' then return false end
    local count, maximum = 0, 0
    for key in pairs(selection) do
        if type(key) ~= 'number' or key < 1 or key ~= math.floor(key) then return false end
        count = count + 1
        if key > maximum then maximum = key end
    end
    return count == maximum
end

local function Copy(selection)
    local result = {}
    for i, unit in ipairs(selection or empty) do result[i] = unit end
    return result
end

local function Same(a, b)
    if not Dense(a) or not Dense(b) or table.getn(a) ~= table.getn(b) then return false end
    for i, unit in ipairs(a) do if b[i] ~= unit then return false end end
    return true
end

-- A policy may only remove members, retaining their order and never duplicates.
local function Subset(original, filtered)
    if not Dense(original) or not Dense(filtered) or table.getn(filtered) == 0 then return false end
    local index, seen = 1, {}
    for _, unit in ipairs(filtered) do
        if seen[unit] then return false end
        seen[unit] = true
        while index <= table.getn(original) and original[index] ~= unit do index = index + 1 end
        if index > table.getn(original) then return false end
        index = index + 1
    end
    return true
end

local function PreservesPrior(old, added, locked, filtered)
    local wasSelected, wasAdded, kept = {}, {}, {}
    for _, unit in ipairs(old) do wasSelected[unit] = true end
    for _, unit in ipairs(added) do wasAdded[unit] = true end
    for _, unit in ipairs(filtered) do kept[unit] = true end
    for _, unit in ipairs(locked) do
        if (wasSelected[unit] or not wasAdded[unit]) and not kept[unit] then return false end
    end
    return true
end

function Create(config)
    local alive, generation, revision = true, 0, 0
    local suppressQoL, suppressAll = 0, 0
    local policy
    local service = {}

    -- Invalidate on every observed event, including ignored and removal-only
    -- events. The host must also call this on visibility/army/gate transitions.
    function service:Invalidate()
        generation = generation + 1
    end

    function service:RegisterPolicy(version, callback)
        if not alive or version ~= 1 or type(callback) ~= 'function' then return false end
        revision = revision + 1
        self:Invalidate()
        policy = callback
        return true
    end

    function service:UnregisterPolicy(callback)
        if callback ~= policy then return false end
        policy = nil
        revision = revision + 1
        self:Invalidate()
        return true
    end

    -- Synchronous scopes only: callers must not hold either across a yield.
    -- Every entry cancels older work, including lock-only work from an outer
    -- scope. Only work created in the final QoL-only scope may survive exit.
    function service:Suppress(kind, callback)
        if not alive or (kind ~= 'qol' and kind ~= 'all') or type(callback) ~= 'function' then return false end
        self:Invalidate()
        if kind == 'all' then suppressAll = suppressAll + 1 else suppressQoL = suppressQoL + 1 end
        local ok, result = pcall(callback)
        if kind == 'all' then suppressAll = suppressAll - 1 else suppressQoL = suppressQoL - 1 end
        if kind == 'all' then self:Invalidate() end
        return ok, result
    end

    -- Called after exactly one stock dispatch by the host. A missing, changed,
    -- or ambiguous stock result never authorizes an additional correction.
    function service:Observe(frame)
        self:Invalidate()
        if not alive or suppressAll > 0 or type(frame) ~= 'table'
            or frame.stockChecked ~= true or frame.stockChanged ~= false
            or frame.ignored or frame.hidden or frame.restoring
            or not Dense(frame.candidate) or table.getn(frame.candidate) == 0
            or (frame.old ~= nil and not Dense(frame.old))
            or (frame.added ~= nil and not Dense(frame.added)) then return false end
        local candidate, old = Copy(frame.candidate), Copy(frame.old)
        local added = Copy(frame.added)
        local army = frame.army
        local currentGeneration, currentRevision = generation, revision
        local selectedPolicy = suppressQoL == 0 and policy or nil
        -- Unknown previous selection must not be interpreted as confirmed empty.
        local matched = frame.policyEligible == true and frame.old ~= nil and table.getn(added) > 0
        local context = {}
        if type(frame.context) == 'table' then
            for key, value in pairs(frame.context) do
                local kind = type(value)
                if type(key) ~= 'string'
                    or (kind ~= 'string' and kind ~= 'number' and kind ~= 'boolean') then return false end
                context[key] = value
            end
        elseif frame.context ~= nil then
            return false
        end
        config.Schedule(function()
            if not alive or generation ~= currentGeneration or revision ~= currentRevision
                or suppressAll > 0 or config.CanCommit(army) ~= true
                or not Same(config.CurrentSelection(), candidate) then return end
            for _, unit in ipairs(candidate) do
                if config.Valid(unit, army) ~= true then return end
            end
            local lockOk, locked = pcall(config.ApplyLock, Copy(candidate), army)
            if not lockOk or not Subset(candidate, locked) then return end
            locked = Copy(locked)
            local result = locked
            if matched and selectedPolicy and suppressQoL == 0 then
                local policyContext = {}
                for key, value in pairs(context) do policyContext[key] = value end
                local ok, filtered = pcall(selectedPolicy, Copy(locked), Copy(old), Copy(added), policyContext)
                if ok and Subset(locked, filtered) and PreservesPrior(old, added, locked, filtered) then
                    result = Copy(filtered)
                end
            end
            if Same(result, candidate) then return end
            if not alive or generation ~= currentGeneration or revision ~= currentRevision
                or suppressAll > 0 or config.CanCommit(army) ~= true
                or not Same(config.CurrentSelection(), candidate) then return end
            for _, unit in ipairs(result) do
                if config.Valid(unit, army) ~= true then return end
            end
            -- Validation can reenter selection handling and invalidate this job.
            if not alive or generation ~= currentGeneration or revision ~= currentRevision
                or suppressAll > 0 then return end
            config.Write(Copy(result))
        end)
        return true
    end

    function service:Destroy()
        alive = false
        policy = nil
        revision = revision + 1
        self:Invalidate()
    end

    return service
end
