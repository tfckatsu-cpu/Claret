local function T(key, first, second, third)
    local core = ReUI and ReUI.ClaretCore
    local localization=core and core.Localization
    if localization and type(localization.Text)=='function' then return localization.Text(key, first, second, third) end
    return key
end
local function SearchText(key)
    local core=ReUI and ReUI.ClaretCore
    local localization=core and core.Localization
    if localization and type(localization.SearchText)=='function' then return localization.SearchText(key) end
    return T(key)
end

-- Native FAF profile bindings used by the main Hotbuild keyboard page.
-- Existing preset and absolute-composite action IDs are intentionally reused.
function Create(runtime)
    local Prefs=import('/lua/user/prefs.lua')
    local Mapper=import('/lua/keymap/keymapper.lua')
    local descriptions=import('/lua/keymap/keydescriptions.lua').keyDescriptions
    local ContextActions=import('/mods/ClaretHotbuild/modules/ContextActions.lua')
    local Compatibility=import('/mods/ClaretHotbuild/modules/Compatibility.lua')
    local KeyboardMaps=import('/mods/ClaretHotbuild/modules/KeyboardMaps.lua')
    local service={}
    local actionPrefix='ClaretHotkeyContext_'
    local compositePrefix='ClaretHotkeyComposite_'
    local pairPrefix='ClaretHotkeyPair_'
    local acuOrderTargets={
        overcharge=true, move=true, attack=true, attack_move=true, patrol=true,
        reclaim=true, assist=true, repair=true, capture=true, teleport=true, stop=true,
    }
    local transportOrderTargets={
        move=true, attack=true, attack_move=true, transport_order=true, ferry=true,
        append_transport_cargo=true, dock=true, stop=true, soft_stop=true,
    }
    local doubleTargets={
        priority_common={priority_exact=true},
        select_acu=acuOrderTargets,
        select_acu_only=acuOrderTargets,
        select_transport={select_transport_screen=true,select_transport_map=true},
        select_transport_nearest={select_transport_screen=true,select_transport_map=true},
        select_scout={select_all_scouts=true},
        stop={soft_stop=true},
        soft_stop={stop=true},
    }
    local transportActions={'append_transport_cargo','ferry','transport_order'}
    local previousTransport={dock=true,dock_damaged=true,append_transport_cargo=true,ferry=true,transport_order=true,load_transports=true,select_transports_accumulate=true}
    local pairWarnings={}
    local quarantinedChords={}
    local rawAssignments
    local managed={}
    doubleTargets.dock={dock_damaged=true}
    doubleTargets.dock_damaged={dock=true}
    for _,first in ipairs(transportActions) do
        local targets={}
        for _,second in ipairs(transportActions) do
            if first~=second then targets[second]=true end
        end
        doubleTargets[first]=targets
    end
    for _,first in ipairs({'select_transport','select_transport_nearest'}) do
        for target in pairs(transportOrderTargets) do
            doubleTargets[first][target]=true
        end
        doubleTargets[first].load_transports=true
    end
    doubleTargets.select_transports_accumulate=transportOrderTargets
    doubleTargets.select_all_idle_transports={load_transports=true}
    local removedDoubleActions={build_storage_nearest=true,build_fabs_nearest=true}
    local profileName='ClaretHotbuildKeyboard'
    local pairsByKey={}
    local pairError
    local lastSaved, snapshotKnown
    local function CaptureSaved()
        local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
        lastSaved,snapshotKnown=plain.PlainCopy(Prefs.GetFromCurrentProfile(profileName))
    end
    local function SavedIsCurrent()
        if not snapshotKnown then return false end
        local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
        local current,ok=plain.PlainCopy(Prefs.GetFromCurrentProfile(profileName))
        return ok and plain.Same(current,lastSaved)
    end

    local function Enc(id)
        return string.gsub(id,'.',function(c) return string.format('%02X',string.byte(c)) end)
    end
    local function Dec(value)
        if type(value)~='string' or math.mod(string.len(value),2)~=0 then return nil end
        local result={}
        for i=1,string.len(value),2 do
            local byte=tonumber(string.sub(value,i,i+1),16); if not byte then return nil end
            table.insert(result,string.char(byte))
        end
        return table.concat(result)
    end
    local function ActionId(ref)
        if ref.kind=='preset' then return 'ClaretHotbuild_'..Enc(ref.id) end
        if ref.kind=='composite' then return ref.legacy and ('ClaretHotbuildAbsolute_'..Enc(ref.id)) or (compositePrefix..Enc(ref.id)) end
        if ref.kind=='action' then return actionPrefix..Enc(ref.id) end
    end
    local function KeyboardCompositeId(ref) return compositePrefix..Enc(ref.id) end
    local function PairId(chord) return pairPrefix..Enc(chord) end
    local function Chord(key,mods)
        local bits={}
        if mods and mods.ctrl then table.insert(bits,'Ctrl') end
        if mods and mods.alt then table.insert(bits,'Alt') end
        if mods and mods.shift then table.insert(bits,'Shift') end
        table.insert(bits,key)
        return Mapper.NormalizeKeyBinding(table.concat(bits,'-'))
    end
    function service:GetChoiceAvailability(ref)
        if type(ref)=='table' and ref.kind=='action' then
            local action=ContextActions.Get(ref.id)
            if action and action.priorityName and not ContextActions.HasPriorityHook('SetWeaponPrioritiesHotkey') then
                return false,T('hotbuild.transfer.evo')
            end
        end
        if type(ref)=='table' and ref.kind=='action'
            and (ref.id=='claret_selection_lock' or ref.id=='claret_selection_lock_hover' or ref.id=='claret_select_locked') then
            local available,reason=runtime:SelectionLockAvailability()
            if not available then return false,T(reason or 'hotbuild.selection_lock.unavailable') end
        end
        return true
    end
    local function Label(ref,withAvailability)
        if ref.kind=='pair' then
            local pair=pairsByKey[ref.id] or {}
            local preset=pair.preset and Label({kind='preset',id=pair.preset})
            local composite=pair.composite and Label({kind='composite',id=pair.composite})
            local action=pair.action and Label({kind='action',id=pair.action},withAvailability)
            local label=preset and composite and (preset..' · '..composite) or preset or composite
            if action then label=label and (label..' · '..action) or action end
            return label or ref.id
        end
        if ref.kind=='preset' then local b=runtime.model:Get(ref.id); return b and b.name or ref.id end
        if ref.kind=='composite' then local b=runtime.contextModel:Get(ref.id); return b and b.name or ref.id end
        if ref.kind=='action' then
            local a=ContextActions.Get(ref.id)
            local label=a and ((a.id=='smart_missile' and T('hotbuild.keyboard_bindings.s001') or a.label)..(a.obsolete and T('hotbuild.keyboard_bindings.s002') or '')) or ref.id
            if withAvailability then
                local available,reason=service:GetChoiceAvailability(ref)
                if not available then return label..' — '..reason end
            end
            return label
        end
        return ref.id or T('hotbuild.keyboard_bindings.s003')
    end
    local function GetMap(name) return Prefs.GetFromCurrentProfile(name) or {} end
    local function CopyMap(value)
        if type(value)~='table' then return value end
        local result={}; for key,item in pairs(value) do result[key]=item end
        return result
    end
    local function CurrentMap() return type(Mapper.GetCurrentKeyMap)=='function' and (Mapper.GetCurrentKeyMap() or {}) or {} end
    local function DebugMap() return type(Mapper.GetUserDebugKeyMap)=='function' and (Mapper.GetUserDebugKeyMap() or {}) or {} end
    local function AllMaps() return {GetMap('UserKeyMap'),GetMap('UserDebugKeyMap'),CurrentMap(),DebugMap()} end
    local function SavedMaps() return {GetMap('UserKeyMap'),GetMap('UserDebugKeyMap')} end
    local function OwnIds(maps)
        local ids={}
        for chord in pairs(pairsByKey) do ids[PairId(chord)]={kind='pair',id=chord} end
        for _,b in ipairs(runtime.model:List()) do ids[ActionId({kind='preset',id=b.id})]={kind='preset',id=b.id} end
        for _,b in ipairs(runtime.contextModel:List()) do
            local ref={kind='composite',id=b.id}
            ids['ClaretHotbuildAbsolute_'..Enc(ref.id)]={kind='composite',id=ref.id,legacy=true} -- Keep disabled absolute links visible and inert.
            ids[KeyboardCompositeId(ref)]=ref
        end
        for _,a in ipairs(ContextActions.List()) do ids[ActionId({kind='action',id=a.id})]={kind='action',id=a.id} end
        for _,map in ipairs(maps or SavedMaps()) do
            for _,id in pairs(map) do
                local prefix='ClaretHotbuildAbsolute_'
                if type(id)=='string' and string.sub(id,1,string.len(prefix))==prefix and not ids[id] then
                    local decoded=Dec(string.sub(id,string.len(prefix)+1))
                    if decoded then ids[id]={kind='composite',id=decoded,legacy=true} end
                end
                -- Preserve direct action IDs that were saved by older catalogs
                -- but are no longer returned by ContextActions.List().
                local directPrefix=actionPrefix
                if type(id)=='string' and string.sub(id,1,string.len(directPrefix))==directPrefix and not ids[id] then
                    local decoded=Dec(string.sub(id,string.len(directPrefix)+1))
                    if decoded and ContextActions.Get(decoded) then
                        ids[id]={kind='action',id=decoded,legacy=true}
                    end
                end
            end
        end
        return ids
    end
    local function RegistrationScript(id,ref)
        local script
        if ref.kind=='pair' then script=string.format('UI_Lua import("/mods/ClaretHotbuild/modules/Runtime.lua").ExecuteKeyboardPair(%q, IsKeyDown(16))',ref.id)
        elseif ref.kind=='preset' then script=string.format('UI_Lua import("/mods/ClaretHotbuild/modules/Runtime.lua").Execute(%q, IsKeyDown(16))',ref.id)
        elseif ref.kind=='composite' then
            if id=='ClaretHotbuildAbsolute_'..Enc(ref.id) then
                script=string.format('UI_Lua import("/mods/ClaretHotbuild/modules/Runtime.lua").ExecuteAbsolute(%q)',ref.id)
            else
                script=string.format('UI_Lua import("/mods/ClaretHotbuild/modules/Runtime.lua").ExecuteKeyboardComposite(%q)',ref.id)
            end
        else script=string.format('UI_Lua import("/mods/ClaretHotbuild/modules/Runtime.lua").ExecuteKeyboardAction(%q)',ref.id) end
        return script
    end
    local function Register(id,ref)
        local definition={action=RegistrationScript(id,ref),category='Claret Hotbuild'}
        Mapper.SetUserKeyAction(id,definition)
        descriptions[id]=Label(ref)
    end
    local function MappedActions(chord)
        local _,byChord=KeyboardMaps.Index(SavedMaps(),Mapper.NormalizeKeyBinding)
        return byChord[chord] or {}
    end
    function service:IsFafAction(id)
        return import('/mods/ClaretHotbuild/modules/FafActions.lua').Resolve(id)
    end
    function service:GetFafChoices(technical)
        return import('/mods/ClaretHotbuild/modules/FafActions.lua').Choices(technical,AllMaps(),Mapper,T)
    end
    local function Candidate(ref)
        if type(ref)~='table' or type(ref.kind)~='string' or type(ref.id)~='string' then return false end
        if ref.kind=='native' then return service:IsFafAction(ref.id) end
        if ref.kind=='preset' then return runtime.model:Get(ref.id)~=nil end
        if ref.kind=='composite' then return ref.legacy==true or runtime.contextModel:Get(ref.id)~=nil end
        if ref.kind=='action' then local action=ContextActions.Get(ref.id); return action~=nil and not action.obsolete end
        return false
    end
    local function ForeignAt(chord,except)
        for _,map in ipairs(AllMaps()) do
            for key,id in pairs(map) do
                if Mapper.NormalizeKeyBinding(key)==chord and id~=except then return id end
            end
        end
        local generated=type(Mapper.GenerateHotbuildModifiers)=='function' and (Mapper.GenerateHotbuildModifiers() or {}) or {}
        for key,definition in pairs(generated) do
            if Mapper.NormalizeKeyBinding(key)==chord then
                return 'Hotbuild modifier',type(definition)=='table' and definition.action or nil
            end
        end
    end
    local function PairIsMapped(chord,actions,ids)
        if not actions then return false end
        if actions[PairId(chord)] then return true end
        local pair=pairsByKey[chord]
        if pair and pair.doubleFirst then
            ids=ids or OwnIds()
            for id in pairs(actions) do
                local ref=ids[id]
                if ref and ref.kind=='action' and ref.id==pair.doubleFirst then return true end
            end
        end
        return false
    end
    local function WithShift(chord)
        local parts={}
        for part in string.gmatch(chord,'[^%-]+') do table.insert(parts,part) end
        if table.getn(parts)<1 then return nil end
        local key=table.remove(parts)
        for _,modifier in ipairs(parts) do if modifier=='Shift' then return nil end end
        table.insert(parts,'Shift')
        table.insert(parts,key)
        return Mapper.NormalizeKeyBinding(table.concat(parts,'-'))
    end
    local function FactoryShiftOverrides(byChord,ids)
        local generated=type(Mapper.GenerateHotbuildModifiers)=='function'
            and (Mapper.GenerateHotbuildModifiers() or {}) or {}
        local generatedByChord={}
        for key,definition in pairs(generated) do
            local normalized=Mapper.NormalizeKeyBinding(key)
            if normalized then generatedByChord[normalized]=definition end
        end
        local overrides={}
        for chord,pair in pairs(pairsByKey) do
            if pair.preset and PairIsMapped(chord,byChord[chord],ids) then
                local shifted=WithShift(chord)
                local native=shifted and generatedByChord[shifted]
                if shifted and not byChord[shifted] then
                    -- A free Shift chord is only a factory convenience.
                    -- Preserve a real FAF-generated modifier, but do not
                    -- synthesize the unshifted pair as its fallback.
                    local fallback=type(native)=='table' and type(native.action)=='string'
                        and string.format('%q',native.action) or 'nil'
                    local copy={category='Claret Hotbuild'}
                    if type(native)=='table' then
                        for field,value in pairs(native) do copy[field]=value end
                    end
                    copy.action=string.format(
                        'UI_Lua import("/mods/ClaretHotbuild/modules/Runtime.lua").ExecuteFactoryShift(%q,%s)',
                        chord,fallback)
                    overrides[shifted]=copy
                end
            end
        end
        return overrides
    end
    local function CopyPairs(source)
        local result={}
        for chord,pair in pairs(source) do result[chord]={preset=pair.preset,composite=pair.composite,action=pair.action,doubleFirst=pair.doubleFirst,doubleSecond=pair.doubleSecond} end
        return result
    end
    local function ReadPairs(saved,invalid,owned)
        if saved==nil then return {} end
        if type(saved)~='table' or (saved.version~=1 and saved.version~=2) or type(saved.assignments)~='table' then
            return nil,nil,T('hotbuild.keyboard_bindings.s004')
        end
        for field in pairs(saved) do
            if field~='version' and field~='assignments' then return nil,nil,T('hotbuild.keyboard_bindings.s004') end
        end
        local result,warnings={},{}
        for chord,pair in pairs(saved.assignments) do
            local reason
            if type(chord)~='string' or chord=='' or Mapper.NormalizeKeyBinding(chord)~=chord then
                reason='invalid key chord'
            elseif type(pair)~='table' then
                reason='invalid assignment record'
            else
                for field,value in pairs(pair) do
                    if field~='preset' and field~='composite' and field~='action' and field~='doubleFirst' and field~='doubleSecond' then
                        reason='unknown assignment field: '..tostring(field); break
                    end
                    if type(value)~='string' or value=='' then
                        reason='invalid assignment field: '..tostring(field); break
                    end
                end
            end
            if not reason and (pair.doubleFirst==nil)~=(pair.doubleSecond==nil) then
                reason='incomplete double assignment'
            end
            local doubleFirst,doubleSecond
            if not reason then
                doubleFirst=pair.doubleFirst
                doubleSecond=pair.doubleSecond
                if removedDoubleActions[doubleFirst] or removedDoubleActions[doubleSecond] then
                    doubleFirst=nil
                    doubleSecond=nil
                end
                if doubleFirst and not (doubleTargets[doubleFirst] and doubleTargets[doubleFirst][doubleSecond])
                    and not (previousTransport[doubleFirst] and previousTransport[doubleSecond] and doubleFirst~=doubleSecond) then
                    reason='incompatible double assignment'
                end
            end
            if reason then
                if type(chord)=='string' then invalid[chord]=true end
                table.insert(warnings, {chord=tostring(chord),reason=reason})
            elseif pair.preset or pair.composite or pair.action or doubleFirst then
                result[chord]={preset=pair.preset,composite=pair.composite,action=pair.action,doubleFirst=doubleFirst,doubleSecond=doubleSecond}
                owned[chord]=true
            end
        end
        return result,warnings
    end
    local function LoadPairs()
        local saved=Prefs.GetFromCurrentProfile(profileName)
        rawAssignments=type(saved)=='table' and saved.assignments or nil
        quarantinedChords={}
        return ReadPairs(saved,quarantinedChords,managed)
    end
    function service:ValidBackupKeyboard(saved,normal,debug)
        local result,warnings=ReadPairs(saved,{},{})
        if not result or next(warnings or {}) or
            not import('/mods/ClaretHotbuild/modules/ProfileData.lua').Same(result,saved and saved.assignments or {}) then
            return false
        end
        for _,map in ipairs({normal,debug}) do
            for key,id in pairs(map) do
                if string.sub(id,1,string.len(pairPrefix))==pairPrefix then
                    local chord=Mapper.NormalizeKeyBinding(key)
                    if not result[chord] or PairId(chord)~=id then return false end
                end
            end
        end
        return true
    end
    function service:BackupCode()
        return import('/mods/ClaretHotbuild/modules/ProfileBackup.lua').CreateCode(self)
    end
    function service:PreviewRestore(code)
        if runtime.isReplay or runtime.backupRestored then return nil,'hotbuild.backup.blocked' end
        local preview,why=import('/mods/ClaretHotbuild/modules/ProfileBackup.lua').PreviewRestore(self,code)
        if not preview then return nil,why end
        local apply=preview.Apply
        function preview:Apply()
            if not runtime.active or runtime.backupRestored then return false,'hotbuild.backup.blocked' end
            local ok,message=apply(self)
            if ok or message=='hotbuild.backup.uncertain' then
                -- FAF caches the template lists at module load. Prevent a
                -- stale editor or closing refresh from writing over the restore.
                runtime.backupRestored=message
                runtime.active=false
            end
            return ok,message
        end
        return preview
    end
    function service:RestoreStatus() return runtime.backupRestored end
    -- Quarantined raw records are merged back verbatim; only managed chords
    -- removed by the user disappear from the saved profile.
    local function Profile(pairsValue)
        local assignments={}
        for chord,pair in pairs(rawAssignments or {}) do assignments[chord]=pair end
        for chord in pairs(managed) do
            if not pairsValue[chord] then assignments[chord]=nil end
        end
        for chord,pair in pairs(pairsValue) do
            assert(not quarantinedChords[chord], 'cannot replace a quarantined assignment')
            managed[chord]=true
            assignments[chord]={preset=pair.preset,composite=pair.composite,action=pair.action,doubleFirst=pair.doubleFirst,doubleSecond=pair.doubleSecond}
        end
        return {version=2,assignments=assignments}
    end
    local function Migrate()
        local loaded,warnings,shapeError=LoadPairs()
        pairWarnings=warnings or {}
        if not loaded then pairError=shapeError or T('hotbuild.keyboard_bindings.s004'); pairsByKey={}; return end
        pairsByKey=loaded
        local user=Prefs.GetFromCurrentProfile('UserKeyMap')
        local maps={CopyMap(user or CurrentMap()) or {},
            CopyMap(Prefs.GetFromCurrentProfile('UserDebugKeyMap') or DebugMap()) or {}}
        if not user then
            for key,id in pairs(maps[2]) do if maps[1][key]==id then maps[1][key]=nil end end
        end
        local proposed=CopyPairs(loaded)
        local ids=OwnIds(maps)
        local migrated={}
        for _,map in ipairs(maps) do
            for key,id in pairs(map) do
                local ref=ids[id]
                if type(id)=='string' and string.sub(id,1,string.len(pairPrefix))==pairPrefix then
                    local decoded=Dec(string.sub(id,string.len(pairPrefix)+1))
                    if decoded and quarantinedChords[decoded] then
                        -- The raw pair record stays quarantined; its assignment is kept as is.
                    else
                        local chord=Mapper.NormalizeKeyBinding(key)
                        if not ref or ref.kind~='pair' or ref.id~=chord then
                            pairError=T('hotbuild.keyboard_bindings.s006')..chord..T('hotbuild.keyboard_bindings.s007'); return
                        end
                    end
                end
                local chord=Mapper.NormalizeKeyBinding(key)
                if ref and not quarantinedChords[chord]
                    and (ref.kind=='preset' or (ref.kind=='composite' and not ref.legacy)) then
                    local pair
                    if ref.kind=='preset' then
                        local preset=runtime.model:Get(ref.id)
                        pair={preset=ref.id,composite=preset and preset.grid and preset.grid.context}
                    else pair={composite=ref.id} end
                    local existing=proposed[chord]
                    if existing and (existing.preset~=pair.preset or existing.composite~=pair.composite) then
                        pairError=T('hotbuild.keyboard_bindings.s008')..chord..T('hotbuild.keyboard_bindings.s009'); return
                    end
                    local old=proposed[chord]
                    if old then pair.doubleFirst=old.doubleFirst; pair.doubleSecond=old.doubleSecond; pair.action=old.action end
                    proposed[chord]=pair
                    map[key]=PairId(chord)
                    migrated[chord]=true
                end
            end
        end
        if not next(migrated) then return end
        local beforeProfile=Prefs.GetFromCurrentProfile(profileName)
        local beforeUser=Prefs.GetFromCurrentProfile('UserKeyMap')
        local beforeDebug=Prefs.GetFromCurrentProfile('UserDebugKeyMap')
        local beforeActions=CopyMap(Prefs.GetFromCurrentProfile('UserKeyActions'))
        local beforeDescriptions=CopyMap(descriptions)
        local ok,err=pcall(function()
            pairsByKey=proposed
            Prefs.SetToCurrentProfile(profileName,Profile(proposed))
            Prefs.SetToCurrentProfile('UserKeyMap',maps[1]); Prefs.SetToCurrentProfile('UserDebugKeyMap',maps[2])
            for chord in pairs(migrated) do Register(PairId(chord),{kind='pair',id=chord}) end
            SavePreferences()
        end)
        if not ok then
            pairsByKey=loaded
            Prefs.SetToCurrentProfile(profileName,beforeProfile)
            Prefs.SetToCurrentProfile('UserKeyMap',beforeUser); Prefs.SetToCurrentProfile('UserDebugKeyMap',beforeDebug)
            Prefs.SetToCurrentProfile('UserKeyActions',beforeActions)
            for id in pairs(descriptions) do descriptions[id]=nil end
            for id,value in pairs(beforeDescriptions or {}) do descriptions[id]=value end
            pcall(SavePreferences)
            pairError=T('hotbuild.keyboard_bindings.s010')..tostring(err)
        end
    end
    function service:GetPair(chord)
        local pair=pairsByKey[chord]
        return pair and {preset=pair.preset,composite=pair.composite,action=pair.action,doubleFirst=pair.doubleFirst,doubleSecond=pair.doubleSecond} or nil
    end
    function service:GetDoubleForKey(key,mods)
        local chord=Chord(key,mods); local pair=chord and pairsByKey[chord]
        return pair and pair.doubleFirst and {first=pair.doubleFirst,second=pair.doubleSecond} or nil
    end
    function service:GetDouble(chord)
        local pair=pairsByKey[chord]
        return pair and pair.doubleFirst and {first=pair.doubleFirst,second=pair.doubleSecond} or nil
    end
    function service:GetDoubleChoices(actionId)
        local result={}; for target in pairs(doubleTargets[actionId] or {}) do
            local action=ContextActions.Get(target); if action and not action.obsolete then table.insert(result,{id=target,label=action.label}) end
        end
        table.sort(result,function(a,b) return a.id<b.id end); return result
    end
    local DoubleOwner
    local function PersistDouble(proposed,key,mods,first,owner,errorKey)
        local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
        local beforePairs,beforeManaged=CopyPairs(pairsByKey),CopyMap(managed)
        local before=Prefs.GetFromCurrentProfile(profileName)
        local previous,known=plain.PlainCopy(before)
        if not known then return false,T('hotbuild.identity.unreadable') end
        local attempted
        local function Matches(snapshot)
            local value,readable=plain.PlainCopy(Prefs.GetFromCurrentProfile(profileName))
            return readable and plain.Same(value,snapshot)
        end
        local ok,err=pcall(function()
            pairsByKey=proposed
            local value=Profile(proposed)
            local readable
            attempted,readable=plain.PlainCopy(value)
            assert(readable,'unreadable double assignment')
            Prefs.SetToCurrentProfile(profileName,value)
            SavePreferences()
        end)
        if ok and Matches(attempted) then
            local readable,_,_,actual=pcall(DoubleOwner,key,mods,first)
            if readable and actual==owner then CaptureSaved(); return true end
            err=T('hotbuild.keyboard_bindings.s037')
        elseif ok then err=T('hotbuild.faf.restore_error') end
        pairsByKey,managed=beforePairs,beforeManaged
        -- A third value belongs to the newer profile writer, not this edit.
        if not Matches(previous) then
            if not attempted or not Matches(attempted) then return false,T('hotbuild.faf.restore_error') end
            local old,readable=plain.PlainCopy(before)
            local restore=previous
            if readable and plain.Same(old,previous) then restore=before end
            if not pcall(Prefs.SetToCurrentProfile,profileName,restore) then return false,T('hotbuild.faf.restore_error') end
        end
        if not pcall(SavePreferences) or not Matches(previous) then return false,T('hotbuild.faf.restore_error') end
        return false,ok and err or (T(errorKey)..tostring(err))
    end
    function service:SetDoubleForKey(key,mods,first,second,receipt)
        if pairError then return false,pairError end
        if not SavedIsCurrent() then return false,T('hotbuild.keyboard_bindings.s037') end
        local chord=Chord(key,mods); local allowed=doubleTargets[first]
        if quarantinedChords[chord] then return false,T('hotbuild.keyboard_bindings.damaged') end
        if not chord or not allowed or not allowed[second] then return false,T('hotbuild.keyboard_bindings.s011') end
        local secondAction=ContextActions.Get(second)
        if not secondAction or secondAction.obsolete then return false,T('hotbuild.keyboard_bindings.s011') end
        local current,why,owner=self:DoubleReceipt(key,mods,first)
        if not current then return false,why end
        if receipt and receipt~=current then return false,T('hotbuild.keyboard_bindings.s037') end
        local proposed=CopyPairs(pairsByKey); local pair=proposed[chord] or {}
        pair.doubleFirst=first; pair.doubleSecond=second; proposed[chord]=pair
        return PersistDouble(proposed,key,mods,first,owner,'hotbuild.keyboard_bindings.s013')
    end
    function service:ClearDoubleForKey(key,mods,receipt,first)
        if pairError then return false,pairError end
        if not SavedIsCurrent() then return false,T('hotbuild.keyboard_bindings.s037') end
        local chord=Chord(key,mods); local old=pairsByKey[chord]
        local owner,action
        if receipt or (old and old.doubleFirst) then
            action=first or (old and old.doubleFirst)
            local current,why,identity=self:DoubleReceipt(key,mods,action)
            owner=identity
            if not current then return false,why end
            if receipt and receipt~=current then return false,T('hotbuild.keyboard_bindings.s037') end
        end
        if not old or not old.doubleFirst then return true end
        local proposed=CopyPairs(pairsByKey); local pair=proposed[chord]
        pair.doubleFirst=nil; pair.doubleSecond=nil
        if not pair.preset and not pair.composite and not pair.action then proposed[chord]=nil end
        return PersistDouble(proposed,key,mods,action,owner,'hotbuild.keyboard_bindings.s014')
    end
    function service:GetPairError() return pairError end
    function service:GetPairWarnings()
        local result={}
        for i,warning in ipairs(pairWarnings) do result[i]={chord=warning.chord,reason=warning.reason} end
        return result
    end
    function service:PairedBindings(model)
        local result={}
        local _,byChord=KeyboardMaps.Index(SavedMaps(),Mapper.NormalizeKeyBinding)
        for chord,pair in pairs(pairsByKey) do
            local binding=pair.preset and model:Get(pair.preset)
            if binding and pair.composite and PairIsMapped(chord,byChord[chord]) then
                binding.grid=binding.grid or {buildings={},units={}}
                binding.grid.context=pair.composite; binding.key=chord
                table.insert(result,binding)
            end
        end
        return result
    end
    -- Native FAF actions occupy the whole chord. Confirm even a Claret-owned
    -- pair, and invalidate the prompt if either of its slots has changed.
    local function ValidateNative(ref,chord,pair)
        local maps=AllMaps()
        local _,byChord=KeyboardMaps.Index(maps,Mapper.NormalizeKeyBinding)
        local ids=byChord[chord] or {}
        local occupant=next(ids)
        if occupant and next(ids,occupant) then return false,T('hotbuild.keyboard_bindings.s028'),{kind='multiple'} end
        if not pair and occupant==ref.id then return true,nil,{unchanged=true} end
        local generated,command
        if not occupant then generated,command=ForeignAt(chord,ref.id) end
        if not occupant and not pair and not generated then return true end
        local token='native:'..Enc(chord)..':'..Enc(ref.id)..':'..Enc(occupant or generated or '')..':'..Enc(command or '')
        local label
        if occupant then
            local own=OwnIds(maps)[occupant]
            label=own and Label(own) or Mapper.GetActionName(occupant) or occupant
        elseif generated then
            label=T('hotbuild.keyboard_bindings.s019')
        end
        if pair then
            for _,field in ipairs({'preset','composite','action','doubleFirst','doubleSecond'}) do
                token=token..':'..Enc(pair[field] or '')
            end
            if not PairIsMapped(chord,ids) then
                return false,label and (T('hotbuild.keyboard_bindings.s020')..label..'?')
                    or T('hotbuild.keyboard_bindings.s021'),{kind='conflict',id=token}
            end
            if pair.doubleSecond then label=label..' · '..Label({kind='action',id=pair.doubleSecond}) end
        end
        return false,T('hotbuild.keyboard.native.replace'),{kind='conflict',id=token,previous=label}
    end
    local function ValidateChoice(self,ref,key,mods)
        if pairError then return false,pairError end
        if not Candidate(ref) then return false,T('hotbuild.keyboard_bindings.s015') end
        if ref.legacy then return false,T('hotbuild.keyboard_bindings.s016') end
        local available,reason=self:GetChoiceAvailability(ref)
        if not available then return false,reason end
        local chord=Chord(key,mods)
        if not chord or chord=='' then return false,T('hotbuild.keyboard_bindings.s017') end
        if quarantinedChords[chord] then return false,T('hotbuild.keyboard_bindings.damaged') end
        local pair=pairsByKey[chord]
        if ref.kind=='native' then return ValidateNative(ref,chord,pair) end
        if ref.kind=='action' and ref.id=='claret_selection_lock_hover' and pair then
            return false,T('hotbuild.selection_lock.standalone')
        end
        if ref.kind=='preset' or ref.kind=='composite' then
            if pair and pair.action=='claret_selection_lock_hover' then
                return false,T('hotbuild.selection_lock.standalone')
            end
            local ids=OwnIds()
            for _,map in ipairs(AllMaps()) do
                for mappedKey,id in pairs(map) do
                    local existing=ids[id]
                    if Mapper.NormalizeKeyBinding(mappedKey)==chord and existing
                        and existing.kind=='action' and existing.id=='claret_selection_lock_hover' then
                        return false,T('hotbuild.selection_lock.standalone')
                    end
                end
            end
        end
        if pair and not PairIsMapped(chord,MappedActions(chord)) then
            local occupant
            for _,map in ipairs(AllMaps()) do
                for mappedKey,id in pairs(map) do
                    if Mapper.NormalizeKeyBinding(mappedKey)==chord then
                        if occupant and occupant~=id then return false,T('hotbuild.keyboard_bindings.s018'),{kind='multiple'} end
                        occupant=id
                    end
                end
            end
            local generated=not occupant and ForeignAt(chord,PairId(chord))=='Hotbuild modifier'
            local label=generated and T('hotbuild.keyboard_bindings.s019')
                or (occupant and (OwnIds()[occupant] and Label(OwnIds()[occupant]) or Mapper.GetActionName(occupant) or occupant))
            local message=label and (T('hotbuild.keyboard_bindings.s020')..tostring(label)..'?')
                or T('hotbuild.keyboard_bindings.s021')
            -- The editor may stay open while FAF changes the occupant. A
            -- confirmation only covers the assignment shown in that dialog.
            local source=occupant and ('action:'..occupant) or (generated and 'modifier' or 'empty')
            return false,message,{kind='conflict',id='stale:'..chord..':'..source,stale=true}
        end
        local except=pair and PairId(chord) or (ref.kind=='action' and ActionId(ref) or PairId(chord))
        local foreign=ForeignAt(chord,except)
        if foreign and (ref.kind=='preset' or ref.kind=='composite') then
            local existing=OwnIds()[foreign]
            if existing and (existing.kind=='action' or existing.kind=='composite') then foreign=nil end
        end
        if foreign and ref.kind=='action' and ref.id~='claret_selection_lock_hover' then
            local existing=OwnIds()[foreign]
            if existing and existing.kind=='composite' then foreign=nil end
        end
        if foreign=='Hotbuild modifier' then
            return false,T('hotbuild.keyboard_bindings.s022'),
                {kind='conflict',id=foreign}
        end
        if ref.kind=='preset' or ref.kind=='composite' then
            local presetId=ref.kind=='preset' and ref.id or (pair and pair.preset)
            local contextId=ref.kind=='composite' and ref.id or (pair and pair.composite)
            if presetId and contextId then
                local preset=runtime.model:Get(presetId)
                if not preset then return false,T('hotbuild.keyboard_bindings.s023') end
                preset.grid=preset.grid or {buildings={},units={}}
                preset.grid.context=contextId
                local valid,_,details=Compatibility.ValidateBinding(preset,runtime.contextModel,runtime:Catalog())
                if not valid then
                    local kind=details and details.kind
                    if kind=='build_context' then return false,T('hotbuild.keyboard_bindings.s024') end
                    if kind=='factory' then return false,T('hotbuild.keyboard_bindings.s025') end
                    if kind=='absolute_link' then return false,T('hotbuild.keyboard_bindings.s026') end
                    return false,T('hotbuild.keyboard_bindings.s027')
                end
            end
        end
        if foreign then
            for _,map in ipairs(AllMaps()) do
                for mappedKey,id in pairs(map) do
                    if Mapper.NormalizeKeyBinding(mappedKey)==chord and id~=except and id~=foreign then
                        return false,T('hotbuild.keyboard_bindings.s028'),{kind='multiple'}
                    end
                end
            end
            local own=OwnIds()[foreign]
            return false,T('hotbuild.keyboard_bindings.s029')..tostring(own and Label(own) or Mapper.GetActionName(foreign) or foreign),{kind='conflict',id=foreign}
        end
        return true
    end
    local function BindingContext(bindings)
        return {maps=AllMaps(),actions=GetMap('UserKeyActions'),bindings=bindings or Mapper.GetKeyMappings(true) or {},
            generated=type(Mapper.GenerateHotbuildModifiers)=='function' and (Mapper.GenerateHotbuildModifiers() or {}) or {}}
    end
    -- A confirmation covers the exact chord, requested binding, each saved
    -- layer, effective/default actions, generated command and pair slots.
    local function ReceiptContext()
        local context=BindingContext()
        context.own=OwnIds(context.maps)
        return context
    end
    local function ConflictReceipt(ref,chord,context)
        context=context or ReceiptContext()
        local maps,actions,bindings,own=context.maps,context.actions,context.bindings,context.own
        local fields, layers, owners={}, {}, {}
        local rawCount=0
        local layerNames={T('hotbuild.identity.normal'),T('hotbuild.identity.debug'),
            T('hotbuild.identity.effective'),T('hotbuild.identity.debug')}
        local named={}
        for index,map in ipairs(maps) do
            for key,id in pairs(map) do
                if Mapper.NormalizeKeyBinding(key)==chord then
                    owners[id]=true
                    if index<=2 then rawCount=rawCount+1 end
                    local action=actions[id]
                    local command=type(action)=='table' and action.action or ''
                    local effective=bindings[key]
                    local effectiveCommand=type(effective)=='table' and effective.action or ''
                    table.insert(fields,tostring(index)..':'..Enc(tostring(key))..':'..Enc(tostring(id))
                        ..':'..Enc(tostring(command))..':'..Enc(tostring(effectiveCommand)))
                    if index<=2 or not named[id] then
                        local label=own[id] and Label(own[id]) or Mapper.GetActionName(id) or id
                        -- The receipt still includes the exact ID above. Show the
                        -- readable action, not an encoded wrapper that can
                        -- consume the whole visible line.
                        table.insert(layers,layerNames[index]..': '..tostring(label))
                    end
                    named[id]=true
                end
            end
        end
        for key,definition in pairs(context.generated) do
            if Mapper.NormalizeKeyBinding(key)==chord then
                table.insert(fields,'g:'..Enc(tostring(key))..':'..Enc(tostring(type(definition)=='table' and definition.action or '')))
                table.insert(layers,T('hotbuild.keyboard_bindings.s019'))
            end
        end
        table.sort(fields)
        table.sort(layers)
        local pair=pairsByKey[chord] or {}
        local saved=Prefs.GetFromCurrentProfile(profileName)
        local raw=type(saved)=='table' and type(saved.assignments)=='table' and saved.assignments[chord] or nil
        local function Slots(value)
            local tokens={}
            if type(value)=='table' then
                for field,item in pairs(value) do
                    if type(field)~='string' or type(item)~='string' then return nil end
                    table.insert(tokens,Enc(field)..':'..Enc(item))
                end
            elseif value~=nil then return nil end
            table.sort(tokens)
            return table.concat(tokens,';')
        end
        local live, stored=Slots(pair),Slots(raw)
        if not live or not stored then return nil end
        local ownerToken='occupant:'..Enc(chord)..':'..Enc(ref.kind)..':'..Enc(ref.id)..':'..table.concat(fields,';')
        local token=ownerToken..':'..live..':'..stored
        local count=0; for _ in pairs(owners) do count=count+1 end
        return token,layers,count>1 or rawCount>1,ownerToken
    end

    -- Both the editor and a late map reload need the same unambiguous
    -- owner. Return the actual map key, whose modifier order may differ.
    local function DoubleBindingKey(context,chord,ref)
        local id=ref.kind=='pair' and PairId(chord) or ActionId(ref)
        local definition=context.actions[id]
        local script=RegistrationScript(id,ref)
        if type(definition)~='table' or definition.category~='Claret Hotbuild' or definition.action~=script then
            return nil
        end
        local effective,rawCount=nil,0
        for index,map in ipairs(context.maps) do
            for mappedKey,value in pairs(map) do
                if Mapper.NormalizeKeyBinding(mappedKey)==chord then
                    if value~=id then return nil end
                    if index<=2 then rawCount=rawCount+1 end
                    if index==3 then
                        local command=context.bindings[mappedKey]
                        if effective or type(command)~='table' or command.action~=script then return nil end
                        effective=mappedKey
                    end
                end
            end
        end
        if not effective or rawCount>1 then return nil end
        for mappedKey in pairs(context.generated) do
            if Mapper.NormalizeKeyBinding(mappedKey)==chord then return nil end
        end
        return effective
    end
    DoubleOwner=function(key,mods,first)
        local chord=Chord(key,mods)
        if not chord or not doubleTargets[first] or quarantinedChords[chord] then return nil,T('hotbuild.keyboard_bindings.s012') end
        local pair=pairsByKey[chord]
        local ref={kind='action',id=first}
        if pair and (pair.preset or pair.composite or pair.action) then
            if pair.action~=first then return nil,T('hotbuild.keyboard_bindings.s012') end
            ref={kind='pair',id=chord}
        elseif pair and pair.doubleFirst and pair.doubleFirst~=first then return nil,T('hotbuild.keyboard_bindings.s012') end
        local context=ReceiptContext()
        if not DoubleBindingKey(context,chord,ref) then return nil,T('hotbuild.keyboard_bindings.s012') end
        local token,_,_,owner=ConflictReceipt({kind='double',id=first},chord,context)
        if not token then return nil,T('hotbuild.keyboard_bindings.damaged') end
        return token,nil,owner
    end
    function service:DoubleReceipt(key,mods,first)
        if pairError then return nil,pairError end
        if not SavedIsCurrent() then return nil,T('hotbuild.keyboard_bindings.s037') end
        local ok,token,why,owner=pcall(DoubleOwner,key,mods,first)
        if not ok then return nil,T('hotbuild.identity.unreadable') end
        return token,why,owner
    end

    local function MultipleOwners(chord)
        local first,n=nil,0
        for index,map in ipairs(AllMaps()) do
            for key,id in pairs(map) do
                if Mapper.NormalizeKeyBinding(key)==chord then
                    if first and id~=first then return true end
                    first=id
                    if index<=2 then n=n+1; if n>1 then return true end end
                end
            end
        end
        return false
    end

    function service:Validate(ref,key,mods)
        local ok,message,details=ValidateChoice(self,ref,key,mods)
        if not ok and not (details and (details.kind=='conflict' or details.kind=='multiple')) then return ok,message,details end
        if ok and details and details.unchanged then return ok,message,details end
        local chord=Chord(key,mods)
        local pair=pairsByKey[chord]
        local replacingPreset=ok and ref.kind=='preset' and pair and pair.preset and pair.preset~=ref.id
        if ok and not replacingPreset and not MultipleOwners(chord) then return ok,message,details end
        local token,layers,multiple=ConflictReceipt(ref,chord)
        if not token then return false,T('hotbuild.keyboard_bindings.damaged') end
        if table.getn(layers)>8 then return false,T('hotbuild.keyboard_bindings.s028') end
        if not ok or multiple or replacingPreset then
            if replacingPreset then message=T('hotbuild.keyboard.preset.replace') end
            local stale=details and details.stale
            -- Do not infer a new direct pair from a contested map. Preserve
            -- an already mapped pair's unrelated slots; replace stale pairs.
            if multiple and not PairIsMapped(chord,MappedActions(chord)) then stale=true end
            return false,multiple and T('hotbuild.identity.conflict') or message,
                {kind='conflict',id=token,stale=stale,previous=table.concat(layers,'; '),layers=layers}
        end
        return ok,message,details
    end

    local function Snapshot(includeForeign,perf,withCategories)
        local snapshotStart=perf and perf:Now()
        local result,seen,labels={},{},{}
        if perf then perf.totals.own_ids=0; perf.totals.labels=0 end
        local maps=AllMaps()
        -- Only the keyboard page needs FAF categories. Resolve them once
        -- for the page snapshot, never on hover or modifier changes.
        local definitions=withCategories and type(rawget(Mapper,'GetKeyActions'))=='function' and Mapper.GetKeyActions() or {}
        local ownStart=perf and perf:Now()
        local ids=OwnIds()
        if perf then perf:Add('own_ids',ownStart) end
        for _,map in ipairs(maps) do
            for key,id in pairs(map) do
                local ref=ids[id]
                if ref then
                    local normalized=Mapper.NormalizeKeyBinding(key)
                    local parsed=Mapper.NormalizeKey(normalized)
                    local token=normalized..'|'..id
                    if not seen[token] then
                        seen[token]=true
                        local label=labels[id]
                        if not label then
                            local labelStart=perf and perf:Now(); label=Label(ref,true)
                            if perf then perf:Add('labels',labelStart) end
                            labels[id]=label
                        end
                        local context=ref.kind=='action' and (ContextActions.Get(ref.id).contexts or {}) or nil
                        local linkedLabel,linkedRef,presetLabel
                        if ref.kind=='pair' then
                            local pair=pairsByKey[ref.id]
                            if pair.preset then
                                ref={kind='preset',id=pair.preset}
                                presetLabel=Label(ref)
                                if pair.composite then linkedRef={kind='composite',id=pair.composite}; linkedLabel=Label(linkedRef) end
                                if pair.action then linkedRef={kind='action',id=pair.action}; linkedLabel=Label(linkedRef,true) end
                            elseif pair.action then ref={kind='action',id=pair.action}
                            else ref={kind='composite',id=pair.composite} end
                        elseif ref.kind=='preset' then
                            presetLabel=label
                            local preset=pairError and runtime.model:Get(ref.id)
                            local linkedId=preset and preset.grid and preset.grid.context
                            local linked=linkedId and runtime.contextModel:Get(linkedId)
                            if linkedId then
                                linkedRef={kind='composite',id=linkedId}
                                linkedLabel=linked and linked.name or (T('hotbuild.keyboard_bindings.s030')..linkedId)
                            end
                            if linked then label=label..' · '..linked.name end
                        end
                        local pair=pairsByKey[normalized]
                        local second=pair and pair.doubleSecond and ContextActions.Get(pair.doubleSecond)
                        local doubleLabel=second and (second.label..(second.obsolete and T('hotbuild.keyboard_bindings.s002') or ''))
                        table.insert(result,{key=parsed.key,modifiers={ctrl=parsed.Ctrl==true,alt=parsed.Alt==true,shift=parsed.Shift==true},ref=ref,label=label,context=context,foreign=false,legacy=ref.legacy==true,tooltip=label,linkedRef=linkedRef,linkedLabel=linkedLabel,presetLabel=presetLabel,doubleLabel=doubleLabel})
                    end
                elseif includeForeign then
                    local normalized=Mapper.NormalizeKeyBinding(key)
                    local parsed=Mapper.NormalizeKey(normalized)
                    local token=normalized..'|'..tostring(id)
                    if not seen[token] then
                        seen[token]=true
                        local actionName=type(Mapper.GetActionName)=='function' and Mapper.GetActionName(id) or nil
                        local definition=definitions[id]
                        local category=type(definition)=='table' and definition.category or nil
                        table.insert(result,{key=parsed.key,modifiers={ctrl=parsed.Ctrl==true,alt=parsed.Alt==true,shift=parsed.Shift==true},
                            ref={kind='foreign',id=id,category=category},label=actionName or tostring(id),
                            foreign=true,tooltip=actionName or tostring(id)})
                    end
                end
            end
        end
        if perf then
            perf:Add('snapshot_total',snapshotStart)
            perf:Emit('snapshot_total'); perf:Emit('own_ids'); perf:Emit('labels')
        end
        return result
    end
    function service:GetAssignments(perf,withCategories) return Snapshot(true,perf,withCategories) end
    -- One key-map snapshot for the whole preset overview, including paired keys.
    function service:PresetKeys()
        local result,seen={},{}
        for _,assignment in ipairs(Snapshot(false)) do
            local ref=assignment.ref
            if ref and ref.kind=='preset' then
                local chord=Chord(assignment.key,assignment.modifiers)
                if not result[ref.id] then result[ref.id]={}; seen[ref.id]={} end
                if not seen[ref.id][chord] then
                    table.insert(result[ref.id],chord)
                    seen[ref.id][chord]=true
                end
            end
        end
        for _,keys in pairs(result) do table.sort(keys) end
        return result
    end
    function service:KeysFor(ref)
        local result,seen={},{}
        for _,assignment in ipairs(Snapshot(false)) do
            local assigned=assignment.ref
            local matches=assigned and assigned.kind==ref.kind and assigned.id==ref.id
            if ref.kind=='composite' and assignment.linkedRef then matches=assignment.linkedRef.id==ref.id end
            if matches then
                local chord=Chord(assignment.key,assignment.modifiers)
                if not seen[chord] then seen[chord]=true; table.insert(result,chord) end
            end
        end
        table.sort(result)
        return result
    end
    function service:HasAssignment(ref)
        return table.getn(self:KeysFor(ref))>0
    end
    function service:HasDirectAssignment(ref)
        if type(ref)~='table' or ref.kind~='composite' or type(ref.id)~='string' then return false end
        for _,pair in pairs(pairsByKey) do if pair.composite==ref.id then return true end end
        local ids=OwnIds()
        for _,map in ipairs({GetMap('UserKeyMap'),GetMap('UserDebugKeyMap')}) do
            for _,id in pairs(map) do
                local assigned=ids[id]
                if assigned and assigned.kind=='composite' and assigned.id==ref.id then return true end
            end
        end
        return false
    end
    -- Accepted pairs and raw/dormant references remain ID owners even while inactive.
    function service:ReservedSetIds(kind)
        if kind~='preset' and kind~='composite' then return nil,T('hotbuild.identity.unreadable') end
        local saved=Prefs.GetFromCurrentProfile(profileName)
        if saved~=nil then
            if type(saved)~='table' or (saved.version~=1 and saved.version~=2) or type(saved.assignments)~='table' then
                return nil,T('hotbuild.identity.unreadable')
            end
            for field in pairs(saved) do
                if field~='version' and field~='assignments' then return nil,T('hotbuild.identity.unreadable') end
            end
        end
        local ids={}
        local function Collect(assignments)
            for _, value in pairs(assignments or {}) do
                local id=type(value)=='table' and rawget(value,kind)
                if type(id)=='string' then ids[id]=true end
            end
        end
        Collect(pairsByKey)
        Collect(saved and saved.assignments)
        local prefixes=kind=='preset' and {'ClaretHotbuild_'} or {compositePrefix,'ClaretHotbuildAbsolute_'}
        local function Reserve(value)
            if type(value)~='string' then return end
            for _, prefix in ipairs(prefixes) do
                if string.sub(value,1,string.len(prefix))==prefix then
                    local decoded=Dec(string.sub(value,string.len(prefix)+1))
                    if decoded and decoded~='' and prefix..Enc(decoded)==value then ids[decoded]=true end
                end
            end
        end
        for _, map in ipairs(AllMaps()) do
            if type(map)~='table' then return nil,T('hotbuild.identity.unreadable') end
            for _, value in pairs(map) do Reserve(value) end
        end
        local actions=GetMap('UserKeyActions')
        if type(actions)~='table' then return nil,T('hotbuild.identity.unreadable') end
        for id in pairs(actions) do Reserve(id) end
        return ids
    end

    function service:GetChoices()
        local choices={presets={},composites={},actions={}}
        local hasEvo=ContextActions.HasPriorityHook and ContextActions.HasPriorityHook('SetWeaponPrioritiesHotkey')
        for _,b in ipairs(runtime.model:List()) do table.insert(choices.presets,{ref={kind='preset',id=b.id},label=b.name}) end
        for _,b in ipairs(runtime.contextModel:List()) do table.insert(choices.composites,{ref={kind='composite',id=b.id},label=b.name,absolute=b.absolute==true}) end
        for _,a in ipairs(ContextActions.List()) do
            if not a.legacy and not a.hidden and a.id~='sacu_tech' and (not a.priorityName or hasEvo) then
                local label = a.id == 'smart_missile' and T('hotbuild.keyboard_bindings.s031')
                    or (a.labelFormatter and a.label) or T(a.labelKey or a.label or a.id)
                table.insert(choices.actions,{ref={kind='action',id=a.id},label=label,
                    searchLabel=SearchText(a.labelKey or a.label or a.id),context=a.contexts})
            end
        end
        return choices
    end
    -- Single-key edits, set deletion and transfer share the rollback boundary.
    local function CommitMaps(proposed,changes,cleanupIds,transfer)
        if runtime.backupRestored then return false,T('hotbuild.backup.blocked') end
        if not next(changes) and not next(cleanupIds) then return true end
        local additions=transfer and transfer.additions
        local composites=transfer and transfer.composites
        if not SavedIsCurrent() then return false,T('hotbuild.keyboard_bindings.s037') end
        for chord in pairs(changes) do
            if quarantinedChords[chord] then return false,T('hotbuild.keyboard_bindings.damaged') end
        end
        local beforePairs=pairsByKey
        local beforeManaged=CopyMap(managed)
        local beforePresets=additions and Prefs.GetFromCurrentProfile('ClaretHotbuild')
        local beforeContexts=composites and Prefs.GetFromCurrentProfile('ClaretHotbuildContexts')
        local added,addedContexts={},{}
        local beforeProfile=Prefs.GetFromCurrentProfile(profileName)
        local beforeUser=Prefs.GetFromCurrentProfile('UserKeyMap')
        local beforeDebug=Prefs.GetFromCurrentProfile('UserDebugKeyMap')
        local beforeActions=CopyMap(Prefs.GetFromCurrentProfile('UserKeyActions'))
        local beforeDescriptions=CopyMap(descriptions)
        local maps={CopyMap(beforeUser or CurrentMap()),CopyMap(beforeDebug or DebugMap())}
        local expected=transfer and {}
        local function SameProfile()
            return not transfer or not transfer.source.profile or GetPreference('profile.current')==transfer.source.profile
        end
        local function Write(field,value)
            if expected then
                assert(SameProfile())
                local copy,known=import('/mods/ClaretHotbuild/modules/ProfileData.lua').PlainCopy(value)
                assert(known)
                expected[field]=copy
            end
            Prefs.SetToCurrentProfile(field,value)
        end
        if not beforeUser then
            -- GetCurrentKeyMap includes the default debug shortcuts. Keep
            -- them in their own layer on a player's first saved layout.
            for key,id in pairs(maps[2]) do
                if maps[1][key]==id then maps[1][key]=nil end
            end
        end
        local good,err=pcall(function()
            local touched=KeyboardMaps.Edit(maps,changes,cleanupIds,Mapper.NormalizeKeyBinding)
            if expected then
                expected.UserKeyMap=CopyMap(maps[1])
                expected.UserDebugKeyMap=CopyMap(maps[2])
                expected.UserKeyActions=CopyMap(transfer.source.actions)
                for chord,edit in pairs(changes) do
                    expected.UserKeyActions[edit.id]={category='Claret Hotbuild',
                        action=RegistrationScript(edit.id,{kind='pair',id=chord})}
                end
            end
            if additions and next(additions) then
                for _,binding in ipairs(additions) do
                    assert(not runtime.model:Get(binding.id))
                    assert(runtime.model:Put(binding))
                    table.insert(added,binding.id)
                end
                Write('ClaretHotbuild',runtime.model:Export())
            end
            if composites and next(composites) then
                for _,binding in ipairs(composites) do
                    assert(not runtime.contextModel:Get(binding.id))
                    assert(runtime.contextModel:Put(binding))
                    table.insert(addedContexts,binding.id)
                end
                Write('ClaretHotbuildContexts',runtime.contextModel:Export())
            end
            pairsByKey=proposed
            Write(profileName,Profile(proposed))
            for chord,edit in pairs(changes) do
                if edit.ref then Register(edit.id,edit.ref) end
                if not proposed[chord] then cleanupIds[PairId(chord)]=true end
            end
            if next(cleanupIds) then
                local actions=CopyMap(Prefs.GetFromCurrentProfile('UserKeyActions')) or {}
                for _,map in ipairs(maps) do
                    for _,id in pairs(map) do cleanupIds[id]=nil end
                end
                for id in pairs(cleanupIds) do
                    actions[id]=nil
                    descriptions[id]=nil
                end
                Prefs.SetToCurrentProfile('UserKeyActions',actions)
            end
            assert(SameProfile())
            if touched then KeyboardMaps.Save(Prefs,Mapper,maps) end
            -- Refresh registers the new batch's pair definitions. Save only
            -- after they resolve in the engine, alongside the preset data.
            local refreshed,refreshError=service:Refresh(changes); if refreshed==false then error(refreshError or 'refresh failed') end
            local function CheckTransfer()
                if not transfer then return end
                assert(SameProfile())
                local same=import('/mods/ClaretHotbuild/modules/ProfileData.lua').Same
                for field,value in pairs(expected) do
                    if field~='UserKeyActions' then assert(same(Prefs.GetFromCurrentProfile(field),value)) end
                end
                local actions=Prefs.GetFromCurrentProfile('UserKeyActions')
                local current=CurrentMap()
                for chord,edit in pairs(changes) do
                    assert(current[chord]==edit.id and same(actions[edit.id],expected.UserKeyActions[edit.id]))
                end
            end
            CheckTransfer()
            SavePreferences()
            CheckTransfer()
        end)
        if not good then
            pairsByKey=beforePairs
            managed=beforeManaged
            for _,id in ipairs(added) do runtime.model:Delete(id) end
            for _,id in ipairs(addedContexts) do runtime.contextModel:Delete(id) end
            local restored=true
            local function RestoreField(key,value)
                if expected then
                    if not expected[key] then return end
                    assert(SameProfile())
                    local module=import('/mods/ClaretHotbuild/modules/BindingTransfer.lua')
                    local current=Prefs.GetFromCurrentProfile(key)
                    local replacement,complete=module.RestoreValue(key,value,expected[key],current)
                    if not complete then restored=false end
                    if replacement==current then return end
                    value=replacement
                end
                Prefs.SetToCurrentProfile(key,value)
                if expected then
                    local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
                    assert(plain.Same(Prefs.GetFromCurrentProfile(key),value))
                end
            end
            local function Restore(key,value)
                if not pcall(RestoreField,key,value) then restored=false end
            end
            if next(added) then Restore('ClaretHotbuild',beforePresets) end
            if next(addedContexts) then Restore('ClaretHotbuildContexts',beforeContexts) end
            Restore(profileName,beforeProfile)
            Restore('UserKeyMap',beforeUser)
            Restore('UserDebugKeyMap',beforeDebug)
            Restore('UserKeyActions',beforeActions)
            for id in pairs(descriptions) do descriptions[id]=nil end
            for id,value in pairs(beforeDescriptions or {}) do descriptions[id]=value end
            if not SameProfile() then return false,T('hotbuild.faf.restore_error') end
            local refreshed,result=pcall(service.Refresh,service)
            local saved=pcall(SavePreferences)
            if not restored or not refreshed or result==false or not saved then
                return false,T('hotbuild.faf.restore_error')
            end
            return false,T('hotbuild.keyboard_bindings.s032')..tostring(err)
        end
        CaptureSaved()
        return true
    end
    local function TransferPlan(choices)
        if pairError then return nil,pairError end
        if not runtime.model:CanWrite() or not runtime.contextModel:CanSave()
            or next(runtime.model:GetQuarantine()) or next(runtime.contextModel:GetQuarantine()) or next(pairWarnings) then
            return nil,T('hotbuild.transfer.damaged')
        end
        if not SavedIsCurrent() then return nil,T('hotbuild.transfer.changed') end
        local env=ReceiptContext()
        env.pairs=CopyPairs(pairsByKey)
        env.receipt,env.pairId,env.label,env.text=ConflictReceipt,PairId,Label,T
        env.normalize,env.actionName=Mapper.NormalizeKeyBinding,Mapper.GetActionName
        env.choices=choices
        env.pairScript=function(chord) return RegistrationScript(PairId(chord),{kind='pair',id=chord}) end
        env.validSlot=function(pair)
            if pair.preset and not runtime.model:Get(pair.preset) then return false end
            if pair.composite and not runtime.contextModel:Get(pair.composite) then return false end
            if pair.action and not ContextActions.Get(pair.action) then return false end
            return not pair.doubleFirst or (ContextActions.Get(pair.doubleFirst) and ContextActions.Get(pair.doubleSecond))
        end
        local plan,reason=import('/mods/ClaretHotbuild/modules/BindingTransfer.lua').Plan(runtime,env)
        if not plan then return nil,T(reason) end
        return plan
    end
    function service:PreviewTransfer(decisions)
        local choices=CopyMap(decisions or {})
        local ok,plan,message=pcall(TransferPlan,choices)
        if not ok then
            WARN('[ClaretHotbuild] Transfer preview failed: '..tostring(plan))
            return nil,T('hotbuild.transfer.unavailable')
        end
        if not plan then return nil,message end
        local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
        local preview={rows=plain.PlainCopy(plan.rows),kept=plain.PlainCopy(plan.kept),dependencies=plan.dependencies,
            added=table.getn(plan.additions)+table.getn(plan.composites)}
        function preview:Apply()
            local ready,current=pcall(TransferPlan,choices)
            if not ready or not current or not plain.Same(current,plan) then
                return false,T('hotbuild.transfer.changed')
            end
            if not next(current.changes) then return false,T('hotbuild.transfer.current') end
            local saved,err=CommitMaps(current.proposed,current.changes,{},current)
            if not saved then return false,err end
            service.firstInstalled=current.first
            if current.dependencies>0 then
                return true,T('hotbuild.transfer.doneMods',table.getn(current.rows),current.dependencies)
            end
            return true,T('hotbuild.transfer.done',table.getn(current.rows),table.getn(current.kept))
        end
        return preview
    end
    function service:CanDeleteSlot(kind,id)
        if pairError then return false,pairError end
        if not SavedIsCurrent() then return false,T('hotbuild.keyboard_bindings.s037') end
        if type(id)~='string' or id=='' then return false,T('hotbuild.keyboard_bindings.s034') end
        local reserved,why=self:ReservedSetIds(kind)
        if not reserved then return false,why end
        local saved=Prefs.GetFromCurrentProfile(profileName)
        local raw=type(saved)=='table' and saved.assignments or {}
        for chord,pair in pairs(raw or {}) do
            if type(pair)=='table' and rawget(pair,kind)==id
                and (quarantinedChords[chord] or not pairsByKey[chord] or pairsByKey[chord][kind]~=id) then
                return false,T('hotbuild.identity.unreadable')
            end
        end
        return true
    end

    -- Exact affected chords, including dormant saved pairs and both native
    -- map layers. A new owner must never be silently included in an old prompt.
    function service:DeleteReceipt(kind,id)
        local ok,why=self:CanDeleteSlot(kind,id)
        if not ok then return nil,why end
        local context=ReceiptContext()
        local chords,definitions,keys={}, {}, {}
        local ref={kind=kind,id=id}
        local wrappers={[ActionId(ref)]=ref}
        if kind=='composite' then
            local legacy={kind=kind,id=id,legacy=true}; wrappers[ActionId(legacy)]=legacy
        end
        for chord,pair in pairs(pairsByKey) do
            if pair[kind]==id then chords[chord]=true; wrappers[PairId(chord)]={kind='pair',id=chord} end
        end
        for action,owner in pairs(wrappers) do
            local definition=context.actions[action]
            -- The namespace alone is not proof of ownership. Never remove
            -- another command registered under an old Claret wrapper ID.
            if definition~=nil and (type(definition)~='table' or definition.category~='Claret Hotbuild'
                or definition.action~=RegistrationScript(action,owner)) then return nil,T('hotbuild.identity.unreadable') end
            definitions[action]=definition
        end
        for index,map in ipairs(context.maps) do
            for key,action in pairs(map) do
                local owner=wrappers[action]
                if owner then
                    local chord=Mapper.NormalizeKeyBinding(key)
                    if not chord or (owner.kind=='pair' and chord~=owner.id) then return nil,T('hotbuild.identity.unreadable') end
                    local effective=context.bindings[key]
                    if index==3 and effective~=nil and (type(effective)~='table'
                        or effective.action~=RegistrationScript(action,owner)) then return nil,T('hotbuild.identity.unreadable') end
                    chords[chord]=true
                end
            end
        end
        local receipts={}
        for chord in pairs(chords) do
            local token=ConflictReceipt({kind=kind,id=id},chord,context)
            if not token then return nil,T('hotbuild.identity.unreadable') end
            receipts[chord]=token
            table.insert(keys,chord)
        end
        table.sort(keys)
        local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
        local snapshot,known=plain.PlainCopy({keys=keys,chords=receipts,definitions=definitions})
        if not known then return nil,T('hotbuild.identity.unreadable') end
        return snapshot
    end

    local function DeleteSlot(kind,id,expected)
        if expected then
            local current,why=service:DeleteReceipt(kind,id)
            if not current then return false,why end
            local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
            if not plain.Same(current,expected) then return false,T('hotbuild.keyboard_bindings.s037') end
        else
            local ok,why=service:CanDeleteSlot(kind,id)
            if not ok then return false,why end
        end
        local proposed=CopyPairs(pairsByKey)
        local changes,cleanupIds={},{}
        local definitions=GetMap('UserKeyActions')
        local wrappers={ActionId({kind=kind,id=id})}
        if kind=='composite' then table.insert(wrappers,ActionId({kind=kind,id=id,legacy=true})) end
        for _, wrapper in ipairs(wrappers) do
            if type(definitions[wrapper])=='table' and definitions[wrapper].category=='Claret Hotbuild' then cleanupIds[wrapper]=true end
        end
        for chord,pair in pairs(proposed) do
            if pair[kind]==id then
                pair[kind]=nil
                if not next(pair) then proposed[chord]=nil end
                changes[chord]={previous=PairId(chord)}
            end
        end
        local maps=SavedMaps()
        local ids=OwnIds(maps)
        for _,map in ipairs(maps) do
            for key,mappedId in pairs(map) do
                local assigned=ids[mappedId]
                if assigned and assigned.kind==kind and assigned.id==id then
                    local chord=Mapper.NormalizeKeyBinding(key)
                    if chord then
                        changes[chord]=changes[chord] or {}
                        cleanupIds[mappedId]=true
                    end
                end
            end
        end
        for chord,edit in pairs(changes) do
            if proposed[chord] then edit.id=PairId(chord) end
        end
        return CommitMaps(proposed,changes,cleanupIds)
    end
    function service:ClearCompositeAssignments(id,expected)
        return DeleteSlot('composite',id,expected)
    end
    function service:ClearPresetAssignments(id,expected)
        return DeleteSlot('preset',id,expected)
    end
    -- Clear every assignment for exactly this chord in one profile transaction.
    function service:ClearChord(key,mods)
        if pairError then return false,pairError end
        local chord=Chord(key,mods)
        local ids=OwnIds()
        local cleanup,found={},false
        for _,map in ipairs(AllMaps()) do
            for mappedKey,id in pairs(map) do
                if Mapper.NormalizeKeyBinding(mappedKey)==chord then
                    if ids[id] then cleanup[id]=true end
                    found=true
                end
            end
        end
        if pairsByKey[chord] then found=true end
        if not found then return false,T('hotbuild.keyboard_bindings.s035') end
        local proposed=CopyPairs(pairsByKey)
        proposed[chord]=nil
        return CommitMaps(proposed,{[chord]={replace=true}},cleanup)
    end
    local function PrepareSet(ref,key,mods,confirmedConflict,proposed,changes)
        local ok,msg,details=service:Validate(ref,key,mods)
        if confirmedConflict and ok then return false,T('hotbuild.keyboard_bindings.s037') end
        if not ok and (not details or details.kind~='conflict' or details.id~=confirmedConflict) then return false,msg end
        local chord=Chord(key,mods)
        if ref.kind=='native' then
            if details and details.unchanged then return true end
            local valid,technical=service:IsFafAction(ref.id)
            if not valid then return false,T('hotbuild.keyboard_bindings.s015') end
            proposed[chord]=nil
            changes[chord]={replace=true,id=ref.id,debug=technical,native=true}
            return true
        end
        local replaceStale=details and details.stale
        if replaceStale then
            proposed[chord]=nil
        end
        local id,mappedRef
        if ref.kind=='preset' or ref.kind=='composite' or (ref.kind=='action' and proposed[chord]~=nil) then
            local pair=proposed[chord] or {}
            if ref.kind=='preset' then pair.preset=ref.id elseif ref.kind=='composite' then pair.composite=ref.id end
            if not replaceStale and (ref.kind=='preset' or ref.kind=='composite') then
                local mapped=CurrentMap()
                for mappedKey,mappedId in pairs(mapped) do
                    if Mapper.NormalizeKeyBinding(mappedKey)==chord then
                        local existing=OwnIds()[mappedId]
                        if existing and (existing.kind=='action' or existing.kind=='composite') then
                            if ref.kind=='preset' and existing.kind=='action' then pair.action=existing.id end
                            if ref.kind=='preset' and existing.kind=='composite' then pair.composite=existing.id end
                            if ref.kind=='composite' then pair.action=nil; pair.doubleFirst=nil; pair.doubleSecond=nil end
                        end
                    end
                end
            end
            if ref.kind=='composite' then pair.action=nil; pair.doubleFirst=nil; pair.doubleSecond=nil end
            if ref.kind=='action' then
                pair.action=ref.id
                pair.composite=nil
                if pair.doubleFirst and pair.doubleFirst~=ref.id then pair.doubleFirst=nil; pair.doubleSecond=nil end
            end
            proposed[chord]=pair
            id=PairId(chord); mappedRef={kind='pair',id=chord}
        elseif ref.kind=='action' then
            proposed[chord]=nil
            id=ActionId(ref); mappedRef=ref
        else
            proposed[chord]=nil
            id=ActionId(ref); mappedRef=ref
        end
        changes[chord]={replace=true,id=id,ref=mappedRef}
        return true
    end

    function service:Set(ref,key,mods,confirmedConflict)
        if not SavedIsCurrent() then return false,T('hotbuild.keyboard_bindings.s037') end
        local proposed,changes=CopyPairs(pairsByKey),{}
        local ok,message=PrepareSet(ref,key,mods,confirmedConflict,proposed,changes)
        if not ok then return false,message end
        return CommitMaps(proposed,changes,{})
    end

    function service:SetWithShift(ref,key,mods,baseReceipt,shiftReceipt)
        if not SavedIsCurrent() then return false,T('hotbuild.keyboard_bindings.s037') end
        if type(ref)~='table' or ref.kind=='native' or (mods and mods.shift) then return false,T('hotbuild.keyboard_bindings.s017') end
        local shifted=CopyMap(mods) or {}; shifted.shift=true
        local proposed,changes=CopyPairs(pairsByKey),{}
        local ok,message=PrepareSet(ref,key,mods,baseReceipt,proposed,changes)
        if not ok then return false,message end
        ok,message=PrepareSet(ref,key,shifted,shiftReceipt,proposed,changes)
        if not ok then return false,message end
        -- Compose both verified edits before touching either profile layer.
        return CommitMaps(proposed,changes,{})
    end

    function service:Clear(ref,key,mods)
        if pairError then return false,pairError end
        if type(ref)~='table' or type(ref.id)~='string' then return false,T('hotbuild.keyboard_bindings.s036') end
        local chord=Chord(key,mods)
        local proposed=CopyPairs(pairsByKey)
        local pair=proposed[chord]
        if ref.kind=='native' then
            local _,byChord=KeyboardMaps.Index(AllMaps(),Mapper.NormalizeKeyBinding)
            if pair or not self:IsFafAction(ref.id) or not (byChord[chord] and byChord[chord][ref.id]) then
                return false,T('hotbuild.keyboard_bindings.s037')
            end
            return CommitMaps(proposed,{[chord]={previous=ref.id}},{})
        end
        local mapped=MappedActions(chord)
        if pair then
            if ref.kind=='action' and pair.doubleFirst==ref.id and not pair.action then
                proposed[chord]=nil
                local oldId=ActionId(ref)
                if not mapped[oldId] then return false,T('hotbuild.keyboard_bindings.s037') end
                return CommitMaps(proposed,{[chord]={previous=oldId}},{})
            end
            if not mapped[PairId(chord)] then return false,T('hotbuild.keyboard_bindings.s037') end
            if ref.kind=='preset' and pair.preset==ref.id then pair.preset=nil
            elseif ref.kind=='composite' and pair.composite==ref.id then pair.composite=nil
            elseif ref.kind=='action' and pair.action==ref.id then pair.action=nil; pair.doubleFirst=nil; pair.doubleSecond=nil
            else return false,T('hotbuild.keyboard_bindings.s038') end
            if not pair.preset and not pair.composite and not pair.action and not pair.doubleFirst then proposed[chord]=nil end
            local id=proposed[chord] and PairId(chord) or nil
            return CommitMaps(proposed,{[chord]={previous=PairId(chord),id=id}},{})
        end
        local id=ref.legacy and ActionId(ref) or (ref.kind=='composite' and KeyboardCompositeId(ref) or ActionId(ref))
        if not mapped[id] then return false,T('hotbuild.keyboard_bindings.s039') end
        return CommitMaps(proposed,{[chord]={previous=id}},{})
    end
    local function MappedDefinition(ref,definition,chord)
        local method=ref.kind=='preset' and 'ExecuteMappedPreset'
            or (ref.kind=='action' and 'ExecuteKeyboardAction'
            or (ref.legacy and 'ExecuteMappedAbsolute' or 'ExecuteMappedComposite'))
        local copy=CopyMap(definition)
        copy.action=string.format('UI_Lua import("/mods/ClaretHotbuild/modules/Runtime.lua").%s(%q,%q)',
            method,ref.id,chord)
        return copy
    end

    -- A late FAF map load uses shared, chordless UserKeyActions. Only decorate
    -- the exact direct owner of a double; pair wrappers already carry a key.
    function service:WithDoubleChords(mappings)
        if pairError or type(mappings)~='table' or not SavedIsCurrent() then return mappings end
        local context,result
        for chord,pair in pairs(pairsByKey) do
            if pair.doubleFirst and not (pair.preset or pair.composite or pair.action) then
                context=context or BindingContext(mappings)
                local ref={kind='action',id=pair.doubleFirst}
                local key=DoubleBindingKey(context,chord,ref)
                if key and mappings[key].category=='Claret Hotbuild' then
                    result=result or CopyMap(mappings)
                    result[key]=MappedDefinition(ref,mappings[key],chord)
                end
            end
        end
        return result or mappings
    end

    function service:Refresh(changes)
        if runtime.backupRestored then return false,T('hotbuild.backup.blocked') end
        local maps=SavedMaps()
        local ids=OwnIds(maps)
        local assigned,byChord=KeyboardMaps.Index(maps,Mapper.NormalizeKeyBinding)
        for id,ref in pairs(ids) do
            -- An old unresolved composite can remain visible, but do not
            -- rewrite its saved action definition while there is no owner.
            if assigned[id] and (ref.kind~='composite' or runtime.contextModel:Get(ref.id)) then Register(id,ref) end
        end
        local mappings=Mapper.GetKeyMappings(true)
        local current=CurrentMap()
        for key,edit in pairs(changes or {}) do
            if edit.native and (current[key]~=edit.id or not mappings[key]) then
                return false,T('hotbuild.keyboard_bindings.s015')
            end
        end
        -- Preserve saved action IDs while passing the actual physical chord to
        -- the runtime. Multiple keys may refer to the same legacy action ID.
        for key,id in pairs(current) do
            local ref=ids[id]
            local definition=mappings[key]
            if ref and ref.kind~='pair' and type(definition)=='table'
                and (ref.kind~='composite' or runtime.contextModel:Get(ref.id)) then
                mappings[key]=MappedDefinition(ref,definition,Mapper.NormalizeKeyBinding(key))
            end
        end
        local options=ReUI.Options and ReUI.Options.Mods and ReUI.Options.Mods['ClaretCore']
        local probe=options and options.probeEnabled
        for key,id in pairs(current) do
            if ids[id] and not mappings[key] then
                if probe and probe:Get() then LOG('[Claret][keys] key='..key..' action='..id..' defined=false') end
                return false, 'No action definition for '..tostring(key)..': '..tostring(id)
            end
        end
        if probe and probe:Get() then LOG('[Claret][keymap] op=clear by=KeyboardBindings:Refresh') end
        IN_ClearKeyMap()
        if probe and probe:Get() then LOG('[Claret][keymap] op=add by=KeyboardBindings:Refresh') end
        IN_AddKeyMapTable(mappings)
        if SessionIsActive() then
            if probe and probe:Get() then LOG('[Claret][keymap] op=add by=FAF.hotbuild:addModifiers') end
            import('/lua/keymap/hotbuild.lua').addModifiers()
            local overrides=FactoryShiftOverrides(byChord,ids)
            if next(overrides) then
                if probe and probe:Get() then
                    for key in pairs(overrides) do LOG('[Claret][keymap] factory_shift_intercept key='..key) end
                end
                IN_AddKeyMapTable(overrides)
            end
            import('/lua/keymap/hotkeylabels.lua').init()
        end
        if probe and probe:Get() then
            for key,id in pairs(current) do
                if ids[id] then LOG('[Claret][keys] key='..key..' action='..id..' defined='..tostring(mappings[key]~=nil)) end
            end
        end
    end
    function service:Start() self:Refresh() end
    function service:Stop() end
    Migrate()
    CaptureSaved()
    if pairError then WARN('[ClaretHotbuild] '..pairError) end
    -- Runtime.Create applies the full map after registering the model actions.
    return service
end
