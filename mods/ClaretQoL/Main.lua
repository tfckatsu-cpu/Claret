Version = '0.1.33'
local BuildStamp = '20261230-11'
LOG('[Claret][build] qol=' .. Version .. ' stamp=' .. BuildStamp)

ReUI.Require {
    'ClaretCore >= 0.10.50',
    'ReUI.UI >= 1.0.0',
    'ReUI.Options >= 1.2.0',
    'ReUI.Units >= 1.0.0',
    enabled = true,
}

function Main(isReplay)
    local core = ReUI.ClaretCore
    local capability = rawget(core, 'HasCapability')
    if type(capability) ~= 'function' or not capability('module_registry_v1') then
        error('[ClaretQoL] Core API v1 is unavailable')
    end
    local api = core.APIv1
    local options = ReUI.Options.Mods['ClaretQoL']
    local markerLayout = rawget(core, 'MarkerLayoutV1')
    if markerLayout then
        markerLayout.Register('qol.assist_target')
        markerLayout.Register('qol.assist_helper')
    end
    local activeMods = rawget(_G, '__active_mods')
    local ctrlReason = isReplay and 'replay' or nil
    if not ctrlReason and type(activeMods) ~= 'table' then ctrlReason = 'roster' end
    local hotbuildCount = 0
    local probeHotbuild = false
    local selfCount = 0
    if not ctrlReason then
        for _, mod in pairs(activeMods) do
            if type(mod) ~= 'table' or type(mod.uid) ~= 'string' or mod.uid == '' then
                ctrlReason = 'roster'
            else
                if mod.uid == 'claret-qol-033' or mod.uid == 'claret-qol-032'
                    or mod.uid == 'claret-qol-026'
                    or mod.uid == 'claret-qol-025'
                    or mod.uid == 'claret-qol-010'
                    or mod.uid == 'claret-qol-009' or mod.uid == 'claret-qol-008'
                    or mod.uid == 'claret-qol-007' or mod.uid == 'claret-qol-006'
                    or mod.uid == 'claret-qol-002' then selfCount = selfCount + 1 end
                if mod.uid == 'ctrl-v02' or mod.name == 'Ctrl' then ctrlReason = 'ctrl_conflict' end
                if mod.name == 'Claret Hotbuild' or (type(mod.uid) == 'string'
                    and string.sub(mod.uid, 1, 16) == 'claret-hotbuild-') then
                    hotbuildCount = hotbuildCount + 1
                    if mod.name ~= 'Claret Hotbuild'
                        or not string.match(mod.uid, '^claret%-hotbuild%-%d%d%d+$') then
                        ctrlReason = 'ctrl_legacy'
                    elseif mod.uid ~= 'claret-hotbuild-105' and mod.uid ~= 'claret-hotbuild-106'
                        and mod.uid ~= 'claret-hotbuild-107' then
                        probeHotbuild = true
                    end
                end
            end
        end
        if selfCount ~= 1 then ctrlReason = 'roster'
        elseif hotbuildCount > 1 then ctrlReason = 'ctrl_legacy' end
        if not ctrlReason and hotbuildCount == 1 and probeHotbuild then
            local loaded, module = pcall(import, '/mods/ClaretHotbuild/modules/ContextActions.lua')
            if not loaded or type(module) ~= 'table' or rawget(module, 'CtrlSelectionContract') ~= 1
                or type(rawget(module, 'Execute')) ~= 'function' then
                ctrlReason = 'ctrl_legacy'
            end
        end
    end
    local reason = isReplay and 'replay' or nil
    if not reason and type(activeMods) ~= 'table' then reason = 'roster' end
    local available = not reason
    if available then
        for _, mod in pairs(activeMods) do
            if type(mod) == 'table' and (mod.name == 'Instant Assist' or mod.uid == 'instant-assist-1.1.1'
                or mod.uid == 'instant-assist-v01') then
                available = false
                reason = 'conflict'
            end
        end
    end
    local strings = import('/mods/ClaretQoL/modules/Localization.lua').Strings
    local ok, message = api.Localization.Register('claretqol', strings)
    if not ok then
        error('[ClaretQoL] Localization registration failed: ' .. tostring(message))
    end
    local official = import('/mods/ClaretCore/modules/OfficialModules.lua')
    ok, message = official.RegisterQoL {
        title = 'QoL',
        titleKey = 'claretqol.title',
        inline = function(parent, layout)
            return import('/mods/ClaretQoL/modules/Settings.lua').Create(parent, layout, api, options,
                available, reason, not ctrlReason, ctrlReason)
        end,
    }
    if not ok then
        error('[ClaretQoL] Settings registration failed: ' .. tostring(message))
    end

    -- Core owns each registered feature's scope and option subscription.
    local function RegisterComponent(id, start, option)
        if type(id) ~= 'string' or id == '' then
            return false, 'Component ID required'
        end
        return api.RegisterFeature('claretqol.' .. id, start, option)
    end
    if not isReplay then
        local starsOk, starsError = RegisterComponent('assist_stars', function(scope)
            import('/mods/ClaretQoL/modules/AssistStars.lua').Start(scope, options, api.Localization,
                core.IsKeyCaptureActive, markerLayout)
        end, options.selectionAssistStars)
        if not starsOk then error('[ClaretQoL] Assist stars registration failed: ' .. tostring(starsError)) end
        local active = false
        local invalidate = import('/mods/ClaretQoL/modules/MixedEngineerAssist.lua').Install(ReUI, function()
            return active
        end)
        local registered, reason = RegisterComponent('mixed_engineer_assist', function(scope)
            active = true
            scope:Defer(function()
                active = false
                invalidate()
            end)
        end, options.mixedEngineerAssist)
        if not registered then error('[ClaretQoL] Mixed engineer assist registration failed: ' .. tostring(reason)) end
    end
    local fpsOk, fpsError = RegisterComponent('fps_limit', function(scope)
        local rate = import('/mods/ClaretQoL/modules/FpsRate.lua')
        local attempted = false
        scope:Defer(function()
            if attempted then ConExecute('sc_FrameTimeClamp 0') end
        end)
        local function apply()
            attempted = true
            ConExecute(rate.Command(options.fpsRate:Get()))
        end
        scope:Bind(options.fpsRate.OnChanged, apply)
        -- FAF 3841 applies the profile clamp after CreateUI returns. Chain
        -- that startup write once, keeping any other mod's wrapper intact.
        local game = import('/lua/ui/game/gamemain.lua')
        local adjust = rawget(game, 'AdjustFrameRate')
        if type(adjust) == 'function' then
            local pending = true
            local afterProfile
            local function detach()
                pending = false
                if game.AdjustFrameRate == afterProfile then game.AdjustFrameRate = adjust end
            end
            local reapply = scope:Guard(apply)
            afterProfile = function()
                adjust()
                if pending then
                    detach()
                    reapply()
                end
            end
            scope:Defer(detach)
            game.AdjustFrameRate = afterProfile
        end
        apply()
    end, options.fpsLimit)
    if not fpsOk then error('[ClaretQoL] FPS registration failed: ' .. tostring(fpsError)) end
    if available then
        local active = false
        local invalidate = import('/mods/ClaretQoL/modules/InstantAssist.lua').Install(ReUI, function()
            return active
        end)
        local registered, reason = RegisterComponent('instant_assist', function(scope)
            active = true
            scope:Defer(function()
                active = false
                invalidate()
            end)
        end, options.instantAssist)
        if not registered then error('[ClaretQoL] Instant Assist registration failed: ' .. tostring(reason)) end
    end
    if not ctrlReason then
        local active = false
        local invalidate, activate = import('/mods/ClaretQoL/modules/CtrlInput.lua').Install(ReUI, function()
            return active and not core.IsKeyCaptureActive()
        end, hotbuildCount == 1)
        local registered, errorMessage = RegisterComponent('ctrl_lock', function(scope)
            active = true
            scope:Defer(function()
                active = false
                invalidate()
            end)
            if activate then activate() end
        end, options.ctrlLock)
        if not registered then error('[ClaretQoL] Ctrl lock registration failed: ' .. tostring(errorMessage)) end
    end
    if not isReplay then
        local active = false
        local invalidate = import('/mods/ClaretQoL/modules/StartupFactory.lua').Install(ReUI, function()
            return active
        end)
        local registered, errorMessage = RegisterComponent('startup_factory', function(scope)
            active = true
            scope:Defer(function()
                active = false
                invalidate()
            end)
        end, options.startupFactory)
        if not registered then error('[ClaretQoL] Startup registration failed: ' .. tostring(errorMessage)) end
    end
    local lockFilter, builder
    if isReplay == false then
        local loaded, filter = pcall(function()
            return import('/mods/ClaretQoL/modules/SelectionLockFilter.lua').FilterMixed
        end)
        if loaded and type(filter) == 'function' then lockFilter = filter
        elseif not loaded then WARN('[ClaretQoL] Selection lock filter unavailable: ' .. tostring(filter)) end
        local ok, provider = pcall(function()
            local policy = import('/mods/ClaretQoL/modules/SmartSelectionPolicy.lua')
            local takeAssistClick
            if policy.InstallAssistClick then
                local installed, readClick = pcall(policy.InstallAssistClick, ReUI, function()
                    return options.selectionSkipAssist:Get() and not core.IsKeyCaptureActive()
                end)
                if installed then takeAssistClick = readClick
                else WARN('[ClaretQoL] Assist double-click unavailable: ' .. tostring(readClick)) end
            end
            local provider = policy.CreateBuilder(
                function() return ReUI.Options.Mods.ClaretQoL end,
                function(code) return IsKeyDown(code) end, takeAssistClick)
            -- The menu is nonmodal. SelectionBox only starts on unhandled world presses.
            if options.selectionBoxMethod then
                provider.AttachBox = function(owner)
                    return import('/mods/ClaretQoL/modules/SelectionBox.lua').Create(owner, options,
                        core.IsKeyCaptureActive)
                end
            end
            return provider
        end)
        if ok then
            builder = provider
            local register = rawget(core, 'RegisterSelectionPolicyV1')
            if type(register) == 'function' then
                local registered, accepted = pcall(register, builder)
                if not registered or not accepted then
                    WARN('[ClaretQoL] Smart selection registration failed: ' .. tostring(accepted))
                end
            end
        else WARN('[ClaretQoL] Builder selection unavailable: ' .. tostring(provider)) end
    end
    return { RegisterComponent = RegisterComponent, SelectionLockFilterV1 = lockFilter, BuilderSelectionV1 = builder,
        AssistStarScaleV1 = options.selectionAssistStarScale }
end
