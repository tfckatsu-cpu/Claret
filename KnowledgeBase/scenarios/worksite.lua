-- checks: crew hostile_army healed resources hit constructing completed
-- frames: worksite building complete
-- evidence: worksite crew hostile_army
-- evidence: building hit constructing
-- evidence: complete completed
-- Read stock UI data in the shared world, including a real engineer build.
local function crewMember(id, z)
    local unit = GetUnitById(id)
    if not unit or unit:GetArmy() ~= GetFocusArmy() or unit:GetUnitId() ~= 'uel0105' then return false end
    local p = unit:GetPosition()
    return math.abs(p[1] - 200) < 1 and math.abs(p[3] - z) < 1
end

function Run(qa)
    local ids = qa.ids
    local engineer = GetUnitById(ids.engineer)
    qa.check('crew', crewMember(ids.crew_1, 80) and crewMember(ids.crew_2, 84))
    local army = GetArmiesTable().armiesTable[qa.enemyArmy]
    qa.check('hostile_army', army and army.civilian and IsEnemy(GetFocusArmy(), qa.enemyArmy))
    UIZoomTo({GetUnitById(ids.crew_1)}, 1)
    WaitSeconds(1.2)
    qa.capture('worksite', nil, 1)
    if not qa.awaitEvent(5, 25) then return end
    LOG('FAF QA healed hp=' .. engineer:GetHealth() .. ' at event ' .. qa.completed)
    qa.check('healed', engineer:GetHealth() == 120)
    local stored = GetEconomyTotals().stored
    LOG('FAF QA stored ' .. stored.MASS .. ' ' .. stored.ENERGY)
    -- Production continues between the Sim tick and this UI frame.
    qa.check('resources', stored.MASS >= 199 and stored.MASS <= 205
        and stored.ENERGY >= 1799 and stored.ENERGY <= 1900)
    if not qa.awaitEvent(7, 18) then return end
    qa.check('hit', engineer:GetHealth() == 90)
    local generator = GetUnitById(qa.ids.generator)
    if not generator then return end
    local previous = GetSelectedUnits() or {}
    SelectUnits({generator})
    UIZoomTo({generator}, 1)
    WaitSeconds(1.2)
    local fraction = generator:GetFractionComplete()
    qa.check('constructing', generator:GetUnitId() == 'ueb1101' and generator:GetArmy() == GetFocusArmy()
        and fraction > 0 and fraction < 1)
    qa.capture('building')
    local deadline = GetSystemTimeSeconds() + 40
    repeat
        WaitFrames(4)
    until generator:GetFractionComplete() == 1 or GetSystemTimeSeconds() >= deadline
    qa.check('completed', generator:GetFractionComplete() == 1 and generator:GetEntityId() == qa.ids.generator)
    WaitFrames(6)
    qa.capture('complete')
    SelectUnits(previous)
end
