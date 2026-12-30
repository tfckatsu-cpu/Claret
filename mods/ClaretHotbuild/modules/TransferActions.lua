-- Match complete known commands as data. Never load, execute or splice a
-- profile string into a Claret action. The mapper resolves stock overrides.
local misc='UI_Lua import("/lua/keymap/misckeyactions.lua").'
local orders='UI_Lua import("/lua/ui/game/orders.lua").'
local reui='UI_Lua ReUI.Actions.ProcessAction("'
local function ReuiCommand(name) return reui..name..'")' end

local direct={
    [orders..'Stop()']='stop',
    [orders..'SoftStop()']='soft_stop',
    [orders..'EnterOverchargeMode()']='overcharge',
    [misc..'ToggleRepeatBuild()']='repeat_queue',
    [misc..'toggleAllScript()']='toggle_all',
    ['UI_Lua import("/lua/ui/game/construction.lua").ToggleUnitPauseAll()']='pause_unit_all',
    ['UI_Lua import("/lua/ui/game/construction.lua").ToggleUnitUnpauseAll()']='unpause_unit_all',
    ['UI_SelectByCategory INTELLIGENCE STRUCTURE RADAR, INTELLIGENCE STRUCTURE OMNI']='select_radars',
    [misc..'SelectCommander(true)']='select_acu',
    [misc..'SelectCommander(false)']='select_acu_only',
    [misc..'AddNearestIdleEngineersSeq()']='select_idle_engineers_all',
    ['UI_Lua import("/lua/keymap/smartselection.lua").smartSelect("AIR HIGHALTAIR ANTIAIR -BOMBER -EXPERIMENTAL")']='select_fighters',
    [ReuiCommand('reui_construction_append_transport_cargo')]='append_transport_cargo',
    [ReuiCommand('Hard_stop')]='stop',
    [ReuiCommand('Select_all_free_factories')]='select_idle_factories',
}

-- The selection rows are editable in Multifunction. In particular these
-- commands depend on the *current* selection, not on when the key was pressed.
local contexts={
    [misc..'ReclaimSelectIDLENearestT1()']={
        {'empty','select_engineer'},{'builder','reclaim'},{'land','reclaim'},{'other','reclaim'}},
    [misc..'ACUSelectOC()']={{'empty','select_acu_only'},{'acu','overcharge'}},
    [misc..'ACUSelectOCGoto()']={{'empty','select_acu'},{'acu','overcharge'}},
    [misc..'OCOrRepeatBuild()']={{'factory','repeat_queue'},{'acu','overcharge'},{'sacu','overcharge'}},
    [misc..'SelectNearestIdleTransportOrTransport()']={
        {'empty','select_transport_nearest'},{'transport','transport_order'},{'other','transport_order'}},
    ['UI_Lua import("/lua/keymap/hotbuild.lua").buildAction("Upgrades"); UI_SelectByCategory +inview +idle +nearest MASSEXTRACTION STRUCTURE']={
        {'empty','upgrade_mex_select_next'}},
    [ReuiCommand('Repeat_queue_Append_unit_for_transportation')]={
        {'factory','repeat_queue'},{'transport','append_transport_cargo'}},
    [ReuiCommand('Transportation_Overcharge_Repeat_queue')]={
        {'transport','transport_order'},{'acu','overcharge'},{'sacu','overcharge'},{'factory','repeat_queue'}},
    [ReuiCommand('Launch_missile_attack_reclaim_attack_order')]={
        {'missiles','smart_missile'},{'engineer','attack_reclaim'},{'factory','attack_reclaim'},
        {'acu','attack'},{'sacu','attack'},{'units','attack'},{'transport','attack'},{'scout','attack'},{'other','attack'}},
    [ReuiCommand('Move_Select_nearest_transport')]={
        {'empty','select_transport_nearest'},{'builder','move'},{'units','move'},{'factory','move'},
        {'transport','move'},{'scout','move'},{'silo_nuclear','move'},{'other','move'}},
    [ReuiCommand('Transportation_Overcharge_Pause')]={
        {'transport','transport_order'},{'acu','overcharge'},{'sacu','overcharge'},
        {'factory','pause'},{'mex','pause'},{'other','pause'},{'engineer','pause_unit'},
        {'missiles','pause_unit'}},
}

-- A saved combined action can survive the removal of its ReUI registration.
-- Reconstruct only specific, known IDs. Never parse an arbitrary ID as Lua.
local airBuild={
    [ReuiCommand('Select_nearest_air_scout_build_sensors')]={'Sensors','select_scout','scout','select_all_scouts'},
    [ReuiCommand('Select_nearest_air_scout_build_sensors_Custom_')]={'Sensors','select_scout','scout','select_all_scouts',custom=true},
    [ReuiCommand('Select_nearest_fighter_build_shields')]={'Shields','select_nearest_fighter'},
    [ReuiCommand('Select_nearest_bomber_build_TMD')]={'TMD','select_nearest_bomber'},
}
local combinationNames={
    [ReuiCommand('Launch_missile_attack_reclaim_attack_order')]='hotbuild.transfer.launch',
    [ReuiCommand('Transportation_Overcharge_Repeat_queue')]='hotbuild.transfer.transportOC',
    [ReuiCommand('Select_nearest_air_scout_build_sensors')]='hotbuild.transfer.airScout',
    [ReuiCommand('Select_nearest_air_scout_build_sensors_Custom_')]='hotbuild.transfer.airScout',
    [ReuiCommand('Select_nearest_fighter_build_shields')]='hotbuild.transfer.fighter',
    [ReuiCommand('Select_nearest_bomber_build_TMD')]='hotbuild.transfer.bomber',
}
local function Camera(command)
    local prefix='UI_Lua import("/mods/additionalCameraStuff/modules/ACScamera.lua").'
    if not command or string.sub(command,1,string.len(prefix))~=prefix then return end
    local call=string.sub(command,string.len(prefix)+1)
    if call=='jumpToPrevPosition()' then return 'camera_previous' end
    local save=string.match(call,'^setCameraPosition%((%d)%)$')
    if save then return 'camera_save_'..save end
    local recall=string.match(call,'^restoreCameraPosition%((%d)%)$')
    if recall then return 'camera_recall_'..recall end
end

local function Normal(command)
    return (string.gsub(command,"'",'"'))
end

local lockIds={dbsc_toggle_lock='claret_selection_lock',dbsc_hover_lock='claret_selection_lock_hover'}
local dbsc='UI_Lua import("/mods/DelisBetterSelectionControl/modules/lock.lua").'
local lockCommands={[dbsc..'Toggle()']=lockIds.dbsc_toggle_lock,[dbsc..'HoverToggle()']=lockIds.dbsc_hover_lock}

local function IndexActions(actions)
    local index={}
    for _,action in ipairs(actions.List()) do
        if not action.obsolete and not action.hidden and not action.legacy then
            local command=action.select or (action.order and 'StartCommandMode order '..action.order)
            if command then
                command=Normal(command)
                if index[command]==nil then index[command]=action.id else index[command]=false end
            end
        end
    end
    for command,id in pairs(direct) do index[command]=id end
    return index
end

local function OverhaulIndex(saved)
    local index={}
    if type(saved)=='table' then
        for name,data in pairs(saved) do
            if type(name)=='string' and name~='' then
                for _,alias in ipairs({name,string.lower(name),(string.gsub(name,'[^A-Za-z0-9]+','_'))}) do
                    local prior=index[alias]
                    if not prior then index[alias]={name=name,data=data}
                    elseif prior.name~=name then prior.ambiguous=true end
                end
            end
        end
    end
    return index
end

function Resolver(runtime,saved)
    local actions=runtime.contextActions
    local index=IndexActions(actions)
    local overhaul=OverhaulIndex(saved)
    local presets=import('/mods/ClaretHotbuild/modules/TransferPresets.lua')
    local catalog
    local function Catalog()
        if not catalog then
            catalog=runtime:Catalog()
            if catalog.RefreshTemplates then catalog:RefreshTemplates() end
        end
        return catalog
    end
    local function Resolve(id,definition)
        local command=definition and definition.action
        if command~=nil and type(command)~='string' then return nil end
        command=command and Normal(command)
        local group=command and string.match(command,'^UI_Lua import%("/lua/keymap/hotbuild%.lua"%)%.buildAction%("([^"]+)"%)$')
        local reuiName=command and string.match(command,'^UI_Lua ReUI%.Hotbuild%.ProcessHotbuild%("([%w_]+)"%)$')
        if reuiName or (group and definition.category=='HotBuild Overhaul') or (not definition and overhaul[id]) then
            -- Disabled ReUI can remove its registrations but leave its
            -- map IDs. Only recover a unique saved group without a live owner.
            local item=overhaul[reuiName or group or id]
            if not item or item.ambiguous then return nil end
            local binding,missing=presets.Overhaul(item.name,item.data,Catalog())
            return {preset=binding,omitted=missing}
        end
        local camera=Camera(command)
        if camera then return {action=camera,note='hotbuild.transfer.camera'} end
        local air=airBuild[command]
        if air then
            local binding,_,missing=presets.Stock(air[1],Catalog())
            if not binding then return nil,missing end
            local rows={{context='empty',action=air[2]}}
            if air[3] then table.insert(rows,{context=air[3],action=air[4]}) end
            return {preset=binding,omitted=missing,composite={name='Claret · '..id,rows=rows},nameKey=combinationNames[command],
                optIn=air.custom,note=air.custom and 'hotbuild.transfer.customSensors' or 'hotbuild.transfer.stockGroup'}
        end
        if command==misc..'SelectAirScoutBuildIntel()' then
            local binding,_,missing=presets.Stock('Sensors',Catalog())
            if not binding then return nil,missing end
            return {preset=binding,omitted=missing,composite={name='Claret · '..id,
                rows={{context='empty',action='select_scout'}}}}
        end
        if group then
            local binding,action,missing=presets.Stock(group,Catalog())
            if not binding then return nil,missing end
            return {preset=binding,action=action,omitted=missing}
        end
        if command==ReuiCommand('Soft_stop_Hard_stop') then
            return {action='soft_stop',second='stop'}
        end
        if lockCommands[command] and runtime:SelectionLockAvailability() then
            return {action=lockCommands[command],optIn=true,note='hotbuild.transfer.lockRoster'}
        end
        local lockApi='UI_Lua import("/mods/UI-Party/modules/unitlock.lua").'
        if command==lockApi..'ToggleSelectedUnitsLock()' or command==lockApi..'SelectAllLockedUnits()' then
            if not runtime:SelectionLockAvailability() then return nil end
            local selectLocked=command==lockApi..'SelectAllLockedUnits()'
            return {action=selectLocked and 'claret_select_locked' or 'claret_selection_lock',
                optIn=true,note=selectLocked and 'hotbuild.transfer.lockRoster' or 'hotbuild.transfer.lock'}
        end
        if command==misc..'SetWeaponPrioritiesSpecific()' or command==misc..'SetWeaponPrioritiesSpecificCommon()' then
            local double=command==misc..'SetWeaponPrioritiesSpecific()'
            local installed=actions.HasPriorityHook('SetWeaponPrioritiesSpecificCommon')
            return {action='priority_common',second=double and 'priority_exact' or nil,
                note=not installed and 'hotbuild.transfer.priorityFallback' or 'hotbuild.transfer.stp',
                optIn=not installed}
        end
        if command==misc..'SetWeaponPrioritiesSpecificType()' then return {action='priority_exact'} end
        local preset=command and string.match(command,'^UI_Lua import%("/lua/keymap/misckeyactions%.lua"%)%.SetWeaponPrioritiesHotkey%("(%w+)"%)$')
        if preset=='Default' then return {action='faf_reset_priority',optIn=true} end
        if preset and actions.Get('priority_import_'..preset) then
            return {action='priority_import_'..preset,note='hotbuild.transfer.priorityPortable',
                optIn=not actions.HasPriorityHook('SetWeaponPrioritiesHotkey')}
        end
        if preset and actions.Get('priority_evo_'..preset) and actions.HasPriorityHook('SetWeaponPrioritiesHotkey') then
            return {action='priority_evo_'..preset,note='hotbuild.transfer.evo',optIn=true,dependency=true}
        end
        local spec=contexts[command]
        if spec then
            local rows={}
            for _,entry in ipairs(spec) do
                table.insert(rows,{context=entry[1],action=entry[2]})
            end
            local override=command==misc..'ACUSelectOC()' or command==misc..'ACUSelectOCGoto()'
            return {composite={name='Claret · '..id,rows=rows,selectionOverride=override or nil},nameKey=combinationNames[command]}
        end
        local action=index[command]
        if action and actions.Get(action) then
            return {action=action,note=action=='toggle_all' and 'hotbuild.transfer.beetle' or nil}
        end
    end
    return function(id,definition)
        if not definition and not overhaul[id] then
            local cmd=ReuiCommand(id)
            if contexts[cmd] or airBuild[cmd] or direct[cmd] or cmd==ReuiCommand('Soft_stop_Hard_stop') then
                local spec,missing=Resolve(id,{action=cmd})
                if spec then spec.optIn=true; spec.recovered=true end
                return spec,missing
            end
            if lockIds[id] and runtime:SelectionLockAvailability() then
                return {action=lockIds[id],optIn=true,note='hotbuild.transfer.lockRoster',recovered=true}
            end
        end
        return Resolve(id,definition)
    end
end
