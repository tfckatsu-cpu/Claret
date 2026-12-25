local make=dofile('tests/core-fixture.lua')
local root=assert(arg[1])
local function n(t)local count=0; for _,_ in pairs(t) do count=count+1 end;return count end
local function visible(c)
 while c do if c.dead or c:IsHidden() then return false end;c=c.parent end
 return true
end
local function click(f,text)
 for _,c in ipairs(f.controls) do
  if visible(c) and c.text==text and c.parent and c.parent.HandleEvent then
   local b=c.parent;local x,y=b.Left()+b.Width()/2,b.Top()+b.Height()/2
   b:HandleEvent({Type='ButtonPress',KeyCode='LBUTTON',RawKeyCode=0,Modifiers={Left=true},MouseX=x,MouseY=y})
   if not b.dead and b.HandleEvent then b:HandleEvent({Type='ButtonRelease',KeyCode='LBUTTON',RawKeyCode=0,Modifiers={},MouseX=x,MouseY=y}) end
   return
  end
 end
 error('missing interactive visible label '..text)
end
local function change(f,text,key,expected)
 local before=f.flushes;click(f,text)
 assert(f.options[key]:Get()==expected,key..' value not applied')
 assert(f.store.own[key]==expected,key..' value not saved')
 assert(f.flushes==before+1,key..' wrong save count')
 assert(f.saves[#f.saves]==key,key..' unexpected preference write')
end
local function strokes(f)
 local out={}
 for _,c in ipairs(f.controls) do
  if c.texture and c.texture:find('/line-',1,true) and visible(c) then
   assert(c.passthrough,'stroke captures input');table.insert(out,c)
  end
 end
 return out
end
local function labels(f)
 local out={};for _,c in ipairs(f.controls) do if c.text and visible(c) then out[c.text]=true end end;return out
end
local function render(f)
 f.frame(15);local lines=strokes(f);assert(#lines>0,'no visible pooled strokes');assert(#f.lines==0,'native DrawLine called');return lines
end
local function getCenter(lines)
 local bydepth={};for _,c in ipairs(lines) do local d=c.Depth();bydepth[d]=bydepth[d] or {};table.insert(bydepth[d],c)end
 local levels={};for d in pairs(bydepth) do levels[#levels+1]=d end;table.sort(levels)
 assert(#levels>=2,'separate underlay/centerline depths expected')
 return bydepth[levels[2]][1],#levels>2 and bydepth[levels[3]][1]
end
local function run(missingAPI,missingShape,scale)
 local f=make({coreRoot=root},{own={},old={},foreign={sentinel=77}})
 f.scale=scale;f.root.Width:Set(1920*scale);f.root.Height:Set(1080*scale)
 if missingAPI then f.globals.UI_DrawLine=nil end
 if missingShape then f.world.viewLeft.Shapes=nil;f.world.viewLeft.AddShape=nil end
 -- Horizontal true route makes width differences directly observable in device pixels.
 f.factory.pos={30,0,100};f.factory.queue={{type='Move',ID=100,position={100,0,100}},{type='Move',ID=101,position={250,0,100}}}
 f.create(false);assert(f.flushes==0);assert(f.f10);f.f10();click(f,'Rally routes')
 assert(f.options.enabled:Get()==false and f.options.width:Get()==2 and f.options.numbers:Get()==false and f.options.flow:Get()==true and n(f.beats)==0)
 change(f,'Always show rally routes','enabled',true)
 local center,glint=getCenter(render(f));local width=center.Height();assert(math.abs(center.alpha-.7)<.001 and glint,'default opacity / flow not effective')
 local old=glint.Left();f.now=.75;center,glint=getCenter(render(f));assert(glint and glint.Left()~=old,'flow did not move')
 change(f,'Flow highlight','flow',false);assert(#render(f)==4,'flow disabled did not hide extra strokes')
 change(f,'45%','opacity',45);center=getCenter(render(f));assert(math.abs(center.alpha-.45)<.001,'45% opacity not applied')
 change(f,'100%','opacity',100);center=getCenter(render(f));assert(math.abs(center.alpha-1)<.001,'100% not applied')
 change(f,'1×','width',1);center=getCenter(render(f));assert(center.Height()<width,'small width not smaller')
 change(f,'2.25×','width',3);center=getCenter(render(f));assert(center.Height()>width,'large width not larger')
 change(f,'1.5×','width',2);center=getCenter(render(f));assert(center.Height()==width,'middle width not restored')
 change(f,'Number waypoints','numbers',true);render(f);local got=labels(f);assert(got['1'] and got['2'],'numbers hidden')
 change(f,'Number waypoints','numbers',false);render(f);got=labels(f);assert(not got['1'] and not got['2'],'numbers left stale')
 local graph=f.globals.import('/lua/ui/game/commandgraph.lua');graph.OnCommandGraphShow(true);f.frame(2);assert(#strokes(f)==0,'native graph not prioritized')
 graph.OnCommandGraphShow(false);render(f)
 change(f,'Always show rally routes','enabled',false);f.frame(15);assert(#strokes(f)==0 and n(f.beats)==0 and n(f.sync)==0,'disabled fallback leaked')
 assert(f.store.foreign.sentinel==77 and #f.lines==0)
 f.root:Destroy();assert(n(f.beats)==0 and n(f.options.enabled.OnChanged.callbacks)==0)
 print('PASS fallback menu/core '..root..' missingAPI='..tostring(missingAPI)..' missingShape='..tostring(missingShape)..' scale='..tostring(scale))
end
for _,scale in ipairs({1,1.25}) do run(true,false,scale);run(false,true,scale);run(true,true,scale) end
