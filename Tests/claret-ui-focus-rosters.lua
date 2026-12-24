-- Real Runtime, Lifecycle, InfoShare, Spending controller and EconomyData. Only
-- native APIs and the two display sinks are adapters. FAF 3841 UserSync.lua:
-- old callbacks, hashed categories in unspecified order, stock merge, releases.
local function Check(sequence, check, extras)
    local time, focus, globalScans, sends, spent, shared, packet = 0, 1, 0, 0
    local callbacks, legacy, beats, modules, units, warnings, selections = {}, {}, {}, {}, {}, {}, {}
    local env = setmetatable({table=dofile('Tests/lua50-sizes-helper.lua')()}, {__index=_G})
    env._G=env
    local function noop() end
    env.WARN=function(s) table.insert(warnings,s) end
    local function Clean() assert(not warnings[1],warnings[1]) end
    local status={IsHidden=function() return false end}
    local game={OriginalFocusArmy=1,GetStatusCluster=function() return status end,
        ObserveSelection={AddObserver=function(_,fn,id) selections[id]=fn end}, RegisterChatFunc=noop,
        AddBeatFunction=function(fn) beats[fn]=true end,
        RemoveBeatFunction=function(fn) assert(beats[fn]); beats[fn]=nil end}
    local options=setmetatable({}, {__index=function(t,k)
        local at={OnChanged={Add=noop,Remove=noop},Get=function()
            return k=='economyEnabled' or k=='infoShareList' or k=='infoShareOwn' or k=='infoShareSmd'
        end}
        rawset(t,k,at);return at
    end})
    local all={{human=true,nickname='A',authorizedCommandSources={1}},
        {human=true,nickname='B',authorizedCommandSources={2}},
        {human=true,nickname='Other',authorizedCommandSources={3}}}
    env.ReUI={ClaretCore={Localization={Text=function(v) return v end}}}
    env.IsDestroyed=function() return false end
    env.GetFocusArmy=function() return focus end
    env.IsObserver=function() return false end
    env.SessionIsReplay=function() return false end
    env.GetSystemTimeSeconds=function() return time end
    env.GetGameTimeSeconds=env.GetSystemTimeSeconds
    env.GameTick=function() return math.floor(time*10) end
    env.GetArmiesTable=function() return {armiesTable=all} end
    env.IsAlly=function(a,b) return a==1 and b==2 end
    env.GetSessionClients=function() return {[1]={connected=true,authorizedCommandSources={1}},
        [2]={connected=true,authorizedCommandSources={2}},[3]={connected=true,authorizedCommandSources={3}}} end
    env.SessionSendChatMessage=function(ids,p)
        assert(#ids==1 and ids[1]==2,'ordinary exchange only targets eligible ally')
        if p.Identifier then packet=p.rows; sends=sends+1 end
    end
    env.GetSelectedUnits=function() return {} end
    env.GetIdleEngineers,env.GetIdleFactories,env.GetArmyAvatars=noop,noop,noop
    env.GetUIControlsAlpha=function() return 1 end
    env.GetUnitById=function(id) return units[id] end
    env.LOC=function(s) return s end
    env.__blueprints={}
    local function Unit(id,army)
        local bp={BlueprintId='smd'..id,CategoriesHash={STRUCTURE=true,TECH3=true,ANTIMISSILE=true,SILO=true}}
        env.__blueprints[bp.BlueprintId]=bp
        units[id]={GetArmy=function() return army end,GetEntityId=function() return id end,
            GetBlueprint=function() return bp end,IsDead=function() return false end,
            GetFocus=noop,GetEconData=function() return {energyRequested=id,energyConsumed=id,energyProduced=0} end,
            GetWorkProgress=function() return 0 end,GetFractionComplete=function() return 0.42 end,
            GetPosition=function() return {id,0,id} end}
    end
    Unit(11,1);Unit(22,2);Unit(33,1)
    env.UnitData={[11]={army=1}}
    env.pairs=function(t)
        if t==env.UnitData then globalScans=globalScans+1 end
        return pairs(t)
    end
    env.AddOnSyncCallback=function(fn,id) assert(not legacy[id]);legacy[id]=fn end
    env.RemoveOnSyncCallback=function(id) assert(legacy[id]);legacy[id]=nil end
    env.AddOnSyncHashedCallback=function(fn,cat,id)
        callbacks[cat]=callbacks[cat] or {};assert(not callbacks[cat][id]);callbacks[cat][id]=fn
    end
    env.RemoveOnSyncHashedCallback=function(cat,id) assert(callbacks[cat][id]);callbacks[cat][id]=nil end
    modules['/lua/ui/game/gamemain.lua']=game
    modules['/lua/ui/game/commandmode.lua']={GetCommandMode=function() return {} end}
    modules['/mods/ClaretUI/modules/InfoShareDisplay.lua']={Create=function()
        return {Render=function(_,rows) shared=rows end}
    end}
    modules['/mods/ClaretUI/modules/EconomyDisplay.lua']={Create=function(scope)
        scope:Defer(function() spent=nil end)
        return {Update=function(v) spent=v end,SyncInput=noop, Hide=function() spent=nil end}
    end}
    env.import=function(path)
        if not modules[path] then
            local leaf=path:match('/features/(%w+)%.lua$')
            if leaf and leaf~='InfoShare' and leaf~='Economy' then return {Start=noop} end
            local m=setmetatable({}, {__index=env})
            assert(loadfile('..'..path,'t',m))();modules[path]=m
        end
        return modules[path]
    end
    local runtime=env.import('/mods/ClaretUI/modules/Runtime.lua').Create(false,options)
    local host=env.import('/mods/ClaretCore/modules/Lifecycle.lua').Create(function(scope) runtime:Start(scope) end,env.WARN)
    assert(host:SetEnabled(true));Clean()
    local function Tick()
        time=time+0.6
        for fn in pairs(beats) do fn() end
        Clean()
    end
    local function Send(f,new,old,preMerge)
        focus=f
        for _,fn in pairs(legacy) do fn(new) end
        for _,kind in ipairs(sequence) do
            if new[kind] then for _,fn in pairs(callbacks[kind] or {}) do fn(new[kind]) end end
        end
        if preMerge then preMerge() end
        local merged={}
        for id,d in pairs(old) do merged[id]=d end
        for id,d in pairs(new.UnitData or {}) do merged[id]=d end
        for id in pairs(new.ReleaseIds or {}) do merged[id]=nil end
        env.UnitData=merged;Clean()
    end
    local function HasOnly(result,wanted)
        return result and #result==1 and result[1].blueprint==wanted
    end
    local function Sampled()
        return spent and #spent.upkeep==1 and spent.upkeep[1].energy.rate==11
    end
    Tick()
    assert(Sampled() and HasOnly(shared,'smd11') and HasOnly(packet,'smd11'),'healthy known unit before Union')
    local oldData=callbacks.UnitData['ClaretUI.InfoShare']
    local oldEnhance=callbacks.EnhanceMessage['ClaretUI.InfoShare']
    local oldSelection=selections['ClaretUI.InfoShare']
    local retired={}
    for fn in pairs(beats) do retired[#retired+1]=fn end
    Send(2,{FocusArmyChanged={old=1,new=2},ReleaseIds={[11]=true},UnitData={[22]={army=2}}},env.UnitData)
    if check~='rapid' then Tick() end
    assert(not spent and shared and #shared==0,'foreign focus must not show either roster')
    local stale=env.UnitData
    local data={FocusArmyChanged={old=2,new=1},UnitData={[11]={army=1},[22]={army=1}},ReleaseIds={[22]=true}}
    if extras then
        -- A valid old own handle whose data were released in this very packet
        -- must not be rediscovered from either the old table or the pre-merge delta.
        stale[33]={army=1}; data.UnitData[33]={army=1};data.ReleaseIds[33]=true
        -- An incorrectly labelled but still resolvable foreign handle never qualifies.
        Unit(44,3); data.UnitData[44]={army=1}
    end
    if check=='rapid' then
        local before,sent=globalScans,sends
        Send(1,data,stale,function()
            for _,fn in ipairs(retired) do fn() end
            assert(globalScans==before and sends==sent and not spent and #shared==0,
                'no stale display, publication or read of the old table from an earlier generation')
        end)
    else Send(1,data,stale) end
    if check=='cancel' or check=='dispose' or check=='neutral' then
        -- A second switch before the deferred callback must retire both rosters.
        local old={};for fn in pairs(beats) do old[#old+1]=fn end
        if check=='dispose' then host:Destroy();Clean()
        else
            local f=check=='neutral' and -1 or 2
            Send(f,{FocusArmyChanged={old=1,new=f}},env.UnitData)
        end
        local before=globalScans
        for _,fn in ipairs(old) do fn() end; Tick()
        assert(not spent and shared and #shared==0 and globalScans==before,'retired callback performed a seed')
    else
        Tick()
        if check=='rapid' then assert(Sampled(),'Spending recovered after two focus changes before a beat') end
        if check=='economy' then assert(Sampled(),'Spending recovered only the known current owned unit')
        else assert(HasOnly(shared,'smd11') and HasOnly(packet,'smd11'),'InfoShare recovered only current own SMD in display and packet') end
        if check=='stale' then
            local before=globalScans
            Unit(55,1);Unit(66,1)
            oldData({[55]={army=1}})
            oldSelection({newSelection={units[66]}})
            oldEnhance({{army=1,category='experimentals',trigger='started'}})
            Tick()
            assert(globalScans==before and HasOnly(shared,'smd11'),'retired listener crossed an A/B/A ownership generation')
            callbacks.UnitData['ClaretUI.InfoShare']({[55]={army=1}})
            selections['ClaretUI.InfoShare']({newSelection={units[66]}})
            Tick()
            assert(#shared==3,'current selection and delta remain live after return')
        end
        local once=globalScans
        for _=1,5 do Tick() end
        assert(globalScans==once,'focus recovery must not rescan UnitData on ordinary beats')
    end
    host:Destroy();Clean();assert(not next(beats) and not next(legacy))
end
local orders={
    {'UnitData','FocusArmyChanged','ReleaseIds'},{'UnitData','ReleaseIds','FocusArmyChanged'},
    {'FocusArmyChanged','UnitData','ReleaseIds'},{'FocusArmyChanged','ReleaseIds','UnitData'},
    {'ReleaseIds','UnitData','FocusArmyChanged'},{'ReleaseIds','FocusArmyChanged','UnitData'},
}
local errors,passes={},0
for _,order in ipairs(orders) do
    for _,kind in ipairs({'economy','info','cancel','rapid','neutral','dispose','stale'}) do
        for _,extra in ipairs({false,true}) do
            local ok,err=pcall(Check,order,kind,extra)
            if ok then passes=passes+1 else errors[#errors+1]=kind..' '..table.concat(order,',')..' '..tostring(extra)..': '..tostring(err) end
        end
    end
end
assert(#errors==0,passes..'/84 passed; '..table.concat(errors,'\n'))
print('PASS: 84 focus-return order, owner, release and teardown cases on both UI feature hosts')
