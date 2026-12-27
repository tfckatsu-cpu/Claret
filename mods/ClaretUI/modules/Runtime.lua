-- Claret UI feature host. A feature is a module with Start(self, scope, isReplay)
-- and optionally SetVisible(self, visible); its option drives that visibility.
local Lifecycle = import('/mods/ClaretCore/modules/Lifecycle.lua')
local features = {
    { id = 'positions', module = '/mods/ClaretUI/modules/features/RevealPositions.lua', option = 'revealPositions' },
    { id = 'acu', module = '/mods/ClaretUI/modules/features/AcuHealth.lua', option = 'acuHealth', playerOnly = true },
    { id = 'selection', module = '/mods/ClaretUI/modules/features/SelectionHud.lua', playerOnly = true },
    { id = 'economy', module = '/mods/ClaretUI/modules/features/Economy.lua', playerOnly = true },
    { id = 'engineerIndicators', module = '/mods/ClaretUI/modules/features/EngineerIndicators.lua', option = 'engineerIndicators' },
    { id = 'idleBuildings', module = '/mods/ClaretUI/modules/features/IdleBuildings.lua' },
    { id = 'mexes', module = '/mods/ClaretUI/modules/features/Mexes.lua', option = 'mexPanel' },
    { id = 'upgradeIndicators', module = '/mods/ClaretUI/modules/features/UpgradeIndicators.lua' },
    { id = 'allRings', module = '/mods/ClaretUI/modules/features/AllRings.lua', option = 'allRings' },
    { id = 'rally', module = '/mods/ClaretUI/modules/features/Rally.lua' },
    { id = 'infoShare', module = '/mods/ClaretUI/modules/features/InfoShare.lua' },
    { id = 'notifications', module = '/mods/ClaretUI/modules/features/Notifications.lua' },
}

local service = {}
service.__index = service

function Create(isReplay, options, markerLayout)
    return setmetatable({ isReplay = isReplay, options = options or {}, markerLayout = markerLayout, started = false }, service)
end

-- Each feature owns its callbacks and cleanup. A failed start must unwind
-- before visibility is subscribed, without taking down unrelated overlays.
local function StartFeature(host, parent, definition)
    if definition.playerOnly and host.isReplay then return end
    local controller = Lifecycle.Create(function(scope)
        local feature = import(definition.module)
        feature:Start(scope, host.isReplay, host.options, host.markerLayout)
        local option = definition.option and host.options[definition.option]
        if option and type(rawget(feature, 'SetVisible')) == 'function' then
            local function Apply(_, value)
                feature:SetVisible(value ~= false)
            end
            scope:Bind(option.OnChanged, Apply)
            Apply(nil, option:Get())
        end
    end, function(message)
        WARN('[ClaretUI] ' .. definition.id .. ': ' .. message)
    end)
    parent:Defer(function() controller:Destroy() end)
    if not definition.playerOnly then
        controller:SetEnabled(true)
        return
    end
    local own = import('/lua/ui/game/gamemain.lua').OriginalFocusArmy
    if type(own) ~= 'number' or own < 1 then return end
    local id = 'ClaretUI.player.' .. definition.id
    local function Refresh()
        controller:SetEnabled(GetFocusArmy() == own and not IsObserver())
    end
    parent:Defer(function() RemoveOnSyncHashedCallback('FocusArmyChanged', id) end)
    AddOnSyncHashedCallback(parent:Guard(Refresh), 'FocusArmyChanged', id)
    Refresh()
end

function service:Start(scope)
    if self.started then return end
    self.started = true
    scope:Defer(function() self.started = false end)
    for _, definition in ipairs(features) do
        StartFeature(self, scope, definition)
    end
end

