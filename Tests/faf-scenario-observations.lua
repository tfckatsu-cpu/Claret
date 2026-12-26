-- Invoke the shipped scenario files, not a second implementation. Handlers and
-- unitview updates are controlled; this is not physical input or a rendered frame.
local function module(path, env)
    local e = setmetatable(env, {__index = _G})
    assert(loadfile(path, 't', e))()
    return e
end
local noop = function() end
local function runPanel(owner, stickyRelease, bypassRequest)
    local focus, typed, result = {}, 0, {}
    local function prop()
        return setmetatable({Set=noop}, {__call=function() return 20 end})
    end
    local function control()
        return {
            Left=prop(),Top=prop(),Width=prop(),Height=prop(),Depth=prop(),SetSolidColor=noop,
            Show=function(self) self.hidden=false end, Hide=function(self) self.hidden=true end,
            IsHidden=function(self) return self.hidden end, GetAlpha=function() return 1 end,
            GetTopmostDepth=function() return 10 end, GetCurrentFocusControl=function() return focus end,
            SetText=function(self,text) self.text=text end, GetText=function(self) return self.text end,
            SetCaretPosition=noop, Destroy=function(self) self.dead=true end,
            AbandonFocus=function() if not stickyRelease then focus=nil end end,
            OnNonTextKeyPressed=function(self) typed=typed+1;self.text=self.text..'Ж' end,
        }
    end
    local frame = control()
    local function acquire(input) if owner then focus=input end end
    local inherited = {AcquireFocus=acquire}
    local edit = setmetatable({}, {
        __index=inherited,
        __call=function(class)
            local input=control()
            -- A foreign hook could focus it independently; readback alone
            -- does not prove that the sample reached the observed entry point.
            if bypassRequest then focus=input;input.AcquireFocus=noop end
            return setmetatable(input,{__index=class})
        end,
    })
    local mods = {
        ['/lua/maui/bitmap.lua']={Bitmap=control}, ['/lua/maui/edit.lua']={Edit=edit},
        ['/lua/ui/uiutil.lua']={SetupEditStd=noop},
    }
    -- Actually run the sample: removing AcquireFocus from its Open() must
    -- fail the healthy case, even though its Unicode handler still works.
    local ui = module('KnowledgeBase/examples/ExampleUI/panel.lua', {
        import=function(k) return mods[k] end, GetFrame=function() return frame end,
        STR_Utf8Len=function(v) return #v end, LOC=function() return 'Ready' end,
    })
    ui.Create(frame)
    local env = {import=function(path) return mods[path] or ui end, WaitFrames=noop, IsDestroyed=function(o) return o.dead end}
    module('KnowledgeBase/scenarios/panel.lua',env).Run({
        frame=frame,locale='US',capture=noop,rect=noop,
        layout={ReadRect=noop,CheckInside=function() return true end},
        check=function(k,v) result[k]=not not v;return v end,
    })
    assert(rawget(edit,'AcquireFocus')==nil and edit.AcquireFocus==acquire,'inherited observer must be retired')
    return result,typed
end
local good,t=runPanel(true,false);assert(good.focused and good.content and good.release_called and t==1)
local other,t=runPanel(false,false);assert(other.focused==false and other.content==false and t==0,'wrong focus')
local bypass,t=runPanel(true,false,true);assert(bypass.focused==false and t==0,'no matching request')
local sticky=runPanel(true,true);assert(sticky.release_called==false,'release must lose actual focus')
local function engineer(last)
    local selection,setCalls,held = {},0,{}
    local function unit(id) return {GetEntityId=function() return id end,GetArmy=function() return 1 end,
        GetUnitId=function() return 'uel0105' end,GetFractionComplete=function() return 1 end,
        GetMaxHealth=function() return 150 end,GetHealth=function() return 75 end} end
    local wanted,decoy=unit(11),unit(12)
    local stock=function() end
    local view={UpdateWindow=stock,controls={health={GetText=function() return '75 / 150' end},
        bg={GetAlpha=function() return 1 end},healthBar={IsHidden=function() return false end}}}
    local nextWriter=noop
    local env={import=function(p) return p:find('unitview.lua',1,true) and view or {HandleEsc=noop} end,
       GetSystemTimeSeconds=function() return 15 end,GetGameTimeSeconds=function() return 12 end,
       GetUnitById=function(id) assert(id==11);return wanted end,GetSelectedUnits=function() return selection end,
       UIZoomTo=noop,WaitSeconds=noop,GetFocusArmy=function() return 1 end,LOG=noop,
       SelectUnits=function(units) setCalls=setCalls+1;selection=units end,
       WaitFrames=function()
           if view.UpdateWindow~=stock and last~='missing' then
               view.UpdateWindow({entityId=11,userUnit=wanted})
               if last=='wrong' then view.UpdateWindow({entityId=12,userUnit=decoy})
               elseif last=='handle' then view.UpdateWindow({entityId=11,userUnit=decoy})
               elseif last=='changed' then view.UpdateWindow=nextWriter end
           end
       end,
       table=setmetatable({getn=function(a) return #a end},{__index=table})}
    module('KnowledgeBase/scenarios/engineer.lua',env).Run({ids={engineer=11},capture=noop,rect=noop,
        check=function(k,v) held[k]=not not v;return v end})
    assert(held.selected and held.damaged and setCalls==2 and #selection==0)
    assert(view.UpdateWindow==(last=='changed' and nextWriter or stock),'observer ownership')
    return held.hp_label
end
assert(engineer('right'))
for _,why in ipairs({'wrong','handle','changed','missing'}) do assert(not engineer(why),'false target: '..why) end
print('PASS: actual scenarios require current edit focus and last stock unitview writer identity')
