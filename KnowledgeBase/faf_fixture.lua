-- Appended only to the private map script. No callbacks from UI to Sim.
local ScenarioUtils = import('/lua/sim/ScenarioUtilities.lua')
local populated = false

function OnPopulate()
    ScenarioUtils.InitializeArmies()
    populated = true
end

local units = {}
local ids = {}
local enemyArmy = 0

local function Remember(name, unit, event, army)
    assert(unit and not unit.Dead and unit:GetArmy() == army and unit:GetUnitId() == event.unit,
        'QA unit mismatch: ' .. name)
    if army == 1 then
        ids[name] = unit:GetEntityId()
    else
        enemyArmy = army
    end
    units[name] = unit
    LOG('FAF fixture ' .. name .. ' type=' .. unit:GetUnitId() .. ' army=' .. army .. ' hp=' .. unit:GetHealth())
end

local function Alive(name)
    local unit = units[name]
    assert(unit and not unit.Dead, 'QA unit lost: ' .. name)
    return unit
end

local function SetPercent(unit, percent)
    local hp = math.max(1, math.floor(unit:GetMaxHealth() * percent / 100))
    unit:SetHealth(unit, hp)
    assert(math.abs(unit:GetHealth() - hp) < 1, 'QA health mismatch')
end

local function ArmyFor(role)
    if role ~= 'enemy' then return 1 end
    -- /noAi still creates a hostile civilian slot. Do not change alliances,
    -- focus, vision or the fog of war to make a test pass.
    for index, brain in pairs(ArmyBrains) do
        if brain.Civilian and brain.Name == 'ARMY_17' and IsEnemy(1, index) then
            return index
        end
    end
    error('QA enemy army unavailable')
end

local function SetStored(brain, resource, amount, stat)
    assert(amount <= brain:GetArmyStat(stat, 0).Value, 'QA amount exceeds storage')
    local change = amount - brain:GetEconomyStored(resource)
    if change > 0 then
        brain:GiveResource(resource, change)
    elseif change < 0 then
        brain:TakeResource(resource, -change)
    end
end

local function Apply(event, player)
    if event.op == 'spawn' then
        local army = ArmyFor(event.army)
        local count = event.count or 1
        for i = 1, count do
            local x = event.x + (event.dx or 0) * (i - 1)
            local z = event.z + (event.dz or 0) * (i - 1)
            local name = count == 1 and event.name or event.name .. '_' .. i
            local unit = CreateUnitHPR(event.unit, army, x, GetTerrainHeight(x, z), z, 0, 0, 0)
            assert(unit, 'QA spawn failed: ' .. name)
            if event.health_pct then SetPercent(unit, event.health_pct) end
            Remember(name, unit, event, army)
        end
    elseif event.op == 'health' then
        SetPercent(Alive(event.target), event.health_pct)
    elseif event.op == 'damage' then
        local target = Alive(event.target)
        Damage(Alive(event.source), target:GetPosition(), target, event.amount, 'Normal')
    elseif event.op == 'resources' then
        SetStored(player, 'MASS', event.mass, 'Economy_MaxStorage_Mass')
        SetStored(player, 'ENERGY', event.energy, 'Economy_MaxStorage_Energy')
        WaitTicks(1)
        LOG('FAF fixture stored ' .. player:GetEconomyStored('MASS') .. ' ' .. player:GetEconomyStored('ENERGY'))
    elseif event.op == 'build' then
        local builder = Alive(event.builder)
        local x, z = event.x, event.z
        assert(not builder.UnitBeingBuilt and player:CanBuildStructureAt(event.unit, {x, GetTerrainHeight(x, z), z}),
            'QA site blocked or builder busy')
        player:BuildStructure(builder, event.unit, {x, z, 0}, false)
        for i = 1, 100 do
            WaitTicks(1)
            if builder.UnitBeingBuilt then
                Remember(event.name, builder.UnitBeingBuilt, event, 1)
                return
            end
        end
        error('QA build did not start')
    else
        error('Unknown QA operation')
    end
end

local function Publish(index)
    -- Sync loses custom keys every beat. Re-publish a snapshot so a late
    -- HUD can catch up without a command or acknowledgement back to Sim.
    Sync.FafQaFixture = { run = run, completed = index, ids = table.copy(ids), enemyArmy = enemyArmy }
end

local function Prepare()
    -- BeginSession finishes teams, props and resources after OnStart returns.
    WaitTicks(2)
    local player = ArmyBrains[1]
    assert(populated and not SessionIsReplay() and ScenarioInfo.type == 'skirmish'
        and ScenarioInfo.Options.Victory == 'sandbox' and ScenarioInfo.map == map
        and not ScenarioInfo.GameHasAIs and player and player.Human
        and player.Name == 'ARMY_1' and player.Nickname == profile, 'Unexpected QA session')
    for index, brain in pairs(ArmyBrains) do
        assert(index == 1 or brain.Civilian, 'Unexpected QA army')
    end
    local start = GetGameTick()
    for index, event in ipairs(events) do
        local due = start + event.tick
        while GetGameTick() < due do
            Publish(index - 1)
            WaitTicks(math.min(5, due - GetGameTick()))
        end
        LOG('FAF fixture event ' .. index .. ' ' .. event.op .. ' tick=' .. GetGameTick())
        Apply(event, player)
    end
    for i = 1, 600 do
        Publish(table.getn(events))
        WaitTicks(5)
    end
end

function OnStart()
    ForkThread(Prepare)
end
