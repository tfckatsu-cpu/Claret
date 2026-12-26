local mockBitmapReceipt=dofile('tests/mock-bitmap-receipt.lua')
-- Independent native-shaped MAUI + shape lifecycle witness. No game graphics.
table.getn=table.getn or function(t)return #t end
local base=(arg and arg[1]) or 'ClaretRally'
local scale,clock=1,0
math.mod=math.mod or math.fmod
local controls,draws,units={},{},{}
local groupFail,visible=false,true
local previousDestroyFault=false
local focus,observer,replay,shift=1,false,false,false
local keyFault=false
local selected,idle,unitData={},{},{}
local sync,beat,selectionObserver,driver
local game,world
local counts={warnings=0,measure=0,font=0,remove=0}
local logLines={}
local function property(n)
    return setmetatable({Set=function(self,x) n=x end,SetValue=function(self,x) n=x end}, {__call=function()
        if type(n)=='function' then return n() end
        return n
    end})
end
local function control(parent,kind)
    local c={parent=parent,kind=kind,Left=property(0),Top=property(0),Width=property(0),Height=property(12*scale),Depth=property(0)}
    controls[#controls+1]=c
    c.Right=property(function() return c.Left()+c.Width() end); c.Bottom=property(function() return c.Top()+c.Height() end); function c:SetClipToWidth(v) self.clip=v end
    function c:SetNeedsFrameUpdate(v) self.frame=v end
    c.renderPass=parent and parent.renderPass or 8
    function c:SetRenderPass(mask) self.renderPass=mask end
    function c:DisableHitTest() self.noHit=true end
    function c:SetDropShadow() end
    function c:SetColor(v) self.color=v end
    mockBitmapReceipt(c)
    function c:SetTexture(v,border) self.textureBorder=border; self.texture=v end
    function c:SetColorMask(v) self.mask=v end
    function c:SetUV(...) self.uv={...} end
    function c:SetAlpha(v) self.alpha=v end
    function c:SetSolidColor(v) self.color=v end
    function c:SetText(v) self.value=v end
    function c:SetFont(_,size) self.Height:SetValue(size*scale);counts.font=counts.font+1 end
    function c:GetStringAdvance(v)
        counts.measure=counts.measure+1
        local w=0
        for n=1,#v do w=w+(v:sub(n,n)=='1' and 3.5 or 7)*scale end
        return w
    end
    function c:Show() self.shown=true end
    function c:Hide() self.shown=false end
    function c:Destroy()
        if self.destroyed then return end
        self.destroyed=true;self.shown=false
        if self.OnDestroy then self:OnDestroy() end
    end
    return c
end
local function view(l,t,w,h,mult)
    local v={renderPass=9,Shapes={},Left=property(l),Top=property(t),Width=property(w),Height=property(h),
       Right=property(l+w),Bottom=property(t+h),Depth=property(0)}
    function v:Project(p)
        if self.projectFail then return nil end
        return {x=p[1]*(self.mult or mult),y=p[3]*(self.mult or mult)}
    end
    function v:IsHidden() return self.hidden end
    function v:AddShape(s,id) self.Shapes[id]=s;if self.addFail then error('after acquisition') end end
    function v:RemoveShape(id) counts.remove=counts.remove+1;self.Shapes[id]=nil end
    return v
end
local function unit(id,army)
    local u={id=id,army=army,dead=false}
    function u:GetEntityId() return self.id end
    function u:GetArmy() return self.army end
    function u:IsDead() return self.dead end
    function u:IsInCategory(k) return k=='FACTORY' or k=='STRUCTURE' or k=='LAND' end
    function u:GetInterpolatedPosition()return self.origin end
    function u:GetCommandQueue()if self.onRead then self.onRead() end;return self.queue end
    units[id]=u
    return u
end
local parent=control(nil,'parent');parent.origin='native'
local left,right=view(0,0,2000,1500,1),view(2100,10,2000,1500,1)
game={OriginalFocusArmy=1,GetGameParent=function()return parent end,AddBeatFunction=function(f)beat=f end,RemoveBeatFunction=function(f)assert(beat==f);beat=nil end,ObserveSelection={AddObserver=function(_,f)selectionObserver=f end}}
world={viewLeft=left,viewRight=right}
local module={}
local nativeCalls={show=0,begin=0,ending=0}
local graph=setmetatable({OnCommandGraphShow=function(v)nativeCalls.show=nativeCalls.show+1;return v,nil,'stock show' end,
    OnCommandDragBegin=function()nativeCalls.begin=nativeCalls.begin+1;return 'stock begin' end,
    OnCommandDragEnd=function(event,id)nativeCalls.ending=nativeCalls.ending+1;if id=='fault' then error('stock end failure') end;return event,nil,id end,
    WARN=function()counts.warnings=counts.warnings+1 end},{__index=_G})
assert(loadfile(base..'/hook/lua/ui/game/commandgraph.lua','t',graph))()
local mocks={
    ['/lua/ui/game/commandgraph.lua']=graph,
    ['/lua/ui/game/gamemain.lua']=game,['/lua/ui/game/worldview.lua']=world,
    ['/lua/maui/group.lua']={Group=function(p) if groupFail then error('before acquisition') end;local c=control(p,'group');if p==parent and previousDestroyFault then c.OnDestroy=function()error('native destroy fault')end end;return c end},
    ['/lua/maui/bitmap.lua']={Bitmap=function(p) return control(p,'bitmap') end},
    ['/lua/maui/layouthelpers.lua']={FillParent=function()end,SetDimensions=function()end,AtLeftTopIn=function()end,GetPixelScaleFactor=function() return scale end},
    ['/lua/ui/uiutil.lua']={UIRP_PostGlow=8,CreateText=function(p,v) local c=control(p,'text');c.value=v;return c end},
}
local function load(name)
    if module[name] then return module[name] end
    local env=setmetatable({UnitData=unitData,GetFocusArmy=function()return focus end,IsObserver=function()return observer end,SessionIsReplay=function()return replay end,IsKeyDown=function(key)assert(key=='Shift');if keyFault then error('key query fault')end;return shift end,GetSelectedUnits=function()return selected end,GetIdleFactories=function()return idle end,AddOnSyncCallback=function(f)sync=f end,RemoveOnSyncCallback=function()sync=nil end,SelectUnits=function()error('must not change selection')end,SetIgnoreSelection=function()error('must not alter selection flags')end,Vector=function(x,y,z)return {x,y,z}end,
      GetUnitById=function(id)return units[id]end,IsDestroyed=function(o)return o==nil or o.destroyed end,
      LOG=function(msg)logLines[#logLines+1]=msg end,WARN=function()counts.warnings=counts.warnings+1 end,GetSystemTimeSeconds=function()return clock end,
      UI_DrawLine=function(a,b,c,w)draws[#draws+1]={a=a,b=b,c=c,w=w}end},
      {__index=_G})
    env.import=function(id) return mocks[id] or load(assert(id:match('modules/([^/]+)%.lua$'),id)) end
    assert(loadfile(base..'/modules/'..name..'.lua','t',env))()
    module[name]=env;return env
end
local Runtime=load('Runtime')
local theme={Colors={accentText='ffe5a1b0',canvas='ff080c0a',text='ffe8e8e6',hudValue='ff64ccff',muted='ff929394',warning='fff0b64d'},Metrics={caption=12},Fonts={body='Nunito'}}
local function option(v)return {Get=function()return v end}end
local opts={opacity=option(70),numbers={Get=function()error('legacy numbers must not be read')end},width=option(2),flow=option(true)}
local localize={Text=function(k)return k=='claretrally.capacity' and 'Capacity' or k..': %d' end}
local closes,owned={},{}
local scope={}
function scope:Defer(f) closes[#closes+1]=f end
function scope:Own(x)owned[#owned+1]=x;return x end
local function latestDriver()
    for i=#controls,1,-1 do if controls[i].parent==parent and controls[i].kind=='group' and controls[i].OnFrame then return controls[i] end end
end
function scope:Guard(f)return f end
local function reset()for k in pairs(unitData) do unitData[k]=nil end end
local function factory(id,army,origin,points)
    local f=unit(id,army);f.origin=origin;f.queue={}
    for i,p in ipairs(points) do f.queue[i]={ID=i,type='Move',position=p} end
    unitData[id]={army=army};return f
end
local a=factory('selected',1,{50,3,50},{{150,3,100},{200,3,200}})
local b=factory('busy',1,{400,7,50},{{450,7,100}})
factory('foreign',2,{10,9,10},{{20,9,20}})
selected={a};idle={}
Runtime.Start(scope,opts,theme,localize)
assert(beat and sync and selectionObserver and latestDriver(),'actual Runtime subscription mount')
driver=latestDriver()
local id='ClaretRally.RouteShapes'
local function frame(delta)driver:OnFrame(delta)end
local function render(v)draws={};local shape=v.Shapes[id];if shape then shape:Render() end;return draws end
local function contains(list,y)for _,d in ipairs(list)do if d.a[2]==y or d.b[2]==y then return true end end end
frame()
local l=render(left)
assert(contains(l,3) and contains(l,7) and not contains(l,9),'own selected AND unselected busy known; foreign excluded')
local n=#l
-- Diagnostic reports describe actual visible native-shaped drawing stages,
-- not merely feature registration. No raw unit IDs/coordinates in logs.
assert(logLines[1]:find('feature started',1,true) and logLines[2]:find('routes=2',1,true))
render(right);frame() -- initial renderer receipt, even without stock beat
local beforeLog=#logLines
for i=1,9 do frame();render(left) end
assert(#logLines==beforeLog,'no per-frame diagnostic spam')
for i=1,12 do beat();frame();render(left);render(right) end
local summary=logLines[#logLines]
assert(summary:find('slots=2',1,true) and summary:find('projected=10',1,true) and summary:find('render-callbacks=2',1,true) and tonumber(summary:match('draw%-calls=(%d+)'))>0,'diagnostic observes actual visible shapes and markers')
assert(summary:find('selected=1',1,true),'selection count only')
assert(not summary:find('busy,',1,true) and not summary:find('450',1,true),'diagnostic no raw identifiers/positions')
local beforeShiftShape=left.Shapes[id]
shift=true;beat();frame()
draws={};beforeShiftShape:Render();assert(#draws==0 and not left.Shapes[id],'retired native shape callback remains inert')
assert(#render(left)==0 and #render(right)==0,'physical Shift hides custom world drawing')
local function shownLayer(v)
    for _,c in ipairs(controls) do if c.parent==v and c.kind=='group' and c.shown and not c.destroyed then return true end end
end
assert(not shownLayer(left) and not shownLayer(right) and not left.Shapes[id] and not right.Shapes[id],'physical Shift retires both native registrations and layers')
b.queue[1].position={780,7,320}
shift=false;frame();local fresh=render(left)
local moved=false
for _,d in ipairs(fresh) do if d.b[1]==780 or d.a[1]==780 then moved=true end end
assert(moved and shownLayer(left),'paused Shift release reads fresh actual queue without stock Beat')
b.queue[1].position={450,7,100};beat();frame();assert(#render(left)==n and shownLayer(left),'normal beat retains actual queue')
-- Callback state is authoritative even when Shift is physically false.
local x,y,z=graph.OnCommandGraphShow(true)
assert(x==true and y==nil and z=='stock show' and nativeCalls.show==1)
assert(#render(left)==0 and not shownLayer(left) and not left.Shapes[id],'graph callback immediately retires both drawing layers')
assert(graph.OnCommandDragBegin()=='stock begin' and nativeCalls.begin==1)
graph.OnCommandGraphShow(false);beat();frame()
assert(#render(left)==0 and not shownLayer(left),'graph-out before drag-end still suppresses overlay')
-- Unselected waypoint moves while dragging. Continue sampling actual queue,
-- but do not expose a potentially provisional point until a fresh safe read.
b.queue[1].position={780,7,320};beat();frame();assert(#render(left)==0)
b.queue[1].position={450,7,100}
local packet={kind='native'};local e,m,q=graph.OnCommandDragEnd(packet,42)
assert(e==packet and m==nil and q==42 and nativeCalls.ending==1)
frame();local committed=render(left)
for _,d in ipairs(committed) do assert(d.a[1]~=780 and d.b[1]~=780,'paused drag release never displays stale provisional endpoint') end
assert(#committed==n and shownLayer(left))
-- Reentrant graph begin/end during snapshot invalidates reveal.
b.onRead=function()graph.OnCommandDragBegin();graph.OnCommandDragEnd({},2)end
beat();frame();assert(#render(left)==0,'drag ABA during sampling must wait for fresh snapshot')
b.onRead=nil;beat();frame();assert(#render(left)==n)
graph.OnCommandDragBegin()
b.onRead=function()graph.OnCommandDragEnd({},5)end
beat();assert(#render(left)==0,'sample started under drag must not reveal before fresh read')
b.onRead=nil;frame();assert(#render(left)==n,'next safe frame reads after drag ended during prior sample')
beat();frame();assert(#render(left)==n)
keyFault=true;frame();assert(#render(left)==0 and not shownLayer(left),'failed native key query fails closed')
keyFault=false;beat();frame();assert(#render(left)==n)

-- Selected new factory discovered during a paused simulation, no stock
-- beat; only one frame sample, then stable per-frame projection.
local newly=factory('paused-new',1,{800,14,100},{{850,14,150}})
local reads=0;newly.onRead=function()reads=reads+1 end
selectionObserver({newSelection={newly}});frame()
assert(contains(render(left),14),'paused selection wakes a real route sample')
local afterReads=reads
for i=1,5 do frame();render(left) end
assert(reads==afterReads,'paused selection does not poll queues every frame')
newly.dead=true;beat();frame()
-- World geometry remains identical when a view zooms/pans: native per-frame
-- projection is not a cache key for line positions.
right.mult=2;frame();assert(#render(right)==n and contains(draws,7),'split view zoom retains actual queue world anchors')
-- Unsupported production/attack command cannot become invented route.
b.queue={{ID=1,type='BuildFactory',position={450,7,100}}};beat();frame()
assert(not contains(render(left),7),'false production command removes old route')
b.queue={{ID=1,type='Move',position={450,7,100}}};beat();frame();assert(contains(render(left),7))
-- UI hidden must block immediately and then clean own shapes, not render.
game.gameUIHidden=true;frame(.075)
local dimmed=render(left)
assert(#dimmed>0 and tonumber(dimmed[2].c:sub(1,2),16)<tonumber(l[2].c:sub(1,2),16),'normal HUD hide fades')
frame(.075);assert(left.Shapes[id]==nil and right.Shapes[id]==nil,'hidden retires native registration after fade')
game.gameUIHidden=false;beat();frame();assert(contains(render(left),7),'fresh sample after restored HUD')
-- Lose focus BEFORE stock getter settles.
sync({FocusArmyChanged={new=2,old=1}})
assert(left.Shapes[id]==nil and right.Shapes[id]==nil,'focus notification retires even with stale getter')
beat();frame();assert(not left.Shapes[id],'stale focus getter cannot revive own route')
focus=2;beat();frame();assert(not left.Shapes[id],'foreign perspective no route')
sync({FocusArmyChanged={new=1,old=2}})
focus=1;beat();frame();assert(contains(render(left),3),'fresh own focus rebuild from observed data')
-- Reentrant A→B→A during authoritative queue read must not publish stale route.
local old=b.queue[1].position
b.onRead=function()sync({FocusArmyChanged={new=2,old=1}});sync({FocusArmyChanged={new=1,old=2}})end
beat();frame();assert(not left.Shapes[id],'ABA during queue read invalidates entire old plan')
b.onRead=nil;old[3]=340;beat();frame();assert(contains(render(left),7),'new real observed route rebuild')
-- Dense budget: 7 x 64 nodes + origin => 455 markers, 5 full chains =>325,
-- then remaining exact 59 insufficient. Both views draw whole chains, status honest.
sync({FocusArmyChanged={new=1,old=1}})
reset();selected={};idle={}
for i=1,7 do
 local p={};for j=1,64 do p[j]={30+j,20+i,100+i*140+j}end
 factory('dense'..i,1,{30,20+i,100+i*140},p)
end
beat();frame()
local d=render(left);local present=0
for i=1,7 do if contains(d,20+i) then present=present+1 end end
assert(present==5,'budget keeps five whole chains, never truncates any terminal')
local status
for _,c in ipairs(controls) do if c.shown and c.value and c.value:find('claretrally.limited: 2',1,true) then status=true end end
assert(status,'native Runtime announces 2 omitted whole routes')
-- Safe initial fade, HUD partial hide/show requiring fresh beat, and no
-- fade-out transplant into a replacement world view.
local terminalAlpha
local function activeIconAlpha(v)
    for _,c in ipairs(controls) do
        if c.kind=='bitmap' and c.parent and c.parent.parent==v and c.parent.shown and c.shown and not c.destroyed and c.texture then return c.alpha end
    end
end
graph.OnCommandGraphShow(true)
assert(#render(left)==0 and not shownLayer(left),'native graph hard snaps off at full alpha')
graph.OnCommandGraphShow(false);beat();frame(.03)
terminalAlpha=activeIconAlpha(left);assert(terminalAlpha and math.abs(terminalAlpha-.14)<1e-8,'fresh graph return fade starts at 20% of target')
local baseStroke=render(left)
assert(tonumber(baseStroke[1].c:sub(1,2),16)<80,'outline must fade too, no fixed residual alpha')
frame(.12);assert(math.abs(activeIconAlpha(left)-.7)<1e-8,'full fade ends at configured 70%')
game.gameUIHidden=true;frame(.03);assert(math.abs(activeIconAlpha(left)-.56)<1e-8)
game.gameUIHidden=false;frame(.03);assert(math.abs(activeIconAlpha(left)-.42)<1e-8,'rapid HUD return does not reveal before fresh beat')
beat();frame(.03);assert(math.abs(activeIconAlpha(left)-.56)<1e-8,'fresh HUD return reverses from current fade')
frame(.12)
game.gameUIHidden=true;frame(.03)
local priorLeft=left;left=view(0,0,1800,1200,1);world.viewLeft=left
frame(.03);assert(not priorLeft.Shapes[id] and not left.Shapes[id],'no fading-out route on replaced view')
game.gameUIHidden=false;beat();frame(.15);assert(left.Shapes[id])
-- Direct native driver teardown must release callbacks immediately, even
-- if Core scope disposal follows later. Previously captured callbacks are inert.
local retiredBeat,retiredSync,retiredSelect,retiredFrame=beat,sync,selectionObserver,driver.OnFrame
local retiredShape=left.Shapes[id]
driver:Destroy()
assert(not beat and not sync and not selectionObserver,'driver teardown released all subscriptions')
assert(not left.Shapes[id] and not right.Shapes[id])
retiredBeat();retiredSync({UnitData={}});retiredSelect({newSelection={}});retiredFrame()
draws={};retiredShape:Render();assert(#draws==0 and not left.Shapes[id])
-- Disable is idempotent and uses registered cleanup.
for i=#closes,1,-1 do closes[i]() end
assert(not beat and not sync and not selectionObserver,'all owned callbacks retired')
assert(not left.Shapes[id] and not right.Shapes[id],'all native shapes retired')
-- Activation while Shift is already held, before any graph callback, must
-- not reveal the previously known routes; a different view may appear meanwhile.
shift=true
Runtime.Start(scope,opts,theme,localize);driver=latestDriver();frame()
assert(not left.Shapes[id] and not right.Shapes[id],'startup with Shift held must not publish layers')
shift=false;beat();frame();assert(left.Shapes[id] and right.Shapes[id])
-- A fresh view appearing under the graph receives no overlay until release.
graph.OnCommandGraphShow(true)
local oldRight=right;right=view(1500,20,800,600,1);world.viewRight=right
beat();frame();assert(not right.Shapes[id] and not oldRight.Shapes[id] and not shownLayer(oldRight))
graph.OnCommandGraphShow(false);beat();frame();assert(right.Shapes[id] and not oldRight.Shapes[id])
driver:Destroy();assert(not left.Shapes[id] and not right.Shapes[id])
-- Graph/drag state remains tracked while the feature is not mounted.
graph.OnCommandDragBegin()
Runtime.Start(scope,opts,theme,localize);driver=latestDriver();frame()
assert(not left.Shapes[id] and not right.Shapes[id],'startup during prior native drag')
graph.OnCommandDragEnd({},21);beat();frame();assert(left.Shapes[id] and right.Shapes[id])
driver:Destroy();assert(not left.Shapes[id] and not right.Shapes[id])
-- Direct native driver loss during a user-off lease finalizes exactly
-- once, even before the native control marks itself destroyed.
local finished=0
local toggle=Runtime.Start(scope,opts,theme,localize,function()finished=finished+1 end)
driver=latestDriver();frame(.15);assert(left.Shapes[id])
assert(toggle(false)==true);frame(.03);assert(left.Shapes[id])
driver:Destroy();assert(finished==1 and not beat and not sync and not left.Shapes[id])
driver:Destroy();assert(finished==1)
previousDestroyFault=true
local bad=Runtime.Start(scope,opts,theme,localize,function()finished=finished+1 end)
previousDestroyFault=false
driver=latestDriver();frame(.15);assert(bad(false)==true)
local okDestroy,errDestroy=pcall(driver.Destroy,driver)
assert(not okDestroy and string.find(errDestroy,'native destroy fault',1,true) and finished==2 and not beat and not sync,'native destroy error cannot strand retirement')
-- A stale unsubscription cannot remove a new observer. Its fault cannot
-- suppress stock calls or replace the predecessor's result/error.
local count=0
local prior=graph.ClaretRallyWatchGraph(function()error('retired')end)
local current=graph.ClaretRallyWatchGraph(function()count=count+1 end)
prior();graph.OnCommandGraphShow(true);assert(count==2)
current();graph.OnCommandGraphShow(false);assert(count==2)
local off=graph.ClaretRallyWatchGraph(function()error('observer fault')end)
local before=nativeCalls.show
assert(graph.OnCommandGraphShow(true)==true and nativeCalls.show==before+1)
off();graph.OnCommandGraphShow(false)
graph.OnCommandDragBegin();local ok,err=pcall(graph.OnCommandDragEnd,{},'fault')
assert(not ok and string.find(err,'stock end failure',1,true),'stock failure propagated')
print('Independent actual Runtime+Ledger+View PASS: own selected/busy routes, native graph/drag priority, hidden, split zoom, false command, early focus/ABA, dense full-chain cap, cleanup; no orders or capture.')
