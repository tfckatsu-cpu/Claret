-- Lua 5.0 table-library operations record a size that direct assignments do not update.
return function()
    local recordedSizes = setmetatable({}, { __mode = 'k' })
    local legacyTable = setmetatable({}, { __index = table })

    function legacyTable.getn(list)
        local size = recordedSizes[list]
        if size ~= nil then return size end
        return #list
    end

    function legacyTable.insert(list, ...)
        local size = legacyTable.getn(list)
        local pos, value = ...
        if select('#', ...) == 1 then pos, value = size + 1, pos end
        for i = size, pos, -1 do list[i + 1] = list[i] end
        list[pos] = value
        recordedSizes[list] = math.max(size + 1, pos)
    end

    function legacyTable.remove(list, pos)
        local size = legacyTable.getn(list)
        pos = pos or size
        if pos < 1 or pos > size then return end
        local value = list[pos]
        for i = pos, size - 1 do list[i] = list[i + 1] end
        list[size] = nil
        recordedSizes[list] = size - 1
        return value
    end

    return legacyTable
end
