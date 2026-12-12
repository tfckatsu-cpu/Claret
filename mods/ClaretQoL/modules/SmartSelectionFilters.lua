-- Classifier: classify(unit, class) returns true/false, or nil if unknown.
-- Classes: scout, shield, stealth, engineer, station, land, air, naval,
-- hover, factory, acu and sacu. Callback failures are treated as unknown.
-- Filtering stages retain their input when they would otherwise be empty.
local function query(callback, unit, class)
    if type(callback) ~= 'function' then return nil end
    local ok, value = pcall(callback, unit, class)
    if ok then return value end
    return nil
end

local function knownBoolean(value)
    if value == true or value == false then return value end
    return nil
end

local assistClasses = {'scout', 'shield', 'stealth'}

local function filter(units, keep, allowEmpty)
    local result = {}
    for _, unit in ipairs(units) do
        if keep(unit) then
            table.insert(result, unit)
        end
    end
    local count = table.getn(result)
    if (count == 0 and not allowEmpty) or count == table.getn(units) then return units end
    return result
end

-- options.assistGroups is a set of enabled class names; engineering is
-- explicitly "off", "stations", or "all". Unknown assist data is retained.
-- options.domain is land/air/naval; navalHover includes hover in naval.
-- options.special is an array of enabled predicates: true identifies a unit
-- to remove. Unknown or failing predicates do not remove a unit.
function Apply(units, options, allowEmptyAssist)
    options = options or {}
    local classify = options.classify
    local groups = options.assistGroups or {}
    local result = units
    if options.skipAssisting == true then
        result = filter(units, function(unit)
            if options.skipAssistingEngineers ~= true and query(classify, unit, 'engineer') ~= false then return true end
            if options.skipAssistingFactories == false and query(classify, unit, 'factory') ~= false then return true end
            return query(options.isAssisting, unit) ~= true
        end, allowEmptyAssist)
    elseif next(groups) or options.engineering == 'stations' or options.engineering == 'all' then
    result = filter(units, function(unit)
        local eligible = false
        for _, name in ipairs(assistClasses) do
            if groups[name] and query(classify, unit, name) == true then
                eligible = true
                break
            end
        end
        if not eligible and options.engineering == 'stations' and query(classify, unit, 'station') == true then
            eligible = true
        elseif not eligible and options.engineering == 'all' and
            (query(classify, unit, 'engineer') == true or query(classify, unit, 'station') == true) then
            eligible = true
        end
        return not eligible or query(options.isAssisting, unit) ~= true
    end)
    end

    local domain = options.domain
    if domain == 'land' or domain == 'air' or domain == 'naval' then
        local before, matches = result, 0
        local filtered = filter(result, function(unit)
            local matched = knownBoolean(query(classify, unit, domain))
            if matched == true then matches = matches + 1; return true end
            if domain == 'naval' and options.navalHover then
                local hover = knownBoolean(query(classify, unit, 'hover'))
                if hover == true then matches = matches + 1; return true end
                if hover == nil then return true end
            end
            return matched == nil
        end)
        if matches > 0 then result = filtered else result = before end
    end

    if type(options.special) == 'table' then
        result = filter(result, function(unit)
            for _, predicate in ipairs(options.special) do
                if query(predicate, unit) == true then return false end
            end
            return true
        end)
    end
    return result
end

-- Blueprint callback returns a blueprint table. SACUs must explicitly have
-- SelectionPriority 3 at the top level or in General.
function Builders(units, options)
    options = options or {}
    if options.mode ~= 'engineer' and options.mode ~= 'factory' then return units end
    local result, matches = {}, 0
    for _, unit in ipairs(units) do
        local classify = options.classify
        local decision
        if options.mode == 'factory' then
            local factory = query(classify, unit, 'factory')
            if factory == true or factory == false then decision = factory end
        else
            local engineer = query(classify, unit, 'engineer')
            local sacu = query(classify, unit, 'sacu')
            if engineer ~= true and sacu ~= true then
                if engineer == false and sacu == false then decision = false end
            else
                local acu = query(classify, unit, 'acu')
                if acu == true then
                    decision = false
                elseif acu == false and sacu == false then
                    decision = true
                elseif acu == false and sacu == true then
                    local bp = query(options.blueprint, unit)
                    if type(bp) == 'table' then
                        local priority = rawget(bp, 'SelectionPriority')
                        local general = rawget(bp, 'General')
                        if priority == nil and type(general) == 'table' then
                            priority = rawget(general, 'SelectionPriority')
                        end
                        if type(priority) == 'number' and priority - priority == 0 then
                            decision = priority == 3
                        end
                    end
                end
            end
        end
        if decision == true then matches = matches + 1 end
        if decision ~= false then table.insert(result, unit) end
    end
    if matches == 0 or table.getn(result) == table.getn(units) then return units end
    return result
end

-- Only confirmed new additions may be removed; keep all other survivors in
-- their original candidate order. The host still validates the final subset.
local function dense(list)
    if type(list) ~= 'table' then return false end
    local count, maximum = 0, 0
    for key in pairs(list) do
        if type(key) ~= 'number' or key < 1 or key ~= math.floor(key) then return false end
        count = count + 1
        if key > maximum then maximum = key end
    end
    return count == maximum
end

local function applyAdded(units, old, added, options, apply)
    if not dense(units) or not dense(old) or not dense(added) then
        return units
    end
    local prior, new, candidates = {}, {}, {}
    for _, unit in ipairs(old) do prior[unit] = true end
    for _, unit in ipairs(added) do new[unit] = true end
    for _, unit in ipairs(units) do
        if new[unit] and not prior[unit] then table.insert(candidates, unit) end
    end
    if table.getn(candidates) == 0 then return units end
    local hasSurvivors = table.getn(candidates) < table.getn(units)
    local selected, keep = apply(candidates, options, hasSurvivors), {}
    for _, unit in ipairs(selected) do keep[unit] = true end
    local result = {}
    for _, unit in ipairs(units) do
        if prior[unit] or not new[unit] or keep[unit] then table.insert(result, unit) end
    end
    return result
end

function BuildersAdded(units, old, added, options)
    return applyAdded(units, old, added, options, Builders)
end

function ApplyAdded(units, old, added, options)
    return applyAdded(units, old, added, options, Apply)
end
