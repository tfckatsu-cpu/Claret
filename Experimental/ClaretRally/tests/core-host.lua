-- Adapter for the ReUI loader, OptionValue and MAUI; Core.Main, its actual menu,
-- scoped Registry, public localization, Theme and the add-on are NOT replaced.
return function(f,g,supplied,control,game,world)
    local spec=f.stockMode
    local function noop() end
    local function event()
        local e={callbacks={}}
        function e:Add(fn) self.callbacks[fn]=true end
        function e:Remove(fn) self.callbacks[fn]=nil end
        function e:Clear() self.callbacks={} end
        function e:Invoke(sender,v)
            local todo={}; for fn in pairs(self.callbacks) do table.insert(todo,fn) end
            for _,fn in ipairs(todo) do if self.callbacks[fn] then fn(sender,v) end end
        end
        return e
    end
    local function option(initial)
        local o={v=initial,OnChanged=event()}
        function o:Get() return self.v end
        function o:Set(v) self.v=v;self.OnChanged:Invoke(self,v) end
        function o:Save()
            assert(self.key and self.group=='ClaretRally','write outside add-on')
            table.insert(f.saves,self.key);f.store.own[self.key]=self.v
            if f.failSave then f.failSave=false;error('mock failed save') end
        end
        return o
    end
    local mods=setmetatable({},{__newindex=function(self,k,values)
        if k=='ClaretRally' then
            for key,o in pairs(values) do
                o.group,o.key=k,key
                local saved=f.store.own[key]; if saved~=nil then o.v=saved end
            end
            f.options=values
        end
        rawset(self,k,values)
    end,__index=function(self,k)
        assert(k=='ClaretRally',tostring(k));g.import('/mods/ClaretRally/Options.lua')
        return rawget(self,k)
    end})
    g.SavePreferences=function() f.flushes=f.flushes+1 end
    g.WARN=function(s)table.insert(f.logs,s) end
    g.LOG=noop;g.GetFrame=function()return f.root end;g.LOC=function(s)return s end
    g.GetSelectedUnits=function()return {} end
    f.posts={};local pres={}
    local function layout(scale)
        local l={ScaleNumber=function(_,n)return math.floor(n*scale) end}
        return setmetatable(l,{__call=function(_,c)
            local a={}
            function a:AtLeftTopIn(owner,x,y) c.Left:Set(function()return owner.Left()+(x or 0)*scale end);c.Top:Set(function()return owner.Top()+(y or 0)*scale end);return self end
            function a:Width(n)c.Width:Set(n*scale); return self end
            function a:Height(n)c.Height:Set(n*scale); return self end
            function a:Fill(owner)c.Left:Set(owner.Left);c.Top:Set(owner.Top);c.Width:Set(owner.Width);c.Height:Set(owner.Height);return self end
            return setmetatable(a,{__index=function()return function()return a end end})
        end})
    end
    g.ReUI={Options={Mods=mods,OptionValue=option},UI={FloorLayouter=layout,FloorLayoutFor=function(c)return layout(1)(c) end},
        Core={Hook=noop,Events={Event=event},OnPostCreateUI=function(fn)table.insert(f.posts,fn)end,
            OnPreCreateUI=function(fn)table.insert(pres,fn) end},
        Require=function(req) f.requirements=req end}
    local function stub(code,impl)supplied['/mods/ClaretCore/modules/'..code..'.lua']=impl end
    -- These shell/selection services are unrelated and must not touch the user's data.
    stub('TransportCargo',{Create=function()return {Destroy=noop,Reset=noop} end})
    stub('Minimap',{Create=function()return {Start=function()return noop end} end})
    stub('StrategicRings',{Create=function()return {Destroy=noop} end})
    stub('SelectionHandoff',{Install=function() return nil end})
    stub('MenuKey',{Create=function()return {Start=noop,Initialize=noop,Destroy=noop} end})
    stub('Welcome',{ShouldShowWelcome=function() return false end})
    supplied['/lua/ui/game/tabs.lua']={AddToMenu=function(item) f.f10=item.func end}
    supplied['/lua/ui/game/tooltip.lua']={AddControlTooltip=noop,DestroyMouseoverDisplay=noop}
    supplied['/lua/ui/dialogs/eschandler.lua']={PushEscapeHandler=noop,PopEscapeHandler=noop}
    supplied['/lua/ui/uiutil.lua'].CreateVertScrollbarFor=function(parent) return control('scroll',parent) end
    supplied['/lua/maui/dragger.lua']={Dragger=function()return {Destroy=function(self) self.dead=true end} end}
    g.PostDragger=function(frame,key,drag) assert(frame==f.root and key=='LBUTTON');f.drag=drag end
    supplied['/lua/maui/slider.lua']={IntegerSlider=function(parent,_,lo,hi,_,up,over,down)
        local s=control('slider',parent);s.lo,s.hi,s.art=lo,hi,{up,over,down};s._background=control('hit',s);s._thumb=control('knob',s)
        s._thumb.HandleEvent=function(_,event)return true end
        s._background.HandleEvent=function(_,event)
            if event.Type=='ButtonPress' or event.Type=='ButtonDClick' then
                local v=s:CalculateValueFromMouse(event.MouseX,event.MouseY);s:SetValue(v);s:OnValueSet(v);return true
            end
            return false
        end
        function s:SetValue(n) self.value=n;if self.OnValueChanged then self:OnValueChanged(n) end end
        function s:GetValue() return self.value end
        function s:CalculateValueFromMouse(x) return lo+(x-self.Left())*(hi-lo)/(self.Width()-self._thumb.Width()) end
        return s
    end}
    function f.boot(replay)
        if spec.noFramework then return end
        if not spec.noCore and not spec.badUID then
            local cm=g.import('/mods/ClaretCore/Main.lua')
            g.import('/mods/ClaretCore/Options.lua')
            g.ReUI.Options.Mods.ClaretCore.language:Set('en') -- known value, no independent Core migration in this fixture
            f.core=cm.Main(replay);g.ReUI.ClaretCore=f.core
            if spec.invalidAPI then g.ReUI.ClaretCore={HasCapability=function()return true end,APIv1={Version=9}} end
            if spec.noCapability then g.ReUI.ClaretCore={HasCapability=function()return false end} end
            if spec.brokenTheme then f.core.APIv1.GetTheme=function() return {} end end
            if spec.foreignLegacy then
                assert(f.core.Localization.Register('foreign',{en={['claretrally.enabled']='Foreign EN'},ru={['claretrally.enabled']='Foreign RU'}}))
            end
            if spec.foreignPublic then
                assert(f.core.APIv1.Localization.Register('claretrally',{en={title='Foreign public EN'},ru={title='Foreign public RU'}}))
            end
            if spec.duplicateModule then assert(f.core.APIv1.RegisterModule({id='rally.overlay',title='Existing provider'})) end
            if spec.duplicateFeature then
                assert(f.core.APIv1.RegisterFeature('rally.overlay',noop,option(true)))
            end
        end
        local add=g.import('/mods/ClaretRally/Main.lua')
        if not spec.skipMain then add.Main(replay) end
        for _,fn in ipairs(pres) do fn() end
    end
end
