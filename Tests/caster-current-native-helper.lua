-- Isolated native API adapter for one static regression fixture. No OS, files outside
-- explicitly imported Cinema sources, game process, profile, or native input is used.
local function prop(initial)
    local f={value=initial}
    function f:Set(v) self.value=v end
    return setmetatable(f,{__call=function(self) local v=self.value;if type(v)=='function' or type(v)=='table' then return v() end;return v or 0 end})
end
local function newWorld(cfg)
    cfg=cfg or {}
    local w={cfg=cfg,frame=0,time=90,threads={},nodes={},commands={},events={},visits={},players={},boards={},projected={},
        destroy={},units={},text={},warnings={},logs={},profileWrites=0,icons=cfg.icons or 0,bars=true,keys={},sourceLoads={},maxZoom=194}
    local G=setmetatable({}, {__index=_G});G._G=G;w.G=G
    G.table=setmetatable({getn=function(t) return #t end}, {__index=table})
    G.math=setmetatable({mod=math.fmod, atan2=function(y,x) return math.atan(y,x) end}, {__index=math})
    function G.WARN(x) w.warnings[#w.warnings+1]=tostring(x) end
    function G.LOG(x) w.logs[#w.logs+1]=tostring(x) end
    function G.GetSystemTimeSeconds() return w.time end
    G.GetGameTimeSeconds=G.GetSystemTimeSeconds
    local function run(t)
        local ok,delay=coroutine.resume(t.co);assert(ok,delay)
        if coroutine.status(t.co)=='dead' then t.dead=true else t.due=w.frame+math.max(1,delay) end
    end
    G.ForkThread=function(f) local t={co=coroutine.create(f)};w.threads[#w.threads+1]=t;run(t);return t end
    G.WaitFrames=function(n) return coroutine.yield(n) end
    G.WaitSeconds=function(s) return coroutine.yield(math.ceil(s*10)) end
    function w:tick(n,dt)
        dt=dt or .1
        for i=1,n do
            self.time=self.time+dt;self.frame=self.frame+1
            local limit=#self.threads
            for j=1,limit do local t=self.threads[j];if not t.dead and t.due<=self.frame then run(t) end end
            limit=#self.nodes
            for j=1,limit do local c=self.nodes[j];if not c.dead and c.frames and c.OnFrame then c:OnFrame(dt) end end
        end
    end
    function w:untilTrue(fn,reason,limit)
        for i=0,limit or 500 do if fn() then return end;self:tick(1) end
        error('timeout (simulated frames): '..reason..'; '..table.concat(self.warnings,'; '))
    end
    local function node(parent,label,size)
        local c={parent=parent,children={},label=label,size=size or 14,Left=prop(0),Top=prop(0),Width=prop(0),Height=prop(0),Depth=prop(0)}
        w.nodes[#w.nodes+1]=c
        if parent then parent.children[#parent.children+1]=c end
        function c.Right() return c.Left()+c.Width() end
        function c.Bottom() return c.Top()+c.Height() end
        function c:OnDestroy() self.nativeDisposed=true end
        function c:Destroy()
            if self.dead then return end
            self.dead=true
            if self.OnDestroy then self:OnDestroy() end
            for _,child in ipairs(self.children) do child:Destroy() end
        end
        function c:IsHidden() return self.hidden==true end
        function c:SetHidden(h) self.hidden=h end
        function c:Hide() self.hidden=true end
        function c:Show() self.hidden=false end
        function c:DisableHitTest() self.passive=true end
        function c:SetNeedsFrameUpdate(on) self.frames=on end
        function c:SetAlpha(a) self.alpha=a end
        function c:SetColor(col) self.color=col end
        function c:SetTexture(t) self.texture=t end
        function c:SetSolidColor(col) self.fill=col end
        function c:SetFont(name,num) self.size=num end
        function c:SetText(s) self.label=s end
        function c:GetStringAdvance(s) return string.len(tostring(s))*self.size*.52 end
        function c:GetRootFrame() return w.root end
        return c
    end
    local function layout(scale)
        local function forNode(c)
            local ops={}
            function ops:AtLeftTopIn(p,x,y) c.Left:Set(function() return p.Left()+x*scale end);c.Top:Set(function() return p.Top()+y*scale end);return self end
            function ops:Width(v) c.Width:Set(v*scale);return self end
            function ops:Height(v) c.Height:Set(v*scale);return self end
            function ops:Fill(p) c.Width:Set(p.Width);c.Height:Set(p.Height);c.Left:Set(p.Left);c.Top:Set(p.Top);return self end
            function ops:AtCenterIn(p) c.Left:Set(function() return p.Left()+(p.Width()-c.Width())/2 end);c.Top:Set(function() return p.Top()+(p.Height()-c.Height())/2 end);return self end
            function ops:AtLeftCenterIn(p,x) c.Left:Set(function() return p.Left()+x*scale end);c.Top:Set(function() return p.Top()+(p.Height()-c.Height())/2 end);return self end
            return setmetatable(ops,{__index=function(_,k) error('unsupported MAUI layout '..k) end})
        end
        return forNode
    end
    local root=node();root.Width:Set(1536);root.Height:Set(864);w.root=root
    local view=node(root);view.Width:Set(1536);view.Height:Set(864)
    function view:Project(p)
        w.projected[#w.projected+1]={phase=w.phase,x=p[1],z=p[3]}
        return {x=p[1]*2,y=p[3]*1.8}
    end
    local cam={pose={Focus={x=384,y=0,z=224},Heading=.25,Pitch=.9,Zoom=100}}
    function cam:SaveSettings() return self.pose end
    function cam:GetMinZoom() return 30 end
    function cam:GetMaxZoom() return w.maxZoom end
    function cam:SnapTo(f,r,z)
        local x,y,z0=f[1] or f.x,f[2] or f.y,f[3] or f.z
        assert(x==x and y==y and z0==z0 and r[1]==r[1] and r[2]==r[2] and z==z,'finite camera request')
        self.pose={Focus={x=x,y=y,z=z0},Heading=r[1],Pitch=r[2],Zoom=z};self.snaps=(self.snaps or 0)+1
        self.minFocusX=math.min(self.minFocusX or x,x);self.maxFocusX=math.max(self.maxFocusX or x,x)
        self.minFocusZ=math.min(self.minFocusZ or z0,z0);self.maxFocusZ=math.max(self.maxFocusZ or z0,z0)
    end
    function cam:HoldRotation() self.holds=(self.holds or 0)+1 end
    function cam:RevertRotation() end
    function cam:RestoreSettings(v) self.pose=v;self.restores=(self.restores or 0)+1 end
    function cam:Spin(h,z)
        if self.failSpin then error('fixture native spin failure') end
        self.spin={h,z};self.spins=(self.spins or 0)+1
        self.trackingTarget=nil -- native spin releases its tracked target
    end
    function cam:MoveTo(f,r,z,seconds) self.move={f,r,z,seconds} end
    w.camera=cam;G.GetCamera=function(n) assert(n=='WorldCamera');return cam end
    G.GetFrame=function(n) assert(n==0);return root end
    w.replay=cfg.replay~=false;w.observer=cfg.observer==true
    G.SessionIsReplay=function() return w.replay end;G.IsObserver=function() return w.observer end
    G.SessionIsMultiplayer=function() return false end;G.DebugFacilitiesEnabled=function() return false end
    G.GetTerrainHeight=cfg.terrain or function() return 0 end;G.GetSurfaceHeight=cfg.water or G.GetTerrainHeight
    local names={'Ana','Bela','Cip','Dax'}
    local teams={1,2,1,2};local armies={};for i,name in ipairs(names) do armies[i]={human=true,name='ARMY_'..i,nickname=name,faction=i-1,color='ff334455'} end
    -- Explicit fixtures, not a reconstruction of the route generator.
    w.spawns={ARMY_1={48,0,56},ARMY_2={680,0,368},ARMY_3={240,0,54},ARMY_4={360,0,166}}
    w.map={Options={TeamSpawn='random_reveal'},size={768,448}}
    G.GetArmiesTable=function() return {armiesTable=armies} end
    G.IsAlly=function(a,b) return teams[a]==teams[b] end
    G.SessionGetScenarioInfo=function() return w.map end;G.UnitData={}
    G.GetUnitById=function(id) return w.units[id] end
    function w:commander(army,id,p)
        self.units[id]={GetArmy=function() return army end,IsDead=function() return false end,
            IsInCategory=function(_,k) return k=='COMMAND' end,GetPosition=function() return p end}
        G.UnitData[id]={army=army}
    end
    local cursor={hidden=false};function cursor:Show() self.hidden=false end
    function cursor:Hide() self.hidden=true end
    G.GetCursor=function() return cursor end;w.cursor=cursor
    G.ConExecute=function(s)
        w.commands[#w.commands+1]=s
        local v=s:match('^ui_AlwaysRenderStrategicIcons (%d)$');if v then w.icons=tonumber(v) end
        local b=s:match('^UI_RenderUnitBars ([a-z]+)$');if b then w.bars=b=='true' end
    end
    G.IN_ClearKeyMap=function() w.keys={} end
    G.IN_AddKeyMapTable=function(a) for k,v in pairs(a) do w.keys[k]=v end end
    G.IN_RemoveKeyMapTable=function(a) for k in pairs(a) do w.keys[k]=nil end end
    w.nativeClear,w.nativeAdd,w.nativeRemove=G.IN_ClearKeyMap,G.IN_AddKeyMapTable,G.IN_RemoveKeyMapTable
    local profile={ClaretCinemaAutoHideHud=cfg.autoHide,ClaretCinemaShowSpawnCards=cfg.labels,ClaretCinemaBindings={toggle='F9',stagingDefaults=1,routeDefaults=3,
        actions={move_next='V',motion_stop='Ctrl-X',caster='Alt-V',move_cursor='MiddleMouse',hud='H'}}}
    local prefs={GetFromCurrentProfile=function(k) return profile[k] end,
        SetToCurrentProfile=function(k,v) w.profileWrites=w.profileWrites+1;profile[k]=v end,
        GetOption=function(k)
            if k=='shadow_render_distance' then
                if cfg.shadowFault then error('fixture stock option unavailable') end
                return cfg.shadowDistance
            end
            assert(k=='strat_icons_always_on'); return cfg.icons or 0
        end}
    G.SavePreferences=function() error('session tests may not persist anything') end
    local mapper={GetKeyActions=function() return {} end,GetActionName=function(k) return k end,
        GetCurrentKeyMap=function() return {} end,GetUserDebugKeyMap=function() return {} end,NormalizeKeyBinding=function(k) return k end}
    local game={gameUIHidden=cfg.hidden==true}
    game.HideGameUI=function(mode) if mode=='on' then game.gameUIHidden=not game.gameUIHidden else assert(mode=='off');game.gameUIHidden=false end end
    w.game=game
    local theme={Colors=setmetatable({}, {__index=function(_,k) return k end}), Fonts={heading='Bold',body='Normal'},
        Metrics={panelGap=12,buttonHeight=36,buttonText=14,heading=22,label=14,rowHeight=36,secondaryText=12,text=14}}
    theme.Outline=function() return function() end,function() end end
    theme.RoundedPanel=function() return function() end end
    theme.SettingsSwitch=function() return function() end end
    local function slider(p)
        local s=node(p);s._background=node(s);s._thumb=node(s);s._thumb.HandleEvent=function() return true end
        function s:SetValue(v) self.value=v end;function s:GetValue() return self.value end
        function s:CalculateValueFromMouse(x) return x end
        return s
    end
    local ui={CreateText=node,bodyFont='Arial',GetAnimationPrefs=function() return cfg.animate==true end,SkinnableFile=function(p) return p end}
    -- Model stock tracking.lua's single-owned mode text, independent from
    -- an existing build-mode indicator. Native Spin does not send its OFF event.
    w.trackingCalls=0
    w.modeText={build='Build Mode'}
    function w:track()
        self.camera.trackingTarget=123
        self.modeText.tracking='Tracking'
    end
    local tracking={OnTrackUnit=function(name,enabled)
        assert(name=='WorldCamera')
        w.trackingCalls=w.trackingCalls+1
        if w.failTracking then error('fixture optional tracking display failure') end
        w.modeText.tracking=enabled and 'Tracking' or nil
    end}
    local ext={['/lua/ui/game/tracking.lua']=tracking,['/lua/maui/group.lua']={Group=node},['/lua/maui/bitmap.lua']={Bitmap=node},['/lua/maui/slider.lua']={IntegerSlider=slider},
        ['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return 1 end},['/lua/ui/uiutil.lua']=ui,
        ['/lua/ui/game/worldview.lua']={GetWorldViews=function() return {WorldCamera=view} end,IsInputLocked=function() return false end},
        ['/lua/ui/game/tooltip.lua']={DestroyMouseoverDisplay=function() end,CreateMouseoverDisplay=function() end},
        ['/lua/ui/game/gamemain.lua']=game,['/lua/keymap/keymapper.lua']=mapper,['/lua/user/prefs.lua']=prefs,
        ['/mods/ClaretCore/modules/MenuKey.lua']={KeyboardBase=function() return {},{} end},['/mods/ClaretCore/modules/Theme.lua']=theme}
    local prefix='/mods/ClaretCinema/modules/';local mods={}
    local function loc(k,...) local s=mods.Localization and mods.Localization.Strings.en[k] or k;return string.format(s,...) end
    local subs={};G.ReUI={UI={FloorLayouter=layout},ClaretCore={Localization={Text=loc,GetLanguage=function() return 'en' end,Subscribe=function(id,cb) assert(not subs[id]);subs[id]=cb end,Unsubscribe=function(id) subs[id]=nil end}}}
    G.import=function(path)
        if ext[path] then return ext[path] end
        assert(path:sub(1,#prefix)==prefix,'unexpected external import '..path)
        local name=assert(path:sub(#prefix+1):match('^([A-Za-z]+)%.lua$'))
        if mods[name] then return mods[name] end
        local module=setmetatable({}, {__index=G});mods[name]=module
        assert(loadfile('..'..path,'t',module))();w.sourceLoads[name]=true
        if name=='CasterCard' then
            for _,k in ipairs({'Create','Team','Matchup'}) do
                local kind=k;local original=module[k]
                module[k]=function(parent,item,...)
                    w.phase=kind
                    if kind=='Create' then w.visits[#w.visits+1]=item.id;w.players[#w.players+1]=item.nick end
                    if kind=='Matchup' then
                        local board={};for _,t in ipairs(item) do for _,p in ipairs(t) do board[#board+1]=p.nick end end
                        w.boards[#w.boards+1]=board
                    end
                    local result=original(parent,item,...);local destroy=result.Destroy
                    result.Destroy=function() w.destroy[kind]=(w.destroy[kind] or 0)+1;return destroy() end
                    return result
                end
            end
        end
        return module
    end
    G.import(prefix..'Localization.lua')
    local r=G.import(prefix..'Runtime.lua');w.r=r
    w.stop=r.Start(w.replay,w.observer)
    G.IN_ClearKeyMap();G.IN_AddKeyMapTable({A={action='native',category='test'}})
    if cfg.auto then r.OnUIReady() end
    r.Subscribe(w,function(kind,ok,why) w.events[#w.events+1]={kind=kind,ok=ok,why=why} end)
    -- Model stock 3841 CreateMainWorldView's old pose save, destruction,
    -- new primary camera/control creation and restored pose; run actual Claret hook.
    function w:replaceWorldView(same)
        if not self.viewHookLoaded then
            local world=ext['/lua/ui/game/worldview.lua']
            G.GetWorldViews=world.GetWorldViews
            G.IsInputLocked=world.IsInputLocked
            G.RegisterWorldView=function() end
            G.UnregisterWorldView=function() end
            G.ForwardMouseWheelInput=function() end
            G.MarkStartPositions=function() end
            local function setupView(v)
                v._cameraName='WorldCamera';v.HandleEvent=function() return false end
            end
            setupView(view)
            G.CreateMainWorldView=function(keep)
                if not keep then
                    local saved=cam:SaveSettings()
                    local project=view.Project
                    view:Destroy();view=node(root);setupView(view)
                    view.Width:Set(1536);view.Height:Set(864);view.Project=project
                    cam=setmetatable({pose=saved,snaps=0,holds=0,reverts=0},{__index=cam})
                    w.camera=cam
                end
                return view
            end
            assert(loadfile('../mods/ClaretCinema/hook/lua/ui/game/worldview.lua','t',G))()
            self.viewHookLoaded=true
        end
        local retired=cam
        retired.RevertRotation=function(c) c.reverts=(c.reverts or 0)+1 end
        G.CreateMainWorldView(same)
        return retired
    end
    function w:mountDrawer()
        local owner=G.import(prefix..'Drawer.lua').Create(root,r.GetDirector(),r)
        local edge
        for _,n in ipairs(owner.children) do if n.HandleEvent and n.Width()>0 and n.Width()<=12 then assert(not edge,'only one dock edge expected');edge=n end end
        assert(edge,'real drawer should expose a narrow edge control')
        edge:HandleEvent({Type='ButtonPress',Modifiers={Left=true}})
        local pane
        for _,n in ipairs(owner.children) do if n~=edge and n.Width()>250 and n.HandleEvent then pane=n;break end end
        assert(pane and not pane:IsHidden(),'drawer pane must initially open: '..table.concat(w.warnings,'; '))
        return owner,pane
    end
    function w:teardown()
        r.Unsubscribe(w);w.stop();self:tick(3)
        assert(G.IN_ClearKeyMap==w.nativeClear and G.IN_AddKeyMapTable==w.nativeAdd and G.IN_RemoveKeyMapTable==w.nativeRemove,'native key functions restored')
        assert(w.profileWrites==0,'tests must not perform profile writes')
    end
    return w
end
return newWorld
