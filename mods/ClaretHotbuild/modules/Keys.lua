-- Register saved bindings as ordinary FAF key actions. Key assignments are managed by FAF.
function Create()
    local Prefs = import('/lua/user/prefs.lua')
    local Mapper = import('/lua/keymap/keymapper.lua')
    local descriptions = import('/lua/keymap/keydescriptions.lua').keyDescriptions
    local category = 'Claret Hotbuild'
    local prefix = 'ClaretHotbuild_'
    local absolutePrefix = 'ClaretHotbuildAbsolute_'
    local keys = {}

    local function ActionId(id)
        -- Encode every byte, including underscores, to avoid collisions between IDs.
        return prefix .. (string.gsub(id, '.', function(c) return string.format('%02X', string.byte(c)) end))
    end

    function keys:Validate(bindings)
        return true
    end

    function keys:Stop()
        -- FAF owns the active key map and its lifecycle.
    end

    function keys:Apply(bindings, preserved, keepUnknown)
        local wanted = {}
        for presetId in pairs(preserved or {}) do
            wanted[ActionId(presetId)] = true
        end
        for _, binding in ipairs(bindings) do
            local id = ActionId(binding.id)
            wanted[id] = true
            Mapper.SetUserKeyAction(id, {
                action = string.format('UI_Lua import("/mods/ClaretHotbuild/modules/Runtime.lua").Execute(%q, IsKeyDown(16))', binding.id),
                category = category,
            })
            descriptions[id] = binding.name
        end
        local actions = Prefs.GetFromCurrentProfile('UserKeyActions') or {}
        local removed = {}
        for id, action in pairs(actions) do
            if not keepUnknown and string.sub(id, 1, string.len(prefix)) == prefix and action.category == category and not wanted[id] then
                actions[id] = nil
                descriptions[id] = nil
                removed[id] = true
            end
        end
        Prefs.SetToCurrentProfile('UserKeyActions', actions)
        -- Remove assignments only for actions that were deleted from Claret.
        for _, profileKey in ipairs({'UserKeyMap', 'UserDebugKeyMap'}) do
            local map = Prefs.GetFromCurrentProfile(profileKey)
            if map then
                local changed = false
                for key, id in pairs(map) do
                    if removed[id] then map[key] = nil; changed = true end
                end
                if changed then Prefs.SetToCurrentProfile(profileKey, map) end
            end
        end
        return true
    end
    function keys:ApplyAbsolute(bindings, preserved, keepUnknown)
        local wanted, assigned = {}, {}
        for _, profileKey in ipairs({'UserKeyMap','UserDebugKeyMap'}) do
            for _,id in pairs(Prefs.GetFromCurrentProfile(profileKey) or {}) do
                if type(id)=='string' and string.sub(id,1,string.len(absolutePrefix))==absolutePrefix then assigned[id]=true end
            end
        end
        for _, binding in ipairs(bindings or {}) do
                local id = absolutePrefix .. string.gsub(binding.id, '.', function(c) return string.format('%02X', string.byte(c)) end)
                if assigned[id] then
                    wanted[id] = true
                Mapper.SetUserKeyAction(id, {
                    action = string.format('UI_Lua import("/mods/ClaretHotbuild/modules/Runtime.lua").ExecuteAbsolute(%q)', binding.id),
                    category = category,
                })
                    descriptions[id] = binding.name
                end
        end
        for presetId in pairs(preserved or {}) do
            assigned[absolutePrefix .. (string.gsub(presetId, '.', function(c) return string.format('%02X', string.byte(c)) end))] = true
        end
        local actions = Prefs.GetFromCurrentProfile('UserKeyActions') or {}
        for id, action in pairs(actions) do
            if not keepUnknown and string.sub(id, 1, string.len(absolutePrefix)) == absolutePrefix
                and action.category == category and not assigned[id] then
                actions[id], descriptions[id] = nil, nil
            end
        end
        Prefs.SetToCurrentProfile('UserKeyActions', actions)
        return true
    end
    return keys
end
