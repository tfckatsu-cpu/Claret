-- Core 0.10.43 predates some keyboard tokens. Keep Cinema usable on that build.
Order = {'mode', 'custom', 'motion', 'caster', 'stock', 'replay', 'debug', 'reserved'}
local kinds = {
    mode = {'cinema.kind_mode', 'keyComposite', 'ff353149'},
    custom = {'cinema.tab_cinema', 'keyExclusive', 'ff243841'},
    motion = {'cinema.group_motion', 'keyCamera', 'ff263c45'},
    caster = {'cinema.group_caster', 'keyEconomy', 'ff573a22'},
    stock = {'cinema.tab_faf', 'keyInterface', 'ff2a354a'},
    replay = {'cinema.group_replay', 'keyGame', 'ff283f39'},
    debug = {'cinema.group_debug', 'keySystem', 'ff40373a'},
    reserved = {'cinema.kind_blocked', 'keyCommunication', 'ff402f35'},
}

function Kind(choice)
    if choice.id == 'mode' then return 'mode' end
    if choice.group == 'caster' then return 'caster' end
    if choice.group == 'replay' then return 'replay' end
    if choice.group == 'debug' then return 'debug' end
    if string.sub(choice.id, 1, 4) == 'faf:' then return 'stock' end
    return choice.group and 'motion' or 'custom'
end

function Get(kind, colors)
    local entry = kinds[kind]
    return rawget(colors, entry[2]) or entry[3], rawget(colors, entry[2] .. 'Hover') or colors.hover, entry[1]
end

local preference = 'ClaretCinemaKeyboardColors'

function Read()
    local prefs = import('/lua/user/prefs.lua')
    local ok, value = pcall(prefs.GetFromCurrentProfile, preference)
    return ok and value == true
end

function Save(enabled)
    local prefs = import('/lua/user/prefs.lua')
    local ok, previous = pcall(prefs.GetFromCurrentProfile, preference)
    if not ok or previous ~= nil and type(previous) ~= 'boolean' then return false end
    if previous == enabled then return true end
    local saved = pcall(function()
        prefs.SetToCurrentProfile(preference, enabled)
        SavePreferences()
    end)
    if not saved then pcall(prefs.SetToCurrentProfile, preference, previous) end
    return saved
end
