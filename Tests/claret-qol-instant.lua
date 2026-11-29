table.getn = function(value) return #value end
local hook, scheduled, selection, callbacks = nil, {}, {}, 0
local enabled = true
local target = {
    dead=false, fraction=0.5,
    IsDead=function(self) return self.dead end,
    IsInCategory=function(self, category) return category == 'STRUCTURE' end,
    GetFractionComplete=function(self) return self.fraction end,
    GetBlueprint=function() return {Physics={SkirtSizeX=2,SkirtSizeZ=2}} end,
    GetPosition=function() return {0,0,0} end,
}
local engineer = {
    dead=false,
    IsDead=function(self) return self.dead end,
    GetArmy=function() return 1 end,
    GetBlueprint=function() return {Footprint={SizeX=1,SizeZ=1},Economy={MaxBuildDistance=5}} end,
    GetPosition=function() return {0,0,0} end,
}
local current = target
local warnings = 0
local failDispatch = false
local onSelect
local env = setmetatable({
    categories={ENGINEER='engineer'},
    GetFocusArmy=function() return 1 end,
    GetUnitById=function() return current end,
    EntityCategoryContains=function(_, unit) return unit == engineer end,
    VDist3=function() return 0 end,
    ForkThread=function(callback) table.insert(scheduled, callback) end,
    WaitTicks=function() end,
    SelectUnits=function(units)
        selection=units
        if onSelect then onSelect() end
    end,
    GetSelectedUnits=function() return selection end,
    SimCallback=function(data, selected)
        assert(data.Func == 'AbortNavigation' and selected and selection[1] == engineer,
            'only intended engineers receive AbortNavigation')
        callbacks=callbacks+1
        if failDispatch then error('injected dispatch error') end
    end,
    WARN=function() warnings=warnings+1 end,
}, {__index=_G})
assert(loadfile('../mods/ClaretQoL/modules/InstantAssist.lua', 't', env))()
local reui = {
    Core={Hook=function(_, _, decorator) hook=decorator end},
    Units={HiddenSelect=function(callback)
        local before=selection
        callback()
        selection=before
    end},
}
local invalidate = env.Install(reui, function() return enabled end)
local originalCalls=0
local issue=hook(function() originalCalls=originalCalls+1; return 'original' end)
local function command(kind)
    return {CommandType=kind,Clear=true,Target={EntityId=10},Units={engineer}}
end
local function flush()
    local list=scheduled
    scheduled={}
    for _, callback in ipairs(list) do callback() end
end
local oldSelection = {name='player selection'}
selection=oldSelection
assert(issue(command('Guard')) == 'original', 'original handler result preserved')
flush()
assert(callbacks == 1 and selection == oldSelection, 'eligible assist dispatches once and restores selection')
issue(command('Reclaim'))
flush()
assert(callbacks == 1, 'direct reclaim never schedules callback')
issue(command('Guard'))
issue(command('Reclaim'))
flush()
assert(callbacks == 1, 'subsequent reclaim cancels pending assist')
issue(command('Guard'))
enabled=false
invalidate()
enabled=true
flush()
assert(callbacks == 1, 'disable and re-enable does not revive stale assist')
issue(command('Repair'))
engineer.dead=true
flush()
engineer.dead=false
assert(callbacks == 1, 'dead engineer is revalidated')
target.fraction=1
issue(command('Repair'))
flush()
assert(callbacks == 1, 'completed non-factory structure is excluded')
target.fraction=0.5
failDispatch=true
issue(command('Guard'))
flush()
assert(callbacks == 2 and warnings == 1 and selection == oldSelection,
    'dispatch errors are contained inside HiddenSelect and selection is restored')
failDispatch=false
local queued=command('Guard')
queued.Clear=false
issue(queued)
flush()
assert(callbacks == 2, 'queued assist does not dispatch')
issue(command('Guard'))
onSelect=function() selection=oldSelection end
flush()
onSelect=nil
assert(callbacks == 2, 'unexpected selection prevents dispatch')
issue(command('Guard'))
onSelect=function() selection={{}} end
flush()
onSelect=nil
assert(callbacks == 2, 'same-size selection with the wrong unit prevents dispatch')
issue(command('Guard'))
onSelect=function() issue(command('Reclaim')) end
flush()
onSelect=nil
assert(callbacks == 2, 'order issued during temporary selection invalidates dispatch')
local function positionGuard(units)
    return {CommandType='Guard', Clear=true, Target={Type='Position', Position={0,0,0}}, Units=units}
end
issue(command('Guard'))
assert(issue(positionGuard({})) == 'original', 'empty Guard notification reaches the original handler')
flush()
assert(callbacks == 3 and selection == oldSelection, 'empty Guard notification does not cancel entity assist')
issue(command('Guard'))
issue(positionGuard({engineer}))
flush()
assert(callbacks == 3, 'a position Guard with recipients cancels pending entity assist')
assert(originalCalls == 17, 'every issued command reaches the original handler')
print('PASS: QoL instant assist filters, cancellation and selection restoration')
