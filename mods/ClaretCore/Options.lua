ReUI.Options.Mods['ClaretCore'] = {
    probeEnabled = ReUI.Options.OptionValue(false),
    menuScale = ReUI.Options.OptionValue(125),
    welcomeDismissed = ReUI.Options.OptionValue(false),
    minimapAutoHide = ReUI.Options.OptionValue(false),
    minimapBorderless = ReUI.Options.OptionValue(false),
    markerLayout = ReUI.Options.OptionValue({}),
    language = ReUI.Options.OptionValue('auto'), -- Migrated once to EN/RU during startup.
}

-- Values keep their existing ReUI preference paths; UI lives in the Claret menu.
function Main() end
