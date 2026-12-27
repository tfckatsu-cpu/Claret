local Lifecycle = import('/mods/ClaretCore/modules/Lifecycle.lua')

function Start(self, scope, isReplay, options)
    local rally = options.rally
    if isReplay ~= false or not rally then return end

    local setWanted, controller
    controller = Lifecycle.Create(function(rallyScope)
        local runtime = import('/mods/ClaretUI/modules/rally/Runtime.lua')
        local theme = import('/mods/ClaretCore/modules/Theme.lua')
        setWanted = runtime.Start(rallyScope, rally, theme, ReUI.ClaretCore.Localization, function()
            controller:SetEnabled(false)
        end, options.rallyMinimap)
        rallyScope:Defer(function() setWanted = nil end)
    end, function(message)
        WARN('[ClaretUI] rally routes: ' .. message)
    end)

    local function Refresh()
        local wanted = rally.enabled:Get() == true
        local fading = setWanted and setWanted(wanted)
        controller:SetEnabled(wanted or fading)
    end

    scope:Defer(function() controller:Destroy() end)
    scope:Bind(rally.enabled.OnChanged, Refresh)
    Refresh()
end
