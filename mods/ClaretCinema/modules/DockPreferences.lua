local KEY = 'ClaretCinemaDock'
local function Copy(value)
    return {side = value.side, locked = value.locked, scale = value.scale, y = value.y}
end
local function Valid(value)
    if type(value) ~= 'table' then return false end
    for key in pairs(value) do
        if key ~= 'side' and key ~= 'locked' and key ~= 'scale' and key ~= 'y' then return false end
    end
    if value.side ~= 'left' and value.side ~= 'right' then return false end
    if type(value.locked) ~= 'boolean' then return false end
    if type(value.scale) ~= 'number' or value.scale ~= math.floor(value.scale) or value.scale < 50 or value.scale > 200 then return false end
    if value.y ~= nil and (type(value.y) ~= 'number' or value.y ~= value.y or value.y < 0 or value.y > 1) then return false end
    return true
end
local function Equal(a, b)
    return a.side == b.side and a.locked == b.locked and a.scale == b.scale and a.y == b.y
end
function Create(prefs, save, notify)
    local value = {side = 'left', locked = true, scale = 100, y = nil}
    local readable, loaded = pcall(prefs.GetFromCurrentProfile, KEY)
    local blocked = not readable and 'read' or loaded ~= nil and not Valid(loaded) and 'quarantine'
    if readable and Valid(loaded) then value = Copy(loaded) end
    local object = {}
    function object.Get()
        return Copy(value)
    end
    function object.Set(candidate)
        if not Valid(candidate) then return false, 'Invalid dock preferences' end
        if blocked then return false, blocked end
        if Equal(value, candidate) then return true end
        local readOk, oldRaw = pcall(prefs.GetFromCurrentProfile, KEY)
        if not readOk then return false, 'save' end
        local nextValue = Copy(candidate)
        local ok = pcall(function() prefs.SetToCurrentProfile(KEY, Copy(nextValue)) end)
        if ok then ok = pcall(save) end
        if not ok then
            local restored = pcall(prefs.SetToCurrentProfile, KEY, oldRaw)
            return false, restored and 'save' or 'rollback'
        end
        value = nextValue
        if notify then pcall(notify) end
        return true
    end
    return object
end
