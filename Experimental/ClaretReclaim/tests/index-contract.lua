-- Additional regressions for the exact-index experiment. No engine, network or dependencies.
-- Run from repo root: texlua Experimental/ClaretReclaim/tests/index-contract.lua
-- CANDIDATE may select another standalone ClaretReclaim folder.
local root=os.getenv('CANDIDATE') or 'Experimental/ClaretReclaim/ClaretReclaim'
local E=setmetatable({},{__index=_G})
local getnSlots=0
E.table=setmetatable({getn=function(t)
    -- Cost model for direct-write dense lists if 5.0's untracked slow branch is taken.
    local n=t.n or #t
    if not t.n then getnSlots=getnSlots+n+1 end
    return n
end},{__index=table})
E.math=setmetatable({mod=math.fmod},{__index=math})
local I=assert(loadfile(root..'/modules/Index.lua','t',E))() or E
local nchecks=0
local function eq(a,b,label)
    nchecks=nchecks+1
    assert(a==b,(label or 'value')..': '..tostring(a)..' / '..tostring(b))
end
local function row(m,x,z,y)return {mass=m,position={x,y or 0,z}}end
local function rect(x0,z0,x1,z1)
    return I.Footprint({x0,0,z0},{x1,0,z0},{x1,0,z1},{x0,0,z1})
end
local q=rect(-20,-20,100,100)
local s=I.New()
local ids={1,2,'01','1','10','2','a','wreck-A'}
local pack={};for i,id in ipairs(ids) do pack[id]=row(12.5,10,10,i) end
I.Apply(s,pack)
local a=I.Query(s,q,0,20)
eq(a.count,#ids,'same position is not same identity')
eq(a.mass,100)
for i,id in ipairs(ids) do
    eq(a.items[i].id,id,'raw ID rank')
    eq(a.items[i].position[2],i,'independent height')
end
I.Apply(s,{[1]=false,['1']=row(4.25,10,10,17),[77]={mass=16,position=true},[88]={mass=16,position=17}})
a=I.Query(s,q,1000,0)
eq(a.count,7,'uncapped, before minimum');eq(a.mass,79.25)
a=I.Query(s,q,0,10)
eq(a.items[7].id,'1','deleting 1 did not delete "1"');eq(a.items[7].position[2],17)
I.Apply(s,{['wreck-A']=false});I.Apply(s,{['wreck-A']=row(201.25,16,30,82)})
a=I.Query(s,q,0,1);eq(a.items[1].id,'wreck-A');eq(a.items[1].position[1],16);eq(a.items[1].position[3],30)
I.SetArea(s,{0,0,15,12});I.SetArea(s,{0,0,12});eq(I.Query(s,q,0,20).count,6,'invalid area does not poison last valid area')
I.SetArea(s,false)

-- These four *single-precision-representable* world-space corners are not decorative epsilons.
-- An expanded edge constant previously put B outside its own closed polygon.
local p0,p1={1326.728515625,0,1283.5699462890625},{29.090932846069336,0,1923.9442138671875}
local p2,p3={p1[1],0,p1[3]-256},{p0[1],0,p0[3]-256}
local poly={p0,p1,p2,p3};local edges=I.New()
for i,p in ipairs(poly) do I.Apply(edges,{[i]=row(13,p[1],p[3])})end
for _,order in ipairs{{p0,p1,p2,p3},{p3,p2,p1,p0}} do
    local foot=I.Footprint(table.unpack(order));local g=I.Query(edges,foot,1,1)
    eq(g.count,4,'actual corner belongs to closed footprint');eq(g.mass,52);eq(g.items[1].id,1)
end
eq(I.Footprint(7,p1,p2,p3),nil,'malformed corner is unknown')

-- A removed extremum may initially leave a conservative leaf envelope. One
-- already-needed scan fixes it; do not keep revisiting an empty sliver forever.
s=I.New();pack={}
for i=1,8192 do pack[i]=row(10,832.125+(i%7)/64,834.125+(i%5)/64,i%17) end
I.Apply(s,pack)
I.Apply(s,{['outside']=row(11,835.75,834.125)});I.Apply(s,{['outside']=false})
q=rect(835.6875,833,835.875,835)
local first,again={},{}
eq(I.Query(s,q,0,3,first).count,0);eq(first.boundaryTests,8192);eq(first.repairedLeaves,1)
eq(I.Query(s,q,0,3,again).count,0);eq(again.boundaryTests,0);eq(again.repairedLeaves,0)

-- Many fully visible leaf roots; some winners have descendants heavier than
-- many other roots. Keep complete totals but don't admit more than k roots.
s=I.New();pack={};local all={};local total=0
for i=1,2048 do
    for j=1,3 do
        local id=i*10+j
        local m=10+(i*19+j*17)%47
        if i%277==0 then m=500+(4-j) end
        local r=row(m,i*32+j,2*j,j*7);pack[id]=r;all[#all+1]={id=id,mass=m};total=total+m
    end
end
I.Apply(s,pack);q=rect(0,0,2049*32,32)
table.sort(all,function(x,y)return x.mass>y.mass or x.mass==y.mass and x.id<y.id end)
for _,limit in ipairs{0,1,3,7,32,256} do
    local met={};local g=I.Query(s,q,10,limit,met)
    eq(g.count,#all);eq(g.mass,total);eq(#g.items,limit)
    eq(met.seedRetained,limit);if limit>0 then eq(met.seedCandidates,2048) end
    for i=1,limit do
        eq(g.items[i].id,all[i].id,'winner or descendant');eq(g.items[i].mass,all[i].mass)
    end
end
eq(getnSlots<8192*4,true,'untracked dense-list getn work is not quadratic')
print(('PASS: %d independent typed-ID/geometry/heap/repair contract checks.'):format(nchecks))

