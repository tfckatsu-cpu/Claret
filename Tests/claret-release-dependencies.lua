-- A Core UID changes for each Vault release; every literal Claret dependency
-- in the working manifests must target the current manifest, with no stale UID.
local manifests, byName, byUid = {}, {}, {}
local names = {'ClaretCore', 'ClaretHotbuild', 'ClaretUI', 'ClaretCinema', 'ClaretQoL'}
if loadfile('../mods/ClaretHardcore/mod_info.lua') then table.insert(names, 'ClaretHardcore') end
for _, name in ipairs(names) do
    local env = {}
    assert(loadfile('../mods/' .. name .. '/mod_info.lua', 't', env))()
    assert(type(env.uid) == 'string' and env.uid ~= '', name .. ' needs a UID')
    assert(not byUid[env.uid], 'duplicate release UID: ' .. env.uid)
    manifests[name], byName[name], byUid[env.uid] = env, env.uid, name
end
for name, manifest in pairs(manifests) do
    for _, uid in ipairs(manifest.requires or {}) do
        if string.match(uid, '^claret%-') then
            assert(byUid[uid], name .. ' requires an unknown or stale Claret UID: ' .. uid)
        end
    end
end
for _, name in ipairs({'ClaretCinema', 'ClaretHardcore'}) do
    local manifest = manifests[name]
    if manifest then
        local hasCore = false
        for _, uid in ipairs(manifest.requires or {}) do
            if uid == byName.ClaretCore then hasCore = true end
        end
        assert(hasCore, name .. ' must require the current Core UID')
    end
end
print('PASS: Claret manifest UIDs and Core dependencies')
