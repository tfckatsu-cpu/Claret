-- Player-only, opt-in. Only an explicit row release can change units.
local Lifecycle = import('/mods/ClaretCore/modules/Lifecycle.lua')
local Game = import('/lua/ui/game/gamemain.lua')
local Data = import('/mods/ClaretUI/modules/EconomyData.lua')
local NAME = 'ClaretUI.Economy'
local BATCH = 128

function CreatePreview(scope, box, options)
    return import('/mods/ClaretUI/modules/EconomyDisplay.lua').Preview(scope, box, options)
end

local function OwnView(army)
    return army == Game.OriginalFocusArmy and army == GetFocusArmy() and not IsObserver() and not SessionIsReplay()
end

local function Run(scope, army, options)
    local mode = import('/lua/ui/game/commandmode.lua').GetCommandMode
    local roster = Data.Create(army)
    local parent = Game.GetStatusCluster()
    local function Visible()
        return not scope.closed and OwnView(army) and not Game.gameUIHidden
            and not IsDestroyed(parent) and not parent:IsHidden() and GetUIControlsAlpha() >= 0.5
    end
    local function Interactive()
        return Visible() and not options.economyPassive:Get() and not GetInputCapture()
            and not mode()[1] and not ReUI.ClaretCore.IsKeyCaptureActive() and not ReUI.ClaretCore.IsMenuOpen()
    end
    local display
    local function Activate(row, modifiers)
        if not Interactive() then return end
        if not modifiers.Right then
            local result = roster:Toggle(row)
            if result then display.Update(result) end
            return
        end
        local candidates = roster:Current(row)
        if not candidates[1] then return end
        local picked = candidates
        if modifiers.Shift then
            local selection, seen = {}, {}
            local function Append(value)
                local id = value:GetEntityId()
                if not seen[id] then
                    seen[id] = true
                    table.insert(selection, value)
                end
            end
            for _, current in ipairs(GetSelectedUnits() or {}) do
                if IsDestroyed(current) or current:IsDead() or current:GetArmy() ~= army
                    or GetUnitById(current:GetEntityId()) ~= current then return end
                Append(current)
            end
            for _, value in ipairs(picked) do Append(value) end
            picked = selection
        end
        if not Interactive() then return end
        -- Spending owns an explicit contributor roster. The optional
        -- Hotbuild host can exempt this exact native selection event from QoL
        -- map-selection policies without suppressing stock notifications.
        local loaded, selectExplicit = pcall(function()
            return rawget(ReUI.ClaretHotbuild, 'SelectExplicitRosterV1')
        end)
        if loaded and type(selectExplicit) == 'function' then
            local ok, accepted = pcall(selectExplicit, army, picked)
            if not ok then
                WARN('[ClaretUI] Spending selection failed: ' .. tostring(accepted))
                return
            end
            if accepted == nil then SelectUnits(picked)
            elseif accepted ~= true then return end
        else
            SelectUnits(picked)
        end
        if modifiers.zoom and Interactive() then UIZoomTo(candidates) end
    end
    display = import('/mods/ClaretUI/modules/EconomyDisplay.lua').Create(scope, parent, options,
        Interactive, scope:Guard(Activate))
    -- The player-only host may start inside FocusArmyChanged, after legacy
    -- sync callbacks but before FAF merges UnitData and applies ReleaseIds.
    local firstBeat, reseed = true, false
    local function Sync(data)
        if not OwnView(army) then return end
        -- OnSync callbacks precede the stock UnitData merge. Re-seed on the next beat.
        if data.ArmyTransfer then
            for _, transfer in pairs(data.ArmyTransfer) do
                if transfer.from == army or transfer.to == army then reseed = true; break end
            end
        end
        roster:Sync(data.UnitData, data.ReleaseIds)
    end
    local function Selected(event)
        if event and OwnView(army) then roster:Add(event.added or event.newSelection) end
    end

    local nextSweep, nextSources, nextProbe, previousGameTime = 0, 0, 0
    local function Beat()
        if not Visible() then
            if previousGameTime then
                display.Hide()
                roster:DiscardSweep()
                previousGameTime = nil
            end
            return
        end
        if firstBeat then
            firstBeat, reseed = false, true
            roster:Add(GetSelectedUnits())
        end
        display.SyncInput()
        local now, gameTime = GetSystemTimeSeconds(), GetGameTimeSeconds()
        if previousGameTime and (now < nextSweep or gameTime == previousGameTime) then return end
        if now >= nextSources then
            if reseed then roster:Sync(UnitData); reseed = false end
            roster:Sources()
            nextSources = now + 1
        end
        previousGameTime = gameTime
        local result = roster:Step(BATCH, now >= nextProbe)
        nextSweep = now + (result and 0.5 or 0.09)
        if result then
            if now >= nextProbe then nextProbe = now + 1 end
            display.Update(result)
        end
    end

    scope:Defer(function() RemoveOnSyncCallback(NAME) end)
    AddOnSyncCallback(scope:Guard(Sync), NAME)
    scope:Defer(function() Game.ObserveSelection:AddObserver(nil, NAME) end)
    Game.ObserveSelection:AddObserver(scope:Guard(Selected), NAME)
    local tick = scope:Guard(Beat)
    scope:Defer(function() Game.RemoveBeatFunction(tick) end)
    Game.AddBeatFunction(tick, true)
end

function Start(_, scope, isReplay, options)
    local army = Game.OriginalFocusArmy
    if isReplay or type(army) ~= 'number' or army < 1 or Data.LegacyActive() then return end
    local enabled = options.economyEnabled
    local controller = Lifecycle.Create(function(child) Run(child, army, options) end, function(error)
        WARN('[ClaretUI] economy: ' .. tostring(error))
    end)
    local function Apply() controller:SetEnabled(enabled:Get() == true and OwnView(army)) end
    scope:Defer(function() controller:Destroy() end)
    scope:Bind(enabled.OnChanged, Apply)
    Apply()
end
