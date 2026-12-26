-- Actual SelectionHud read path, without emulating the renderer. Numeric
-- constants below follow FAF 3841 (f643861f): ACU T2/T3 suites, Aeon ACU
-- Shield/ShieldHeavy and UEF SACU Shield/ShieldGeneratorField. Other cases
-- model malformed mod data, duplicate slots, and independent stat values.
local installed={}
local env=setmetatable({import=function(path)
    if path=='/mods/ClaretCore/modules/Theme.lua' then return {Colors={},Metrics={},Fonts={}} end
    if path=='/lua/enhancementcommon.lua' then return {GetEnhancements=function(id) return installed[id] end} end
    if path=='/mods/ClaretUI/modules/SelectionHudFields.lua' then return {Fields={}} end
    return {}
end},{__index=_G})
assert(loadfile('../mods/ClaretUI/modules/features/SelectionHud.lua','t',env))()
local function Find(fn,wanted)
    for i=1,64 do
        local name,value=debug.getupvalue(fn,i)
        if not name then break end
        if name==wanted then return value end
    end
    error('missing actual production closure '..wanted)
end
local Read=Find(Find(env.Start,'CreateHud'),'ReadSelection')
local nextId=0
local function Unit(bp,active,stats,dead)
    nextId=nextId+1; local id=nextId; installed[id]=active
    stats=stats or {}
    return {IsDead=function() return dead==true end, GetBlueprint=function() return bp end,
        GetEntityId=function() return id end, GetHealth=function() return 199 end,
        GetBuildRate=function() return 12 end, GetShieldRatio=function() return 0.5 end,
        GetEconData=function() return {massRequested=3,energyProduced=4} end,
        GetStat=function(_,key,default)
            if key=='VetExperience' or key=='VetMassKillCredit' or key=='ReclaimedMass' then
                local v=stats[key]; if v==false then return nil end
                if v==nil then return {Value=default} end
                return {Value=v}
            end
            error('unexpected stat '..key)
        end}
end
local function Bp(categories,economy,enhancements,preset)
    return {CategoriesHash=categories,Economy=economy,Enhancements=enhancements,EnhancementPresetAssigned=preset}
end
local suite={AdvancedEngineering={BuildCostMass=800,BuildCostEnergy=21000},
    T3Engineering={BuildCostMass=2400,BuildCostEnergy=50000,Prerequisite='AdvancedEngineering'},
    Shield={BuildCostMass=1300,BuildCostEnergy=35000,ShieldMaxHealth=8000},
    ShieldHeavy={BuildCostMass=2300,BuildCostEnergy=123750,Prerequisite='Shield',ShieldMaxHealth=25000}}
local acu=Bp({COMMAND=true},{BuildCostMass=10000,BuildCostEnergy=100000,BuildRate=10},suite)
local sacuShield={Shield={BuildCostMass=2000,BuildCostEnergy=100200,ShieldMaxHealth=26000},
    ShieldGeneratorField={BuildCostMass=3500,BuildCostEnergy=360800,Prerequisite='Shield',ShieldMaxHealth=52000}}
local function Costs(units,mass,energy)
    local t=Read(units)
    assert(t.massCost==mass and t.energyCost==energy,'expected '..mass..'/'..energy..', got '..tostring(t.massCost)..'/'..tostring(t.energyCost))
    return t
end
local failures,count={},0
local function Case(name,fn)
    count=count+1;local ok,err=pcall(fn)
    if not ok then failures[#failures+1]=name..': '..tostring(err) end
end
Case('stock ACU T3 installed in one slot includes T2 and excludes hull',function()
    Costs({Unit(acu,{LCH='T3Engineering'})},3200,71000)
end)
Case('ordinary T2 only keeps its own current cost, no future upgrade',function()
    Costs({Unit(acu,{LCH='AdvancedEngineering'})},800,21000)
end)
Case('duplicate root and prerequisite entries are counted once per unit',function()
    Costs({Unit(acu,{LCH='T3Engineering',legacy1='T3Engineering',legacy2='AdvancedEngineering'})},3200,71000)
end)
Case('same enhancement name on two different units counts twice',function()
    Costs({Unit(acu,{LCH='T3Engineering'}),Unit(acu,{LCH='T3Engineering'})},6400,142000)
end)
Case('Aeon heavy shield includes prerequisite, actual shield ratio unchanged',function()
    local t=Costs({Unit(acu,{Back='ShieldHeavy'})},3600,158750)
    assert(t.shield==12500 and t.available.shield and t.health==199 and t.buildPower==12)
end)
Case('independent installed branches combine, no unrelated enhancement',function()
    Costs({Unit(acu,{LCH='T3Engineering',Back='ShieldHeavy'})},6800,229750)
end)
Case('ordinary SACU base plus full manually installed chain',function()
    local bp=Bp({SUBCOMMANDER=true},{BuildCostMass=2100,BuildCostEnergy=25200},sacuShield)
    Costs({Unit(bp,{Back='ShieldGeneratorField'})},7600,486200)
end)
Case('preset category charges prerequisite in hull, later upgrade only once',function()
    local bp=Bp({SUBCOMMANDER=true,Shield=true},{BuildCostMass=4100,BuildCostEnergy=125400},sacuShield)
    Costs({Unit(bp,{Back='ShieldGeneratorField'})},7600,486200)
end)
Case('explicit preset assignment with no category hashes (cost overrides)',function()
    local bp=Bp({SUBCOMMANDER=true},{BuildCostMass=5500,BuildCostEnergy=100000},sacuShield,{Enhancements={'Shield'}})
    Costs({Unit(bp,{Back='ShieldGeneratorField'})},9000,460800)
end)
Case('whole stock preset list already represented in hull, leaf slot only',function()
    local bp=Bp({SUBCOMMANDER=true,Shield=true,ShieldGeneratorField=true},{BuildCostMass=7600,BuildCostEnergy=486200},sacuShield,{Enhancements={'Shield','ShieldGeneratorField'}})
    Costs({Unit(bp,{Back='ShieldGeneratorField'})},7600,486200)
end)
Case('preset categories are not the only evidence when all costs overridden',function()
    local bp=Bp({SUBCOMMANDER=true},{BuildCostMass=4500,BuildCostEnergy=111111},sacuShield,{Enhancements={'Shield','ShieldGeneratorField'}})
    Costs({Unit(bp,{Back='ShieldGeneratorField'})},4500,111111)
end)
Case('shared prerequisite and broken cycle contribute each known node once',function()
    local bp=Bp({COMMAND=true},{}, {A={BuildCostMass=100,BuildCostEnergy=1000,Prerequisite='B'},
        B={BuildCostMass=200,BuildCostEnergy=2000,Prerequisite='A'}, C={BuildCostMass=300,BuildCostEnergy=3000,Prerequisite='B'}})
    Costs({Unit(bp,{first='A',second='C'})},600,6000)
end)
Case('missing or malformed prerequisite stops at known cost',function()
    local bp=Bp({COMMAND=true},{},{A={BuildCostMass=100,BuildCostEnergy=1000,Prerequisite='Unknown'},
        B={BuildCostMass=200,BuildCostEnergy=2000,Prerequisite={}}})
    Costs({Unit(bp,{first='A',second='B',ghost='Missing',number=5})},300,3000)
end)
Case('ordinary unit remains hull only even with installed enhancement metadata',function()
    local bp=Bp({ENGINEER=true},{BuildCostMass=40,BuildCostEnergy=260,BuildRate=5},suite)
    local t=Costs({Unit(bp,{LCH='T3Engineering'})},40,260)
    assert(t.buildPower==5)
end)
Case('none installed means no ACU purchase cost, not hull, and zero missing shield',function()
    local t=Costs({Unit(acu,nil)},0,0); assert(t.shield==0 and not t.available.shield)
end)
Case('mass credit distinct from capped XP and reclaim, other rates unchanged',function()
    local unit=Unit(acu,nil,{VetExperience=25,VetMassKillCredit=650,ReclaimedMass=8})
    local t=Read({unit});assert(t.massKilled==650 and t.massReclaimed==8 and t.count==1)
    assert(t.massRate==-3 and t.energyRate==4 and t.health==199 and t.buildPower==12)
end)
Case('aggregate independent mass credits, no dead unit or XP substitution',function()
    local t=Read({Unit(acu,nil,{VetExperience=9,VetMassKillCredit=1200,ReclaimedMass=40}),
        Unit(acu,nil,{VetExperience=40,VetMassKillCredit=51,ReclaimedMass=3}),
        Unit(acu,nil,{VetExperience=90,VetMassKillCredit=false,ReclaimedMass=1}),
        Unit(acu,nil,{VetExperience=999,VetMassKillCredit=9999,ReclaimedMass=999},true)})
    assert(t.count==3 and t.massKilled==1251 and t.massReclaimed==44)
end)
Case('missing mass credit remains zero even with nonzero XP',function()
    local t=Read({Unit(acu,nil,{VetExperience=320,VetMassKillCredit=false})});assert(t.massKilled==0 and t.massReclaimed==0)
end)
assert(#failures==0,table.concat(failures,'\n'))
print('PASS: Selection HUD exact cost and mass-credit totals ('..count..' source cases)')
