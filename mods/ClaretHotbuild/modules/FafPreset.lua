-- Read the installed FAF preset as data. Never switch FAF profiles or run
-- strings from the action table. The action ID is the lowercase group name.
local groups = {
    {'Builders', 'Factories'}, {'Sensors', 'Sensors'}, {'Shields', 'Shields'},
    {'TMD', 'Missile defense'}, {'XP', 'Experimentals'}, {'Mobilearty', 'Mobile artillery'},
    {'Mass', 'Mass extractors'}, {'MassFab', 'Mass fabricators'}, {'Pgen', 'Power'},
    {'Templates', 'Templates'}, {'EngyStation', 'Engineering stations'}, {'MML', 'Mobile missiles'},
    {'MobileShield', 'Mobile shields'}, {'FieldEngy', 'Field engineers'},
    {'Defense', 'Point defense'}, {'AA', 'Air defense'}, {'Torpedo', 'Torpedo defense'},
    {'Arties', 'Artillery'}, {'TML', 'Missiles'}, {'Upgrades', 'Upgrades'},
}

local special = { _templates = 'build_templates', _upgrade = 'faf_upgrade_selected' }

-- Only compare the plain data in a proposed edit, never live UI objects.
function Same(a, b)
    if a == b then return true end
    if type(a) ~= 'table' or type(b) ~= 'table' then return false end
    for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- Immutable copy of serialized preference data. An invalid or cyclic value
-- is not evidence that the mutable source is still owned by this editor.
function PlainCopy(value)
    local seen,count={},0
    local function Copy(t,depth)
        local kind=type(t)
        if kind=='nil' or kind=='boolean' or kind=='string' or kind=='number' then return t,true end
        if kind~='table' or seen[t] or depth>64 then return nil,false end
        local result={}
        seen[t]=true
        for key,v in pairs(t) do
            local kt=type(key)
            if kt~='string' and kt~='number' and kt~='boolean' then return nil,false end
            count=count+1
            if count>100000 then return nil,false end
            local item,ok=Copy(v,depth+1)
            if not ok then return nil,false end
            result[key]=item
        end
        seen[t]=nil
        return result,true
    end
    return Copy(value,0)
end

local function BuildGrid(source, group, catalog, missing)
    local grid = { buildings = {}, units = { LAND = {}, AIR = {}, NAVAL = {}, GATE = {} } }
    local entries, seen, action = {}, {}
    for _, member in ipairs(source[group]) do
        if special[member] then
            assert(not action)
            action = special[member]
        else
            -- Each subgroup starts a new priority block. Align each faction's
            -- nth building with its peers without changing the order in FAF.
            local start, counts = table.getn(grid.buildings), {}
            for _, value in ipairs(source[member] or {member}) do
                local id = string.lower(value)
                local record = catalog:Get(id)
                if not record then
                    missing[id] = true
                elseif not seen[id] then
                    seen[id] = true
                    table.insert(entries, {kind='blueprint', id=id})
                    local faction, kind, tier = record.faction, record.kind, record.tech
                    if kind == 'STRUCTURE' or member == 'Experimental' then
                        -- Mobile experimentals are placed by engineers too.
                        counts[faction] = (counts[faction] or 0) + 1
                        local index = start + counts[faction]
                        local row = grid.buildings[index] or {}
                        row[faction] = id
                        grid.buildings[index] = row
                    elseif kind == 'SACU' then
                        assert(not grid.units.GATE[faction])
                        grid.units.GATE[faction] = id
                    else
                        local row = grid.units[kind]
                        local slots = row[faction] or {}
                        assert(not slots[tier])
                        slots[tier] = id
                        row[faction] = slots
                    end
                end
            end
        end
    end
    assert(next(entries))
    return grid, entries, action
end

local function SameContents(saved, binding)
    if not Same(saved.grid, binding.grid) or table.getn(saved.entries) ~= table.getn(binding.entries) then
        return false
    end
    -- Saving a name in the editor can interleave factions by grid row.
    -- The grid already fixes each faction's priority; check for extra actions
    -- or missing IDs without rewriting a saved entry sequence.
    local ids = {}
    for _, entry in ipairs(binding.entries) do ids[entry.id] = true end
    for _, entry in ipairs(saved.entries) do
        if entry.kind ~= 'blueprint' or not ids[entry.id] then return false end
    end
    return true
end

local function FindBinding(model, reserved, binding)
    -- Preserve renamed imports. A player-edited composition gets to keep
    -- its ID and all of its other assignments when the stock version returns.
    local base, name, suffix = binding.id, binding.name, 1
    while true do
        local saved = model:Get(binding.id)
        if not saved and not reserved[binding.id] then return binding, true end
        if saved and SameContents(saved, binding) then
            return saved, false
        end
        suffix = suffix + 1
        binding.id = base .. '_' .. suffix
        binding.name = name .. ' (' .. suffix .. ')'
    end
end

function Build(runtime, normalize, assignments)
    local layout = import('/lua/keymap/hotbuildKeyMap.lua')
    assert(type(layout.defaultKeyMap) == 'table' and type(layout.debugKeyMap) == 'table')
    local source = import('/lua/keymap/unitkeygroups.lua').unitkeygroups
    local model = import('/mods/ClaretHotbuild/modules/Model.lua').Create(runtime.model:Export())
    local catalog = runtime:Catalog()
    local targets, letters, additions, missing = {}, {}, {}, {}
    for index, map in ipairs({layout.defaultKeyMap, layout.debugKeyMap}) do
        for key, id in pairs(map) do
            local chord = normalize(key)
            assert(not targets[chord] and type(id) == 'string')
            targets[chord] = {id=id, debug=index == 2}
            if index == 1 and string.find(chord, '^[A-Z]$') then letters[id] = chord end
        end
    end
    -- Core registers this action even after FAF resets the player's key map.
    -- Include it in the same conflict preview and transaction as the layout.
    targets[normalize('Ctrl-Alt-C')] = {id='ClaretCore_OpenMenu'}
    local reserved = {}
    if runtime.keyboardBindings then
        local existing = runtime.keyboardBindings:ReservedSetIds('preset')
        if not existing then return nil, 'hotbuild.identity.unreadable' end
        reserved = existing
    end
    for _, item in ipairs(model:GetQuarantine()) do if item.id then reserved[item.id]=true end end
    for _, pair in pairs(assignments) do
        if pair.preset then reserved[pair.preset] = true end
    end
    local first
    for _, spec in ipairs(groups) do
        local native = string.lower(spec[1])
        local key = assert(letters[native])
        local grid, entries, action = BuildGrid(source, spec[1], catalog, missing)
        local binding, add = FindBinding(model, reserved, {
            id='faf_hotbuild_' .. native, name='FAF ' .. key .. ' - ' .. spec[2],
            key='', grid=grid, entries=entries,
        })
        if add then
            if not model:CanAdd() then return nil, 'hotbuild.faf.full' end
            assert(model:Put(binding))
            table.insert(additions, binding)
        end
        first = first or binding.id
        -- Native Hotbuild generates these at runtime. Claret pairs instead
        -- make each modifier visible, independently editable and persistent.
        for _, prefix in ipairs({'', 'Shift-', 'Alt-'}) do
            local chord = normalize(prefix .. key)
            if prefix == '' or not targets[chord] then
                targets[chord] = {pair={preset=binding.id, action=action}, name=binding.name}
            end
        end
    end
    local skipped = {}
    for id in pairs(missing) do table.insert(skipped, id) end
    table.sort(skipped)
    return {targets=targets, additions=additions, first=first, skipped=skipped}
end
