local function Report(warn, label, err)
    local ok, text = pcall(tostring, err)
    warn(label .. ': ' .. (ok and type(text) == 'string' and text or '<unprintable error>'))
end

local function Call(warn, label, fn, argument, passArgument)
    local ok, result
    if passArgument or argument ~= nil then ok, result = pcall(fn, argument)
    else ok, result = pcall(fn) end
    if ok and result ~= false then return true, result end
    Report(warn, label, ok and 'rejected' or result)
    return false
end

-- A failed scan never publishes the temporary selection. Restore only
-- confirmed acquisitions and never restart a command on an unconfirmed selection.
function Run(select, snapshot, ignore, restore, warn, commands)
    local saved, previous = Call(warn, 'selection snapshot', snapshot)
    if not saved then return end
    -- FAF 3841 has a single command-mode cache, also owned temporarily by
    -- the stock Alt force-attack cursor. An empty current mode does not imply
    -- an empty cache. Do not write or restore the cache unless we have just
    -- confirmed and acquired an active mode for this particular scan. The
    -- native cache exposes no lease token: a foreign writer during a scan is
    -- not detectable here.
    local ownsCache = false
    if commands then
        local read, mode = Call(warn, 'command mode read', commands.GetCommandMode)
        if not read then return end
        if type(mode) ~= 'table' or mode[1] and (type(mode[1]) ~= 'string' or type(mode[2]) ~= 'table') then
            warn('command mode read: invalid state; skipping discovery')
            return
        end
        if mode[1] then
            if not Call(warn, 'command mode cache', commands.CacheAndClearCommandMode) then return end
            ownsCache = true
        end
    end
    if not Call(warn, 'selection suppression', ignore, true) then
        local resumed = Call(warn, 'selection suppression restore', ignore, false)
        if ownsCache then
            if resumed then Call(warn, 'command mode restore', commands.RestoreCommandMode, true)
            else warn('command mode restore skipped: selection restore is unconfirmed') end
        end
        return
    end
    local ok, units = Call(warn, 'discovery', select)
    local restored = Call(warn, 'selection restore', restore, previous, true)
    local resumed = Call(warn, 'selection suppression restore', ignore, false)
    if ownsCache then
        if restored and resumed then
            resumed = Call(warn, 'command mode restore', commands.RestoreCommandMode, true)
        else
            warn('command mode restore skipped: selection restore is unconfirmed')
        end
    end
    if ok and restored and resumed then return units or {} end
end
