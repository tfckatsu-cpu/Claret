local E=setmetatable({},{__index=_G});E.table={getn=function(t)return #t end};setmetatable(E.table,{__index=table})
E.math={mod=function(x,y)return x%y end};setmetatable(E.math,{__index=math})
local I=assert(loadfile('Experimental/ClaretReclaim/ClaretReclaim/modules/Index.lua','t',E))()or E
local seed=851;local function rnd()seed=(seed*48271)%2147483647;return seed/2147483647 end
for _,N in ipairs{100,1000,10000,50000}do
 local points={};for i=1,N do points[1000+i]={mass=100+rnd()*900,position={832+rnd()*9,10,834+rnd()*18}}end
 points[1000+N]={mass=10.5,position={854,11,842}}
 local s=I.New();I.Apply(s,points)
 local q=I.Footprint({850,0,800},{871,0,800},{871,0,890},{850,0,890})
 local m={};local t=os.clock();local g=I.Query(s,q,10,256,m);local dt=(os.clock()-t)*1000
 assert(m.frontierPops<=1, 'expanded unseen frontier')
 assert(g.count==1 and g.mass==10.5 and g.items[1].id==1000+N)
 print(('N=%d items=%d boundary=%d pops=%d t=%.2fms'):format(N,g.count,m.boundaryTests,m.frontierPops,dt))
end
