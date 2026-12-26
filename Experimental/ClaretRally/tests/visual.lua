local mockBitmapReceipt=dofile('tests/mock-bitmap-receipt.lua')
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
    c.Right=property(function() return c.Left()+c.Width() end); c.Bottom=property(function() return c.Top()+c.Height() end); function c:SetClipToWidth(v) self.clip=v end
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
    function c:Destroy() self.destroyed=true;self.shown=false end
    return c
end
local function view(l,t,w,h,mult)
    local v={renderPass=9,Shapes={},Left=property(l),Top=property(t),Width=property(w),Height=property(h),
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
    ['/lua/ui/uiutil.lua']={UIRP_PostGlow=8,CreateText=function(p,v) local c=control(p,'text');c.value=v;return c end},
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
    local r={id=id,unit=unit(id,1),serial=#owner.plan+1,domain='LAND'}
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
    assert(origin.Width()==10 and origin.Height()==10 and near(origin.uv[1],5/15) and near(origin.uv[2],5/15),'correct native UV crop')
    local terminal=slot.icons[2]
    assert(math.abs((terminal.Left()+terminal.Width()/2)-(l+110))<=.5 and math.abs((terminal.Top()+terminal.Height()/2)-(top+75))<=.5,'centered terminal ring anchor')
    for _,c in ipairs(slot.icons) do assert(c.noHit,'icons click-through') end
    assert(not slot.labels and not slot.labelBacks and not slot.labelLayer,'no legacy number controls')
    assert(slot.layer.noHit and not slot.status,'no unused hidden status control')
end
-- Legacy number flag cannot create any labels; scale still updates points.
scale=1.5
assert(V.Frame(s))
assert(not s.labels and not s.labelLayer and s.icons[2].Width()==41,'scale updates marker, not numbers')
-- Hidden state must not draw; bad projection cannot leave prior icon visible.
visible=false;draws={};s.shape:Render();assert(#draws==0 and not V.Frame(s),'hidden owner does no draw')
visible=true;s.view.projectFail=true;assert(V.Frame(s))
assert(#s.icons==0,'projection invalid destroys visible controls')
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
-- Dense, well-separated points: exact anchors and status, no legacy digits.
scale=1
owner.plan={};owner.ledger.records={};owner.ledger.unknown=2;owner.ledger.limited=3;owner.ledger.discoveryLimited=true;owner.omitted=4
local dense=view(0,0,3000,3000,1)
for i=1,120 do
    local x=30+(i%12)*210;local z=60+math.floor(i/12)*210
    add('d'..i,{x,1,z},{{x+40,1,z+42}})
end
local q=assert(V.Attach(owner,dense));assert(V.Frame(q))
local icons=0
for _,c0 in ipairs(q.icons) do if c0.shown then icons=icons+1 end end
assert(icons==240 and not q.labels and not q.labelLayer,'dense actual markers without number controls')
assert(q.status.noHit and q.status.value:find('claretrally.unknown: 2',1,true) and q.status.value:find('claretrally.limited: 7',1,true) and q.status.value:find('Capacity',1,true),'honest separate budget/unknown status')
V.Destroy(q)

-- New requested minimalist flow: actual ordered two-leg bent route, with no
-- arrows/pennants. Highlight is a subset of a native leg, never a chord.
owner.plan={};owner.ledger.records={};owner.ledger.unknown=0;owner.ledger.limited=0;owner.ledger.discoveryLimited=false;owner.omitted=0
local bend=add('bend',{100,3,100},{{120,3,100},{120,3,120}})
assert(#bend.geometry.links==2 and #bend.geometry.markers==3 and not bend.geometry.arrows,'points plus actual links only')
local r1,r2=view(0,0,500,500,1),view(600,50,500,500,1)
local x1,x2=assert(V.Attach(owner,r1)),assert(V.Attach(owner,r2))
local function renderSlot(slot)draws={};slot.shape:Render();return draws end
-- Native world lines stay exact; the new feathered flow uses the same
-- screen atlas as the fallback. Inspect actual projected drawable pieces.
local function glows(slot)
    local pieces=slot.glintRecords[bend] or {}
    return pieces
end
local seen,changes,crossed,prev=0,0,false,nil
owner.config.flow=true
for step=0,200 do
    clock=step/20
    assert(V.Frame(x1) and V.Frame(x2))
    assert(#renderSlot(x1)==4 and #renderSlot(x2)==4,'only exact native base links')
    local g,h=glows(x1),glows(x2)
    if g[1] and g[2] then crossed=true end
    for i=1,2 do
        local c,d=g[i],h[i]
        assert((c~=nil)==(d~=nil),'same clock same glow split')
        if c then
            assert(c.texture:find('line-',1,true) and not c.texture:find('line-glow.png',1,true) and c.mask=='ff64ccff','soft flow atlas and semantic color')
            local x,y=c.Left()+c.Width()*.5,c.Top()+c.Height()*.5
            assert((math.abs(y-100)<=1 and x>=99 and x<=121) or
                (math.abs(x-120)<=1 and y>=99 and y<=121),'pulse center lies on actual native leg, not a corner chord')
            assert(math.abs(d.Left()-c.Left()-600)<1 and math.abs(d.Top()-c.Top()-50)<1,'split projected positions')
            seen=seen+1
            local sig=string.format('%.3f %.3f',x,y)
            if prev and sig~=prev then changes=changes+1 end
            prev=sig
        end
    end
end
assert(seen>10 and changes>10 and crossed,'glow moves and crosses a bend as two exact nonchord legs')
owner.config.flow=false
for _,scl in ipairs({1,1.25,2}) do
    scale=scl
    for tier,w0 in ipairs({.18,.27,.405}) do
        owner.config.width=tier
        local trace=renderSlot(x1)
        assert(#trace==4,'no arrows/glow when flow disabled')
        assert(near(trace[3].w,w0*scl) and near(trace[1].w,trace[3].w*1.32),'independent explicit line width and UI scale')
    end
    assert(V.Frame(x1))
    local ring=x1.icons[3]
    assert(ring.shown and ring.texture:find('terminal.png',1,true),'distinct terminal ring texture')
    local size=math.floor(27*scl+.5)
    assert(ring.Width()==size and ring.Height()==size,'ring size logical×UI scale once')
    assert(math.abs(ring.Left()+ring.Width()/2-120)<=.5 and math.abs(ring.Top()+ring.Height()/2-120)<=.5,'ring center true projected waypoint (pixel round only)')
end
V.Destroy(x1);V.Destroy(x2)
print('Independent visual flow heldouts PASS: crossing, split clipping/UV/ring, scale 1/1.25/2, glow bounded across bend/current segment, hidden/project failure, stale handle, foreign cleanup, two acquisition failures, density/cap status and noncapture.')
