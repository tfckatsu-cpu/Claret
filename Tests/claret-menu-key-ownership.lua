-- Exercise the stock FAF 3841 separation of raw normal/debug layers (debug overlays effective lookup).
local localization = dofile('Tests/localization-test-helper.lua')
local id = 'ClaretCore_OpenMenu'
local default = {defaultKeyMap={['Alt-Z']='defaultNormal',['Ctrl-Y']='defaultCollision'},debugKeyMap={['Ctrl-Y']='defaultDebug'}}
local function copy(t)
    if type(t)~='table' then return t end
    local r={}; for k,v in pairs(t) do r[k]=copy(v) end; return r
end
local function equal(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~='table' then return a==b end
    for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function norm(key)
    local parts,base={},''
    for p in key:gmatch('[^-]+') do
        parts[p]=true
        if p~='Ctrl' and p~='Alt' and p~='Shift' then base=p end
    end
    return (parts.Ctrl and 'Ctrl-' or '')..(parts.Shift and 'Shift-' or '')..(parts.Alt and 'Alt-' or '')..base
end
local function create(profile)
    local w={profile=profile,engine={},writes=0,saves=0,failSave=false}
    local function get(k) return w.profile and w.profile[k] end
    local function set(k,v)
        if w.failField==k then w.failField=nil; error('injected profile write failure') end
        if w.profile then w.profile[k]=copy(v); w.writes=w.writes+1 end
    end
    local function debugMap() return copy(get('UserDebugKeyMap') or default.debugKeyMap) end
    local function currentMap()
        local raw=get('UserKeyMap')
        local m=copy(raw or default.defaultKeyMap)
        for k,v in pairs(raw and debugMap() or default.debugKeyMap) do m[k]=v end
        return m
    end
    local mapper={GetCurrentKeyMap=currentMap,GetUserDebugKeyMap=debugMap,
        GetDefaultKeyMapName=function() return '/lua/keymap/defaultkeymap.lua' end,
        GetActionName=function(a) return a end, GetKeyCodeLookup=function() return {[67]='C',[75]='K',[89]='Y',[90]='Z'} end,
        NormalizeKeyBinding=norm,NormalizeKey=function(k) return {key=norm(k):match('([^-]+)$')} end,
        GenerateHotbuildModifiers=function() return {} end,
        SetUserKeyAction=function(name,value) local m=copy(get('UserKeyActions') or {}); m[name]=value; set('UserKeyActions',m) end,
        -- The stock layer-merged API is deliberately not a safe exact-owner removal primitive.
        ClearUserKeyMapping=function(k)
            local user,debug=currentMap(),debugMap()
            if debug[k] then debug[k]=nil elseif user[k] then user[k]=nil end
            set('UserKeyMap',user); set('UserDebugKeyMap',debug)
        end}
    mapper.SetUserKeyMapping=function(k,old,action)
        mapper.ClearUserKeyMapping(k); local user,debug=currentMap(),debugMap()
        user[k]=action; set('UserKeyMap',user); set('UserDebugKeyMap',debug)
    end
    local env=setmetatable({ReUI={Options={Mods={}}},import=function(p)
        if p=='/mods/ClaretCore/modules/Localization.lua' then return {Localization=localization} end
        if p=='/lua/keymap/keymapper.lua' then return mapper end
        if p=='/lua/keymap/keydescriptions.lua' then return {keyDescriptions={}} end
        if p=='/lua/keymap/defaultkeymap.lua' then return default end
        assert(p=='/lua/user/prefs.lua',p)
        return {GetCurrentProfile=function() return w.profile end,GetFromCurrentProfile=get,SetToCurrentProfile=set}
    end,SavePreferences=function()
        if w.failSave then error('save failed') end
        w.persisted=copy(w.profile)
        if w.failSaveAfter then w.failSaveAfter=false; error('partial save failure') end
        w.saves=w.saves+1
    end,
        IN_AddKeyMapTable=function(m) for k,v in pairs(m) do w.engine[k]=v end end,
        IN_RemoveKeyMapTable=function(m) for k in pairs(m) do w.engine[k]=nil end end,
        WARN=function() end,LOG=function() end},{__index=_G})
    assert(loadfile('../mods/ClaretCore/modules/MenuKey.lua','t',env))()
    w.keys=env.Create(function() end); w.keys:Initialize(); w.keys:Start()
    return w
end
local passed,failed=0,0
local function case(label,f)
    local ok,err=pcall(f)
    if ok then passed=passed+1; print('PASS '..label)
    else failed=failed+1; print('FAIL '..label..': '..tostring(err)) end
end
for _,layer in ipairs({'UserKeyMap','UserDebugKeyMap'}) do
    case('late profile preserves foreign '..layer,function()
        local w=create(nil); assert(w.keys:Get()=='Ctrl-Alt-C' and w.saves==0)
        w.profile={ClaretCoreMenuKeyInitialized=true,UserKeyMap={['Alt-Z']='foreignNormal'},UserDebugKeyMap={['Ctrl-Y']='foreignDebug'},UserKeyActions={Other={action='opaque'}}}
        w.profile[layer]['Ctrl-Alt-C']='foreignLate'
        local foreign={action='foreignLate'}; w.engine['Ctrl-Alt-C']=foreign
        assert(w.keys:Set('Ctrl-K'))
        assert(w.profile[layer]['Ctrl-Alt-C']=='foreignLate','late foreign owner removed')
        assert(w.profile.UserKeyMap['Alt-Z']=='foreignNormal' and w.profile.UserDebugKeyMap['Ctrl-Y']=='foreignDebug')
        assert(w.profile.UserKeyMap['Ctrl-K']==id and w.profile.UserKeyActions[id] and w.profile.UserKeyActions.Other.action=='opaque')
        assert(w.engine['Ctrl-Alt-C']==foreign and w.keys:Get()=='Ctrl-K' and w.saves==1)
    end)
end

case('normal owner shadowed by debug foreign',function()
    local w=create({ClaretCoreMenuKeyInitialized=true,UserKeyMap={['Ctrl-Alt-C']=id},UserDebugKeyMap={['Ctrl-Alt-C']='foreignDebug'}})
    local foreign={action='foreignDebug'}; w.engine['Ctrl-Alt-C']=foreign
    assert(w.keys:Get()=='' and not w.keys:Matches({Type='KeyDown',RawKeyCode=67,Modifiers={Ctrl=true,Alt=true}}),'shadowed action must not claim key')
    assert(w.keys:Set('Ctrl-K'))
    assert(w.profile.UserKeyMap['Ctrl-Alt-C']==nil and w.profile.UserDebugKeyMap['Ctrl-Alt-C']=='foreignDebug')
    assert(w.engine['Ctrl-Alt-C']==foreign and w.profile.UserKeyMap['Ctrl-K']==id)
end)
case('debug owner shadowing normal foreign',function()
    local w=create({ClaretCoreMenuKeyInitialized=true,UserKeyMap={['Ctrl-Alt-C']='foreignNormal'},UserDebugKeyMap={['Ctrl-Alt-C']=id}})
    local foreign={action='foreignNormal'}; w.engine['Ctrl-Alt-C']=foreign
    assert(w.keys:Get()=='' and not w.keys:Validate('Ctrl-Alt-C'))
    assert(w.keys:Set(''))
    assert(w.profile.UserKeyMap['Ctrl-Alt-C']=='foreignNormal' and w.profile.UserDebugKeyMap['Ctrl-Alt-C']==nil)
    assert(w.engine['Ctrl-Alt-C']==foreign)
end)
case('initialization never replaces an existing shadowed owned assignment',function()
    local w=create({UserKeyMap={['Ctrl-K']=id},UserDebugKeyMap={['Ctrl-K']='foreignDebug'}})
    assert(w.profile.UserKeyMap['Ctrl-K']==id and w.profile.UserDebugKeyMap['Ctrl-K']=='foreignDebug')
    assert(not w.profile.UserKeyMap['Ctrl-Alt-C'] and w.keys:Get()=='')
    assert(w.profile.ClaretCoreMenuKeyInitialized and not w.engine['Ctrl-K'])
end)
case('normalized foreign alias in raw normal rejects assignment',function()
    local w=create({ClaretCoreMenuKeyInitialized=true,UserKeyMap={['Alt-Ctrl-C']='foreignAlias'},UserDebugKeyMap={['Alt-Ctrl-C']=id}})
    local before=copy(w.profile); local writes,saves=w.writes,w.saves
    assert(not w.keys:Set('Ctrl-Alt-C'))
    assert(equal(before,w.profile) and w.writes==writes and w.saves==saves)
end)
case('owned normalized alias is one canonical physical chord',function()
    local w=create({ClaretCoreMenuKeyInitialized=true,UserKeyMap={['Alt-Ctrl-C']=id},UserDebugKeyMap={['Ctrl-Alt-C']=id}})
    assert(w.keys:Get()=='Ctrl-Alt-C')
    assert(w.keys:Matches({Type='KeyDown',RawKeyCode=67,Modifiers={Ctrl=true,Alt=true}}))
    assert(w.engine['Ctrl-Alt-C'] and not w.engine['Alt-Ctrl-C'])
    assert(w.keys:Set('Ctrl-K'))
    assert(not w.profile.UserKeyMap['Alt-Ctrl-C'] and not w.profile.UserDebugKeyMap['Ctrl-Alt-C'])
end)
case('malformed occupied value cannot be claimed',function()
    local w=create({ClaretCoreMenuKeyInitialized=true,UserKeyMap={['Ctrl-K']=false},UserDebugKeyMap={}})
    local before=copy(w.profile); local writes=w.writes
    assert(not w.keys:Set('Ctrl-K'))
    assert(equal(before,w.profile) and writes==w.writes)
end)
case('default normal stays distinct from raw debug',function()
    local w=create({UserDebugKeyMap={['Ctrl-Y']='savedDebug',['Alt-Z']='foreignDebug'}})
    assert(w.profile.UserKeyMap['Ctrl-Y']=='defaultCollision' and w.profile.UserKeyMap['Alt-Z']=='defaultNormal')
    assert(w.profile.UserDebugKeyMap['Ctrl-Y']=='savedDebug' and w.profile.UserDebugKeyMap['Alt-Z']=='foreignDebug')
    assert(w.profile.UserKeyMap['Ctrl-Alt-C']==id and w.saves==1)
end)
case('late cleared profile does not adopt temporary shortcut',function()
    local w=create(nil); assert(w.keys:Get()=='Ctrl-Alt-C')
    w.profile={UserKeyMap={},UserDebugKeyMap={},ClaretCoreMenuKeyInitialized=true}
    local before=copy(w.profile)
    assert(w.keys:Get()=='','temporary default no longer belongs to saved profile')
    w.keys:Refresh(); assert(not w.engine['Ctrl-Alt-C'])
    assert(equal(before,w.profile) and w.writes==0 and w.saves==0)
end)
case('save failure restores exact raw layers and action definition',function()
    local w=create(nil); w.profile={ClaretCoreMenuKeyInitialized=true,UserKeyMap={['Alt-Z']='foreignNormal'},UserDebugKeyMap={['Ctrl-Y']='foreignDebug'},UserKeyActions={Other={action='opaque'}}}
    local before=copy(w.profile); w.failSave=true
    assert(not w.keys:Set('Ctrl-K'))
    assert(equal(before,w.profile),'raw profile/action definitions changed on refusal')
    assert(not w.engine['Ctrl-K'] and w.keys:Get()=='' and w.saves==0)
end)
case('partial save failure flushes restored raw assignment',function()
    local w=create({ClaretCoreMenuKeyInitialized=true,UserKeyMap={['Ctrl-Alt-C']=id},UserDebugKeyMap={['Ctrl-Y']='foreignDebug'}})
    local before=copy(w.profile); w.persisted=copy(before); w.failSaveAfter=true
    assert(not w.keys:Set('Ctrl-K'))
    assert(equal(before,w.profile) and equal(before,w.persisted),'partial flush survived rollback')
    assert(w.engine['Ctrl-Alt-C'] and not w.engine['Ctrl-K'])
end)
case('profile write failure never removes unattempted runtime-only chord',function()
    local w=create({ClaretCoreMenuKeyInitialized=true,UserKeyMap={['Alt-Z']='foreignNormal'},UserDebugKeyMap={}})
    local foreign={action='runtime only foreign'}; w.engine['Ctrl-K']=foreign
    local before=copy(w.profile); w.failField='UserKeyMap'
    assert(not w.keys:Set('Ctrl-K'))
    assert(w.engine['Ctrl-K']==foreign,'rollback removed chord never installed by Core')
    assert(equal(before,w.profile))
end)
case('no profile stays session-only',function()
    local w=create(nil); assert(w.keys:Set('Ctrl-K') and w.keys:Get()=='Ctrl-K')
    assert(w.engine['Ctrl-K'] and not w.engine['Ctrl-Alt-C'] and w.writes==0 and w.saves==0)
end)
case('unreadable layer refuses without rewriting other layer',function()
    local w=create({ClaretCoreMenuKeyInitialized=true,UserKeyMap={['Alt-Z']='foreignNormal'},UserDebugKeyMap={}})
    w.profile.UserDebugKeyMap=123; local before=copy(w.profile); local writes=w.writes
    assert(not w.keys:Set('Ctrl-K'))
    assert(equal(before,w.profile) and w.writes==writes)
end)
assert(failed==0,string.format('%d passed, %d failed',passed,failed))
print(string.format('PASS: %d layer ownership conditions',passed))
