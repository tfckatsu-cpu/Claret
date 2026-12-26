-- External differential against a deliberately simple flat dictionary. Uses no candidate-submitted expectations.
local root=os.getenv('CANDIDATE') or 'Experimental/ClaretReclaim/ClaretReclaim'
local E=setmetatable({}, {__index=_G}); E.math={};for k,v in pairs(math)do if k~='huge'then E.math[k]=v end end
E.table={};for k,v in pairs(table)do E.table[k]=v end;E.table.getn=function(t)return #t end;E.math.mod=function(a,b)return a%b end
local modfile=root..'/modules/Index.lua';local I=assert(loadfile(modfile,'t',E))()or E
local function vec(x,z,y)return {x,y or 0,z}end
local function rect(x0,z0,x1,z1)return {vec(x0,z0),vec(x1,z0),vec(x1,z1),vec(x0,z1)}end
local function view(cx,cz,rx,rz,a)
 local corners={};for i,v in ipairs{{-rx,-rz},{rx,-rz},{rx,rz},{-rx,rz}}do
  corners[i]=vec(cx+math.cos(a)*v[1]-math.sin(a)*v[2],cz+math.sin(a)*v[1]+math.cos(a)*v[2])
 end;return corners
end
local function contains(v,p)
 local side,zero=nil,false
 for i=1,4 do local a,b=v[i],v[(i%4)+1]
  local s=(b[1]-a[1])*(p[3]-a[3])-(b[3]-a[3])*(p[1]-a[1])
  if s==0 then zero=true else local d=s>0;if side~=nil and side~=d then return false end;side=d end
 end; return true
end
local function expect(data,poly,area,min)
 local t,m,n={},0,0
 for id,r in pairs(data)do local x,z=r.position[1],r.position[3]
  if (not area or x>area[1] and x<area[3] and z>area[2] and z<area[4]) and contains(poly,r.position) then
   m=m+r.mass;n=n+1;if r.mass>=min then t[#t+1]={id=id,mass=r.mass,position=r.position} end
  end
 end
 table.sort(t,function(a,b)return a.mass>b.mass or a.mass==b.mass and a.id<b.id end)
 return n,m,t
end
local checks=0;local function assertc(b,m) checks=checks+1;assert(b,m)end
local function query(db,data,poly,area,min,limit)
 local expN,expM,items=expect(data,poly,area,min);local corners=I.Footprint(table.unpack(poly))
 local stats={};local t=os.clock();local actual=I.Query(db,corners,min,limit,stats);local time=(os.clock()-t)*1000
 assertc(actual.count==expN,('N=%s expected %s'):format(tostring(actual.count),tostring(expN)))
 assertc(math.abs(actual.mass-expM)<1e-5,('Mass=%g expected %g'):format(actual.mass,expM))
 assertc(#actual.items==math.min(limit,#items),('drawn=%d expected %d; N=%d'):format(#actual.items,math.min(limit,#items),expN))
 for i,r in ipairs(actual.items)do local x=items[i];assertc(r.id==x.id and r.mass==x.mass,('ID/mass mismatch at %d: %s vs %s'):format(i,tostring(r.id),tostring(x.id)))
  for k=1,3 do assertc(r.position[k]==x.position[k],('Position changed for %s axis %d'):format(r.id,k))end
 end
 return actual,stats,time
end
local function piece(kind,n)
 local t={};local side=math.ceil(math.sqrt(n)); local sideLen=kind=='dense' and 18 or 2048;local base=kind=='dense' and 805 or 0
 for i=1,n do local xi=(i-1)%side;local zi=math.floor((i-1)/side)
 t[i*3+1000]={mass=10.25+(i*137)%500,position={base+(xi+.5)*sideLen/side,i%19,base+(zi+.5)*sideLen/side}}end
 return t
end
local function statstr(s)local v={};for k,x in pairs(s)do v[#v+1]=k..'='..tostring(x)end;table.sort(v); return table.concat(v,';')end
for _,kind in ipairs{'sparse','dense'}do for _,n in ipairs{100,1000,10000,50000}do
 local data=piece(kind,n);local db=I.New();I.Apply(db,data); local area=nil
 local function q(tag,p,min,cap)local v,s,ms=query(db,data,p,area,min or 0,cap or 256);print(('%s,%d,%s,%d,%.3f,%d,%s,%.3fms'):format(kind,n,tag,v.count,v.mass,#v.items,statstr(s),ms))end
 local full=rect(-1,-1,2049,2049);local pct=rect(800.024,800.127,1004.824,1004.927); local pan=rect(816.209,805.733,1021.009,1010.533)
 q('full',full);q('pct1',pct);q('pan',pan)
 local id=1003;local newer={mass=77,position={905.333,3,911.777}};I.Apply(db,{[id]=newer});data[id]=newer;q('single_delta',pan)
 local rot=view(905,902,172,78,0.72);q('tiltGround',rot,100,11)
 area={785,840,1000,1000};I.SetArea(db,area);q('shrink',rot,70,37)
 area={0,0,2048,2048};I.SetArea(db,area);q('expand',full,100,70)
 local changes={};for i=1,math.min(100,n)do id=i*3+1000;if i%2==0 then data[id]=nil;changes[id]=false else newer={mass=70,position={905+i*0.1,43,921+i*0.1}};changes[id]=newer;data[id]=newer end end
 I.Apply(db,changes);q('move_and_remove',pct,10,70)
 local equal={};for i=1,math.min(100,n)do id=i*3+1000;newer={mass=330,position={812+i/100,100-i/2,814+i/100}};equal[id]=newer;data[id]=newer end
 I.Apply(db,equal);q('reused_and_equal',pct,330,16)
end end
-- Tiny exactness & strict stage area. Two points in one possible display bin, height+mass independent.
local a={[1001]={mass=13,position={99,7,103}},[1002]={mass=87,position={101,21,106}}}
local db=I.New();I.Apply(db,a)
local full=rect(-5,-5,300,300);query(db,a,full,nil,10,2);query(db,a,full,nil,86,1)
local area={98,103,109,108};I.SetArea(db,area);query(db,a,full,area,0,256)
print('Independent differential checks: '..checks)
