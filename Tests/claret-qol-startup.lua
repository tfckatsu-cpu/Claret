table.getn = function(value) return #value end
local hooks, selected, active, tick = {}, {}, true, 10
local builds, during = {}, nil
local currentMode, candidates = {}, {'ueb0101'}
local category = setmetatable({}, {__mul=function(a) return a end})
local commander = {
    IsDead=function() return false end,
    IsInCategory=function(_, value) return value == 'COMMAND' end,
    GetArmy=function() return 1 end,
}
local commands = {
    GetCommandMode=function() return currentMode end,
    StartCommandMode=function(mode, data) table.insert(builds, {mode=mode,id=data.name}) end,
}
local env=setmetatable({
    import=function() return commands end,
    categories={STRUCTURE=category,FACTORY=category,LAND=category,TECH1=category},
    GameTick=function() return tick end,
    GetFocusArmy=function() return 1 end,
    GetSelectedUnits=function() return selected end,
    GetUnitCommandData=function() return nil,nil,category end,
    EntityCategoryGetUnitList=function() return candidates end,
}, {__index=_G})
assert(loadfile('../mods/ClaretQoL/modules/StartupFactory.lua','t',env))()
local reui={Core={Hook=function(path,name,decorator) hooks[path..':'..name]=decorator end}}
local invalidate=env.Install(reui,function() return active end)
local issue=hooks['/lua/ui/game/commandmode.lua:OnCommandIssued'](function() end)
local startup=hooks['/lua/ui/game/gamemain.lua:StartupSequence'](function(avatars)
    selected={avatars[1]}
    if during then during() end
end)
startup({commander})
assert(table.getn(builds)==1 and builds[1].mode=='build' and builds[1].id=='ueb0101',
    'startup opens a unique buildable T1 land factory')
startup({commander})
assert(table.getn(builds)==1, 'startup attempts at most once per session')

local function retry(action, initial)
    hooks={}
    builds={}
    active=initial
    local cancel=env.Install(reui,function() return active end)
    issue=hooks['/lua/ui/game/commandmode.lua:OnCommandIssued'](function() end)
    during=function() action(cancel) end
    startup=hooks['/lua/ui/game/gamemain.lua:StartupSequence'](function(avatars)
        selected={avatars[1]}
        during()
    end)
    startup({commander})
    assert(table.getn(builds)==0, 'user activity or feature state prevents stale startup placement')
end
retry(function() issue({CommandType='Move'}) end, true)
retry(function(cancel) active=false; cancel(); active=true end, true)
retry(function() active=true end, false)
retry(function() currentMode={'order'} end, true)
currentMode={}
retry(function() candidates={'ueb0101','uab0101'} end, true)
candidates={'ueb0101'}
retry(function() selected={{}} end, true)
print('PASS: startup factory one-shot, orders and option lifecycle')
