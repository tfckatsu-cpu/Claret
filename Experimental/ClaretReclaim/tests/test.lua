-- Lua 5.3+/texlua. Use the actual Core and mod entry points, not another renderer.
local fixture=dofile('Experimental/ClaretReclaim/tests/fixture.lua')
local checks=0
local function check(x,msg) checks=checks+1;assert(x,msg) end
local function equal(a,b,msg) check(a==b,(msg or 'value')..': '..tostring(a)..' ~= '..tostring(b)) end
local f=fixture(false)
local a={[1001]={mass=13,position={99,7,103}},[1002]={mass=87,position={101,21,106}}}
f.source(a);equal(f.cachedPackets[1],a,'stock payload identity'); equal(#f.controls,2,'no UI before CreateUI')
f.create(true); equal(f.oldUI,1,'original CreateUI runs once through loader'); f.native.ToggleReclaim(); f.frame(30)
local d,txt=f.read()
equal(#d,2,'separate exact dots');check(txt:find('Area: 100 M  |  dots 2/2',1,true),txt)
equal(d[1].Left(),math.floor(160+101-d[1].Width()/2+.5),'highest dot absolute x')
equal(d[1].Top(),math.floor(90+106-d[1].Height()/2+.5),'highest dot absolute y')
local oldP,oldW=f.project,f.writes;f.frame(120);equal(f.project,oldP+120*2,'each selected XYZ sampled on each idle visible callback');equal(f.writes,oldW,'no idle control mutations')
for _,c in ipairs(f.controls) do if c.kind~='root' and c.kind~='world' then check(c.passthrough,c.kind..' can intercept clicks') end end
-- Unseen deltas change the index but do not invalidate this view.
f.source({[9999]={mass=900,position={2000,11,2200}}})
oldP=f.project; f.frame(60); equal(f.project,oldP+60*2,'offscreen update does not enlarge regular selected projection budget')
f.source({[9999]=false})
-- A real direction change during follow, including one last settled sample.
f.world.viewLeft.pan=20;f.frame(8); f.world.viewLeft.pan=30;f.frame(3)
f.world.viewLeft.pan=35;f.frame(14);d,txt=f.read()
equal(d[1].Left(),math.floor(160+101-35-d[1].Width()/2+.5),'settled camera')
check(txt:find('100 M',1,true),txt)
f.world.viewLeft.pan=0;f.frame(12)
-- Close neighbors keep their own amount and identity in the same cursor lens.
f.mouse={260,194}; f.frame(8);d,txt=f.read()
check(txt:find('#1001: 13 M',1,true) and txt:find('#1002: 87 M',1,true),txt)
f.mouse={-20,-20}
local r={98,103,109,108};f.area(r);f.frame(8);equal(f.stockAreas[1],r);d,txt=f.read();equal(#d,1);check(txt:find('87 M',1,true),txt)
f.area({0,0,2000,2000});f.frame(8);equal(#f.read(),2,'re-enter on area expansion')
local batch={[1001]=false,[1002]={mass=20.25,position={150,25,120}},[9300]={mass=300,position={200,0,175}}}
f.source(batch);f.frame(8);d,txt=f.read();equal(#d,2);check(txt:find('320.25 M',1,true),txt)
f.native.ToggleReclaim();f.frame(2);equal(#f.read(),0,'unpinned')
f.ctrl=true;f.native.OnCommandGraphShow(true);f.frame(12);equal(#f.read(),2,'Ctrl+command graph')
f.native.ToggleReclaim();f.native.OnCommandGraphShow(false);f.ctrl=false;f.frame(15);equal(#f.read(),2,'pin survives key release')
f.native.ShowReclaim(false);f.frame(2);f.mode.data={'order',{name='RULEUCC_Reclaim'}};f.start();f.frame(15);equal(#f.read(),2,'reclaim order auto')
f.mode.data={false,false};f.ending();f.frame(4);equal(#f.read(),0);f.native.ToggleReclaim();f.frame(12)
-- We never move the selection, issue an order, read SIM units or change profile data.
local many={};for i=1,103 do many[i]={mass=20+i,position={10+i,5,50}} end
f.source(many);f.set('claret_exact_markers',32);f.frame(16);d,txt=f.read();equal(#d,32);check(txt:find('dots 32/105',1,true),txt)
f.mouse={160+12,90+50};f.frame(12);d,txt=f.read();check(txt:find('Pointer: ',1,true),txt);check(txt:find('#',1,true),txt)
f.set('claret_exact_min',500);f.frame(8);d,txt=f.read();equal(#d,0);check(txt:find('dots 0/105',1,true),txt)
check(txt:find('Pointer: ',1,true),'pointer independent of filter')
f.set('claret_exact_min',0);f.set('claret_exact_probe',0);f.frame(16)
d,txt=f.read();check(not txt:find('Pointer: ',1,true),txt);equal(#d,32)
local old=f.world.viewLeft;old:Destroy();f.world.viewLeft=f.view(0,0,384,256);f.world.viewRight=f.view(400,0,384,256,130)
f.frame(20);equal(#f.read(),32,'split left');d,txt=f.read(f.world.viewRight);equal(#d,2,'split right independent footprint')
for _,dot in ipairs(d)do check(dot.Left()>=400 and dot.Left()<784,'split origin')end
f.game.gameUIHidden=true;f.frame(2);equal(#f.read(),0,'hidden HUD');f.game.gameUIHidden=false;f.frame(12);equal(#f.read(),32)
f.invalid=true;f.frame(8);d,txt=f.read();equal(#d,0);check(txt:find('view unavailable',1,true),txt)
f.invalid=false;f.frame(8);f.tick=100;f.frame(1);f.tick=20
f.source({[42]={mass=20.25,position={65,3,69}}});f.frame(8);d,txt=f.read();equal(#d,1);check(txt:find('20.25 M',1,true),txt)
check(txt:find('partial since replay reset',1,true),txt)
f.root:Destroy()
local c=fixture(true);c.create(false);c.source(a);c.native.ToggleReclaim();c.native.OnCommandGraphShow(true)
equal(c.oldCalls,2,'other mod retains all presentation hooks');check(c.options==nil,'competing overlay registers no reclaim options');check(not c.start and not c.ending,'no reclaim driver');equal(c.cachedPackets[1],a)
print(('PASS: %d UI contract assertions (stock handlers mocked; no native game or graphics).'):format(checks))
