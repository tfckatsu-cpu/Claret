table.getn = function(t) return #t end
local hook, selection, enabled, calls, originalCalls = nil, {}, true, 0, 0
local duringOriginal, partial, failCallback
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
    __blueprints={building={CategoriesHash={STRUCTURE=true}}, mobile={CategoriesHash={MOBILE=true}}},
    GetFocusArmy=function() return 1 end,
    GetSelectedUnits=function() return selection end,
    GetUnitCommandData=function(units) return nil, nil, units[1] end,
    EntityCategoryContains=function(builder, bp) return builder.builds and bp == 'building' end,
    SelectUnits=function(units) selection=partial and {} or units end,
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
env.Install({Core={Hook=function(_, _, decorate) hook=decorate end},
    Units={HiddenSelect=function(callback)
        local saved=selection
        callback()
        selection=saved
    end}}, function() return enabled end)
local issue=hook(function()
    originalCalls=originalCalls+1
    if duringOriginal then duringOriginal() end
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
assert(calls==2 and selection==units, 'partial hidden selection restores and skips')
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
print('PASS: mixed engineer assist selection, buildability, Shift and error guards')
