-- Automatic visibility contract over actual State, View, Index, hook and
-- ClaretCore Lifecycle bodies. Renderer/control/camera and native input are
-- deterministic stand-ins; no game, display settings or external writes.
-- From repo root: texlua Experimental/ClaretReclaim/tests/auto-presentation.lua
-- Optional arg[1] product dir, arg[2] Lifecycle.lua path, arg[3] 'baseline'.
local product=arg[1] or 'Experimental/ClaretReclaim/ClaretReclaim'
local lifecycle=arg[2] or 'mods/ClaretCore/modules/Lifecycle.lua'
local baseline=arg[3]=='baseline'
local total,failed=0,0
local function case(label,f)
 local ok,e=pcall(f);total=total+1;if not ok then failed=failed+1 end
 print((ok and 'PASS ' or 'FAIL ')..label..(ok and '' or (': '..tostring(e))))
end
local function eq(got,expected,msg) assert(got==expected,msg..': got '..tostring(got)..', expected '..tostring(expected)) end
local function contains(txt,s,msg) assert(string.find(txt or '',s,1,true),msg..': '..tostring(txt)) end
local function make()
 local f={mouse={-100,-100},counter={},controls={},cameras={},raw={},rect={0,0,500,500},fr=0}
 local function inc(key) f.counter[key]=(f.counter[key] or 0)+1 end
 local function prop(v)
  local p={v=v};function p:Set(value) self.v=value;inc('writes') end;p.SetFunction,p.SetValue=p.Set,p.Set
  return setmetatable(p,{__call=function(self) if type(self.v)=='function' then return self.v() end;return self.v end})
 end
 local function control(kind,parent)
  local c={kind=kind,kids={},parent=parent,txt='',font=11};f.controls[#f.controls+1]=c;if parent then parent.kids[#parent.kids+1]=c end
  c.Left,c.Top,c.Width,c.Height,c.Depth=prop(0),prop(0),prop(1),prop(1),prop(0)
  c.Right=prop(function() return c.Left()+c.Width() end);c.Bottom=prop(function()return c.Top()+c.Height()end)
  function c:SetText(s) self.txt=s;inc('writes');inc('text') end
  function c:SetFont(name,n) self.face=name;self.font=n;self.Height:Set(math.floor(n*f.layout.GetPixelScaleFactor()));inc('font') end
  function c:GetStringAdvance(s) inc('measure');return #s*self.font*.5*f.layout.GetPixelScaleFactor() end
  function c:SetDropShadow(enabled) inc('writes') end
  function c:SetColor(col) self.color=col;inc('writes') end;c.SetSolidColor=c.SetColor;c.SetColorMask=c.SetColor
  function c:SetTexture(path) self.texture=path;inc('textures');inc('writes') end;c.SetNewTexture=c.SetTexture
  function c:SetUV(u0,v0,u1,v1) self.uv={u0,v0,u1,v1};inc('uv');inc('writes') end
  function c:DisableHitTest() self.transparent=true end
  function c:SetClipToWidth(on) self.clip=on end
  function c:IsHidden() return self.hidden or (self.parent and self.parent:IsHidden()) or false end
  function c:Show() self.hidden=false;inc('writes') end;function c:Hide() self.hidden=true;inc('writes') end
  function c:SetNeedsFrameUpdate(on) self.enabled=on end
  function c:Destroy()if self.dead then return end;self.dead=true;if self.OnDestroy then self:OnDestroy()end;for _,p in ipairs(self.kids)do p:Destroy()end end
  return c
 end
 local tableLib=setmetatable({getn=function(t)return #t end},{__index=table});local mathLib=setmetatable({mod=math.fmod},{__index=math})
 local gl=setmetatable({table=tableLib,math=mathLib,__language='us',WARN=function(s) inc('warn') end,IsDestroyed=function(e)return e.dead end,Vector2=function(x,y)return{x,y}end,Vector=function(x,y,z)return{x,y,z}end,
  GetMouseScreenPos=function()return f.mouse end}, {__index=_G});gl._G=gl
 f.layout={factor=1.25};function f.layout.GetPixelScaleFactor()return f.layout.factor end;function f.layout.ScaleNumber(n)return math.floor(n*f.layout.factor) end
 function f.layout.FillParent(c,p)c.Left:Set(p.Left);c.Top:Set(p.Top);c.Right:Set(p.Right);c.Bottom:Set(p.Bottom)end
 function f.layout.AtLeftTopIn(c,p,x,y)c.Left:Set(function()return p.Left()+f.layout.ScaleNumber(x or 0)end);c.Top:Set(function()return p.Top()+f.layout.ScaleNumber(y or 0)end)end
 function f.layout.Below(c,p,n)c.Left:Set(p.Left);c.Top:Set(function()return p.Bottom()+f.layout.ScaleNumber(n or 0)end)end
 function f.layout.SetDimensions(c,w,h)c.Width:Set(f.layout.ScaleNumber(w));c.Height:Set(f.layout.ScaleNumber(h))end
 local supplied={['/lua/maui/bitmap.lua']={Bitmap=function(p,s)local c=control('bitmap',p);if s then c:SetTexture(s)end;return c end},
   ['/lua/maui/group.lua']={Group=function(p)return control('group',p)end},['/lua/maui/layouthelpers.lua']=f.layout,
   ['/lua/ui/uiutil.lua']={UIFile=function(p)inc('UIFile');return '/stock-ui'..p end,bodyFont='Nunito',CreateText=function(p,s,n,font)local c=control('text',p);c:SetText(s);c:SetFont(font,n);return c end}}
 local modules={}; gl.import=function(path)
  if supplied[path] then return supplied[path]end
  if modules[path] then return modules[path]end
  local file=assert(path:match('^/mods/ClaretReclaim/(.-%.lua)$'),path);local env=setmetatable({}, {__index=gl});env.getfenv=function()return env end
  assert(loadfile(product..'/'..file,'t',env))();modules[path]=env;return env
 end
 f.module=gl.import('/mods/ClaretReclaim/modules/View.lua');f.api=gl.import('/mods/ClaretReclaim/modules/Index.lua');f.index=f.api.New()
 local settings=gl.import('/mods/ClaretReclaim/modules/Settings.lua')
 local C={hudMass='ff97fd65',warning='fff0b64d',danger='fff06b7a',text='ffe8e8e6',muted='ff929394',hudValue='ffffffff',success='ff99bd69',hudEnergy='ffffd426',hudDamage='ffff676d',surface='ff141416',border='ff343638',raised='ff1b1b20',accentText='ffe5a1b0'}
 f.opts={version=1,claret_exact_probe=1,claret_exact_command=1,claret_exact_font=11,claret_exact_markers=32,claret_exact_min=0,
 theme={Colors=C,Fonts={body='Nunito',heading='Nunito SemiBold'},Metrics={caption=12,secondaryText=14,label=13,text=16}}}
 f.opts.text=function(key)return assert(settings.Strings.en[key],key)end
 local oldQuery=f.api.Query;f.api.Query=function(...) inc('queries'); return oldQuery(...) end
 local oldAffected=f.api.Affects;f.api.Affects=function(...) inc('affects');return oldAffected(...) end
 function f.set(k,val)f.opts[k]=val;f.opts.version=f.opts.version+1 end
 gl.GetCamera=function(n) return f.cameras[n] end
 function f.world(name,l,t,w,h,pan)
  local c=control('world');c.Left:Set(l);c.Top:Set(t);c.Width:Set(w);c.Height:Set(h);c.cx,c.cz,c.zoom,c.theta,c.pitch=pan or 200,200,1,0,.4;c._cameraName=name
  local camera={};function camera:SaveSettings()inc('capture');return {Zoom=1/c.zoom,Pitch=c.pitch,Heading=c.theta,Focus={c.cx,0,c.cz}}end
  function camera:GetFocusPosition() return {c.cx,0,c.cz}end;function camera:GetZoom()return 1/c.zoom end
  function camera:GetTargetZoom()return 0.12345 end;function camera:GetName()return name end
  c.Camera=camera;f.cameras[name]=camera
  function c:screen(pos,flat)
   local cos,sin=math.cos(self.theta),math.sin(self.theta);local dx,dz=pos[1]-self.cx,pos[3]-self.cz
   return self.Width()/2+self.zoom*(cos*dx-sin*dz),self.Height()/2+self.zoom*(sin*dx+cos*dz-(flat and 0 or self.pitch*pos[2]))
  end
  function c:Project(p) inc('single');if self.missingCamera then return nil end;local x,y=self:screen(p);return {x=x,y=y,[1]=x,[2]=y} end
  function c:ProjectMultiple(points)
   inc('batch');if self.missingCamera then return end
   local out={};for i,world in pairs(points)do inc('projected');local x,y=self:screen(world);out[i]={x,y} end;return out
  end
  local function ground(px,py)
   local sx=(px-c.Left()-c.Width()/2)/c.zoom;local sy=(py-c.Top()-c.Height()/2)/c.zoom;local cos,sin=math.cos(c.theta),math.sin(c.theta)
   return {c.cx+cos*sx+sin*sy,0,c.cz-sin*sx+cos*sy}
  end
  c.ground=ground;return c
 end
 gl.UnProject=function(w,p)inc('unproject');if w.invalid then return nil end;return w.ground(p[1],p[2])end
 f.a=f.world('WorldCamera',60,25,390,300,200);f.b=f.world('WorldCamera2',470,63,315,285,240)
 function f.apply(t)for id,p in pairs(t) do if p==false then f.raw[id]=nil else f.raw[id]={id=id,mass=p.mass,position={p.position[1],p.position[2],p.position[3]}}end end;f.native.UpdateReclaim(t)end
 function f.step(dt)f.fr=f.fr+1;local driver=f.root.kids[1];if driver and driver.enabled and not driver.dead then driver:OnFrame(dt or 1/120) end end
 function f.get(k)return f.counter[k] or 0 end
 function f.aim(w,x,y)f.mouse={w.Left()+x,w.Top()+y}end
 function f.area(rect) f.rect=rect;f.native.SetPlayableArea(rect)end
 local function before(a,b) if a.mass~=b.mass then return a.mass>b.mass end;local t,u=type(a.id),type(b.id);if t~=u then return t=='number' end;return a.id<b.id end
 -- Independent flat-ground projection oracle; no product Footprint/Query calls.
 function f.expected(w)
  local arr,cnt,mass={},0,0;local r=f.rect
  for _,e in pairs(f.raw)do local x,y=w:screen(e.position,true);local p=e.position
   if x>=0 and x<=w.Width() and y>=0 and y<=w.Height() and p[1]>r[1] and p[1]<r[3] and p[3]>r[2] and p[3]<r[4] then cnt=cnt+1;mass=mass+e.mass;if e.mass>=f.opts.claret_exact_min then arr[#arr+1]=e end end
  end
  table.sort(arr,before);local seen,n={},0;for i=1,math.min(#arr,f.opts.claret_exact_markers)do local e=arr[i];local x,y=w:screen(e.position);if x>=0 and x<w.Width() and y>=0 and y<w.Height() then seen[e.id]=e;n=n+1 end end
  return seen,n,cnt,mass
 end
 function f.inspect(slot,w,msg)
  local want,n,cnt,mass=f.expected(w)
  local seen={};local count=0
  -- Metadata identifies real displayed raw IDs, not inferred ID by matching coordinate.
  for _,d in pairs(slot.dots or {})do if not d:IsHidden() and not d.dead and d._crEntry then
   local e=d._crEntry;eq(seen[e.id],nil,msg..' duplicate');seen[e.id]=true;count=count+1
   local correct=assert(want[e.id],msg..' stale/unexpected id '..tostring(e.id));eq(e.mass,correct.mass,msg..' stale mass');eq(e.position[2],correct.position[2],msg..' stale elevation')
   local x,y=w:screen(correct.position);assert(math.abs(d._crX-(w.Left()+x))<1e-8 and math.abs(d._crY-(w.Top()+y))<1e-8,msg..' projected wrong pose: '..tostring(e.id)..' '..tostring(d._crX)..' vs '..tostring(w.Left()+x));
   assert(d.Left()>=w.Left() and d.Top()>=w.Top() and d.Right()<=w.Right() and d.Bottom()<=w.Bottom(),msg..' bitmap outside split viewport')
  end end
  eq(count,n,msg..' exact painted count');for id in pairs(want)do assert(seen[id],msg..' missing raw id '..tostring(id))end
  return mass
 end
 -- Source-shaped command mode: notify End callbacks *before* clearing mode,
 -- and query current actual mode on the subsequent UI render frame.
 f.tick,f.ctrl=100,false
 gl.GameTick=function()return f.tick end; gl.IsKeyDown=function(key)return key=='Control' and f.ctrl end
 gl.__active_mods={{name='Claret Core',uid='claret-core-067'},{name='Claret Exact Reclaim',uid='90ab7e28-0295-46e7-9fec-79582b6c1acc'}}
 f.root=control('root');f.worlds={viewLeft=f.a,viewRight=f.b};f.game={gameUIHidden=false,GetGameParent=function()return f.root end}
 local cmd={data={false,false},start={},finish={}}
 function cmd.GetCommandMode()return cmd.data end
 function cmd.AddStartBehavior(fn,k)cmd.start[k]=fn end
 function cmd.AddEndBehavior(fn,k)cmd.finish[k]=fn end
 function f.startOrder(name)cmd.data={'order',{name=name or 'RULEUCC_Reclaim'}};for _,fn in pairs(cmd.start)do fn()end end
 function f.endOrder()for _,fn in pairs(cmd.finish)do fn()end;cmd.data={false,false}end
 supplied['/lua/ui/game/gamemain.lua']=f.game;supplied['/lua/ui/game/worldview.lua']=f.worlds;supplied['/lua/ui/game/commandmode.lua']=cmd
 local rec=setmetatable({UpdateReclaim=function(p)inc('stockFeed');f.lastPacket=p end,SetPlayableArea=function(r)inc('stockArea')end,
  ToggleReclaim=function()inc('nativePresentation')end,ShowReclaim=function()inc('nativePresentation')end,OnCommandGraphShow=function()inc('nativePresentation')end}, {__index=gl})
 rec.getfenv=function()return rec end;supplied['/lua/ui/game/reclaim.lua']=rec
 assert(loadfile(product..'/hook/lua/ui/game/reclaim.lua','t',rec))();f.native=rec
 f.state=gl.import('/mods/ClaretReclaim/modules/State.lua');f.slots={}
 local create=f.module.Create;f.module.Create=function(view,opts)local slot=create(view,opts);f.slots[view]=slot;return slot end
 local core=setmetatable({}, {__index=gl});assert(loadfile(lifecycle,'t',core))();f.errors={};f.optionListeners={}
 f.opts.bind=function(scope,wake)
  local alive=true;f.optionListeners[wake]=true
  local function release()if alive then alive=false;f.optionListeners[wake]=nil end end
  scope:Defer(release);return release
 end
 function f.set(k,val)f.opts[k]=val;f.opts.version=f.opts.version+1;for wake in pairs(f.optionListeners)do wake()end end
 function f.start(auto)
  f.opts.claret_exact_auto=auto
  f.controller=core.Create(function(scope)f.state.Start(scope,f.opts)end,function(msg)f.errors[#f.errors+1]=msg end)
  f.state.Prepared();assert(f.controller:SetEnabled(true),table.concat(f.errors,'; '));f.driver=f.root.kids[1]
 end
 function f.stop() f.controller:Destroy()end
 function f.checkDriver(on,msg)eq(f.driver.enabled,on,msg)end
 return f
end
local function rec(m,x,y,z)return {mass=m,position={x,y,z}}end
local function seeds(f)
 f.area({0,0,500,500});local packet={[1]=rec(32,190,20,161),['1']=rec(150,240,40,205),['large']=rec(750,300,14,244)};f.apply(packet)
 eq(f.lastPacket,packet,'stock packet passed exactly once by identity')
 local x,y=f.a:screen(packet['1'].position);f.aim(f.a,x,y)
end
local function shown(c)return c and not c.dead and not c:IsHidden()end
local function countLabels(slot)local n=0;if slot then for _,c in pairs(slot.labels)do if shown(c)then n=n+1 end end end;return n end
local function caption(slot,on,expected)
 eq(not not shown(slot.header),on,'header visibility');eq(not not shown(slot.measure),false,'measurement control must stay hidden')
 if on then contains(slot.header.txt,expected,'current numeric header');assert(countLabels(slot)>0,'expected numeric labels in full presentation')
 else eq(countLabels(slot),0,'no visible numerical labels in icons-only');assert(not shown(slot.detail) and not shown(slot.groundDetail),'icons-only numeric inspector visible')end
end
local function check(f,style,msg)
 local active=style~='off';eq(f.worlds.viewLeft.ShowingReclaim,active,msg..' stock ownership left');if f.worlds.viewRight then eq(f.worlds.viewRight.ShowingReclaim,active,msg..' stock ownership right')end
 for _,v in ipairs({f.worlds.viewLeft,f.worlds.viewRight})do
  local slot=f.slots[v]
  if not active then assert(not slot or not shown(slot.layer),msg..' off still visible')
  else assert(slot and shown(slot.layer),msg..' active layer missing');local mass=f.inspect(slot,v,msg);caption(slot,style=='full',tostring(mass)..' M')end
 end
 assert(f.controller:GetState()=='running',table.concat(f.errors,'; '));assert(f.state.Active(),'feature unexpectedly revoked')
end
case('off (nil or explicit) preserves historical dormant driver; setting icons wakes it',function()
 for _,auto in ipairs({'off','unknown'})do local f=make();seeds(f);f.start(auto);f.step();check(f,'off','old default or invalid enum');f.checkDriver(false,'off settled sleeps');eq(f.get('single'),0,'off does not project');f.set('claret_exact_auto','icons');f.checkDriver(true,'setting wake');f.step();check(f,'icons','auto icons started');f.checkDriver(true,'auto icons tracks');f.set('claret_exact_auto','off');f.step();check(f,'off','mode off');f.checkDriver(false,'off sleeps again');f.stop()end
 local f=make();seeds(f);f.start(nil);f.step();check(f,'off','missing setting');f.stop()
end)
case('icons-only full manually via independent pin; no stale captions on release or hidden data change',function()
 local f=make();seeds(f);f.start('icons');f.step();check(f,'icons','initial icon-only');assert(f.get('measure')==0,'auto-only must skip numeric label measurements');local s=f.slots[f.a];local count=#s.dots
 local q,w,p=f.get('queries'),f.get('writes'),f.get('single');for _=1,36 do f.step()end;eq(f.get('queries'),q,'icon-only no settled query');eq(f.get('writes'),w,'icon-only no settled MAUI writes');eq(f.get('single')-p,36*6,'all selected real positions across split remain live')
 f.native.ToggleReclaim();f.step();check(f,'full','manual pin upgrades');contains(s.detail.txt,'150 M','pointer ID mass before updates');assert(shown(s.detail),'full detail should be visible under pointer')
 f.native.ToggleReclaim();f.step();check(f,'icons','pin release returns icons');assert(not shown(s.header) and not shown(s.detail) and not shown(s.groundDetail))
 f.apply({['1']=rec(185,240,40,205)});f.step();check(f,'icons','data changes while icon-only');eq(#s.dots,count,'same pool');f.native.ToggleReclaim();f.step();check(f,'full','pin reopened');contains(s.detail.txt,'185 M','current lens mass, not stale hidden text');f.native.ShowReclaim(false);f.step();check(f,'icons','explicit pin false')
 f.stop()
end)
case('graph Ctrl+Shift and reclaim-order toggles grant full temporarily, respect disabled command option',function()
 local f=make();seeds(f);f.start('icons');f.step();check(f,'icons','start');f.native.OnCommandGraphShow(true);f.step();check(f,'icons','Shift without Ctrl');f.ctrl=true;f.step();check(f,'full','Ctrl pressed during Shift');f.ctrl=false;f.step();check(f,'icons','Ctrl release while graph active');f.ctrl=true;f.native.OnCommandGraphShow(false);f.step();check(f,'icons','graph release')
 f.startOrder();f.step();check(f,'full','eligible reclaim mode');f.set('claret_exact_command',0);f.step();check(f,'icons','disabled reclaim command');f.set('claret_exact_command',1);f.step();check(f,'full','enabled during active reclaim');f.endOrder();f.step();check(f,'icons','end callback before clearing live mode');f.startOrder('RULEUCC_Move');f.step();check(f,'icons','unrelated order')
 f.endOrder();f.stop()
end)
case('full automatic, manual pin survives enum changes and full mode ignores release',function()
 local f=make();seeds(f);f.start('full');f.step();check(f,'full','auto-full alone');f.native.ShowReclaim(false);f.step();check(f,'full','manual false does not hide auto full');f.native.ToggleReclaim();f.step();f.set('claret_exact_auto','off');f.step();check(f,'full','active pin survives disabling auto');f.native.ToggleReclaim();f.step();check(f,'off','manual pin release');f.checkDriver(false,'off settled');f.set('claret_exact_auto','full');f.step();check(f,'full','full setting wakes');f.set('claret_exact_auto','icons');f.step();check(f,'icons','full→icons hides all numbers immediately');f.stop()
end)
case('automatic modes respect hidden game UI and split replacement/resize; restore latest mode',function()
 local f=make();seeds(f);f.start('full');f.step();local oldLeft=f.slots[f.a];local oldRight=f.slots[f.b];f.game.gameUIHidden=true;f.step();assert(not shown(oldLeft.layer) and not shown(oldRight.layer),'hide game UI must hide both layers');f.set('claret_exact_auto','icons');f.step();assert(not shown(oldLeft.layer),'setting change while HUD hidden must not show controls')
 f.apply({[1]=rec(70,190,32,161)});f.a.zoom=1.3;f.game.gameUIHidden=false;f.step();check(f,'icons','restore latest mode');f.b:Hide();f.step();assert(not shown(oldRight.layer),'only hidden view hidden');f.b:Show();f.step();check(f,'icons','right show')
 local left=f.a;f.a=f.world('WorldCamera',38,24,355,265,215);f.worlds.viewLeft=f.a;f.step();assert(oldLeft.layer.dead,'retired world layer destroyed');eq(left.ShowingReclaim,nil,'retired view restored');check(f,'icons','recreated left');f.a.cx=240;f.a.theta=.2;f.step();check(f,'icons','live zoom/pan/rotation icons only');f.native.ToggleReclaim();f.step();check(f,'full','full upgrade in recreated split');f.stop()
end)
case('auto state is not leaked to native stock on direct teardown or foreign takeover',function()
 local f=make();seeds(f);f.start('icons');f.step();check(f,'icons','active');local old=f.slots[f.a];local d=f.driver;local late=d.OnFrame;f.stop();assert(old.layer.dead and d.dead,'owned layers/driver destroyed');assert(not f.state.Active() and not f.state.CanReceive(),'native ownership revoked');eq(f.a.ShowingReclaim,nil,'previous flag restored');eq(f.b.ShowingReclaim,nil,'right previous flag restored');assert(not next(f.optionListeners),'option wake released');late(d,.01);f.native.ToggleReclaim();eq(f.get('nativePresentation'),1,'native toggle after retirement')
 local g=make();seeds(g);g.start('full');g.step();check(g,'full','active');g.a.ReclaimThread={native=true};g.a.ShowingReclaim=true;g.step();eq(g.controller:GetState(),'error','foreign ownership detected');assert(g.a.ReclaimThread and g.a.ShowingReclaim,'foreign owner flag was cleared');assert(g.slots[g.a].layer.dead and g.slots[g.b].layer.dead,'our layers not retired');assert(not g.state.Active());g.native.ToggleReclaim();eq(g.get('nativePresentation'),1,'stock delegated after takeover')
end)
case('simulation replacement immediately destroys old layers and preserves automatic/pin precedence',function()
 local f=make();seeds(f);f.start('icons');f.step();f.native.ToggleReclaim();f.step();check(f,'full','manual full before epoch');local left,right=f.slots[f.a],f.slots[f.b];f.state.ResetEpoch('replacement');assert(left.layer.dead and right.layer.dead,'old exact data must disappear synchronously');f.raw={};local p={[42]=rec(280,210,10,175)};f.apply(p);f.step();check(f,'full','manual pin preserved after replacement');f.native.ToggleReclaim();f.step();check(f,'icons','driver returned to auto icons after pin release');local s=f.slots[f.a];local x,y=f.a:screen(p[42].position);f.aim(f.a,x,y);f.native.ToggleReclaim();f.step();contains(s.detail.txt,'#42: 280 M','only new epoch real ID under pointer');f.stop()
end)
print(string.format('%d/%d automatic-mode groups (%s, synthetic controls and input, actual product/Lifecycle Lua bodies).',total-failed,total,baseline and 'baseline' or 'candidate'))
if baseline then assert(failed>=4,'baseline did not reproduce absent feature');elseif failed>0 then os.exit(1)end
