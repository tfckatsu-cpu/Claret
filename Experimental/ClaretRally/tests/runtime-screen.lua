local mockBitmapReceipt=dofile('tests/mock-bitmap-receipt.lua')
table.getn=table.getn or function(t) return #t end
math.mod=math.mod or math.fmod
local target=(arg and arg[1]) or 'ClaretRally'
local NAME='ClaretRally.Routes'
local SHAPE='ClaretRally.RouteShapes'
local function callback(t)
 for k,v in pairs(t) do if type(k)=='string' and (k==NAME or k:sub(1,#NAME+1)==NAME..'.') then return v end end
end
local function World()
 local w={scale=1,shift=false,focus=1,replay=false,observer=false,selected={},idle={},units={},controls={},lines={},sync={},observers={},beats={},warn={},faults={},scope={clean={},alive=true}}
 -- Actual LuaPlus 51b37d2 LuaTableLibTests.cpp: numeric concat errors.
 -- PUC/modern Lua silently coerces, which hid the .1.2 native failure.
 local strictTable={}
 for k,v in pairs(table) do strictTable[k]=v end
 strictTable.concat=function(values,sep,first,last)
  for i=first or 1,last or table.getn(values) do
   if type(values[i])~='string' then error('table contains non-strings') end
  end
  return table.concat(values,sep,first,last)
 end
 local env=setmetatable({table=strictTable},{__index=_G})
 w.env=env
 local function metric(v)
  return setmetatable({v=v},{__call=function(self) if type(self.v)=='function' then return self.v() else return self.v end end,
   __index={Set=function(self,x) self.v=x end,SetValue=function(self,x) self.v=x;self.explicit=true end}})
 end
 local function control(parent)
  local c={parent=parent,Left=metric(0),Top=metric(0),Width=metric(400),Height=metric(300),Depth=metric(0),visible=true,children={}}
  c.Right=metric(function() return c.Left()+c.Width() end);c.Bottom=metric(function() return c.Top()+c.Height() end)
  function c:IsHidden() return not self.visible end
  c.renderPass=parent and parent.renderPass or 8
  function c:SetRenderPass(mask) self.renderPass=mask end
  function c:DisableHitTest() self.passive=true end
  function c:SetNeedsFrameUpdate(on) self.frame=on end
  function c:Destroy() if self.dead then return end;self.dead=true;for _,p in ipairs(self.children) do p:Destroy() end;if self.OnDestroy then self:OnDestroy() end end
  -- Exact x64 CMauiControl::SetHidden recursively updates every child.
  function c:Hide() self.visible=false;for _,p in ipairs(self.children) do if not p.dead then p:Hide() end end end
  function c:Show() self.visible=true;for _,p in ipairs(self.children) do if not p.dead then p:Show() end end end
  function c:SetDropShadow() end
  function c:SetColor() end
  if w.maskFault~='missing' then
   function c:SetColorMask(v) if w.maskFault=='throw' then error('optional mask unavailable') end;self.mask=v end
  end
  mockBitmapReceipt(c)
  function c:SetTexture(v,border) self.textureBorder=border;
   if w.noImplicitRect then
    assert(self.Left.explicit and self.Top.explicit and self.Width.explicit and self.Height.explicit,'texture bound to an unpositioned raster')
    if not self.texture then assert(not self.visible,'new bitmap became visible before its first texture') end
   end
   if w.failTexture and v:find('line-tier1-diagonal',1,true) then error('injected MAUI line texture fault C:/private/user.txt entity 123456') end;self.texture=v;self.uv=nil end
  function c:SetUV(...) self.uv={...} end
  function c:SetAlpha(v,children) self.alpha=v;if children then for _,child in ipairs(self.children) do child:SetAlpha(v,true) end end end
  function c:SetSolidColor(v) self.solid=v end
  function c:SetText(s) self.text=s end
  function c:SetClipToWidth(v) self.clip=v end
  function c:SetFont(name,size) self.fontCalls=(self.fontCalls or 0)+1;self.font=size;self.Height:Set(math.floor(size*w.scale)) end
  function c:GetStringAdvance(s) if w.failMeasure and string.find(s,'^%d+$') then error('injected measure fault at C:/private/user.txt') end;self.measureCalls=(self.measureCalls or 0)+1;return string.len(s)*5*w.scale end
  if parent then parent.children[#parent.children+1]=c end
  w.controls[#w.controls+1]=c
  return c
 end
 local parent=control(nil)
 local function view(left)
  local c=control(parent);c:SetRenderPass(9)
  c.Left:Set(left);c.Shapes={};c.trash={};c.Width:Set(500);c.Height:Set(500)
  function c:AddShape(shape,id) self.Shapes[id]=shape;self.trash[#self.trash+1]=shape end
  function c:RemoveShape(id) self.Shapes[id]=nil end
  function c:Project(p) return {x=p[1],y=p[3]} end
  return c
 end
 w.world={viewLeft=view(0)}
 function w:NewView(x) return view(x or 20) end
 w.game={OriginalFocusArmy=1,gameUIHidden=false,GetGameParent=function() return parent end,
  AddBeatFunction=function(cb) w.beats[cb]=cb end,
  RemoveBeatFunction=function(cb) w.beats[cb]=nil end,
  ObserveSelection={AddObserver=function(_,cb,id) w.observers[id]=cb end}}
 env.AddOnSyncCallback=function(cb,id) w.sync[id]=cb end
 env.RemoveOnSyncCallback=function(id) w.sync[id]=nil end
 env.UnitData={}
 env.GetFocusArmy=function() return w.focus end
 env.IsKeyDown=function(key) assert(key=='Shift');return w.shift end
 env.GetSystemTimeSeconds=function() return 0 end
 env.SessionIsReplay=function() return w.replay end
 env.IsObserver=function() return w.observer end
 env.IsDestroyed=function(u) return not u or u.deadControl end
 -- Real unit dead status and control lifecycle are separate mock state.
 env.IsDestroyed=function(u) return not u or u.deadControl or (u.children~=nil and u.dead) end
 env.GetSelectedUnits=function() if w.faults.selection then error('selection read fault') end return w.selected end
 env.GetIdleFactories=function() if w.faults.idle then error('idle read fault') end return w.idle end
 env.GetUnitById=function(id) return w.units[id] end
 env.SelectUnits=function() error('FORBIDDEN selection write') end
 env.IssueMove=function() error('FORBIDDEN move') end
 env.DeleteCommand=function() error('FORBIDDEN delete') end
 env.SimCallback=function() error('FORBIDDEN sim') end
 env.Vector=function(x,y,z) return {x,y,z} end
 env.UI_DrawLine=function(a,b,color,weight) w.lines[#w.lines+1]={a=a,b=b,color=color,weight=weight} end
 env.WARN=function(s) w.warn[#w.warn+1]=s end
 function w:Factory(id,army,categories)
  local u={id=id,army=army,category=categories or {FACTORY=true,STRUCTURE=true,LAND=true},queue={},pos={1,0,1}}
  function u:GetEntityId() return self.id end
  function u:GetArmy() return self.army end
  function u:IsInCategory(k) return self.category[k]==true end
  function u:IsDead() return self.dead end
  function u:GetFractionComplete() return 1 end
  function u:GetInterpolatedPosition() return self.pos end
  function u:GetCommandQueue() if self.fault then error('queue read fault') end return self.queue end
  self.units[id]=u
  return u
 end
 local scope=w.scope
 function scope:Defer(f) self.clean[#self.clean+1]=f end
 function scope:Own(c) self:Defer(function() c:Destroy() end);w.driver=c;return c end
 function scope:Guard(cb) return function(...) if self.alive then local ok,result=pcall(cb,...);if not ok then env.WARN(result) end;return result end end end
 function scope:Dispose() if not self.alive then return end;self.alive=false;for i=#self.clean,1,-1 do self.clean[i]() end;self.clean={} end
 local layout={SetDimensions=function(c,x,y) c.Width:Set(x);c.Height:Set(y) end,
  AtLeftTopIn=function(c,p,x,y) c.Left:Set(p.Left()+(x or 0));c.Top:Set(p.Top()+(y or 0)) end,
  FillParent=function(c,p)c.Left:Set(p.Left);c.Top:Set(p.Top);c.Width:Set(p.Width);c.Height:Set(p.Height) end,
  GetPixelScaleFactor=function() return w.scale end}
 -- FillParent callable values handled as functions to mirror native lazyvars.
 layout.FillParent=function(c,p)c.Left:Set(function()return p.Left()end);c.Top:Set(function()return p.Top()end);c.Width:Set(function()return p.Width()end);c.Height:Set(function()return p.Height()end)end
 local graph=setmetatable({},{__index=env})
 w.graph=graph;w.graphCalls={}
 graph.OnCommandGraphShow=function(v) w.graphCalls[#w.graphCalls+1]={'show',v};if w.onStock then w.onStock('show',v) end;return v,nil,'stock show' end
 graph.OnCommandDragBegin=function() w.graphCalls[#w.graphCalls+1]={'begin'};if w.onStock then w.onStock('begin') end;return 'stock begin' end
 graph.OnCommandDragEnd=function(ev,id) w.graphCalls[#w.graphCalls+1]={'end',ev,id};if w.onStock then w.onStock('end',ev,id) end;return ev,nil,id end
 assert(loadfile(target..'/hook/lua/ui/game/commandgraph.lua','t',graph))()
 local modules={['/lua/ui/game/commandgraph.lua']=graph,['/lua/ui/game/gamemain.lua']=w.game,['/lua/ui/game/worldview.lua']=w.world,
 ['/lua/maui/group.lua']={Group=function(p) local c=control(p);if p==parent then w.driver=c end;return c end},['/lua/maui/bitmap.lua']={Bitmap=function(p) local c=control(p);c.kind='bitmap';return c end},['/lua/maui/layouthelpers.lua']=layout,
 ['/lua/ui/uiutil.lua']={UIRP_PostGlow=8,CreateText=function(p,s,size,font)local c=control(p);c.Height:Set(10);c.Width:Set(10);c.text=s;return c end}}
 env.import=function(path)
  if modules[path] then return modules[path] end
  local rel=assert(path:match('^/mods/ClaretRally/(.*)$'),path)
  local m=setmetatable({},{__index=env});modules[path]=m
  assert(loadfile(target..'/'..rel,'t',m))()
  return m
 end
 local function opt(v)return {Get=function() return v end}end
 local opts={opacity=opt(70),width=opt(2),numbers={Get=function()error('legacy numbers must not be read')end},flow={Get=function()return w.flow==true end}}
 w.style=1;local styleCallbacks={}
 opts.style={Get=function()return w.style end,OnChanged={
  Add=function(_,fn)styleCallbacks[fn]=true end,Remove=function(_,fn)styleCallbacks[fn]=nil end}}
 function w:SetStyle(value)
  self.style=value
  for fn in pairs(styleCallbacks) do fn(opts.style,value) end
 end
 function w:StyleSubscriberCount()
  local n=0;for _ in pairs(styleCallbacks) do n=n+1 end;return n
 end
 local theme={Colors={accentText='ffe5a1b0',canvas='ff080c0a',text='ffe8e8e6',hudValue='ffffffff',muted='ff929394',warning='fff0b64d'},
 Metrics={caption=12},Fonts={body='Arial'}}
 local language={Text=function() return '%d' end}
 function w:Start() self.controlWanted=env.import('/mods/ClaretRally/modules/Runtime.lua').Start(scope,opts,theme,language,function() self.finishes=(self.finishes or 0)+1 end) end
 function w:Beat() for cb in pairs(self.beats) do cb() end end
 function w:Frame(dt) if self.driver and self.driver.frame then self.driver.OnFrame(self.driver,dt) end end
 function w:Selection(v)
  self.selected=v
  local cb=callback(self.observers);if cb then cb({newSelection=v}) end
 end
 function w:Sync(v) local cb=callback(self.sync);if cb then cb(v) end end
 function w:Render()
  self.lines={}
  local seen={}
  for i=1,2 do local v=i==1 and self.world.viewLeft or self.world.viewRight; if i==1 then v=self.world.viewLeft end;if v and not seen[v] then seen[v]=true;local s=v.Shapes[SHAPE];if s and s.OnRender then s:Render() end end end
  return self.lines
 end
 function w:HasLine(x)
  for _,l in ipairs(self:Render()) do if l.b[1]==x then return true end end
  return false
 end
 return w
end
local function r(id,x,y,z) return {ID=id,type='Move',position={x,y,z}} end
local passed,failed=0,0
local function test(s,f)
 local ok,err=pcall(f);if ok then passed=passed+1;print('PASS '..s) else failed=failed+1;print('FAIL '..s..': '..tostring(err)) end
end

local function visible(c)
 while c do if c.dead or not c.visible then return false end;c=c.parent end
 return true
end
local function marker(w,kind)
 for _,c in ipairs(w.controls) do
  if c.texture and c.texture:find(kind..'.png',1,true) and visible(c) then return c end
 end
end
local function strokes(w)
 local out={}
 for _,c in ipairs(w.controls) do
  if c.kind=='bitmap' and visible(c) and (c.solid or c.texture) and not (c.texture and (c.texture:find('origin.png',1,true) or c.texture:find('step.png',1,true) or c.texture:find('terminal.png',1,true))) then out[#out+1]=c end
 end
 return out
end
test('no WorldView shape API, projected line and marker visible without touching foreign renderer',function()
 local w=World();local a=w:Factory('a',1)
 a.pos={60,0,50};a.queue={r(1,150,0,180),r(2,240,0,250)};w.selected={a}
 local left=w.world.viewLeft;local sentinel={};left.Shapes={['Foreign.RouteShapes']=sentinel}
 local touched=0;left.AddShape=function() touched=touched+1;error('native shape unavailable') end
 left.RemoveShape=left.AddShape
 w.env.UI_DrawLine=nil
 w:Start();w:Frame()
 assert(marker(w,'terminal'),'MAUI terminal missing')
 assert(#strokes(w)>0,'MAUI fallback missing actual stroke')
 assert(touched==0 and left.Shapes['Foreign.RouteShapes']==sentinel,'touched unrelated shape owner')
 for _,c in ipairs(strokes(w)) do assert(c.passive and c.Left()>=left.Left() and c.Top()>=left.Top() and c.Right()<=left.Right() and c.Bottom()<=left.Bottom(),'fallback bounds/capture') end
 w.graph.OnCommandGraphShow(true);assert(not marker(w,'terminal') and #strokes(w)==0)
 w.graph.OnCommandDragBegin();w.graph.OnCommandGraphShow(false);w:Frame();assert(not marker(w,'terminal') and #strokes(w)==0)
 a.queue={r(1,300,0,310)}
 w.graph.OnCommandDragEnd({},1);w:Frame();local m=assert(marker(w,'terminal'))
 assert(m.Left()>280 and #strokes(w)==2,'fresh one-leg fallback after drag has no prior stroke')
 local terminalCount=0
 for _,c in ipairs(w.controls) do if c.texture and c.texture:find('terminal.png',1,true) and visible(c) then terminalCount=terminalCount+1 end end
 assert(terminalCount==1,'old terminal cannot resurrect through recursive native Show')
 local oldLeft=m.Left();left.Project=function(_,p)return {x=p[1]*.5,y=p[3]*.5}end
 for i=1,3 do
  w:Frame();assert(#strokes(w)==2 and marker(w,'terminal')==m and m.Left()~=oldLeft,'zoom updates only current route, no static prior snapshot')
 end
 w:Sync({FocusArmyChanged={new=2}});assert(not marker(w,'terminal') and #strokes(w)==0)
 w.scope:Dispose();assert(left.Shapes['Foreign.RouteShapes']==sentinel and touched==0)
end)
test('shape API entirely absent; clipping, direct driver retirement',function()
 local w=World();local a=w:Factory('a',1)
 a.pos={-200,0,200};a.queue={r(1,700,0,220)};w.idle={a}
 local left=w.world.viewLeft;left.Shapes=nil;left.AddShape=nil;left.RemoveShape=nil
 w.env.UI_DrawLine=nil;w:Start();w:Frame()
 assert(not marker(w,'terminal') and #strokes(w)>0,'crossing visible line between two offscreen points')
 for _,c in ipairs(strokes(w)) do assert(c.passive and c.Left()>=0 and c.Top()>=0 and c.Right()<=500 and c.Bottom()<=500) end
 w.driver:Destroy();assert(#strokes(w)==0 and not marker(w,'terminal') and not next(w.beats) and not next(w.sync))
 w.scope:Dispose()
end)

test('frame fault after old screen path cannot leave visible stale or partial route',function()
 local w=World();local a=w:Factory('a',1);a.pos={50,0,50};a.queue={r(1,150,0,50)};w.idle={a}
 w.env.UI_DrawLine=nil;w:Start();w:Frame()
 assert(marker(w,'terminal') and #strokes(w)>0,'healthy fallback visible')
 w.failTexture=true;a.queue={r(1,200,0,250)};w:Beat();w:Frame()
 assert(not marker(w,'terminal') and #strokes(w)==0,'partial or stale stroke visible after frame fault')
 local receipt=false
 for _,msg in ipairs(w.warn) do if msg:find('stage=stroke-texture class=texture-error',1,true) then
  receipt=true;assert(not msg:find('private',1,true) and not msg:find('123456',1,true)) end end
 assert(receipt,'mandatory failure must report sanitized stage/class')
 w.failTexture=false
 w.graph.OnCommandGraphShow(true);w.graph.OnCommandGraphShow(false);w:Frame()
 assert(not marker(w,'terminal') and #strokes(w)==0,'native graph cycle preserves same-view error quarantine')
 w.world.viewLeft=w:NewView(100);w:Beat();w:Frame()
 assert(marker(w,'terminal') and #strokes(w)>0,'replacement view may attach a fresh healthy display')
 w.scope:Dispose()
end)

test('same-name shape reservation refuses second overlay even without native draw',function()
 local w=World();local a=w:Factory('a',1);a.queue={r(1,150,0,180)};w.idle={a}
 local left=w.world.viewLeft;local sentinel={};left.Shapes['ClaretRally.RouteShapes']=sentinel
 left.AddShape=function() error('foreign reservation touched') end;left.RemoveShape=left.AddShape
 w.env.UI_DrawLine=nil;w:Start();w:Frame()
 assert(not marker(w,'terminal') and #strokes(w)==0 and left.Shapes['ClaretRally.RouteShapes']==sentinel)
 w.scope:Dispose();assert(left.Shapes['ClaretRally.RouteShapes']==sentinel)
end)

test('late native same-name reservation retires screen overlay without touching successor',function()
 local w=World();local a=w:Factory('a',1);a.queue={r(1,150,0,180)};w.idle={a}
 local left=w.world.viewLeft;w.env.UI_DrawLine=nil;w:Start();w:Frame()
 assert(marker(w,'terminal') and #strokes(w)>0)
 local sentinel={};left.Shapes['ClaretRally.RouteShapes']=sentinel
 left.RemoveShape=function() error('late foreign reservation touched') end
 w:Frame();assert(not marker(w,'terminal') and #strokes(w)==0 and left.Shapes['ClaretRally.RouteShapes']==sentinel)
 w.scope:Dispose();assert(left.Shapes['ClaretRally.RouteShapes']==sentinel)
end)
test('dense whole-route budget and pooled screen strokes',function()
 local w=World()
 for i=1,7 do
  local f=w:Factory('factory'..i,1);f.pos={10,0,20+i*30};f.queue={}
  for j=1,64 do f.queue[j]=r(j,15+3*j,0,20+i*30+(j%2)*4) end
  w.idle[#w.idle+1]=f
 end
 w.env.UI_DrawLine=nil;w:Start();w:Frame()
 local terminals=0
 for _,c in ipairs(w.controls) do if c.texture and c.texture:find('terminal.png',1,true) and visible(c) then terminals=terminals+1 end end
 assert(terminals==5 and #strokes(w)==640,'only fully admitted routes, 320 legs with two strokes each')
 local allocated=#w.controls
 for i=1,4 do w:Frame() end
 assert(#w.controls==allocated,'no recreated controls on unchanged frames')
 w.scope:Dispose();assert(#strokes(w)==0)
end)
test('screen projection follows split origin, zoom and graph reentry',function()
 local w=World();local a=w:Factory('a',1);a.pos={50,0,60};a.queue={r(1,150,0,160)};w.idle={a}
 local left=w.world.viewLeft
 left.Left:Set(100);left.Top:Set(30)
 w.env.UI_DrawLine=nil;w:Start();w:Frame()
 local m=assert(marker(w,'terminal'))
 assert(math.abs(m.Left()+m.Width()/2-250)<=.5 and math.abs(m.Top()+m.Height()/2-190)<=.5,'actual view origin added once')
 left.Project=function(_,p)return {x=2*p[1],y=2*p[3]}end
 w:Frame();m=assert(marker(w,'terminal'))
 assert(math.abs(m.Left()+m.Width()/2-400)<=.5 and math.abs(m.Top()+m.Height()/2-350)<=.5,'zoom moves visible terminal to exact current projection')
 local fired=false
 left.Project=function(_,p)
  if not fired then fired=true;w.graph.OnCommandGraphShow(true) end
  return {x=p[1],y=p[3]}
 end
 w:Frame();assert(not marker(w,'terminal') and #strokes(w)==0,'reentrant graph acquisition cannot reveal old layer')
 w.graph.OnCommandGraphShow(false);w:Frame()
 assert(marker(w,'terminal') and #strokes(w)>0,'fresh fallback after graph release')
 w.scope:Dispose()
end)
test('legacy number getter is never read and no digits are created',function()
 local w=World();local a=w:Factory('a',1);a.pos={50,0,50};a.queue={r(1,150,0,180)};w.idle={a}
 w.numbers=true;w.failMeasure=true;w.env.UI_DrawLine=nil;w:Start();w:Frame()
 assert(marker(w,'terminal') and #strokes(w)>0,'legacy flag cannot suppress route')
 for _,c in ipairs(w.controls) do if c.text=='1' then error('legacy number control created') end end
 w.scope:Dispose()
end)
for _,fault in ipairs({'missing','throw'}) do
 test('optional tint '..fault..' keeps actual precolored route',function()
  local w=World();local a=w:Factory('a',1);a.pos={50,0,50};a.queue={r(1,150,0,180)};w.idle={a}
  w.maskFault=fault;w.env.UI_DrawLine=nil;w:Start();w:Frame()
  local terminal=assert(marker(w,'terminal'))
  assert(terminal.texture:find('fallback/accent/terminal.png',1,true) and #strokes(w)>0)
  local warnings=#w.warn
  for i=1,20 do w:Frame() end
  assert(#w.warn==warnings,'optional capability must not warn every frame')
  w.graph.OnCommandGraphShow(true);assert(not marker(w,'terminal') and #strokes(w)==0)
  w.scope:Dispose()
 end)
end
-- Native regression model: Hide may set logical visibility but leave the
-- old pixels in the renderer. Only actual destruction removes this witness.
local function gpuLive(c)
 while c do if c.dead then return false end;c=c.parent end
 return true
end
local function gpuCount(w,kind)
 local result=0
 for _,c in ipairs(w.controls) do
  if gpuLive(c) then
   if kind=='stroke' and c.texture and c.texture:find('line-',1,true) then result=result+1 end
   if kind=='marker' and c.texture and (c.texture:find('origin.png',1,true) or c.texture:find('step.png',1,true) or c.texture:find('terminal.png',1,true)) then result=result+1 end
   if kind=='label' and c.text and c.text:match('^%d+$') then result=result+1 end
  end
 end
 return result
end
local function ghostWorld()
 local w=World();local a=w:Factory('a',1);a.pos={50,0,50};a.queue={r(1,150,0,150),r(2,300,0,300)};w.idle={a}
 w.env.UI_DrawLine=nil;w:Start();w:Frame()
 return w,a
end
test('leaky Hide route shrink, flow off and unchanged frame reuse',function()
 local w,a=ghostWorld()
 assert(gpuCount(w,'marker')==3 and gpuCount(w,'stroke')==4)
 local allocated=#w.controls;w:Frame();assert(#w.controls==allocated,'unchanged frame reuses live controls')
 w.flow=true;w:Frame();assert(gpuCount(w,'stroke')>4,'flow controls genuinely created')
 w.flow=false;w:Frame();assert(gpuCount(w,'stroke')==4,'obsolete flow strokes must be destroyed, not hidden')
 a.queue={r(1,150,0,150)};w:Beat();w:Frame()
 assert(gpuCount(w,'marker')==2 and gpuCount(w,'stroke')==2,'obsolete route tail must be destroyed')
 local stable=#w.controls;w:Frame();assert(#w.controls==stable,'shrunk route now reuses valid live controls')
 w.scope:Dispose();assert(gpuCount(w,'marker')==0 and gpuCount(w,'stroke')==0)
end)
test('leaky Hide projection clipping retires all old strokes and markers',function()
 local w=ghostWorld();local view=w.world.viewLeft
 view.Project=function()return nil end;w:Frame()
 assert(gpuCount(w,'marker')==0 and gpuCount(w,'stroke')==0,'unprojectable route leaves no prior pixels')
 view.Project=function(_,p)return {x=p[1],y=p[3]}end;w:Frame()
 assert(gpuCount(w,'marker')==3 and gpuCount(w,'stroke')==4,'valid projection recreates current route only')
 w.scope:Dispose()
end)
test('leaky Hide graph priority requires immediate destruction and fresh recreation',function()
 local w=ghostWorld();w.graph.OnCommandGraphShow(true)
 assert(gpuCount(w,'marker')==0 and gpuCount(w,'stroke')==0,'native graph must immediately retire own controls')
 w.graph.OnCommandDragBegin();w.graph.OnCommandGraphShow(false);w:Frame()
 assert(gpuCount(w,'marker')==0 and gpuCount(w,'stroke')==0,'graph hide cannot leave ghost during drag')
 w.graph.OnCommandDragEnd({},1);w:Frame();assert(gpuCount(w,'marker')==3 and gpuCount(w,'stroke')==4)
 w.scope:Dispose()
end)
test('legacy numbering toggles never allocate route digits',function()
 local w=ghostWorld();w.numbers=true;w:Frame()
 assert(gpuCount(w,'label')==0,'legacy true never creates route labels')
 w.numbers=false;w:Frame();assert(gpuCount(w,'label')==0)
 assert(gpuCount(w,'marker')==3 and gpuCount(w,'stroke')==4,'current route unchanged')
 w.numbers=true;w:Frame();assert(gpuCount(w,'label')==0)
 w.scope:Dispose()
end)
test('obsolete status warning and dead unit leave no stale renderer control',function()
 local w,a=ghostWorld()
 a.queue={r(1,150,0,180)};a.queue[1].type='Unsupported';w:Beat();w:Frame()
 local status
 for _,c in ipairs(w.controls) do if c.text=='1' and gpuLive(c) then status=c end end
 assert(status,'required incomplete-route warning is visible')
 a.queue={r(1,150,0,180)};w:Beat();w:Frame()
 assert(status.dead,'obsolete status destroyed when queue becomes valid')
 assert(gpuCount(w,'marker')==2 and gpuCount(w,'stroke')==2)
 a.dead=true;w:Frame() -- no stock sample yet; raw handle invalidation
 assert(gpuCount(w,'marker')==0 and gpuCount(w,'stroke')==0,'dead unit retires actual controls before next beat')
 w.scope:Dispose()
end)
local domains={LAND='ffe5a1b0',AIR='ff64b5f6',NAVAL='ff4db6ac',UNKNOWN='ff929394'}
local orders={Move=false,Attack='ffff1010',AggressiveMove='ffdf1818',Patrol='ffc792ea'}
local domainList={'LAND','AIR','NAVAL','UNKNOWN'}
local tierList={'TECH1','TECH2','TECH3','UNKNOWN'}
local orderList={'Move','Attack','AggressiveMove','Patrol'}
local function paletteWorld(screen,missingTint)
 local w=World()
 local expected={}
 for _,domain in ipairs(domainList) do for _,tier in ipairs(tierList) do for _,command in ipairs(orderList) do
  local i=#expected+1;local x,z=20+((i-1)%8)*54,20+math.floor((i-1)/8)*54
  local cats={FACTORY=true,STRUCTURE=true}
  if domain~='UNKNOWN' then cats[domain]=true else cats.LAND=true;cats.AIR=true end
  if tier~='UNKNOWN' then cats[tier]=true else cats.TECH1=true;cats.TECH2=true end
  local f=w:Factory('styled-'..i,1,cats);f.pos={x,0,z};f.queue={{type=command,ID=i,position={x+25,0,z}}};w.idle[#w.idle+1]=f
  local role=command=='Attack' and 'attack' or command=='AggressiveMove' and 'aggressive' or command=='Patrol' and 'patrol'
   or domain=='LAND' and 'accent' or domain=='AIR' and 'air' or domain=='NAVAL' and 'naval' or 'muted'
  expected[i]={x=x,z=z,tier=tier,domain=domain,color=orders[command] or domains[domain],role=role}
 end end end
 if screen then w.env.UI_DrawLine=nil end
 if missingTint then w.maskFault='missing' end
 w:Start();w:Frame()
 return w,expected
end
for _,missing in ipairs({false,true}) do
 test('actual screen 64 domain/tier/command combinations, one body each, tint missing='..tostring(missing),function()
  local w,expected=paletteWorld(true,missing)
  local centers,nodes={},{}
  for _,c in ipairs(w.controls) do if c.texture and visible(c) then
   if c.texture:find('line-',1,true) and c.Depth()-c.parent.Depth()==2 then centers[#centers+1]=c end
   if c.texture:find('terminal.png',1,true) or c.texture:find('origin.png',1,true) then nodes[#nodes+1]=c end
  end end
  assert(#centers==64 and #nodes==128,'one visible body control and exact two points per real route')
  for i,e in ipairs(expected) do
   local body=centers[i]
   local expectedKind=e.tier=='TECH2' and 'line-tier2-horizontal.png' or e.tier=='TECH3' and 'line-tier3-horizontal.png' or 'line-tier1-horizontal.png'
   local expectedWidth=e.tier=='TECH2' and 11 or e.tier=='TECH3' and 13 or 9
   assert(body.texture:find(expectedKind,1,true) and body.Height()==expectedWidth,'tier envelope/profile exact')
   assert(nodes[2*i-1].Left()+nodes[2*i-1].Width()/2>=e.x-.5 and math.abs(nodes[2*i].Left()+nodes[2*i].Width()/2-(e.x+25))<=.5,'exact anchors')
   if missing then
    assert(body.texture:find('/fallback/'..e.role..'/',1,true) and nodes[2*i].texture:find('/fallback/'..e.role..'/',1,true),'baked command/domain role')
   else
    assert(body.mask==e.color and nodes[2*i].mask==e.color and nodes[2*i-1].mask==domains[e.domain],'actual domain/order tint')
   end
  end
  assert(gpuCount(w,'label')==0,'no number overlay')
  w.scope:Dispose()
 end)
end
test('actual native 64 combinations preserve endpoints, body palette and tier rail passes',function()
 local w,expected=paletteWorld(false,false)
 local lines=w:Render()
 local nextIndex=65 -- exactly 64 outer shadows precede every body
 for i,e in ipairs(expected) do
  local body=lines[nextIndex];local extra=e.tier=='TECH2' and 2 or e.tier=='TECH3' and 4 or 0
  assert(body and math.abs(body.weight-(.27+extra*.06))<1e-8 and body.color:sub(3)==e.color:sub(3),'native body tint/width')
  assert(body.a[1]==e.x and body.a[3]==e.z and body.b[1]==e.x+25 and body.b[3]==e.z,'exact native line endpoints')
  nextIndex=nextIndex+1
  if extra>0 then
   local inner=lines[nextIndex];assert(inner and inner.color:sub(3)=='080c0a' and inner.a==body.a and inner.b==body.b and inner.weight<body.weight,'tier dark inner rail exact center')
   nextIndex=nextIndex+1
   if extra==4 then
    local center=lines[nextIndex];assert(center and center.color==body.color and center.a==body.a and center.b==body.b and center.weight<inner.weight,'third colored rail exact center')
    nextIndex=nextIndex+1
   end
  end
 end
 assert(nextIndex==#lines+1,'no invented return or extra route geometry')
 w.scope:Dispose()
end)
-- CMauiControl copies (not dynamically inherits) the parent's mask; the
-- renderer tests each control separately. A mask of 9 submits in two
-- stages; this host only counts submissions, it does not simulate a GPU.
local function rasterWorld(native)
 local w=World();local a=w:Factory('route',1,{FACTORY=true,STRUCTURE=true,LAND=true,TECH3=true})
 if not native then w.env.UI_DrawLine=nil end
 a.pos={60,0,50}
 a.queue={{type='Patrol',ID=1,position={140,0,140}},{type='Attack',ID=2,position={210,0,165}}}
 w.idle={a};w.flow=true;w.world.viewRight=w:NewView(520)
 w:Start()
 return w,a
end
for _,native in ipairs({false,true}) do
 test('one final pass in both stock views, entire raster is placed before texture, native='..tostring(native),function()
  local w=rasterWorld(native)
  w.noImplicitRect=true
  local left,right=w.world.viewLeft,w.world.viewRight
  assert(left.renderPass==9 and right.renderPass==9)
  for frame=1,8 do
   local gain=1+(frame%3)*.07;local pan=3*frame
   local function project(_,p)return {x=p[1]*gain+pan,y=p[3]*gain-pan} end
   left.Project,right.Project=project,project
   w:Frame(.016);if native then assert(#w:Render()>0,'native route still renders') end
   local markers,body,shadow,white=0,0,0,0
   for _,c in ipairs(w.controls) do
    if c.texture and visible(c) then
     assert(c.renderPass==8,'raster submitted outside final pass')
     local v=c.parent.parent
     assert(v==left or v==right,'external view')
     -- Actual final rectangle and clipped UV range, not a Lua position cache.
     assert(c.Left()>=v.Left() and c.Right()<=v.Right() and c.Top()>=v.Top() and c.Bottom()<=v.Bottom() and c.Width()>0 and c.Height()>0)
     assert(c.uv and c.uv[1]>=0 and c.uv[2]>=0 and c.uv[3]<=1 and c.uv[4]<=1)
     if c.texture:find('terminal.png',1,true) then
      local x=(c.Left()+c.Right())*.5;local y=(c.Top()+c.Bottom())*.5
      assert(math.abs(x-(v.Left()+210*gain+pan))<=1 and math.abs(y-(v.Top()+165*gain-pan))<=1,'terminal left at a prior camera position')
      assert(c.mask=='ffff1010','Attack terminal must stay red')
     end
     if c.texture:find('line-',1,true) then
      local d=c.Depth()-c.parent.Depth()
      if d==2 then body=body+1 elseif d==1 then shadow=shadow+1 elseif d==3 then white=white+1 end
     else markers=markers+1 end
    end
   end
   assert(markers==6 and (native or (body==6 and shadow==6 and white>=2)),'incomplete frame or missing pulse')
   assert(left.renderPass==9 and right.renderPass==9,'must not modify stock world passes')
  end
  w.scope:Dispose()
 end)
end
for _,op in ipairs({'release','replace','other-peer'}) do
 test('no partial frame on '..op..' inside projection; next frame recovers',function()
  local w=World();w.env.UI_DrawLine=nil;local a=w:Factory('a',1)
  a.pos={45,0,60};a.queue={{type='Patrol',ID=1,position={140,0,150}}};w.idle={a}
  if op=='other-peer' then
   local b=w:Factory('b',1);b.pos={50,0,80};b.queue={r(3,180,0,190)};w.idle[2]=b
  end
  w:Start();w:Frame(.016);assert(marker(w,'terminal'),'need a visible starting receipt')
  local fired=false
  w.world.viewLeft.Project=function(_,p)
   if not fired and ((op=='other-peer' and p[1]==180) or (op~='other-peer' and p[1]==140)) then
    fired=true
    if op=='replace' then a.queue={r(4,300,0,320)};w:Beat()
    else w:Sync({ReleaseIds={a=true}}) end
   end
   return {x=p[1],y=p[3]}
  end
  w:Frame(.016);assert(fired,'interleave not exercised')
  assert(gpuCount(w,'marker')==0 and gpuCount(w,'stroke')==0,'obsolete drawable survived invalidated frame')
  w:Frame(.016)
  local m=marker(w,'terminal')
  if op=='release' then assert(not m)
  else
   local x=op=='replace' and 300 or 180
   assert(m and math.abs((m.Left()+m.Right())*.5-x)<=1,'fresh frame failed to recover')
   assert(gpuCount(w,'marker')==2 and #strokes(w)==2,'fresh frame has extra geometry')
  end
  w.scope:Dispose()
 end)
end
-- Both renderer paths must draw the same directed return and preserve
-- the marker roster. A moved or cancelled point updates the return from
-- the next real queue; no shadow, body, marker or extra white line lingers.
for _,native in ipairs({false,true}) do
 test('factory patrol return, exact tier/color, movement and cancellation, native='..tostring(native),function()
  local w=World();local a=w:Factory('p',1,{FACTORY=true,STRUCTURE=true,LAND=true,TECH2=true})
  a.pos={40,0,100};a.queue={r(1,40,0,160),{type='Patrol',ID=2,position={100,0,160}},
   {type='Patrol',ID=3,position={100,0,220}},{type='Patrol',ID=4,position={180,0,160}}}
  if not native then w.env.UI_DrawLine=nil end;w.idle={a};w:Start();w:Frame(.016)
  local function containsReturn(x)
   if native then
    for _,line in ipairs(w:Render()) do
     if line.a[1]==x and line.a[3]==160 and line.b[1]==100 and line.b[3]==160 and line.color:sub(3)=='c792ea' then return true end
    end
   else
    for _,c in ipairs(strokes(w)) do
     if c.texture:find('line-tier2-horizontal.png',1,true) and c.mask=='ffc792ea' and c.Left()==100 and c.Right()==x and math.abs((c.Top()+c.Bottom())*.5-160)<=.5 then return true end
    end
   end
  end
  assert(containsReturn(180) and gpuCount(w,'marker')==5,'missing closing leg or extra marker')
  if not native then assert(#strokes(w)==10) end
  -- Same delivered command ID, but the terminal moved.
  a.queue[4].position[1]=220;w:Beat();w:Frame(.016)
  assert(containsReturn(220) and not containsReturn(180) and gpuCount(w,'marker')==5)
  -- Deleting terminal eliminates the old return; the new last patrol
  -- point is the vertical return and reuses only current drawable space.
  a.queue[4]=nil;w:Beat();w:Frame(.016)
  assert(not containsReturn(220) and gpuCount(w,'marker')==4)
  if not native then assert(#strokes(w)==8) end
  -- With a single terminal patrol point no return and no stale control.
  a.queue[3]=nil;w:Beat();w:Frame(.016)
  assert(gpuCount(w,'marker')==3)
  if not native then assert(#strokes(w)==4) end
  w.scope:Dispose()
 end)
end
for _,native in ipairs({false,true}) do for _,fallback in ipairs({false,true}) do
 test('live style cycles, both views, old receipts retired, native='..tostring(native)..' fallback='..tostring(fallback),function()
  local w=World();local a=w:Factory('p',1,{FACTORY=true,STRUCTURE=true,LAND=true,TECH2=true})
  a.pos={40,0,100};a.queue={r(1,40,0,160),{type='Patrol',ID=2,position={100,0,160}},
   {type='Patrol',ID=3,position={100,0,220}},{type='Patrol',ID=4,position={180,0,160}}}
  if not native then w.env.UI_DrawLine=nil end;if fallback then w.maskFault='missing' end
  w.idle={a};w.flow=true;w.world.viewRight=w:NewView(520);w:Start();w:Frame(.016);w:Render();w:Frame(.016)
  local function alive()
   local controls={}
   for _,c in ipairs(w.controls) do if c.texture and visible(c) then controls[#controls+1]=c end end
   assert(#controls>0);return controls
  end
  local function styleState(ribbon)
   local controls=alive();local bodyCount,markers,glows=0,0,0
   for _,c in ipairs(controls) do
    assert(c.renderPass==8)
    if c.Depth()-c.parent.Depth()==3 then
     assert((c.texture:find('line-ribbon-sheen.png',1,true)~=nil)==ribbon and not c.texture:find('line-glow.png',1,true),'old or unsafe flow texture survived style switch')
     if ribbon and c.texture:find('line-ribbon-sheen.png',1,true) then
      assert(fallback and c.texture:find('/fallback/',1,true) or c.mask=='ffc792ea' or c.mask=='ffe5a1b0','sheen tint follows actual leg')
     end
     glows=glows+1
    elseif c.texture:find('/line-',1,true) then
     assert((c.texture:find('line-ribbon-',1,true)~=nil)==ribbon,'mixed old and new texture families')
     if c.Depth()-c.parent.Depth()==2 then
      bodyCount=bodyCount+1
      -- A distinct, unchanged true patrol return along a horizontal axis.
      if c.Left()==c.parent.parent.Left()+100 and c.Right()==c.parent.parent.Left()+180 then
       assert(c.Height()==(ribbon and 18 or 11),'ribbon wider than minimal; same T2 envelope')
       assert(fallback and c.texture:find('/fallback/patrol/',1,true) or c.mask=='ffc792ea','same patrol hue')
       assert(math.abs((c.Top()+c.Bottom())*.5-160)<=.5)
      end
     end
    else markers=markers+1 end
   end
   assert(markers==10 and glows>0)
   if ribbon or not native then assert(bodyCount==10) else assert(bodyCount==0 and #w:Render()>0) end
   if ribbon then assert(not w.world.viewLeft.Shapes[SHAPE] and not w.world.viewRight.Shapes[SHAPE],'ribbon texture never falls back to native drawline') end
   return controls
  end
  local old=styleState(false)
  assert(w:StyleSubscriberCount()==1)
  w:SetStyle(2)
  for _,c in ipairs(old) do assert(c.dead,'style event did not retire previous raster immediately') end
  for _,v in ipairs({w.world.viewLeft,w.world.viewRight}) do assert(not v.Shapes[SHAPE]) end
  w:Frame(.016);local ribbon=styleState(true)
  w:SetStyle(1)
  for _,c in ipairs(ribbon) do assert(c.dead,'old ribbon raster remained after restore') end
  w:Frame(.016);w:Render();w:Frame(.016);styleState(false)
  -- Invalid stored values read as Minimalism and cannot bind a new
  -- material. Reentrant style change during an old projection must
  -- reject that old frame without poisoning the new style's view.
  local unchanged=alive();w:SetStyle(999);w:Frame(.016)
  assert(not unchanged[1].dead,'invalid style must be safe default, no needless rebuild')
  local fired=false
  w.world.viewLeft.Project=function(_,p)
    if not fired then fired=true;w:SetStyle(2) end
    return {x=p[1],y=p[3]}
  end
  w:Frame(.016);assert(fired);for _,c in ipairs(unchanged) do assert(c.dead) end
  w:Frame(.016);styleState(true)
  w.graph.OnCommandGraphShow(true);w:SetStyle(1);w:Frame(.016);assert(gpuCount(w,'marker')==0 and gpuCount(w,'stroke')==0)
  w.graph.OnCommandGraphShow(false);w:Frame(.016);w:Render();w:Frame(.016);styleState(false)
  w.scope:Dispose();assert(w:StyleSubscriberCount()==0 and gpuCount(w,'marker')==0 and gpuCount(w,'stroke')==0)
 end)
end end
-- Stronger native-shaped oracle: CMauiControl::Destroy sets invalidated
-- and mInvisible (not mIsHidden). CMauiFrame::RenderChildControls can
-- still walk an already-built cached vector and tests IsHidden + pass.
-- Therefore do NOT filter c.dead from this witness.
local function cachedRaster(w)
 local list={}
 for _,c in ipairs(w.controls) do
  if c.texture and visible(c) and c.renderPass==8 then list[#list+1]=c end
 end
 assert(#list>0,'nonvacuous cached renderer')
 return list
end
local function emitted(list)
 local n=0
 for _,c in ipairs(list) do
  if c.visible and c.renderPass==8 and (c.alpha or 1)>0 then n=n+1 end
 end
 return n
end
local function oneScreenFlow()
 local w=World();local a=w:Factory('factory',1)
 a.pos={50,0,50};a.queue={r(1,150,0,50),r(2,240,0,180)};w.idle={a};w.flow=true
 w.env.UI_DrawLine=nil;w:Start();w:Frame(.016)
 return w,a
end
local function flowControl(w)
 for _,c in ipairs(strokes(w)) do
  if c.Depth()-c.parent.Depth()==3 then return c end
 end
end
test('native cached render list cannot submit any old ordinary marker/line or pulse after full style switch',function()
 local w=oneScreenFlow()
 local old=cachedRaster(w);assert(emitted(old)==#old)
 w:SetStyle(2);assert(emitted(old)==0,'deferred-destroy render list still emits prior style')
 for _,c in ipairs(old) do assert(c.dead and not c.visible and c.alpha==0,'old receipt not neutralized and hidden') end
 w:Frame(.016);local ribbon=cachedRaster(w)
 w:SetStyle(1);assert(emitted(ribbon)==0,'old Ribbon layer still appears behind Minimalism')
 w:Frame(.016);assert(marker(w,'terminal'))
 w.scope:Dispose()
end)
test('endpoint changed into intermediate retires old drawable, even when cached before new frame',function()
 local w,a=oneScreenFlow()
 local old=assert(marker(w,'terminal'));local snapshot={old}
 assert(emitted(snapshot)==1)
 a.queue[3]=r(3,350,0,290);w:Beat();w:Frame(.016)
 assert(emitted(snapshot)==0 and old.dead,'old terminal retextured or retained as screen stamp')
 local endpoint=assert(marker(w,'terminal'))
 assert(endpoint~=old and math.abs((endpoint.Left()+endpoint.Right())*.5-350)<=.5)
 -- Same terminal moves without changing command or texture identity.
 a.queue[3].position={420,0,320};w:Beat();w:Frame(.016)
 local moved=assert(marker(w,'terminal'))
 assert(math.abs((moved.Left()+moved.Right())*.5-420)<=.5 and math.abs((moved.Top()+moved.Bottom())*.5-320)<=.5)
 w.scope:Dispose()
end)
for _,what in ipairs({'pulse','terminal'}) do
 test('native stale actual '..what..' bounds repaired even if Lua expected cache unchanged',function()
  local w=oneScreenFlow()
  local c=what=='pulse' and assert(flowControl(w)) or assert(marker(w,'terminal'))
  local expectedRight,expectedBottom=c.Right(),c.Bottom()
  local expectedLeft,expectedTop=c.Left(),c.Top()
  -- Simulated silent native failure: actual draw edges now cover the
  -- whole view, while production's desired geometry has not changed.
  c.Left:SetValue(0);c.Top:SetValue(0);c.Right:SetValue(500);c.Bottom:SetValue(500)
  w:Frame(.016)
  assert(not c.dead,'recoverable layout should not destroy healthy current primitive')
  assert(c.Left()==expectedLeft and c.Top()==expectedTop and c.Right()==expectedRight and c.Bottom()==expectedBottom,
    'native readback must restore the exact four small current edges')
  w.scope:Dispose()
 end)
 test('native swallowed '..what..' edge setter must fail closed instead of drawing oversized bitmap',function()
  local w=oneScreenFlow()
  local c=what=='pulse' and assert(flowControl(w)) or assert(marker(w,'terminal'))
  local old=cachedRaster(w)
  c.Right:SetValue(500);c.Bottom:SetValue(500)
  c.Right.SetValue=function()end;c.Bottom.SetValue=function()end
  w:Frame(.016)
  assert(emitted(old)==0 and c.dead and c.alpha==0,'unsafe native receipt remained eligible for drawing')
  assert(gpuCount(w,'marker')==0 and gpuCount(w,'stroke')==0,'bad receipt did not retire owned whole view')
  local found=false
  for _,m in ipairs(w.warn) do if m:find('unsafe-raster-receipt',1,true) and m:find('native-edges',1,true) then found=true end end
  assert(found,'sanitized native mismatch was not logged')
  -- Quarantine on hard native state failure; do not spin retry on same view.
  w:Frame(.016);assert(gpuCount(w,'marker')==0)
  w.scope:Dispose()
 end)
end
test('unexpected native bitmap dimensions reject stale terminal/texture receipt',function()
 local w=oneScreenFlow()
 local c=assert(marker(w,'terminal'));local cached=cachedRaster(w)
 c.BitmapWidth=function()return 1 end;c.BitmapHeight=function()return 1 end
 w:Frame(.016);assert(emitted(cached)==0 and c.dead)
 local log=false;for _,msg in ipairs(w.warn) do if msg:find('native-texture-size',1,true) then log=true end end
 assert(log,'unexpected placeholder dimensions must be reported')
 w.scope:Dispose()
end)
test('Minimalism never binds the unsafe new white atlas and uses small clipped pulse; Ribbon stays calibrated',function()
 local w=oneScreenFlow()
 local c=assert(flowControl(w))
 assert(c.texture:find('line-',1,true) and not c.texture:find('line-glow.png',1,true))
 assert(c.Width()<=64 and c.Height()<=64 and c.tiled==false and c.alpha<=.70*1.14+.00001)
 w:SetStyle(2);w:Frame(.016)
 c=assert(flowControl(w));assert(c.texture:find('line-ribbon-sheen.png',1,true) and c.tiled==false)
 assert(c.Width()<=320 and c.Height()<=320)
 w.scope:Dispose()
end)
test('cached render list mask also retires when native alpha and hide setters throw',function()
 local w=oneScreenFlow()
 local old=cachedRaster(w);local c=assert(marker(w,'terminal'))
 c.SetAlpha=function()error('native alpha failure')end
 c.Hide=function()error('native hide failure')end
 w:SetStyle(2);assert(emitted(old)==0 and c.renderPass==0 and c.dead,'independent render pass mask did not defend deferred list')
 w:Frame(.016);assert(marker(w,'terminal'));w.scope:Dispose()
end)
test('native alpha cannot be silently stuck bright on a moving primitive',function()
 local w,a=oneScreenFlow()
 local c=assert(marker(w,'terminal'));local old=cachedRaster(w)
 c.SetAlpha=function()end
 a.queue[2].position={290,0,180};w:Beat();w:Frame(.016)
 assert(emitted(old)==0 and c.dead and c.renderPass==0,'native alpha-zero failed but control stayed published')
 w.scope:Dispose()
end)
print('Independent fallback holdout',passed,failed);assert(failed==0)
