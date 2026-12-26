-- Independent whole-menu hit-dispatch model. Runs current cwd's exact Core and reclaim.
-- Optional FAF3841 root uses actual stock Slider code. Geometry/hit selection are
-- model, not native input; ambiguous event variants are compatibility tests.
-- Arguments: FAF3841 root, optional baseline Page.lua or '-', --require-fixed,
-- optional alternate Core source folder, optional ReUI Options 2.0.1 source folder,
-- optional --auto-menu and --size-menu in either of the last two slots.
local stock=assert(arg[1])
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a');f:close();return s end
local fixture=dofile('Experimental/ClaretReclaim/tests/fixture.lua')
local function rect(c,x,y)return x>=c.Left() and x<c.Right() and y>=c.Top() and y<c.Bottom()end
local function mid(c)return c.Left()+c.Width()*.5,c.Top()+c.Height()*.5 end
local function boot(store,screen)
 local f=fixture({coreRoot=arg[4]},store);local g=f.globals
 if screen then f.root.Width:Set(screen.w);f.root.Height:Set(screen.h);f.scale=screen.pixel end
 if arg[5] then dofile('Experimental/ClaretReclaim/tests/reui-options-stock.lua')(f,g,arg[5]) end
 local function layouter(scale)
  local L={ScaleNumber=function(_,n)return math.floor(n*scale)end}
  return setmetatable(L,{__call=function(_,c)
      local a={}
      function a:AtLeftTopIn(owner,x,y)c.Left:Set(function()return math.floor(owner.Left()+(x or 0)*scale)end);c.Top:Set(function()return math.floor(owner.Top()+(y or 0)*scale)end);return self end
      function a:AtCenterIn(owner,x,y)c.Left:Set(function()return math.floor(owner.Left()+(owner.Width()-c.Width())*.5+(x or 0)*scale)end);c.Top:Set(function()return math.floor(owner.Top()+(owner.Height()-c.Height())*.5+(y or 0)*scale)end);return self end
      function a:Width(n)c.Width:Set(math.floor(n*scale));return self end
      function a:Height(n)c.Height:Set(math.floor(n*scale));return self end
      function a:Fill(owner)c.Left:Set(owner.Left);c.Top:Set(owner.Top);c.Width:Set(owner.Width);c.Height:Set(owner.Height);return self end
      return a
  end})
 end
 g.ReUI.UI.FloorLayouter=layouter;g.ReUI.UI.FloorLayoutFor=function(c)return layouter(1)(c)end
 local old=g.import
 local reviewPageOverride=arg[2] and arg[2]~='-' and arg[2] or nil
 local function dragger() local d={};function d:Destroy()self.dead=true end; function d:OnCancel() self:Destroy() end;return d end
 local function post(_,code,d)assert(code=='LBUTTON','PostDragger expects canonical key');f.drag=d end
 local group={__init=function() end}
 local function cls(super) return function(proto) return setmetatable(proto,{
  __index=super,__call=function(class,parent,...)
      local c=f.control('stock-slider',parent);setmetatable(c,{__index=class})
      function c:SetName(n) self.name=n end
      class.__init(c,parent,...);return c
  end}) end end
 local function bitmap(p,tex)
     local c=f.control('stock-bitmap',p);c.texture=tex;c.Width:Set(16);c.Height:Set(24)
     local raw=c.SetTexture;function c:SetTexture(v)assert(not self.dead,'SetTexture on dead stock control');raw(self,v) end
     return c
 end
 local lv={};function lv.Create(n)return setmetatable({x=n,Set=function(o,x)o.x=x end},{__call=function(o)return o.x end})end
 local lay={AtVerticalCenterIn=function(o,p)o.Top:Set(function()return p.Top()+(p.Height()-o.Height())/2 end)end,
  AtHorizontalCenterIn=function(o,p)o.Left:Set(function()return p.Left()+(p.Width()-o.Width())/2 end)end}
 local upstream={['/lua/maui/group.lua']={Group=group},['/lua/maui/bitmap.lua']={Bitmap=bitmap},['/lua/maui/dragger.lua']={Dragger=dragger},['/lua/maui/layouthelpers.lua']=lay,['/lua/lazyvar.lua']=lv,['/lua/ui/uiutil.lua']={SkinnableFile=function(p)return p end}}
 local stockEnv=setmetatable({ClassUI=cls,PostDragger=post,import=function(p)return assert(upstream[p],p)end},{__index=g})
 assert(load(string.gsub(read(stock..'/lua/maui/slider.lua'),'!=','~='),'@stock/lua/maui/slider.lua','t',stockEnv))()
 g.PostDragger=post
 g.import=function(p)
     if p=='/mods/ClaretCore/modules/MenuKey.lua' then
         local stub=old(p)
         return {Create=function(callback) f.toggleF10=callback;return stub.Create(callback)end}
     end
     if p=='/mods/ClaretReclaim/modules/Page.lua' and reviewPageOverride then
         if not f.testPage then f.testPage=setmetatable({},{__index=g});assert(loadfile(reviewPageOverride,'t',f.testPage))() end
         return f.testPage
     end
     if p=='/lua/maui/slider.lua' then return stockEnv end
     if p=='/lua/maui/dragger.lua' then return {Dragger=dragger} end
     return old(p)
 end
 -- Real lower-level native Rect/LazyVar semantics are modeled, with child hit
 -- eligibility independent of an ancestor's decorative HitTest bit.
 local function calibrate()
  for i,c in ipairs(f.controls) do
    if not c._calibrated then
      c._calibrated=true;c._seq=i
      if c.parent and c.Depth.v==1 then c.Depth:Set(function()return c.parent.Depth()+1 end) end
      if c.kind=='text' and c.Width.v==1 then c.Width:Set(function()return c:GetStringAdvance(c.text or '') end) end
      if not c.HandleEvent then c.HandleEvent=function()return false end end
      c.HitTest=function(_,x,y)return not c.passthrough and not c.dead and not c:IsHidden() and rect(c,x,y)end
      c.IsHitTestDisabled=function()return c.passthrough==true end
      c.EnableHitTest=function(self,recursive)
          self.passthrough=false;if recursive~=false then for _,child in ipairs(self.children) do child:EnableHitTest(true) end end
      end
      c.UseAlphaHitTest=function(self,on)self.alphaHit=on end
      c.GetParent=function()return c.parent end
    end
  end
 end
 local function describe(c)
  return c and (c.kind..'['..tostring(c.text or c.texture or c.color or '')..']@'..tostring(c.Depth())) or 'none'
 end
 function f.dispatch(e)
  calibrate()
  if f.drag and not f.drag.dead then
   local d=f.drag
   if e.Type=='ButtonRelease' and not (e.Modifiers and (e.Modifiers.Middle or e.Modifiers.Right))
     and e.KeyCode~='RBUTTON' and e.KeyCode~='MBUTTON' and e.KeyCode~=2 and e.KeyCode~=4 then
       d:OnRelease(e.MouseX,e.MouseY);return 'active dragger',true
   elseif e.Type=='MouseMotion' then d:OnMove(e.MouseX,e.MouseY);return 'active dragger',true end
  end
  local target
  local function visit(c)
   if c.dead or c:IsHidden() then return end
   if c:HitTest(e.MouseX,e.MouseY) then
      if not target or c.Depth()>target.Depth() or c.Depth()==target.Depth() and c._seq>target._seq then target=c end
   end
   for _,child in ipairs(c.children) do visit(child) end
  end
  visit(f.root)
  local at=target
  while at do
      if at:HandleEvent(e) then return describe(target),true end
      at=at.parent
  end
  return describe(target),false
 end
 function f.click(x,y,shape)
     local p,r=shape('ButtonPress',x,y),shape('ButtonRelease',x,y)
     local where=f.dispatch(p);f.dispatch(r);return where
 end
 function f.find(s)
  calibrate()
  for _,c in ipairs(f.controls) do if c.text==s and not c.dead and not c:IsHidden() then return c end end
 end
 f.create(true);f.options=g.ReUI.Options.Mods.ClaretReclaim
 if screen then g.ReUI.Options.Mods.ClaretCore.menuScale:Set(screen.menu) end
 if arg[5] then f.saves={} end;calibrate();f.f10();calibrate()
 for _,c in ipairs(f.controls)do if c.frames and c.OnFrame and not c.dead then c:OnFrame(.20) end end
 local tile=assert(f.find('Reclaim'),'Reclaim tile missing')
 local x,y=mid(tile.parent)
 local where=f.click(x,y,function(kind,x,y)return {Type=kind,KeyCode='LBUTTON',RawKeyCode=0,Modifiers={Left=kind=='ButtonPress'},MouseX=x,MouseY=y}end)
 assert(f.find('Maximum dots per view'), 'root click failed to open actual Core launcher on '..where)
 assert(#f.saves==0 and f.flushes==0,'mount was not read-only')
 for _,c in ipairs(f.controls)do if c.frames and c.OnFrame and not c.dead then c:OnFrame(.20) end end
 f.find('Maximum dots per view')
 function f.slider(i)
   local k=0
   for _,c in ipairs(f.controls)do if c.kind=='stock-slider' and not c.dead and not c:IsHidden() then k=k+1;if k==i then return c end end end
   error('missing slider '..i)
 end
 return f
end
local shape={}
shape.symbol=function(kind,x,y)return {Type=kind,KeyCode='LBUTTON',Modifiers={Left=kind=='ButtonPress'},MouseX=x,MouseY=y}end
shape.rawzero=function(kind,x,y)return {Type=kind,KeyCode='LBUTTON',RawKeyCode=0,Modifiers={Left=kind=='ButtonPress'},MouseX=x,MouseY=y}end
shape.modifier=function(kind,x,y)return {Type=kind,RawKeyCode=0,Modifiers={Left=kind=='ButtonPress'},MouseX=x,MouseY=y}end
shape.unidentifiedRelease=function(kind,x,y)return {Type=kind,KeyCode=kind=='ButtonPress' and 'LBUTTON' or nil,Modifiers={Left=kind=='ButtonPress'},MouseX=x,MouseY=y}end
local observed={}
local keys={'claret_exact_markers','claret_exact_min','claret_exact_font','claret_exact_probe','claret_exact_command'}
for _,name in ipairs({'symbol','rawzero','modifier','unidentifiedRelease'}) do
 local f=boot()
 local values={};for i,k in ipairs(keys)do values[i]=f.options[k]:Get()end
 local count=0
 for i,k in ipairs(keys)do
    local x,y
    if i<=3 then
        local c=f.slider(i);x,y=c.Left()+c.Width()*.86,c.Top()+c.Height()*.5
    else
        local t=assert(f.find(i==4 and 'Inspect wrecks under the pointer' or 'Show for reclaim orders'))
        local row=t.parent;x,y=row.Left()+row.Width()*.60,row.Top()+row.Height()*.5
    end
    local where=f.click(x,y,shape[name])
    local changed=f.options[k]:Get()~=values[i]
    if changed then count=count+1 end
    print(name..' '..k..' '..(changed and 'CHANGED' or 'LOCKED')..' target='..where..' current='..tostring(f.options[k]:Get()))
 end
 print('SUMMARY '..name..': '..count..'/5 changed; persisted keys='..#f.saves)
 observed[name]=count
 if count==5 then
    for _,k in ipairs(keys)do assert(f.store.own[k]==f.options[k]:Get(),'not saved '..k)end
    local points={}
    for i=1,1000 do
        points[i]={mass=i<=980 and 550 or 30,position={24+i%340,0,45+math.floor(i/340)*40}}
    end
    f.mouse={160+100,90+45};f.source(points);f.native.ToggleReclaim();f.frame(100)
    local dots,text=f.read()
    assert(#dots==f.options.claret_exact_markers:Get(),'dot cap not applied: '..#dots..'/'..tostring(f.options.claret_exact_markers:Get()))
    for _,d in ipairs(dots)do
      if d._crEntry then assert(d._crEntry.mass>=f.options.claret_exact_min:Get(),'minimum mass not applied')end
    end
    assert(not string.find(text,'Pointer:',1,true),'pointer disable not applied')
    local labels=0
    for _,c in ipairs(f.controls)do if c._crFont and not c.dead and not c:IsHidden() then
        labels=labels+1;assert(c._crFont==f.options.claret_exact_font:Get(),'old label font')
    end end
    assert(labels>0,'font not exercised')
    f.native.ToggleReclaim();f.frame(10)
    f.mode.data={'order',{name='RULEUCC_Reclaim'}};f.start();f.frame(18)
    assert(#f.read()==0,'auto command disabled but overlay appears')
    -- Turn on through actual Page hit dispatch, not option.Set.
    local probe=assert(f.find('Inspect wrecks under the pointer')).parent
    local command=assert(f.find('Show for reclaim orders')).parent
    local x,y=mid(probe);f.click(x,y,shape[name])
    x,y=mid(command);f.click(x,y,shape[name])
    f.frame(100);dots,text=f.read()
    assert(#dots>0 and string.find(text,'Pointer:',1,true),'re-enabled cursor or auto overlay not applied')
    print('APPLIED '..name..': cap='..#dots..', minimum and caption font, pointer and order auto on/off; saved keys verified')
 end
end
local f=boot()
local row=assert(f.find('Inspect wrecks under the pointer')).parent
local x,y=mid(row)
local oldValue=f.options.claret_exact_probe:Get()
local saves=#f.saves
f.dispatch(shape.rawzero('ButtonPress',x,y))
if f.drag and f.drag.OnRelease then
    local d=f.drag;local oldRelease=d.OnRelease;local oldMove=d.OnMove
    assert(f.toggleF10,'actual Core F10 binding callback missing')();
    for i=1,8 do
       for _,c in ipairs(f.controls) do if c.frames and c.OnFrame and not c.dead then c:OnFrame(.20)end end
    end
    assert(not f.core.APIv1.IsMenuOpen(),'F10 did not close the menu')
    if oldMove then oldMove(d,x,y)end;oldRelease(d,x,y)
    assert(#f.saves==saves and f.options.claret_exact_probe:Get()==oldValue,'late toggle after F10 close changed profile')
    print('PASS stale root close release cannot change setting')
else
    assert(arg[3]~='--require-fixed','missing captured toggle drag for close test')
    print('SKIP close-captured release: baseline failed to acquire drag')
end
for _,kind in ipairs({'toggle','thumb'}) do
    local f=boot()
    local toggle=assert(f.find('Inspect wrecks under the pointer')).parent
    local c=kind=='toggle' and toggle or f.slider(1)._thumb
    local x,y=mid(c)
    local saves=#f.saves
    f.dispatch(shape.rawzero('ButtonPress',x,y))
    local d=f.drag
    if d and d.OnCancel then
        local release=d.OnRelease
        d:OnCancel()
        assert(d.dead and #f.saves==saves,'cancel incorrectly persisted setting')
        local a,b=mid(toggle);f.click(a,b,shape.rawzero)
        assert(#f.saves==saves+1,'cancelled '..kind..' leaves whole page input locked')
        if release then release(d,x,y) end
        assert(#f.saves==saves+1,'cancelled drag late release still persisted')
        print('PASS cancelled '..kind..' releases its owner without saving and another control works')
    else
        assert(arg[3]~='--require-fixed','missing captured '..kind..' drag or OnCancel')
        print('SKIP cancel '..kind..': baseline failed to acquire raw-zero drag')
    end
end
if arg[3]=='--require-fixed' then
    for name,value in pairs(observed)do assert(value==5,name..' expected 5/5, got '..value..'/5')end
end
-- The automatic mode is intentionally orthogonal to the old five options.
-- opt-in flag allows the same root model to diagnose pre-mode builds too.
if arg[6]=='--auto-menu' or arg[7]=='--auto-menu' then
    local function expectSelected(f,name)
        local button=assert(f.find(name),'missing mode label '..name).parent
        local theme=f.core.APIv1.GetTheme().Colors
        local x,y=mid(button);f.dispatch({Type='MouseExit',MouseX=x,MouseY=y})
        assert(button.color==theme.selected,'missing selected surface for '..name)
        local mark=false
        for _,child in ipairs(button.children) do
            if child.color==theme.accentText and child.passthrough then mark=true end
        end
        assert(mark,'missing non-colour selected indicator for '..name)
        return button
    end
    local function clickMode(f,name,events)
        local button=assert(f.find(name),'mode button not visible: '..name).parent
        local x,y=mid(button);f.click(x,y,events or shape.rawzero)
        return button
    end
    local function hasMode(f,value)
        assert(f.options.claret_exact_auto:Get()==value,'unexpected auto mode: '..tostring(f.options.claret_exact_auto:Get()))
    end
    for _,mode in ipairs({'symbol','rawzero','modifier','unidentifiedRelease'}) do
        local store={old={claret_exact_auto='full',claret_exact_font=16},own={future='kept'},foreign={sentinel=77}}
        local f=boot(store)
        hasMode(f,'off');expectSelected(f,'Off')
        assert(#f.reads==5 and #f.saves==0 and f.flushes==0,'auto default read/written incorrectly on mount')
        for _,key in ipairs(f.reads) do assert(key~='claret_exact_auto','new key read from stock profile') end
        clickMode(f,'Icons',shape[mode]);hasMode(f,'icons');expectSelected(f,'Icons')
        assert(#f.saves==1 and f.store.own.claret_exact_auto=='icons')
        clickMode(f,'Icons',shape[mode]);assert(#f.saves==1,'repeated selected mode click saved again')
        clickMode(f,'Full',shape[mode]);hasMode(f,'full');expectSelected(f,'Full')
        assert(#f.saves==2 and f.store.own.claret_exact_auto=='full')
        clickMode(f,'Off',shape[mode]);hasMode(f,'off');expectSelected(f,'Off')
        assert(#f.saves==3 and f.store.own.claret_exact_auto=='off')
        for _,key in ipairs(f.saves) do assert(key=='claret_exact_auto','unrelated profile write') end
        assert(store.old.claret_exact_auto=='full' and store.own.future=='kept' and store.foreign.sentinel==77)
        clickMode(f,'Icons',shape[mode]);f.root:Destroy()
        local again=boot(store);hasMode(again,'icons');expectSelected(again,'Icons')
        assert(#again.saves==0,'restart rewrote an already saved mode');again.root:Destroy()
        print('PASS auto menu '..mode..': all three modes/select indicator, single saves, durable restart')
    end
    local invalid=boot({old={},own={claret_exact_auto='invalid'},foreign={sentinel=77}})
    expectSelected(invalid,'Off')
    assert(invalid.store.own.claret_exact_auto=='invalid' and #invalid.saves==0,'mount rewrote malformed own value')
    clickMode(invalid,'Full');hasMode(invalid,'full');expectSelected(invalid,'Full');invalid.root:Destroy()
    local f=boot();local button=assert(f.find('Icons')).parent;local x,y=mid(button)
    for _,code in ipairs({'RBUTTON','MBUTTON'}) do
        f.dispatch({Type='ButtonPress',KeyCode=code,MouseX=x,MouseY=y,Modifiers={Left=true}})
        assert(not f.drag or f.drag.dead,'contradictory mouse receipt acquired mode gesture')
    end
    f.dispatch(shape.rawzero('ButtonPress',x,y))
    local d=assert(f.drag);local stale=d.OnRelease;assert(d.OnCancel,'missing cancellation')
    d:OnCancel();stale(d,x,y);hasMode(f,'off');assert(#f.saves==0,'cancel committed mode')
    f.dispatch(shape.rawzero('ButtonPress',x,y));d=f.drag
    local other=assert(f.find('Full')).parent;local xx,yy=mid(other)
    d:OnMove(xx,yy);d:OnRelease(xx,yy);hasMode(f,'off');assert(#f.saves==0,'release over another segment committed')
    f.dispatch(shape.rawzero('ButtonPress',x,y));d=f.drag;stale=d.OnRelease
    f.toggleF10()
    for i=1,8 do for _,c in ipairs(f.controls) do if c.frames and c.OnFrame and not c.dead then c:OnFrame(.20) end end end
    assert(not f.core.APIv1.IsMenuOpen(),'menu did not close')
    stale(d,x,y);hasMode(f,'off');assert(#f.saves==0,'closed mode page committed stale receipt')
    f.toggleF10()
    for i=1,8 do for _,c in ipairs(f.controls) do if c.frames and c.OnFrame and not c.dead then c:OnFrame(.20) end end end
    expectSelected(f,'Off')
    clickMode(f,'Icons');hasMode(f,'icons');expectSelected(f,'Icons')
    f.failSave=true;clickMode(f,'Full');hasMode(f,'icons');expectSelected(f,'Icons')
    assert(f.store.own.claret_exact_auto=='icons','failed save not rolled back')
    f.core.Localization.SetLanguage('ru');expectSelected(f,'Иконки');clickMode(f,'Полный');hasMode(f,'full');expectSelected(f,'Полный')
    f.root:Destroy()
    print('PASS auto menu: malformed fallback, no old-profile migration, wrong button, cancel/late/outside release, close/reopen, rollback, live RU')
end

-- Root-dispatched size edits must use the actual slider limits and leave all
-- previously saved keys intact. UI scale and the Core shell's size option are
-- distinct inputs; test both against ordinary and constrained screen bounds.
if arg[6]=='--size-menu' or arg[7]=='--size-menu' then
    local function namedSlider(f,name)
        local caption=assert(f.find(name),'missing size row: '..name)
        local slider
        for _,c in ipairs(caption.parent.children) do if c.kind=='stock-slider' then slider=c end end
        assert(slider,'no native slider for '..name)
        return slider
    end
    local function valueText(slider,expected)
        for _,c in ipairs(slider.parent.children) do if c.kind=='text' and c.text==expected then return c end end
        error('size display not found: '..expected)
    end
    local function bounded(f,c)
        assert(c.Left()>=0 and c.Top()>=0 and c.Right()<=f.root.Width() and c.Bottom()<=f.root.Height(),
            'setting outside screen: '..tostring(c.text or c.kind))
        local parent=c.parent
        if parent then assert(c.Left()>=parent.Left() and c.Top()>=parent.Top() and c.Right()<=parent.Right()+1 and c.Bottom()<=parent.Bottom()+1,
            'setting outside its fitted host') end
    end
    local function endpoint(f,slider,high,events)
        local x=high and slider.Right()-1 or slider.Left()+1
        f.click(x,slider.Top()+slider.Height()/2,events)
    end
    local cases={
        {w=1920,h=1080,pixel=1,menu=100}, {w=1920,h=1080,pixel=1.25,menu=125},
        {w=1920,h=1080,pixel=1.5,menu=150}, {w=1024,h=600,pixel=1,menu=100},
        {w=1024,h=600,pixel=1.25,menu=125}, {w=1024,h=600,pixel=1.5,menu=150},
    }
    for i,screen in ipairs(cases) do
        local store={old={claret_exact_marker_scale=250,claret_exact_font=20},own={
            claret_exact_markers=384,claret_exact_min=20,claret_exact_font=16,
            claret_exact_probe=false,claret_exact_command=false, claret_exact_auto='icons',future='kept'},foreign={sentinel=77}}
        local f=boot(store,screen)
        local settings=f.globals.import('/mods/ClaretReclaim/modules/Settings.lua')
        local config=settings.Session(f.core.APIv1,f.options)
        local changed=0
        local scope=f.globals.import('/mods/ClaretCore/modules/Lifecycle.lua').Create(function(owner)
            config.bind(owner,function() changed=changed+1 end)
        end,error)
        assert(scope:SetEnabled(true),'settings binding did not start')
        local font=namedSlider(f,'Mass label size')
        local marker=namedSlider(f,'Marker size')
        assert(font._startValue==8 and font._endValue==40 and marker._startValue==50 and marker._endValue==250,'incorrect slider limits')
        assert(font:GetValue()==16 and marker:GetValue()==100,'legacy font or default marker changed')
        assert(config.claret_exact_font==16 and config.claret_exact_marker_scale==100,'initial binding not normalized')
        valueText(marker,'100%');valueText(font,'16')
        assert(#f.reads==5 and #f.saves==0 and f.flushes==0,'stock migration or menu writes invalid')
        for _,key in ipairs(f.reads) do assert(key~='claret_exact_marker_scale','new key read from stock prefs') end
        for _,slider in ipairs({font,marker}) do bounded(f,slider);bounded(f,slider.parent);bounded(f,slider._background) end
        bounded(f,assert(f.find('Show for reclaim orders')).parent)
        local receipts=(i%2==0 and shape.modifier or shape.rawzero)
        local before=changed
        endpoint(f,font,true,receipts)
        assert(font:GetValue()==40 and config.claret_exact_font==40 and config.claret_exact_marker_scale==100,'font max not applied independently')
        assert(store.own.claret_exact_font==40 and #f.saves==1 and changed>before,'font max did not persist/notify')
        endpoint(f,marker,true,receipts)
        assert(marker:GetValue()==250 and config.claret_exact_marker_scale==250 and config.claret_exact_font==40,'marker max not applied independently')
        assert(store.own.claret_exact_marker_scale==250 and #f.saves==2,'marker max save missing');valueText(marker,'250%')
        endpoint(f,font,false,receipts)
        assert(font:GetValue()==8 and store.own.claret_exact_font==8 and config.claret_exact_font==8 and #f.saves==3,'font min')
        endpoint(f,marker,false,receipts)
        assert(marker:GetValue()==50 and store.own.claret_exact_marker_scale==50 and config.claret_exact_marker_scale==50 and #f.saves==4,'marker min')
        valueText(marker,'50%')
        -- Drag by 25% of actual thumb travel: exactly +50 percentage points.
        local x,y=mid(marker._thumb);local travel=marker.Width()-marker._thumb.Width()
        f.dispatch(receipts('ButtonPress',x,y))
        local d=assert(f.drag,'size thumb not captured');d:OnMove(x+travel*.25,y)
        assert(marker:GetValue()==100 and #f.saves==4 and config.claret_exact_marker_scale==50,'pre-release preview persisted')
        d:OnRelease(x+travel*.25,y)
        assert(marker:GetValue()==100 and config.claret_exact_marker_scale==100 and store.own.claret_exact_marker_scale==100 and #f.saves==5,'thumb release incorrect')
        -- Cancel a new drag and fire its previously cached release afterwards.
        x,y=mid(marker._thumb);f.dispatch(receipts('ButtonPress',x,y));d=assert(f.drag);local late=d.OnRelease
        d:OnMove(x+travel*.1,y);assert(marker:GetValue()==120,'step10 thumb preview incorrect');assert(d.OnCancel,'missing cancel')
        d:OnCancel();late(d,x+travel*.1,y)
        assert(marker:GetValue()==100 and config.claret_exact_marker_scale==100 and #f.saves==5,'cancel changed profile or left transient slider')
        x,y=mid(marker._thumb);f.dispatch(receipts('ButtonPress',x,y));d=assert(f.drag);late=d.OnRelease
        f.toggleF10();for j=1,8 do for _,c in ipairs(f.controls) do if c.frames and c.OnFrame and not c.dead then c:OnFrame(.20) end end end
        assert(not f.core.APIv1.IsMenuOpen(),'size page did not close')
        late(d,x+travel*.3,y);assert(config.claret_exact_marker_scale==100 and #f.saves==5,'retired size slider saved')
        assert(store.own.claret_exact_markers==384 and store.own.claret_exact_min==20 and store.own.claret_exact_probe==false and
            store.own.claret_exact_command==false and store.own.claret_exact_auto=='icons' and store.own.future=='kept' and store.foreign.sentinel==77,
            'unrelated preference changed')
        assert(store.old.claret_exact_marker_scale==250 and store.old.claret_exact_font==20,'old stock preference changed')
        for _,key in ipairs(f.saves) do assert(key=='claret_exact_font' or key=='claret_exact_marker_scale','unexpected saved key') end
        scope:Destroy();f.root:Destroy()
        local restart=boot(store,screen)
        font=namedSlider(restart,'Mass label size');marker=namedSlider(restart,'Marker size')
        assert(font:GetValue()==8 and marker:GetValue()==100 and #restart.saves==0,'persisted sizes were lost or rewritten')
        restart.core.Localization.SetLanguage('ru');assert(namedSlider(restart,'Размер маркеров')==marker,'RU marker size not translated live')
        endpoint(restart,marker,true,receipts);assert(restart.store.own.claret_exact_marker_scale==250)
        restart.failSave=true;endpoint(restart,marker,false,receipts)
        assert(marker:GetValue()==250 and restart.options.claret_exact_marker_scale:Get()==250 and store.own.claret_exact_marker_scale==250,'failed marker save did not roll back')
        valueText(marker,'250%')
        restart.failSave=true;endpoint(restart,font,true,receipts)
        assert(font:GetValue()==8 and restart.options.claret_exact_font:Get()==8 and store.own.claret_exact_font==8,'failed font save did not roll back')
        restart.root:Destroy()
        print('PASS size menu '..screen.w..'x'..screen.h..' scale '..screen.pixel..' menu '..screen.menu..': endpoints, step, preview, bound layout, cancel, storage/restart, RU')
    end
    local malformed=boot({old={},own={claret_exact_marker_scale='invalid',claret_exact_font=99},foreign={sentinel=77}})
    local marker=namedSlider(malformed,'Marker size');local font=namedSlider(malformed,'Mass label size')
    assert(marker:GetValue()==100 and font:GetValue()==40 and #malformed.saves==0,'safe normalized display or read-only mount failed')
    assert(malformed.store.own.claret_exact_marker_scale=='invalid' and malformed.store.own.claret_exact_font==99,'mount rewrote malformed own values')
    malformed.root:Destroy()
    print('PASS size menu malformed values normalized without profile rewrite')
end
