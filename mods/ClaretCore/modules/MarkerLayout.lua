-- Positions are marker centres in logical pixels relative to the projected unit.
-- An absent position leaves the owning feature's current placement unchanged.
local LIMIT = 56

local function Valid(n)
    return type(n) == 'number' and n == n and math.abs(n) <= LIMIT
end

function Create(option, flush)
    local registered = {}
    local api = { Limit = LIMIT }

    function api.Register(id)
        registered[id] = true
    end

    function api.Has(id)
        return registered[id] == true
    end

    function api.Get(id)
        local saved = option:Get()
        local point = type(saved) == 'table' and saved[id]
        if type(point) == 'table' and Valid(point.x) and Valid(point.y) then
            return point.x, point.y
        end
    end

    function api.Set(id, x, y)
        if not registered[id] then return false, 'unknown marker' end
        local reset = x == nil and y == nil
        if not reset and not (Valid(x) and Valid(y)) then return false, 'invalid position' end
        local previous = option:Get()
        if type(previous) ~= 'table' then return false, 'invalid profile layout' end
        local old = previous[id]
        if old ~= nil and not (type(old) == 'table' and Valid(old.x) and Valid(old.y)) then
            return false, 'invalid saved position'
        end
        if reset and old == nil or not reset and old and old.x == x and old.y == y then return true end

        local candidate = {}
        for key, value in pairs(previous) do candidate[key] = value end
        candidate[id] = not reset and { x = x, y = y } or nil
        local ok, err = pcall(function()
            option:Set(candidate)
            option:Save()
            flush()
        end)
        if ok then return true end
        local restored = pcall(function()
            option:Set(previous)
            option:Save()
            flush()
        end)
        if not restored then return false, tostring(err) .. ' (rollback failed)' end
        return false, tostring(err)
    end

    return api
end
