-- Only legacy fields are read from the earlier standalone experiment.
-- New fields use their own defaults. ReUI's stored values take priority.
local settings = import('/mods/ClaretReclaim/modules/Settings.lua')
local options = {}
if settings.Eligible() then
    local prefs = import('/lua/user/prefs.lua')
    for _, spec in ipairs(settings.Schema) do
        local old
        if spec.legacy then old = prefs.GetFromCurrentProfile('options.' .. spec.key) end
        options[spec.key] = ReUI.Options.OptionValue(settings.Value(spec, old))
    end
end
ReUI.Options.Mods['ClaretReclaim'] = options

-- No second menu in ReUI Options or FAF's Interface tab.
function Main() end
