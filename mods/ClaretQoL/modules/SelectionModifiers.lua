-- Canonical modifier IDs map to exact physical key masks. Zero disables.
local masks = {
    none = 0,
    shift = 1,
    shift_ctrl = 3,
    shift_alt = 5,
    shift_ctrl_alt = 7,
}
local legacy = {ctrl = true, alt = true, ctrl_alt = true}

-- Invalid IDs are distinct from the explicit disabled choice.
function Normalize(id)
    if type(id) == 'string' and masks[id] ~= nil then return id end
    return nil
end

-- Keep the old gate and both old assignments intact. The first explicit edit
-- of each action uses its new option, including an explicit None.
function BuilderChoice(legacyEnabled, legacy, choice)
    if choice ~= nil and choice ~= 'legacy' then return choice, true end
    if legacyEnabled == true then return legacy, false end
    return 'none', false
end

local function BuilderMask(id)
    return masks[Normalize(id)] or (legacy[id] and 0)
end

function IsBuilderInput(id)
    return BuilderMask(id) ~= nil
end

local function HeldMask(shift, ctrl, alt)
    if shift ~= true or type(ctrl) ~= 'boolean' or type(alt) ~= 'boolean' then
        return nil
    end
    return 1 + (ctrl and 2 or 0) + (alt and 4 or 0)
end

function Resolve(engineerId, factoryId, shift, ctrl, alt)
    -- Old non-Shift choices stay saved but are inert; do not disable the other action.
    local engineer = BuilderMask(engineerId)
    local factory = BuilderMask(factoryId)
    if not engineer or not factory or (engineer ~= 0 and engineer == factory) then return nil end
    local mask = HeldMask(shift, ctrl, alt)
    if not mask then return nil end
    if mask == engineer then return 'engineer' end
    if mask == factory then return 'factory' end
    return nil
end

function ResolveDomain(land, air, naval, shift, ctrl, alt)
    local mask = HeldMask(shift, ctrl, alt)
    if not mask then return nil end
    land, air, naval = masks[Normalize(land)] == mask, masks[Normalize(air)] == mask, masks[Normalize(naval)] == mask
    if land and not (air or naval) then return 'land' end
    if air and not (land or naval) then return 'air' end
    if naval and not (land or air) then return 'naval' end
end
