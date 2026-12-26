local mockBitmapReceipt=dofile('tests/mock-bitmap-receipt.lua')
-- Lua 5.3+/texlua from Experimental/ClaretRally; the product itself uses FAF LuaPlus.
-- Exercise the installed hooks (including handlers cached before CreateUI),
-- with high-level native camera/MAUI fixtures, not a second renderer.
local base=arg[2] and (arg[2]..'/') or 'ClaretRally/'
local function check(x,msg) assert(x,msg) end
local function len(t) local i=0; while t[i+1]~=nil do i=i+1 end; return i end
local function chunk(path,e)
    if setfenv then local f=assert(loadfile(path)); setfenv(f,e); f()
    else assert(loadfile(path,'t',e))() end
end
local tm,mm={},{}
for k,v in pairs(table) do tm[k]=v end
for k,v in pairs(math) do mm[k]=v end
tm.getn=table.getn or len; mm.mod=math.mod or math.fmod; mm.huge=nil
local function fixture(conflict,store)
    local spec=type(conflict)=='table' and conflict or {conflict=conflict}
    store=store or {own={},old={},foreign={sentinel=77}}
    local f={tick=0,ctrl=false,mouse={-20,-20},project=0,writes=0,controls={},unproject=0,
        cachedPackets={},stockAreas={},oldCalls=0,oldUI=0,scale=1.25,modules={},opts={},cameras={}}
    local globals={table=tm,math=mm,__language='us',__active_mods={
        {name='Claret Rally (experimental)',uid='68badd4a-fca0-41e6-bfcb-51cb09334bed'},
        {name='Claret Core',uid=spec.badUID and 'claret-core-005' or 'claret-core-067'}}}
    f.stockMode=spec; f.store=store; f.logs={}; f.reads={}; f.saves={}; f.flushes=0
    if spec.noCore then globals.__active_mods[2]=nil end
    if spec.conflict then table.insert(globals.__active_mods,{name='ReUI.Reclaim',uid='reui-reclaim-1.2.1'}) end
    if spec.badRoster then table.insert(globals.__active_mods,7) end
    if spec.duplicate then table.insert(globals.__active_mods,globals.__active_mods[2]) end
    if spec.noRoster then globals.__active_mods=nil end

    globals._G=globals;setmetatable(globals,{__index=_G})
    local function module(path,env)
        local e=env or {};setmetatable(e,{__index=globals})
        chunk(base..path,e)
        return e
    end
    local function prop(v)
        return setmetatable({v=v,Set=function(self,b)self.v=b end,
            SetValue=function(self,b)self.v=b; f.writes=f.writes+1 end},
            {__call=function(self) if type(self.v)=='function' or type(self.v)=='table' then return self.v() end return self.v end})
    end
    local function control(kind,parent)
        local c={kind=kind,parent=parent,font=10,children={}}
        table.insert(f.controls,c);if parent then table.insert(parent.children,c) end
        c.Left,c.Top,c.Width,c.Height,c.Depth=prop(0),prop(0),prop(1),prop(1),prop(1)
        c.Right,c.Bottom=prop(function()return c.Left()+c.Width()end),prop(function()return c.Top()+c.Height()end)
        function c:OnDestroy() end
        function c:EnableHitTest() self.passthrough=false end
        function c:SetAlpha(v) self.alpha=v end
        function c:SetDropShadow(v) self.shadow=v end
        function c:AbandonKeyboardFocus() end
        function c:AcquireKeyboardFocus() end
        mockBitmapReceipt(c)
        function c:SetTexture(v,border) self.textureBorder=border; self.texture=v; f.writes=f.writes+1 end
        function c:SetColorMask(v) self.mask=v; f.writes=f.writes+1 end
        function c:SetUV(a,b,d,e) self.uv={a,b,d,e}; f.writes=f.writes+1 end
        function c:GetTopmostDepth()return 400 end
        function c:GetRootFrame()return f.root end
        c.renderPass=parent and parent.renderPass or 8
        function c:SetRenderPass(mask) self.renderPass=mask end
        function c:DisableHitTest() self.passthrough=true end
        function c:SetNeedsFrameUpdate(on)self.frames=on end
        function c:Hide() self.hidden=true; f.writes=f.writes+1 end
        function c:Show() self.hidden=false; f.writes=f.writes+1 end
        function c:IsHidden() return self.hidden or self.parent and self.parent:IsHidden() or false end
        function c:SetClipToWidth(on) self.clip=on end
        function c:SetColor(col) self.color=col; f.writes=f.writes+1 end
        c.SetSolidColor=c.SetColor
        function c:SetText(text)self.text=text; f.writes=f.writes+1 end
        function c:SetFont(_,n)self.font=n;self.family=_;self.Height:SetValue(math.floor(n*f.scale)) end
        function c:GetStringAdvance(text)local _,count=string.gsub(text,"[^\128-\191]",""); return count*self.font*f.scale*.5 end
        function c:Destroy()
            if self.dead then return end
            if self.OnDestroy then self:OnDestroy() end
            for _,child in ipairs(self.children) do child:Destroy() end
            self.dead=true
        end
        return c
    end
    function f.view(l,t,w,h,pan)
        local v=control('world',nil);v:SetRenderPass(9); v.Left:Set(l);v.Top:Set(t);v.Width:Set(w);v.Height:Set(h)
        v.Shapes={}
        function v:AddShape(shape,id) self.Shapes[id]=shape end
        function v:RemoveShape(id) self.Shapes[id]=nil end
        v.pan=pan or 0
        v._cameraName='fixture-camera-'..tostring(len(f.cameras)+1)..'-'..tostring(v)
        f.cameras[v._cameraName]={SaveSettings=function()return {Focus={x=v.pan,y=0,z=0},Heading=0,Pitch=1,Zoom=1}end}
        function v:Project(p) f.project=f.project+1;return {x=p[1]-self.pan,y=p[3]}end
        function v:ProjectMultiple(points)
            f.project=f.project+len(points)
            local out={}
            for i,p in ipairs(points) do out[i]={p[1]-self.pan,p[3]} end
            return out
        end
        return v
    end
    globals.UnProject=function(v,p)
        f.unproject=f.unproject+1;if f.invalid then return nil end
        return {p[1]-v.Left()+v.pan,0,p[2]-v.Top()}
    end
    globals.Vector2=function(x,y)return {x,y} end
    globals.GetCamera=function(name)return f.cameras[name] end
    globals.IsDestroyed=function(c)return c.dead==true end
    globals.GameTick=function()return f.tick end
    globals.GetSystemTimeSeconds=function()return f.now or 0 end
    globals.IsKeyDown=function(key)return key=='Control' and f.ctrl end
    globals.GetMouseScreenPos=function()return f.mouse end
    f.root=control('root',nil)
    f.root.Width:Set(1920); f.root.Height:Set(1080)
    local world={viewLeft=f.view(160,90,384,256),viewRight=false};f.world=world
    local game={gameUIHidden=false,CreateUI=function() f.oldUI=f.oldUI+1; if spec.createFails then error('stock create failed') end end,GetGameParent=function()return f.oldUI>0 and (f.altParent or f.root) or nil end, ObserveSelection={AddObserver=function() end}}
    local mode={data={false,false},GetCommandMode=function()return f.mode.data end,
        AddStartBehavior=function(fn,id) assert(id=='ClaretExactReclaim');f.start=fn end,AddEndBehavior=function(fn,id) assert(id=='ClaretExactReclaim'); f.ending=fn; if fn and spec.endFailure then error('injected behavior') end end}
    f.mode=mode
    local layout={SetDimensions=function(c,w,h)c.Width:SetValue(w*f.scale);c.Height:SetValue(h*f.scale)end,
        AtLeftTopIn=function()end,FillParent=function()end,Below=function()end,GetPixelScaleFactor=function()return f.scale end}
    f.native={UpdateReclaim=function(points)if f.failStock=='Receive' then error('stock receive sentinel') end;table.insert(f.cachedPackets,points) end,
        SetPlayableArea=function(rect)if f.failStock=='Area' then error('stock area sentinel') end;table.insert(f.stockAreas,rect)end,ToggleReclaim=function()f.oldCalls=f.oldCalls+1 end,
        ShowReclaim=function()f.oldCalls=f.oldCalls+1 end, OnCommandGraphShow=function()f.oldCalls=f.oldCalls+1 end}
    f.globals=globals; f.control=control; f.original={}
    for k,v in pairs(f.native) do f.original[k]=v end
    local supplied={['/lua/maui/bitmap.lua']={Bitmap=function(p)return control('dot',p)end},
        ['/lua/maui/group.lua']={Group=function(p)return control('group',p)end},
        ['/lua/ui/uiutil.lua']={UIRP_PostGlow=8,bodyFont='body',UIFile=function(file)return file end,CreateText=function(p,s,n,font)local c=control('text',p);c.text=s;c:SetFont(font or 'body',n);return c end},
        ['/lua/maui/layouthelpers.lua']=layout,['/lua/ui/game/gamemain.lua']=game,['/lua/ui/game/worldview.lua']=world,
        ['/lua/ui/game/reclaim.lua']=f.native,['/lua/ui/game/commandmode.lua']=mode,
        ['/lua/user/prefs.lua']={GetFromCurrentProfile=function(path) local _,_,k=string.find(path,'^options%.(claret_exact_[a-z]+)$'); assert(k,path);table.insert(f.reads,k); return store.old[k] end}}
    globals.import=function(p)
        if supplied[p] then return supplied[p] end
        if not f.modules[p] then
            local _,_,file=string.find(p,'^/mods/ClaretRally/(.*)')
            if file then f.modules[p]=module(file)
            else
                assert(string.find(p,'^/mods/ClaretCore/'),p)
                local e=setmetatable({},{__index=globals}); chunk((spec.coreRoot or 'mods/ClaretCore/')..string.sub(p,18),e);f.modules[p]=e
            end
        end
        return f.modules[p]
    end
    local graph=setmetatable({OnCommandGraphShow=function()end,OnCommandDragBegin=function()end,OnCommandDragEnd=function()end},{__index=globals})
    chunk('ClaretRally/hook/lua/ui/game/commandgraph.lua',graph)
    supplied['/lua/ui/game/commandgraph.lua']=graph
    globals.IsKeyDown=function() return false end
    local core=dofile('tests/core-host.lua')
    core(f,globals,supplied,control,game,world)
    f.game=game; game.OriginalFocusArmy=1
    f.beats={};f.sync={};f.observers={}
    game.AddBeatFunction=function(cb) f.beats[cb]=cb end
    game.RemoveBeatFunction=function(cb) f.beats[cb]=nil end
    game.ObserveSelection.AddObserver=function(_,cb,id) f.observers[id]=cb end
    globals.AddOnSyncCallback=function(cb,id) f.sync[id]=cb end
    globals.RemoveOnSyncCallback=function(id) f.sync[id]=nil end
    globals.GetFocusArmy=function() return 1 end
    globals.IsObserver=function() return false end
    globals.SessionIsReplay=function() return f.replay==true end

    f.lines={}
    globals.UI_DrawLine=function(a,b,color,weight) table.insert(f.lines,{a=a,b=b,color=color,weight=weight}) end
    globals.Vector=function(x,y,z) return {x,y,z} end
    local factory={id='7',army=1,pos={35,0,40},queue={{type='Move',ID=100,position={100,0,100}},{type='Move',ID=101,position={250,0,160}}}}
    f.factory=factory
    function factory:GetEntityId() return self.id end
    function factory:GetArmy() return self.army end
    function factory:GetInterpolatedPosition() return self.pos end
    function factory:IsDead() return false end
    function factory:IsInCategory(k) return k=='STRUCTURE' or k=='FACTORY' or k=='LAND' end
    function factory:GetCommandQueue() return self.queue end
    globals.GetUnitById=function(id) if id==factory.id then return factory end end
    globals.GetIdleFactories=function() return {factory} end

    globals.UnitData={}
    function f.create(replay)
        f.replay=replay;f.boot(replay)
        game.CreateUI(replay)
        for _,fn in ipairs(f.posts) do fn() end
    end
    function f.set(k,val)
        local option=f.options[k]; assert(option,k); option:Set(val)
    end
    function f.frame(n)
        for _=1,n or 1 do
            for _,driver in ipairs((f.altParent or f.root).children) do
                if driver.OnFrame and driver.frames and not driver.dead then driver:OnFrame(1/60) end
            end
        end
    end
    function f.read(v)
        v=v or world.viewLeft
        local dots,strings={},{}
        for _,c in ipairs(f.controls) do
            if c.parent and c.parent.parent==v and not c.dead and not c:IsHidden() then
                if c.kind=='dot' then table.insert(dots,c) end
                if c.kind=='text' then table.insert(strings,c.text) end
            end
        end
        return dots,table.concat(strings,' / ')
    end
    return f
end
return fixture
