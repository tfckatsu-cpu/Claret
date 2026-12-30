-- Mounted only into a generated offline map. The scene supplies data, never Lua.
local ScenarioUtils = import('/lua/sim/ScenarioUtilities.lua')
local Framework = import('/lua/ScenarioFramework.lua')
local Fire = import('/lua/game.lua').FireState
local groups = {}
local armies = {blue = 1}

function OnPopulate()
    ScenarioUtils.InitializeArmies()
end

local function HoldFire(unit, name)
    unit:SetFireState(Fire.HOLD_FIRE)
    assert(unit:GetFireState() == Fire.HOLD_FIRE, 'Cinematic hold fire failed ' .. name)
end

local function Spawn(e, opening)
    local group = {}
    local count = e.count or 1
    local columns = e.columns or count
    for i = 0, count - 1 do
        local x = e.x + math.mod(i, columns) * (e.dx or 0)
        local z = e.z + math.floor(i / columns) * (e.dz or 0)
        local y = GetSurfaceHeight(x, z) + (e.altitude or 0)
        -- FAF 3841's spawn callback passes yaw in the middle slot.
        local unit = CreateUnitHPR(e.unit, armies[e.army], x, y, z, 0, math.rad(e.heading or 0), 0)
        assert(unit and unit:GetArmy() == armies[e.army], 'Cinematic spawn failed ' .. e.name)
        if opening then
            unit:SetFireState(Fire.HOLD_FIRE)
            -- Idle transports start landing immediately. Fly straight and level
            -- during the lead-in, with no enemy, aiming or combat order.
            if (e.altitude or 0) > 0 then
                local heading = math.rad(e.heading or 0)
                local tx = math.max(4, math.min(ScenarioInfo.size[1] - 4, x + 48 * math.sin(heading)))
                local tz = math.max(4, math.min(ScenarioInfo.size[2] - 4, z + 48 * math.cos(heading)))
                IssueMove({unit}, {tx, GetSurfaceHeight(tx, tz), tz})
            end
        elseif holdFire[e.name] then
            HoldFire(unit, e.name)
        end
        group[i + 1] = unit
    end
    groups[e.name] = group
end

local function Order(e)
    local target
    if e.target then
        for _, unit in ipairs(groups[e.target]) do
            if not unit.Dead then
                target = unit
                break
            end
        end
        if not target then return end
    else
        target = {e.x, GetSurfaceHeight(e.x, e.z), e.z}
    end
    for _, unit in ipairs(groups[e.name]) do
        if not unit.Dead then
            if e.op == 'attack' then IssueAttack({unit}, target)
            elseif e.op == 'advance' then IssueAggressiveMove({unit}, target)
            elseif e.op == 'patrol' then IssuePatrol({unit}, target)
            else IssueMove({unit}, target) end
        end
    end
end

local function Battle()
    WaitTicks(2)
    local player = ArmyBrains[1]
    assert(not SessionIsReplay() and ScenarioInfo.Options.Victory == 'sandbox'
        and not ScenarioInfo.GameHasAIs and player.Human and player.Nickname == expectedProfile
        and ScenarioInfo.map == '/maps/fafcinema/fafcinema.scmap', 'Unexpected session')
    for index, brain in pairs(ArmyBrains) do
        if brain.Civilian and brain.Name == 'ARMY_17' and IsEnemy(1, index) then armies.red = index end
    end
    assert(armies.red, 'Missing opposing army')
    if whiteArmy then SetArmyColor(1, 255, 255, 255)
    else SetArmyColor(1, 21, 152, 255) end
    SetArmyColor(armies.red, 250, 57, 14)
    SetAlliance(1, armies.red, 'Neutral')
    SetAlliance(armies.red, 1, 'Neutral')
    for _, e in ipairs(events) do
        if e.tick > 0 then break end
        if e.op == 'spawn' then Spawn(e, true) end
    end
    local placed = GetGameTick()
    LOG('FAF-CINE placed ' .. placed)
    while GetGameTick() < placed + settleTicks do WaitTicks(1) end
    local start = GetGameTick()
    for _, army in pairs(armies) do
        local w, h = ScenarioInfo.size[1], ScenarioInfo.size[2]
        Framework.CreateVisibleAreaLocation(math.max(w, h), {w / 2, 0, h / 2}, 130, ArmyBrains[army])
    end
    SetAlliance(1, armies.red, 'Enemy')
    SetAlliance(armies.red, 1, 'Enemy')
    for name, group in pairs(groups) do
        for _, unit in ipairs(group) do
            IssueClearCommands({unit})
            if holdFire[name] then HoldFire(unit, name)
            else unit:SetFireState(Fire.GROUND_FIRE) end
        end
        local pos = group[1]:GetPosition()
        LOG('FAF-CINE ready ' .. name .. ' altitude=' .. (pos[2] - GetSurfaceHeight(pos[1], pos[3])))
    end
    LOG('FAF-CINE action ' .. start)
    -- Re-publish through the shot so a late UI can join the same timeline.
    local nextEvent = 1
    while GetGameTick() - start <= 1200 do
        local tick = GetGameTick() - start
        while events[nextEvent] and events[nextEvent].tick <= tick do
            local e = events[nextEvent]
            if e.op ~= 'spawn' then Order(e)
            elseif e.tick > 0 then Spawn(e, false) end
            nextEvent = nextEvent + 1
        end
        Sync.FafCinematic = {start = start, completed = nextEvent - 1}
        WaitTicks(1)
    end
end

function OnStart()
    ForkThread(Battle)
end
