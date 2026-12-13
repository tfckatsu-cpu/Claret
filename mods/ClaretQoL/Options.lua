ReUI.Options.Mods['ClaretQoL'] = {
    instantAssist = ReUI.Options.OptionValue(false),
    ctrlLock = ReUI.Options.OptionValue(true),
    fpsLimit = ReUI.Options.OptionValue(false),
    fpsRate = ReUI.Options.OptionValue(144),
    startupFactory = ReUI.Options.OptionValue(false),
    mixedEngineerAssist = ReUI.Options.OptionValue(false),
    builderEnabled = ReUI.Options.OptionValue(false),
    builderEngineerModifier = ReUI.Options.OptionValue('shift_alt'),
    builderFactoryModifier = ReUI.Options.OptionValue('shift_ctrl'),
    builderEngineerChoice = ReUI.Options.OptionValue('legacy'),
    builderFactoryChoice = ReUI.Options.OptionValue('legacy'),
    selectionSkipAssist = ReUI.Options.OptionValue(false),
    selectionAssistStars = ReUI.Options.OptionValue(false),
    selectionAssistTargets = ReUI.Options.OptionValue(true),
    selectionAssistHelpers = ReUI.Options.OptionValue(true),
    selectionAssistLinks = ReUI.Options.OptionValue(false),
    selectionAssistLinksAlways = ReUI.Options.OptionValue(false),
    selectionAssistEconomy = ReUI.Options.OptionValue(false),
    selectionAssistHideFar = ReUI.Options.OptionValue(false),
    selectionAssistStarScale = ReUI.Options.OptionValue(100),
    selectionSkipAssistEngineers = ReUI.Options.OptionValue(false),
    -- Keep the old factory key for downgrade. Its true default was stored
    -- even without user interaction; the new factory choice defaults to exempt.
    selectionSkipAssistFactories = ReUI.Options.OptionValue(true),
    selectionFilterAssistFactories = ReUI.Options.OptionValue(false),
    selectionBoxMethod = ReUI.Options.OptionValue('off'),
    -- Inherit the old method's default until the player edits either control.
    selectionBoxLandFirst = ReUI.Options.OptionValue('legacy'),
    selectionBoxLeft = ReUI.Options.OptionValue('air'),
    -- Retained for older profiles. Box methods replace the three domain chords.
    selectionLandModifier = ReUI.Options.OptionValue('none'),
    selectionAirModifier = ReUI.Options.OptionValue('none'),
    selectionNavalModifier = ReUI.Options.OptionValue('none'),
}

function Main() end
