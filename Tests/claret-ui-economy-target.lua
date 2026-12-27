-- Synthetic target-affinity regression; no native orders or selection.
local source = '../mods/ClaretUI/modules/EconomyData.lua'
table.getn = table.getn or function(t)
    local n = 0
    while t[n + 1] ~= nil do n = n + 1 end
    return n
end
local function run(missing, guard, replacement, invalid, resume)
    local units, calls = {}, {}
    local now = 5
    local env = setmetatable({
        IsDestroyed = function(u) return u.dead end,
        GetUnitById = function(id) return units[id] end,
        GetGameTimeSeconds = function() return now end,
        GetIsPaused = function(xs) return xs[1].paused or false end,
        GetUnitCommandData = function() return { RULEUCC_Pause = true }, {}, {} end,
        SetPaused = function(xs, on)
            for _, u in ipairs(xs) do
                if on or resume ~= 'rejected' then u.paused = on end
                table.insert(calls, { unit = u, on = on })
            end
        end,
    }, { __index = _G })
    local program
    if setfenv then
        program = assert(loadfile(source))
        setfenv(program, env)
    else
        program = assert(loadfile(source, 't', env))
    end
    program()
    local function unit(id, isWorker)
        local u = { id = id, bp = { BlueprintId = isWorker and 'engineer' or 'identical-factory', CategoriesHash = {} } }
        u.GetEntityId = function() return id end
        u.GetArmy = function() return u.army or 1 end
        u.IsDead = function() return u.dead or false end
        u.GetBlueprint = function() return u.bp end
        u.GetFocus = function() return u.focus end
        u.GetGuardedEntity = function() return u.guard end
        u.GetWorkProgress = function() return u.progress or 0 end
        u.GetFractionComplete = function() return 0.4 end
        u.GetEconData = function()
            if u.econ ~= nil then return u.econ end
            if isWorker and not u.paused then return { energyRequested = 272, energyConsumed = 2, energyProduced = 0 } end
        end
        units[id] = u
        return u
    end
    local a, b, same, changed = unit(451), unit(452), unit(801, true), unit(802, true)
    same.focus, changed.focus = a, a
    local assistant
    if guard then
        assistant = unit(803, false)
        assistant.focus = a
        changed.focus, changed.guard, changed.progress = nil, assistant, 0.4
    end
    local roster = env.Create(1)
    roster:Add({ same, changed })
    local live = assert(roster:Step(32, false).projects[1])
    assert(live.energy.gap == 540 and live.energy.rate == 544)
    if replacement then
        -- A native entity ID is not a lifetime token. Simulate reuse without a
        -- sync event during a pending user release, with the same blueprint.
        if replacement=='target' then same.focus=unit(451,false)
        else
            local old=changed
            changed=unit(802,true); changed.focus=a
            assert(changed~=old)
        end
        local selected=roster:Current(live)
        assert(table.getn(selected)==1 and selected[1]==(replacement=='target' and changed or same))
        roster:Toggle(live)
        assert(table.getn(calls)==1 and calls[1].unit==(replacement=='target' and changed or same))
        return
    end
    local captured = assert(roster:Toggle(live).byKey[live.key])
    assert(captured.paused == 2 and table.getn(calls) == 2)
    if resume then
        same.econ, changed.econ = {}, {}
        local waiting = assert(roster:Toggle(captured).byKey[live.key])
        assert(waiting.paused == 0 and not waiting.controllable and not waiting.energy)
        assert(not roster:Toggle(waiting) and table.getn(calls) == 4, 'cannot repeat a pending resume')
        now = 6
        assert(roster:Step(32, false).byKey[live.key])
        if resume == 'retargeted' then
            same.focus, changed.focus = b, b
            assert(not roster:Current(waiting)[1] and not roster:Step(32, false).byKey[live.key],
                'a different target invalidates the transition before the deadline')
            return
        end
        now = 7
        local final = roster:Step(32, false).byKey[live.key]
        if resume == 'rejected' then
            assert(final and final.paused == 2 and final.controllable, 'a failed resume restores the paused controls')
        else
            assert(not final, 'a project without fresh spending expires')
        end
        return
    end
    if invalid then
        if invalid=='dead' then a.dead=true
        elseif invalid=='foreign' then a.army=2
        elseif invalid=='foreign-hop' then a.focus=b; b.army=2
        else
            local newTarget=unit(451,false)
            same.focus,changed.focus=newTarget,newTarget
        end
        assert(not roster:Current(captured)[1] and not roster:Toggle(captured) and table.getn(calls)==2)
        assert(same.paused and changed.paused and not roster:Step(32,false).byKey[captured.key])
        return
    end
    if guard then
        if missing then assistant.focus = nil else assistant.focus=b end
    elseif missing then changed.focus = nil else changed.focus = b end
    local current = roster:Current(captured)
    assert(table.getn(current) == 1 and current[1] == same, 'click included unverified/wrong-project worker')
    local remaining=assert(roster:Step(32,false).byKey[captured.key])
    assert(remaining.paused==1 and table.getn(remaining.items)==1, 'a completed sweep must omit the unverified participant')
    if missing then
        if guard then assistant.focus = a else changed.focus = a end
        current = roster:Current(captured)
        assert(table.getn(current) == 2, 'same target could not recover after temporary loss of evidence')
    end
    roster:Toggle(captured)
    assert(not same.paused)
    assert(changed.paused == not missing, 'unpaused a different project, or stranded a verified same-project worker')
end
run(false)
run(true)

run(false, true)
run(true, true)
run(false, false, "target")
run(false, false, "unit")
run(false, false, nil, "dead")
run(false, false, nil, "foreign")
run(false, false, nil, "foreign-hop")
run(false, false, nil, "reused-id")
run(false, false, nil, nil, 'rejected')
run(false, false, nil, nil, 'retargeted')
run(false, false, nil, nil, 'expired')

-- A self-project at zero delivery still has positive requested mass and progress.
-- Without evidence of the original target, a held action must be temporarily
-- inert, and it may become available again when the engine reports the work.
do
    local calls = 0
    local u = { paused=false, progress=0.4, rates={massRequested=10,massConsumed=0,massProduced=0} }
    local bp = {BlueprintId='silo',CategoriesHash={STRUCTURE=true}}
    function u:GetEntityId() return 31 end
    function u:GetArmy() return 1 end
    function u:IsDead() return false end
    function u:GetBlueprint() return bp end
    function u:GetFocus() return self.focus end
    function u:GetGuardedEntity() return self.guard end
    function u:GetWorkProgress() return self.progress end
    function u:GetEconData() return self.rates end
    local env=setmetatable({
        IsDestroyed=function() return false end,
        GetUnitById=function(id) if id==31 then return u end end,
        GetGameTimeSeconds=function() return 5 end,
        GetIsPaused=function(xs) return xs[1].paused end,
        GetUnitCommandData=function() return {RULEUCC_Pause=true},{},{} end,
        SetPaused=function(xs,on) assert(xs[1]==u and not xs[2]); calls=calls+1; u.paused=on end,
    },{__index=_G})
    assert(loadfile(source,'t',env))()
    local model=env.Create(1);model:Add({u})
    local row=assert(model:Step(32,false).projects[1])
    assert(row.mass.gap==10 and row.mass.rate==10 and row.items[1].target==31)
    row=assert(model:Toggle(row).byKey[row.key])
    assert(u.paused and calls==1)
    u.rates={massRequested=0,massConsumed=0,massProduced=0}
    assert(not model:Current(row)[1] and not model:Toggle(row) and calls==1)
    assert(not model:Step(32,false).byKey[row.key])
    u.rates={massRequested=10,massConsumed=0,massProduced=0}
    assert(model:Current(row)[1]==u and model:Step(32,false).byKey[row.key])
    model:Toggle(row); assert(not u.paused and calls==2)
    -- Contradictory guard evidence must take precedence over a native
    -- self-focus handle. The former self-project must not resume a new task.
    row=assert(model:Step(32,false).projects[1])
    row=assert(model:Toggle(row).byKey[row.key])
    assert(u.paused and calls==3)
    u.focus=u
    u.guard={GetArmy=function() return 1 end,IsDead=function() return false end,
        GetFocus=function() return nil end,GetEntityId=function() return 32 end}
    assert(not model:Current(row)[1] and not model:Toggle(row) and calls==3,
        'contradictory guard cannot confirm the original self-work')

end
print('PASS: Spending verifies held target identity, assistant chain, missing evidence recovery and zero-delivery self work')
