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
 local w={visuals={},whiteFootprints={},retiredGlints={},glintCreated={},cameraRevision=0,flow=true,time=0,scale=1,shift=false,focus=1,replay=false,observer=false,selected={},idle={},units={},controls={},lines={},sync={},observers={},beats={},warn={},faults={},scope={clean={},alive=true}}
 local env=setmetatable({},{__index=_G})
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
  function c:Destroy() if self.dead then return end;if self.texture and self.texture:find('line-',1,true) and self.parent and self.Depth()-self.parent.Depth()==3 then w.retiredGlints[#w.retiredGlints+1]=self.alpha or -1 end;self.dead=true;w.visuals[self]=nil;w.whiteFootprints[self]=nil;for _,p in ipairs(self.children) do p:Destroy() end;if self.OnDestroy then self:OnDestroy() end end
  function c:Hide() self.visible=false;if w.recursiveHide then for _,child in ipairs(self.children) do if not child.dead then child:Hide() end end end end
  function c:Show() self.visible=true;if w.recursiveHide then for _,child in ipairs(self.children) do if not child.dead then child:Show() end end end end
  function c:SetDropShadow() end
  function c:SetColor() end
  function c:SetColorMask() end
  mockBitmapReceipt(c)
  function c:SetTexture(v,border) self.textureBorder=border; self.texture=v;w.visuals[self]=true end
  function c:SetUV(...) self.uv={...} end
  function c:SetAlpha(v) if w.failZero and v==0 then error('injected alpha failure') end;self.alpha=v end
  function c:SetSolidColor(v) self.solid=v;w.visuals[self]=true end
  function c:SetText(s) self.text=s;if s~='' and s~=' ' then w.visuals[self]=true end end
  function c:SetClipToWidth(v) self.clip=v end
  function c:SetFont(name,size) self.fontCalls=(self.fontCalls or 0)+1;self.font=size;self.Height:Set(math.floor(size*w.scale)) end
  function c:GetStringAdvance(s) self.measureCalls=(self.measureCalls or 0)+1;return string.len(s)*5*w.scale end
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
 env.GetSystemTimeSeconds=function() return w.time end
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
 local opts={opacity=opt(70),width=opt(2),numbers={Get=function()error('legacy numbers must not be read')end},flow={Get=function() return w.flow end}}
 local theme={Colors={accentText='ffffffff',canvas='ff000000',text='ffffffff',hudValue='ff000000',muted='ff000000',warning='ff000000'},
 Metrics={caption=12},Fonts={body='Arial'}}
 local language={Text=function(key) return key:find('unknown',1,true) and 'unknown %d' or '%d' end}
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


-- Native symptom model: on a live rapidly moving white stroke, the previous
-- screen-space draw footprint can persist until its owning control is destroyed.
-- This is stronger than ordinary MAUI geometry; not a claim about exact engine internals.
local function glint(c)
 return c.texture and c.texture:find('line-',1,true) and c.parent and c.Depth()-c.parent.Depth()==3
end
local function snap(w)
 for c in pairs(w.visuals) do
  if glint(c) then
   local uv=c.uv or {}
   local key=string.format('%.8f:%.8f:%.8f:%.8f:%.8f:%.8f:%.8f:%.8f',c.Left(),c.Top(),c.Width(),c.Height(),uv[1] or 0,uv[2] or 0,uv[3] or 0,uv[4] or 0)
   local old=w.whiteFootprints[c]
   assert(not old or old.revision==w.cameraRevision,'old camera footprint remains registered on reused glint control')
   w.whiteFootprints[c]={revision=w.cameraRevision,key=key}
   w.glintCreated[c]=true
  end
 end
 local count=0
 for c in pairs(w.whiteFootprints) do
  assert(w.visuals[c],'obsolete white footprint survived physical destruction');count=count+1
 end
 return count
end
local function liveWhite(w)
 local n=0;for c in pairs(w.visuals) do if glint(c) then n=n+1 end end;return n
end
local function setup()
 local w=World();local a=w:Factory('a',1)
 a.pos={40,0,40};a.queue={r(1,140,0,40),r(2,140,0,140)};w.idle={a}
 w.env.UI_DrawLine=nil;w.time=.25;w:Start();w:Frame()
 assert(snap(w)==1 and liveWhite(w)==1,'first glint absent')
 return w,a
end

local function count(t)local n=0;for _ in pairs(t) do n=n+1 end;return n end
local function retiredZero(w) for _,a in ipairs(w.retiredGlints) do assert(a==0,'retired glint remained bright') end end
test('stationary camera 120 animation frames keep bounded pooled white strokes and alpha-only reuse',function()
 local w,a=setup()
 local base={};for c in pairs(w.visuals) do if c.texture and not glint(c) then base[c]=true end end
 -- Cross first-leg/corner/second-leg, continue animation without changing camera.
 for i=1,120 do
  w.time=.25+i/60;w:Frame();local n=snap(w);assert(n>=1 and n<=2)
 end
 assert(count(w.glintCreated)<=8,'stationary pulse recreated controls every frame: '..count(w.glintCreated))
 for c in pairs(base) do assert(w.visuals[c],'stationary flow recreated base visuals') end
 w.time=.95;w:Frame();assert(snap(w)==1)
 local fading=next(w.whiteFootprints);local beforeAlpha=fading.alpha
 w.game.gameUIHidden=true;w:Frame(.075);assert(snap(w)==1 and w.whiteFootprints[fading] and fading.alpha<beforeAlpha and fading.alpha>0)
 w:Frame(.075);assert(snap(w)==0)
 w.game.gameUIHidden=false;w:Beat();w:Frame();assert(snap(w)==1)
 w.scope:Dispose();retiredZero(w)
end)
test('frozen pulse time + camera pan/zoom retires prior camera only, base remains pooled',function()
 local w,a=setup()
 w.time=103/222*1.65-.13;w:Frame();assert(snap(w)==2,'actual corner pulse two legs')
 local base={};for c in pairs(w.visuals) do if c.texture and not glint(c) then base[c]=true end end
 local before={};for c in pairs(w.whiteFootprints) do before[c]=true end
 w.cameraRevision=1
 w.world.viewLeft.Project=function(_,p) return {x=p[1]+35,y=p[3]+30} end
 w:Frame();assert(snap(w)==2)
 for c in pairs(before) do assert(c.dead,'old camera glint not retired') end
 for c in pairs(base) do assert(w.visuals[c],'camera motion recreated non-white base/point') end
 local stable={};for c in pairs(w.whiteFootprints) do stable[c]=true end
 w:Frame();assert(snap(w)==2);for c in pairs(stable) do assert(w.whiteFootprints[c],'same camera/time unnecessarily recreated glint') end
 w.cameraRevision=2
 w.world.viewLeft.Project=function(_,p) return {x=p[1]*1.3+35,y=p[3]*1.3+30} end
 w:Frame();assert(snap(w)==2)
 w.scope:Dispose();retiredZero(w)
end)
test('projected nil/viewport and scale change invalidate old white camera receipt',function()
 local w,a=setup()
 w.cameraRevision=1;w.world.viewLeft.Width:Set(480);w:Frame();assert(snap(w)==1)
 w.cameraRevision=2;w.scale=1.25;w:Frame();assert(snap(w)==1)
 w.cameraRevision=3
 w.world.viewLeft.Project=function(_,p)
  if p[1]==140 and p[3]==140 then return nil end
  return {x=p[1],y=p[3]}
 end
 w:Frame();assert(snap(w)==1,'native pulse itself remains valid; changed nil route anchor retires previous camera receipt')
 w.scope:Dispose();retiredZero(w)
end)
test('flow off, fresh flow, unsupported queue, empty, death, graph precedence',function()
 local w,a=setup()
 w.flow=false;w:Frame();assert(snap(w)==0)
 w.flow=true;w.time=.25;w:Frame();assert(snap(w)==1)
 a.queue={{ID=5,type='Guard',position={300,0,300}}};w:Beat();w:Frame();assert(snap(w)==0)
 a.queue={r(1,140,0,40),r(2,140,0,140)};w:Beat();w:Frame();assert(snap(w)==1)
 a.queue={};w:Beat();w:Frame();assert(snap(w)==0)
 a.queue={r(1,140,0,40),r(2,140,0,140)};w:Beat();w:Frame();assert(snap(w)==1)
 w.shift=true;w:Frame();assert(snap(w)==0)
 w.shift=false;w:Frame();assert(snap(w)==1)
 a.dead=true;w:Frame();assert(snap(w)==0)
 w.scope:Dispose();retiredZero(w)
end)
test('fractional camera change (diagonal UV) replaces glint despite identical rounded bounds',function()
 local w=World();local a=w:Factory('a',1)
 a.pos={40,0,40};a.queue={r(1,140,0,140)};w.idle={a};w.env.UI_DrawLine=nil
 w.time=.25;w:Start();w:Frame();assert(snap(w)==1)
 local old=next(w.whiteFootprints);local x,y,ww,hh=old.Left(),old.Top(),old.Width(),old.Height();local oldU=old.uv[1]
 w.cameraRevision=1
 w.world.viewLeft.Project=function(_,p) return {x=p[1]+.0001,y=p[3]} end
 w:Frame();assert(snap(w)==1)
 local current=next(w.whiteFootprints)
 assert(current~=old and old.dead,'fractional camera change retained old glint')
 assert(current.Left()==x and current.Top()==y and current.Width()==ww and current.Height()==hh,'fixture expected identical rounded bounds')
 assert(current.uv[1]~=oldU,'fixture expected actual UV change')
 w.scope:Dispose();retiredZero(w)
end)
test('native projection reentry replacing queue geometry cannot publish stale glint receipt',function()
 local w,a=setup()
 local fired=false
 w.world.viewLeft.Project=function(_,p)
  if not fired and p[1]>40 and p[1]<140 then
   fired=true;a.queue={r(1,240,0,40),r(2,240,0,140)};w:Beat()
  end
  return {x=p[1],y=p[3]}
 end
 w.time=.30;w:Frame();assert(fired and snap(w)==0,'obsolete glint published after queue change in projection')
 w:Frame();assert(snap(w)==1,'fresh new geometry glint missing')
 w.scope:Dispose();retiredZero(w)
end)

test('multi-route stationary pulses use independent per-record owners, bounded creation',function()
 local w=World();local units={}
 for i=1,8 do
  local a=w:Factory(tostring(i),1);a.pos={40,0,20+i*40};a.queue={r(i,140,0,20+i*40),r(i+8,140,0,35+i*40)}
  units[i]=a
 end
 w.idle=units;w.env.UI_DrawLine=nil;w.time=.25;w:Start();w:Frame();snap(w)
 for i=1,120 do w.time=.25+i/60;w:Frame();assert(snap(w)<=16) end
 assert(count(w.glintCreated)<=64,'stationary multi-route churn: '..count(w.glintCreated))
 -- Pick a visible first route glint at a frozen time, then retire only first
 -- factory. Unrelated visible glints must retain exact physical handles.
 w.time=.25;w:Frame();snap(w)
 local others={};local first=units[1];local y=first.pos[3]
 for c in pairs(w.whiteFootprints) do if c.Top()>y+25 then others[c]=true end end
 assert(count(others)>0)
 first.dead=true;w:Frame();snap(w)
 for c in pairs(others) do assert(w.whiteFootprints[c],'unrelated glint recreated when another record retired') end
 w.scope:Dispose();retiredZero(w)
end)
test('equal screen footprint from a different native queue receipt retires prior glint',function()
 local w,a=setup();local old=next(w.whiteFootprints)
 a.queue={r(51,140,0,40),r(52,140,0,140)};w:Beat();w:Frame()
 assert(snap(w)==1 and old.dead,'new actual command identities must not keep prior native glow receipt')
 w.scope:Dispose();retiredZero(w)
end)
test('alpha neutralization failure cannot prevent actual white control destruction',function()
 local w=setup();local old=next(w.whiteFootprints)
 w.failZero=true;w.flow=false;w:Frame()
 assert(old.dead and liveWhite(w)==0,'Destroy still called after optional SetAlpha failure')
 w.failZero=false;w.scope:Dispose()
end)
test('do not draw a standalone white pulse if its actual base leg cannot project',function()
 local w=setup();w.cameraRevision=1
 w.world.viewLeft.Project=function(_,p)
  if p[1]==40 and p[3]==40 then return nil end
  return {x=p[1],y=p[3]}
 end
 w:Frame();assert(snap(w)==0,'intermediate pulse projected but true first-leg anchor missing')
 w.time=.95;w:Frame();assert(snap(w)==1,'unrelated valid second leg still has flow')
 w.scope:Dispose();retiredZero(w)
end)
test('route geometry changed during marker projection never supplies a stale glow path receipt',function()
 local w,a=setup();local fired=false
 w.world.viewLeft.Project=function(_,p)
  if not fired then fired=true;a.queue={r(4,240,0,40),r(5,240,0,140)};w:Beat() end
  return {x=p[1],y=p[3]}
 end
 w:Frame();assert(fired and snap(w)==0,'glow used marker projection captured before geometry change')
 w.world.viewLeft.Project=function(_,p)return{x=p[1],y=p[3]}end
 w:Frame();assert(snap(w)==1,'fresh geometry glow restored')
 w.scope:Dispose();retiredZero(w)
end)
local function measureDense(moving)
 local w=World()
 for i=1,192 do
  local f=w:Factory('factory'..i,1)
  local x,z=20+(i%12)*18,20+math.floor((i-1)/12)*23
  f.pos={x,0,z};f.queue={r(1,x+55,0,z+8)};w.idle[#w.idle+1]=f
 end
 w.env.UI_DrawLine=nil;w.time=.25;w:Start();w:Frame()
 local base,previous={},{}
 for c in pairs(w.visuals) do if glint(c) then previous[c]=true else base[c]=true end end
 local created,destroyed,peak,maxCreate,maxDestroy=0,0,liveWhite(w),0,0
 local shift=0
 w.world.viewLeft.Project=function(_,p)return{x=p[1]+shift,y=p[3]+shift*.35}end
 for frame=1,120 do
  shift=moving and frame*.2 or 0
  if moving then w.cameraRevision=frame end
  w.time=1+frame/60;w:Frame();snap(w)
  local current={};local new,old,count=0,0,0
  for c in pairs(w.visuals) do if glint(c) then current[c]=true;count=count+1;if not previous[c] then new=new+1 end end end
  for c in pairs(previous) do if not current[c] then old=old+1 end end
  for c in pairs(base) do assert(w.visuals[c],'ordinary base/point control recreated in dense motion') end
  assert(count<=192 and new<=192 and old<=192,'one-leg admitted route glow allocation bound')
  created,destroyed=created+new,destroyed+old
  peak=math.max(peak,count);maxCreate=math.max(maxCreate,new);maxDestroy=math.max(maxDestroy,old)
  previous=current
 end
 if not moving then assert(created==0 and destroyed==0,'steady stationary animation allocated unnecessary glint controls') end
 local allocated=#w.controls;w:Frame();assert(#w.controls==allocated,'identical frozen frame allocates zero')
 for c in pairs(previous) do assert(w.visuals[c],'identical frozen glow receipt reused') end
 print(string.format('DENSE GLINT 192 routes/120 frames %s: new=%d retired=%d peak-live=%d max-new/frame=%d max-retired/frame=%d frozen-new=0 base-stable=%d',moving and 'pan' or 'static',created,destroyed,peak,maxCreate,maxDestroy,count(base)))
 if not moving then
  -- Sweep a full pulse lifetime in the same stationary camera. A missing
  -- piece may be retired/reborn but cannot shift another route's control.
  local existing={}
  for c in pairs(w.visuals) do if glint(c) then existing[c._rallyGlintItem.record]=c end end
  local births,deaths=0,0
  for frame=1,80 do
   w.time=3+frame*.1;w:Frame();snap(w)
   local now={}
   for c in pairs(w.visuals) do if glint(c) then
    local record=c._rallyGlintItem.record
    if existing[record] then assert(existing[record]==c,'another pulse exit shifted stable glint ownership') else births=births+1 end
    now[record]=c
   end end
   for record in pairs(existing) do if not now[record] then deaths=deaths+1 end end
   existing=now
  end
  print(string.format('DENSE stationary lifetime sweep 80 frames: actual pulse births=%d deaths=%d; no survivor recreation',births,deaths))
 end
 w.scope:Dispose();assert(liveWhite(w)==0);retiredZero(w)
end
test('maximum admitted routes, static vs moving camera allocation receipts',function()
 measureDense(false)
 measureDense(true)
end)
test('dense patrol glint allocation is bounded by two lanes, base is stable',function()
 local w=World()
 for i=1,76 do
  local a=w:Factory(tostring(i),1)
  local x,z=22+((i-1)%9)*43,22+math.floor((i-1)/9)*42
  a.pos={x,0,z};a.queue={r(1,x+10,0,z+4),{type='Patrol',ID=2,position={x+21,0,z+4}},
   {type='Patrol',ID=3,position={x+31,0,z+14}},{type='Patrol',ID=4,position={x+21,0,z+25}}}
  w.idle[#w.idle+1]=a
 end
 w.env.UI_DrawLine=nil;w.time=.25;w:Start();w:Frame();snap(w)
 local base={};for c in pairs(w.visuals) do if c.texture and not glint(c) then base[c]=true end end
 local countBase=count(base);assert(countBase==380+760,'whole routes correctly admitted')
 local peak,births,retired=0,0,0
 local previous={}
 for c in pairs(w.whiteFootprints) do previous[c]=true end
 for i=1,120 do
  w.time=.25+i/60;w.cameraRevision=i
  w.world.viewLeft.Project=function(_,p)return{x=p[1]+i*.08,y=p[3]+i*.04}end
  w:Frame();local n=snap(w);assert(n<=4*76)
  local current={};for c in pairs(w.whiteFootprints) do current[c]=true;if not previous[c] then births=births+1 end end
  for c in pairs(previous) do if not current[c] then retired=retired+1 end end
  previous=current;peak=math.max(peak,n)
  for c in pairs(base) do assert(w.visuals[c],'ordinary patrol route recreated on camera pan') end
 end
 local allocated=#w.controls;w:Frame();snap(w);assert(#w.controls==allocated,'frozen camera/time must not allocate')
 print(string.format('DENSE PATROL 76 routes/120 frames: born=%d retired=%d peak=%d base-stable=%d frozen-new=0',births,retired,peak,countBase))
 w.scope:Dispose();assert(liveWhite(w)==0);retiredZero(w)
end)
print('Native-shaped camera-only white receipt',passed,failed);assert(failed==0)
