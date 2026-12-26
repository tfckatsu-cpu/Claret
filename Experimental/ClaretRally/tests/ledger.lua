-- Real production queue reader + geometry using a synthetic native handle.
-- Run from Experimental/ClaretRally, PUC 5.0.3 or modern Lua host.
table.getn=table.getn or function(t) local i=0;while t[i+1]~=nil do i=i+1 end;return i end
local function module(path,env)
    local f
    if setfenv then f=assert(loadfile(path));setfenv(f,env)
    else f=assert(loadfile(path,'t',env)) end
    f()
    return env
end
local all={}
local calls=0
local env=setmetatable({
    IsDestroyed=function(u)return u.destroyed==true end,
    GetUnitById=function(id)return all[id] end,
    Vector=function(x,y,z)return {x,y,z} end,
},{__index=_G})
local ledger=module('ClaretRally/modules/Ledger.lua',env)
local geom=module('ClaretRally/modules/Geometry.lua',setmetatable({Vector=env.Vector},{__index=_G}))
local function unit(id,army)
    local a={id=id,army=army,queue={},factory=true,structure=true,complete=1}
    function a:GetEntityId()return self.id end
    function a:GetArmy()return self.army end
    function a:IsDead()return self.dead==true end
    function a:IsInCategory(c)return (c=='FACTORY' and self.factory) or (c=='STRUCTURE' and self.structure) end
    function a:GetFractionComplete()return self.complete end
    function a:GetInterpolatedPosition()return self.origin or {0,2,0} end
    function a:GetCommandQueue()calls=calls+1;if self.fault then error('queue unavailable') end
        if self.onRead then self.onRead() end
        return self.queue
    end
    all[id]=a;return a
end
local function command(id,x,y,z,kind)return {ID=id,type=kind or 'Move',position={x,y,z}}end
local checks=0
local function check(ok,msg) checks=checks+1;assert(ok,msg) end
local a=unit('007',1)
a.queue={command(9,8,2,4),command(12,30,3,7,'Patrol')}
local o=ledger.New(1)
ledger.Observe(o,a);ledger.Sample(o)
local rec=o.routes[1]
check(rec and rec.id=='007' and rec.unit==a and table.getn(rec.queue)==2,'own ordered native queue')
check(rec.queue[1].id==9 and rec.queue[2].id==12 and rec.queue[2].kind=='Patrol','command IDs and type')
local native=a.queue[2].position
native[1]=31
check(rec.queue[2].position[1]==30,'mutable native Vector is copied by value')
-- No selection dependency: edit an already known, unselected busy factory.
ledger.Sample(o)
check(o.routes[1]==rec and rec.queue[2].position[1]==31 and table.getn(rec.queue)==2,'drag updates existing ID, no phantom append')
native[1]=30;ledger.Sample(o)
check(rec.queue[2].position[1]==30 and table.getn(rec.queue)==2,'canceled move restores only actual native queue')
a.queue={a.queue[2],a.queue[1]};ledger.Sample(o)
check(rec.queue[1].id==12 and rec.queue[2].id==9,'native reorder order')
local g=geom.Build(rec.origin,rec.queue)
check(table.getn(g.links)==3 and g.links[3].fromIndex==3 and g.links[3].toIndex==2 and g.markers[3].kind=='terminal' and g.markers[3].index==2,'geometry terminal at actual last anchor')
check(g.markers[3].point[1]==8 and g.markers[3].point[2]==2,'terminal keeps exact coordinate')
local shadow=unit('007',2);all['007']=a
ledger.Observe(o,shadow);ledger.Sample(o)
check(o.routes[1]==rec,'stale foreign observation cannot evict actual live owner')
local rawNumber=unit(7,1);rawNumber.queue={command(6,0,0,11)}
ledger.Observe(o,rawNumber);ledger.Sample(o)
check(table.getn(o.routes)==2 and o.records[7]~=o.records['007'],'opaque raw IDs do not merge')
a.complete=.5;ledger.Sample(o)
check(o.records['007']==rec,'unfinished known structure factory permitted only actual reported queue')
a.fault=true;ledger.Sample(o)
check(table.getn(o.routes)==1 and o.unknown==1 and not rec.queue,'failed queue suppresses old route')
a.fault=false
a.queue={}
ledger.Sample(o);check(table.getn(o.routes)==1 and o.unknown==0,'empty confirmed queue removes route')
a.queue={[1]=command(1,1,1,1),[3]=command(3,3,3,3)}
ledger.Sample(o);check(o.unknown==1 and not rec.queue,'sparse native queue cannot invent missing segment')
for _,q in ipairs({{type='BuildFactory',position={1,2,3}},{type='Move',position={x=2,z=3}},
    {type='Move',position={0/0,2,3}},{type='Move',position={1e20,2,3}}}) do
    a.queue={q};ledger.Sample(o)
    check(o.unknown==1 and not rec.queue,'invalid native command/position no stale or guessed segment')
end
a.queue={}
for i=1,65 do a.queue[i]=command(i,i,0,i) end
ledger.Sample(o);check(o.limited==1 and not rec.queue,'over-limit chain is not truncated and mislabeled terminal')
a.queue={command(1,8,2,9)}
a.onRead=function()ledger.Reset(o)end
ledger.Sample(o);check(not o.routes[1] and o.count==0,'synchronous focus reset during native read does not publish pre-reset route')
a.onRead=nil;ledger.Observe(o,a);ledger.Sample(o)
check(o.routes[1] and o.routes[1].unit==a,'fresh observation restores route after reset')
all['007']=shadow;ledger.Sample(o)
check(o.count==0 and not o.routes[1],'reused raw ID retires original')
local x=unit('new',1);x.queue={command(4,4,0,5)}
ledger.Enqueue(o,'new');ledger.Release(o,'new');ledger.Discover(o,128)
check(o.count==0,'release tombstones pending delivered ID')
ledger.Enqueue(o,'new');ledger.Discover(o,128);ledger.Sample(o)
check(o.routes[1] and o.routes[1].unit==x,'new genuine receipt discovers exact own unit')
x.army=2;ledger.Sample(o);check(o.count==0 and not o.routes[1],'transfer removes old own route')
print('PASS Rally ledger + actual geometry: '..checks..' assertions')
-- Highlight moves only along ordered world segments; phase crosses a real
-- corner in two bounded strokes rather than a diagonal synthetic connector.
math.mod=math.mod or math.fmod
local route=geom.Build({0,0,0},{{kind='Move',position={10,0,0}},{kind='Move',position={10,0,10}}})
local period=20/65+.52
local flow=geom.Flow(route,period*11/(20+4.8),7)
assert(flow[1] and flow[2] and flow[1].strength>.5 and flow[2].strength>=.4)
assert(math.abs(flow[1].a[3])<1e-8 and math.abs(flow[1].b[1]-10)<1e-8 and
    math.abs(flow[2].a[1]-10)<1e-8 and math.abs(flow[2].b[1]-10)<1e-8 and math.abs(flow[2].b[3]-1)<1e-8)
assert(route.links[1].a[1]==0 and route.links[1].b[1]==10 and route.markers[3].point[3]==10)
assert(not next(geom.Flow(route,0,7)))
local exit=geom.Flow(route,period*24.6/(20+4.8),7)
assert(exit[2] and exit[2].strength<.25,'highlight exits with a short fading stroke')
print('PASS Rally flow: ordered corner, exact stable anchors and entry/exit fade')

-- Native command graph retains only the first looping anchor. UI rows do
-- not expose Attack's target type, so an earlier Attack cannot establish
-- an unambiguous Patrol return. Every other edge uses both exact indexes.
local function path(kinds,coords)
    local queue={}
    for i,k in ipairs(kinds) do queue[i]={kind=k,position=coords and coords[i] or {i*10,0,i*3}} end
    return geom.Build({0,0,0},queue)
end
local cases={
    {{'Move','Patrol','Patrol','Patrol'},4,2},
    {{'Patrol','Move','Patrol'},3,1},
    {{'Patrol','Move'},2,1},
    {{'Move','Patrol'},2},
    {{'Patrol'},1},
    {{'Move','Move'},2},
    {{'Attack','Patrol','Patrol'},3},
    {{'AggressiveMove','Patrol','Patrol'},3,2},
    {{'Patrol','Attack','Patrol'},3,1},
}
for _,case in ipairs(cases) do
    local kinds,n,first=case[1],case[2],case[3]
    local g=path(kinds)
    assert(table.getn(g.markers)==n+1)
    assert(table.getn(g.links)==n+(first and 1 or 0))
    for i=1,n do assert(g.links[i].fromIndex==i and g.links[i].toIndex==i+1 and g.links[i].kind==kinds[i]) end
    if first then
        local close=g.links[n+1]
        assert(close.fromIndex==n+1 and close.toIndex==first+1 and close.kind=='Patrol')
        assert(close.a[1]==n*10 and close.b[1]==first*10)
        assert(close.start==g.links[n].finish and close.finish==g.total)
    end
end
local equal=path({'Patrol','Move','Patrol'},{{10,0,10},{20,0,20},{10,0,10}})
assert(table.getn(equal.links)==3,'identical endpoints do not create a zero length return')
local zero=path({'Patrol','Patrol','Patrol'},{{0,0,0},{30,0,0},{30,0,0}})
assert(table.getn(zero.links)==2 and zero.links[1].fromIndex==2 and zero.links[2].fromIndex==4 and zero.links[2].toIndex==2)
local triangle=path({'Move','Patrol','Patrol','Patrol'},{{10,0,0},{10,0,10},{30,0,10},{30,0,40}})
local close=triangle.links[table.getn(triangle.links)]
local seenApproach,seenClose,seenWrap=0,0,0
for i=0,1000 do
    local flow=geom.Flow(triangle,i*.005,7)
    for slot,p in pairs(flow) do
        if slot<=2 then
            assert(p.leg.finish<=triangle.loopStart)
            seenApproach=seenApproach+1
        else
            assert(p.leg.start>=triangle.loopStart,'loop glow must not revisit ingress')
            if p.leg==close then
                assert(p.a[1]>p.b[1] and p.a[3]>p.b[3],'white flow follows actual return direction')
                seenClose=seenClose+1
            end
        end
    end
    if flow[3] and flow[4] and flow[3].leg==close and flow[4].leg.start==triangle.loopStart then seenWrap=seenWrap+1 end
end
assert(seenApproach>100 and seenClose>100 and seenWrap>0)
print('PASS Patrol anchor, 9 route types, duplicate anchors, fast independent ingress and continuously wrapped return flow')
