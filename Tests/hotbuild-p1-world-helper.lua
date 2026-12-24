-- Synthetic profile/mapper and Maui adapters for the P1 safety regressions.
-- The actual Hotbuild Runtime, models, bindings, and editor are loaded from
-- the selected runner target. No game, actual user profile, or native input.
local localization = dofile('Tests/localization-test-helper.lua')
local function copy(value)
    if type(value) ~= 'table' then return value end
    local out = {}
    for key, item in pairs(value) do out[key] = copy(item) end
    return out
end
local function equal(a,b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= 'table' then return a == b end
    for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
local function enc(value) return (value:gsub('.',function(c) return string.format('%02X',string.byte(c)) end)) end
local function normalize(key)
    return (key:find('Ctrl-',1,true) and 'Ctrl-' or '') .. (key:find('Shift-',1,true) and 'Shift-' or '')
        .. (key:find('Alt-',1,true) and 'Alt-' or '') .. key:match('([^-]+)$')
end
local function preset(id,name)
    return {id=id,name=name or ('Preset '..id),key='',entries={{kind='blueprint',id='uea0101'}}}
end
local function context(id,name)
    return {id=id,name=name or ('Context '..id),rows={{context='acu',action='move'}}}
end
local function seed()
    return {ClaretHotbuild={version=1,bindings={preset('primary','Primary')}} ,
        ClaretHotbuildContexts={version=3,bindings={context('context1')}},
        UserKeyMap={},UserDebugKeyMap={},UserKeyActions={},ClaretHotbuildKeyboard={version=2,assignments={}}}
end
local function New(initial)
    local w={profile=copy(initial or seed()),engine={},descriptions={},generated={},runtimeNormal={},runtimeDebug={},
        writes=0,flushes=0,events={},escape={},warnings={}}
    local modules,controls={},dofile('Tests/ui-controls-helper.lua')
    local function metric(value)
        return setmetatable({value=value,Set=function(self,v) self.value=v end},{__call=function(self)
            if type(self.value)=='function' then return self.value() end
            -- Native LazyVars can be assigned another callable LazyVar.
            if type(self.value)=='table' and getmetatable(self.value) and getmetatable(self.value).__call then return self.value() end
            return self.value
        end})
    end
    local function control(parent,text)
        local c={parent=parent,text=text,visible=true,Width=metric(0),Height=metric(0),Left=metric(0),Top=metric(0),
            Depth=metric(parent and parent.Depth()+1 or 0)}
        function c:SetText(v) self.text=v end
        function c:GetText() return self.text or '' end
        function c:AbandonKeyboardFocus() self.focusReleased=true end
        function c:GetStringAdvance(v) return utf8.len(v)*7 end
        function c:SetColor(v) self.textColor=v end
        function c:SetNeedsFrameUpdate(v) self.needsFrameUpdate=v end
        function c:SetSolidColor(v) self.color=v end
        function c:SetTexture(v) self.texture=v end
        function c:DisableHitTest() self.passive=true end
        function c:Show() self.visible=true; for _,child in ipairs(self.children or {}) do child:Show() end end
        function c:Hide() self.visible=false; for _,child in ipairs(self.children or {}) do child:Hide() end end
        function c:Destroy()
            if self.destroyed then return end
            controls:MarkDestroyed(self)
            if self.OnDestroy then self:OnDestroy() end
        end
        function c:OnDestroy() end
        controls:Add(c)
        return c
    end
    local layout=setmetatable({ScaleNumber=function(_,value) return value end}, {__call=function(_,c)
        local l={}
        function l:Width(v) c.Width:Set(v); return self end
        function l:Height(v) c.Height:Set(v); return self end
        function l:AtLeftTopIn(parent,x,y) c.x=x; c.y=y; c.Left:Set(parent.Left()+x); c.Top:Set(parent.Top()+y); return self end
        function l:AtCenterIn(parent,top) c.centered=true; c.centerOffset=top or 0; return self end
        return l
    end})
    local function normal()
        local map=copy(w.profile.UserKeyMap or {})
        for k,v in pairs(w.runtimeNormal) do map[k]=v end
        return map
    end
    local function debugMap()
        local map=copy(w.profile.UserDebugKeyMap or {})
        for k,v in pairs(w.runtimeDebug) do map[k]=v end
        return map
    end
    local function current()
        local map=normal()
        for k,v in pairs(debugMap()) do map[k]=v end
        return map
    end
    local mapper={NormalizeKeyBinding=normalize,NormalizeKey=function(key)
        return {key=key:match('([^-]+)$'),Ctrl=key:find('Ctrl-',1,true)~=nil,
            Shift=key:find('Shift-',1,true)~=nil,Alt=key:find('Alt-',1,true)~=nil}
    end,GetActionName=function(id) return w.descriptions[id] or id end,
        GetCurrentKeyMap=current,GetUserDebugKeyMap=debugMap,GenerateHotbuildModifiers=function() return copy(w.generated) end,
        GetKeyMappings=function()
            local out={}
            for k,id in pairs(current()) do out[k]=copy((w.profile.UserKeyActions or {})[id]) end
            for k,definition in pairs(w.generated) do if not out[k] then out[k]=copy(definition) end end
            return out
        end,
        -- FAF combines layers during this operation; KeyboardMaps.Save must
        -- reapply each separate layer, not store the merged map as normal.
        SaveUserKeyMap=function() w.profile.UserKeyMap=current() end,
        SetUserKeyAction=function(id,definition)
            w.events[#w.events+1]='define:'..id
            if w.failDefinition==id then w.failDefinition=nil; error('injected action definition failure') end
            if w.failDefinitionAt and id:find('ClaretHotkeyPair_',1,true)==1 then
                w.definitionIds=w.definitionIds or {}
                if not w.definitionIds[id] then
                    w.definitionIds[id]=true
                    w.definitionAttempts=(w.definitionAttempts or 0)+1
                    if w.definitionAttempts==w.failDefinitionAt then
                        w.failDefinitionAt=nil
                        error('injected nth distinct pair definition failure')
                    end
                end
            end
            w.profile.UserKeyActions=w.profile.UserKeyActions or {}
            w.profile.UserKeyActions[id]=copy(definition)
        end,
        SetUserKeyMapping=function(chord,index,id) w.profile.UserKeyMap[chord]=id end,
        ClearUserKeyMapping=function(chord) w.profile.UserKeyMap[chord]=nil end,
    }
    local env=setmetatable({
        ReUI={ClaretCore={Localization=localization},UI={FloorLayouter=function() return layout end}},
        LOC=function(text) return text end,
        __blueprints={uea0101={BlueprintId='uea0101',General={UnitName='Scout'},Description='Air scout',Categories={'UEF','AIR','TECH1'}}},
        IsDestroyed=function(c) return not c or c.destroyed end, IsKeyDown=function() return false end,
        GetSelectedUnits=function() return {} end, GetFocusArmy=function() return 1 end,
        GetUnitCommandData=function() return {},{},'TEST' end,
        EntityCategoryGetUnitList=function() return {'uea0101'} end, SessionIsActive=function() return false end,
        IN_ClearKeyMap=function() w.engine={} end,
        IN_AddKeyMapTable=function(map) for k,v in pairs(map) do w.engine[k]=copy(v) end end,
        IN_RemoveKeyMapTable=function(map) for k in pairs(map) do w.engine[k]=nil end end,
        SavePreferences=function()
            w.flushes=w.flushes+1
            if w.failFlushAt==w.flushes then w.failFlushAt=nil; error('injected flush failure') end
            w.persisted=copy(w.profile)
        end,
        LOG=function() end, WARN=function(message) w.warnings[#w.warnings+1]=message end,
    },{__index=_G})
    modules['/lua/user/prefs.lua']={GetFromCurrentProfile=function(key) return w.profile[key] end,
        SetToCurrentProfile=function(key,value) w.writes=w.writes+1; w.profile[key]=value end}
    modules['/lua/keymap/keymapper.lua']=mapper
    modules['/lua/keymap/keydescriptions.lua']={keyDescriptions=w.descriptions}
    modules['/lua/keymap/unitkeygroups.lua']={unitkeygroups={}}
    modules['/lua/ui/game/commandmode.lua']={GetCommandMode=function() return {'normal'} end,StartCommandMode=function() end}
    modules['/lua/maui/group.lua']={Group=control}
    modules['/lua/maui/bitmap.lua']={Bitmap=control}
    modules['/lua/maui/edit.lua']={Edit=function(parent) return control(parent,'') end}
    modules['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return 1 end}
    modules['/lua/ui/game/tooltip.lua']={AddAutoUpdatedControlTooltip=function() end,DestroyMouseoverDisplay=function() end}
    modules['/lua/ui/dialogs/eschandler.lua']={PushEscapeHandler=function(fn) w.escape[#w.escape+1]=fn end,
        PopEscapeHandler=function() assert(#w.escape>0); table.remove(w.escape) end}
    modules['/lua/ui/uiutil.lua']={bodyFont='Arial',CreateText=control,SetupEditStd=function() end}
    env.import=function(path)
        if modules[path] then return modules[path] end
        assert(path:match('^/mods/ClaretHotbuild/') or path:match('^/mods/ClaretCore/'), 'unexpected import: '..path)
        local m=setmetatable({}, {__index=env})
        assert(loadfile('..'..path,'t',m))()
        modules[path]=m
        return m
    end
    env.import('/mods/ClaretCore/modules/Theme.lua')
    dofile('Tests/hotbuild-editor-controls-helper.lua').Load(modules,control)
    function w:Open()
        self.service=env.import('/mods/ClaretHotbuild/modules/Runtime.lua').Create(false)
        self.service:Start({Defer=function() end})
        self.kb=self.service.keyboardBindings
        return self.service
    end
    function w:Baseline()
        self.persisted=copy(self.profile); self.writes=0; self.flushes=0; self.events={}
        return self:Snapshot()
    end
    function w:Snapshot()
        return {profile=copy(self.profile),engine=copy(self.engine),descriptions=copy(self.descriptions),persisted=copy(self.persisted)}
    end
    function w:Restart()
        self.service:Destroy(); self.profile=copy(self.persisted); self.engine={}; self:Open()
    end
    function w:Close() if self.service then self.service:Destroy() end end
    function w:OpenEditor(service)
        local parent=control(nil); parent.Width:Set(1080); parent.Height:Set(1050)
        self.frame=env.import('/mods/ClaretHotbuild/modules/KeyboardEditor.lua').Create(parent,service or self.kb,{scale=.75,setHeight=function() end})
        return self.frame
    end
    function w:Find(text)
        for _,c in controls:Live() do
            if c.text==text then
                local node=c
                while node and node.visible and not node.destroyed do node=node.parent end
                if not node then return c end
            end
        end
    end
    function w:Button(text)
        local label=assert(self:Find(text),'missing visible label '..text)
        assert(label.parent.HandleEvent,'not clickable '..text)
        return label.parent
    end
    function w:Event(button,kind,mods,key,x,y)
        local event={Type=kind,Modifiers=mods or {},KeyCode=key,MouseX=x or button.Left()+button.Width()/2,
            MouseY=y or button.Top()+button.Height()/2}
        return button:HandleEvent(event)
    end
    function w:Click(text)
        local button=self:Button(text)
        self:Event(button,'ButtonPress',{Left=true},'LBUTTON')
        -- In FAF the released button is identified by KeyCode, not by a held modifier.
        if not button.destroyed then self:Event(button,'ButtonRelease',{},'LBUTTON') end
        return button
    end
    function w:VisibleContains(fragment)
        for _,c in controls:Live() do
            if type(c.text)=='string' and c.text:find(fragment,1,true) then
                local node=c
                while node and node.visible and not node.destroyed do node=node.parent end
                if not node then return true end
            end
        end
        return false
    end
    function w:Define(id,command)
        self.profile.UserKeyActions[id]={category='native test',action=command or ('foreign:'..id)}
    end
    w.import=env.import; w.mapper=mapper; w.modules=modules; w.controls=controls; w.env=env; w.control=control
    return w
end
local failures={}
local passed=0
local function Case(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1; print('PASS: '..name)
    else failures[#failures+1]=name; print('FAIL: '..name..': '..tostring(err)) end
end
local function Finish()
    print(string.format('Focused safety cases: %d passed, %d failed',passed,#failures))
    assert(#failures==0,table.concat(failures,'; '))
end
return {New=New,Copy=copy,Equal=equal,Enc=enc,Preset=preset,Context=context,Seed=seed,Case=Case,Finish=Finish}
