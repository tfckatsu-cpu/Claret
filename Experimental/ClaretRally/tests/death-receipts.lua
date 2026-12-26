-- Actual Lua5.0.3 portable, deliberately no Lua5.1+ syntax.
dofile('ClaretRally/modules/Geometry.lua')
Vector=function(x,y,z) return {x,y,z} end
local function geometry(record)
    record.geometry=Build(record.origin,record.queue)
    return record
end
dofile(arg[1] or 'ClaretRally/modules/DeathReceipts.lua')
local len=table.getn
local count=0
local function create(id)
    id=id or '7'
    local f={safe=true,map={},calls=0,lease={}}
    local unit={id=id,army=1,dead=false,destroyed=false}
    f.unit=unit;f.map[id]=unit
    function unit:GetEntityId() return self.id end
    function unit:GetArmy() return self.army end
    function unit:IsDead() f.calls=f.calls+1;return self.dead end
    IsDestroyed=function(u) return u.destroyed end
    GetUnitById=function(k) return f.map[k] end
    local record={id=id,unit=unit,origin={10,0,20},queue={{position={30,1,40}},{position={50,2,70}}},geometry={}}
    geometry(record)
    local l={army=1,epoch=4,records={[id]=record}}
    f.record,f.ledger=record,l;f.state=New(f.lease)
    f.check=function() return f.safe end
    function f:commit(v) return Commit(self.state,self.ledger,self.lease,self.check,v or {[self.record]=self.record.geometry}) end
    function f:capture() return Capture(self.state,self.ledger,self.lease,self.check,self.record) end
    function f:advance(delta,remaining) return Advance(self.state,self.ledger,self.lease,self.check,delta or .016,remaining or 384) end
    return f
end
local function run(name,fn)
    local ok,err=pcall(fn)
    if not ok then error(name..': '..tostring(err)) end
    count=count+1;print('PASS '..name)
end
local function red(name,setup)
    run(name,function() local f=create();f:commit();f.unit.dead=true;setup(f);assert(not f:capture() and len(f.state.effects)==0) end)
end
run('exact own same handle only, snapshot primitive, once and expiry',function()
    local f=create();assert(f:commit());f.unit.dead=true
    assert(f:capture() and not f:capture());assert(f.calls==1)
    local e=f.state.effects[1];assert(e.id=='7' and len(e.points)==3 and e.unit==nil and e.record==nil and e.geometry==nil)
    f.record.origin[1]=999;f.record.queue[1].position[1]=999
    assert(e.points[1][1]==10 and e.points[2][1]==30)
    f.ledger.records[f.record.id]=nil
    assert(len(f:advance(.1))==1 and len(f:advance(.22))==0)
end)
run('numeric opaque ID positive, no coercion',function()local f=create(7);f:commit();f.unit.dead=true;assert(f:capture() and f.state.effects[1].id==7) end)
run('release signal with alive same owner cannot animate',function()local f=create();f:commit();assert(not f:capture());f.ledger.records[f.record.id]=nil;assert(len(f:advance())==0) end)
red('destroyed wrapper IsDead true',function(f) f.unit.destroyed=true end)
red('unknown destroyed getter value',function(f) f.unit.destroyed=nil end)
red('missing raw lookup',function(f) f.map[f.record.id]=nil end)
red('recycled raw lookup',function(f) f.map[f.record.id]={id=f.record.id,army=1} end)
red('foreign owner',function(f) f.unit.army=2 end)
red('raw ID differs despite lookup',function(f) f.unit.id='8' end)
red('raw ID type differs',function(f) f.unit.id=7 end)
red('ambiguous death result',function(f) f.unit.dead=1 end)
red('IsDead getter throws',function(f) function f.unit:IsDead() error('fault') end end)
red('ownership getter throws',function(f) function f.unit:GetArmy() error('fault') end end)
red('focus/hud/graph lease fails',function(f) f.safe=false end)
red('focus epoch changed',function(f) f.ledger.epoch=f.ledger.epoch+1 end)
red('stale view lease',function(f) f.lease={} end)
red('record replaced',function(f) f.ledger.records[f.record.id]={id=f.record.id} end)
red('queue changed geometry since actual render',function(f) f.record.geometry={} end)
red('empty route before render receipt',function(f) f.record.queue={};f.record.geometry=nil end)
red('prior visibility absent',function(f) f:commit({}) end)
red('view retired',function(f) Retire(f.state) end)
red('reentrant death invalidates lookup',function(f) function f.unit:IsDead() f.map[self.id]=nil;return true end end)
red('reentrant death invalidates underlying handle',function(f) function f.unit:IsDead() self.destroyed=true;return true end end)
red('reentrant death changes raw owner',function(f) function f.unit:IsDead() self.army=2;return true end end)
red('reentrant death changes focus epoch',function(f) function f.unit:IsDead() f.ledger.epoch=f.ledger.epoch+1;return true end end)
red('reentrant death invalidates view',function(f) function f.unit:IsDead() f.safe=false;return true end end)
red('reentrant death replaces view receipt',function(f) function f.unit:IsDead() f:commit({});return true end end)
run('stale foreign lease cannot retire current effect',function()local f=create();f:commit();f.unit.dead=true;assert(f:capture());f.ledger.records[f.record.id]=nil;assert(not Commit(f.state,f.ledger,{},f.check,{}));assert(len(Advance(f.state,f.ledger,{},f.check,.1,384))==0);assert(not f.state.closed and len(f:advance(.1))==1)end)
run('same-ID new record cancels effect',function()local f=create();f:commit();f.unit.dead=true;assert(f:capture());f.ledger.records[f.record.id]={id=f.record.id};assert(len(f:advance())==0)end)
run('combined live marker cap drops whole effect',function()local f=create();f:commit();f.unit.dead=true;assert(f:capture());f.ledger.records[f.record.id]=nil;assert(len(f:advance(.01,2))==0)end)
run('disabled or graph after death discards effect immediately',function()local f=create();f:commit();f.unit.dead=true;assert(f:capture());f.ledger.records[f.record.id]=nil;f.safe=false;assert(len(f:advance())==0 and f.state.closed)end)
run('invalid frame delta does not leave indefinite effect',function()local f=create();f:commit();f.unit.dead=true;assert(f:capture());f.ledger.records[f.record.id]=nil;assert(len(f:advance(0))==0)end)
run('simultaneous bounded effects; no partial route',function()
 local f=create();local visible={}
 for i=1,8 do
  local r={id='r'..i,unit={id='r'..i,army=1,dead=true,destroyed=false},origin={1,0,1},queue={},geometry={}}
  function r.unit:GetEntityId() return self.id end;function r.unit:GetArmy() return self.army end;function r.unit:IsDead() return self.dead end
  for j=1,24 do r.queue[j]={position={j,0,2}} end
  geometry(r);f.map[r.id]=r.unit;f.ledger.records[r.id]=r;visible[r]=r.geometry
 end
 f:commit(visible);local effects=0
 for r in pairs(visible) do if Capture(f.state,f.ledger,f.lease,f.check,r) then effects=effects+1 end;f.ledger.records[r.id]=nil end
 assert(effects==3 and len(f:advance(.01))==3)
end)
run('effect-count cap independent of marker cap',function()
 local f=create();local visible={}
 for i=1,8 do
  local r={id='tiny'..i,unit={id='tiny'..i,army=1,dead=true,destroyed=false},origin={1,0,1},queue={{position={2,0,2}}},geometry={}}
  function r.unit:GetEntityId() return self.id end;function r.unit:GetArmy() return self.army end;function r.unit:IsDead() return self.dead end
  geometry(r);f.map[r.id]=r.unit;f.ledger.records[r.id]=r;visible[r]=r.geometry
 end
 f:commit(visible);local effects=0
 for r in pairs(visible) do if Capture(f.state,f.ledger,f.lease,f.check,r) then effects=effects+1 end;f.ledger.records[r.id]=nil end
 assert(effects==4 and len(f:advance(.01))==4)
end)
run('exact patrol loop edge receipt, no extra anchor',function()
 local f=create();f.record.queue={{kind='Move',position={30,1,40}},{kind='Patrol',position={60,1,65}},
   {kind='Patrol',position={50,2,70}},{kind='Patrol',position={70,2,90}}}
 geometry(f.record);f:commit();f.unit.dead=true;assert(f:capture())
 local e=f.state.effects[1];assert(len(e.points)==5 and len(e.edges)==5)
 assert(e.edges[5].fromIndex==5 and e.edges[5].toIndex==3)
 f.record.geometry.links[5].toIndex=2;f.record.queue[2].position[1]=999
 assert(e.edges[5].toIndex==3 and e.points[3][1]==60)
 f.ledger.records[f.record.id]=nil;assert(len(f:advance(.01,5))==1)
end)
print('PASS total '..count..' source-shaped receipt cases')
