-- Independent native-shaped MAUI + shape lifecycle witness. No game graphics.
table.getn=table.getn or function(t)return #t end
local base=(arg and arg[1]) or 'ClaretRally'
local scale,clock=1,0
math.mod=math.mod or math.fmod
local controls,draws,units={},{},{}
local groupFail,visible=false,true
local counts={warnings=0,measure=0,font=0,remove=0}
local function property(n)
    return setmetatable({Set=function(self,x) n=x end,SetValue=function(self,x) n=x end}, {__call=function()
        if type(n)=='function' then return n() end
        return n
    end})
end
local function control(parent,kind)
    local c={parent=parent,kind=kind,Left=property(0),Top=property(0),Width=property(0),Height=property(12*scale),Depth=property(0)}
    controls[#controls+1]=c
    c.Right=property(function() return c.Left()+c.Width() end); function c:SetClipToWidth(v) self.clip=v end
    function c:DisableHitTest() self.noHit=true end
    function c:SetDropShadow() end
    function c:SetColor(v) self.color=v end
    function c:SetTexture(v) self.texture=v end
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
    function c:Destroy() self.destroyed=true;self.shown=false end
    return c
end
local function view(l,t,w,h,mult)
    local v={Shapes={},Left=property(l),Top=property(t),Width=property(w),Height=property(h),
       Right=property(l+w),Bottom=property(t+h),Depth=property(0)}
    function v:Project(p)
        if self.projectFail then return nil end
        return {x=p[1]*mult,y=p[3]*mult}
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
    function u:IsInCategory(k) return k=='FACTORY' or k=='STRUCTURE' end
    units[id]=u
    return u
end
local module={}
local mocks={
    ['/lua/maui/group.lua']={Group=function(p) if groupFail then error('before acquisition') end;return control(p,'group') end},
    ['/lua/maui/bitmap.lua']={Bitmap=function(p) return control(p,'bitmap') end},
    ['/lua/maui/layouthelpers.lua']={FillParent=function()end,AtLeftTopIn=function()end,GetPixelScaleFactor=function() return scale end},
    ['/lua/ui/uiutil.lua']={CreateText=function(p,v) local c=control(p,'text');c.value=v;return c end},
}
local function load(name)
    if module[name] then return module[name] end
    local env=setmetatable({Vector=function(x,y,z)return {x,y,z}end,
      GetUnitById=function(id)return units[id]end,IsDestroyed=function(o)return o==nil or o.destroyed end,
      WARN=function()counts.warnings=counts.warnings+1 end,GetSystemTimeSeconds=function()return clock end,
      UI_DrawLine=function(a,b,c,w)draws[#draws+1]={a=a,b=b,c=c,w=w}end},
      {__index=_G})
    env.import=function(id) return mocks[id] or load(assert(id:match('modules/([^/]+)%.lua$'),id)) end
    assert(loadfile(base..'/modules/'..name..'.lua','t',env))()
    module[name]=env;return env
end
local G,L,V=load('Geometry'),load('Ledger'),load('View')
local owner={config={opacity=.8,width=2,numbers=true,flow=false},theme={Colors={
      accentText='ffe5a1b0',canvas='ff080c0a',text='ffe8e8e6',hudValue='ff64ccff',muted='ff929394',warning='fff0b64d'},
      Metrics={caption=12},Fonts={body='Nunito'}},
      ledger=L.New(1),plan={},omitted=0,canDraw=function(v)return visible and not v.hidden end,
      localize=function(k)return k=='claretrally.capacity' and 'Capacity' or k..': %d' end}
local function add(id,origin,points)
    local r={id=id,unit=unit(id,1),serial=#owner.plan+1}
    local queue={}
    for i,p in ipairs(points) do queue[i]={kind='Move',position=p,id=i} end
    r.geometry=G.Build(origin,queue);owner.ledger.records[id]=r;owner.plan[#owner.plan+1]=r
    return r
end
local id='ClaretRally.RouteShapes'
local a,b=view(0,0,200,120,1),view(300,40,200,120,1)
local first=add('a',{2,3,2},{{110,3,75}})
local second=add('b',{100,1,5},{{2,1,75}})
local s,t=assert(V.Attach(owner,a)),assert(V.Attach(owner,b))
local function near(a,b) return math.abs(a-b)<.00001 end
local function same(a,b) return a[1]==b[1] and a[2]==b[2] and a[3]==b[3] end
s.shape:Render()
assert(#draws>=4 and #draws%2==0,'native geometry two passes')
local n=#draws/2
for i=1,n do
    local under,stroke=draws[i],draws[i+n]
    assert(same(under.a,stroke.a) and same(under.b,stroke.b) and under.w>stroke.w,'all exact underlays before all strokes')
    assert(under.c:sub(3)=='080c0a' and stroke.c:sub(3)~='080c0a','semantic crossing colors')
end
assert(V.Frame(s) and V.Frame(t))
for _,slot in ipairs({s,t}) do
    local origin=slot.icons[1]
    local l,top=slot.view.Left(),slot.view.Top()
    assert(origin.shown and origin.Left()==l and origin.Top()==top,'partial origin clipped to correct split viewport')
    assert(origin.Width()==8 and origin.Height()==8 and near(origin.uv[1],3/11) and near(origin.uv[2],3/11),'correct native UV crop')
    local terminal=slot.icons[2]
    assert(terminal.Left()==l+103 and terminal.Top()==top+68,'centered terminal ring anchor')
    for _,c in ipairs(slot.icons) do assert(c.noHit,'icons click-through') end
    for _,c in ipairs(slot.labels) do assert(c.noHit,'labels click-through') end
    for _,c in ipairs(slot.labelBacks) do assert(c.noHit,'label backs click-through') end
    assert(slot.layer.noHit and slot.status.noHit,'layer and status click-through')
end
local c=s.labels[1];local back=s.labelBacks[1]
assert(c.shown and c.Left()==back.Left()+math.floor((back.Width()-c:GetStringAdvance(c.value))/2),'initial dynamic text width')
local m=counts.measure
first.geometry.markers[2].index=10
scale=1.5
assert(V.Frame(s))
c=s.labels[1];back=s.labelBacks[1]
assert(c.shown and c.value=='10' and counts.measure>m,'scale change and actual digit width refreshed')
assert(c.Left()==back.Left()+math.floor((back.Width()-c:GetStringAdvance('10'))/2),'label natural measured centering')
assert(c.Top()==back.Top()+math.floor((back.Height()-c.Height())/2),'label measured vertical centering')
-- Hidden state must not draw; bad projection cannot leave prior icon visible.
visible=false;draws={};s.shape:Render();assert(#draws==0 and not V.Frame(s),'hidden owner does no draw')
visible=true;s.view.projectFail=true;assert(V.Frame(s))
for _,icon in ipairs(s.icons) do assert(icon.shown==false,'projection invalid retires visible controls') end
s.view.projectFail=false
-- Old handle cannot paint even before next sample.
units['a']=unit('a',1)
draws={};s.shape:Render()
for _,line in ipairs(draws) do assert(line.a[2]~=3 and line.b[2]~=3,'reused raw ID did not draw retired route') end
-- Native ID identity, failure before / after acquisition, retired trash.
local old=s.shape
local foreign={}
a.Shapes[id]=foreign
local before=counts.remove;V.Destroy(s);assert(a.Shapes[id]==foreign and counts.remove==before,'foreign shape never removed')
a.Shapes[id]=nil
local replacement=assert(V.Attach(owner,a))
old:Destroy();assert(a.Shapes[id]==replacement.shape and V.Owns(replacement),'retired shape destroy cannot affect replacement')
V.Destroy(replacement);assert(a.Shapes[id]==nil)
before=counts.remove;groupFail=true;assert(V.Attach(owner,a)==nil);groupFail=false
assert(counts.remove==before,'before-acquisition failure must not RemoveShape absent key')
a.addFail=true;assert(V.Attach(owner,a)==nil);assert(counts.remove==before+1 and a.Shapes[id]==nil,'after-acquisition failure cleans exact own key')
a.addFail=false
V.Destroy(t)
-- Dense, well-separated points: labels capped but never suppress anchors.
scale=1
owner.plan={};owner.ledger.records={};owner.ledger.unknown=2;owner.ledger.limited=3;owner.ledger.discoveryLimited=true;owner.omitted=4
local dense=view(0,0,3000,3000,1)
for i=1,120 do
    local x=30+(i%12)*210;local z=60+math.floor(i/12)*210
    add('d'..i,{x,1,z},{{x+40,1,z+42}})
end
local q=assert(V.Attach(owner,dense));assert(V.Frame(q))
local icons,labels=0,0
for _,c0 in ipairs(q.icons) do if c0.shown then icons=icons+1 end end
for _,c0 in ipairs(q.labels) do if c0.shown then labels=labels+1 end end
assert(icons==240 and labels==96,'dense label budget preserves exact markers')
assert(q.status.value:find('claretrally.unknown: 2',1,true) and q.status.value:find('claretrally.limited: 7',1,true) and q.status.value:find('Capacity',1,true),'honest separate budget/unknown status')
V.Destroy(q)

-- New requested minimalist flow: actual ordered two-leg bent route, with no
-- arrows/pennants. Highlight is a subset of a native leg, never a chord.
owner.plan={};owner.ledger.records={};owner.ledger.unknown=0;owner.ledger.limited=0;owner.ledger.discoveryLimited=false;owner.omitted=0
local bend=add('bend',{100,3,100},{{120,3,100},{120,3,120}})
assert(#bend.geometry.links==2 and #bend.geometry.markers==3 and not bend.geometry.arrows,'points plus actual links only')
local r1,r2=view(0,0,500,500,1),view(600,50,500,500,1)
local x1,x2=assert(V.Attach(owner,r1)),assert(V.Attach(owner,r2))
local function renderSlot(slot)draws={};slot.shape:Render();return draws end
local function onNativeLeg(a,b)
    local horizontal=near(a[3],100) and near(b[3],100) and a[1]>=100 and a[1]<=120 and b[1]>=100 and b[1]<=120
    local vertical=near(a[1],120) and near(b[1],120) and a[3]>=100 and a[3]<=120 and b[3]>=100 and b[3]<=120
    return (horizontal or vertical) and near(a[2],3) and near(b[2],3)
end
local seen,changes,crossed,prev=0,0,false,nil
owner.config.flow=true
for step=0,200 do
    clock=step/20
    local trace=renderSlot(x1)
    assert(#trace>=4 and #trace<=6,'bounded max two highlight lines per route')
    local rendered=renderSlot(x2)
    assert(#rendered==#trace,'same clock same glow split')
    for i,d in ipairs(trace) do
        assert(same(d.a,rendered[i].a) and same(d.b,rendered[i].b),'split geometry and phase identical')
        if i>4 then
            assert(onNativeLeg(d.a,d.b) and not same(d.a,d.b),'moving highlight must lie on one actual nonzero native segment')
            assert(d.c:sub(3)=='64ccff','glow semantic color')
        end
    end
    if #trace==6 then crossed=true end
    if #trace>4 then
        seen=seen+1
        local d=trace[#trace]
        local sig=table.concat({d.a[1],d.a[3],d.b[1],d.b[3]},',')
        if prev and sig~=prev then changes=changes+1 end
        prev=sig
    end
end
assert(seen>10 and changes>10 and crossed,'glow moves and crosses a bend as two exact nonchord legs')
owner.config.flow=false
for _,scl in ipairs({1,1.25,2}) do
    scale=scl
    for tier,w0 in ipairs({.12,.18,.27}) do
        owner.config.width=tier
        local trace=renderSlot(x1)
        assert(#trace==4,'no arrows/glow when flow disabled')
        assert(near(trace[3].w,w0*scl) and near(trace[1].w,trace[3].w*1.9),'independent explicit line width and UI scale')
    end
    assert(V.Frame(x1))
    local ring=x1.icons[3]
    assert(ring.shown and ring.texture:find('terminal.png',1,true),'distinct terminal ring texture')
    local size=math.floor(15*scl+.5)
    assert(ring.Width()==size and ring.Height()==size,'ring size logical×UI scale once')
    assert(math.abs(ring.Left()+ring.Width()/2-120)<=.5 and math.abs(ring.Top()+ring.Height()/2-120)<=.5,'ring center true projected waypoint (pixel round only)')
end
V.Destroy(x1);V.Destroy(x2)
print('Independent visual flow heldouts PASS: crossing, split clipping/UV/ring, scale 1/1.25/2, label digit metrics, glow bounded across bend/current segment, hidden/project failure, stale handle, foreign cleanup, two acquisition failures, density/cap status and noncapture.')
