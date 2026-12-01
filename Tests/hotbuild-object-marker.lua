table.getn=function(value) return #value end
math.mod=function(a,b) return a%b end
local replay,focus,original,world=false,1,1,true
local info,position,gameTime=nil,{100,0,200},125
local sent,progressReads,englishLoads={},0,0
local markerType={Type='Marker',Lifetime=5,Marker=true,Ring='ring'}
local ping={OriginalFocusArmy=1,PingTypes={marker=markerType}}
local game={supressExitDialog=false}
local languages={ueb1301_desc='Power Generator',xsl0401_name='Ythotha',xsl0401_desc='Experimental Assault Bot',
 url0402_name='Monkeylord',
 uel0303_name='Titan',uel0303_desc='Heavy Assault Bot'}
local unitArmy,dead,fraction=1,false,0.456
local blueprint={BlueprintId='ueb1301',Description='<LOC ueb1301_desc>French fallback',
 CategoriesHash={STRUCTURE=true,TECH3=true,ENERGYPRODUCTION=true}}
local unit={
 IsDead=function() return dead end,
 GetBlueprint=function() return blueprint end,
 GetArmy=function() return unitArmy end,
 GetFractionComplete=function() progressReads=progressReads+1; return fraction end,
}
info={blueprintId='ueb1301',userUnit=unit}
local env=setmetatable({
 import=function(path)
  if path=='/lua/ui/game/gamemain.lua' then return game end
  if path=='/lua/ui/game/ping.lua' then ping.OriginalFocusArmy=original; return ping end
  if path=='/lua/ui/game/worldview.lua' then return {viewLeft={CursorOverWorld=world}} end
  if path=='/loc/US/strings_db.lua' then englishLoads=englishLoads+1; return languages end
  error(path)
 end,
 SessionIsReplay=function() return replay end,
 GetFocusArmy=function() return focus end,
 IsAlly=function(a,b) return a==b or (a==1 and b==2) or (a==2 and b==1) end,
 GetRolloverInfo=function() return info end,
 GetMouseWorldPos=function() return position end,
 GetArmiesTable=function() return {armiesTable={[1]={color='own'},[2]={color='ally'},[3]={color='enemy'}}} end,
 GetGameTimeSeconds=function() return gameTime end,
 Vector=function(x,y,z) return {x,y,z} end,
 SimCallback=function(data) sent[#sent+1]=data end,
 math={mod=math.mod,floor=math.floor},
 __blueprints=setmetatable({},{__index=function(_,id)
  if id==string.lower(blueprint.BlueprintId) then return blueprint end
 end}),
},{__index=_G})
assert(loadfile('../mods/ClaretHotbuild/modules/ObjectMarker.lua','t',env))()
assert(env.Execute() and #sent==1)
local data=sent[1].Args
assert(sent[1].Func=='SpawnPing' and data.Name=='T3 PGEN 45% 2:05'
 and data.Owner==0 and data.Color=='own' and data.Marker and data.Location[1]==100,
 'ally marker uses English text, stock marker data, owner, time and snapshot progress')
position[1]=900; fraction=0.9
assert(data.Location[1]==100 and data.Name=='T3 PGEN 45% 2:05',
 'position and text remain snapshots')
unitArmy=3; focus=2; gameTime=130
assert(env.Execute() and #sent==2 and progressReads==1
 and sent[2].Args.Name=='T3 PGEN 2:10' and sent[2].Args.Color=='own',
 'enemy progress is never read; allied focus keeps original ownership')
original=-1; assert(not env.Execute() and #sent==2,'observer cannot mark after changing focus')
original=1; replay=true; assert(not env.Execute(),'replay cannot mark')
replay=false; focus=3; assert(not env.Execute(),'enemy focus cannot mark')
focus=1; game.supressExitDialog=true; assert(not env.Execute(),'end dialog cannot mark')
game.supressExitDialog=false; world=false; assert(not env.Execute(),'UI hover cannot mark')
world=true; info={blueprintId='unknown',userUnit=unit}; assert(not env.Execute(),'unknown radar contact rejected')
info={blueprintId='ueb9999',userUnit=unit}; assert(not env.Execute(),'mismatched rollover rejected')
info={blueprintId='ueb1301',userUnit=unit}; dead=true; assert(not env.Execute(),'dead unit rejected')
dead=false; position={0/0,0,1}; assert(not env.Execute(),'invalid position rejected')
position={1,0,1}; unitArmy=1; fraction=math.huge
assert(env.Execute() and sent[3].Args.Name=='T3 PGEN 2:10','invalid progress is omitted')
position={math.huge,0,1}; assert(not env.Execute(),'positive infinity position rejected without math.huge in module')
position={-math.huge,0,1}; assert(not env.Execute(),'negative infinity position rejected without math.huge in module')
position={1,0,1}
blueprint={BlueprintId='ueb1301',Description='Usine terrestre',CategoriesHash={STRUCTURE=true}}
fraction=1; assert(env.Execute() and sent[4].Args.Name=='Structure [ueb1301] 2:10',
 'unverified ASCII foreign text never becomes a marker name')
blueprint={BlueprintId='xsl0401',Description='<LOC xsl0401_desc>Anything',
 General={UnitName='<LOC xsl0401_name>Wrong Locale'},
 CategoriesHash={MOBILE=true,EXPERIMENTAL=true,LAND=true}}
info={blueprintId='xsl0401',userUnit=unit}
assert(env.Execute() and sent[5].Args.Name=='Ythotha 2:10',
 'known experimental uses its English unit name rather than a generic description')
assert(englishLoads==1,'English module is cached')
local examples={
 {{STRUCTURE=true,MASSEXTRACTION=true,TECH2=true},'T2 MEX'},
 {{STRUCTURE=true,MASSFABRICATION=true,TECH3=true},'T3 MASS FAB'},
 {{STRUCTURE=true,FACTORY=true,LAND=true,RESEARCH=true,TECH3=true},'T3 LAND HQ'},
 {{STRUCTURE=true,FACTORY=true,AIR=true,SUPPORTFACTORY=true,TECH2=true},'T2 AIR SUPPORT FAC'},
 {{STRUCTURE=true,ANTIMISSILE=true,SILO=true,TECH3=true},'T3 SMD'},
 {{STRUCTURE=true,ANTIAIR=true,TECH3=true},'T3 AA'},
 {{STRUCTURE=true,ENERGYPRODUCTION=true,HYDROCARBON=true,TECH1=true},'HYDRO'},
 {{COMMAND=true},'ACU'},
}
for _,example in ipairs(examples) do
 blueprint.CategoriesHash=example[1]
 assert(env.Execute() and sent[#sent].Args.Name==example[2]..' 2:10',
  'common FAF category gets an unambiguous short English name')
end
blueprint={BlueprintId='uel0303',Description='<LOC uel0303_desc>ignored',
 General={UnitName='<LOC uel0303_name>ignored'},CategoriesHash={MOBILE=true,TECH3=true}}
info={blueprintId='uel0303',userUnit=unit}
assert(env.Execute() and sent[#sent].Args.Name=='Titan 2:10','ordinary mobile unit uses its English proper name')
blueprint.General={}
assert(env.Execute() and sent[#sent].Args.Name=='T3 Heavy Assault Bot 2:10',
 'English description is used when the unit has no known proper name')
blueprint={BlueprintId='ueb1301',Description='<LOC ueb1301_desc>Power Generator',CategoriesHash={STRUCTURE=true}}
info={blueprintId='ueb1301',userUnit=unit}
local failureLoads=0
local env2=setmetatable({
 import=function(path)
  if path=='/loc/US/strings_db.lua' then failureLoads=failureLoads+1; error('unavailable') end
  if path=='/lua/ui/game/worldview.lua' then return {viewRight={CursorOverWorld=true}} end
  return env.import(path)
 end,
},{__index=env})
assert(loadfile('../mods/ClaretHotbuild/modules/ObjectMarker.lua','t',env2))()
assert(env2.Execute() and env2.Execute() and failureLoads==1
 and sent[#sent].Args.Name=='Structure [ueb1301] 2:10',
 'English import failure is cached and uses the English fallback on the right world view')
local previousCount,previousReads=#sent,progressReads
env.IsAlly=function(a,b) return a==b end
blueprint={BlueprintId='url0402',Description='<LOC url0402_desc>ignored',
 General={UnitName='<LOC url0402_name>ignored'},CategoriesHash={MOBILE=true,EXPERIMENTAL=true}}
info={blueprintId='url0402',armyIndex=1}
assert(env.Execute() and #sent==previousCount+1 and progressReads==previousReads
 and sent[#sent].Args.Name=='Monkeylord 2:10',
 'logged enemy rollover without userUnit or entity ID dispatches without reading progress')
info.armyIndex=-1; assert(not env.Execute(),'negative army index rejected')
info.armyIndex=1.5; assert(not env.Execute(),'fractional army index rejected')
info.armyIndex=99; assert(not env.Execute(),'unknown army rejected')
info.armyIndex=2; info.blueprintId='unknown'; assert(not env.Execute(),'unidentified radar contact rejected')
info.blueprintId='ueb9999'; assert(not env.Execute(),'missing blueprint rejected')
info.blueprintId='url0402'; blueprint.CategoriesHash={}
assert(not env.Execute(),'non-unit blueprint rejected')
print('PASS: static English markers, guarded visibility, owner, progress and snapshots')
