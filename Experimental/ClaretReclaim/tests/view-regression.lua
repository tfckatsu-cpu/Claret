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
local function eq(got,want,label) assert(got==want, label..': got '..tostring(got)..', expected '..tostring(want)) end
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
local function make()
    local f={mouse={-20,-20},projected=0,unprojected=0,controls={}}
    local gl=setmetatable({table=copy(table),math=copy(math),__language='us'},{__index=_G})
    gl._G=gl; gl.table.getn=function(t)return #t end; gl.math.mod=math.fmod; gl.math.huge=nil
    gl.IsDestroyed=function(c)return c.dead==true end
    gl.Vector2=function(x,y)return {x,y} end; gl.GetMouseScreenPos=function()return f.mouse end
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
        function c:GetStringAdvance(s) return (utf8.len(s) or #s)*self.fontPx*.53 end
        c.TextAdvance=function()return c:GetStringAdvance(c.txt)end
        function c:SetNewFont(font,points) self.fontFamily,self.fontPx=font,points;self.Height:Set(points) end
        function c:SetText(s) self.txt=s end;function c:SetColor(s) self.color=s end;c.SetSolidColor=c.SetColor
        function c:SetDropShadow(v) self.shadow=v end;function c:SetNewClipToWidth(v) self.clip=v end
        function c:DisableHitTest() self.transparent=true end
        function c:Hide() self.hidden=true end;function c:Show() self.hidden=false end
        function c:IsHidden() return self.hidden or (self.parent and self.parent:IsHidden()) or false end
        function c:Destroy() if self.dead then return end;self.dead=true;for _,k in ipairs(self.kids)do k:Destroy()end end
        return c
    end
    local ui=setmetatable({bodyFont='native',fontColor='ffffffff',LOC=function(s)return s end,
        Text=function(p)return control('text',p)end},{__index=gl})
    if stock then attachGlobal('lua/ui/uiutil.lua',ui,'CreateText')
    else function ui.CreateText(p,s,n,font,shadow)local c=ui.Text(p);c:SetFont(font,n);c:SetText(s);c:SetDropShadow(shadow);return c end end
    local inputs={['/lua/maui/group.lua']={Group=function(p)return control('group',p)end},['/lua/maui/bitmap.lua']={Bitmap=function(p)return control('dot',p)end},
        ['/lua/ui/uiutil.lua']=ui,['/lua/maui/layouthelpers.lua']=layout}
    local function loadModule(file)
        local m=setmetatable({}, {__index=gl});assert(loadfile(file,'t',m))();return m
    end
    gl.import=function(path)return assert(inputs[path],path)end
    local ind=loadModule(idxPath);f.data=ind;inputs['/mods/ClaretReclaim/modules/Index.lua']=ind
    local settings=loadModule(setPath);inputs['/mods/ClaretReclaim/modules/Settings.lua']=settings
    f.module=loadModule(modules..'/View.lua');f.index=ind.New();f.layout=layout
    f.opts={version=1,claret_exact_probe=1,claret_exact_command=1,claret_exact_font=11,claret_exact_markers=256,claret_exact_min=0,
        theme={Colors={hudMass='ff97fd65',warning='fff0b64d',danger='fff06b7a',text='ffe8e8e6',muted='ff929394',hudValue='ffffffff',success='ff99bd69',hudEnergy='ffffd426',hudDamage='ffff676d'},
               Fonts={body='Nunito',heading='Nunito SemiBold'},Metrics={caption=12,label=13,secondaryText=14,text=16}}}
    f.opts.text=function(key)return assert(settings.Strings.en[key],key)end
    function f.apply(t) ind.Apply(f.index,t) end
    function f.set(k,val)f.opts[k]=val;f.opts.version=f.opts.version+1 end
    function f.world(l,t,w,h,pan)
        local view=control('world')
        view.Left:Set(l);view.Top:Set(t);view.Width:Set(w);view.Height:Set(h);view.pan=pan or 0;view.zoom=1
        function view:Project(p)return {x=(p[1]-self.pan)*self.zoom,y=(p[3]-.5*p[2])*self.zoom} end
        function view:ProjectMultiple(points)
            local sc={};for i,world in ipairs(points) do local p=self:Project(world);sc[i]={p.x,p.y} end
            f.projected=f.projected+#points;return sc
        end
        return view
    end
    -- Orthographic pitched camera above flat ground. Nonzero Y changes the
    -- projection; ground unprojection uses absolute event pixels. The two
    -- functions are inverse at Y=0, not for elevated wrecks.
    gl.UnProject=function(w,p)
        f.unprojected=f.unprojected+1;if w.invalid then return nil end
        return {(p[1]-w.Left())/w.zoom+w.pan,0,(p[2]-w.Top())/w.zoom}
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
    f.world0.pan=29;f.step(.036);assert(f.slot.dots[1].Left()~=start,'intermediate did not repaint');has(f.slot.header.txt,'moving','tracking header')
    f.world0.pan=12;f.step(.066);for _=1,120 do f.step(1/60) end
    eq(f.slot.dots[1].Left(),start,'settled x after A/B/A');has(f.slot.header.txt,'80 M','settled total')
    local projections=f.projected;for _=1,120 do f.step(1/60) end;eq(f.projected,projections,'no settled prop projections')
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
        eq(f.projected,before,'cursor-only motion must not project all records')
        local g=assert(measurements[1],'no ground selection')
        eq(g.limit,3,'ground identities only');eq(g.n,25000,'ground uncapped');
        has(f.slot.groundDetail.txt,'25000 / 500000 M','full ground mass at terminal edge')
        print(string.format('Pressure: %d known, %d currently painted, %d ground hits, %d ground boundary checks, %d new prop projections (only moving pointer).',
            50000,f.slot.nd,g.n,g.ops.boundaryTests,f.projected-before))
    end)
end
print(string.format('%d/%d view regression groups; %s; modeled projection, no engine.',passed,passed+failed,
    stock and 'using pinned FAF stock layout/text bodies' or 'portable compatibility doubles'))
if failed>0 then os.exit(1) end
