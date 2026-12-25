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

local function CopyRoster(list)
    if type(list) ~= 'table' then return nil end
    local copy, members, count = {}, {}, 0
    for i, unit in ipairs(list) do
        if members[unit] then return nil end
        copy[i], members[unit], count = unit, true, i
    end
    for key in pairs(list) do
        if copy[key] == nil then return nil end
    end
    return copy, members, count
end

-- Replacement boxes may narrow the whole roster. Additive policies always
-- supply both membership sets to protect previously selected units.
local function OrderedSubset(source, result, old, added, allowSame)
    if source == result then return allowSame and source or nil end
    local copy, _, count = CopyRoster(result)
    local maximum = table.getn(source)
    if not count or count == 0 or count > maximum or (count == maximum and not allowSame) then return nil end
    local i = 1
    for _, unit in ipairs(source) do
        if rawequal(unit, copy[i]) then i = i + 1
        elseif old and (old[unit] or not added[unit]) then return nil end
    end
    if i == count + 1 then return copy end
end

function Create(config)
    local filterMixed = config.FilterMixed
    assert(type(filterMixed) == 'function', 'selection lock filter required')
    local locks = {}
    local alive, generation, restoring = true, 0, 0
    local builderEpoch, correcting = 0, false
    local builder = config.Builder
    if type(builder) ~= 'table' or type(builder.Capture) ~= 'function'
        or type(builder.IsCurrent) ~= 'function' or type(builder.Apply) ~= 'function'
        or type(config.CanBuildSelection) ~= 'function' then builder = nil end
    local current
    local explicit, selectingExplicit
    local service = {}
    local box
    if builder and config.Owner and type(rawget(builder, 'AttachBox')) == 'function' then
        local ok, controller = pcall(builder.AttachBox, config.Owner)
        if ok then box = controller
        else WARN('[ClaretHotbuild] Box selection unavailable: ' .. tostring(controller)) end
    end

    local function Valid(unit, army)
        if not unit or IsDestroyed(unit) or unit:IsDead()
            or army < 1 or unit:GetArmy() ~= army then return nil end
        local id = unit:GetEntityId()
        if GetUnitById(id) == unit then return id end
    end

    -- Focus changes in Union do not transfer unit ownership. Park each army's
    -- deliberate locks without reading or projecting the inactive roster.
    local expectedFocus
    local function FocusReady(army)
        if expectedFocus ~= nil and expectedFocus ~= army then return false end
        expectedFocus = nil
        return true
    end
    function service:FocusChanged(army)
        expectedFocus = army
        explicit = nil
        generation, builderEpoch = generation + 1, builderEpoch + 1
        -- The getter may not settle until after this notification. Retire
        -- any not-yet-consumed box receipt even if the army later returns.
        local cancel = box and rawget(box, 'CancelGesture')
        if type(cancel) == 'function' then
            local ok, err = pcall(cancel)
            if not ok then WARN('[ClaretHotbuild] Box focus cleanup: ' .. tostring(err)) end
        end
    end
    local function ArmyLocks(army)
        return FocusReady(army) and locks[army] or empty
    end

    local function Locked(unit, army)
        if IsDestroyed(unit) then return false end
        local id = unit:GetEntityId()
        return ArmyLocks(army)[id] == unit and Valid(unit, army) == id
    end

    function service:Visit(visitor)
        local army = GetFocusArmy()
        local roster = FocusReady(army) and locks[army]
        if not roster then return end
        for id, unit in pairs(roster) do
            if IsDestroyed(unit) or unit:IsDead() or unit:GetArmy() ~= army or unit:GetEntityId() ~= id then
                roster[id] = nil
            else
                local actual = GetUnitById(id)
                if actual == unit then visitor(id, unit)
                elseif actual then roster[id] = nil end
                -- No current handle is not proof of death or replacement.
            end
        end
        if not next(roster) then locks[army] = nil end
    end

    function service:HasLocks()
        return alive and next(ArmyLocks(GetFocusArmy())) ~= nil
    end

    function service:CanFade(id, unit)
        local army = GetFocusArmy()
        return alive and FocusReady(army) and Valid(unit, army) == id
    end

    function service:Toggle()
        if not alive or restoring > 0 or config.IsIgnored() then return false end
        local army = GetFocusArmy()
        if not FocusReady(army) then return false end
        local ids, unlock = {}, true
        for _, unit in ipairs(GetSelectedUnits() or empty) do
            local id = Valid(unit, army)
            if id then
                ids[id] = unit
                if ArmyLocks(army)[id] ~= unit then unlock = false end
            end
        end
        if not next(ids) then return false end
        local roster = locks[army] or {}
        for id, unit in pairs(ids) do roster[id] = not unlock and unit or nil end
        locks[army] = next(roster) and roster or nil
        return true
    end

    function service:ToggleHovered()
        if not alive or restoring > 0 or config.IsIgnored() or not config.CanHover() then return false end
        local info = GetRolloverInfo()
        local unit = info and info.userUnit
        local army = GetFocusArmy()
        if not FocusReady(army) then return false end
        local id = unit and Valid(unit, army)
        if not id or info.entityId ~= id or info.blueprintId ~= unit:GetUnitId() then return false end
        local roster = locks[army] or {}
        roster[id] = not Locked(unit, army) and unit or nil
        locks[army] = next(roster) and roster or nil
        return true
    end

    local function Mixed(selection)
        return filterMixed(selection, Locked, GetFocusArmy())
    end

    local function Schedule(work, nextFrame)
        config.Schedule(function()
            local ok, err = pcall(work)
            if not ok then config.Fail(err) end
        end, nextFrame)
    end

    local function CaptureBuilder(frame, old, added)
        if type(added) ~= 'table' or table.getn(added) == 0 or not config.CanBuildSelection() then return end
        local context = builder.Capture()
        if type(context) ~= 'table' then return end
        local before, prior = CopyRoster(old)
        local delta, additions, count = CopyRoster(added)
        if not before or not count or count == 0 or (count < 2 and not rawget(context, 'skipAssisting')) then return end
        frame.builder = {
            context = context, before = before, delta = delta,
            prior = prior, additions = additions, army = GetFocusArmy(),
        }
    end

    local function ApplyBuilder(frame, source, apply)
        local data = frame.builder
        if not config.CanBuildSelection() or not builder.IsCurrent(data.context)
            or GetFocusArmy() ~= data.army then return nil end
        local input = CopyRoster(source)
        if not input then return nil end
        return OrderedSubset(source, apply(input, data.before, data.delta, data.context),
            data.prior, data.additions)
    end

    local function CaptureBox(frame, old, added, removed)
        local gesture = box.Take()
        if gesture and frame and not frame.explicit and not frame.restoring and not correcting and not frame.bypassLock
            and config.CanBuildSelection() then
            frame.box = gesture
            frame.boxArmy = GetFocusArmy()
            local capture = rawget(builder, 'CaptureBoxPolicy')
            if gesture.releaseX and capture then
                local before, prior = CopyRoster(old)
                local delta, fresh = CopyRoster(added)
                local _, omitted = CopyRoster(removed)
                local native, live = CopyRoster(frame.candidate)
                local valid = before and delta and omitted and live
                if valid then
                    for unit in pairs(live) do
                        if (not prior[unit]) ~= (fresh[unit] == true) then valid = false end
                    end
                    for unit in pairs(prior) do
                        if (not live[unit]) ~= (omitted[unit] == true) then valid = false end
                    end
                    for unit in pairs(fresh) do if not live[unit] then valid = false end end
                    for unit in pairs(omitted) do if not prior[unit] then valid = false end end
                end
                if valid then
                    frame.boxPolicy = {context = capture(), before = before, prior = prior, delta = delta,
                        omitted = omitted, native = native, nativeMembers = live}
                end
            end
        end
    end

    local function ApplyBox(frame, source)
        if not box or frame.builderEpoch ~= builderEpoch or frame.boxArmy ~= GetFocusArmy()
            or not config.CanBuildSelection() then return end
        local input, members = CopyRoster(source)
        if not input then return end
        local policy = frame.boxPolicy
        local recover = rawget(box, 'MissingSACUsV2')
        local delta, additions
        if type(recover) == 'function' and type(rawget(box, 'IsCurrentGesture')) == 'function'
            and type(rawget(box, 'CancelGesture')) == 'function'
            and policy and policy.context and builder.IsCurrent(policy.context) then
            delta, additions = CopyRoster(policy.delta)
            local ok, extra = pcall(recover, frame.box, policy.native)
            if not ok then WARN('[ClaretHotbuild] SACU box recovery: ' .. tostring(extra)) end
            if ok and extra then
                for _, unit in ipairs(policy.native) do members[unit] = true end
                for _, unit in ipairs(extra) do
                    if not members[unit] and not policy.omitted[unit] and Valid(unit, frame.boxArmy) and not Locked(unit, frame.boxArmy)
                        and (unit:IsInCategory('SUBCOMMANDER') or unit:IsInCategory('SACU_BEHAVIOR')) then
                        table.insert(input, unit)
                        if not additions[unit] then table.insert(delta, unit); additions[unit] = true end
                        members[unit] = true
                    end
                end
            end
        end
        local expanded = table.getn(input) > table.getn(source)
        if expanded then
            if policy.context.skipAssisting then
                local result = builder.ApplyAssist(CopyRoster(input), policy.before, delta, policy.context)
                input = OrderedSubset(input, result, policy.prior, additions, true)
                if not input then return end
            end
            if service:HasLocks() then input = Mixed(input) or input end
        end
        local baseline = expanded and CopyRoster(input) or source
        local result = box.Apply(input, frame.box, policy and policy.native or frame.candidate)
        local narrowed = OrderedSubset(baseline, result)
        if expanded and not narrowed and result and SameSelection(baseline, result) then narrowed = baseline end
        if narrowed and not SameSelection(source, narrowed) then
            frame.expanded = expanded
            return narrowed
        end
    end

    local function TrustedExpansion(frame, roster)
        if not frame.expanded then return true end
        local army = frame.boxArmy
        local policy = frame.boxPolicy
        local ok, current = pcall(builder.IsCurrent, policy.context)
        if army ~= GetFocusArmy() or config.IsIgnored() or frame.builderEpoch ~= builderEpoch
            or not ok or not current then return false end
        -- Recheck the view lease, input epoch, options and projection after
        -- the optional policy callbacks, without repeating the army scan.
        local check = box and rawget(box, 'IsCurrentGesture')
        local valid, owns = pcall(check, frame.box, roster, policy.nativeMembers)
        if not valid or owns ~= true then return false end
        for _, u in ipairs(roster) do
            if not Valid(u, army) or not policy.nativeMembers[u] and Locked(u, army) then return false end
        end
        return true
    end

    local function Finish(frame)
        if not alive or frame.generation ~= generation then return end
        local candidate = frame.candidate or empty
        local hasLocks = not frame.bypassLock and service:HasLocks()
        local count = table.getn(candidate)
        if frame.stockChanged or (count > 0 and not frame.stockChecked) then
            -- The stock path owns the correction (or the contract is unknown).
            -- Its subsequent unignored callback is authoritative.
            if not hasLocks then config.Notify(candidate) end
            return
        end
        local lockPending = hasLocks and not frame.restoring and count >= 2 and not not Mixed(candidate)
        local builderPending = frame.builder and frame.builderEpoch == builderEpoch and frame.stockChecked and count >= 2
        local boxPending = frame.box and frame.builderEpoch == builderEpoch and frame.stockChecked and count > 0
        if boxPending then boxPending = count >= 2 or frame.box.releaseX and frame.box.landFirst end
        -- Builder-only work must not hide a selection change from quick repeat.
        if not lockPending then config.Notify(candidate) end
        if not lockPending and not builderPending and not boxPending then return end
        local snapshot = {}
        for i, unit in ipairs(candidate) do snapshot[i] = unit end
        Schedule(function()
            if not alive or frame.generation ~= generation or restoring > 0 or config.IsIgnored() then return end
            if not lockPending and frame.builderEpoch ~= builderEpoch then return end
            local live = GetSelectedUnits()
            if not live then return end -- Unknown at this point, not a confirmed empty selection.
            if not SameSelection(snapshot, live) then
                config.Notify(live)
                return
            end
            local mixed = not frame.bypassLock and service:HasLocks() and Mixed(live)
            -- A new lock must not turn a builder-only event into a second correction.
            if not lockPending and mixed then return end
            local filtered = lockPending and mixed
            if builderPending and frame.builderEpoch == builderEpoch then
                -- An optional policy or UI guard failure must not disable the lock.
                local ok, built = pcall(ApplyBuilder, frame, filtered or live, builder.Apply)
                if ok and built then filtered = built end
            end
            if boxPending then
                local ok, narrowed = pcall(ApplyBox, frame, filtered or live)
                if ok and narrowed then filtered = narrowed end
            end
            if not filtered then
                if lockPending then config.Notify(live) end
                return
            end
            local army = GetFocusArmy()
            for _, unit in ipairs(live) do
                if not Valid(unit, army) then
                    if lockPending then config.Notify(live) end
                    return
                end
            end
            -- Check again after optional Claret/foreign read callbacks.
            if not TrustedExpansion(frame, filtered) then
                -- Discard the optional expansion without losing an existing
                -- independent lock correction when its own lease still holds.
                filtered = lockPending and Mixed(live)
                if not filtered then
                    if lockPending and alive and frame.generation == generation and not config.IsIgnored()
                        and army == GetFocusArmy() and SameSelection(snapshot, GetSelectedUnits()) then config.Notify(live) end
                    return
                end
            end
            if not alive or frame.generation ~= generation or restoring > 0 or config.IsIgnored()
                or army ~= GetFocusArmy() or not SameSelection(snapshot, GetSelectedUnits()) then return end
            local previous = correcting
            correcting = frame
            local ok, err = pcall(SelectUnits, filtered)
            correcting = previous
            if not ok then error(err, 0) end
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
            -- FAF can remove low-priority units before its delayed SelectUnits.
            -- Its follow-up event no longer carries the original additions.
            local applyAssist = frame.builder and rawget(builder, 'ApplyAssist')
            if changed == true and type(filtered) == 'table' and type(applyAssist) == 'function' then
                local ok, result = pcall(ApplyBuilder, frame, filtered, applyAssist)
                if ok and result then filtered = result end
            end
            if changed == true and frame.box and type(filtered) == 'table' then
                -- FAF owns this write; a later callback cannot recover the drag.
                if service:HasLocks() then filtered = Mixed(filtered) or filtered end
                local ok, narrowed = pcall(ApplyBox, frame, filtered)
                if ok and narrowed and TrustedExpansion(frame, narrowed)
                    and frame.generation == generation and frame.builderEpoch == builderEpoch then filtered = narrowed end
            end
        end
        return filtered, changed
    end

    -- A programmatic Spending row is a deliberate roster, not a map gesture.
    -- Only its first synchronous, exact selection notification may bypass the
    -- optional builder/assist/box policies. Native and lock filtering remain.
    function service:SelectExplicitRoster(army, selection)
        if not alive or selectingExplicit or current or restoring > 0 or correcting
            or config.IsIgnored() or army ~= GetFocusArmy() or not FocusReady(army)
            or not config.CanBuildSelection() then return false end
        local stamp = generation
        local roster, _, count = CopyRoster(selection)
        if not count or count == 0 then return false end
        for _, unit in ipairs(roster) do
            if not Valid(unit, army) then return false end
        end
        -- A row click cannot own a previous map gesture. Older providers
        -- have only the one-shot Take; current peers can retire held input.
        if box then
            local cancel = rawget(box, 'CancelGesture') or box.Take
            if type(cancel) ~= 'function' or not pcall(cancel) then return false end
        end
        if not alive or selectingExplicit or current or restoring > 0 or correcting
            or config.IsIgnored() or not config.CanBuildSelection()
            or army ~= GetFocusArmy() or not FocusReady(army) or generation ~= stamp then return false end
        -- Retire earlier deferred corrections even if the engine emits no
        -- notification for an unchanged selection.
        generation, builderEpoch = generation + 1, builderEpoch + 1
        selectingExplicit = true
        explicit = { army = army, roster = roster, generation = generation }
        local ok, err = pcall(SelectUnits, roster)
        explicit, selectingExplicit = nil, false
        if not ok then
            WARN('[ClaretHotbuild] Explicit selection failed: ' .. tostring(err))
            return false
        end
        return true
    end

    function service:ObserveSelection(original, ignored, old, candidate, added, removed)
        local request = explicit
        explicit = nil
        if not alive or not FocusReady(GetFocusArmy()) then return original(old, candidate, added, removed) end
        builderEpoch = builderEpoch + 1
        local previous, frame = current, nil
        if not ignored then
            generation = generation + 1
            -- The selection event owns the modifier snapshot, not the deferred job.
            -- Also preserve it through synchronous reentry from our own correction.
            local bypassLock
            if correcting then
                bypassLock = correcting.bypassLock
            elseif service:HasLocks() and config.IsShiftHeld then
                bypassLock = config.IsShiftHeld()
            end
            frame = { generation = generation, candidate = candidate, restoring = restoring > 0,
                builderEpoch = builderEpoch, bypassLock = bypassLock }
            if request and request.generation + 1 == generation then
                local ok, matches = pcall(function()
                    local roster, _, count = CopyRoster(candidate)
                    if not count or count == 0 or request.army ~= GetFocusArmy()
                        or not SameSelection(request.roster, roster) then return false end
                    for _, unit in ipairs(roster) do
                        if not Valid(unit, request.army) then return false end
                    end
                    return frame.generation == generation and request.army == GetFocusArmy()
                end)
                frame.explicit = ok and matches
            end
            if builder and not frame.restoring and not correcting and not frame.explicit then
                pcall(CaptureBuilder, frame, old, added)
            end
        end
        if box then pcall(CaptureBox, frame, old, added, removed) end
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
        local army = GetFocusArmy()
        local roster = ArmyLocks(army)
        local target = info and roster[info.entityId]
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
        for _, id in ipairs(ids) do table.insert(units, roster[id]) end
        if not SameSelection(GetSelectedUnits(), units) then
            SelectUnits(units)
        end
        return true
    end

    function service:Destroy()
        alive = false
        explicit = nil
        locks = {}
        if box then
            local previous = box
            box = nil
            previous.Destroy()
        end
    end

    return service
end
