local make=dofile('tests/core-fixture.lua')
local root=assert(arg[1])
local function n(t)local count=0; for _,_ in pairs(t) do count=count+1 end;return count end
local function run(store)
 local f=make({coreRoot=root},store or {own={},old={},foreign={sentinel=77}})
 f.create(false);assert(f.f10,'Core F10 menu not registered'); f.f10();return f
end
local function visible(c)
 while c do
  if c.dead or c:IsHidden() then return false end;c=c.parent
 end
 return true
end
local function find(f,text)
 for _,c in ipairs(f.controls) do
  if visible(c) and c.text==text and c.parent and c.parent.HandleEvent then return c.parent end
 end
end
local function labels(f)
 local out={}
 for _,c in ipairs(f.controls) do if c.text and visible(c) then out[c.text]=true end end
 return out
end
local function dump(f)
 local out={} for label in pairs(labels(f)) do out[#out+1]=label end
 print('visible: '..table.concat(out,' | '));print('warnings: '..table.concat(f.logs,' | '))
end
local function click(f,text)
 local b=find(f,text)
 if not b then dump(f);error('missing interactive visible label '..text) end
 local x,y=b.Left()+b.Width()/2,b.Top()+b.Height()/2
 b:HandleEvent({Type='ButtonPress',KeyCode='LBUTTON',RawKeyCode=0,Modifiers={Left=true},MouseX=x,MouseY=y})
 if not b.dead and b.HandleEvent then b:HandleEvent({Type='ButtonRelease',KeyCode='LBUTTON',RawKeyCode=0,Modifiers={},MouseX=x,MouseY=y}) end
end
local function change(f,text,key,expected)
 local before=f.flushes;click(f,text)
 assert(f.options[key]:Get()==expected,key..' value not applied')
 assert(f.store.own[key]==expected,key..' value not saved')
 assert(f.flushes==before+1,key..' wrong save count: '..f.flushes..' vs '..(before+1))
 assert(f.saves[#f.saves]==key,key..' unexpected preference write')
end
local function render(f)
 f.frame(12);f.lines={}
 local shape=f.world.viewLeft.Shapes['ClaretRally.RouteShapes']
 assert(shape,'expected actual route renderer')
 shape:Render();assert(#f.lines>0,'no actual route lines');f.frame(1);return f.lines
end
local function lineStyle(lines,weight,a)
 for _,line in ipairs(lines) do
  if math.abs(line.weight-weight)<0.00001 and line.color:sub(1,2)==a then return true end
 end
 return false
end
local function assertLabels(f,want)
 local got=labels(f)
 for _,s in ipairs(want) do assert(got[s],'missing localization '..s) end
 for s in pairs(got) do assert(not s:match('^claretrally[_%.]') and not s:match('^rally%.'),'raw label '..s) end
end
local en={'Rally routes','Always show rally routes','Known own factories; queue links, not pathfinding.','Flow highlight','Route opacity','Line weight','45%','70%','100%','1×','1.5×','2.25×'}
local ru={'Точки сбора','Всегда показывать маршруты','Известные свои заводы; связи точек, не путь юнита.','Перелив линии','Прозрачность маршрута','Толщина линий','45%','70%','100%','1×','1.5×','2.25×'}
local f=run({own={numbers=true},old={},foreign={sentinel=77}});click(f,'Rally routes');assertLabels(f,en)
assert(f.options.enabled:Get()==false and f.options.width:Get()==2 and f.options.numbers==nil and f.options.flow:Get()==true and n(f.beats)==0)
change(f,'Always show rally routes','enabled',true);assert(n(f.beats)==1 and n(f.sync)==1)
local lines=render(f);local got=labels(f)
assert(not got['1'] and not got['2'] and not got['Number waypoints'] and f.store.own.numbers==true,'old saved true ignored, no controls or menu row')
assert(lineStyle(lines,.27*1.25,'b3') or lineStyle(lines,.27*1.25,'b2'),'default opacity 70% / width2 not effective')
local function flowPosition()
 local dot=f.read()
 for _,c in ipairs(dot) do
  if c.texture and c.texture:find('line-',1,true) and c.Depth()-c.parent.Depth()==3 then return c.Left(),c.Top() end
 end
end
assert(#lines==4,'native base route changed')
local x,y=flowPosition();assert(x,'default feathered overlay absent')
f.now=0.25
assert(#render(f)==4)
local nx,ny=flowPosition();assert(nx and (nx~=x or ny~=y),'flow highlight stationary')
change(f,'Flow highlight','flow',false);assert(#render(f)==4 and not flowPosition(),'flow disabled did not remove highlights')
change(f,'45%','opacity',45);assert(lineStyle(render(f),.27*1.25,'73'),'45% not applied to renderer')
change(f,'100%','opacity',100);assert(lineStyle(render(f),.27*1.25,'ff'),'100% not applied')
change(f,'1×','width',1);assert(lineStyle(render(f),.18*1.25,'ff'),'1× width not applied')
change(f,'2.25×','width',3);assert(lineStyle(render(f),.405*1.25,'ff'),'2.25× width not applied')
change(f,'1.5×','width',2);assert(lineStyle(render(f),.27*1.25,'ff'),'1.5× width not restored')

-- In-place language changes must remount localized row labels, and clicking
-- translated controls calls the same live option, not a second registration.
f.core.Localization.SetLanguage('ru');assertLabels(f,ru)
render(f);got=labels(f);assert(not got['Нумерация точек'] and not got['1'] and not got['2'] and f.store.own.numbers==true)
change(f,'Перелив линии','flow',true);assert(#render(f)==4 and flowPosition())
change(f,'Всегда показывать маршруты','enabled',false)
assert(n(f.beats)==1,'bounded fade-out keeps exactly one scope')
f.frame(3);assert(n(f.beats)==1,'visual fade not yet complete')
change(f,'Всегда показывать маршруты','enabled',true);assert(n(f.beats)==1,'reversal retains same scope')
render(f)
change(f,'Всегда показывать маршруты','enabled',false);f.frame(12)
assert(not f.world.viewLeft.Shapes['ClaretRally.RouteShapes'] and n(f.beats)==0 and n(f.sync)==0)
f.core.Localization.SetLanguage('en');assertLabels(f,en)

-- One-shot throw after partial save; same Core transactional restore path as
-- actual setting buttons, no unrelated preference touched.
f.failSave=true;local before=f.flushes;click(f,'Always show rally routes')
assert(f.options.enabled:Get()==false and f.store.own.enabled==false and f.flushes==before+1)
assert(n(f.beats)==0 and n(f.sync)==0 and not f.world.viewLeft.Shapes['ClaretRally.RouteShapes'])
before=f.flushes;f.failSave=true;click(f,'45%')
assert(f.options.opacity:Get()==100 and f.store.own.opacity==100 and f.flushes==before+1)
assert(f.store.foreign.sentinel==77 and f.store.own.numbers==true)
for _,key in ipairs(f.saves) do assert(key~='numbers','legacy pref must not be written') end
f.root:Destroy();assert(n(f.beats)==0 and n(f.options.enabled.OnChanged.callbacks)==0)
local saved=f.store
f=run(saved);click(f,'Rally routes');assertLabels(f,en)
assert(f.options.enabled:Get()==false and f.options.opacity:Get()==100 and f.options.width:Get()==2 and f.options.numbers==nil and f.store.own.numbers==true and f.options.flow:Get())
assert(f.flushes==0,'startup reloaded settings but should not flush')
change(f,'Always show rally routes','enabled',true);assert(lineStyle(render(f),.27*1.25,'ff'),'persisted renderer settings lost')
change(f,'Always show rally routes','enabled',false);f.frame(2)
local driver
for _,c in ipairs(f.controls) do if c.parent==f.root and c.OnFrame and c.frames and not c.dead then driver=c end end
assert(driver and n(f.beats)==1,'visual retirement driver still alive')
driver:Destroy();assert(n(f.beats)==0 and n(f.sync)==0 and not f.world.viewLeft.Shapes['ClaretRally.RouteShapes'],'direct loss ends lease')
change(f,'Always show rally routes','enabled',true);assert(lineStyle(render(f),.27*1.25,'ff'),'fresh enable after direct retire')
f.root:Destroy();assert(n(f.beats)==0 and n(f.sync)==0 and n(f.options.enabled.OnChanged.callbacks)==0)
-- Actual generic Core selector with persistence, Russian long labels,
-- successful switches, rollback and a clean start in the saved style.
local function hasRibbon(f)
 local found
 for _,c in ipairs(f.controls) do if visible(c) and c.texture and c.texture:find('line-ribbon-tier',1,true) then found=c end end
 return found
end
local v=run();click(v,'Rally routes')
assert(v.options.style:Get()==1 and labels(v)['Route style'] and labels(v)['Minimalism'])
change(v,'Always show rally routes','enabled',true);render(v)
local nativeShape=v.world.viewLeft.Shapes['ClaretRally.RouteShapes'];assert(nativeShape)
change(v,'Route style','style',2);assert(not v.world.viewLeft.Shapes['ClaretRally.RouteShapes'],'live native shape survived style switch')
v.frame(3);assert(hasRibbon(v) and labels(v)['Ribbon'])
v.core.Localization.SetLanguage('ru')
assert(labels(v)['Стиль маршрута'] and labels(v)['Лента'],'full labels localized')
change(v,'Стиль маршрута','style',1)
assert(not hasRibbon(v),'old ribbon not physically retired')
render(v);assert(labels(v)['Минимализм'])
v.failSave=true;local before=v.flushes
click(v,'Стиль маршрута')
assert(v.options.style:Get()==1 and v.store.own.style==1 and v.flushes==before+1)
render(v);assert(not hasRibbon(v),'failed preference save left new style')
change(v,'Стиль маршрута','style',2);v.frame(3);assert(hasRibbon(v))
local savedStyle=v.store
v.root:Destroy();assert(n(v.options.style.OnChanged.callbacks)==0)
v=run(savedStyle);click(v,'Rally routes')
assert(v.options.style:Get()==2 and v.flushes==0 and labels(v)['Ribbon'])
-- The feature's enable option is deliberately saved on the ordinary
-- user toggle, so explicitly start it regardless of Core boot behavior.
if not v.options.enabled:Get() then change(v,'Always show rally routes','enabled',true) end
v.frame(5);assert(hasRibbon(v) and not v.world.viewLeft.Shapes['ClaretRally.RouteShapes'])
change(v,'Route style','style',1);render(v);assert(not hasRibbon(v))
v.root:Destroy();assert(n(v.options.style.OnChanged.callbacks)==0)
print('PASS all actual Core menu controls, 3 widths, opacity, moving flow, removed numeric badges, EN/RU live labels, failed saves, restart and teardown: '..root)
