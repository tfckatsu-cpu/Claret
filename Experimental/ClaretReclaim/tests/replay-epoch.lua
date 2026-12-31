-- From the repository root: texlua Experimental/ClaretReclaim/tests/replay-epoch.lua
-- The real product Index, State and both hooks run against a tiny event source.
-- No FAF source, sim, replay, Core runtime, engine renderer or profiles here.
local base=(arg and arg[1]) or 'Experimental/ClaretReclaim/ClaretReclaim'
local checkCount=0
local function check(x,msg) checkCount=checkCount+1;assert(x,msg) end
local function globals(env,baseenv) return setmetatable(env,{__index=baseenv or _G}) end
local function chunk(file,env)
    local fn
    if setfenv then fn=assert(loadfile(base..'/'..file));setfenv(fn,env)
    else
        -- FAF module environments expose getfenv(1), unlike newer host Lua.
        env.getfenv=function() return env end
        fn=assert(loadfile(base..'/'..file,'t',env))
    end
    fn()
end
local function fixture(conflict)
    local f={tick=0,painted={},layers={},frames=0,stock=0,retired=0,extra={},warns=0,native=0}
    local mods={{name='Claret Core',uid='claret-core-067'},{name='Claret Exact Reclaim',uid='90ab7e28-0295-46e7-9fec-79582b6c1acc'}}
    if conflict then table.insert(mods,{name='ReUI.Reclaim',uid='reui-reclaim-121'}) end
    local t=globals({getn=table.getn or rawlen},table);local m=globals({mod=math.mod or math.fmod},math)
    local env=globals({__active_mods=mods,GameTick=function()return f.tick end,IsDestroyed=function(e)return e.dead end,
        IsKeyDown=function()return false end,table=t,math=m,WARN=function()f.warns=f.warns+1 end});env._G=env
    local function view()return {IsHidden=function()return false end} end
    local world={viewLeft=view(),viewRight=view()};local root={};f.world=world
    local command={start={},finish={}}
    function command.GetCommandMode() return {false,false} end
    function command.AddStartBehavior(fn,k) command.start[k]=fn end
    function command.AddEndBehavior(fn,k) command.finish[k]=fn end
    local function driver()
        local d={DisableHitTest=function()end,SetNeedsFrameUpdate=function(self,on)self.enabled=on end}
        function d:Destroy()if self.dead then return end;self.dead=true;if self.OnDestroy then self:OnDestroy() end end
        f.driver=d;return d
    end
    local paint={}
    function paint.Create(v,config)
        local slot={view=v,layer={}};table.insert(f.layers,slot);return slot
    end
    function paint.Frame(slot,index,config,dt)
        f.frames=f.frames+1;f.painted[slot.view]=slot;slot.shown=true;slot.index=index
    end
    function paint.Hide(slot)slot.shown=false end
    function paint.Destroy(slot)
        if slot and not slot.layer.dead then slot.layer.dead=true;slot.shown=false;f.retired=f.retired+1 end
    end
    local game={GetGameParent=function()return root end}
    local supplied={['/lua/ui/game/worldview.lua']=world,['/lua/ui/game/commandmode.lua']=command,
        ['/mods/ClaretReclaim/modules/View.lua']=paint,['/lua/ui/game/gamemain.lua']=game,
        ['/lua/maui/group.lua']={Group=driver},['/lua/maui/layouthelpers.lua']={SetDimensions=function()end,AtLeftTopIn=function()end}}
    local rec=globals({UpdateReclaim=function(data)f.stock=f.stock+1;f.last=data end,SetPlayableArea=function()end,
        ToggleReclaim=function()f.native=f.native+1 end,ShowReclaim=function()f.native=f.native+1 end,OnCommandGraphShow=function()end},env)
    supplied['/lua/ui/game/reclaim.lua']=rec
    env.import=function(path)
        if supplied[path] then return supplied[path] end
        local _,_,file=string.find(path,'^/mods/ClaretReclaim/(.-%.lua)$');assert(file,path)
        local module=globals({},env);supplied[path]=module;chunk(file,module);return module
    end
    chunk('hook/lua/ui/game/reclaim.lua',rec)
    -- Cache the feed before CreateUI, as UserSync does in FAF.
    f.feed=rec.UpdateReclaim;f.area=rec.SetPlayableArea
    local timeline=globals({OnSimReplaced=function()f.stockReset=(f.stockReset or 0)+1;return 'native',nil,7 end},env)
    f.prev=timeline.OnSimReplaced;chunk('hook/lua/ui/game/replay_timeline.lua',timeline);f.timeline=timeline
    f.state=env.import('/mods/ClaretReclaim/modules/State.lua');f.rec=rec;f.env=env;f.command=command;f.paint=paint
    local scope={deferred={},objects={}}
    function scope:Own(obj)table.insert(self.objects,obj);return obj end
    function scope:Defer(fn)table.insert(self.deferred,fn) end
    function scope:Guard(fn)return function(a,b)if not self.closed then return fn(a,b) end end end
    function scope:Destroy()
        if self.closed then return end;self.closed=true
        for i=t.getn(self.deferred),1,-1 do self.deferred[i]() end
        for i=t.getn(self.objects),1,-1 do self.objects[i]:Destroy() end
    end
    f.scope=scope
    function f.start()
        f.state.Prepared()
        f.state.Start(scope,{claret_exact_command=1,bind=function()end})
    end
    function f.frame() if f.driver and f.driver.enabled then f.driver:OnFrame(.016) end end
    return f
end
local f=fixture(false)
local packet={[51]={mass=10,position={8,1,7}},['51']={mass=12,position={15,2,14}}}
f.feed(packet);check(f.stock==1 and f.last==packet,'original receives same packet before UI')
f.start();f.rec.ToggleReclaim();f.tick=100;f.frame()
local left,right=f.painted[f.world.viewLeft],f.painted[f.world.viewRight]
check(left and right and left.index==right.index and left.index.byId[51] and left.index.byId['51'],'two distinct typed IDs feed both views')
f.tick=100;local a,b,c=f.timeline.OnSimReplaced()
check(f.stockReset==1 and a=='native' and b==nil and c==7,'optional predecessor exactly once, returns preserved')
check(left.layer.dead and right.layer.dead and f.retired==2,'old split-screen layers disappear synchronously, before a frame or new packet')
f.feed({[52]={mass=23,position={54,13,51}}});f.frame();local nextLeft=f.painted[f.world.viewLeft]
check(nextLeft~=left and not nextLeft.layer.dead and nextLeft.index.byId[52] and not nextLeft.index.byId[51] and not nextLeft.index.byId['51'],'replacement at equal observed tick never inherits old IDs; pin survives')
check(nextLeft.index.partialReason=='replacement' and nextLeft.index.rewound,'replacement marked partial')
f.tick=157;f.frame();f.tick=13;f.feed({[53]={mass=30,position={51,4,50}}})
check(nextLeft.layer.dead,'fallback backwards tick also removes previous controls without waiting for paint')
f.frame();nextLeft=f.painted[f.world.viewLeft]
check(nextLeft.index.byId[53] and not nextLeft.index.byId[52] and nextLeft.index.partialReason=='rewind','rewind fallback accepts first new packet once')
local f2=fixture(true);check(f2.prev==f2.timeline.OnSimReplaced,'no optional timeline hook when competing display enabled')
f2.timeline.OnSimReplaced();check(f2.stockReset==1,'conflict passes through entirely')
local missing=globals({import=function()error('looked up optional dependency')end});chunk('hook/lua/ui/game/replay_timeline.lua',missing)
check(not rawget(missing,'OnSimReplaced'),'older engine: missing predecessor introduces no dependency or callback')
local before=f.frames;local late=f.driver.OnFrame;local d=f.driver
f.scope:Destroy();late(d,.1);check(f.frames==before and not f.state.Active(),'late retired driver frame is inert')
f.timeline.OnSimReplaced();check(f.stockReset==2 and not f.state.CanReceive(),'after teardown timeline delegates without restarting index collection')
local thrown=false
local fail=globals({OnSimReplaced=function()thrown=true;error('native replacement sentinel')end,
    WARN=function()end,import=function(p)
        if string.find(p,'Settings',1,true) then return {Eligible=function()return true end} end
        return {CanReceive=function()return true end,ResetEpoch=function()error('renderer fault')end}
    end});chunk('hook/lua/ui/game/replay_timeline.lua',fail)
local ok,why=pcall(fail.OnSimReplaced)
check(not ok and thrown and string.find(tostring(why),'native replacement sentinel',1,true),'Claret failure never suppresses native callback or changes its error')
print(string.format('PASS %d replay-epoch, typed feed and retirement contracts (synthetic controls; no FAF).',checkCount))
