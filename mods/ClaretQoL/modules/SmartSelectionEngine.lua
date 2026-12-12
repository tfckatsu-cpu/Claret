-- UI-side adapters. Callers must protect engine queries and treat
-- failures or nil as unknown; none of these functions changes selection.
local function boolean(value)
    if value == true or value == false then return value end
    return nil
end

function Classify(unit, class)
    if class == 'engineer' then return boolean(unit:IsInCategory('ENGINEER')) end
    if class == 'land' then return boolean(unit:IsInCategory('LAND')) end
    if class == 'air' then return boolean(unit:IsInCategory('AIR')) end
    if class == 'naval' then return boolean(unit:IsInCategory('NAVAL')) end
    if class == 'acu' then return boolean(unit:IsInCategory('COMMAND')) end
    if class == 'sacu' then return boolean(unit:IsInCategory('SUBCOMMANDER')) end
    if class == 'factory' then
        local factory = boolean(unit:IsInCategory('FACTORY'))
        if factory == true then return true end
        local external = boolean(unit:IsInCategory('EXTERNALFACTORY'))
        if external == true then return true end
        if factory == false and external == false then return false end
    end
    return nil
end

function Blueprint(unit)
    return unit:GetBlueprint()
end

-- Prefer the actual blueprint for the assist exemption. The live category
-- query is still useful for handles without blueprint data.
function ClassifyForAssist(unit, class)
    if class == 'engineer' then
        local blueprint = unit:GetBlueprint()
        local hash = blueprint and blueprint.CategoriesHash
        if hash and hash.ENGINEER then return true end
    end
    return Classify(unit, class)
end

-- A guard target is positive evidence only. A missing target does not prove
-- the unit is not assisting through another engine command.
function Guarding(unit)
    local target = unit:GetGuardedEntity()
    if type(target) == 'table' or type(target) == 'userdata' then return true end
    return nil
end
