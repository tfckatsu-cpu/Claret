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
   __index={Set=function(self,x) self.v=x end,SetValue=function(self,x) self.v=x end}})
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
  function c:SetTexture(v,border) self.textureBorder=border; if w.failTexture and v:find('line-tier1-diagonal',1,true) then error('injected MAUI line texture fault C:/private/user.txt entity 123456') end;self.texture=v;self.uv=nil end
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
local function deadStrokes(w)
 local out={}
 for _,c in ipairs(w.controls) do
  if c.texture and c.texture:find('/line-',1,true) and not c.dead and c.visible and
   (c.mask=='ffff1010' or c.texture:find('/fallback/attack/',1,true)) then assert(c.renderPass==8,'death trace must use only post-glow');out[#out+1]=c end
 end
 return out
end
local function activeMarkers(w)
 local n=0
 for _,c in ipairs(w.controls) do
  if c.texture and (c.texture:find('/origin.png',1,true) or c.texture:find('/step.png',1,true) or c.texture:find('/terminal.png',1,true)) and not c.dead and c.visible then n=n+1 end
 end
 return n
end
local function normalStrokes(w)
 local n=0
 for _,c in ipairs(w.controls) do
  if c.texture and c.texture:find('/line-',1,true) and not c.dead and c.visible and c.mask~='ffff1010' and not c.texture:find('/fallback/attack/',1,true) then n=n+1 end
 end
 return n
end
local function setup(native,visible,maskFault)
 local w=World()
 w.env.IsDestroyed=function(u) return not u or u.deadControl==true or (u.children~=nil and u.dead==true) end
 if not native then w.env.UI_DrawLine=nil end
 w.maskFault=maskFault
 local factory=w:Factory('factory',1,{FACTORY=true,STRUCTURE=true,LAND=true,TECH2=true})
 factory.pos={30,0,40};factory.queue={r(1,150,0,40),r(2,270,0,120)}
 w.idle={factory}
 if visible==false then w.world.viewLeft.Project=function()return {x=10000,y=10000}end end
 w:Start();w:Frame(.15);w:Render();w:Frame(.016)
 if visible~=false then assert(activeMarkers(w)==3,'live route absent');if native then assert(#w:Render()>0) else assert(normalStrokes(w)>0)end end
 return w,factory
end
local function death(w,f,route)
 f.dead=true
 if route=='beat' then w:Beat() elseif route=='release' then w:Sync({ReleaseIds={[f.id]=true}}) end
 w:Frame(.016)
end
local function expire(w)
 for i=1,30 do w:Frame(.016) end
 assert(#deadStrokes(w)==0 and activeMarkers(w)==0 and normalStrokes(w)==0,'expired route pixels remain')
end
local passed=0
local function test(name,fn) local ok,err=pcall(fn);if not ok then error(name..': '..tostring(err))end;passed=passed+1;print('PASS '..name) end
for _,native in ipairs({false,true}) do
 local backend=native and 'native' or 'screen'
 for _,route in ipairs({'beat','release','frame'}) do
  test(backend..' '..route..' exact own confirmed death',function()
   local w,f=setup(native);death(w,f,route)
   local lines=deadStrokes(w);assert(#lines==2,'expected two red retracted legs, got '..#lines)
   assert(activeMarkers(w)==0 and normalStrokes(w)==0 and #w:Render()==0,'normal route remains')
   assert(lines[1].alpha>0 and lines[1].alpha<.7 and lines[1].passive,'opacity and click-through')
   local width=lines[1].Width();w:Frame(.08);assert(deadStrokes(w)[1].Width()<width,'retraction not following old exact leg')
   w:Sync({ReleaseIds={[f.id]=true}});w:Beat();expire(w);w.scope:Dispose()
  end)
 end
 for _,mode in ipairs({'releaseAlive','destroyed','missing','foreign','reused','focus','graph','hud','view','empty','disabled','retired','offscreen','unknown'}) do
  test(backend..' no effect '..mode,function()
   local w,f=setup(native,mode~='offscreen')
   if mode=='releaseAlive' then w:Sync({ReleaseIds={[f.id]=true}});w:Frame(.016)
   elseif mode=='destroyed' then f.deadControl=true;death(w,f,'beat')
   elseif mode=='missing' then w.units[f.id]=nil;death(w,f,'beat')
   elseif mode=='foreign' then f.army=2;death(w,f,'beat')
   elseif mode=='reused' then w:Factory(f.id,1);death(w,f,'beat')
   elseif mode=='focus' then w.focus=2;w:Sync({FocusArmyChanged={old=1,new=2}});death(w,f,'beat')
   elseif mode=='graph' then w.graph.OnCommandGraphShow(true);death(w,f,'beat');w.graph.OnCommandGraphShow(false);w:Frame(.15)
   elseif mode=='hud' then w.game.gameUIHidden=true;death(w,f,'beat')
   elseif mode=='view' then w.world.viewLeft=w:NewView(100);death(w,f,'beat')
   elseif mode=='empty' then f.queue={};w:Beat();w:Frame(.016);death(w,f,'beat')
   elseif mode=='unknown' then f.fault=true;w:Beat();w:Frame(.016);death(w,f,'beat')
   elseif mode=='disabled' then w.controlWanted(false);death(w,f,'beat')
   elseif mode=='retired' then w.scope:Dispose();death(w,f,'beat')
   else death(w,f,'beat')end
   assert(#deadStrokes(w)==0,'false death effect');w.scope:Dispose()
  end)
 end
 test(backend..' active death cut immediately by graph',function()
  local w,f=setup(native);death(w,f,'beat');local old=deadStrokes(w);assert(#old==2);w.graph.OnCommandGraphShow(true);assert(#deadStrokes(w)==0 and old[1].dead and old[1].alpha==0);w.graph.OnCommandGraphShow(false);w:Frame(.15);assert(#deadStrokes(w)==0);w.scope:Dispose()
 end)
 for _,change in ipairs({'pan','zoom','viewport','scale'}) do
  test(backend..' old red camera footprint retired on '..change,function()
   local w,f=setup(native);death(w,f,'beat');local old=deadStrokes(w);assert(#old==2)
   -- Inject a deferred stale native footprint: only alpha-zero or actual
   -- destruction can remove it. Merely updating geometry is not evidence.
   for _,c in ipairs(old) do
    c.staleFootprint=true;local alpha,destroy=c.SetAlpha,c.Destroy
    function c:SetAlpha(v) if v==0 then self.staleFootprint=false end;alpha(self,v) end
    function c:Destroy() assert(self.alpha==0 and not self.staleFootprint,'old red receipt was not neutralized');destroy(self) end
   end
   local view=w.world.viewLeft
   if change=='pan' then view.Project=function(_,p)return {x=p[1]+13,y=p[3]-5}end
   elseif change=='zoom' then view.Project=function(_,p)return {x=p[1]*1.3,y=p[3]*1.3}end
   elseif change=='viewport' then view.Left:Set(10)
   else w.scale=1.25 end
   w:Frame(.016);assert(#deadStrokes(w)==0,'obsolete effect retained after camera change')
   for _,c in ipairs(old) do assert(c.dead and c.alpha==0 and not c.staleFootprint) end
   w.scope:Dispose()
  end)
 end
 test(backend..' failed zero-alpha must still destroy red controls',function()
  local w,f=setup(native);death(w,f,'beat');local old=deadStrokes(w);assert(#old==2)
  for _,c in ipairs(old) do local alpha=c.SetAlpha;function c:SetAlpha(v) if v==0 then error('optional alpha failure') end;alpha(self,v) end end
  w.graph.OnCommandGraphShow(true);for _,c in ipairs(old) do assert(c.dead) end;assert(#deadStrokes(w)==0);w.scope:Dispose()
 end)
 test(backend..' ReleaseIds death expires with no later beat',function()
  local w,f=setup(native);death(w,f,'release');assert(#deadStrokes(w)==2);expire(w);assert(not w.driver.frame,'idle driver left behind without next sim beat');w.scope:Dispose()
 end)
end
test('native reentrant centerline cannot credit unseen replacement geometry',function()
 local w,f=setup(true)
 local old=w.env.UI_DrawLine;local changed=false
 w.env.UI_DrawLine=function(a,b,color,weight)
  old(a,b,color,weight)
  if not changed and color:sub(3)=='e5a1b0' then
   changed=true;f.queue={r(3,180,0,180)};w:Beat()
  end
 end
 w:Render();assert(changed,'fixture failed to enter actual native colored line callback')
 w:Frame(.016) -- New markers, but no actual completed native line for new geometry.
 death(w,f,'beat');assert(#deadStrokes(w)==0,'replacement geometry incorrectly got old line receipt')
 w.scope:Dispose()
end)
test('screen no tint uses existing baked red mask',function()
 local w,f=setup(false,true,'missing');death(w,f,'beat');local lines=deadStrokes(w);assert(#lines==2 and lines[1].texture:find('/fallback/attack/',1,true));expire(w);w.scope:Dispose()
end)
for _,native in ipairs({false,true}) do
 test('confirmed death retains one actual patrol return, native='..tostring(native),function()
  local w,f=setup(native)
  f.queue={{type='Move',ID=1,position={60,0,40}},{type='Patrol',ID=2,position={100,0,40}},
   {type='Patrol',ID=3,position={100,0,130}},{type='Patrol',ID=4,position={200,0,40}}}
  w:Beat();w:Frame(.016);w:Render();w:Frame(.016)
  assert(activeMarkers(w)==5)
  death(w,f,'beat');local lines=deadStrokes(w);assert(#lines==5 and activeMarkers(w)==0)
  local closure=lines[5]
  assert(closure.Right()==200 and closure.Left()>100 and closure.Left()<150 and math.abs((closure.Top()+closure.Bottom())*.5-40)<=.5,'death copied old return edge or directed retraction incorrectly')
  expire(w);w.scope:Dispose()
 end)
end
print('PASS actual runtime death '..passed..' groups')
