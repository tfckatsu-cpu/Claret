-- Only read the five settings owned by the earlier experimental build. They
-- supply defaults for missing ReUI options; existing ReUI values take priority.
local settings = import('/mods/ClaretReclaim/modules/Settings.lua')
local options = {}
if settings.Eligible() then
    local prefs = import('/lua/user/prefs.lua')
    for _, spec in ipairs(settings.Schema) do
        local old = prefs.GetFromCurrentProfile('options.' .. spec.key)
        options[spec.key] = ReUI.Options.OptionValue(settings.Value(spec, old))
    end
end
ReUI.Options.Mods['ClaretReclaim'] = options

-- No second menu in ReUI Options or FAF's Interface tab.
function Main() end
