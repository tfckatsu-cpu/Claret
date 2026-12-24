Version = '0.1.24'
local BuildStamp = '20261224-4'
LOG('[Claret][build] hardcore=' .. Version .. ' stamp=' .. BuildStamp)

ReUI.Require {
    'ClaretCore >= 0.10.43',
    'ReUI.Core >= 1.7.0',
    'ReUI.UI >= 1.0.0',
    'ReUI.Options >= 1.2.0',
    enabled = true,
}

function Main(isReplay)
    local path = '/mods/ClaretHardcore/modules/'
    local api = ReUI.ClaretCore.APIv1
    local options = ReUI.Options.Mods['ClaretHardcore']
    local session = import(path .. 'Session.lua').Create(options, isReplay)
    local settings = import(path .. 'Settings.lua')
    local ok, reason = api.Localization.Register('clarethardcore', settings.Strings)
    if not ok then error('[ClaretHardcore] ' .. tostring(reason)) end

    local definition = {
        id = 'claret-hardcore',
        title = 'Hardcore',
        titleKey = 'clarethardcore.title',
        inline = function(parent, layout)
            return settings.Create(parent, layout, api, session)
        end,
    }
    local official = import('/mods/ClaretCore/modules/OfficialModules.lua')
    local register = rawget(official, 'RegisterHardcore') or api.RegisterSettingsSection
    ok, reason = register(definition)
    if not ok then error('[ClaretHardcore] ' .. tostring(reason)) end

    local cleanupConstruction
    local cleanupIdentity
    local applyWorldColors
    local function enableIdentity()
        cleanupIdentity, applyWorldColors = import(path .. 'Identity.lua').Install(api.Localization)
    end
    if isReplay == false then
        ReUI.Core.OnPreCreateUI(function()
            -- Stock buttons capture their OnClick function when they are created.
            cleanupConstruction = import(path .. 'Construction.lua').Install(function()
                return session.active.construction
            end)
            if session.active.anonymous then enableIdentity() end
        end)
    end

    local lifetime = {
        Get = function() return isReplay == false end,
        OnChanged = { Add = function() end, Remove = function() end },
    }
    ok, reason = api.RegisterFeature('claret-hardcore.session', function(scope)
        if cleanupConstruction then scope:Defer(cleanupConstruction) end
        scope:Defer(function()
            if cleanupIdentity then cleanupIdentity() end
        end)
        if applyWorldColors then applyWorldColors() end
        local game = import('/lua/ui/game/gamemain.lua')
        local setScreamer = import(path .. 'Screamer.lua').Create(scope, GetFrame(0), session.CanPlay, game)
        local army = game.OriginalFocusArmy
        session.Activate(army, function(key, enabled)
            if key == 'screamer' then
                setScreamer(enabled)
            elseif key == 'anonymous' then
                if enabled then
                    enableIdentity()
                    local applied, failure = pcall(applyWorldColors)
                    if not applied then
                        cleanupIdentity(true)
                        cleanupIdentity, applyWorldColors = nil, nil
                        error(failure)
                    end
                else
                    cleanupIdentity(true)
                    cleanupIdentity, applyWorldColors = nil, nil
                end
            end
        end)
        scope:Defer(session.Deactivate)
        setScreamer(session.active.screamer)
    end, lifetime)
    if not ok then error('[ClaretHardcore] ' .. tostring(reason)) end
end
