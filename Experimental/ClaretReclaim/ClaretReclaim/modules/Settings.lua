local ru = rawget(_G,'__language') == 'ru'
function T(english, russian)
    return ru and russian or english
end

-- Hook execution occurs only while this mod is active. If two reclaim
-- presentations are installed, leave the other one completely untouched.
function OwnsDisplay()
    local mods = rawget(_G, '__active_mods')
    if not mods then return false end
    for _, m in pairs(mods) do
        if m.name == 'ReUI.Reclaim' then return false end
    end
    return true
end

local defaults = {claret_exact_markers = 256, claret_exact_min = 0, claret_exact_probe = 1,
    claret_exact_command = 1, claret_exact_font = 11}
local limits = {claret_exact_markers = {32,1024}, claret_exact_min = {0,500},
    claret_exact_probe = {0,1}, claret_exact_command = {0,1}, claret_exact_font = {8,20}}
local changeListener
local values = {version=0}
for key, value in pairs(defaults) do values[key] = value end

function Set(key,value)
    local bound = limits[key]
    if not bound then return end
    if type(value) ~= 'number' or value-value ~= 0 then value = defaults[key] end
    value = math.max(bound[1],math.min(bound[2],math.floor(value)))
    if values[key] ~= value then
        values[key],values.version = value,values.version + 1
        if changeListener then changeListener() end
    end
end

function Read()
    local prefs = import('/lua/user/prefs.lua')
    for key in pairs(defaults) do Set(key,prefs.GetFromCurrentProfile('options.' .. key)) end
    return values
end

-- Set callbacks are also invoked while the display is idle (for example
-- enabling automatic display while a reclaim order is already active).
function Listen(fn)
    changeListener = fn
end
