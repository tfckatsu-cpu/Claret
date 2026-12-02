-- Match-local selection policy. The stock filter never schedules our correction.
local empty = {}

local function SameSelection(a, b)
    if a == b then return true end
    a, b = a or empty, b or empty
    if table.getn(a) ~= table.getn(b) then return false end
    local members = {}
    for _, unit in ipairs(a) do members[unit] = true end
    for _, unit in ipairs(b) do if not members[unit] then return false end end
    return true
end

function DelisActive(mods)
    for _, mod in ipairs(mods or empty) do
        if mod.uid == 'delis-better-selection-control-v6' then return true end
    end
    return false
end

function Create(config)
    local locks = {}
    local alive, generation, restoring = true, 0, 0
    local current
    local service = {}

    local function Valid(unit, army)
        if not unit or IsDestroyed(unit) or unit:IsDead()
            or army < 1 or unit:GetArmy() ~= army then return nil end
        local id = unit:GetEntityId()
        if GetUnitById(id) == unit then return id end
    end

    local function Locked(unit, army)
        if IsDestroyed(unit) then return false end
        local id = unit:GetEntityId()
        local entry = locks[id]
        return entry and entry.unit == unit and entry.army == army and Valid(unit, army) == id
    end

    function service:Visit(visitor)
        local army = GetFocusArmy()
        for id, entry in pairs(locks) do
            if entry.army == army and Valid(entry.unit, army) == id then visitor(id, entry.unit)
            else locks[id] = nil end
        end
    end

    function service:HasLocks()
        return alive and next(locks) ~= nil
    end

    function service:Toggle()
        if not alive or restoring > 0 or config.IsIgnored() then return false end
        local army = GetFocusArmy()
        local ids, unlock = {}, true
        for _, unit in ipairs(GetSelectedUnits() or empty) do
            local id = Valid(unit, army)
            if id then
                ids[id] = unit
                local entry = locks[id]
                if not entry or entry.army ~= army or entry.unit ~= unit then unlock = false end
            end
        end
        if not next(ids) then return false end
        for id, unit in pairs(ids) do locks[id] = not unlock and { unit = unit, army = army } or nil end
        return true
    end

    function service:ToggleHovered()
        if not alive or restoring > 0 or config.IsIgnored() or not config.CanHover() then return false end
        local info = GetRolloverInfo()
        local unit = info and info.userUnit
        local army = GetFocusArmy()
        local id = unit and Valid(unit, army)
        if not id or info.entityId ~= id or info.blueprintId ~= unit:GetUnitId() then return false end
        locks[id] = not Locked(unit, army) and { unit = unit, army = army } or nil
        return true
    end

    local function Mixed(selection)
        local unlocked, hasLocked = {}, false
        local army = GetFocusArmy()
        -- A group consisting solely of locked units is an intentional selection.
        for _, unit in ipairs(selection) do
            if Locked(unit, army) then hasLocked = true
            else table.insert(unlocked, unit) end
        end
        if hasLocked and table.getn(unlocked) > 0 then return unlocked end
    end

    local function Schedule(work)
        config.Schedule(function()
            local ok, err = pcall(work)
            if not ok then config.Fail(err) end
        end)
    end

    local function Finish(frame)
        if not alive or frame.generation ~= generation then return end
        local candidate = frame.candidate or empty
        if not service:HasLocks() then
            config.Notify(candidate)
            return
        end
        local count = table.getn(candidate)
        if frame.stockChanged or (count > 0 and not frame.stockChecked) then
            -- The stock path owns the correction (or the contract is unknown).
            -- Its subsequent unignored callback is authoritative.
            return
        end
        if frame.restoring or count < 2 or not Mixed(candidate) then
            config.Notify(candidate)
            return
        end
        local snapshot = {}
        for i, unit in ipairs(candidate) do snapshot[i] = unit end
        Schedule(function()
            if not alive or frame.generation ~= generation or restoring > 0 or config.IsIgnored() then return end
            local live = GetSelectedUnits()
            if not live then return end -- Unknown at this point, not a confirmed empty selection.
            if not SameSelection(snapshot, live) then
                config.Notify(live)
                return
            end
            local filtered = service:HasLocks() and Mixed(live)
            if not filtered then config.Notify(live); return end
            local army = GetFocusArmy()
            for _, unit in ipairs(live) do
                if not Valid(unit, army) then config.Notify(live); return end
            end
            SelectUnits(filtered)
            if not alive or frame.generation ~= generation or config.IsIgnored() then return end
            -- A synchronous callback already notified; a late callback can do
            -- the same. Only accept a fallback read of the exact corrected set.
            local function NotifyIfSettled()
                if not alive or frame.generation ~= generation or config.IsIgnored() then return end
                local settled = GetSelectedUnits()
                if settled and SameSelection(settled, filtered) then config.Notify(settled); return true end
            end
            if not NotifyIfSettled() then Schedule(NotifyIfSettled) end
        end)
    end

    function service:ObserveFilter(original, selection)
        local filtered, changed = original(selection)
        local frame = current
        if frame and frame.candidate == selection then
            frame.stockChecked = frame.stockChecked or changed == false
            frame.stockChanged = frame.stockChanged or changed == true
        end
        return filtered, changed
    end

    function service:ObserveSelection(original, ignored, old, candidate, added, removed)
        if not alive then return original(old, candidate, added, removed) end
        local previous, frame = current, nil
        if not ignored then
            generation = generation + 1
            frame = { generation = generation, candidate = candidate, restoring = restoring > 0 }
        end
        current = frame
        local ok, result = pcall(original, old, candidate, added, removed)
        current = previous
        if not ok then error(result) end
        if frame then
            local finished, err = pcall(Finish, frame)
            if not finished then config.Fail(err) end
        end
        return result
    end

    function service:Restore(selection)
        generation = generation + 1
        restoring = restoring + 1
        local ok, err = pcall(SelectUnits, selection)
        restoring = restoring - 1
        if not ok then error(err) end
    end

    function service:DoubleClick(view, event)
        if not self:HasLocks() or restoring > 0 or config.IsIgnored()
            or not config.CanDoubleClick(view, event) then return false end
        local info = GetRolloverInfo()
        local entry = info and locks[info.entityId]
        local target = entry and entry.unit
        local army = GetFocusArmy()
        if not target or info.userUnit ~= target or not Locked(target, army)
            or target:GetUnitId() ~= info.blueprintId then return false end
        local width, height = view.Width(), view.Height()
        local function Inside(unit)
            local position = unit:GetPosition()
            local p = position and view:Project(position)
            return p and p.x >= 0 and p.x < width and p.y >= 0 and p.y < height
        end
        if not Inside(target) then return false end
        local ids = {}
        self:Visit(function(id, unit)
            if unit ~= target and unit:GetUnitId() == info.blueprintId and Inside(unit) then
                table.insert(ids, id)
            end
        end)
        table.sort(ids)
        local units = { target }
        for _, id in ipairs(ids) do table.insert(units, locks[id].unit) end
        if not SameSelection(GetSelectedUnits(), units) then
            SelectUnits(units)
        end
        return true
    end

    function service:Destroy()
        alive = false
        locks = {}
    end

    return service
end
