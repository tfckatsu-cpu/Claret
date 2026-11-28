Version = '0.2.136'
-- Bump for every Claret UI code change so the loaded build is identifiable.
local BuildStamp = '20261128-152'
LOG('[Claret][build] ui='..Version..' stamp='..BuildStamp)

ReUI.Require {
    'ClaretCore >= 0.10.27',
    'ReUI.Core >= 1.7.0',
    'ReUI.UI >= 1.0.0',
    'ReUI.Options >= 1.2.0',
    enabled = true,
    version = 1,
}

function Main(isReplay)
    local Localization = ReUI.ClaretCore.Localization
    local localizationTables = import('/mods/ClaretUI/modules/LocalizationStrings.lua').Strings
    local localizationOk, localizationError = Localization.Register('claretui', localizationTables)
    if not localizationOk then error(localizationError) end
    local options = ReUI.Options.Mods['ClaretUI']
    import('/mods/ClaretUI/modules/features/AllRings.lua').Install()
    if not isReplay then import('/mods/ClaretUI/modules/features/Mexes.lua').InstallKeys() end
    local Runtime = import('/mods/ClaretUI/modules/Runtime.lua')
    local service
    local function Ensure()
        if not service then service = Runtime.Create(isReplay, options) end
        return service
    end
    local core = ReUI.ClaretCore
    local capability = rawget(core, 'HasCapability')
    local modern = type(capability)=='function' and capability('module_registry_v1')
    local official = modern and import('/mods/ClaretCore/modules/OfficialModules.lua') or nil
    local function StartFeature(scope)
        Ensure():Start(scope)
    end
    local featureOk, featureError
    if modern then featureOk,featureError=official.RegisterUIFeature(StartFeature,options.enabled)
    else featureOk,featureError=core.RegisterFeature('claretui',StartFeature,options.enabled) end
    if not featureOk then error(featureError) end
    local UiSection = import('/mods/ClaretUI/modules/UiSection.lua')
    local section = {
        id = 'ui', title = 'UI', titleKey = 'claretui.section.title', descriptionKey = 'claretui.section.description',
        inline = function(parent, layout)
            return UiSection.Create(parent, layout, options, ReUI.Options.Mods['ClaretCore'])
        end,
    }
    local sectionOk, sectionError
    if modern then
        sectionOk,sectionError=official.RegisterUI(section)
    else
        sectionOk,sectionError=core.RegisterSettingsSection(section)
    end
    if not sectionOk then error(sectionError) end
end
