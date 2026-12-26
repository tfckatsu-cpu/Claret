-- Focused geometry regression for the installable View.lua, independent of test.lua.
-- texlua Experimental/ClaretReclaim/tests/view-regression.lua [modules] [FAF3841-root|-] [index-file] [settings-file]
-- Optional stock path runs the pinned Lua font, layout and CreateText bodies verbatim.
-- World/control geometry is modeled; no engine, graphics driver, frame-time claim or orders.
local modules=arg[1] or 'Experimental/ClaretReclaim/ClaretReclaim/modules'
local stock=arg[2] and arg[2]~='-' and arg[2] or nil
local idxPath=arg[3] or modules..'/Index.lua'
local setPath=arg[4] or modules..'/Settings.lua'
local passed,failed=0,0
local function run(name,fn)
    local ok,err=pcall(fn); print((ok and 'PASS ' or 'FAIL ')..name..(ok and '' or ': '..tostring(err)))
    if ok then passed=passed+1 else failed=failed+1 end
end
local function eq(got,want,label) assert(got==want, (label or 'value')..': got '..tostring(got)..', expected '..tostring(want)) end
local function has(s,sub,label) assert(s and string.find(s,sub,1,true),label..': '..tostring(s)) end
local function read(path) local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return s end
local function copy(t)local q={};for k,v in pairs(t) do q[k]=v end;return q end
local function lazy(value)
    local p={v=value}
    function p:Set(v) self.v=v end
    p.SetFunction,p.SetValue=p.Set,p.Set
    return setmetatable(p,{__call=function(self)
        local v=self.v;if type(v)=='function' then return v() end;return v
    end})
end
local function attachGlobal(path,env,name)
    local body=assert(string.match(read(stock..'/'..path),'\n(function '..name..'%b()%s.-\nend)'),'missing '..name)
    assert(load(body,'@stock/'..path..':'..name,'t',env))()
end
local function attachMethod(path,env,owner,name)
    local body=assert(string.match(read(stock..'/'..path),'\n    '..name..' = (function%b()%s.-\n    end),'),'missing method '..name)
    owner[name]=assert(load('return '..body,'@stock/'..path..':'..name,'t',env))()
end
local function make(viewFile)
    local f={mouse={-20,-20},projected=0,projectionCalls=0,singleCalls=0,batchCalls=0,unprojected=0,controls={},writes=0,queries=0,measured=0,cameras={}}
    local gl=setmetatable({table=copy(table),math=copy(math),__language='us'},{__index=_G})
    gl._G=gl; gl.table.getn=function(t)return #t end; gl.math.mod=math.fmod; gl.math.huge=nil
    gl.IsDestroyed=function(c)return c.dead==true end
    gl.Vector2=function(x,y)return {x,y} end; gl.GetMouseScreenPos=function()return f.mouse end
    gl.GetCamera=function(name)return f.cameras[name] end
    local layout=setmetatable({pixelScaleFactor=1,MathFloor=math.floor,MathCeil=math.ceil},{__index=gl})
    if stock then
        for _,n in ipairs({'SetPixelScaleFactor','GetPixelScaleFactor','ScaleNumber','AtLeftIn','AtTopIn','AtRightIn','AtBottomIn','AnchorToBottom','FillHorizontally','FillVertically','AtLeftTopIn','FillParent','Below'}) do
            attachGlobal('lua/maui/layouthelpers.lua',layout,n)
        end
    else
        function layout.GetPixelScaleFactor() return layout.pixelScaleFactor end
        function layout.SetPixelScaleFactor(s) layout.pixelScaleFactor=s end
        function layout.ScaleNumber(n) return math.floor(n*layout.pixelScaleFactor) end
        function layout.AtLeftTopIn(c,p,x,y) c.Left:Set(function()return p.Left()+layout.ScaleNumber(x or 0)end);c.Top:Set(function()return p.Top()+layout.ScaleNumber(y or 0)end)end
        function layout.FillParent(c,p)c.Left:Set(function()return p.Left()end);c.Top:Set(function()return p.Top()end);c.Right:Set(function()return p.Right()end);c.Bottom:Set(function()return p.Bottom()end)end
        function layout.Below(c,p,n)c.Left:Set(function()return p.Left()end);c.Top:Set(function()return p.Bottom()+layout.ScaleNumber(n or 0)end)end
    end
    local methods={}
    if stock then
        for _,n in ipairs({'SetFont','_internalSetFont','SetClipToWidth'}) do
            attachMethod('lua/maui/text.lua',setmetatable({ScaleNumber=layout.ScaleNumber},{__index=gl}),methods,n)
        end
    else
        function methods:SetFont(font,points) self:SetNewFont(font,layout.ScaleNumber(points)) end
        function methods:SetClipToWidth(on)
            self:SetNewClipToWidth(on);if on then self.Width:Set(function()return self.Right()-self.Left()end) end
        end
    end
    local function control(kind,parent)
        local c=setmetatable({kind=kind,kids={},parent=parent,_font={_family=lazy('native'),_pointsize=lazy(11)},fontPx=11,txt='',clip=false},{__index=methods})
        f.controls[#f.controls+1]=c;if parent then parent.kids[#parent.kids+1]=c end
        c.Left,c.Top,c.Width,c.Height,c.Depth=lazy(0),lazy(0),lazy(1),lazy(1),lazy(0)
        c.Right,c.Bottom=lazy(function()return c.Left()+c.Width()end),lazy(function()return c.Top()+c.Height()end)
        for _,key in ipairs{'Left','Top','Width','Height','Depth','Right','Bottom'} do
            local prop=c[key];local old=prop.Set
            local function changed(self,value) f.writes=f.writes+1;return old(self,value)end
            prop.Set,prop.SetValue,prop.SetFunction=changed,changed,changed
        end
        function c:GetStringAdvance(s) f.measured=f.measured+1;return (utf8.len(s) or #s)*self.fontPx*.53 end
        c.TextAdvance=function()return c:GetStringAdvance(c.txt)end
        function c:SetNewFont(font,points) self.fontFamily,self.fontPx=font,points;self.Height:Set(points) end
        function c:SetText(s) self.txt=s;f.writes=f.writes+1 end
        function c:SetColor(s) self.color=s;f.writes=f.writes+1 end;c.SetSolidColor=c.SetColor;c.SetColorMask=c.SetColor
        function c:SetTexture(s) self.texture=s;f.writes=f.writes+1 end
        function c:SetUV(a,b,d,e) self.uv={a,b,d,e};f.writes=f.writes+1 end
        function c:SetDropShadow(v) self.shadow=v end;function c:SetNewClipToWidth(v) self.clip=v end
        function c:DisableHitTest() self.transparent=true end
        function c:Hide() self.hidden=true;f.writes=f.writes+1 end;function c:Show() self.hidden=false;f.writes=f.writes+1 end
        function c:IsHidden() return self.hidden or (self.parent and self.parent:IsHidden()) or false end
        function c:Destroy() if self.dead then return end;self.dead=true;for _,k in ipairs(self.kids)do k:Destroy()end end
        return c
    end
    local ui=setmetatable({bodyFont='native',fontColor='ffffffff',LOC=function(s)return s end,UIFile=function(name)return name end,
        Text=function(p)return control('text',p)end},{__index=gl})
    if stock then attachGlobal('lua/ui/uiutil.lua',ui,'CreateText')
    else function ui.CreateText(p,s,n,font,shadow)local c=ui.Text(p);c:SetFont(font,n);c:SetText(s);c:SetDropShadow(shadow);return c end end
    local inputs={['/lua/maui/group.lua']={Group=function(p)return control('group',p)end},['/lua/maui/bitmap.lua']={Bitmap=function(p)return control('dot',p)end},
        ['/lua/ui/uiutil.lua']=ui,['/lua/maui/layouthelpers.lua']=layout}
    local function loadModule(file)
        local m=setmetatable({}, {__index=gl});assert(loadfile(file,'t',m))();return m
    end
    gl.import=function(path)return assert(inputs[path],path)end
    local ind=loadModule(idxPath)
    local query=ind.Query
    ind.Query=function(...) f.queries=f.queries+1;return query(...)end
    f.data=ind;inputs['/mods/ClaretReclaim/modules/Index.lua']=ind
    local settings=loadModule(setPath);inputs['/mods/ClaretReclaim/modules/Settings.lua']=settings
    f.module=loadModule(viewFile or modules..'/View.lua');f.index=ind.New();f.layout=layout
    f.opts={version=1,claret_exact_probe=1,claret_exact_command=1,claret_exact_font=11,claret_exact_markers=256,claret_exact_min=0,
        theme={Colors={hudMass='ff97fd65',warning='fff0b64d',danger='fff06b7a',text='ffe8e8e6',muted='ff929394',hudValue='ffffffff',success='ff99bd69',hudEnergy='ffffd426',hudDamage='ffff676d'},
               Fonts={body='Nunito',heading='Nunito SemiBold'},Metrics={caption=12,label=13,secondaryText=14,text=16}}}
    f.opts.text=function(key)return assert(settings.Strings.en[key],key)end
    function f.apply(t) ind.Apply(f.index,t) end
    function f.set(k,val)f.opts[k]=val;f.opts.version=f.opts.version+1 end
    function f.world(l,t,w,h,pan)
        local view=control('world')
        view.Left:Set(l);view.Top:Set(t);view.Width:Set(w);view.Height:Set(h);view.pan=pan or 0;view.zoom=1;view.pitch=.5
        view._cameraName='fixture-'..tostring(view)
        f.cameras[view._cameraName]={SaveSettings=function()
            if view.unknownCamera then return nil end
            return {Focus={x=view.pan,y=0,z=0},Heading=0,Pitch=view.pitch,Zoom=view.zoom}
        end}
        local function actual(w,p)
            if w.nilProject or w.missingX==p[1] then return nil end
            local x=(p[1]-(w.renderPan or w.pan))*(w.renderZoom or w.zoom)
            local y=(p[3]-(w.renderPitch or w.pitch)*p[2]-(w.renderZ or w.panZ or 0))*(w.renderZoom or w.zoom)
            local a=w.renderRotation or 0
            return {x=x*math.cos(a)-y*math.sin(a),y=x*math.sin(a)+y*math.cos(a)}
        end
        view.actual=actual
        function view:Project(p)
            f.projectionCalls=f.projectionCalls+1;f.singleCalls=f.singleCalls+1;f.projected=f.projected+1
            local v=actual(self,p)
            if v and self.sharedVector then
                self.vector=self.vector or {};self.vector.x,self.vector.y=v.x,v.y;return self.vector
            end
            return v
        end
        function view:ProjectMultiple(points)
            f.projectionCalls=f.projectionCalls+1;f.batchCalls=f.batchCalls+1
            if self.nilBatch then return end
            local sc={}
            for i,world in ipairs(points) do
                local p=actual(self,world)
                if p then
                    if self.staleBatch and i>1 and self.lastBatch and self.lastBatch[i] then sc[i]=self.lastBatch[i]
                    else sc[i]={p.x,p.y} end
                end
            end
            self.lastBatch=sc
            f.projected=f.projected+#points;return sc
        end
        return view
    end
    -- Orthographic pitched camera above flat ground. Nonzero Y changes the
    -- projection; ground unprojection uses absolute event pixels. The two
    -- functions are inverse at Y=0, not for elevated wrecks.
    gl.UnProject=function(w,p)
        f.unprojected=f.unprojected+1;if w.invalid then return nil end
        if w.invalidMargin and (p[1]<w.Left() or p[1]>w.Right() or p[2]<w.Top() or p[2]>w.Bottom()) then
            if w.invalidMargin=='error' then error('outside native ray') end
            if w.invalidMargin=='collapsed' then return {0,0,0} end
            if w.invalidMargin=='scalar' then return 7 end
            return nil
        end
        local x,y=(p[1]-w.Left())/w.zoom+w.pan,(p[2]-w.Top())/w.zoom+(w.panZ or 0)
        if w.lensShift and x>50 and x<250 and y>50 and y<250 then x=x+w.lensShift end
        return {x,0,y}
    end
    f.world0=f.world(93,41,860,360);f.slot=f.module.Create(f.world0,f.opts)
    function f.step(dt,slot)f.module.Frame(slot or f.slot,f.index,f.opts,dt or .12)end
    function f.aim(x,y,w)w=w or f.world0;f.mouse={w.Left()+x,w.Top()+y}end
    return f
end
local function rec(m,x,y,z)return {mass=m,position={x,y,z}}end
local function distinct(text,need)
    local last=0
    for _,v in ipairs(need)do local at=assert(string.find(text,v,1,true),'missing '..v..': '..text);assert(at>last,'wrong order: '..text);last=at end
end
run('returned-to-sampled-camera does not leave a stale pose or moving HUD',function()
    local f=make();f.apply({[18]=rec(80,160,20,145)});f.step()
    f.world0.pan=12;f.step(.11)
    local start=f.slot.dots[1].Left()
    f.world0.pan=29;f.step(.036);assert(f.slot.dots[1].Left()~=start,'intermediate did not repaint');has(f.slot.header.txt,'80 M','full current total on moving frame')
    f.world0.pan=12;f.step(.001);eq(f.slot.dots[1].Left(),start,'immediate A/B/A');for _=1,120 do f.step(1/60) end
    eq(f.slot.dots[1].Left(),start,'settled x after A/B/A');has(f.slot.header.txt,'80 M','settled total')
    local projections=f.projected;for _=1,120 do f.step(1/60) end;eq(f.projected,projections+120,'one actual selected projection per settled visible render callback')
end)
run('XYZ anchors respect viewport origin once at fractional scale',function()
    local f=make();f.layout.SetPixelScaleFactor(1.25);f.apply({[1]=rec(70,80.25,24,120),[2]=rec(200,150.5,50,175)});f.step()
    local d=f.slot.dots[1];eq(d.Left(),math.floor(93+150.5-d.Width()/2+.5),'device x')
    eq(d.Top(),math.floor(41+150-d.Height()/2+.5),'elevated y');has(f.slot.header.txt,'270 M','total')
end)
run('live scale writes fresh header, pointer and labels using stock eager SetFont',function()
    local f=make();f.aim(70,60);f.apply({[1]=rec(20,70,0,60)});f.step()
    local bases={f.slot.header.fontPx,f.slot.detail.fontPx,f.slot.labels[1].fontPx}
    if f.slot.groundDetail then bases[4]=f.slot.groundDetail.fontPx end
    f.layout.SetPixelScaleFactor(1.5);f.step()
    for i,c in ipairs({f.slot.header,f.slot.detail,f.slot.labels[1],f.slot.groundDetail}) do eq(c.fontPx,math.floor(bases[i]*1.5),'scaled font '..i)end
end)
local function field(f)
    f.aim(150,120);f.apply({[9]=rec(11,150,0,120),[2]=rec(160,154,0,120),[3]=rec(170,155,0,120),
        [4]=rec(185,156,0,120),[5]=rec(150,150,40,140),[6]=rec(200,150,40,120)})
end
run('three nearest painted centers are not three heaviest ground hits',function()
    local f=make();field(f);f.step()
    local d=f.slot.detail.txt;distinct(d,{'#5:', '#9:', '#2:'});has(d,'(+2)','painted extras')
    assert(not string.find(d,'#6:',1,true),'ground-only prop displaced a painted hit')
    has(f.slot.groundDetail.txt,'5 / 726 M','precise uncapped ground total, not painted total')
end)
run('below-filter and over-budget hits retain actual ground IDs, sum and own +N',function()
    local f=make();field(f);f.set('claret_exact_min',500);f.step()
    eq(f.slot.nd,0,'filtered dots');distinct(f.slot.detail.txt,{'#6:','#4:','#3:'});has(f.slot.detail.txt,'(+2)','ground extras')
    has(f.slot.groundDetail.txt,'5 / 726 M','unfiltered ground')
    f.set('claret_exact_min',0);f.set('claret_exact_markers',32)
    local far={};for i=20,69 do far[i]=rec(800+i,350+i,0,240) end
    f.apply(far);f.step();f.step();eq(f.slot.nd,32,'paint cap');distinct(f.slot.detail.txt,{'#6:','#4:','#3:'});has(f.slot.groundDetail.txt,'5 / 726 M','uncapped ground')
end)
run('raw string identities differ from lookalike numbers and never add HUD lines',function()
    local f=make();f.aim(120,90);f.apply({[1]=rec(30,120,0,90),['1']=rec(30,120,0,90),['x\n"\\k']=rec(30,120,0,90)});f.step()
    eq(f.slot.nd,3,'three raw IDs');distinct(f.slot.detail.txt,{'#1:','["1"]:','["x\\010\\"\\\\k"]:'})
    assert(not string.find(f.slot.detail.txt,'\n',1,true),'unescaped ID newline')
end)
run('paint mutation, hard edges, text clipping and narrower split never cross view bounds',function()
    local f=make();f.world0.Width:Set(151);f.aim(41,36)
    f.apply({[1]=rec(101,0.1,0,0.1),[2]=rec(55,150.9,0,359.9),[3]=rec(210,41,0,36)});f.step()
    for i=1,f.slot.nd do local d=f.slot.dots[i];assert(d.Left()>=93 and d.Top()>=41 and d.Right()<=244 and d.Bottom()<=401,'dot crosses view edge')end
    for _,c in ipairs({f.slot.header,f.slot.detail,f.slot.groundDetail})do assert(c.clip and c.Right()<=244,'unbounded HUD line')end
    for _,c in ipairs(f.controls)do if c.kind~='world' then assert(c.transparent,'intercepting '..c.kind)end end
    f.world0.Width:Set(700);f.apply({[3]=rec(210,51,30,66)});f.aim(51,51);f.step()
    has(f.slot.detail.txt,'#3:','moved real ID');has(f.slot.groundDetail.txt,'0 / 0 M','only painted, not in ground box')
end)
run('replacement and dual views retire old UI without changing the new one',function()
    local f=make();field(f);f.step()
    local w=f.world(1000,25,400,300,120);local b=f.module.Create(w,f.opts);f.aim(30,120,w);f.step(.12,b)
    local d=b.dots[1];assert(d and d.Left()>=1000,'bad split origin');has(b.header.txt,'876 M','right own area')
    f.module.Destroy(f.slot);f.module.Destroy(f.slot);assert(f.slot.layer.dead and not b.layer.dead,'teardown not isolated')
    for _,c in ipairs(f.slot.layer.kids)do assert(c.dead,'retired pooled child survives')end
    w.invalid=true;f.step(.12,b);eq(b.nd,0,'invalid footprint');has(b.header.txt,'unavailable','unknown is not empty map')
end)
run('actual render cadence: 60/144Hz pan, zoom, sync changes, reverse, no stale totals or IDs',function()
    for _,hz in ipairs{60,144} do
        local f=make();local all={};local w=f.world0
        for i=1,400 do all[i]=rec(10+i%41,30+17*i%1200,i%9,30+11*i%300) end
        f.apply(all); f.set('claret_exact_markers',64)
        local checked,seen=0,0
        for frame=1,180 do
            local theta=frame<=90 and frame or 180-frame
            w.pan=theta*2.5
            w.zoom=1+theta/180
            w.pitch=.5+theta/720
            if frame%3==0 then
                local id=frame*2%400+1
                if frame%2==0 then all[id]=nil;f.apply({[id]=false})
                else local e=rec(100+frame,80+theta*3,20,110);all[id]=e;f.apply({[id]=e}) end
            end
            f.aim(70,80)
            local projectedBefore=f.projected
            f.step(1/hz)
            local exact,expanded,amount,n={},{},0,0
            local pad=8 -- largest stock-size radius 7 + one rounding pixel at scale1
            for id,e in pairs(all) do
                local x,y,z=table.unpack(e.position)
                local record={id=id,mass=e.mass,xyz=e.position}
                if x>=w.pan and x<=w.pan+w.Width()/w.zoom and z>=0 and z<=w.Height()/w.zoom then
                    exact[#exact+1]=record;amount=amount+e.mass;n=n+1
                end
                if x>=w.pan-pad/w.zoom and x<=w.pan+(w.Width()+pad)/w.zoom
                    and z>=-pad/w.zoom and z<=(w.Height()+pad)/w.zoom then expanded[#expanded+1]=record end
            end
            local function order(a,b)return a.mass>b.mass or a.mass==b.mass and a.id<b.id end
            table.sort(exact,order);table.sort(expanded,order)
            eq(f.slot.result.count,n,'current footprint count');eq(f.slot.result.mass,amount,'same-frame full mass')
            local union,seenIds,groundIds={},{},{}
            for i=1,math.min(64,#exact) do
                local e=exact[i];eq(f.slot.result.items[i].id,e.id,'current ground exact ID priority')
                union[#union+1]=e;seenIds[e.id]=true;groundIds[e.id]=true
            end
            for i=1,math.min(64,#expanded) do
                local e=expanded[i];if not seenIds[e.id] then union[#union+1]=e;seenIds[e.id]=true end
            end
            table.sort(union,order)
            eq(f.slot.itemCount,#union,'bounded deduplicated candidate count')
            eq(f.projected-projectedBefore,#union,'exactly one stock projection per current candidate')
            local active,outer=0,0
            for i,e in ipairs(union)do
                eq(f.slot.selection[i].id,e.id,'deterministic merged raw ID order')
                local x,y,z=table.unpack(e.xyz)
                local px,py=(x-w.pan)*w.zoom,(z-w.pitch*y)*w.zoom
                local diameter=e.mass>=500 and 14 or e.mass>=100 and 12 or 10
                local rawX,rawY=math.floor(w.Left()+px-diameter/2+.5),math.floor(w.Top()+py-diameter/2+.5)
                local l,t=math.max(w.Left(),rawX),math.max(w.Top(),rawY)
                local dw,dh=math.min(w.Right(),rawX+diameter)-l,math.min(w.Bottom(),rawY+diameter)-t
                if active<64 and dw>0 and dh>0 then
                    active=active+1;if not groundIds[e.id] then outer=outer+1 end
                    local d=f.slot.dots[active]
                    eq(d._crEntry.id,e.id,'visible exact ID')
                    eq(d._crX,w.Left()+px,'current screen x');eq(d._crY,w.Top()+py,'current screen y')
                    eq(d.Left(),l,'clipped x');eq(d.Top(),t,'clipped y');eq(d.Width(),dw,'clipped width');eq(d.Height(),dh,'clipped height')
                    eq(d.texture,'/game/build-ui/icon-mass_bmp.dds','stock mass texture')
                end
            end
            eq(f.slot.nd,active,'actual intersecting marker count');eq(f.slot.edgeDots,outer,'unproven-ground drawn marker count')
            if outer>0 then has(f.slot.header.txt,('ground %d | dots %d'):format(n,active),'truthful separated counters')
            else has(f.slot.header.txt,('dots %d/%d'):format(active,n),'ordinary ground ratio') end
            assert(not string.find(f.slot.header.txt,'moving',1,true),'stale camera summary')
            checked=checked+1;seen=seen+active
        end
        print(('  %dHz: %d/180 exact next-frame samples; %d marker anchors; native single calls=%d'):format(hz,checked,seen,f.singleCalls))
        local queries,projections,writes,measure=f.queries,f.projectionCalls,f.writes,f.measured
        for _=1,144 do f.step(1/hz) end
        eq(f.queries,queries,'settled query count');eq(f.projectionCalls,projections+144*f.slot.itemCount,'bounded actual projection each settled callback')
        eq(f.writes,writes,'settled writes');eq(f.measured,measure,'settled width measurements')
    end
end)
run('current 3D pose alone invalidates elevated projection, without querying unchanged ground geometry',function()
    local f=make();f.apply({[1]=rec(40,100,40,120)});f.step(1/144)
    local q,p,y=f.queries,f.projectionCalls,f.slot.dots[1]._crY
    f.world0.pitch=.75;f.step(1/144)
    eq(f.queries,q,'pose-only unchanged footprint');eq(f.projectionCalls,p+1,'pose-only projection')
    eq(f.slot.dots[1]._crY,y-10,'current elevated anchor')
    f.world0.unknownCamera=true;f.world0.pitch=1;f.step(1/144)
    eq(f.slot.dots[1]._crY,y-20,'unknown pose fails safe with current projection')
end)
run('single projection null is false visibility, recovers immediately at same pose/data; UV restores when clipped pool slot moves',function()
    local f=make();local w=f.world0
    f.apply({[1]=rec(12,0,0,0),[2]=rec(5,400,0,200)})
    w.nilProject=true;f.step(1/144)
    eq(f.slot.result.mass,17,'ground known despite single projection fault');eq(f.slot.nd,0,'no stale marker')
    w.nilProject=false;f.step(1/144)
    eq(f.slot.nd,2,'retry next render frame');local d=f.slot.dots[1]
    eq(d._crX,w.Left(),'0,0 legitimate corner fallback');assert(d.uv[1]>0 and d.uv[2]>0,'cropped UV absent')
    f.apply({[1]=rec(12,200,0,100)});f.step(1/144)
    distinct(f.slot.header.txt,{'17 M','dots 2/2'});eq(d.uv[1],0,'u0 restored');eq(d.uv[2],0,'v0 restored');eq(d.uv[3],1,'u1 restored');eq(d.uv[4],1,'v1 restored')
    w.nilProject=true;w.pan=1;f.step(1/144);eq(f.slot.nd,0,'old controls hidden on live projection failure')
    w.nilProject=false;f.step(1/144);eq(f.slot.nd,2,'same pose recovery')
end)
run('revision independently handles offscreen updates, new selected mass, clipped/hidden/scale and cursor in same frame',function()
    local f=make();local w=f.world0;f.apply({[1]=rec(40,120,0,110)})
    f.aim(120,110);f.step(1/144)
    local q,p=f.queries,f.projectionCalls
    f.apply({[9000]=rec(10,10000,0,10000)});f.step(1/144)
    eq(f.queries,q,'outside both queries');eq(f.projectionCalls,p+1,'outside update keeps one selected projection')
    f.apply({[1]=rec(75,120,0,110)});f.step(1/144)
    eq(f.slot.result.mass,75,'mass only current');eq(f.projectionCalls,p+2,'same XYZ is independently projected to observe current transform')
    has(f.slot.detail.txt,'75 M','same-frame pointer')
    f.apply({[1]=false});f.step(1/144);eq(f.slot.nd,0,'same-frame tombstone');has(f.slot.header.txt,'0 M','same-frame deletion')
    f.apply({[1]=rec(11,120,0,110)});f.step(1/144);f.aim(600,180);f.step(1/144)
    assert(f.slot.detail.hidden,'cursor-only next-frame cleanup')
    w:Hide();f.step(1/144);assert(f.slot.layer.hidden)
    f.apply({[1]=rec(21,200,0,170)});w:Show();f.aim(200,170);f.step(1/144)
    eq(f.slot.nd,1,'restore current data');has(f.slot.header.txt,'21 M','restore ground')
    has(f.slot.detail.txt,'21 M','restore cursor')
end)
run('same-cadence cache vs forced-recompute renderer, exact matched outputs',function()
    local f,g=make(),make();local data={}
    for i=1,800 do data[i]=rec(10+i%50,40+i*23%1200,i%6,40+i*13%280) end
    f.apply(data);g.apply(data);f.set('claret_exact_markers',128);g.set('claret_exact_markers',128)
    local function step(a,frame,always)
        local w=a.world0
        local segment=math.floor((frame-1)/30)%6
        if segment==1 or segment==4 then w.pan=frame%30*2 else w.pan=0 end
        a.aim(115+(frame%90>60 and frame%7 or 0),140)
        if frame%30==15 then a.apply({[2]=rec(31+math.floor(frame/30),270,3,200)}) end
        if always then
            a.slot.sample,a.slot.projected,a.slot.index,a.slot.probeIndex=nil,nil,nil,nil
            a.slot.marginSample,a.slot.marginRaw,a.slot.marginFoot,a.slot.marginResult=nil,nil,nil,nil
        end
        a.step(1/144)
    end
    for i=1,180 do
        step(f,i,false);step(g,i,true)
        eq(f.slot.header.txt,g.slot.header.txt,'equal ground header')
        eq(f.slot.detail.txt,g.slot.detail.txt,'equal pointer detail')
        eq(f.slot.groundDetail.txt,g.slot.groundDetail.txt,'equal ground detail')
        eq(f.slot.nd,g.slot.nd,'same painted count')
        eq(f.slot.nt,g.slot.nt,'same caption count')
        for d=1,f.slot.nd do
            local a,b=f.slot.dots[d],g.slot.dots[d]
            eq(a._crEntry.id,b._crEntry.id,'same ID');eq(a._crX,b._crX,'same X');eq(a._crY,b._crY,'same Y')
            eq(a.Left(),b.Left(),'same left');eq(a.Top(),b.Top(),'same top');eq(a.Width(),b.Width(),'same width');eq(a.Height(),b.Height(),'same height')
        end
        for k=1,f.slot.nt do
            local a,b=f.slot.labels[k],g.slot.labels[k];eq(a.txt,b.txt,'same caption');eq(a.Left(),b.Left(),'same caption left');eq(a.Top(),b.Top(),'same caption top')
        end
    end
    assert(f.queries<g.queries,'no spatial cache benefit');eq(f.projected,g.projected,'both arms sample the same actual selected XYZ every rendered frame')
    print(('  same 180 render frames and exact visible output: cached/forced Query=%d/%d, projected XYZ=%d/%d, text measurements=%d/%d, writes=%d/%d'):format(
        f.queries,g.queries,f.projected,g.projected,f.measured,g.measured,f.writes,g.writes))
end)
-- Hold actual native projection separate from camera pose/ground receipts.
-- Neither of these modeled faults is claimed as a reproduced native cause.
local function fieldAll(f)
    local data={[1]=rec(720,240,20,145),[2]=rec(183,360,40,120),['2']=rec(25,85,5,170),[4]=rec(13,145,3,95)}
    f.apply(data);return data
end
local function exactAll(f,slot,w,data)
    local expected={}
    for id,e in pairs(data) do expected[#expected+1]={id=id,mass=e.mass,xyz=e.position} end
    table.sort(expected,function(a,b)return a.mass~=b.mass and a.mass>b.mass or a.mass==b.mass and f.data.IdBefore(a.id,b.id) end)
    local n=0
    local represented={}
    for _,e in ipairs(expected) do
        local p=w:actual(e.xyz)
        if p and p.x>=0 and p.x<w.Width() and p.y>=0 and p.y<w.Height() then
            n=n+1;local d=assert(slot.dots[n],'missing visible control')
            eq(d._crEntry.id,e.id,'all-tier raw ID');eq(d._crEntry.mass,e.mass,'all-tier mass')
            eq(d._crX,w.Left()+p.x,'all-tier actual X');eq(d._crY,w.Top()+p.y,'all-tier actual Y')
            local diameter=math.max(4,math.floor((e.mass>=500 and 14 or e.mass>=100 and 12 or 10)*slot.scale+.5))
            eq(d.Left(),math.max(w.Left(),math.floor(d._crX-diameter/2+.5)),'actual native control left')
            eq(d.Top(),math.max(w.Top(),math.floor(d._crY-diameter/2+.5)),'actual native control top')
            assert(d.Right()<=w.Right() and d.Bottom()<=w.Bottom(),'actual viewport clipping')
            represented[tostring(e.mass)]=true
        end
    end
    eq(slot.nd,n,'all-tier visible count')
    for i=1,slot.nt do
        local c=slot.labels[i]
        assert(represented[c.txt],'ordinary/high caption lost current marker receipt')
        -- All separated test markers allow every visible caption; verify
        -- captions remain vertically anchored to the corresponding icon.
        for j=1,slot.nd do
            local d=slot.dots[j]
            if tostring(d._crEntry.mass)==c.txt then
                eq(c.Top(),math.floor(d._crY-slot.measureHeight/2+.5),'caption follows its own exact projected marker')
            end
        end
    end
end
run('negative control: actual transform moves despite identical SaveSettings + outer corners',function()
    local f=make();local w=f.world0;local data=fieldAll(f);f.step(1/144)
    exactAll(f,f.slot,w,data);local q=f.queries
    for i=1,48 do
        w.renderZoom=1+i/96;w.renderRotation=i*.002;w.renderPan=i/8
        f.step(1/144);exactAll(f,f.slot,w,data)
        eq(f.slot.result.mass,941,'uncapped ground independent of transform cache')
    end
    eq(f.queries,q,'unchanged ground shape does not requery');eq(f.singleCalls,#({1,2,3,4})*49,'every tier sampled every frame');eq(f.batchCalls,0,'no extension batch')
end)
run('negative control: extension batch can retain ordinary marks while first/heaviest moves',function()
    local f=make();local w=f.world0;local data=fieldAll(f);f.step(1/144)
    w.staleBatch=true
    for i=1,30 do
        w.pan=i*.75;w.zoom=1+i/90;w.pitch=.5+i/150
        f.step(1/144);exactAll(f,f.slot,w,data)
    end
    eq(f.batchCalls,0,'single stock projection bypasses stale nonzero batch rows')
end)
run('shared native result and one nil ordinary projection do not poison other IDs, hide/recycle/split',function()
    local f=make();local data=fieldAll(f);local w=f.world0
    w.sharedVector=true;f.step(1/144);exactAll(f,f.slot,w,data)
    w.missingX=85;w.renderZoom=1.3;f.step(1/144);exactAll(f,f.slot,w,data)
    eq(f.slot.result.mass,941,'missing single pixel not missing ground mass')
    w.missingX=nil;f.step(1/144);exactAll(f,f.slot,w,data)
    w:Hide();f.step(1/144);local n=f.singleCalls;f.step(1/144);eq(f.singleCalls,n,'hidden has zero prop projections')
    w:Show();w.renderZoom=.9;w.Left:Set(19);w.Top:Set(73);f.step(1/144);exactAll(f,f.slot,w,data)
    local second=f.world(1200,33,500,350);local slot=f.module.Create(second,f.opts)
    second.renderZoom=.8;second.renderPan=3;second.renderRotation=.04
    f.step(1/144,slot);exactAll(f,slot,second,data)
    f.module.Destroy(slot);assert(slot.layer.dead,'split disposal');exactAll(f,f.slot,w,data)
end)
run('hovered ground lens can change while viewport quadrilateral and camera remain stable',function()
    local f=make();local w=f.world0
    f.set('claret_exact_min',500)
    f.apply({[1]=rec(200,100,0,100),[2]=rec(60,140,0,100)})
    f.aim(100,100);f.step(1/144);has(f.slot.groundDetail.txt,'1 / 200 M','first independent lens')
    local q=f.queries
    w.lensShift=40;f.step(1/144);has(f.slot.groundDetail.txt,'1 / 60 M','actual local geometry next frame')
    eq(f.queries,q+1,'only changed lens queries');eq(f.projected,0,'zero selected markers')
    f.step(1/144);eq(f.queries,q+1,'identical local geometry cached')
end)
local function labelsByMass(f,checkRects)
    local result,dots={},{}
    for i=1,f.slot.nd do
        local d=f.slot.dots[i]
        dots[tostring(d._crEntry.mass)]=d
    end
    local boxes={}
    for i=1,f.slot.nt do
        local c=f.slot.labels[i]
        local d=assert(dots[c.txt],'caption lacks an actual current icon')
        local r={l=c.Left(),t=c.Top(),r=c.Left()+c:GetStringAdvance(c.txt),b=c.Top()+c.Height()}
        local side=c.Left()>=d._crX and 1 or -1
        result[c.txt]={control=c,id=d._crEntry.id,side=side,dx=c.Left()-d._crX,dy=c.Top()-d._crY}
        if checkRects then
            assert(r.l>=f.slot.left and r.t>=f.slot.top and r.r<=f.slot.right and r.b<=f.slot.bottom,'clipped text')
            for j=1,f.slot.nd do
                local icon=f.slot.dots[j]
                assert(not (r.l<icon.Right() and r.r>icon.Left() and r.t<icon.Bottom() and r.b>icon.Top()),'label overlaps an actual icon')
            end
            for _,b in ipairs(boxes)do assert(not(r.l<b.r and r.r>b.l and r.t<b.b and r.b>b.t),'caption overlaps caption')end
            boxes[#boxes+1]=r
        end
    end
    return result
end
local function tiny(viewFile,strict)
    local f=make(viewFile);f.layout.SetPixelScaleFactor(1.25)
    local data={[1]=rec(250,100.8,0,180),[2]=rec(45,143.75,0,180),['1']=rec(972,320,0,75),[4]=rec(18,490,0,90)}
    f.apply(data);local previous,flips,jump,rebind,shown=nil,0,0,0,0
    for i=0,80 do
        f.world0.zoom=1+.002*(1-math.abs(i%40-20)/20)
        f.step(1/120)
        local now=labelsByMass(f,strict)
        if strict then eq(f.slot.nt,4,'all feasible separated labels visible') end
        shown=shown+f.slot.nt
        if previous then for mass,r in pairs(now)do local o=previous[mass];if o then
            if r.side~=o.side then flips=flips+1 end
            if r.control~=o.control then rebind=rebind+1 end
            jump=math.max(jump,math.abs(r.dx-o.dx),math.abs(r.dy-o.dy))
        end end end
        previous=now
    end
    return shown,flips,jump,rebind
end
run('tiny continuous zoom: no false tile-triggered flip or label pool rebind',function()
    local shown,flips,jump,rebind=tiny(nil,true)
    eq(shown,324,'81 frames x four labels');eq(flips,0,'no artificial full-side switches');eq(rebind,0,'no visible raw-ID rebinding')
    assert(jump<=1.05,'relative anchor jerk '..tostring(jump))
    print(('  81 tiny zoom frames: shown=%d flips=%d max anchor-relative jump=%.3fpx rebound=%d'):format(shown,flips,jump,rebind))
    if arg[6] then
        local a,b,c,d=tiny(arg[6],false)
        print(('  old renderer same frames: shown=%d flips=%d jump=%.3fpx rebound=%d'):format(a,b,c,d))
        assert(b>0 and c>10,'negative control does not trigger old tile jitter')
    end
end)
run('caption control stays with opaque identity during re-ranking, hide/removal and immediate legal return',function()
    local f=make();f.world0.Width:Set(1600);f.world0.Height:Set(700)
    local data={}
    for i=1,120 do data[i]=rec(20+i,40+((i-1)%12)*126,0,45+math.floor((i-1)/12)*60)end
    data['120']=rec(401,40,0,670);f.apply(data);f.set('claret_exact_markers',256);f.step(1/144)
    eq(f.slot.nd,121,'all real icons retained');eq(f.slot.nt,96,'caption cap');labelsByMass(f,true)
    local first=assert(f.slot.captionControls['120']);local other=assert(f.slot.captionControls[120])
    local changed=rec(950,data[120].position[1],0,data[120].position[3]);f.apply({[120]=changed});data[120]=changed;f.step(1/144)
    eq(f.slot.captionControls['120'],first,'opaque string control independent of numeric lookalike')
    eq(f.slot.captionControls[120],other,'same ID retains native Text while rank changes');eq(other.txt,'950','new true mass immediately')
    f.apply({['120']=false});f.step(1/144);eq(f.slot.captionControls['120'],nil,'deleted identity gone')
    f.apply({['120']=rec(700,1300,0,640)});f.step(1/144)
    eq(f.slot.captionControls['120'].txt,'700','reused raw ID displays new mass')
    assert((f.slot.captionFreeCount or 0)+f.slot.nt<=96,'bounded active plus retired text pool')
    f.module.Frame(f.slot,f.index,f.opts,1/144,false)
    eq(f.slot.nt,0,'icons-only retires all text');eq(f.slot.captionFreeCount,96,'all allocated captions returned to bounded pool')
    f.module.Frame(f.slot,f.index,f.opts,1/144,true);eq(f.slot.nt,96,'full upgrade immediate');labelsByMass(f,true)
    assert(f.slot.captionFreeCount+f.slot.nt<=96,'no control proliferation on mode switches')
end)
run('moving a genuine blocker releases label immediately on same legal frame',function()
    local f=make();local w=f.world0
    f.apply({[1]=rec(500,100,0,120),[2]=rec(120,74,0,120),[3]=rec(121,125,0,120)})
    f.step(1/144)
    assert(not f.slot.captionControls[1],'real neighbors occupy both actual label corridors')
    f.apply({[3]=rec(121,350,0,120)});f.step(1/144)
    eq(f.slot.captionControls[1].txt,'500','physically newly legal label returns immediately');
    labelsByMass(f,true)
end)
local function cropOracle(f,d,e,pct,view)
    view=view or f.world0
    local p=assert(view:actual(e.position))
    local tier=e.mass>=500 and 3 or e.mass>=100 and 2 or 1
    local size=math.max(4,math.floor((8+2*tier)*f.slot.scale*pct/100+.5))
    local x,y=view.Left()+p.x,view.Top()+p.y
    local rawX,rawY=math.floor(x-size/2+.5),math.floor(y-size/2+.5)
    local l,t=math.max(view.Left(),rawX),math.max(view.Top(),rawY)
    local dw,dh=math.min(view.Right(),rawX+size)-l,math.min(view.Bottom(),rawY+size)-t
    eq(d._crX,x,'never clamp real center');eq(d._crY,y,'never clamp real center')
    eq(d.Left(),l,'crop left');eq(d.Top(),t,'crop top');eq(d.Width(),dw,'crop width');eq(d.Height(),dh,'crop height')
    for i,value in ipairs{(l-rawX)/size,(t-rawY)/size,(l+dw-rawX)/size,(t+dh-rawY)/size}do eq(d.uv[i],value,'exact UV')end
    assert(dw>0 and dh>0,'nonintersecting icon drawn')
end
run('size 50/100/250 × UI 100/125/150: all four one-pixel intersecting margins, no inflated ground totals',function()
    for _,scale in ipairs{1,1.25,1.5}do for _,pct in ipairs{50,100,250}do
        local f=make();local w=f.world0;w.pan,w.panZ=200,200
        f.layout.SetPixelScaleFactor(scale);f.set('claret_exact_marker_scale',pct);f.set('claret_exact_font',40)
        local function size(m)local tier=m>=500 and 3 or m>=100 and 2 or 1;return math.max(4,math.floor((8+2*tier)*scale*pct/100+.5))end
        local r1,r2,r3,r4=size(10)/2,size(200)/2,size(600)/2,size(21)/2
        local data={
            [1]=rec(10,200+1-r1,0,200+95),[2]=rec(200,200+w.Width()-1+r2,0,200+230),
            [3]=rec(600,200+220,0,200+1-r3),[4]=rec(21,200+580,0,200+w.Height()-1+r4),
            [5]=rec(80,200+420,0,200+175),
        }
        f.apply(data);f.step(1/144)
        eq(f.slot.nd,5,'four partials plus one grounded');eq(f.slot.edgeDots,4);eq(f.slot.result.mass,80);eq(f.slot.result.count,1)
        has(f.slot.header.txt,'Area: 80 M | ground 1 | dots 5','margin not reported as ground')
        for i=1,f.slot.nd do local d=f.slot.dots[i];local id=d._crEntry.id;cropOracle(f,d,data[id],pct)
            if id<=2 then eq(d.Width(),1,'one remaining horizontal device pixel')elseif id<=4 then eq(d.Height(),1,'one remaining vertical device pixel')end
        end
        labelsByMass(f,true)
        local changes={}
        changes[1]=rec(10,data[1].position[1]-1,0,data[1].position[3])
        changes[2]=rec(200,data[2].position[1]+1,0,data[2].position[3])
        changes[3]=rec(600,data[3].position[1],0,data[3].position[3]-1)
        changes[4]=rec(21,data[4].position[1],0,data[4].position[3]+1)
        f.apply(changes);f.step(1/144);eq(f.slot.nd,1,'no pixel intersection no marker')
        has(f.slot.header.txt,'dots 1/1','ordinary ground ratio returns immediately');eq(f.slot.edgeDots,0)
        f.apply(data);f.step(1/144);eq(f.slot.nd,5,'partials return current frame')
        local q,p,u,wr=f.queries,f.projected,f.unprojected,f.writes
        for _=1,5 do f.step(1/144)end
        eq(f.queries,q,'settled margin and original cached');eq(f.writes,wr,'settled UI unchanged')
        eq(f.projected,p+5*f.slot.itemCount,'mandatory actual selected union projection');eq(f.unprojected,u+5*8,'both ground footprints sampled each frame')
    end end
end)
run('edge size/deduped cap change on unchanged union; enlarged clipped hover and actual ground independent',function()
    local f=make();local w=f.world0;w.pan,w.panZ=200,200
    f.layout.SetPixelScaleFactor(1.5);f.set('claret_exact_marker_scale',250);f.set('claret_exact_markers',2)
    f.apply({[1]=rec(900,185,0,310),[2]=rec(972,200+w.Width()+15,0,355),
        [3]=rec(80,340,0,290),[4]=rec(50,530,0,390)})
    f.step(1/144);eq(f.slot.itemCount,4,'both original top2 and expanded top2 bounded merge')
    eq(f.slot.nd,2,'cap2 only true highest visible intersections');eq(f.slot.dots[1]._crEntry.id,2,'higher partial wins');eq(f.slot.dots[2]._crEntry.id,1)
    f.set('claret_exact_markers',32);f.step(1/144);eq(f.slot.nd,4,'cap rises even with unchanged union')
    f.set('claret_exact_markers',2);f.step(1/144);eq(f.slot.nd,2,'cap shrinks even with unchanged union')
    f.set('claret_exact_markers',32);f.step(1/144);eq(f.slot.nd,4,'cap expands immediately again')
    local d=f.slot.dots[2]
    -- Actual left clipped pixel is inside the enlarged bitmap, far from its
    -- real offscreen center (outside the unchanged seven-pixel ground lens).
    f.aim(.5,d._crY-w.Top());f.step(1/144)
    has(f.slot.detail.txt,'#1: 900 M','actual clipped icon hit beyond center lens')
    has(f.slot.groundDetail.txt,'Ground box: 0 / 0 M','ground box remains narrow and separate')
    f.aim(-1,d._crY-w.Top());f.step(1/144);assert(f.slot.detail.hidden,'outside view cannot pick clipped icon')
    f.set('claret_exact_marker_scale',50);f.step(1/144);eq(f.slot.nd,2,'same camera small size correctly retires margins')
    has(f.slot.header.txt,'dots 2/2','ordinary ratio after shrinking')
end)
run('bad off-view ground receipts fail safely to exact original selection; retry without invented points',function()
    local f=make();local w=f.world0;w.pan,w.panZ=200,200
    f.apply({[1]=rec(30,197,0,300),[2]=rec(80,320,0,300)});f.step(1/144);eq(f.slot.nd,2)
    for _,bad in ipairs{'nil','error','collapsed','scalar'}do
        w.invalidMargin=bad;f.step(1/144);eq(f.slot.nd,1,'only real original selection on invalid expansion')
        eq(f.slot.result.count,1);eq(f.slot.result.mass,80);has(f.slot.header.txt,'dots 1/1','no false ground extension')
        local q=f.queries;f.step(1/144);eq(f.queries,q,'unchanged invalid expansion no repeated dataset query')
        w.invalidMargin=nil;f.step(1/144);eq(f.slot.nd,2,'valid expanded receipt recovers next frame')
        has(f.slot.header.txt,'ground 1 | dots 2','separated count restored')
    end
end)
if arg[5]=='--pressure' then
    run('50k cursor edge: exact ground work is not bounded by the 32 painted-dot check',function()
        local f=make();f.set('claret_exact_markers',32)
        local collisions={}
        for i=1,50000 do collisions[i]=rec(20, i%2==0 and 156.5 or 157.5, 0,120) end
        f.apply(collisions);f.step();f.step();f.step()
        eq(f.slot.nd,32,'painted budget')
        local measurements={}
        local original=f.data.Query
        f.data.Query=function(s,q,min,lim)
            local ops={}
            local result=original(s,q,min,lim,ops)
            measurements[#measurements+1]={n=result.count,projections=f.projected,ops=ops,limit=lim}
            return result
        end
        local before=f.projected
        f.aim(150,120);f.step()
        eq(f.projected,before+32,'cursor-only movement keeps per-frame 32 selected projections, not all records')
        local g=assert(measurements[1],'no ground selection')
        eq(g.limit,3,'ground identities only');eq(g.n,25000,'ground uncapped');
        has(f.slot.groundDetail.txt,'25000 / 500000 M','full ground mass at terminal edge')
        print(string.format('Pressure: %d known, %d currently painted, %d ground hits, %d ground boundary checks, %d bounded selected native projections (only moving pointer).',
            50000,f.slot.nd,g.n,g.ops.boundaryTests,f.projected-before))
    end)
end
print(string.format('%d/%d view regression groups; %s; modeled projection, no engine.',passed,passed+failed,
    stock and 'using pinned FAF stock layout/text bodies' or 'portable compatibility doubles'))
if failed>0 then os.exit(1) end
