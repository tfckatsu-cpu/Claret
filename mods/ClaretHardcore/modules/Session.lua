local function StartingRosterAllowsEditing(focus)
    -- ArmySetup is the launch roster. Network clients may appear after UI
    -- initialization and include peers without any playing army.
    local scenario = SessionGetScenarioInfo()
    local setup = scenario and scenario.ArmySetup
    if type(setup) == 'table' then
        local ownArmy
        local otherHuman = false
        for _, army in pairs(setup) do
            if not army.Civilian then
                if army.ArmyIndex == focus then
                    if army.Human ~= nil then ownArmy = not not army.Human end
                elseif army.Human then
                    otherHuman = true
                end
            end
        end
        if otherHuman then return false, 'another-starting-player' end
        if ownArmy ~= nil then return ownArmy, 'scenario-roster' end
    end

    -- Some local scenarios expose no ArmySetup to the UI.
    local roster = GetArmiesTable()
    local armies = roster and roster.armiesTable
    local ownArmy = armies and armies[focus]
    if not ownArmy or ownArmy.civilian then return false, 'army-roster-unavailable' end
    for index, army in pairs(armies) do
        if index ~= focus and army.human and not army.civilian then
            return false, 'another-starting-player'
        end
    end
    return true, 'initial-army-roster'
end

function Create(options, isReplay)
    -- Keep dormant defense preferences in the profile, outside this session.
    local keys = { 'anonymous', 'construction', 'screamer' }
    local active = {}
    for _, key in ipairs(keys) do
        active[key] = isReplay == false and options[key]:Get() == true
    end

    local originalArmy
    local soloAtLaunch = false
    local apply
    local function hasLocalPlayer()
        return isReplay == false and originalArmy ~= nil and originalArmy > 0
            and not SessionIsReplay()
    end

    local function canPlay()
        return hasLocalPlayer() and not SessionIsGameOver()
    end

    local function canEdit()
        return soloAtLaunch
    end

    local function toggle(key)
        if not canEdit() then return false, 'locked' end
        if active[key] == nil then
            WARN('[ClaretHardcore] Unknown setting in toggle: ' .. tostring(key))
            return false, 'saveFailed'
        end
        local option = options[key]
        local previous = option:Get()
        local nextValue = not active[key]
        local function save(value)
            option:Set(value)
            option:Save()
            SavePreferences()
        end
        local ok, failure = pcall(save, nextValue)
        local reason = 'saveFailed'
        if ok and apply then
            ok, failure = pcall(apply, key, nextValue)
            reason = 'applyFailed'
        end
        if not ok then
            WARN('[ClaretHardcore] ' .. reason .. ' ' .. key .. ': ' .. tostring(failure))
            local restored = pcall(save, previous)
            if not restored then WARN('[ClaretHardcore] Could not restore ' .. key) end
            return false, reason
        end
        active[key] = nextValue
        return true
    end

    return {
        keys = keys,
        active = active,
        Activate = function(focusArmy, applyEffect)
            originalArmy = focusArmy
            apply = applyEffect
            local reason = 'inactive'
            if hasLocalPlayer() then soloAtLaunch, reason = StartingRosterAllowsEditing(focusArmy) end
            LOG('[ClaretHardcore] settings editable=' .. tostring(canEdit()) .. ' reason=' .. reason
                .. ' originalArmy=' .. tostring(originalArmy))
        end,
        Deactivate = function()
            soloAtLaunch = false
            apply = nil
        end,
        CanEdit = canEdit,
        CanPlay = canPlay,
        Toggle = toggle,
        Get = function(key) return active[key] end,
    }
end
