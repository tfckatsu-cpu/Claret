-- Compare preference data by value: FAF or another UI mod may reuse and edit
-- the same source table. Never keep a reference to its nested tables.
local MAX_DEPTH = 4 -- List, template, templateData, member, scalar.
local MAX_NODES = 32768

local function Scalar(valueType)
    return valueType == 'nil' or valueType == 'number' or valueType == 'string' or valueType == 'boolean'
end

local function Copy(value, depth, budget)
    budget.remaining = budget.remaining - 1
    if budget.remaining < 0 then return nil, false end
    local valueType = type(value)
    if valueType ~= 'table' then return value, Scalar(valueType) end
    if depth == 0 or getmetatable(value) ~= nil then return nil, false end
    local fields, size = {}, 0
    for key, entry in pairs(value) do
        if not Scalar(type(key)) then return nil, false end
        local saved, ok = Copy(entry, depth - 1, budget)
        if not ok then return nil, false end
        fields[key] = saved
        size = size + 1
    end
    return { fields = fields, size = size, length = table.getn(value) }, true
end

local function Equal(saved, value)
    local valueType = type(value)
    if type(saved) ~= valueType then return false end
    if valueType ~= 'table' then
        return saved == value or valueType == 'number' and saved ~= saved and value ~= value
    end
    if getmetatable(value) ~= nil or saved.length ~= table.getn(value) then return false end
    local size = 0
    for key, entry in pairs(value) do
        local field = saved.fields[key]
        if field == nil or not Equal(field, entry) then return false end
        size = size + 1
    end
    return size == saved.size
end

function Language()
    local core = ReUI and ReUI.ClaretCore
    local localization = core and core.Localization
    local getLanguage = localization and rawget(localization, 'GetLanguage')
    if getLanguage then return getLanguage() end
end

function Matches(snapshot, values, language, dependency)
    return snapshot and snapshot.language == language and snapshot.dependency == dependency
        and Equal(snapshot.values, values)
end

function Capture(values, language, dependency)
    local copy, ok = Copy(values, MAX_DEPTH, { remaining = MAX_NODES })
    if ok then return { values = copy, language = language, dependency = dependency } end
end
