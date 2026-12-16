-- A refresh sees one snapshot of both saved maps. Never cache it across edits
-- made through FAF, another mod, or the Claret keyboard.
function Index(maps, normalize)
    local assigned, byChord = {}, {}
    for _, map in ipairs(maps) do
        for key, id in pairs(map) do
            assigned[id] = true
            local chord = normalize(key)
            if chord then
                local actions = byChord[chord]
                if not actions then actions = {}; byChord[chord] = actions end
                actions[id] = true
            end
        end
    end
    return assigned, byChord
end

-- Only an explicit keyboard replacement / whole-key clear owns a chord.
-- Deleting a set or clearing one slot owns IDs, not the physical key. Keep
-- surviving slots in the map where they were actually bound, even in debug.
function Edit(maps, changes, removedIds, normalize)
    local touched = false
    for _, map in ipairs(maps) do
        for key, id in pairs(map) do
            local edit = changes[normalize(key)]
            if edit then
                if edit.replace then
                    map[key] = nil
                    touched = true
                elseif id == edit.previous or removedIds[id] then
                    map[key] = edit.id
                    touched = true
                end
            end
        end
    end
    for chord, edit in pairs(changes) do
        if edit.replace and edit.id then
            maps[edit.debug and 2 or 1][chord] = edit.id
            touched = true
        end
    end
    return touched
end

function Save(prefs, mapper, maps)
    prefs.SetToCurrentProfile('UserKeyMap', maps[1])
    prefs.SetToCurrentProfile('UserDebugKeyMap', maps[2])
    mapper.SaveUserKeyMap()
    -- FAF 3841 saves GetCurrentKeyMap(), which overlays the debug map on the
    -- user map. Keep both original layers distinct before SavePreferences.
    prefs.SetToCurrentProfile('UserKeyMap', maps[1])
    prefs.SetToCurrentProfile('UserDebugKeyMap', maps[2])
end
