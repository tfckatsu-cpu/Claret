-- v1 strings are isolated from the historical shared, writable dictionary.
function Create(localization, changed)
    local namespaces = {}
    local strings = { en = {}, ru = {} }
    local disposed = false
    local api = {}

    function api.Register(namespace, tables)
        if disposed then return false, 'Claret session is disposed' end
        if type(namespace) ~= 'string' or not string.find(namespace, '^[a-z][a-z0-9_%-]*$')
            or namespace == 'claret' or namespace == 'core' or namespace == 'hotbuild'
            or namespace == 'claretui' or namespace == 'ui' or namespace == 'qol'
            or namespace == 'cinema' or namespace == 'hardcore' then
            return false, 'Invalid or reserved localization namespace'
        end
        if namespaces[namespace] then return false, 'Localization namespace already registered' end
        if type(tables) ~= 'table' or type(tables.en) ~= 'table' or type(tables.ru) ~= 'table' then
            return false, 'English and Russian strings required'
        end
        local copy = { en = {}, ru = {} }
        for _, language in ipairs({'en', 'ru'}) do
            for key, value in pairs(tables[language]) do
                if type(key) ~= 'string' or key == '' or type(value) ~= 'string' then
                    return false, 'Localization keys and values must be strings'
                end
                copy[language][namespace .. '.' .. key] = value
            end
        end
        namespaces[namespace] = true
        for _, language in ipairs({'en', 'ru'}) do
            for key, value in pairs(copy[language]) do strings[language][key] = value end
        end
        if changed then
            local ok, err = pcall(changed)
            if not ok then WARN('[Claret] localization refresh failed: ' .. tostring(err)) end
        end
        return true
    end

    function api.Text(key)
        if type(key) ~= 'string' then return nil end
        local language = localization.GetLanguage()
        return (strings[language] and strings[language][key]) or strings.en[key]
    end

    function api.Destroy()
        disposed = true
        namespaces = {}
        strings = {en = {}, ru = {}}
    end

    return api
end
