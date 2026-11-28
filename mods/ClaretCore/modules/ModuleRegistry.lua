-- Session-owned menu registrations. The ordering policy is private to Core.
local officialOrder = {
    ['claret.hotbuild'] = 100,
    ['claret.ui'] = 200,
    ['claret.qol'] = 300,
    ['claret.cinema'] = 400,
    ['claret.hardcore'] = 500,
}
local officialTitles = {
    ['claret.hotbuild'] = 'Hotbuild',
    ['claret.ui'] = 'UI',
    ['claret.qol'] = 'QoL',
    ['claret.cinema'] = 'Cinema',
    ['claret.hardcore'] = 'Hardcore',
}

local function CopyList(kind, source)
    if source == nil then return nil end
    if type(source) ~= 'table' then return nil, kind .. ' must be an array' end
    local count = 0
    for key in pairs(source) do
        if type(key) ~= 'number' or key < 1 or key ~= math.floor(key) then
            return nil, kind .. ' must be an array'
        end
        count = count + 1
    end
    local result = {}
    for index = 1, count do
        local item = source[index]
        if type(item) ~= 'table' then return nil, kind .. ' contains an invalid item' end
        local copy = {}
        for key, value in pairs(item) do copy[key] = value end
        for _, key in ipairs({'label', 'labelKey', 'description', 'descriptionKey', 'shortLabel', 'savedKey'}) do
            if copy[key] ~= nil and type(copy[key]) ~= 'string' then return nil, kind .. ' has an invalid ' .. key end
        end
        if kind == 'toggles' or kind == 'selectors' then
            local option = copy.option
            if not option or type(option.Get) ~= 'function' or type(option.Set) ~= 'function'
                or type(option.Save) ~= 'function' or not option.OnChanged
                or type(option.OnChanged.Add) ~= 'function' or type(option.OnChanged.Remove) ~= 'function' then
                return nil, kind .. ' requires a reactive option'
            end
        end
        if kind == 'selectors' then
            if copy.getLabel ~= nil and type(copy.getLabel) ~= 'function' then
                return nil, 'selector getLabel must be a function'
            end
            local values, err = CopyList('values', copy.values)
            if err then return nil, err end
            copy.values = values
        elseif kind == 'values' and copy.id == nil then
            return nil, 'selector value ID required'
        elseif kind == 'actions' and type(copy.open) ~= 'function' then
            return nil, 'action open function required'
        end
        table.insert(result, copy)
    end
    return result
end

function Create(localization, report, publicLocalization)
    local entries = {}
    local disposed = false
    local changed
    local registry = {}

    local function Notify()
        if changed then
            local ok, err = pcall(changed)
            if not ok then report('module refresh failed: ' .. tostring(err)) end
        end
    end

    local function Register(definition, kind)
        if disposed then return false, 'Claret session is disposed' end
        if type(definition) ~= 'table' then
            return false, 'Module ID and title required'
        end
        local id, title = definition.id, definition.title
        if type(id) ~= 'string' or id == '' or type(title) ~= 'string' or title == '' then
            return false, 'Module ID and title required'
        end
        if kind == 'official' then
            if not officialOrder[id] then return false, 'Unknown official module: ' .. id end
        elseif id == 'core' then
            if kind ~= 'core' then return false, 'Reserved module ID: ' .. id end
        elseif string.sub(string.lower(id), 1, 7) == 'claret.' then
            return false, 'Reserved module ID: ' .. id
        end
        if kind == 'extension' and (definition.priority ~= nil or definition.order ~= nil
            or definition.rank ~= nil) then
            return false, 'Module ordering is controlled by Claret Core'
        end
        if entries[id] then return false, 'Module already registered: ' .. id end
        local copy = {}
        for key, value in pairs(definition) do copy[key] = value end
        copy.id, copy.title = id, title
        if kind == 'extension' then
            if copy.titleKey ~= nil and type(copy.titleKey) ~= 'string' then return false, 'Invalid title key' end
            for _, key in ipairs({'inline', 'onMenuClosed'}) do
                if copy[key] ~= nil and type(copy[key]) ~= 'function' then return false, 'Invalid ' .. key end
            end
            if copy.accessory ~= nil and (type(copy.accessory) ~= 'table'
                or type(copy.accessory.open) ~= 'function') then return false, 'Invalid accessory' end
            if copy.accessory then
                local accessory = {}
                for key, value in pairs(copy.accessory) do accessory[key] = value end
                copy.accessory = accessory
            end
            for _, key in ipairs({'toggles', 'selectors', 'actions'}) do
                local value, err = CopyList(key, copy[key])
                if err then return false, err end
                copy[key] = value
            end
        end
        entries[id] = { definition = copy, kind = kind }
        Notify()
        return true
    end

    function registry:Register(definition)
        return Register(definition, 'extension')
    end

    function registry:RegisterLegacy(definition)
        return Register(definition, 'legacy')
    end

    function registry:RegisterCore(definition)
        return Register(definition, 'core')
    end

    function registry:RegisterOfficial(definition)
        return Register(definition, 'official')
    end

    function registry:List()
        local ordered = {}
        local count, rejected = 0, 0
        for id, entry in pairs(entries) do
            local definition = type(entry)=='table' and entry.definition
            local valid = type(id)=='string' and id~='' and type(definition)=='table'
                and definition.id==id and type(definition.title)=='string' and definition.title~=''
            if valid then
                local kind=entry.kind
                valid=(kind=='core' and id=='core') or (kind=='official' and officialOrder[id]~=nil)
                    or ((kind=='extension' or kind=='legacy') and id~='core'
                        and string.sub(string.lower(id),1,7)~='claret.')
            end
            if valid then
                count=count+1
                ordered[count]=entry
            else
                rejected=rejected+1
                if rejected<=3 then pcall(function() report('invalid stored module: '..tostring(id)) end) end
            end
        end
        table.sort(ordered, function(a, b)
            if a.kind == 'core' then return b.kind ~= 'core' end
            if b.kind == 'core' then return false end
            if a.kind == 'official' and b.kind ~= 'official' then return true end
            if b.kind == 'official' and a.kind ~= 'official' then return false end
            if a.kind == 'official' then
                return officialOrder[a.definition.id] < officialOrder[b.definition.id]
            end
            local aTitle = registry:Title(a.definition.id)
            local bTitle = registry:Title(b.definition.id)
            local left, right = localization.Fold(aTitle), localization.Fold(bTitle)
            if left ~= right then return left < right end
            return a.definition.id < b.definition.id
        end)
        return ordered, count
    end

    function registry:Get(id)
        return entries[id]
    end

    function registry:Title(id)
        local entry = entries[id]
        if not entry then return nil end
        local definition = entry.definition
        if entry.kind == 'official' then return officialTitles[id] end
        if entry.kind == 'extension' and publicLocalization and definition.titleKey then
            return publicLocalization.Text(definition.titleKey) or definition.title
        end
        return definition.titleKey and localization.Text(definition.titleKey) or definition.title
    end

    function registry:OnChanged(callback)
        changed = callback
    end

    function registry:Destroy()
        disposed = true
        changed = nil
        entries = {}
    end

    return registry
end
