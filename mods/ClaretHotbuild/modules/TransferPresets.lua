-- Only known missing blueprints may be omitted with explicit consent.
-- Unsupported shapes and missing template geometry still block the group.
local factions={'uef','aeon','cybran','seraphim'}
local domains={Land='LAND',Air='AIR',Naval='NAVAL',Gate='GATE'}
local special={_templates='build_templates',_upgrade='faf_upgrade_selected'}

local function New(name)
    return {name=name,key='',entries={},grid={buildings={},units={LAND={},AIR={},NAVAL={},GATE={}}}}
end

local function Append(binding,seen,id)
    assert(not seen[id])
    seen[id]=true
    table.insert(binding.entries,{kind='blueprint',id=id})
end

local function Unit(grid,record,domain)
    local faction=record.faction
    if domain=='GATE' then
        assert(record.kind=='SACU' and not grid.units.GATE[faction])
        grid.units.GATE[faction]=record.id
    else
        local row=grid.units[domain]
        assert(row and record.kind==domain)
        local slots=row[faction] or {}
        local tech=record.tech=='EXPERIMENTAL' and 'T4' or record.tech
        assert(not slots[tech])
        slots[tech]=record.id
        row[faction]=slots
    end
end

function Stock(group,catalog)
    local source=import('/lua/keymap/unitkeygroups.lua').unitkeygroups
    local binding,seen,action,missing=New('FAF · '..group),{},nil,{}
    local grid=binding.grid
    for _,member in ipairs(source[group]) do
        if special[member] then
            assert(not action)
            action=special[member]
        else
            -- A subgroup starts a new priority block. Align factions by
            -- position within it and keep FAF's exact flattened entry order.
            local start,counts=table.getn(grid.buildings),{}
            for _,value in ipairs(source[member] or {member}) do
                local id=string.lower(value)
                local record=catalog:Get(id)
                if not record then
                    if not string.match(id,'^%a%a%a%d%d%d%d$') then return nil,nil,id end
                    if not seen[id] then table.insert(missing,id); seen[id]=true end
                elseif not seen[id] then
                    Append(binding,seen,id)
                    if record.kind=='STRUCTURE' or member=='Experimental' then
                        local faction=record.faction
                        counts[faction]=(counts[faction] or 0)+1
                        local index=start+counts[faction]
                        local row=grid.buildings[index] or {}
                        row[faction]=id
                        grid.buildings[index]=row
                    else
                        Unit(grid,record,record.kind=='SACU' and 'GATE' or record.kind)
                    end
                end
            end
        end
    end
    local omitted=next(missing) and table.concat(missing,', ') or nil
    if not next(binding.entries) then return nil,nil,omitted or group end
    return binding,action,omitted
end

local function Cell(catalog,value,faction,missing)
    local record
    if type(value)=='string' then
        record=catalog:Get(string.lower(value))
        if not record and string.match(value,'^%a%a%a%d%d%d%d$') then
            table.insert(missing,value)
            return nil
        end
    elseif type(value)=='table' and type(value.templateData)=='table' then
        -- Reuse a real catalog template (including a generated variant).
        -- Names and icons are insufficient evidence of the same layout.
        local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
        for _,candidate in ipairs(catalog:List({kind='STRUCTURE',faction=faction})) do
            if plain.Same(value.templateData,candidate.templateData) then
                record=candidate
                break
            end
        end
    end
    assert(record and record.faction==faction)
    return record
end

local function Row(binding,seen,catalog,values,domain,missing)
    local row={}
    for key in pairs(values) do
        assert(key=='uef' or key=='aeon' or key=='cybran' or key=='seraphim')
    end
    for _,skin in ipairs(factions) do
        if values[skin]~=nil then
            local faction=string.upper(skin)
            local record=Cell(catalog,values[skin],faction,missing)
            if record then
                Append(binding,seen,record.id)
                if domain then
                    Unit(binding.grid,record,domain)
                else
                    assert(record.kind=='STRUCTURE' or record.tech=='EXPERIMENTAL')
                    row[faction]=record.id
                end
            end
        end
    end
    if not domain and next(row) then table.insert(binding.grid.buildings,row) end
end

-- ReUI.Hotbuild 1.1 and HotBuild Overhaul v6 share the saved divisions.
-- The old action IDs are lowercase, ReUI formats punctuation as underscores.
function Overhaul(name,source,catalog)
    local binding,seen,missing=New(name),{},{}
    for key,division in pairs(source) do
        assert((key=='Construction' or domains[key]) and type(division)=='table')
    end
    local construction=source.Construction or {}
    local count=0
    for key in pairs(construction) do
        assert(type(key)=='number' and key>0 and key==math.floor(key))
        count=count+1
    end
    for i=1,count do Row(binding,seen,catalog,construction[i],nil,missing) end
    for _,key in ipairs({'Land','Air','Naval','Gate'}) do
        if source[key] then Row(binding,seen,catalog,source[key],domains[key],missing) end
    end
    assert(next(binding.entries))
    return binding,next(missing) and table.concat(missing,', ') or nil
end
