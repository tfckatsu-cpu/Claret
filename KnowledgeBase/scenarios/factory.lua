-- checks: prebuilt factory idle queue retained
-- frames: factory
-- evidence: factory factory queue
-- Stock FAF 3841. Only for a fresh local UEF sandbox on SCMP_036.
local function awaitValue(read)
    local deadline = GetSystemTimeSeconds() + 6
    repeat
        local value = read()
        if value then return value end
        WaitFrames(2)
    until GetSystemTimeSeconds() >= deadline
end

local function queueMatches(queue)
    return queue and table.getn(queue) == 3
        and queue[1].id == 'uel0105' and queue[1].count == 2
        and queue[2].id == 'uel0201' and queue[2].count == 3
        and queue[3].id == 'uel0101' and queue[3].count == 1
end

local function logQueue(unit)
    local items = {}
    local queue = PeekCurrentFactoryForQueueDisplay(unit) or {}
    for _, item in ipairs(queue) do
        table.insert(items, tostring(item.id) .. ' x' .. tostring(item.count))
    end
    LOG('Factory QA seconds=' .. GetGameTimeSeconds() .. ' id=' .. unit:GetEntityId() .. ' queue=' .. table.concat(items, ', '))
    return queue
end

function Run(qa)
    local army = GetFocusArmy()
    local options = SessionGetScenarioInfo().Options
    local allowed = SessionIsActive() and not SessionIsReplay() and not SessionIsMultiplayer()
        and army == 1 and options.PrebuiltUnits == 'On' and options.Victory == 'sandbox'
    if not qa.check('prebuilt', allowed) then return end
    import('/lua/ui/dialogs/eschandler.lua').HandleEsc(false)
    WaitFrames(4)
    -- /predeployed creates the factory on the simulation side before UI startup.
    local factory = awaitValue(function()
        for _, unit in pairs(GetIdleFactories() or {}) do
            if unit:GetArmy() == army
                and unit:GetUnitId() == 'ueb0101' and unit:GetFractionComplete() == 1 then
                return unit
            end
        end
    end)
    if not qa.check('factory', factory) then return end
    -- StartupSequence selects the commander after the opening camera move.
    awaitValue(function() return GetGameTimeSeconds() > 5.2 end)
    local previous = GetSelectedUnits() or {}
    local units = {factory}
    SelectUnits(units)
    UIZoomTo(units, 1)
    WaitSeconds(1.2)
    -- An idle factory may have no queue object until its first build order.
    local initial = PeekCurrentFactoryForQueueDisplay(factory)
    LOG('Factory QA initial=' .. tostring(initial) .. ' idle=' .. tostring(factory:IsIdle()))
    if qa.check('idle', factory:IsIdle() and not (initial and initial[1])) then
        IssueBlueprintCommandToUnits(units, 'UNITCOMMAND_BuildFactory', 'uel0105', 2)
        IssueBlueprintCommandToUnits(units, 'UNITCOMMAND_BuildFactory', 'uel0201', 3)
        IssueBlueprintCommandToUnits(units, 'UNITCOMMAND_BuildFactory', 'uel0101', 1)
        SetPaused(units, true)
        awaitValue(function()
            return GetIsPaused(units) and queueMatches(PeekCurrentFactoryForQueueDisplay(factory))
        end)
        LOG('Factory QA production paused=' .. tostring(GetIsPaused(units)))
        qa.check('queue', queueMatches(logQueue(factory)))
        local started = GetGameTimeSeconds()
        WaitFrames(5)
        qa.capture('factory')
        awaitValue(function() return GetGameTimeSeconds() >= started + 0.5 end)
        local selected = GetSelectedUnits() or {}
        qa.check('retained', GetGameTimeSeconds() >= started + 0.5 and GetIsPaused(units)
            and selected[1] == factory and table.getn(selected) == 1 and queueMatches(logQueue(factory)))
    end
    SetPaused(units, false)
    SelectUnits(previous)
end
