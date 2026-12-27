Version = '0.1.50'

ReUI.Require {
    'ClaretCore >= 0.10.46',
    'ReUI.UI >= 1.0.0',
    enabled = true,
}

function Main(isReplay)
    local core = ReUI.ClaretCore
    local localization = import('/mods/ClaretCinema/modules/Localization.lua').Strings
    local ok, message = core.Localization.Register('cinema', localization)
    if not ok then error(message) end
    local memory = {}
    local section = {
        id = 'cinema',
        title = 'Cinema',
        inline = function(parent, layout)
            return import('/mods/ClaretCinema/modules/KeyboardEditor.lua').Create(parent, layout, memory)
        end,
    }
    local capability = rawget(core, 'HasCapability')
    if type(capability)=='function' and capability('module_registry_v1') then
        ok,message=import('/mods/ClaretCore/modules/OfficialModules.lua').RegisterCinema(section)
    else
        ok,message=core.RegisterSettingsSection(section)
    end
    if not ok then error(message) end
    ReUI.Core.OnPostCreateUI(function()
        local runtime = import('/mods/ClaretCinema/modules/Runtime.lua')
        local director = runtime.GetDirector()
        if director then
            runtime.OnUIReady()
            import('/mods/ClaretCinema/modules/Drawer.lua').Create(GetFrame(0), director, runtime)
            runtime.HighlightDock(true)
            LOG('[ClaretCinema] Shooting drawer ready')
        end
    end)
    LOG('[ClaretCinema ' .. Version .. '] Shortcut settings registered')
end
