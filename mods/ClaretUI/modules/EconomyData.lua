-- Aggregate only UI-observed spenders. No ALLUNITS scan, score mirror or SIM data.
-- Ignore gaps below half of the smallest displayed decimal, not missing fields.
local SHORTFALL_STEP = 0.05
local COMMAND_WAIT = 2
local empty = {}
local channels = { 'mass', 'energy' }
-- FAF 3841 orders.lua: shields use the opposite bit polarity. Never guess
-- a weapon or ability toggle from the amount of energy a unit is using.
local switches = {
    [0] = 'RULEUTC_ShieldToggle', [3] = 'RULEUTC_IntelToggle',
    [4] = 'RULEUTC_ProductionToggle', [5] = 'RULEUTC_StealthToggle',
}
local structures = {
    { 'MASSEXTRACTION', 'extractors' }, { 'MASSSTORAGE', 'storage' },
    { 'MASSFABRICATION', 'fabricators' }, { 'FACTORY', 'factories' },
    { 'SHIELD', 'shields' }, { 'RADAR', 'radars' }, { 'SONAR', 'sonars' },
    { 'ENERGYPRODUCTION', 'power' },
}

function LegacyActive()
    local mods = rawget(_G, '__active_mods')
    if type(mods) ~= 'table' then return false end
    for key, entry in pairs(mods) do
        local mod = type(entry) == 'table' and entry or empty
        local uid = string.lower(tostring(mod.uid or key))
        if entry and (string.find(uid, '^53757072%-656d%-6545%-636f%-6e6f6d79')
            or mod.name == 'Supreme Economy Next' or mod.name == 'Supreme Economy') then
            return true
        end
    end
    return false
end

local function Rate(value)
    if type(value) == 'number' and value >= 0 and value - value == 0 then return value end
end

function HasShortfall(rate)
    return rate >= SHORTFALL_STEP
end

local function Channel(requested, delivered, produced)
    local demand, use, income = Rate(requested), Rate(delivered), Rate(produced)
    -- Match the negative side of FAF 3841 unitview.lua. Count a builder's
    -- own production once, never the output of its target or the whole army.
    local drain = math.max(demand or 0, use or 0) - (income or 0)
    if drain > 0 then
        return { drain = drain, demand = demand, delivered = use, produced = income }
    end
end

local function Owned(unit, army)
    return unit and not IsDestroyed(unit) and not unit:IsDead() and unit:GetArmy() == army
end

local function Id(value)
    if type(value) == 'number' or type(value) == 'string' then
        local id = tonumber(value)
        if id and id >= 0 and id < 4294967296 and id == math.floor(id) then return id end
    end
end

-- Keep classification independent of localization. A mixed group uses the
-- icon of its furthest project, with a stable tie break across samples.
local function Kind(bp)
    local hash = bp.CategoriesHash
    if not hash then
        hash = {}
        for _, name in ipairs(bp.Categories or empty) do hash[name] = true end
    end
    if hash.STRUCTURE then
        for _, pair in ipairs(structures) do
            if hash[pair[1]] then return pair[2] end
        end
    elseif hash.MOBILE and not hash.ENGINEER and not hash.COMMAND and not hash.EXPERIMENTAL then
        local tier = hash.TECH1 and 1 or hash.TECH2 and 2 or hash.TECH3 and 3
        local layer = hash.NAVAL and 'navy' or hash.AIR and 'air' or hash.LAND and 'land'
        if layer and tier then return layer, tier end
    end
end

local function UpkeepBit(bp)
    local caps = bp.General and bp.General.ToggleCaps
    if not caps or not (bp.CategoriesHash and bp.CategoriesHash.STRUCTURE) then return end
    local bit
    for index, name in pairs(switches) do
        if caps[name] then
            if bit then return end
            bit = index
        end
    end
    return bit
end

local function Read(unit, id, army, known)
    local focus = unit:GetFocus()
    if not Owned(focus, army) or focus:GetEntityId() == id then focus = nil end
    if focus and known then known[focus:GetEntityId()] = true end
    local econ = unit:GetEconData()
    if type(econ) ~= 'table' then return end
    local mass = Channel(econ.massRequested, econ.massConsumed, econ.massProduced)
    local energy = Channel(econ.energyRequested, econ.energyConsumed, econ.energyProduced)
    if not mass and not energy then return end

    local progress = Rate(unit:GetWorkProgress()) or 0
    -- An assistant can point at an active builder, rather than its project.
    -- Resolve one owned hop only; never inspect a foreign target's blueprint.
    local builder = focus
    if not builder and (progress > 0 or mass) then
        local guard = unit:GetGuardedEntity()
        if Owned(guard, army) then builder = guard end
    end
    if builder then
        local project = builder:GetFocus()
        if Owned(project, army) and project:GetEntityId() ~= id then
            focus = project
            if known then known[project:GetEntityId()] = true end
        end
    end
    local subject = focus or unit
    local bp = subject:GetBlueprint()
    if not bp then return end
    local kind, tier = Kind(bp)
    local name = kind or bp.BlueprintId or subject:GetUnitId()
    if type(name) ~= 'string' or name == '' then return end
    local work = focus ~= nil or progress > 0 and mass ~= nil
    if focus then
        local fraction = Rate(focus:GetFractionComplete()) or 0
        if fraction < 1 then progress = math.max(progress, fraction) end
    end
    local target = subject:GetEntityId()
    -- A pause applies to a single project, never every building of its type.
    local key = work and 'work:' .. target .. ':' .. name or 'use:' .. name .. ':' .. (tier or 0)
    local bit = not work and UpkeepBit(bp) or nil
    return { key = key, kind = kind, tier = tier, id = id, bp = bp, target = target, bit = bit,
        mass = mass, energy = energy, work = work, progress = work and math.min(progress, 1) or 0 },
        subject, focus and builder ~= focus and builder or nil
end

local function Accumulate(row, resource, cost)
    local stat = row[resource]
    if not stat then
        stat = { rate = 0, requested = 0, delivered = 0, produced = 0, gap = 0 }
        row[resource] = stat
    end
    stat.rate = stat.rate + cost.drain
    if cost.produced then stat.produced = stat.produced + cost.produced else stat.noIncome = true end
    if cost.delivered then stat.delivered = stat.delivered + cost.delivered else stat.noUse = true end
    if cost.demand then stat.requested = stat.requested + cost.demand else stat.noRequest = true end
    stat.partial = stat.noIncome or stat.noUse or stat.noRequest
    if cost.demand and cost.delivered then
        stat.gap = stat.gap + math.max(0, cost.demand - cost.delivered)
    end
    if HasShortfall(stat.gap) then row.short = true end
end

local function Rank(list, totals)
    -- Compare shares within each resource, not raw energy against mass.
    for _, row in ipairs(list) do
        row.share = math.max(row.mass and row.mass.rate / totals.mass.rate or 0,
            row.energy and row.energy.rate / totals.energy.rate or 0)
    end
    table.sort(list, function(a, b)
        if a.pin and b.pin then return a.pin < b.pin or a.pin == b.pin and a.key < b.key end
        if a.pin or b.pin then return not a.pin end
        if a.short ~= b.short then return a.short == true end
        return a.share > b.share or a.share == b.share and a.key < b.key
    end)
    -- Move paused or resuming rows back to their original rank.
    for i, row in ipairs(list) do
        if row.pin and row.pin < i then
            table.remove(list, i)
            table.insert(list, row.pin, row)
        end
    end
    for i, row in ipairs(list) do row.position = i end
end

local function Group(rows)
    local result = { projects = {}, upkeep = {}, byKey = {}, total = {} }
    local workTotal = {}
    for id, item in pairs(rows) do
        local row = result.byKey[item.key]
        if not row then
            row = { key = item.key, items = {}, lead = item, paused = 0 }
            result.byKey[item.key] = row
            table.insert(item.work and result.projects or result.upkeep, row)
        end
        table.insert(row.items, item)
        if item.progress > row.lead.progress or item.progress == row.lead.progress and id < row.lead.id then
            row.lead = item
        end
        if not item.resuming and (item.work or item.bit) then row.controllable = true end
        if item.pin then row.pin = item.pin end
        if item.pin and not item.resuming then
            row.paused = row.paused + 1
        else
            for _, resource in ipairs(channels) do
                local cost = item[resource]
                if cost then
                    Accumulate(row, resource, cost)
                    Accumulate(item.work and workTotal or result.total, resource, cost)
                end
            end
        end
    end
    Rank(result.projects, workTotal)
    Rank(result.upkeep, result.total)
    return result
end

local function HasCommand(list, name)
    if not list then return false end
    if list[name] then return true end
    for _, value in ipairs(list) do if value == name then return true end end
    return false
end

local function Paused(unit, item)
    if item.work then return GetIsPaused({ unit }) end
    local state = GetScriptBit({ unit }, item.bit)
    if type(state) ~= 'boolean' then return end
    if item.bit == 0 then return not state end
    return state
end

function Create(army)
    local known, offsets, pending = {}, {}, nil
    local held, published = {}, {}
    local roster = {}
    local function Drop(id)
        known[id], held[id], published[id] = nil, nil, nil
        if pending then pending.rows[id] = nil end
    end
    -- A panel-held receipt retains its original target across samples. A paused
    -- unit can have zero demand, so Read() alone cannot confirm the project.
    -- true = verified same endpoint; false = different/dead/foreign; nil = unknown.
    local function HeldTarget(unit, item)
        if not item.work then return true end -- same unit and captured upkeep bit
        local expected = item.heldTarget
        if not Owned(expected, army) then return false end
        local focus = unit:GetFocus()
        if focus == unit then focus = nil end
        local first = focus or unit:GetGuardedEntity()
        if not first or first == unit then
            -- Self work (e.g. a silo) has no separate endpoint. Require the
            -- current sampler to confirm work on this unit; nil is not evidence.
            if expected == unit then
                local current = Read(unit, item.id, army)
                if current and current.work and current.target == item.id then return true end
            end
            return
        end
        if not Owned(first, army) then return false end
        local child = first:GetFocus()
        if child and child ~= unit then
            return Owned(child, army) and child == expected or false
        end
        if first == expected then return focus and true or nil end
        -- An assistant's original builder may lose focus while paused. Keep
        -- the receipt recoverable, but do not select or resume without proof.
        if first == item.heldVia then return end
        return false
    end
    local function InvalidateHeld(id, forget)
        published[id] = nil
        if pending then pending.rows[id] = nil end
        if forget then held[id] = nil end
    end
    local function BeginResume(record, position, now)
        -- Keep the card while FAF applies the command and reports fresh costs.
        -- Preserve the paused snapshot for input validation and a failed resume.
        local item = {}
        for key, value in pairs(record.item) do item[key] = value end
        item.resuming, item.pin, item.mass, item.energy = true, position, nil, nil
        record.resume, record.deadline = item, now + COMMAND_WAIT
        return item
    end
    local function ReadActive(unit, id)
        local item, target = Read(unit, id, army, known)
        if item and item.work then
            -- Work snapshots own no orders; these borrowed handles only identify
            -- the exact contributor and project until the next sample or release.
            item.sampledUnit, item.sampledTarget = unit, target
        end
        return item, target
    end
    local function Sample(unit, id)
        local record = held[id]
        if not record then return ReadActive(unit, id) end
        local item = record.item
        local same = record.unit == unit and HeldTarget(unit, item)
        if same ~= false then
            local paused = Paused(unit, item)
            local now = GetGameTimeSeconds()
            if not record.resume then
                if paused then record.deadline = nil end
                if paused or record.deadline and now < record.deadline then return same and item end
                if paused == false then BeginResume(record, item.pin, now) end
            end
            if record.resume then
                if paused == false then
                    local current, target = ReadActive(unit, id)
                    if current and current.key == item.key and (not item.work or target == item.heldTarget) then
                        held[id] = nil
                        return current
                    end
                end
                if now < record.deadline then return record.resume end
                if paused then
                    record.resume, record.deadline = nil, nil
                    return same and item
                end
            end
        end
        InvalidateHeld(id, true)
        return ReadActive(unit, id)
    end
    local function Remember(unit)
        if Owned(unit, army) then known[unit:GetEntityId()] = true end
    end
    -- The stock idle/assisting APIs return arrays. Rotate the inspected window
    -- instead of keeping unit handles between calls or scanning an army per beat.
    local function Window(name, list, limit, visit)
        local size = table.getn(list or empty)
        local start = offsets[name] or 0
        for i = 1, math.min(size, limit) do
            visit(list[math.mod(start + i - 1, size) + 1])
        end
        offsets[name] = size > limit and math.mod(start + limit, size) or 0
    end
    function roster:Sources()
        Window('avatars', GetArmyAvatars(), 128, Remember)
        Window('engineers', GetIdleEngineers(), 128, Remember)
        Window('factories', GetIdleFactories(), 128, Remember)
    end
    -- Native results are an optional discovery hint, not a transitive closure.
    -- One request, never a request per builder or a walk of the returned tree.
    local function Assist(ids)
        local query = rawget(_G, 'GetAssistingUnitsList')
        if type(query) ~= 'function' then return end
        local own = {}
        Window('work', ids, 16, function(id)
            local unit = known[id] and GetUnitById(id)
            if Owned(unit, army) then table.insert(own, unit) end
        end)
        if own[1] then Window('helpers', query(own), 64, Remember) end
    end
    function roster:DiscardSweep() pending = nil end
    function roster:Add(units)
        for _, unit in pairs(units or empty) do Remember(unit) end
    end
    function roster:Sync(data, released)
        for key, record in pairs(data or empty) do
            local id = Id(key)
            if id and type(record) == 'table' then
                if not record.army or record.army == army then known[id] = true else Drop(id) end
            end
        end
        for key in pairs(released or empty) do
            local id = Id(key)
            if id then Drop(id) end
        end
    end

    -- Freeze the ID list, not the unit handles. Discoveries enter the next
    -- sweep, so a busy base cannot starve the last page or skew the rankings.
    function roster:Step(budget, probe)
        if not pending then
            pending = { ids = {}, cursor = 1, rows = {} }
            for id in pairs(known) do table.insert(pending.ids, id) end
        end
        local size = table.getn(pending.ids)
        local last = math.min(pending.cursor + budget - 1, size)
        for index = pending.cursor, last do
            local id = pending.ids[index]
            local unit = known[id] and GetUnitById(id)
            if Owned(unit, army) then
                pending.rows[id] = Sample(unit, id)
            else
                Drop(id)
            end
        end
        pending.cursor = last + 1
        if last < size then return end
        if probe then
            local ids, added = {}, {}
            local function Include(id)
                if added[id] then return end
                added[id] = true
                table.insert(ids, id)
            end
            for id, item in pairs(pending.rows) do
                if item.work and not item.pin then
                    Include(id)
                    Include(item.target)
                end
            end
            if ids[1] then Assist(ids) end
        end
        published = pending.rows
        pending = nil
        return Group(published)
    end

    local function Resolve(previous)
        local id = previous.id
        local unit = known[id] and GetUnitById(id)
        if not Owned(unit, army) then Drop(id); return end
        local record = held[id]
        if previous.pin then
            if record and record.unit == unit and (record.resume or record.item) == previous then
                local same = HeldTarget(unit, previous)
                if not same then
                    if same == false or not previous.resuming then InvalidateHeld(id, same == false) end
                elseif previous.resuming or Paused(unit, previous) then
                    return unit, previous
                end
            end
        elseif not record then
            local current, target, via = Read(unit, id, army)
            if current and current.key == previous.key and current.target == previous.target then
                if previous.work and (unit ~= previous.sampledUnit or target ~= previous.sampledTarget) then return end
                return unit, current, target, via
            end
        end
    end

    -- Release acts on the press snapshot, never on a new project or a
    -- replacement in the same slot. Never change selection to issue a pause.
    function roster:Toggle(row)
        local pause = row.paused == 0
        local batches = {}
        for _, previous in ipairs(row.items) do
            if not previous.resuming and pause == (previous.pin == nil) and (previous.work or previous.bit) then
                local unit, item, target, via = Resolve(previous)
                if unit and item.bit == previous.bit then
                    local orders, toggles = GetUnitCommandData({ unit })
                    local supported = item.work and HasCommand(orders, 'RULEUCC_Pause')
                        or item.bit and HasCommand(toggles, switches[item.bit])
                    if supported and Paused(unit, item) == (not pause) then
                        if pause and item.work then item.heldTarget, item.heldVia = target, via end
                        local kind = item.bit or 'pause'
                        local batch = batches[kind] or { units = {}, items = {} }
                        batches[kind] = batch
                        table.insert(batch.units, unit)
                        table.insert(batch.items, item)
                    end
                end
            end
        end
        if not next(batches) then return end
        for kind, batch in pairs(batches) do
            if kind == 'pause' then
                SetPaused(batch.units, pause)
            else
                -- toggleScript in FAF's misckeyactions.lua takes the OLD bit.
                local old = not pause
                if kind == 0 then old = pause end
                ToggleScriptBit(batch.units, kind, old)
            end
            for i, item in ipairs(batch.items) do
                local record = held[item.id]
                if pause then
                    item.pin = row.position
                    held[item.id] = { unit = batch.units[i], item = item, deadline = GetGameTimeSeconds() + COMMAND_WAIT }
                    published[item.id] = item
                elseif record and record.item == item then
                    published[item.id] = BeginResume(record, row.position, GetGameTimeSeconds())
                end
            end
        end
        pending = nil
        return Group(published)
    end

    function roster:Current(row)
        local units, live = {}, {}
        for _, previous in ipairs(row.items) do
            local unit = Resolve(previous)
            if unit then
                live[previous.id] = unit
                table.insert(units, previous.id)
            end
        end
        table.sort(units)
        for i, id in ipairs(units) do units[i] = live[id] end
        return units
    end
    return roster
end
