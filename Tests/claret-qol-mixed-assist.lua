table.getn = function(t) return #t end
local hook, selection, enabled, calls, originalCalls = nil, {}, true, 0, 0
local duringOriginal, partial, failCallback
local ignoreSelection, failSuppression = false, false
local warnings = {}
local mode, activeTemplate, deferred = {false, false}, nil, {}
local function unit(name, entity, tech, builds, army, engineer)
    return {
        name=name, builds=builds, GetEntityId=function() return entity end,
        GetArmy=function() return army or 1 end, IsDead=function(self) return self.dead end,
        IsInCategory=function(_, category)
            return category == 'ENGINEER' and engineer ~= false or category == 'TECH'..tech
        end,
    }
end
local t1 = unit('t1', 1, 1, false)
local t2 = unit('t2', 2, 2, false)
local t3 = unit('t3', 3, 3, true)
local nonengineer = unit('tank', 4, 1, false, 1, false)
local foreign = unit('foreign', 5, 1, false, 2)
local env = setmetatable({
    WARN=function(message) table.insert(warnings, message) end,
    __blueprints={
        building={CategoriesHash={STRUCTURE=true}}, power={CategoriesHash={STRUCTURE=true}},
        tower={CategoriesHash={STRUCTURE=true}}, mobile={CategoriesHash={MOBILE=true}},
    },
    import=function(path)
        if path == '/lua/ui/game/commandmode.lua' then return {GetCommandMode=function() return mode end} end
        assert(path == '/lua/ui/game/gamemain.lua', 'only FAF command and selection modules are needed')
        return {SetIgnoreSelection=function(value)
            ignoreSelection=value
            if value and failSuppression then error('command mode failed') end
        end}
    end,
    GetFocusArmy=function() return 1 end,
    GetSelectedUnits=function() return selection end,
    GetActiveBuildTemplate=function() return activeTemplate end,
    GetUnitCommandData=function(units) return nil, nil, units[1] end,
    EntityCategoryContains=function(builder, bp)
        if type(builder.builds) == 'table' then return builder.builds[bp] == true end
        return builder.builds and bp == 'building'
    end,
    SelectUnits=function(units)
        if not ignoreSelection then mode, activeTemplate = {false, false}, nil end
        selection=partial and not units[3] and {units[1]} or units
    end,
    ForkThread=function(callback)
        local thread=coroutine.create(callback)
        local ok, frames=coroutine.resume(thread)
        assert(ok and frames == 1, 'template work waits exactly one UI frame')
        table.insert(deferred, thread)
    end,
    WaitFrames=coroutine.yield,
    SimCallback=function(data, selected)
        assert(selected and data.Func == 'SelectHighestEngineerAndAssist' and data.Args.TargetId == 3,
            'callback targets a capable senior')
        assert(#selection == 2 and selection[1] == t1 and selection[2] == t2,
            'only eligible junior engineers receive callback')
        calls=calls+1
        if failCallback then error('dispatch failure') end
    end,
}, {__index=_G})
env._G=env
assert(loadfile('../mods/ClaretQoL/modules/MixedEngineerAssist.lua', 't', env))()
local invalidate=env.Install({Core={Hook=function(_, _, decorate) hook=decorate end}}, function() return enabled end)
local issue=hook(function(issued)
    originalCalls=originalCalls+1
    if duringOriginal then duringOriginal(issued) end
    return 'original'
end)
local units={t1,t2,t3,nonengineer,foreign}
local command={CommandType='BuildMobile', Clear=true, Blueprint='building',
    Target={Type='Position'}, Units=units}
selection=units
assert(issue(command)=='original' and calls==1 and selection==units, 'eligible mixed selection dispatches and restores')
command.Clear=false; issue(command); command.Clear=true
assert(calls==2, 'Shift placement also dispatches')
enabled=false; issue(command); enabled=true
command.Blueprint='mobile'; issue(command); command.Blueprint='building'
selection={t1}; issue(command); selection=units
t3.builds=false; issue(command); t3.builds=true
assert(calls==2, 'disabled, mobile, selection mismatch and no capable builder skip')
partial=true; issue(command); partial=false
assert(calls==2 and selection==units, 'a nonempty native subset of only the requested helpers restores and skips')
failCallback=true; issue(command); failCallback=false
assert(calls==3 and selection==units, 'dispatch failure restores selection')
duringOriginal=function() command.Units={t1,t3}; selection=command.Units end
issue(command); duringOriginal=nil
assert(calls==3, 'changed command and selection cannot redirect captured units')
assert(originalCalls==9, 'original handler forwarded exactly once for each notification')
local otherFaction = unit('other-faction-t3', 6, 3, false)
local originalCallback=env.SimCallback
env.SimCallback=function(data, selected)
    assert(selected and data.Args.TargetId==3 and #selection==1 and selection[1]==otherFaction,
        'same-tier engineer from another faction assists the capable builder')
    calls=calls+1
end
command.Units={t3,otherFaction}; selection=command.Units
issue(command)
assert(calls==4 and selection==command.Units, 'same-tier incapable engineer assists with selection restored')
env.SimCallback=originalCallback

local function nextFrame()
    local work = deferred
    deferred = {}
    for _, thread in ipairs(work) do
        local ok, message=coroutine.resume(thread)
        assert(ok, tostring(message))
        assert(coroutine.status(thread) == 'dead', 'no polling after template dispatch')
    end
end
local function openTemplate(first, second)
    mode={'build',{name=first}}
    activeTemplate={3, 5, {first, 0, 0, 0}, {second, 0, 1, 0}}
end
local function templateOrder(blueprint, clear, order)
    issue({CommandType=order or 'BuildMobile', Clear=clear, Blueprint=blueprint,
        Target={Type='Position'}, Units=units})
end
selection=units
t1.builds={power=true}
t2.builds={power=true}
t3.builds={power=true, building=true, tower=true}
local nativeOrders, dispatched = {}, {}
duringOriginal=function(issued)
    if issued.CommandType == 'BuildMobile' then table.insert(nativeOrders, issued.Blueprint) end
    if issued.Clear then mode, activeTemplate = {false, false}, nil end
end
env.SimCallback=function(data, selected)
    originalCallback(data, selected)
    dispatched[calls] = table.concat(nativeOrders, ',')
end

openTemplate('power', 'building')
templateOrder('power', true)
assert(calls == 4 and #deferred == 1, 'T1 first still schedules a single assist for the mixed template')
templateOrder('building', false)
templateOrder('power', false) -- another T1 in a drag must not land after Guard
templateOrder(nil, true, 'None')
assert(calls == 4 and #deferred == 1, 'template members and FAF’s terminal None leave the conversion deferred')
nextFrame()
assert(calls == 5 and dispatched[5] == 'power,building,power' and selection == units and not ignoreSelection,
    'one Guard goes to the T3 engineer after all three orders; selection is restored')

openTemplate('tower', 'power')
local shiftMode = mode
templateOrder('tower', false)
templateOrder('power', false)
nextFrame()
assert(calls == 6 and mode == shiftMode and activeTemplate and not ignoreSelection,
    'Shift placement also assists and preserves the live cursor when T3 comes first')
templateOrder('tower', false)
templateOrder('power', false)
nextFrame()
assert(calls == 7 and mode == shiftMode, 'another Shift placement still assists the capable builder')

openTemplate('power', 'power')
templateOrder('power', false)
nextFrame()
assert(calls == 7, 'engineers who can build the whole template keep their normal orders')
openTemplate('power', 'building')
templateOrder('power', false)
templateOrder(nil, true, 'Move')
nextFrame()
assert(calls == 7, 'an intervening real order cannot be overwritten by deferred Guard')
openTemplate('power', 'building')
templateOrder('power', false)
selection={t3}
nextFrame()
assert(calls == 7 and selection[1] == t3, 'a changed selection cancels deferred Guard')
selection=units
openTemplate('power', 'building')
templateOrder('power', false)
invalidate()
nextFrame()
assert(calls == 7, 'teardown invalidates pending template assist even if the option is active again')

do
    local selectUnits = env.SelectUnits
    local attempts, persistent = 0, false
    env.SelectUnits = function(roster)
        if roster == units then
            attempts = attempts + 1
            if persistent or attempts == 1 then error('engine refused restore') end
        end
        selectUnits(roster)
    end
    mode, activeTemplate, duringOriginal = {false, false}, nil, nil
    selection, command.Units = units, units
    warnings = {}
    issue(command)
    assert(calls == 8 and attempts == 2 and selection == units and not ignoreSelection and #warnings == 0,
        'retry a transient restore error synchronously without dispatching a second order')
    attempts, persistent = 0, true
    issue(command)
    assert(calls == 9 and attempts == 2 and not ignoreSelection and #warnings == 1
        and warnings[1]:find('selection restore failed', 1, true), 'a permanent error releases suppression and is reported once')
    attempts, selection, warnings = 0, units, {}
    env.SelectUnits = function(roster)
        if roster == units then
            attempts = attempts + 1
            selection = {t3}
            return
        end
        selectUnits(roster)
    end
    issue(command)
    assert(attempts == 1 and #selection == 1 and selection[1] == t3 and not ignoreSelection and #warnings == 1,
        'a different selection after restore is diagnosed without overwriting it again')
    local previousCalls = calls
    attempts, selection, warnings, failSuppression = 0, units, {}, true
    issue(command)
    assert(calls == previousCalls and attempts == 0 and not ignoreSelection and selection == units and #warnings == 1,
        'partial suppression failure resets the local flag without selecting or issuing orders')
end

print('PASS: mixed engineer assist for single builds, complete templates, repeated Shift placements and cancellation')
