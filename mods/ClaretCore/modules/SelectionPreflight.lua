-- Roster classifier. It performs no imports, hooks or profile writes.
-- A candidate must still explicitly claim ownership before hooks are chosen.
function Inspect(mods, isReplay, selfUid)
    if isReplay ~= false or type(mods) ~= 'table'
        or type(selfUid) ~= 'string' or selfUid == '' then return 'unknown' end
    local candidate, count, selfCount, seen = nil, 0, 0, {}
    for _, mod in next, mods do
        if type(mod) ~= 'table' then return 'unknown' end
        local uid, name = rawget(mod, 'uid'), rawget(mod, 'name')
        if type(uid) ~= 'string' or string.match(uid, '^%s*$')
            or type(name) ~= 'string' or string.match(name, '^%s*$') then
            return 'unknown'
        end
        local normalizedUid = string.lower(uid)
        if normalizedUid == 'delis-better-selection-control-v6' then return 'unknown' end
        if seen[normalizedUid] then return 'unknown' end
        seen[normalizedUid] = true
        if uid == selfUid then selfCount = selfCount + 1 end
        local uidMatches = string.sub(normalizedUid, 1, 16) == 'claret-hotbuild-'
        local nameMatches = string.gsub(string.lower(name), '[%s%p]', '') == 'clarethotbuild'
        if uidMatches or nameMatches then
            if name ~= 'Claret Hotbuild' or not string.match(uid, '^claret%-hotbuild%-%d%d%d+$') then
                return 'unknown'
            end
            candidate, count = mod, count + 1
            if count > 1 then return 'unknown' end
        end
    end
    if selfCount ~= 1 then return 'unknown' end
    if count == 0 then return 'none' end
    return 'supported-hotbuild', candidate
end
