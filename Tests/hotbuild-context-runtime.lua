-- Runtime integration for context bindings using the real model/action modules.
local testLocalization = dofile('Tests/localization-test-helper.lua')
table.getn = function(value) return #value end
table.getsize = function(value) local n=0; for _ in pairs(value) do n=n+1 end; return n end
local preferences = {
    ClaretHotbuild = {version=1,bindings={
        {id='legacy',name='Legacy',key='',entries={{kind='blueprint',id='ueb1101'}}},
        {id='acu',name='ACU priority',key='',entries={{kind='blueprint',id='ueb1101'}},
            grid={buildings={},units={},context='ctxAcu'}},
        {id='engineer',name='Engineer priority',key='',entries={{kind='blueprint',id='ueb1101'}},
            grid={buildings={},units={},context='ctxEngineer'}},
        {id='empty',name='Empty selection',key='',entries={},grid={buildings={},units={},context='ctxEmpty'}},
        {id='mixed',name='Mixed selection',key='',entries={{kind='blueprint',id='ueb1101'}},grid={buildings={},units={},context='ctxMixed'}},
        {id='hierarchy',name='Builder inheritance',key='',entries={{kind='blueprint',id='ueb1101'}},grid={buildings={},units={},context='ctxHierarchy'}},
        {id='mobile',name='Mobile factory priority',key='',entries={{kind='blueprint',id='ueb1101'}},grid={buildings={},units={},context='ctxMobile'}},
        {id='missing',name='Removed context',key='',entries={},grid={buildings={},units={},context='ctxRemoved'}},
    }},
    ClaretHotbuildContexts = {version=2,bindings={
        {id='ctxAcu',name='ACU action',rows={{context='acu',action='move'}}},
        {id='ctxEngineer',name='Engineer action',rows={{context='engineer',action='reclaim'}}},
        {id='ctxEmpty',name='Empty action',rows={{context='empty',action='select_acu'}}},
        {id='ctxMixed',name='Mixed action',rows={{context='acu',action='move'},
            {context='engineer',action='reclaim'},{context='other',action='stop'}}},
        {id='ctxHierarchy',name='Builder modes',rows={
            {context='builder',action='reclaim'},
            {context='acu',mode='own',action='move'},
            {context='sacu',mode='disabled'},
            {context='engineer',mode='inherit'},
        }},
        {id='ctxMobile',name='Mobile factory action',rows={{context='acu',action='move'}}},
        {id='ctxLegacyLoad',name='Historic load',rows={{context='land',action='load_transports'},{context='acu',action='move'}}},
    }},
}
local saveCount, failSave, failSaveOnCall = 0, false, nil
local selected, buildCalls, commandCalls, selectCalls = {}, {}, {}, {}
local cycleFactory
local testNow, simulateSelection, engineerCandidates, fallbackSelection = 0, nil, {}, nil
local modules, runtimeEnvironment = {}, nil
local descriptions = {}
local unit = {}
function unit:IsDead() return false end
function unit:IsInCategory(category) return self.categories[category] == true end
function unit:GetEntityId() return self.entityId or 123 end
function unit:GetPosition() return {self.entityId or 0,0,0} end
local function makeUnit(...)
    local categories, canBuild={},true
    for _, value in ipairs({...}) do
        if value=='CANNOT_BUILD' then canBuild=false else categories[value]=true end
    end
    return setmetatable({categories=categories,canBuild=canBuild}, {__index=unit})
end

local prefs = {
    GetFromCurrentProfile=function(key)
        if key=='UserKeyActions' then return preferences.UserKeyActions end
        if key=='UserKeyMap' then return preferences.UserKeyMap end
        if key=='UserDebugKeyMap' then return preferences.UserDebugKeyMap end
        return preferences[key]
    end,
    SetToCurrentProfile=function(key,value) preferences[key]=value end,
}
local commandMode = {'normal'}
local commandModule = {
    GetCommandMode=function() return commandMode end,

    StartCommandMode=function(kind, data) commandCalls[#commandCalls+1]={kind,data}; commandMode={kind,data} end,
}
function commandModule.EndCommandMode()
    if commandModule.onEnd then commandModule.onEnd(commandMode[2]) end
    commandMode={false,false}
end
local mapperCalls={}
local engineKeyMap, failEngineAdd = {}, false
local applyCalls, diagnosticLines = {}, {}
local probeEnabled = false
local keyCaptureActive = false
local missingDefinitionKey
local defaultKeyMap={['Ctrl-D']='DefaultAction'}
local generatedModifiers={}
local mapper
mapper={
 SetUserKeyAction=function(id,action) mapperCalls[#mapperCalls+1]={id,action}; preferences.UserKeyActions=preferences.UserKeyActions or {}; preferences.UserKeyActions[id]=action end,
 SetUserKeyMapping=function(key,_,id) preferences.UserKeyMap=preferences.UserKeyMap or {}; preferences.UserKeyMap[key]=id end,
 ClearUserKeyMapping=function(key) if preferences.UserKeyMap then preferences.UserKeyMap[key]=nil end end,
 GetCurrentKeyMap=function()
  local result={}; for key,id in pairs(defaultKeyMap) do result[key]=id end
  for key,id in pairs(preferences.UserKeyMap or {}) do result[key]=id end
  for key,id in pairs(preferences.UserDebugKeyMap or {}) do result[key]=id end
  return result
 end,
 GetUserDebugKeyMap=function() return preferences.UserDebugKeyMap or {} end,
 GetKeyCodeLookup=function() return {} end,
 NormalizeKeyBinding=function(key) return key end,
 NormalizeKey=function(key)
  local out={}; for part in string.gmatch(key,'[^%-]+') do out.key=part end
  out.Ctrl=string.find(key,'Ctrl%-',1)~=nil; out.Alt=string.find(key,'Alt%-',1)~=nil; out.Shift=string.find(key,'Shift%-',1)~=nil
  return out
 end,
 SaveUserKeyMap=function()
  applyCalls[#applyCalls+1]='save'
  -- FAF 3841 saves the merged view, including debug bindings, as the user map.
  preferences.UserKeyMap=mapper.GetCurrentKeyMap()
 end,
 GetKeyMappings=function()
  local result={}; local map=mapper.GetCurrentKeyMap()
  for key,id in pairs(map) do if key~=missingDefinitionKey then result[key]=(preferences.UserKeyActions or {})[id] or {action='native:'..id} end end
  return result
 end,
 GenerateHotbuildModifiers=function()
  local result={}; local map=mapper.GetCurrentKeyMap()
  for key,value in pairs(generatedModifiers) do if not map[key] then result[key]=value end end
  return result
 end,
 GetActionName=function(id) return tostring(id) end,
}
runtimeEnvironment=setmetatable({
    __blueprints={ueb1101={BlueprintId='ueb1101',General={UnitName='Power Generator'},Description='Generator',
        Categories={'UEF','STRUCTURE','TECH1','BUILTBYTIER1FACTORY'}},
        ueb0101={BlueprintId='ueb0101',General={UnitName='Land Factory'},Description='Factory',
            Categories={'UEF','STRUCTURE','FACTORY','LAND','TECH1','BUILTBYTIER1ENGINEER'}}},
    LOC=function(value) return value end,
    GetSelectedUnits=function()
        if commandModule.selectionRead then return commandModule.selectionRead() end
        return selected
    end,
    IsKeyDown=function(key) return key=='Control' and commandModule.controlDown end,
    SelectUnits=function(units)
        selected=units
        if #units==0 and commandModule.endOnDeselect then commandModule.EndCommandMode() end
    end,
    UISelectionByCategory=function(category, _, onScreen)
        if commandModule.selectFixture then
            return commandModule.selectFixture((onScreen and '+inview ' or '')..category)
        end
        if category=='ENGINEER TECH1' or category=='MOBILE ENGINEER TECH1' then selected=engineerCandidates end
    end,
    ConExecute=function(command)
        selectCalls[#selectCalls+1]=command
        if commandModule.selectFixture then
            local category=command:match('^UI_SelectByCategory (.+)$')
            assert(category, 'selection fixture only handles category selection commands')
            return commandModule.selectFixture(category)
        end
        if command=='UI_Lua import("/lua/keymap/misckeyactions.lua").CycleIdleFactories()' and cycleFactory then
            selected={cycleFactory}
        end
        if simulateSelection and (command=='UI_SelectByCategory +inview +nearest COMMAND'
            or command=='UI_SelectByCategory +nearest COMMAND'
            or command=='UI_SelectByCategory +nearest +goto COMMAND') then selected={simulateSelection} end
        if fallbackSelection and command=='UI_SelectByCategory AIR BOMBER' then selected={fallbackSelection} end
    end,
    GetSystemTimeSeconds=function() return testNow end,
    GetMouseWorldPos=function() return {0,0,0} end,
    ClearBuildTemplates=function() end,
    GetFocusArmy=function() return commandModule.focusArmy or 1 end,
    GetIsPaused=function(units)
        assert(#units==1 and units[1].canPause)
        return commandModule.pauseState
    end,
    SetPaused=function(units, state) commandModule.pauseTargets, commandModule.pauseState=units,state end,
    GetUnitCommandData=function(units)
        local category='EMPTY'
        if units and #units==1 and units[1].canBuild then category='BUILDABLE' end
        local orders={'RULEUCC_Move','RULEUCC_Reclaim'}
        if units and #units==1 and units[1]:IsInCategory('BOMBER') then
            orders[#orders+1]='RULEUCC_Attack'
        end
        if units and #units==1 and units[1].canPause then orders[#orders+1]='RULEUCC_Pause' end
        local seen={}
        if not commandModule.omitMixedTransportCaps or #units==1 then
            for _,selectedUnit in ipairs(units or {}) do
                for _,order in ipairs(selectedUnit.extraOrders or {}) do
                    if not seen[order] then orders[#orders+1]=order; seen[order]=true end
                end
            end
        end
        return orders, {}, category
    end,
    EntityCategoryGetUnitList=function(category) return category=='BUILDABLE' and {'ueb1101','ueb0101'} or {} end,
    IssueBlueprintCommand=function(...) buildCalls[#buildCalls+1]={...} end,
    GetFrame=function() return {} end,
    IsDestroyed=function() return true end,
    SavePreferences=function()
        if failSave or failSaveOnCall==saveCount+1 then failSave=false; failSaveOnCall=nil; error('simulated profile write failure') end
        saveCount=saveCount+1
    end,
    WARN=function() end,
    LOG=function(line) diagnosticLines[#diagnosticLines+1]=line end,
    ReUI={ClaretCore={Localization=testLocalization,IsKeyCaptureActive=function() return keyCaptureActive end},Options={Mods={ClaretCore={probeEnabled={Get=function() return probeEnabled end}}}}},
    SessionIsActive=function() return true end,
    IN_ClearKeyMap=function() applyCalls[#applyCalls+1]='clear'; for key in pairs(engineKeyMap) do engineKeyMap[key]=nil end end,
    IN_AddKeyMapTable=function(map)
        applyCalls[#applyCalls+1]='add'
        for key,value in pairs(map) do
            engineKeyMap[key]=engineKeyMap[key] or value
            if failEngineAdd and key=='C' then failEngineAdd=false; error('simulated partial engine map failure') end
        end
    end,
    IN_RemoveKeyMapTable=function(map) for key in pairs(map) do engineKeyMap[key]=nil end end,
    import=function(path)
        if path=='/lua/keymap/hotbuild.lua' then return {addModifiers=function() applyCalls[#applyCalls+1]='modifiers' end} end
        if path=='/lua/keymap/hotkeylabels.lua' then return {init=function() applyCalls[#applyCalls+1]='labels' end} end
        if path=='/lua/user/prefs.lua' then return prefs end
        if path=='/lua/keymap/keymapper.lua' then return mapper end
        if path=='/lua/keymap/keydescriptions.lua' then return {keyDescriptions=descriptions} end
        if path=='/lua/keymap/unitkeygroups.lua' then return {unitkeygroups={}} end
        if path=='/lua/keymap/smartselection.lua' then
            return {smartSelect=function(category)
                if commandModule.selectFixture then return commandModule.selectFixture(category) end
                assert(category=='AIR HIGHALTAIR ANTIAIR -BOMBER -EXPERIMENTAL' and #selected==0)
                selectCalls[#selectCalls+1]=category
                if commandModule.fighterSelection then selected={commandModule.fighterSelection} end
            end}
        end
        if path=='/lua/ui/game/commandmode.lua' then return commandModule end
        if path=='/lua/ui/game/orders.lua' then
            return {
                EnterOverchargeMode=function() table.insert(commandCalls,{'overcharge',selected[1]}) end,
                Stop=function(units) table.insert(commandCalls,{'stop',units}) end,
                SoftStop=function(units)
                    table.insert(commandCalls,{'soft_stop',units})
                    if commandModule.onSoftStop then commandModule.onSoftStop(units) end
                end,
            }
        end
        if path=='/lua/ui/game/gamemain.lua' then return {SetIgnoreSelection=function() end} end
        if path=='/mods/ClaretHotbuild/modules/CycleMenu.lua' then
            return {Create=function() return {Show=function() end,Hide=function() end,Destroy=function() end} end}
        end
        if path=='/mods/ClaretHotbuild/modules/TemplateCatalog.lua' then
            return {Create=function(base)
                base.RefreshTemplates=function() end
                return base
            end}
        end
        if modules[path] then return modules[path] end
        local module=setmetatable({}, {__index=runtimeEnvironment})
        assert(loadfile('..'..path,'t',module))()
        modules[path]=module
        return module
    end,
}, {__index=_G})

local Runtime=runtimeEnvironment.import('/mods/ClaretHotbuild/modules/Runtime.lua')
local function assertProfileProtected(profile, validBindingId)
    preferences.ClaretHotbuild=profile
    local beforeSaves=saveCount
    local service=Runtime.Create(false)
    local binding=validBindingId and service.model:Get(validBindingId) or {
        id='candidate',name='Candidate',key='',entries={},
    }
    if validBindingId then binding.name='Changed copy' end
    local saved,saveError=service:Commit(binding)
    assert(not saved and (saveError:find('повреждён',1,true) or saveError:find('Повреждён',1,true)),
        'save is rejected for damaged source profile: '..tostring(saveError))
    local deleted,deleteError=service:Commit(nil,validBindingId or 'missing')
    assert(not deleted and (deleteError:find('повреждён',1,true) or deleteError:find('Повреждён',1,true)),
        'delete is rejected for damaged source profile: '..tostring(deleteError))
    assert(preferences.ClaretHotbuild==profile,'profile table is not replaced')
    assert(saveCount==beforeSaves,'SavePreferences is not called')
    if validBindingId then assert(service.model:Get(validBindingId),'valid entry remains readable') end
    service:Destroy()
end
local originalProfile=preferences.ClaretHotbuild
preferences.UserKeyActions={
    ClaretHotbuild_old={category='Claret Hotbuild',action='old action'},
    unrelated={category='Other',action='unrelated action'},
}
local function encoded(value)
    return (value:gsub('.',function(c) return string.format('%02X',string.byte(c)) end))
end
preferences.UserKeyMap={['Ctrl-X']='ClaretHotbuild_old',F1='ClaretHotbuild_'..encoded('acu'),F2='ClaretHotbuild_'..encoded('engineer')}
preferences.UserDebugKeyMap={['Ctrl-Y']='ClaretHotbuild_old', ['Alt-F2']='ClaretHotbuild_'..encoded('engineer')}
local oldActions, oldMap, oldDebugMap = preferences.UserKeyActions,
    preferences.UserKeyMap, preferences.UserDebugKeyMap
local oldMapperCalls=#mapperCalls
local unknownProfile={version=99,bindings={{id='kept',name='Legacy',key='',entries={}}}}
assertProfileProtected(unknownProfile,nil)
local partialProfile={version=1,bindings={
    {id='kept',name='Legacy',key='',entries={}},
    {id='broken',name='',key='',entries={},grid={buildings={},units={},context='ctxAcu'}},
}}
preferences.ClaretHotbuild=partialProfile
local partialService=Runtime.Create(false)
assert(partialService.model:Get('kept'),'valid preset loads from a partially damaged profile')
local kept=partialService.model:Get('kept'); kept.name='Changed copy'
local partialSaved,partialSaveError=partialService:Commit(kept)
assert(partialSaved,'save is allowed for a partially damaged profile: '..tostring(partialSaveError))
local partialExport=preferences.ClaretHotbuild
assert(partialExport and #partialExport.bindings==2
    and partialExport.bindings[1].name=='Changed copy'
    and partialExport.bindings[2].id=='broken'
    and partialExport.bindings[2].grid.context=='ctxAcu',
    'valid edit is saved and the quarantined preset is preserved in place')
assert(preferences.UserKeyActions['ClaretHotbuild_'..encoded('kept')]
    and not preferences.UserKeyActions['ClaretHotbuild_'..encoded('broken')],
    'only valid presets register key actions')
local contextSaved,contextSaveError=partialService:CommitContext({id='ctxS2',name='S2 context',rows={{context='empty',action='select_acu'}}})
assert(contextSaved,'context saving is independent from a damaged preset profile: '..tostring(contextSaveError))
assert(partialService.contextModel:Get('ctxS2'),'saved context is available')
partialService:Destroy()
assert(unknownProfile.version==99 and #unknownProfile.bindings==1
    and partialProfile.bindings[2].name=='' and partialProfile.bindings[2].grid.context=='ctxAcu',
    'original profile tables are never mutated in place')
preferences.ClaretHotbuild=originalProfile
local migrationUserMap=preferences.UserKeyMap
local migrationDebugMap=preferences.UserDebugKeyMap
failSave=true
local failedMigration=Runtime.Create(false)
assert(not preferences.ClaretHotbuildKeyboard
    and preferences.UserKeyMap.F1=='ClaretHotbuild_'..encoded('acu')
    and preferences.UserDebugKeyMap['Alt-F2']=='ClaretHotbuild_'..encoded('engineer')
    and preferences.UserKeyMap==migrationUserMap and preferences.UserDebugKeyMap==migrationDebugMap
    and preferences.UserKeyActions.ClaretHotkeyPair_4631==nil
    and preferences.UserKeyActions.ClaretHotkeyPair_416C742D4632==nil,
    'failed migration restores profile, both native maps and generated actions')
failedMigration:Destroy()
local service=Runtime.Create(false)
local migratedKeyboard=preferences.ClaretHotbuildKeyboard
assert(migratedKeyboard and migratedKeyboard.version==2
    and migratedKeyboard.assignments.F1.preset=='acu' and migratedKeyboard.assignments.F1.composite=='ctxAcu'
    and migratedKeyboard.assignments.F2.preset=='engineer' and migratedKeyboard.assignments.F2.composite=='ctxEngineer'
    and migratedKeyboard.assignments['Alt-F2'].preset=='engineer'
    and migratedKeyboard.assignments['Alt-F2'].composite=='ctxEngineer'
    and preferences.UserKeyMap.F2=='ClaretHotkeyPair_'..encoded('F2')
    and preferences.UserDebugKeyMap['Alt-F2']=='ClaretHotkeyPair_'..encoded('Alt-F2'),
    'legacy preset keys migrate to independent per-chord preset/composite slots')
local migratedKeyboardRef=migratedKeyboard
applyCalls={}
local migrationCheck=Runtime.Create(false)
do
    local clears=0
    for _,op in ipairs(applyCalls) do if op=='clear' then clears=clears+1 end end
    assert(clears==1, 'runtime initialization applies exactly one complete key map')
end
assert(preferences.ClaretHotbuildKeyboard==migratedKeyboardRef
    and migratedKeyboard.assignments.F1.composite=='ctxAcu'
    and migratedKeyboard.assignments['Alt-F2'].composite=='ctxEngineer',
    'keyboard migration is idempotent across runtime initialization')
service=migrationCheck
local legacyDirectId='ClaretHotkeyContext_'..encoded('cycle_mex_map')
local legacyDirectMap=preferences.UserKeyMap
local legacyDirectOld=legacyDirectMap['Ctrl-M']
legacyDirectMap['Ctrl-M']=legacyDirectId
assert(service:RefreshKeys(),'legacy direct action key refresh succeeds')
assert(preferences.UserKeyMap['Ctrl-M']==legacyDirectId
    and engineKeyMap['Ctrl-M']
    and engineKeyMap['Ctrl-M'].action:find('ExecuteKeyboardAction("cycle_mex_map","Ctrl-M")',1,true),
    'saved hidden cycle action is registered for execution without rewriting its key map: id='
        ..tostring(preferences.UserKeyMap['Ctrl-M'])..', action='
        ..tostring(engineKeyMap['Ctrl-M'] and engineKeyMap['Ctrl-M'].action))
local legacyAssignmentFound=false
for _,assignment in ipairs(service.keyboardBindings:GetAssignments()) do
    if assignment.key=='M' and assignment.modifiers.ctrl and assignment.ref.kind=='action'
        and assignment.ref.id=='cycle_mex_map' and assignment.legacy then legacyAssignmentFound=true end
end
assert(legacyAssignmentFound,'hidden legacy direct action remains visible as a saved assignment')
local legacyChoices=service.keyboardBindings:GetChoices()
local cycleChoice,sacuTechChoice=false,false
for _,choice in ipairs(legacyChoices.actions) do
    if choice.ref.id=='cycle_mex_map' then cycleChoice=true end
    if choice.ref.id=='sacu_tech' then sacuTechChoice=true end
end
assert(not cycleChoice and not sacuTechChoice,'retired actions are absent from new keyboard choices')
local missileChoices={}
for _,choice in ipairs(legacyChoices.actions) do missileChoices[choice.ref.id]=choice.label end
assert(missileChoices.smart_missile=='Запуск ракет' and not missileChoices.tactical and not missileChoices.nuke,
    'keyboard offers one smart missile action and hides both historic launch actions')
for _,id in ipairs({'suicide','dock','mode','set_default_target_priority'}) do
    assert(not missileChoices[id], 'removed action is not offered for new keyboard assignments: '..id)
end
assert(missileChoices.kill_selected_units,'instant destruction is offered on the keyboard')

local legacyReassign,legacyReassignMessage=service.keyboardBindings:Validate(
    {kind='action',id='cycle_mex_map',legacy=true},'N',{})
assert(not legacyReassign and legacyReassignMessage,'hidden legacy action cannot be assigned to a new key')
if legacyDirectOld then legacyDirectMap['Ctrl-M']=legacyDirectOld else legacyDirectMap['Ctrl-M']=nil end
assert(service:RefreshKeys(),'key refresh succeeds after restoring the test mapping')
local linkedAbsolute=service.contextModel:Get('ctxAcu')
linkedAbsolute.absolute=true
local beforeLinkedSave=saveCount
local linkedSave,linkedMessage,linkedDetails=service:CommitContext(linkedAbsolute)
assert(not linkedSave and linkedDetails and linkedDetails.kind=='absolute_link'
    and linkedMessage:find('ACU priority',1,true) and saveCount==beforeLinkedSave,
    'Runtime rejects changing a migrated linked composite to absolute and returns modal details')
assert(#mapperCalls>oldMapperCalls,'valid profile still registers its key actions')
assert(preferences.UserKeyActions.ClaretHotbuild_old==nil
    and preferences.UserKeyMap['Ctrl-X']==nil and preferences.UserDebugKeyMap['Ctrl-Y']==nil,
    'valid profile still removes stale Claret key actions and their assignments')
assert(service.model:Get('legacy').name=='Legacy','legacy profile entry remains readable')
local migrated=service.model:Export()
assert(migrated.bindings[1].id=='legacy' and migrated.bindings[1].entries[1].id=='ueb1101'
    and migrated.bindings[1].grid==nil,
    'legacy Hotbuild bindings without a composite-grid field survive normalization unchanged')
assert(service.contextModel:Get('ctxAcu').rows[1].action=='move','context profile loads separately')
local hotbuildProfile=preferences.ClaretHotbuild
local ok=service:CommitContext({id='ctxNew',name='New context',rows={{context='empty',action='select_acu'}}})
assert(ok and preferences.ClaretHotbuild==hotbuildProfile,'context save must not rewrite the Hotbuild profile')
assert(service.model:Get('legacy') and service.contextModel:Get('ctxNew'),'old and new records remain available')

local removed, removeError=service:CommitContext(nil,'ctxAcu')
assert(not removed and removeError:find('Подтвердите',1,true),'direct keyboard assignment requires confirmed deletion')
assert(service.contextModel:Get('ctxAcu'),'rejected delete leaves binding intact')

service:Start({Defer=function() end})
assert((function()
    local factory, scout=makeUnit('FACTORY'),makeUnit('SCOUT','LAND','MOBILE')
    local previousSelection=selected
    factory.canPause=true
    selected={scout,factory}
    local ok, reason=Runtime.ExecuteKeyboardAction('pause_unit')
    assert(ok, reason)
    assert(commandModule.pauseState)
    assert(#commandModule.pauseTargets==1 and commandModule.pauseTargets[1]==factory and selected[1]==scout)
    assert(Runtime.ExecuteKeyboardAction('pause_unit') and not commandModule.pauseState)
    for _,id in ipairs({'pause_unit_all','pause_unit_all','unpause_unit_all','unpause_unit_all'}) do
        assert(Runtime.ExecuteKeyboardAction(id) and commandModule.pauseState==(id=='pause_unit_all'))
        assert(#commandModule.pauseTargets==1 and commandModule.pauseTargets[1]==factory and selected[1]==scout,
            'explicit pause states are idempotent and only target capable units')
    end
    scout.canPause=true
    selected={scout}
    assert(Runtime.ExecuteKeyboardAction('pause') and commandModule.pauseState and commandModule.pauseTargets[1]==scout)
    scout.canPause=false
    assert(not Runtime.ExecuteKeyboardAction('pause_unit') and commandModule.pauseState)
    selected=previousSelection
    return true
end)())
do
    local oldData,oldSelection,oldMode=runtimeEnvironment.GetUnitCommandData,selected,commandMode
    local oldCommands,oldSelects=commandCalls,selectCalls
    commandCalls,selectCalls={},{}
    local function mock(id,categories,orders,toggles)
        local u=makeUnit('CANNOT_BUILD')
        for category in categories:gmatch('%w+') do u.categories[category]=true end
        u.GetBlueprint=function() return {BlueprintId=id} end
        u.orders={}
        for order in orders:gmatch('%w+') do table.insert(u.orders,'RULEUCC_'..order) end
        u.toggles=toggles or {}
        return u
    end
    -- Simulate a missing aggregate cap, including for a mixed fleet.
    runtimeEnvironment.GetUnitCommandData=function(units)
        if #units==1 then return units[1].orders,units[1].toggles,'EMPTY' end
        return {},{},'EMPTY'
    end
    local transport=mock('uea0104','MOBILE AIR TRANSPORTATION CANNOTUSEAIRSTAGING','Patrol Guard')
    local stinger=mock('uea0203','MOBILE AIR GROUNDATTACK TRANSPORTATION','Patrol Guard Move Attack Ferry Transport')
    local scout=mock('uea0101','MOBILE AIR INTELLIGENCE','Patrol Guard')
    local sub=mock('ues0304','MOBILE NAVAL SILO NUKE','Move Attack Patrol Guard Dive Nuke')
    local ship=mock('xss0302','MOBILE NAVAL SILO NUKE','Move Attack Patrol Guard Nuke')
    local silo=mock('ueb2305','STRUCTURE SILO NUKE','Nuke')
    local escort=mock('ues0302','MOBILE NAVAL','Move Attack Patrol Guard')
    local mantis=mock('url0107','MOBILE LAND','Repair')
    local harb=mock('ual0303','MOBILE LAND','Repair Reclaim')
    local mega=mock('xrl0403','MOBILE LAND EXPERIMENTAL CONSTRUCTION','Repair Reclaim')
    local hive=mock('xrb0104','STRUCTURE ENGINEER STATIONASSISTPOD','Repair Capture Reclaim')
    local factory=mock('ueb0101','STRUCTURE FACTORY LAND','Guard')
    local sacu=mock('xsl0301','MOBILE LAND SUBCOMMANDER ENGINEER TECH3','Teleport Overcharge')
    local eng=mock('uel0105','MOBILE LAND ENGINEER TECH1','Repair')
    local acu=mock('uel0001','MOBILE LAND COMMAND ENGINEER','Overcharge')
    local function order(units,id,cap)
        selected=units
        local before=#commandCalls
        assert(Runtime.ExecuteKeyboardAction(id) and #commandCalls==before+1 and selected==units
            and commandMode[2].name=='RULEUCC_'..cap,id..' for '..units[1]:GetBlueprint().BlueprintId)
    end
    for _,u in ipairs({transport,scout,stinger,sub,ship}) do order({u},'patrol','Patrol') end
    for _,u in ipairs({transport,scout,stinger,sub,ship,factory}) do order({u},'assist','Guard') end
    for _,u in ipairs({sub,ship}) do
        order({u},'move','Move')
        order({u},'attack','Attack')
        order({u},'smart_missile','Nuke')
    end
    for _,u in ipairs({mantis,harb,mega,hive}) do order({u},'repair','Repair') end
    for _,u in ipairs({harb,mega,hive}) do order({u},'reclaim','Reclaim') end
    order({hive},'capture','Capture')
    order({sacu},'teleport','Teleport')
    order({silo,transport},'patrol','Patrol')
    for _,u in ipairs({silo,mantis}) do
        selected={u}
        assert(not Runtime.ExecuteKeyboardAction('patrol') and not Runtime.ExecuteKeyboardAction('dive'))
    end
    selected={escort,sub}
    for _,id in ipairs({'dive','dive_all','undive_all'}) do
        local before=#selectCalls
        assert(Runtime.ExecuteKeyboardAction(id) and #selectCalls==before+1)
    end
    assert(not Runtime.ExecuteKeyboardAction('smart_missile'),'a mixed fleet cannot launch')
    assert(service.contextModel:Put({id='role_test',name='Fleet',rows={
        {context='navy',action='dive'},{context='silo_nuclear',action='dive'},
    }}))
    assert(service:ExecuteKeyboardComposite('role_test'),'the second role can supply Dive after row consensus')
    selected={ship}
    assert(not service:ExecuteKeyboardComposite('role_test'),'a nuclear battleship cannot dive')
    for _,u in ipairs({transport,scout,stinger,sub,eng,sacu,acu}) do
        selected={u}
        for _,id in ipairs({'copy_orders','split_layer','split_tech','split_into_groups_4','split_next'}) do
            assert(Runtime.ExecuteKeyboardAction(id) and selectCalls[#selectCalls]==service.contextActions.Get(id).select,
                id..' for '..u:GetBlueprint().BlueprintId)
        end
    end
    for _,u in ipairs({scout,stinger}) do
        selected={u}
        assert(Runtime.ExecuteKeyboardAction('dock_damaged'))
    end
    selected={transport}
    assert(not Runtime.ExecuteKeyboardAction('dock_damaged'),'staging exclusion wins over AIR')
    local carrier=mock('uaa0310','AIR MOBILE EXTERNALFACTORY','Move Guard Patrol Pause')
    local creator=mock('attachment','FACTORY EXTERNALFACTORYUNIT','Pause')
    function carrier:GetCreator() return creator end
    function carrier:GetFractionComplete() return 1 end
    function carrier:IsRepeatQueue() return self.repeating end
    function carrier:ProcessInfo(key,value)
        assert(key=='SetRepeatQueue')
        self.repeating=value=='true'
    end
    creator.ProcessInfo=carrier.ProcessInfo
    selected={carrier}
    assert(Runtime.ExecuteKeyboardAction('repeat_queue') and carrier.repeating and creator.repeating)
    selected={carrier,escort}
    assert(not Runtime.ExecuteKeyboardAction('repeat_queue') and carrier.repeating and creator.repeating,
        'a factory and its escort are not a factory-only selection')
    local beetle=mock('xrl0302','MOBILE LAND','Attack',{'RULEUTC_ProductionToggle'})
    local shield=mock('uel0307','MOBILE LAND SHIELD','Move',{'RULEUTC_ShieldToggle'})
    assert(service.contextModel:Put({id='role_test',name='Abilities',rows={{context='other',action='toggle_all'}}}))
    local productionTargets
    runtimeEnvironment.GetScriptBit=function() return false end
    runtimeEnvironment.ToggleScriptBit=function(units,bit)
        if bit==4 then productionTargets=units end
    end
    selected={beetle,shield}
    assert(service:ExecuteKeyboardComposite('role_test') and #productionTargets==1 and productionTargets[1]==shield
        and selected[1]==beetle,'the legacy Other row never sends the production bit to a Fire Beetle')
    runtimeEnvironment.GetScriptBit=nil
    runtimeEnvironment.ToggleScriptBit=nil
    local storagePath='/mods/ClaretHotbuild/modules/StorageFabs.lua'
    local previous=modules[storagePath]
    modules[storagePath]={buildStorageNearest=function() return selected[1]==sacu end,
        buildFabsNearest=function() return selected[1]==sacu end}
    selected={sacu}
    assert(Runtime.ExecuteKeyboardAction('build_storage_nearest') and Runtime.ExecuteKeyboardAction('build_fabs_nearest'))
    modules[storagePath]=previous
    for _,u in ipairs({transport,escort,acu,sacu,mock('ueb4202','STRUCTURE SHIELD','')}) do
        selected={u}
        assert(not Runtime.ExecuteKeyboardAction('discharge'))
        u.toggles={'RULEUTC_ShieldToggle'}
        assert(Runtime.ExecuteKeyboardAction('discharge'))
    end
    assert(service.contextModel:Put({id='role_test',name='Gunships',selectionOverride=true,keepBuilders=true,rows={
        {context='empty',action='select_gunships'},{context='gunship',action='move'},{context='transport',action='ferry'},
    }}))
    local gunship=mock('uea0305','MOBILE AIR GROUNDATTACK','Move')
    for _,group in ipairs({{stinger},{stinger,gunship}}) do
        selected=group
        local before=#commandCalls
        assert(service:ExecuteKeyboardComposite('role_test') and #commandCalls==before+1
            and commandMode[2].name=='RULEUCC_Move' and selected==group,'Ctrl-D gives Stinger gunship priority')
    end
    selected={stinger}
    assert(service.contextModel:Put({id='role_test',name='Transport',rows={{context='transport',action='ferry'}}}))
    assert(service:ExecuteKeyboardComposite('role_test') and commandMode[2].name=='RULEUCC_Ferry')
    selected={stinger,eng}
    assert(service.contextModel:Put({id='role_test',name='Transport',rows={{context='transport',action='load_transports'}}}))
    assert(service:ExecuteKeyboardComposite('role_test') and selectCalls[#selectCalls]:find('LoadIntoTransports',1,true))
    selected={stinger}
    assert(service.contextModel:Put({id='role_test',name='Disabled',rows={
        {context='gunship',mode='disabled'},{context='transport',action='ferry'},
    }}))
    assert(not service:ExecuteKeyboardComposite('role_test'),'disabled gunships do not fall through to Ferry')
    assert(service.contextModel:Put({id='role_test',name='Commanders',selectionOverride=true,rows={
        {context='empty',action='select_acu_only'},{context='acu',action='overcharge'},{context='sacu',action='overcharge'},
    }}))
    commandModule.EndCommandMode()
    simulateSelection=acu
    for _,u in ipairs({sacu,acu}) do
        selected={u}
        assert(service:ExecuteKeyboardComposite('role_test') and commandCalls[#commandCalls][1]=='overcharge'
            and commandCalls[#commandCalls][2]==u and selected[1]==u,'own Overcharge precedes selection replacement')
    end
    selected={sacu}; sacu.orders={}
    assert(not Runtime.ExecuteKeyboardAction('teleport') and not service:ExecuteKeyboardComposite('role_test')
        and selected[1]==sacu,'missing enhancements do not issue commands or change commanders')
    for _,group in ipairs({{mantis},{eng},{}}) do
        selected=group
        assert(service:ExecuteKeyboardComposite('role_test') and selected[1]==acu)
    end
    simulateSelection=nil
    assert(service.contextModel:Delete('role_test'))
    commandCalls,selectCalls=oldCommands,oldSelects
    runtimeEnvironment.GetUnitCommandData,selected,commandMode=oldData,oldSelection,oldMode
end
probeEnabled=true; diagnosticLines={}
assert(Runtime.ExecuteKeyboardAction('select_acu'),'direct context action is handled through key entry point')
Runtime.Execute('legacy')
Runtime.ExecuteKeyboardAction('unknown_action')
service.editor={}; assert(Runtime.ExecuteKeyboardAction('select_acu'),'open editor does not block the action')
keyCaptureActive=true; assert(not Runtime.ExecuteKeyboardAction('select_acu'),'active key capture blocks the action')
keyCaptureActive=false; assert(Runtime.ExecuteKeyboardAction('select_acu'),'action resumes when capture ends'); service.editor=nil
local sawInvoke,sawHandled,sawBlocked,sawBuilding,sawUnknown=false,false,false,false,false
for _,line in ipairs(diagnosticLines) do
    if line:find('[Claret][keys] invoke action=ClaretHotkeyContext_',1,true) then sawInvoke=true end
    if line:find('result=handled',1,true) then sawHandled=true end
    if line:find('result=skipped:key_capture',1,true) then sawBlocked=true end
    if line:find('[Claret][keys] invoke action=ClaretHotbuild_',1,true) then sawBuilding=true end
    if line:find('result=unknown_id',1,true) then sawUnknown=true end
end
assert(sawInvoke and sawHandled and sawBlocked and sawBuilding and sawUnknown,'probe logs key invocation and actual dispatch outcomes')
probeEnabled=false; diagnosticLines={}; Runtime.ExecuteKeyboardAction('select_acu')
assert(#diagnosticLines==0,'dispatch diagnostics stay disabled when probe is off')
local absoluteComposite={id='ctxAbsolute',name='Absolute standalone',absolute=true,rows={
    {context='empty',action='select_acu'},
}}
assert(service:CommitContext(absoluteComposite),'unlinked absolute composite can be saved')
local standaloneRegistered=false
for _,call in ipairs(mapperCalls) do
    if call[1]=='ClaretHotkeyPair_41'
        and call[2].action:find('ExecuteKeyboardPair("A", IsKeyDown(16))',1,true) then standaloneRegistered=true end
end
assert(not standaloneRegistered,'unassigned absolute composite does not add a native key action')
assert(service.keyboardBindings:Set({kind='composite',id='ctxAbsolute'},'A',{}),'keyboard page assigns composite')
assert(engineKeyMap.A and engineKeyMap.A.action:find('ExecuteKeyboardPair("A", IsKeyDown(16))',1,true),
    'keyboard assignment is applied to the engine map immediately')
preferences.UserDebugKeyMap={['Alt-Z']='ForeignDebugAction',
    ['Alt-F2']='ClaretHotkeyPair_'..encoded('Alt-F2')}
-- Count OwnIds through its single model:List() call, without exposing an internal API.
local originalList=service.model.List
local originalContextGet=service.contextModel.Get
local snapshotCalls={lists=0,labels=0,definitions=0}
service.model.List=function(self) snapshotCalls.lists=snapshotCalls.lists+1; return originalList(self) end
service.contextModel.Get=function(self,id)
    if id=='ctxAbsolute' then snapshotCalls.labels=snapshotCalls.labels+1 end
    return originalContextGet(self,id)
end
local compositeId=preferences.UserKeyMap.A
preferences.UserKeyMap.B=compositeId
preferences.UserDebugKeyMap.A=compositeId -- duplicate token across maps
preferences.UserDebugKeyMap.B='ForeignConflict' -- same chord, distinct action
preferences.UserDebugKeyMap.C='ClaretHotbuildAbsolute_6D697373696E67' -- removed legacy composite
local expected,seen={},{}
for _,map in ipairs({preferences.UserKeyMap,preferences.UserDebugKeyMap,mapper.GetCurrentKeyMap(),mapper.GetUserDebugKeyMap()}) do
    for key,id in pairs(map) do
        local token=mapper.NormalizeKeyBinding(key)..'|'..tostring(id)
        if not seen[token] then seen[token]=true; expected[#expected+1]={key=key,id=id} end
    end
end
mapper.GetKeyActions=function()
    snapshotCalls.definitions=snapshotCalls.definitions+1
    return {DefaultAction={category='selection'},ForeignDebugAction={category='debug'}}
end
local assignmentRows=service.keyboardBindings:GetAssignments(nil,true)
assert(snapshotCalls.lists==1,'OwnIds must run exactly once per snapshot')
assert(snapshotCalls.labels==1,'the label for an action ID is resolved once per snapshot')
assert(#assignmentRows==#expected,'duplicate tokens are omitted')
local legacy,conflict=false,false
for _,item in ipairs(expected) do
    local parsed=mapper.NormalizeKey(item.key)
    local found=false
    for _,row in ipairs(assignmentRows) do
        local sameChord=row.key==parsed.key and row.modifiers.ctrl==(parsed.Ctrl==true)
            and row.modifiers.alt==(parsed.Alt==true) and row.modifiers.shift==(parsed.Shift==true)
        local pair=service.keyboardBindings:GetPair(mapper.NormalizeKeyBinding(item.key))
        local pairRefMatches=pair and ((pair.preset and row.ref.kind=='preset' and row.ref.id==pair.preset)
            or (not pair.preset and pair.composite and row.ref.kind=='composite' and row.ref.id==pair.composite))
        if pairRefMatches and pair.composite and row.linkedRef then
            pairRefMatches=row.linkedRef.id==pair.composite
        end
        local actualId=row.ref.kind=='foreign' and row.ref.id or
            (row.ref.legacy and ('ClaretHotbuildAbsolute_'..string.upper((row.ref.id:gsub('.',function(c) return string.format('%02x',string.byte(c)) end)))) or compositeId)
        if sameChord and ((item.id:find('ClaretHotkeyPair_',1,true)==1 and pairRefMatches) or actualId==item.id) then
            found=true
            if row.ref.legacy and row.ref.id=='missing' then legacy=true end
            if row.ref.kind=='foreign' and row.ref.id=='ForeignConflict' then conflict=true end
        end
    end
    if not found then
        local rows={}
        for _,row in ipairs(assignmentRows) do table.insert(rows,tostring(row.key)..'/'..tostring(row.ref.kind)..'/'..tostring(row.ref.id)) end
        assert(found,'assignment identity and modifiers are preserved for '..tostring(item.key)..' / '..tostring(item.id)..' rows='..table.concat(rows,','))
    end
end
assert(legacy and conflict,'removed legacy IDs and foreign conflicts remain visible')
service.keyboardBindings:GetAssignments()
assert(snapshotCalls.lists==2 and snapshotCalls.labels==2,'each snapshot recomputes IDs and labels')
assert(snapshotCalls.definitions==1,'only the keyboard page reads action definitions, once for all maps')
mapper.GetKeyActions=nil
service.model.List=originalList
service.contextModel.Get=originalContextGet
preferences.UserKeyMap.B=nil
preferences.UserDebugKeyMap.A=nil; preferences.UserDebugKeyMap.B=nil; preferences.UserDebugKeyMap.C=nil
local sawDefault,sawForeign=false,false
for _,row in ipairs(assignmentRows) do
    if row.ref.kind=='foreign' and row.ref.id=='DefaultAction' then sawDefault=row.ref.category=='selection' end
    if row.ref.kind=='foreign' and row.ref.id=='ForeignDebugAction' then sawForeign=row.ref.category=='debug' end
end
assert(sawDefault and sawForeign,'native and debug assignments retain their FAF action categories')
local free,message=service.keyboardBindings:Validate({kind='composite',id='ctxAbsolute'},'D',{ctrl=true})
assert(not free and message,'native default assignment blocks the exact chord')
local ref={kind='composite',id='ctxAbsolute'}
local _,_,collision=service.keyboardBindings:Validate(ref,'D',{ctrl=true})
assert(collision and collision.kind=='conflict' and collision.id and collision.previous:find('DefaultAction',1,true),'default conflict identifies occupant with an opaque receipt')
assert(not service.keyboardBindings:Set(ref,'D',{ctrl=true}),'conflict requires confirmation')
assert(not service.keyboardBindings:Set(ref,'D',{ctrl=true},'ChangedAction'),'stale confirmation cannot replace a different action')
engineKeyMap['Ctrl-D']={action='previous engine action'}
applyCalls={}; probeEnabled=true
assert(service.keyboardBindings:Set(ref,'D',{ctrl=true},collision.id),'confirmed default conflict can be replaced')
assert(table.concat(applyCalls,',')=='save,clear,add,modifiers,add,labels','commit follows native save and full apply sequence')
assert(engineKeyMap.A and engineKeyMap['Alt-Z'],'full apply preserves other Claret and foreign bindings')
local logged=false; for _,line in ipairs(diagnosticLines) do if line:find('[Claret][keys] key=Ctrl-D action=',1,true) and line:find('defined=true',1,true) then logged=true end end
assert(logged,'enabled probe reports resolved Claret binding')
missingDefinitionKey='Q'; applyCalls={}
local failed,reason=service.keyboardBindings:Set({kind='action',id='select_acu'},'Q',{})
assert(not failed and reason and not preferences.UserKeyMap.Q and engineKeyMap.A,'missing resolved definition rejects and rolls back assignment')
local missingLogged=false; for _,line in ipairs(diagnosticLines) do if line:find('key=Q action=',1,true) and line:find('defined=false',1,true) then missingLogged=true end end
assert(missingLogged,'enabled probe reports an unresolved definition')
missingDefinitionKey=nil
assert(service.keyboardBindings:Set({kind='action',id='select_acu'},'Q',{}),'context definition is registered before applying')
assert(engineKeyMap.Q and engineKeyMap.Q.action:find('ExecuteKeyboardAction',1,true),'context mapping contains the registered action')
assert(engineKeyMap.Q.action:find('"Q"',1,true),'direct action dispatch carries its actual chord')
assert(service.keyboardBindings:Set({kind='preset',id='legacy'},'R',{}),'building definition is registered before applying')
assert(engineKeyMap.R and engineKeyMap.R.action:find('ExecuteKeyboardPair("R", IsKeyDown(16))',1,true),'building mapping contains the registered action')
probeEnabled=false
assert(preferences.UserKeyMap['Ctrl-D']~='DefaultAction' and engineKeyMap['Ctrl-D'].action:find('ExecuteKeyboardPair("Ctrl-D", IsKeyDown(16))',1,true),'confirmed replacement removes the existing engine action before installation')
local removed,removeMessage=service:CommitContext(nil,'ctxAbsolute')
assert(not removed and removeMessage:find('Подтвердите',1,true),
    'a composite with a direct keyboard assignment requests confirmation')
for _,call in ipairs(mapperCalls) do
    if call[1]=='ClaretHotkeyPair_41'
        and call[2].action:find('ExecuteKeyboardPair("A", IsKeyDown(16))',1,true) then standaloneRegistered=true end
end
assert(standaloneRegistered,'assigned composite gets a standalone native key action')
assert(service.keyboardBindings:Set({kind='composite',id='ctxAbsolute'},'B',{ctrl=true}),
    'same action can retain a second modified key chord')
assert(engineKeyMap['Ctrl-B'],'second chord is immediately installed')
assert(service.keyboardBindings:Clear({kind='composite',id='ctxAbsolute'},'B',{ctrl=true}),
    'one exact chord can be removed')
assert(not engineKeyMap['Ctrl-B'] and engineKeyMap.A,'clearing one chord preserves the other')
failSave=true
local clearSaved=service.keyboardBindings:Clear({kind='composite',id='ctxAbsolute'},'A',{})
assert(not clearSaved and preferences.UserKeyMap.A and engineKeyMap.A,
    'failed clear write restores the profile and engine assignment')
failEngineAdd=true
local failedKey,failedMessage=service.keyboardBindings:Set({kind='composite',id='ctxAbsolute'},'C',{})
assert(not failedKey and failedMessage and not preferences.UserKeyMap.C,
    'engine mapping failure rolls profile assignment back')
assert(engineKeyMap.A and not engineKeyMap.C,'engine rollback restores previous mapping and removes a partial write')
do
    local kb=service.keyboardBindings
    modules['/lua/keymap/keyactions.lua']={keyActions={
        select_anti_air_fighters={category='selection',action='fighters'},
        ['t2_fighter/bomber']={category='hotbuildingExtra',action='build'},
        shift_patrol={category='orders',action='shift patrol'},
        invalid={category='orders'},
    }}
    modules['/lua/keymap/debugkeyactions.lua']={debugKeyActions={
        debug_chat_window={category='chat',action='debug chat'},
        toggle_navui={category='ai',action='debug ai'},
    }}
    modules['/lua/keymap/keycategories.lua']={keyCategories={selection='Select',chat='Chat'},
        keyCategoryOrder={'orders','selection','chat','ai'}}
    local before=saveCount
    local ordinary=kb:GetFafChoices(false)
    local technical=kb:GetFafChoices(true)
    assert(#ordinary==6 and ordinary[2].ref.id=='shift_patrol' and ordinary[3].heading=='Select'
        and ordinary[6].ref.id=='t2_fighter/bomber','all valid native IDs, including unbound keys and new categories')
    assert(#technical==4 and technical[1].heading=='Chat' and technical[4].ref.id=='toggle_navui',
        'technical commands are identified by their source, even in a regular category')
    local normal,debug=ordinary[4].ref,technical[2].ref
    local ctrl={ctrl=true}
    assert(not kb:Set({kind='native',id='unrelated'},'F9',ctrl) and saveCount==before,
        'opening the catalogs is read-only and user-defined actions are not stock choices')
    assert(kb:Set(normal,'F9',ctrl) and preferences.UserKeyMap['Ctrl-F9']==normal.id
        and engineKeyMap['Ctrl-F9'].action=='native:'..normal.id and not preferences.UserKeyActions[normal.id],
        'stock actions keep their FAF ID without a Claret wrapper')
    before=saveCount
    assert(kb:Set(normal,'F9',ctrl) and saveCount==before,'the same assignment is a no-op')
    local current=kb:GetFafChoices(false)[4]
    assert(current.assigned and current.description:find('Ctrl-F9',1,true))
    local ok,_,ask=kb:Validate(debug,'F9',ctrl)
    assert(not ok and ask and not kb:Set(debug,'F9',ctrl),'native-to-native replacement needs confirmation')
    preferences.UserKeyMap['Ctrl-F9']='updated'
    assert(not kb:Set(debug,'F9',ctrl,ask.id) and preferences.UserKeyMap['Ctrl-F9']=='updated')
    preferences.UserKeyMap['Ctrl-F9']=normal.id
    failSave=true
    assert(not kb:Set(debug,'F9',ctrl,ask.id) and not preferences.UserDebugKeyMap['Ctrl-F9']
        and engineKeyMap['Ctrl-F9'].action=='native:'..normal.id,'failed replacement restores both layers and engine')
    assert(kb:Set(debug,'F9',ctrl,ask.id) and not preferences.UserKeyMap['Ctrl-F9']
        and preferences.UserDebugKeyMap['Ctrl-F9']==debug.id and engineKeyMap['Ctrl-F9'].action=='native:'..debug.id)
    assert(not kb:Clear(normal,'F9',ctrl) and kb:Clear(debug,'F9',ctrl) and not engineKeyMap['Ctrl-F9'])
    missingDefinitionKey='Ctrl-F9'
    assert(not kb:Set(normal,'F9',ctrl) and not preferences.UserKeyMap['Ctrl-F9'],'an unresolved native action rolls back')
    missingDefinitionKey=nil
    assert(kb:Set({kind='preset',id='legacy'},'F9',ctrl))
    local _,_,first=kb:Validate(normal,'F9',ctrl)
    assert(first and kb:Set({kind='action',id='select_acu'},'F9',ctrl))
    assert(not kb:Set(normal,'F9',ctrl,first.id) and kb:GetPair('Ctrl-F9').action=='select_acu',
        'a changed slot invalidates the prompt even when the pair ID is unchanged')
    local _,_,second=kb:Validate(normal,'F9',ctrl)
    assert(kb:Set(normal,'F9',ctrl,second.id) and not kb:GetPair('Ctrl-F9') and service.model:Get('legacy'),
        'replacing a whole pair keeps the underlying preset')
    assert(kb:Set(normal,'F9',{alt=true}) and kb:Clear(normal,'F9',ctrl)
        and preferences.UserKeyMap['Alt-F9']==normal.id and kb:Clear(normal,'F9',{alt=true}))
end
preferences.UserKeyMap.B='ClaretHotbuildAbsolute_6374784162736F6C757465'
service:RefreshKeys()
do
    local hover={kind='action',id='claret_selection_lock_hover'}
    local originalAvailability=service.SelectionLockAvailability
    service.SelectionLockAvailability=function() return true end
    local ok,_,conflict=service.keyboardBindings:Validate(hover,'B',{})
    assert(not ok and conflict and conflict.kind=='conflict', 'hover lock detects legacy composite conflict')
    assert(not service.keyboardBindings:Set(hover,'B',{}) and
        preferences.UserKeyMap.B=='ClaretHotbuildAbsolute_6374784162736F6C757465',
        'unconfirmed hover assignment preserves legacy composite mapping')
    local lock={kind='action',id='claret_selection_lock'}
    assert(service.keyboardBindings:Set(lock,'F5',{}))
    assert(service.keyboardBindings:Set({kind='preset',id='legacy'},'F5',{}))
    assert(service.keyboardBindings:Set(hover,'F6',{}))
    service.SelectionLockAvailability=function() return false,'hotbuild.selection_lock.delis' end
    local before=saveCount
    for _,ref in ipairs({lock,hover}) do
        local valid,reason,details=service.keyboardBindings:Validate(ref,'B',{})
        assert(not valid and reason and not details,'unavailable lock has no conflict details')
        assert(not service.keyboardBindings:Set(ref,'B',{},'ClaretHotbuildAbsolute_6374784162736F6C757465'),
            'stale confirmation cannot assign unavailable lock')
    end
    assert(saveCount==before and preferences.UserKeyMap.F5 and preferences.UserKeyMap.F6,
        'unavailable assignments retain reserved chords without writes')
    local paired,standalone
    for _,row in ipairs(service.keyboardBindings:GetAssignments()) do
        if row.key=='F5' then paired=row.linkedLabel end
        if row.key=='F6' then standalone=row.label end
    end
    assert(paired and paired:find('Delis Better Selection Control',1,true) and standalone and standalone:find('Delis Better Selection Control',1,true),
        'paired and standalone saved locks show the inactive reason')
    assert(service.keyboardBindings:Clear(lock,'F5',{}) and service.keyboardBindings:GetPair('F5').preset=='legacy')
    assert(service.keyboardBindings:Clear(hover,'F6',{}) and not preferences.UserKeyMap.F6)
    assert(service.keyboardBindings:Clear({kind='preset',id='legacy'},'F5',{}))
    assert(service.keyboardBindings:Validate({kind='action',id='select_acu'},'F6',{}),
        'unrelated choices remain available')
    service.SelectionLockAvailability=originalAvailability
end
local targetUnit=makeUnit('COMMAND')
simulateSelection=targetUnit
selected={makeUnit('FACTORY')}
assert(service:ExecuteAbsolute('ctxAbsolute') and selected[1]==targetUnit,
    'standalone absolute empty-context action executes regardless current selection')
simulateSelection=nil
local switchedOff=service.contextModel:Get('ctxAbsolute'); switchedOff.absolute=false
assert(service:CommitContext(switchedOff),'standalone composite can switch absolute mode off')
local preservedRegistered=false
for _,call in ipairs(mapperCalls) do
    if call[1]:find('ClaretHotbuildAbsolute_',1,true)
        and call[2].action:find('ExecuteAbsolute("ctxAbsolute")',1,true) then preservedRegistered=true end
end
assert(preferences.UserKeyMap.B=='ClaretHotbuildAbsolute_6374784162736F6C757465',
    'switching off absolute mode preserves the legacy profile action link')
assert(preservedRegistered,'assigned legacy absolute ID retains its ExecuteAbsolute action')
selected={makeUnit('COMMAND','CANNOT_BUILD')}
local executed=service:ExecuteKeyboardPair('F1')
assert(executed and #commandCalls==1 and commandCalls[1][2].name=='RULEUCC_Move','ACU action runs before build')
assert(#buildCalls==0,'ACU action priority must suppress build')

selected={makeUnit('ENGINEER')}
local beforeActions=#commandCalls
executed=service:ExecuteKeyboardPair('F2')
assert(executed and commandMode[1]=='build' and #buildCalls==0,'engineer build placement runs first')
assert(#commandCalls==beforeActions+1 and commandCalls[#commandCalls][2].name=='ueb1101',
    'engineer action must not override an available build')

selected={}
local beforeEmptySelects=#selectCalls
executed=service:Execute('empty','ctxEmpty')
assert(executed and #selectCalls==beforeEmptySelects+2
    and selectCalls[#selectCalls-1]=='UI_SelectByCategory +inview +nearest COMMAND'
    and selectCalls[#selectCalls]=='UI_SelectByCategory +nearest +goto COMMAND',
    'empty selection tries the visible ACU first, then uses the configured map fallback')

selected={makeUnit('COMMAND','CANNOT_BUILD'),makeUnit('ENGINEER','CANNOT_BUILD')}
local beforeMixed=#commandCalls
local beforeMixedBuilds=#buildCalls
executed=service:Execute('mixed','ctxMixed')
assert(not executed and #commandCalls==beforeMixed and #buildCalls==beforeMixedBuilds,
    'conflicting builder siblings consume the key without executing')

-- Shift on factories: an inapplicable preset must not swallow the native shift action.
selected={makeUnit('FACTORY','CANNOT_BUILD')}
beforeActions=#selectCalls
assert(service:ExecuteFactoryShift('F2','NativeShiftAction')==true)
assert(#selectCalls==beforeActions+1 and selectCalls[#selectCalls]=='NativeShiftAction',
    'inapplicable factory preset falls back to the native shift action')

selected={makeUnit('ENGINEER','CANNOT_BUILD'),makeUnit('LAND')}
local beforeEngineerOther=#commandCalls
executed=service:Execute('mixed','ctxMixed')
assert(not executed and #commandCalls==beforeEngineerOther,
    'an engineer action conflicts with an unassigned land context')

selected={makeUnit('COMMAND','CANNOT_BUILD')}
beforeMixed=#commandCalls
executed=service:Execute('hierarchy','ctxHierarchy')
assert(executed and commandCalls[#commandCalls][2].name=='RULEUCC_Move'
    and #commandCalls==beforeMixed+1,'child own action overrides the parent builder action')

selected={makeUnit('ENGINEER','CANNOT_BUILD')}
beforeMixed=#commandCalls
executed=service:Execute('hierarchy','ctxHierarchy')
assert(executed and commandCalls[#commandCalls][2].name=='RULEUCC_Reclaim'
    and #commandCalls==beforeMixed+1,'inherit mode dispatches the shared parent builder action')

selected={makeUnit('SUBCOMMANDER','CANNOT_BUILD')}
beforeMixed=#commandCalls
beforeMixedBuilds=#buildCalls
local disabledResult,disabledReason=service:Execute('hierarchy','ctxHierarchy')
assert(not disabledResult and #commandCalls==beforeMixed and #buildCalls==beforeMixedBuilds,
    'disabled child does not inherit an action')

selected={makeUnit('EXTERNALFACTORY','MOBILE'),makeUnit('COMMAND','CANNOT_BUILD')}
local beforeMobileActions=#commandCalls
executed=service:Execute('mobile','ctxMobile')
assert(not executed and #commandCalls==beforeMobileActions and #buildCalls==beforeMixedBuilds,
    'the ACU action conflicts with the unassigned mobile factory context')

selected={makeUnit('COMMAND')}
local beforeMissing=#commandCalls
local missing, missingReason=service:Execute('missing','ctxRemoved')
assert(missing==nil and missingReason:find('ctxRemoved',1,true),'removed context link reports unavailable')
assert(#commandCalls==beforeMissing,'removed link never executes a replacement action')

local savesBeforeFailure=saveCount
failSave=true
preferences.ClaretHotbuildContexts.version=2
local beforeSaved=preferences.ClaretHotbuildContexts
local beforeCount=#service.contextModel:List()
local saveOk=service:CommitContext({id='ctxFailure',name='Failed save',rows={{context='empty',action='select_acu'}}})
assert(not saveOk and preferences.ClaretHotbuildContexts==beforeSaved and preferences.ClaretHotbuildContexts.version==2
    and not service.contextModel:Get('ctxFailure'),'failed write restores profile data')
assert(#service.contextModel:List()==beforeCount and not service.contextModel:Get('ctxFailure'),
    'failed write leaves runtime model unchanged')
failSave=false
assert(saveCount==savesBeforeFailure,'failed context write never reaches a successful SavePreferences')
assert(service.contextModel:Put({id='ctxQuick',name='Quick',rows={
    {context='empty',action='select_acu',quickRepeat='select_bombers'},
    {context='acu',action='move'}}}))
assert(service.contextModel:Put({id='ctxFallback',name='Fallback',rows={
    {context='empty',action='select_acu',fallback='select_bombers',quickRepeat='select_transport_map'}}}))
assert(service.contextModel:Put({id='ctxFallbackAbs',name='Fallback absolute',absolute=true,rows={
    {context='empty',action='select_acu',fallback='select_bombers',quickRepeat='select_transport_map'}}}))
assert(not service.contextModel:Put({id='badFallback',name='Invalid',rows={{context='acu',action='move',fallback='stop'}}}))
selected={}; simulateSelection=nil; fallbackSelection=makeUnit('AIR','BOMBER'); testNow=0
local beforeFallback=#selectCalls
assert(service:ExecuteKeyboardComposite('ctxFallback','Z'))
assert(#selectCalls==beforeFallback+3
    and selectCalls[beforeFallback+1]=='UI_SelectByCategory +inview +nearest COMMAND'
    and selectCalls[beforeFallback+2]=='UI_SelectByCategory +nearest +goto COMMAND'
    and selectCalls[#selectCalls]=='UI_SelectByCategory AIR BOMBER','fallback runs once after both ACU selection attempts miss')
testNow=0.1
assert(not service:ExecuteKeyboardComposite('ctxFallback','Z') and #selectCalls==beforeFallback+3,
    'old quick repeat does not arm after a configured fallback')
simulateSelection=makeUnit('COMMAND','CANNOT_BUILD'); selected={}; testNow=1
beforeFallback=#selectCalls
assert(service:ExecuteKeyboardComposite('ctxFallback','Z'))
assert(#selectCalls==beforeFallback+1,'found main action does not run fallback')
selected={simulateSelection}; testNow=3; beforeFallback=#selectCalls
assert(service:ExecuteAbsolute('ctxFallbackAbs','Z'))
assert(#selectCalls==beforeFallback+1,'already selected target suppresses absolute fallback')
simulateSelection=nil; selected={}; testNow=5; beforeFallback=#selectCalls
assert(service:ExecuteAbsolute('ctxFallbackAbs','Z'))
assert(#selectCalls==beforeFallback+3,'absolute fallback runs after both ACU selection attempts miss')
fallbackSelection=nil
simulateSelection=makeUnit('COMMAND','CANNOT_BUILD')
selected={}; testNow=0
assert(service:ExecuteKeyboardComposite('ctxQuick','Q'))
testNow=0.4
assert(service:ExecuteKeyboardComposite('ctxQuick','Q') and commandCalls[#commandCalls][2].name=='RULEUCC_Move',
    'legacy quick repeat never overrides the current selection context')
testNow=0.5
assert(service:ExecuteKeyboardComposite('ctxQuick','Q') and commandCalls[#commandCalls][2].name=='RULEUCC_Move',
    'quick repeat does not rearm')
selected={}; testNow=1
assert(service:ExecuteKeyboardComposite('ctxQuick','Q'))
service:QuickSelectionChanged({}); service:QuickSelectionChanged({simulateSelection})
selected={simulateSelection}; testNow=1.2
assert(service:ExecuteKeyboardComposite('ctxQuick','Q') and commandCalls[#commandCalls][2].name=='RULEUCC_Move',
    'selection change and restoration breaks the chain')
selected={}; testNow=2
assert(service:ExecuteKeyboardComposite('ctxQuick','Q'))
testNow=4
assert(service:ExecuteKeyboardComposite('ctxQuick','Q') and commandCalls[#commandCalls][2].name=='RULEUCC_Move',
    'expired window uses the normal column')
selected={}; testNow=5
assert(service:ExecuteKeyboardComposite('ctxQuick','Q'))
testNow=5.2
assert(service:ExecuteKeyboardAction('select_acu','R'))
testNow=5.3
assert(service:ExecuteKeyboardComposite('ctxQuick','Q') and commandCalls[#commandCalls][2].name=='RULEUCC_Move',
    'another Claret chord breaks the repeat chain')
selected={}; testNow=5.4
assert(service:ExecuteKeyboardComposite('ctxQuick','Q'))
testNow=5.5
assert(not Runtime.ExecuteKeyboardAction('removed_action','R'))
testNow=5.6
assert(service:ExecuteKeyboardComposite('ctxQuick','Q') and commandCalls[#commandCalls][2].name=='RULEUCC_Move',
    'an unavailable different Claret key also breaks the repeat chain')
assert(service.contextModel:Put({id='ctxAbsoluteQuick',name='Absolute quick',absolute=true,rows={
    {context='empty',action='select_acu',quickRepeat='select_bombers'}}}))
selected={}; testNow=6
assert(service:ExecuteAbsolute('ctxAbsoluteQuick','P'))
testNow=6.2
assert(service:ExecuteAbsolute('ctxAbsoluteQuick','P')
    and selectCalls[#selectCalls]=='UI_SelectByCategory +inview +nearest COMMAND',
    'absolute composite only executes its primary action')
selected={}; testNow=7
assert(service:ExecuteMappedAbsolute('ctxAbsoluteQuick','P'))
testNow=7.2
assert(service:ExecuteMappedAbsolute('ctxAbsoluteQuick','U')
    and selectCalls[#selectCalls]=='UI_SelectByCategory +inview +nearest COMMAND',
    'different physical chords assigned to one legacy action are not a quick repeat')
selected={}; testNow=8
assert(service:ExecuteKeyboardAction('select_acu_double','P'))
testNow=8.2
assert(service:ExecuteKeyboardAction('select_acu_double','U')
    and selectCalls[#selectCalls]=='UI_SelectByCategory +nearest +goto COMMAND',
    'legacy continuation retains action-ID semantics for existing aliases')
assert(service.contextModel:Put({id='ctxDouble',name='Double ACU',rows={
    {context='empty',action='select_acu_double'},{context='acu',action='move'}}}))
assert(service.model:Put({id='double',name='Double',key='',entries={},grid={buildings={},units={},context='ctxDouble'}}))
simulateSelection=makeUnit('COMMAND','CANNOT_BUILD')
selected={}; testNow=0
assert(service:Execute('double','ctxDouble') and selected[1]==simulateSelection,'first press selects ACU')
testNow=0.3
assert(service:Execute('double','ctxDouble') and commandCalls[#commandCalls][2].name=='RULEUCC_Move',
    'old ACU double action keeps its first step and yields to the ACU context on the next press')
selected={}; testNow=1
assert(service:Execute('double','ctxDouble'))
testNow=2
assert(service:Execute('double','ctxDouble') and commandCalls[#commandCalls][2].name=='RULEUCC_Move',
    'after the double-click window the individual ACU action remains available')
assert(service.contextModel:Put({id='ctxAdd',name='Add engineers',rows={
    {context='empty',action='select_engineers_t1',quickRepeat='select_engineers_t1'}}}))
assert(service.model:Put({id='add',name='Add',key='',entries={},grid={buildings={},units={},context='ctxAdd'}}))
local engineerA=makeUnit('ENGINEER','MOBILE','TECH1','CANNOT_BUILD'); engineerA.entityId=1
local engineerB=makeUnit('ENGINEER','MOBILE','TECH1','CANNOT_BUILD'); engineerB.entityId=2
local engineerC=makeUnit('ENGINEER','MOBILE','TECH1','CANNOT_BUILD'); engineerC.entityId=3
local engineerD=makeUnit('ENGINEER','MOBILE','TECH1','CANNOT_BUILD'); engineerD.entityId=4
local engineerE=makeUnit('ENGINEER','MOBILE','TECH1','CANNOT_BUILD'); engineerE.entityId=5
do
    local originalIsKeyDown=runtimeEnvironment.IsKeyDown
    runtimeEnvironment.IsKeyDown=function(key) return key=='F8' or originalIsKeyDown(key) end
    runtimeEnvironment.ForkThread=function() error('engineer selection must not start a hold thread') end
    engineerCandidates={engineerA,engineerB,engineerC}; selected={}
    assert(service:ExecuteMappedComposite('ctxAdd','F8') and #selected==1,
        'held key performs exactly one engineer selection step')
    assert(service:ExecuteMappedComposite('ctxAdd','F8') and #selected==2,
        'a subsequent press still accumulates another engineer')
    assert(service.contextModel:Put({id='ctxAbsoluteEngineers',name='Absolute engineers',absolute=true,
        rows={{context='empty',action='select_engineers_t1'}}}))
    selected={}
    assert(service:ExecuteAbsolute('ctxAbsoluteEngineers','F8') and #selected==1,
        'absolute engineer selection does not start a hold thread')
    assert(service:ExecuteAbsolute('ctxAbsoluteEngineers','F8') and #selected==2,
        'absolute engineer selection still accumulates on another press')
    runtimeEnvironment.IsKeyDown=originalIsKeyDown
    runtimeEnvironment.ForkThread=nil
end
engineerCandidates={engineerA,engineerB,engineerC,engineerD,engineerE}; selected={}; testNow=5
assert(service:Execute('add','ctxAdd') and #selected==1 and selected[1]==engineerA,'first press selects one engineer')
testNow=25
assert(service:Execute('add','ctxAdd') and #selected==2 and selected[2]==engineerB,
    'same binding adds the next engineer even after a long pause')
for press=3,5 do
    testNow=testNow+0.1
    assert(service:Execute('add','ctxAdd') and #selected==press, 'legacy accumulation adds engineer on press '..press)
end
assert(service.contextModel:Put({id='ctxQuickAdd',name='Quick add',rows={
    {context='empty',action='select_acu',quickRepeat='select_engineers_t1'}}}))
selected={}; simulateSelection=engineerA; testNow=30
assert(service:ExecuteKeyboardComposite('ctxQuickAdd','K') and #selected==1)
testNow=30.1
assert(not service:ExecuteKeyboardComposite('ctxQuickAdd','K') and #selected==1,
    'retired quick repeat does not start an engineer sequence')
selected={}
assert(service:ExecuteKeyboardComposite('ctxAdd') and selected[1]==engineerA)
assert(service:ExecuteKeyboardComposite('ctxAdd') and selected[2]==engineerB,
    'the standalone composite also adds another engineer after selection changes')
selected={}
assert(service:ExecuteMappedComposite('ctxAdd','F8') and selected[1]==engineerA)
assert(not service:ExecuteMappedComposite('ctxAdd','F9') and #selected==1,
    'a second key bound to the same composite does not inherit the first key chain')
local unrelated=makeUnit('LAND','CANNOT_BUILD'); unrelated.entityId=33
selected={unrelated}; testNow=26
assert(not service:Execute('add','ctxAdd') and #selected==1 and selected[1]==unrelated,
    'an empty-selection chain does not start on a manual unrelated selection')
do
    local mexA=makeUnit('MASSEXTRACTION','CANNOT_BUILD'); mexA.entityId=20
    local mexB=makeUnit('MASSEXTRACTION','CANNOT_BUILD'); mexB.entityId=21
    local mexC=makeUnit('MASSEXTRACTION','CANNOT_BUILD'); mexC.entityId=22
    local upgrades=0
    modules['/mods/ClaretHotbuild/modules/ContextUpgrade.lua']={
        Available=function() return true end,
        Execute=function(_,context)
            if #context.selection==0 then selected={mexA}
            else
                upgrades=upgrades+1
                selected={context.selection[1]==mexA and mexB or mexC}
            end
            return true
        end,
    }
    assert(service.contextModel:Put({id='ctxMexEmpty',name='Mex chain',rows={
        {context='empty',action='upgrade_mex_select_next'}}}))
    assert(not service.contextModel:Put({id='ctxMexNext',name='Mex',rows={
        {context='cursor',action='upgrade_mex_select_next'}}}))
    selected={}
    assert(service:ExecuteKeyboardComposite('ctxMexEmpty') and selected[1]==mexA and upgrades==0,
        'the empty tile starts by selecting an extractor without upgrading it')
    testNow=testNow+10
    assert(service:ExecuteKeyboardComposite('ctxMexEmpty') and selected[1]==mexB and upgrades==1)
    assert(service:ExecuteKeyboardComposite('ctxMexEmpty') and selected[1]==mexC and upgrades==2,
        'following presses continue in the extractor selection without a time window')
    selected={mexA}
    assert(not service:ExecuteKeyboardComposite('ctxMexEmpty') and upgrades==2,
        'manually changing selection ends the extractor chain')
end
local cursorEligible=true
local cursorCalls=0
local cursorLateReject,cursorChecks=false,0
modules['/mods/ClaretHotbuild/modules/ContextUpgrade.lua']={
    Available=function()
        cursorChecks=cursorChecks+1
        if cursorLateReject and cursorChecks>1 then return false end
        return cursorEligible
    end,
    Execute=function() cursorCalls=cursorCalls+1; return true end,
}
assert(service.contextModel:Put({id='cursor_priority',name='Cursor',rows={
    {context='cursor',action='upgrade_structure_under_cursor'},
    {context='empty',action='select_acu_double'}, {context='acu',action='select_acu_double'},
}}))
selected={}; simulateSelection=makeUnit('COMMAND','CANNOT_BUILD'); testNow=58
cursorEligible=false
assert(service:ExecuteKeyboardComposite('cursor_priority') and selected[1]==simulateSelection,
    'invalid rollover falls through to the ordinary empty-selection action')
cursorEligible=true
local beforeCursorRepeat=#selectCalls
assert(service:ExecuteKeyboardComposite('cursor_priority') and cursorCalls==1 and #selected==1
    and #selectCalls==beforeCursorRepeat,
    'valid cursor has priority over the selection action and clears its pending continuation')
cursorEligible=false
assert(service:ExecuteKeyboardComposite('cursor_priority')
    and selectCalls[#selectCalls]=='UI_SelectByCategory +nearest COMMAND',
    'after an invalid rollover the changed selection uses ordinary context without stale continuation')

-- A valid cursor binding also precedes a buildable Hotbuild structure.
assert(service.model:Put({id='cursor_build_priority',name='Cursor vs build',key='',
    entries={{kind='blueprint',id='ueb1101'}},grid={buildings={},units={},context='cursor_priority'}}))
selected={makeUnit('ENGINEER')}; simulateSelection=nil; cursorEligible=true
local buildsBeforeCursor=#buildCalls
local commandsBeforeCursor=#commandCalls
assert(service:Execute('cursor_build_priority','cursor_priority') and cursorCalls==2
    and #buildCalls==buildsBeforeCursor and #commandCalls==commandsBeforeCursor
    and #selected==1 and selected[1]:IsInCategory('ENGINEER'),
    'valid cursor has priority over build placement and preserves the engineer selection')
cursorEligible=false; selected={makeUnit('ENGINEER')}
local commandsBeforeFallback=#commandCalls
assert(service:Execute('cursor_build_priority','cursor_priority') and #commandCalls==commandsBeforeFallback+1
    and commandCalls[#commandCalls][1]=='build' and commandCalls[#commandCalls][2].name=='ueb1101',
    'the same buildable preset proceeds through the ordinary builder path when rollover is invalid')
cursorEligible=true; cursorLateReject=true; cursorChecks=0
selected={makeUnit('ENGINEER')}
commandsBeforeFallback=#commandCalls
local cursorBeforeLate=cursorCalls
assert(not service:Execute('cursor_build_priority','cursor_priority')
 and #commandCalls==commandsBeforeFallback and cursorCalls==cursorBeforeLate,
 'a cursor action claimed before a late rejection does not run a build fallback')
cursorLateReject=false

-- Factory cycle continuation is accepted after the first press selects a factory.
assert(service.contextModel:Put({id='cycle_factory',name='Factory cycle',rows={{context='empty',action='cycle_idle_factories'}}}))
cycleFactory=makeUnit('FACTORY'); cycleFactory.entityId=98765
selected={}; testNow=59
assert(service:ExecuteKeyboardComposite('cycle_factory') and selected[1]==cycleFactory
    and selectCalls[#selectCalls]=='UI_Lua import("/lua/keymap/misckeyactions.lua").CycleIdleFactories()',
    'first factory cycle press selects an idle factory')
local cycleCallsBefore=#selectCalls
assert(service:ExecuteKeyboardComposite('cycle_factory') and selected[1]==cycleFactory
    and #selectCalls==cycleCallsBefore+1
    and selectCalls[#selectCalls]=='UI_Lua import("/lua/keymap/misckeyactions.lua").CycleIdleFactories()',
    'factory cycle repeats after its first press changes selection to a factory')
assert(service:ExecuteKeyboardComposite('cycle_factory') and #selectCalls==cycleCallsBefore+2,
    'factory cycling remains armed after the second press')
cycleFactory=nil
selected={}; simulateSelection=makeUnit('COMMAND','CANNOT_BUILD'); testNow=60
assert(service:ExecuteKeyboardComposite('ctxDouble') and selected[1]==simulateSelection,
    'direct non-absolute composite executes its empty-context row')
testNow=60.3
assert(service:ExecuteKeyboardComposite('ctxDouble') and commandCalls[#commandCalls][2].name=='RULEUCC_Move',
    'direct composite dispatches the changed ACU context on the next press')
selected={}; testNow=61
assert(service:ExecuteKeyboardAction('select_acu_double') and selected[1]==simulateSelection,
    'standalone individual action executes under an empty selection')
testNow=61.3
assert(service:ExecuteKeyboardAction('select_acu_double') and selectCalls[#selectCalls]=='UI_SelectByCategory +nearest +goto COMMAND',
    'standalone action preserves double-press continuation after selection changes')
do
    local fighter=makeUnit('MOBILE','AIR','HIGHALTAIR','ANTIAIR')
    local bomber=makeUnit('MOBILE','AIR','HIGHALTAIR','ANTIAIR','BOMBER','GROUNDATTACK')
    local gunship=makeUnit('MOBILE','AIR','GROUNDATTACK')
    local transport=makeUnit('MOBILE','AIR','TRANSPORTATION')
    local stinger=makeUnit('MOBILE','AIR','TRANSPORTATION','GROUNDATTACK')
    assert(service.contextActions.Classify({stinger})=='gunship')
    local scout=makeUnit('MOBILE','AIR','INTELLIGENCE')
    for kind,aircraft in pairs({fighter=fighter,bomber=bomber,gunship=gunship,transport=transport,scout=scout}) do
        assert(service.contextActions.Classify({aircraft})==kind)
    end

    assert(service.contextModel:Put({id='air_inheritance',name='Air inheritance',rows={
        {context='units',action='move'}, {context='air',mode='own',action='move'},
        {context='bomber',mode='own',action='stop'},
        {context='transport',action='stop'}, {context='scout',mode='disabled'},
    }}))
    selected={fighter,gunship}
    local before=#commandCalls
    assert(service:ExecuteKeyboardComposite('air_inheritance') and #commandCalls==before+1
        and commandCalls[#commandCalls][2].name=='RULEUCC_Move')
    selected={bomber,transport}
    assert(service:ExecuteKeyboardComposite('air_inheritance') and #commandCalls==before+2
        and commandCalls[#commandCalls][1]=='stop')
    selected={fighter,scout}
    assert(not service:ExecuteKeyboardComposite('air_inheritance') and #commandCalls==before+2)

    assert(service.contextModel:Put({id='air_generic',name='Generic Air',rows={{context='air',action='move'}}}))
    selected={fighter,bomber,gunship,transport,scout}
    assert(service:ExecuteKeyboardComposite('air_generic') and #commandCalls==before+3
        and commandCalls[#commandCalls][2].name=='RULEUCC_Move')

    assert(service.contextModel:Put({id='air_legacy_units',name='Legacy Units',rows={{context='units',action='move'}}}))
    selected={bomber}
    assert(service:ExecuteKeyboardComposite('air_legacy_units') and #commandCalls==before+4)
    selected={transport,scout}
    assert(not service:ExecuteKeyboardComposite('air_legacy_units') and #commandCalls==before+4)
end
do
    local fighter=makeUnit('MOBILE','AIR','HIGHALTAIR','ANTIAIR')
    local bomber=makeUnit('MOBILE','AIR','BOMBER')
    local gunship=makeUnit('MOBILE','AIR','GROUNDATTACK')
    local stinger=makeUnit('MOBILE','AIR','GROUNDATTACK','TRANSPORTATION')
    local scout=makeUnit('MOBILE','AIR','INTELLIGENCE')
    local land=makeUnit('MOBILE','LAND')
    local sacu=makeUnit('MOBILE','LAND','SUBCOMMANDER','ENGINEER')
    local ship=makeUnit('MOBILE','NAVAL')
    local cases={
        {'air','select_air_army_map','select_air_army_screen','+excludeengineers AIR MOBILE',{fighter,bomber,gunship,stinger,scout}},
        {'fighter','select_fighters','select_fighters_screen','AIR HIGHALTAIR ANTIAIR -BOMBER -EXPERIMENTAL',{fighter}},
        {'bomber','select_bombers','select_bombers_screen','AIR BOMBER',{bomber}},
        {'gunship','select_gunships','select_gunships_screen','AIR GROUNDATTACK',{gunship,stinger},'transport'},
        {'scout','select_all_scouts','select_scouts_screen','AIR INTELLIGENCE',{scout}},
        {'transport','select_transport_map','select_transport_screen','AIR TRANSPORTATION',{stinger}},
        {'land','select_land_army_map','select_land_army_screen','LAND MOBILE',{land,sacu},'sacu'},
        {'navy','select_naval_army_map','select_naval_army_screen','MOBILE NAVAL',{ship}},
    }
    for _,case in ipairs(cases) do
        for variant=2,3 do
            local kind,id,units=case[1],case[variant],case[5]
            local screen=variant==3
            local expected=(screen and '+inview ' or '')..case[4]
            local rows={{context='empty',action=id},{context=kind,action=id}}
            if case[6] then rows[#rows+1]={context=case[6],action=id} end
            assert(service.contextModel:Put({id='refresh_selection',name='Refresh',selectionOverride=screen,rows=rows}),
                id..' can be assigned both with and without a selection')
            local presses,subQueries=0,0
            local reinforcement=setmetatable({categories=units[1].categories,entityId=124},getmetatable(units[1]))
            commandModule.selectFixture=function(category)
                if kind=='land' and category==(screen and '+inview ' or '')..'SUBCOMMANDER' then
                    subQueries=subQueries+1
                    assert(subQueries==presses,'one supplemental SACU query per land selection')
                    selected={sacu}
                    return
                end
                presses=presses+1
                assert(category==expected and #selected==(presses==1 and 0 or #units),
                    id..' uses the correct range without clearing the current selection on the second press')
                selected={}
                -- The primary land query can omit SACUs or overlap the supplemental query.
                for _,unit in ipairs(units) do
                    if unit~=sacu or presses==2 then selected[#selected+1]=unit end
                end
                if presses==2 then selected[#selected+1]=reinforcement end
            end
            selected={}
            assert(service:ExecuteKeyboardComposite('refresh_selection') and #selected==#units
                and (kind~='land' or selected[2]==sacu),
                id..' initially selects the group')
            assert(service:ExecuteKeyboardComposite('refresh_selection') and presses==2
                and #selected==#units+1 and selected[#selected]==reinforcement,
                id..' refreshes the group on the next press')
            if kind=='land' then
                assert(subQueries==2 and selected[2]==sacu,'merge both ranges without duplicate SACUs')
            end
            commandModule.selectFixture=nil
        end
    end
end
do
    local fighter=makeUnit('MOBILE','AIR','HIGHALTAIR','ANTIAIR')
    local bomber=makeUnit('MOBILE','AIR','BOMBER')
    local previousMode=commandMode
    commandMode={false,false}
    assert(service.contextModel:Put({id='select_override',name='Fighters',selectionOverride=true,rows={
        {context='empty',action='select_fighters'}, {context='cursor',action='upgrade_structure_under_cursor'},
        {context='fighter',action='stop'},
    }}))
    assert(service.contextModel:Put({id='legacy_override',name='Legacy override',deselectAfterOrder=true,
        rows={{context='empty',action='select_bombers'}}}))
    local legacy=service.contextModel:Get('legacy_override')
    assert(legacy.selectionOverride and legacy.deselectAfterOrder==nil,'old checkbox migrates to selection override')

    commandModule.fighterSelection=fighter
    fallbackSelection=bomber
    cursorEligible=true
    local beforeCursor,beforeCommands=cursorCalls,#commandCalls
    selected={bomber}
    assert(service:ExecuteKeyboardComposite('select_override') and selected[1]==fighter
        and cursorCalls==beforeCursor and #commandCalls==beforeCommands)
    local beforeSelect=#selectCalls
    assert(service:ExecuteKeyboardComposite('select_override') and selected[1]==fighter
        and #selectCalls==beforeSelect and #commandCalls==beforeCommands+1
        and commandCalls[#commandCalls][1]=='stop' and cursorCalls==beforeCursor,
        'matching fighters use their own context without rerunning the selector or cursor action')
    assert(service:ExecuteKeyboardComposite('legacy_override') and selected[1]==bomber)
    assert(service:Execute('acu','select_override') and selected[1]==fighter and cursorCalls==beforeCursor,
        'a composite linked to a build preset also runs selection override before cursor and construction')
    selected={bomber}
    commandModule.fighterSelection=nil
    assert(not service:ExecuteKeyboardComposite('select_override') and selected[1]==bomber,
        'a selector with no targets restores the original selection')
    local restoredThroughLock, markerUpdates, selectedToggles, hoverToggles
    service.selectionLock={
        Restore=function(_,units) restoredThroughLock=units; selected=units end,
        Toggle=function() selectedToggles=(selectedToggles or 0)+1; return true end,
        ToggleHovered=function() hoverToggles=(hoverToggles or 0)+1; return true end,
    }
    service.selectionLockView={Wake=function() markerUpdates=true end}
    assert(not service:ExecuteKeyboardComposite('select_override') and restoredThroughLock==selected
        and selected[1]==bomber,'failed-selector restore uses the narrow selection-lock bypass')
    assert(service:ExecuteKeyboardAction('claret_selection_lock') and markerUpdates and selectedToggles==1 and not hoverToggles,
        'standalone lock keyboard action toggles the controller and wakes the marker updater')
    markerUpdates=false
    assert(service:ExecuteKeyboardAction('claret_selection_lock_hover') and markerUpdates and hoverToggles==1 and selectedToggles==1,
        'hover lock action toggles the controller and wakes the marker updater')
    service.selectionLock,service.selectionLockView=nil,nil
    assert(not service:ExecuteKeyboardAction('claret_selection_lock'),'gated lock action is inert without a controller')
    commandMode={false,false}
    commandModule.fighterSelection=fighter
    assert(service.contextModel:Put({id='fighter_order',name='Fighter move',selectionOverride=true,rows={
        {context='empty',action='select_fighters'}, {context='fighter',action='move'},
    }}))
    assert(service.contextModel:Put({id='bomber_order',name='Bomber attack',selectionOverride=true,rows={
        {context='empty',action='select_bombers'}, {context='bomber',action='attack'},
    }}))
    assert(service:ExecuteKeyboardComposite('fighter_order') and selected[1]==fighter and not commandMode[1],
        'without an active order the first press only selects fighters')
    assert(service:ExecuteKeyboardComposite('fighter_order') and commandMode[2].name=='RULEUCC_Move')
    local outgoingMove=commandMode[2]
    local markedMove
    commandModule.controlDown=true
    commandModule.onEnd=function(data)
        if data and data.name=='RULEUCC_Move' then markedMove=data.claretHotbuildReplacingMove end
    end
    assert(service:ExecuteKeyboardComposite('bomber_order') and selected[1]==bomber
        and commandMode[2].name=='RULEUCC_Attack'
        and markedMove and outgoingMove.claretHotbuildReplacingMove==nil,
        'Ctrl receives the marker only during explicit replacement of Move')
    assert(service:ExecuteKeyboardComposite('fighter_order') and selected[1]==fighter)
    local retainedMove=commandMode[2]
    fallbackSelection=nil
    assert(not service:ExecuteKeyboardComposite('bomber_order') and selected[1]==fighter
        and commandMode[2]==retainedMove and retainedMove.claretHotbuildReplacingMove==nil,
        'a failed group switch restores the Move cursor and removes the marker')
    fallbackSelection=bomber
    commandModule.controlDown=false
    commandModule.onEnd=nil
    commandModule.endOnDeselect=true
    assert(service:ExecuteKeyboardComposite('bomber_order') and selected[1]==bomber
        and commandMode[2].name=='RULEUCC_Attack',
        'switching replaces Move with Attack ground even if selection clears the old mode')
    commandModule.endOnDeselect=false
    assert(service:ExecuteKeyboardComposite('fighter_order') and selected[1]==fighter
        and commandMode[2].name=='RULEUCC_Move',
        'switching back replaces Attack ground with Move')
    local preservedMove=commandMode[2]
    commandModule.controlDown=true
    assert(service:ExecuteKeyboardComposite('legacy_override') and selected[1]==bomber
        and commandMode[2]==preservedMove,
        'switching selection without a replacement preserves Move while Ctrl is held')
    commandModule.controlDown=false
    assert(service:ExecuteKeyboardComposite('bomber_order') and commandMode[2].name=='RULEUCC_Attack',
        'a bound context action explicitly replaces the preserved Move')
    commandModule.endOnDeselect=true
    assert(service:ExecuteKeyboardComposite('fighter_order') and commandMode[2].name=='RULEUCC_Move')
    assert(service:ExecuteKeyboardComposite('bomber_order') and commandMode[2].name=='RULEUCC_Attack')
    local preservedAttack=commandMode[2]
    commandModule.fighterSelection=fighter
    assert(service.contextModel:Put({id='fighter_select_only',name='Fighter selection',selectionOverride=true,
        rows={{context='empty',action='select_fighters'}}}))
    assert(service:ExecuteKeyboardComposite('fighter_select_only') and selected[1]==fighter
        and commandMode[2]==preservedAttack,
        'selection changes that end another order restore it when no replacement is assigned')
    commandModule.endOnDeselect=false
    commandMode=previousMode
    commandModule.fighterSelection=nil
    fallbackSelection=nil
    cursorEligible=false
end
-- Mixed-context arbitration runs before either command or preset dispatch.
assert(service.contextModel:Put({id='phase1',name='Phase 1',rows={
    {context='units',action='move'}, {context='air',mode='own',action='stop'},
    {context='engineer',mode='own',action='reclaim'}, {context='other',action='stop'},
}}))
assert(service.model:Put({id='phase1_preset',name='Phase 1 preset',key='',entries={{kind='blueprint',id='ueb1101'}},
    grid={buildings={},units={},context='phase1'}}))
selected={makeUnit('MOBILE','LAND'),makeUnit('ENGINEER')}
local phaseCommands=#commandCalls
local phaseResult,phaseMessage=service:Execute('phase1_preset','phase1')
assert(not phaseResult and #commandCalls==phaseCommands,
    'different group actions block both the composite command and an eligible preset')
selected={makeUnit('MOBILE','LAND'),makeUnit('MOBILE','AIR')}
phaseCommands=#commandCalls
assert(not service:ExecuteKeyboardComposite('phase1') and #commandCalls==phaseCommands,
    'different selected unit child actions consume the key')
assert(service.contextModel:Put({id='phase1_same',name='Matching siblings',rows={
    {context='units',action='move'}, {context='air',mode='own',action='move'},
}}))
assert(service:ExecuteKeyboardComposite('phase1_same') and #commandCalls==phaseCommands+1,
    'matching sibling actions execute once')
assert(service.contextModel:Put({id='phase1_disabled',name='Disabled sibling',rows={
    {context='land',mode='own',action='move'}, {context='air',mode='disabled'},
}}))
phaseCommands=#commandCalls
assert(not service:ExecuteKeyboardComposite('phase1_disabled') and #commandCalls==phaseCommands,
    'disabled sibling conflicts with an assigned sibling')
assert(service.contextModel:Put({id='phase1_legacy',name='Legacy fallback',rows={{context='other',action='move'}}}))
selected={makeUnit('MOBILE','LAND')}
phaseCommands=#commandCalls
assert(service:ExecuteKeyboardComposite('phase1_legacy') and #commandCalls==phaseCommands+1,
    'empty Units group falls back to legacy Other')
do
    local engineer=makeUnit('ENGINEER','MOBILE','LAND')
    local tank=makeUnit('MOBILE','LAND')
    assert(service.contextActions.MatchesContext({engineer},'engineer')
        and not service.contextActions.MatchesContext({engineer},'land'),
        'FAF LAND does not make an engineer part of the Hotbuild land context')
    assert(service.contextModel:Put({id='consensus_stop',name='Stop',rows={
        {context='builder',action='stop'}, {context='land',action='stop'},
    }}))
    local mml=makeUnit('MOBILE','LAND','SILO','TECH2')
    selected={engineer,tank,mml}
    local before=#commandCalls
    assert(service:ExecuteKeyboardComposite('consensus_stop') and #commandCalls==before+1
        and commandCalls[#commandCalls][1]=='stop'
        and commandCalls[#commandCalls][2][1]==engineer and commandCalls[#commandCalls][2][2]==tank
        and commandCalls[#commandCalls][2][3]==mml,
        'same action reaches FAF once with the entire selection')
    assert(service.contextModel:Put({id='consensus_unavailable',name='Load unavailable',rows={
        {context='land',action='discharge'}, {context='engineer',action='stop'},
    }}))
    assert(not service:ExecuteKeyboardComposite('consensus_unavailable') and #commandCalls==before+1)
end
do
    selected={makeUnit('MOBILE','LAND'),makeUnit('MOBILE','AIR','TRANSPORTATION')}
    local before=#selectCalls
    assert(not service:ExecuteKeyboardComposite('ctxLegacyLoad') and #selectCalls==before,
        'a retired composite load cannot issue the native call')
    assert(service:ExecuteKeyboardAction('load_transports') and #selectCalls==before+1,
        'ordinary keyboard transport loading is still available')
    local cargo,transport=selected[1],selected[2]
    assert(service.contextModel:Put({id='transport_load',name='Load',rows={
        {context='transport',action='load_transports'},
    }}))
    assert(service:ExecuteKeyboardComposite('transport_load') and #selectCalls==before+2
        and selectCalls[#selectCalls]:find('LoadIntoTransports(false)',1,true),
        'the Transport row loads the combined selection once with unassigned cargo')
    selected={transport}
    assert(not service:ExecuteKeyboardComposite('transport_load') and #selectCalls==before+2,
        'a transport without cargo does not issue the load action')
    selected={cargo,transport}
    assert(service.contextModel:Put({id='transport_conflict',name='Conflict',rows={
        {context='transport',action='load_transports'}, {context='land',action='move'},
    }}))
    assert(not service:ExecuteKeyboardComposite('transport_conflict') and #selectCalls==before+2,
        'an explicit cargo action conflicts with loading')
end
-- Per-chord pairs own both slots and dispatch independently of grid.context metadata.
do
    assert(service:Commit({id='factory_asf_build',name='Factory',key='',entries={{kind='blueprint',id='ueb0101'}}}))
    assert(service:CommitContext({id='factory_asf_action',name='ASF',selectionOverride=true,keepBuilders=true,rows={
        {context='empty',action='select_fighters'}, {context='air',action='move'},
    }}))
    assert(service.keyboardBindings:Set({kind='preset',id='factory_asf_build'},'W',{}))
    assert(service.keyboardBindings:Set({kind='composite',id='factory_asf_action'},'W',{}))
    assert(table.concat(service.keyboardBindings:PresetKeys().factory_asf_build,',')=='W',
        'the overview includes the preset side of a paired key once')
    local fighter=makeUnit('MOBILE','AIR','HIGHALTAIR','ANTIAIR')
    commandModule.fighterSelection=fighter
    for _,category in ipairs({'COMMAND','SUBCOMMANDER','ENGINEER'}) do
        local builder=makeUnit(category,'MOBILE','LAND')
        selected={builder}
        local beforeCommands,beforeSelects=#commandCalls,#selectCalls
        assert(service:ExecuteKeyboardPair('W') and #commandCalls==beforeCommands+1
            and commandMode[1]=='build' and commandMode[2].name=='ueb0101'
            and #selectCalls==beforeSelects and selected[1]==builder,
            category..' opens factory placement before the paired fighter selector')
    end
    selected={makeUnit('ENGINEER','MOBILE','LAND','CANNOT_BUILD')}
    commandMode={false,false}
    local builder=selected[1]
    assert(not service:ExecuteKeyboardPair('W') and selected[1]==builder,
        'the Builders exception protects the selection even if the preset is unavailable')
    assert(not service:ExecuteKeyboardComposite('factory_asf_action') and selected[1]==builder,
        'the same exception applies to a standalone multifunction assignment')
    local escort=makeUnit('MOBILE','LAND')
    selected={escort,builder}
    assert(not service:ExecuteKeyboardComposite('factory_asf_action')
        and selected[1]==escort and selected[2]==builder,
        'a mixed selection containing a builder is kept intact')
    selected={makeUnit('MOBILE','LAND')}
    assert(service:ExecuteKeyboardPair('W') and selected[1]==fighter,
        'fighter selection still runs with a non-builder selected')
    assert(service:ExecuteKeyboardPair('W') and commandMode[2].name=='RULEUCC_Move',
        'the inherited air action still runs on selected fighters')
    local binding=service.contextModel:Get('factory_asf_action')
    binding.keepBuilders=nil
    assert(service:CommitContext(binding))
    commandMode={false,false}
    selected={makeUnit('COMMAND','MOBILE','LAND')}
    assert(service:ExecuteKeyboardPair('W') and selected[1]==fighter and not commandMode[1],
        'with the exception off, the ordinary selection override replaces a build-capable selection')
    commandModule.fighterSelection=nil
    assert(service.keyboardBindings:Clear({kind='composite',id='factory_asf_action'},'W',{}))
    assert(service.keyboardBindings:Clear({kind='preset',id='factory_asf_build'},'W',{}))
end
selected={makeUnit('COMMAND','CANNOT_BUILD')}
local pairCommands=#commandCalls
assert(service:ExecuteKeyboardPair('F1') and commandCalls[#commandCalls][2].name=='RULEUCC_Move',
    'first migrated key dispatches its own composite')
selected={makeUnit('ENGINEER','CANNOT_BUILD')}
assert(service:ExecuteKeyboardPair('Alt-F2') and commandCalls[#commandCalls][2].name=='RULEUCC_Reclaim',
    'second migrated key dispatches a different composite')
local acuPreset=service.model:Get('acu')
acuPreset.grid.context='ctxEngineer' -- Deliberately disagrees with migrated F1 pair.
pairCommands=#commandCalls
selected={makeUnit('COMMAND','CANNOT_BUILD')}
assert(service:ExecuteKeyboardPair('F1') and commandCalls[#commandCalls][2].name=='RULEUCC_Move'
    and #commandCalls==pairCommands+1,'pair dispatch ignores preset grid.context after migration')

assert(service:CommitContext({id='pair_empty',name='Pair empty',rows={{context='empty',action='select_acu'}}}))
assert(service:CommitContext({id='pair_other',name='Pair other',rows={{context='empty',action='select_engineers_t1'}}}))
assert(service:Commit({id='pair_preset',name='Pair preset',key='',entries={{kind='blueprint',id='ueb1101'}}}))
assert(service:Commit({id='pair_preset_2',name='Pair preset 2',key='',entries={{kind='blueprint',id='ueb1101'}}}))
local pairPreset={kind='preset',id='pair_preset'}
local pairComposite={kind='composite',id='pair_empty'}
do
local hoverLock={kind='action',id='claret_selection_lock_hover'}
local originalAvailability=service.SelectionLockAvailability
service.SelectionLockAvailability=function() return true end
assert(#service.keyboardBindings:KeysFor(hoverLock)==0, 'hover lock has no default assignment')
assert(service.keyboardBindings:Set(hoverLock,'F10',{ctrl=true,alt=true}), 'hover lock can be assigned separately')
assert(not service.keyboardBindings:Set(pairPreset,'F10',{ctrl=true,alt=true}),
    'a preset cannot be paired with the hover lock')
assert(service.keyboardBindings:Set(pairPreset,'F11',{ctrl=true,alt=true}), 'preset can be assigned independently')
assert(not service.keyboardBindings:Set(hoverLock,'F11',{ctrl=true,alt=true}),
    'hover lock cannot be paired with an existing preset')
assert(service.keyboardBindings:Clear(hoverLock,'F10',{ctrl=true,alt=true}))
assert(service.keyboardBindings:Clear(pairPreset,'F11',{ctrl=true,alt=true}))
service.SelectionLockAvailability=originalAvailability
end
assert(service.keyboardBindings:Set(pairPreset,'Z',{}),'preset slot can be assigned to an unoccupied chord')
assert(service.keyboardBindings:Set(pairComposite,'Z',{}),'compatible composite fills the other slot without confirmation')
local chordPair=preferences.ClaretHotbuildKeyboard.assignments.Z
assert(chordPair.preset=='pair_preset' and chordPair.composite=='pair_empty'
    and preferences.UserKeyMap.Z=='ClaretHotkeyPair_'..encoded('Z'),
    'pair slots share a generated pair action mapping')
assert(service.keyboardBindings:Set({kind='composite',id='pair_other'},'Z',{}),
    'setting an occupied slot replaces that slot without confirmation')
chordPair=preferences.ClaretHotbuildKeyboard.assignments.Z
assert(chordPair.composite=='pair_other' and chordPair.preset=='pair_preset',
    'replacing the composite preserves the preset slot')
do
local replacementPreset={kind='preset',id='pair_preset_2'}
local canReplace,_,replacementReceipt=service.keyboardBindings:Validate(replacementPreset,'Z',{})
assert(not canReplace and replacementReceipt and replacementReceipt.kind=='conflict',
    'changing the occupied construction slot needs explicit consent')
assert(not service.keyboardBindings:Set(replacementPreset,'Z',{}),'unconfirmed replacement must not save')
assert(service.keyboardBindings:Set(replacementPreset,'Z',{},replacementReceipt.id),
    'confirmed replacement changes only construction slot')
end
assert(preferences.ClaretHotbuildKeyboard.assignments.Z.preset=='pair_preset_2'
    and preferences.ClaretHotbuildKeyboard.assignments.Z.composite=='pair_other',
    'replacing the preset preserves the composite slot')
assert(service.keyboardBindings:Clear({kind='preset',id='pair_preset_2'},'Z',{}),
    'preset slot can be cleared independently')
assert(preferences.ClaretHotbuildKeyboard.assignments.Z.preset==nil
    and preferences.ClaretHotbuildKeyboard.assignments.Z.composite=='pair_other',
    'clearing preset leaves the composite slot intact')
assert(service.keyboardBindings:Set(pairPreset,'Z',{}),'preset slot can be re-added independently')
assert(service.keyboardBindings:Set(pairPreset,'Y',{}),
    'one preset can be assigned to a second chord')
assert(service.keyboardBindings:Set(pairComposite,'Y',{}),
    'the same preset can use a different composite on its second chord')
assert(preferences.ClaretHotbuildKeyboard.assignments.Y.preset=='pair_preset'
    and preferences.ClaretHotbuildKeyboard.assignments.Y.composite=='pair_empty'
    and preferences.ClaretHotbuildKeyboard.assignments.Z.composite=='pair_other',
    'one preset retains per-key composite choices across two chords')
assert(service.keyboardBindings:Set(pairPreset,'X',{}),'preset can share a chord with a direct action')
assert(service.keyboardBindings:Set({kind='action',id='select_scout'},'X',{}),
    'direct action fills the additional pair slot')
local actionPair=preferences.ClaretHotbuildKeyboard.assignments.X
assert(actionPair.preset=='pair_preset' and actionPair.action=='select_scout'
    and preferences.UserKeyMap.X=='ClaretHotkeyPair_'..encoded('X'),
    'preset and direct action are preserved in the same per-key profile entry')
local previousSelects,previousCommands=#selectCalls,#commandCalls
selected={makeUnit('MOBILE','LAND'),makeUnit('ENGINEER')}
assert(service:ExecuteKeyboardPair('X') and #commandCalls==previousCommands+1
    and #selectCalls==previousSelects,
    'a buildable preset takes priority when ordinary builders are mixed with units')
selected={makeUnit('ENGINEER','CANNOT_BUILD'),makeUnit('MOBILE','LAND')}
previousSelects=#selectCalls
assert(service:ExecuteKeyboardPair('X') and #selectCalls==previousSelects+1,
    'direct action runs when no ordinary builder can build the paired preset')
local doubleChoices=service.keyboardBindings:GetDoubleChoices('select_scout')
do
    local loadChord='Ctrl-Alt-J'
    local loadModifiers={ctrl=true,alt=true}
    assert(service.keyboardBindings:Set({kind='action',id='select_transport_nearest'},'J',loadModifiers))
    assert(service.keyboardBindings:SetDoubleForKey('J',loadModifiers,'select_transport_nearest','load_transports'))
    for _, kind in ipairs({'ENGINEER','SUBCOMMANDER','COMMAND'}) do
        selected={makeUnit(kind,'MOBILE','LAND'),makeUnit('TRANSPORTATION','MOBILE','AIR')}
        assert(service:ExecuteKeyboardAction('select_transport_nearest',loadChord)
            and selectCalls[#selectCalls]:find('LoadIntoTransports(false)',1,true),
            'the standalone double action dispatches loading with selected '..kind..' and transport')
    end
    assert(service.keyboardBindings:Set(pairPreset,'J',loadModifiers))
    selected={makeUnit('ENGINEER','MOBILE','LAND','CANNOT_BUILD'),makeUnit('TRANSPORTATION','MOBILE','AIR')}
    assert(service:ExecuteKeyboardPair(loadChord)
        and selectCalls[#selectCalls]:find('LoadIntoTransports(false)',1,true),
        'the same double action dispatches when paired with an inapplicable preset')
    local selects,commands,builds=table.getn(selectCalls),table.getn(commandCalls),table.getn(buildCalls)
    keyCaptureActive=true
    assert(Runtime.ExecuteKeyboardPair(loadChord)==false,'key capture blocks the paired transport action')
    assert(not service:ExecuteKeyboardPair(loadChord) and not Runtime.ExecuteFactoryShift(loadChord,'NativeShiftAction'),
        'capture also blocks direct pair execution and the native Shift fallback')
    keyCaptureActive=false
    service.active=false
    assert(Runtime.ExecuteKeyboardPair(loadChord)==false,'an inactive service blocks the paired transport action')
    service.active=true
    service.isReplay=true
    assert(not Runtime.ExecuteKeyboardPair(loadChord) and not service:ExecuteKeyboardPair(loadChord),
        'replay blocks both public and direct dispatch')
    service.isReplay=false
    assert(table.getn(selectCalls)==selects and table.getn(commandCalls)==commands and table.getn(buildCalls)==builds,
        'no blocked press dispatches a selection, command or build')
    assert(Runtime.ExecuteKeyboardPair(loadChord) and table.getn(selectCalls)==selects+1
        and selectCalls[selects+1]:find('LoadIntoTransports(false)',1,true),
        'the public pair entry point resumes transport loading after both guards are lifted')
    local offered={}
    for _,choice in ipairs(service.keyboardBindings:GetChoices().actions) do offered[choice.ref.id]=true end
    assert(offered.ping_marker and offered.ping_alert and offered.ping_move and offered.ping_attack,
        'all native map communication actions are offered for keyboard assignment')
    assert(offered.toggle_all, 'the keyboard offers the consolidated toggle')
    assert(not offered.remove_queue and service.contextActions.Get('remove_queue').obsolete,
        'retired queue removal remains identifiable without being offered for assignment')
    for _,duplicate in ipairs({'shield','stealth','toggle_production','toggle_intel','toggle_jamming','toggle_cloak'}) do
        assert(not offered[duplicate], 'individual toggle is hidden from new assignments: '..duplicate)
    end
end

do
    local mods={ctrl=true,alt=true}
    local factory=makeUnit('FACTORY','STRUCTURE')
    local carrier=makeUnit('EXTERNALFACTORY','MOBILE','NAVAL')
    carrier.entityId=124
    local ordinary=makeUnit('MOBILE','LAND')
    ordinary.entityId=125
    for _,pair in ipairs({{'K','stop','soft_stop'},{'L','soft_stop','stop'}}) do
        local key,first,second=pair[1],pair[2],pair[3]
        local choices=service:GetDoubleChoices(first)
        assert(#choices==1 and choices[1].id==second,'stop actions offer each other in both directions')
        assert(service:SetKeyboardAssignment({kind='action',id=first},key,mods),'the first stop action is assignable')
        assert(service:SetDoubleForKey(key,mods,first,second),'the opposite stop action is assignable as a double press')
        local chord='Ctrl-Alt-'..key
        local script=engineKeyMap[chord].action:gsub('^UI_Lua ', '')
        local press=assert(load(script,'stop binding','t',runtimeEnvironment), 'the stop binding has a valid engine action')
        local function expectStop(expected)
            local before=#commandCalls
            press()
            local call=commandCalls[before+1]
            assert(#commandCalls==before+1 and call[1]==expected and #call[2]==#selected
                and call[2][1]==selected[1],first..' should issue '..expected..' to the current selection')
            testNow=testNow+0.1
        end
        selected={ordinary}; expectStop('stop'); expectStop('stop')
        selected={factory,ordinary}; expectStop('stop')
        selected={factory}; expectStop('soft_stop'); expectStop('stop'); expectStop('soft_stop')
        selected={carrier}; expectStop('soft_stop'); expectStop('stop'); expectStop('soft_stop')
        testNow=testNow+2; expectStop('soft_stop'); expectStop('stop')
        -- All completed FAF 3841 support factories have FACTORY,
        -- STRUCTURE, SHOWQUEUE and CONSTRUCTION. A stop pair must keep the
        -- exact original producers, including a transiently unavailable
        -- post-SoftStop selection read. Never recapture a different factory.
        do (function()
            local nextId=1000
            local function producer(domain,tier,faction)
                local u=makeUnit('FACTORY','STRUCTURE','SHOWQUEUE','CONSTRUCTION','SUPPORTFACTORY',domain,tier,faction)
                nextId=nextId+1; u.entityId=nextId
                return u
            end
            local function reset(roster)
                commandModule.onSoftStop=nil
                commandModule.selectionRead=nil
                commandModule.focusArmy=nil
                service:BreakQuick()
                selected=roster
                testNow=testNow+2
            end
            local function check(expected,roster)
                local before=#commandCalls
                press()
                local call=commandCalls[before+1]
                assert(#commandCalls==before+1 and call[1]==expected and #call[2]==#roster,
                    first..' should issue '..expected..' exactly once')
                for i,u in ipairs(roster) do assert(call[2][i]==u,'stop must target exact original unit handles') end
                testNow=testNow+0.1
            end
            for _,faction in ipairs({'UEF','AEON','CYBRAN','SERAPHIM'}) do
                for _,domain in ipairs({'LAND','AIR','NAVAL'}) do
                    for _,tier in ipairs({'TECH2','TECH3'}) do
                        local u=producer(domain,tier,faction)
                        reset({u});check('soft_stop',{u});check('stop',{u})
                    end
                end
            end
            local a=producer('LAND','TECH2','UEF')
            local b=producer('LAND','TECH3','UEF')
            local reused=producer('LAND','TECH2','UEF');reused.entityId=a.entityId
            local function unavailableOnce()
                commandModule.selectionRead=function()
                    commandModule.selectionRead=nil
                    return nil
                end
            end
            -- No observable conflicting selection, next actual roster exact.
            reset({a});commandModule.onSoftStop=unavailableOnce
            check('soft_stop',{a});commandModule.onSoftStop=nil
            check('stop',{a})
            -- The same transient unavailable read must not arm B.
            reset({a});commandModule.onSoftStop=unavailableOnce
            check('soft_stop',{a});commandModule.onSoftStop=nil
            selected={b};check('soft_stop',{b})
            -- Reentrant owner changes before the first SoftStop returns.
            reset({a});commandModule.onSoftStop=function()
                selected={b};service:QuickSelectionChanged(selected)
            end
            check('soft_stop',{a});commandModule.onSoftStop=nil
            check('soft_stop',{b})
            -- The known post-call roster is different even without a callback.
            reset({a});commandModule.onSoftStop=function() selected={b} end
            check('soft_stop',{a});commandModule.onSoftStop=nil
            check('soft_stop',{b})
            -- An actual away-and-back event during the first action retires it.
            reset({a});commandModule.onSoftStop=function()
                selected={b};service:QuickSelectionChanged(selected)
                selected={a};service:QuickSelectionChanged(selected)
            end
            check('soft_stop',{a});commandModule.onSoftStop=nil
            check('soft_stop',{a})
            -- The post-call getter can itself reenter a foreign selection hook.
            reset({a});commandModule.onSoftStop=function()
                commandModule.selectionRead=function()
                    commandModule.selectionRead=nil
                    selected={b};service:QuickSelectionChanged(selected)
                    selected={a};service:QuickSelectionChanged(selected)
                    return selected
                end
            end
            check('soft_stop',{a});commandModule.onSoftStop=nil
            check('soft_stop',{a})
            reset({a});commandModule.onSoftStop=function() service:QuickSelectionChanged({a}) end
            check('soft_stop',{a});commandModule.onSoftStop=nil
            check('stop',{a})
            -- A known empty post-call selection is not an unavailable read.
            reset({a});commandModule.onSoftStop=function() selected={} end
            check('soft_stop',{a});commandModule.onSoftStop=nil
            selected={a};check('soft_stop',{a})
            -- The same entity ID is insufficient for a destructive repeat.
            reset({a});check('soft_stop',{a});selected={reused};check('soft_stop',{reused})
            reset({a});check('soft_stop',{a});commandModule.focusArmy=2;check('soft_stop',{a})
            reset({a});commandModule.onSoftStop=function() service:TouchQuick('keyboard:pair:'..chord) end
            check('soft_stop',{a});commandModule.onSoftStop=nil;check('soft_stop',{a})
            reset({a});commandModule.onSoftStop=function() service:BreakQuick() end
            check('soft_stop',{a});commandModule.onSoftStop=nil;check('soft_stop',{a})
            reset({a});commandModule.onSoftStop=function() error('simulated SoftStop failure') end
            check('soft_stop',{a});commandModule.onSoftStop=nil;check('soft_stop',{a})
            -- Selection notifications can also reenter while reading the
            -- second press's clock. A retired local state must not hard-stop.
            local oldClock=runtimeEnvironment.GetSystemTimeSeconds
            reset({a});check('soft_stop',{a})
            runtimeEnvironment.GetSystemTimeSeconds=function()
                runtimeEnvironment.GetSystemTimeSeconds=oldClock
                selected={b};service:QuickSelectionChanged(selected)
                selected={a};service:QuickSelectionChanged(selected)
                return oldClock()
            end
            local before=#commandCalls;press()
            assert(#commandCalls==before,'observed away/back during second press must consume the stale dispatch')
            check('soft_stop',{a})
            -- Final live selection differs without a notification; do not
            -- send even a new soft order to a stale press snapshot.
            reset({a});check('soft_stop',{a})
            runtimeEnvironment.GetSystemTimeSeconds=function()
                runtimeEnvironment.GetSystemTimeSeconds=oldClock
                selected={b}
                return oldClock()
            end
            before=#commandCalls;press()
            assert(#commandCalls==before,'a changed live roster must retire the stale dispatch')
            check('soft_stop',{b})
            -- Unavailable on the final second read is not permission to stop.
            reset({a});check('soft_stop',{a})
            runtimeEnvironment.GetSystemTimeSeconds=function()
                runtimeEnvironment.GetSystemTimeSeconds=oldClock
                unavailableOnce()
                return oldClock()
            end
            before=#commandCalls;press()
            assert(#commandCalls==before,'unknown final selection cannot receive hard or soft Stop')
            check('soft_stop',{a})
            reset({a,b});check('soft_stop',{a,b});selected={b,a};check('stop',{b,a})
            reset({a});check('soft_stop',{a});testNow=testNow+2;check('soft_stop',{a})
            reset({a});check('soft_stop',{a});selected={b};service:QuickSelectionChanged(selected)
            selected={a};service:QuickSelectionChanged(selected);check('soft_stop',{a})
            reset({a});commandModule.onSoftStop=function()
                commandModule.focusArmy=2
            end
            check('soft_stop',{a});commandModule.onSoftStop=nil;commandModule.focusArmy=nil
            check('soft_stop',{a})
            reset({})
        end)() end
        local reloaded=runtimeEnvironment.import('/mods/ClaretHotbuild/modules/KeyboardBindings.lua').Create(service)
        assert(reloaded:GetDoubleForKey(key,mods).second==second,'both stop pair orders survive a profile reload')
    end
end

local transportActions={'append_transport_cargo','ferry','transport_order'}
for _,first in ipairs(transportActions) do
    local choices=service.keyboardBindings:GetDoubleChoices(first)
    assert(#choices==2,'transport action offers the other transport actions: '..first..' -> '..#choices)
    for _,choice in ipairs(choices) do assert(choice.id~=first,'transport action does not offer itself') end
end

local function checkTransportDoubleBindings()
    local ferry,unload='RULEUCC_Ferry','RULEUCC_Transport'
    local light=makeUnit('AIR','MOBILE','TRANSPORTATION','TECH1')
    local heavy=makeUnit('AIR','MOBILE','TRANSPORTATION','TECH2','CANTRANSPORTCOMMANDER','SNIPEMODE')
    local stinger=makeUnit('AIR','MOBILE','GROUNDATTACK','TRANSPORTATION','TECH2')
    local hybrid=makeUnit('AIR','MOBILE','EXTERNALFACTORY','TRANSPORTATION','TECH3')
    local armed=makeUnit('AIR','MOBILE','GROUNDATTACK','TECH2')
    local disabled=makeUnit('AIR','MOBILE','TRANSPORTATION','TECH2')
    for i,transport in ipairs({light,heavy,stinger,hybrid,armed,disabled}) do
        transport.entityId=530+i
        transport.extraOrders=i<5 and {ferry,unload} or (i==5 and {'RULEUCC_Attack'} or {})
    end
    local key,mods,chord='Tab',{},'Tab'
    local oldProbe=probeEnabled
    probeEnabled=true
    commandModule.omitMixedTransportCaps=true
    local originalMappings=mapper.GetKeyMappings
    mapper.GetKeyMappings=Runtime.WrapKeyMappings(originalMappings)
    for _,pair in ipairs({{'transport_order','ferry',unload,ferry},{'ferry','transport_order',ferry,unload}}) do
        assert(service.keyboardBindings:Set({kind='action',id=pair[1]},key,mods))
        assert(service:SetDoubleForKey(key,mods,pair[1],pair[2]))
        -- ReUI.Actions rebuilds the keyboard one frame after CreateUI, after
        -- the feature has already installed its own per-key wrappers.
        local registered=preferences.UserKeyActions[preferences.UserKeyMap.Tab]
        local originalScript=registered.action
        local saves=saveCount
        runtimeEnvironment.IN_ClearKeyMap()
        runtimeEnvironment.IN_AddKeyMapTable(mapper.GetKeyMappings())
        assert(registered.action==originalScript and saveCount==saves,
            'the late rebuild must not edit the registered action or the saved profile')
        local script=engineKeyMap[chord].action:gsub('^UI_Lua ', '')
        local press=assert(load('return '..script,'transport double binding','t',runtimeEnvironment))
        selected={heavy}
        service:BreakQuick()
        assert(press() and commandMode[2].name==pair[3])
        testNow=testNow+0.2
        assert(press() and commandMode[2].name==pair[4],
            'the delayed ReUI keymap reload must preserve both transport presses: '..script)
        assert(service:DoubleReceipt(key,mods,pair[1]),'a runtime wrapper must not change the editor ownership check')
        if pair[1]=='transport_order' then
            local owner=preferences.UserKeyMap.Tab
            local alias=preferences.UserKeyMap.F12
            preferences.UserKeyMap.F12=owner
            local mapped=mapper.GetKeyMappings()
            assert(mapped.Tab~=registered and mapped.F12==registered and mapped.F12.action==originalScript,
                'a shared definition must not transfer the Tab repeat to an alias')
            preferences.UserKeyMap.F12=alias
            registered.action='foreign command'
            assert(mapper.GetKeyMappings().Tab==registered,'a different command under the same ID is not a double')
            registered.action=originalScript
            preferences.UserKeyMap.Tab='OtherAction'
            assert(mapper.GetKeyMappings().Tab.action=='native:OtherAction','a dormant double never reclaims a rebound key')
            preferences.UserKeyMap.Tab=owner
            assert(mapper.GetKeyMappings(true).Tab==registered,'editor reads retain the exact registered definition')
            local normalize=mapper.NormalizeKeyBinding
            mapper.NormalizeKeyBinding=function(k) return k=='Shift-Ctrl-X' and 'Ctrl-Shift-X' or normalize(k) end
            local modified={ctrl=true,shift=true}
            assert(service.keyboardBindings:Set({kind='action',id=pair[1]},'X',modified))
            assert(service:SetDoubleForKey('X',modified,pair[1],pair[2]))
            local parallel=mapper.GetKeyMappings()
            assert(parallel['Ctrl-Shift-X'].action:find('"Ctrl-Shift-X"',1,true)
                and parallel.Tab.action:find('"Tab"',1,true),'two doubles with the same action keep their own chords')
            generatedModifiers['Shift-Ctrl-X']={action='generated'}
            local contested=mapper.GetKeyMappings()
            assert(contested['Ctrl-Shift-X']==preferences.UserKeyActions[owner]
                and contested.Tab.action:find('"Tab"',1,true),
                'a generated modifier in a different order blocks only its normalized chord')
            generatedModifiers['Shift-Ctrl-X']=nil
            assert(service.keyboardBindings:Clear({kind='action',id=pair[1]},'X',modified))
            mapper.NormalizeKeyBinding=normalize
            -- A stale alias may still invoke the registered command directly.
            local raw=originalScript:gsub('^UI_Lua ', '')
            local nativePress=assert(load('return '..raw,'FAF transport binding','t',runtimeEnvironment))
            local oldDown=runtimeEnvironment.IsKeyDown
            runtimeEnvironment.IsKeyDown=function(k) return k=='Tab' end
            local view={CursorOverWorld=true}
            modules['/lua/ui/game/worldview.lua']={viewLeft=view,viewRight=false}
            local pending
            runtimeEnvironment.ForkThread=function(callback) pending=callback end
            runtimeEnvironment.WaitFrames=function(n) assert(n==2) end
            probeEnabled=false
            selected={heavy}
            heavy.GetBlueprint=function() return {BlueprintId='xsa0104'} end
            local ran,why=press()
            assert(ran and why==pair[1] and commandMode[2].name==unload)
            assert(diagnosticLines[#diagnosticLines]:find('chord=Tab phase=first',1,true) and pending,
                'a normal match records the first transport press without the hidden Core probe')
            view.CursorLastIdentifier=unload
            pending()
            testNow=testNow+0.1
            ran,why=press()
            assert(ran and why==pair[2] and commandMode[2].name==ferry)
            assert(diagnosticLines[#diagnosticLines]:find('phase=repeat',1,true)
                and diagnosticLines[#diagnosticLines]:find('source=selection',1,true))
            -- The UI may reset the mode before the world view changes cursor.
            commandModule.EndCommandMode()
            pending()
            assert(diagnosticLines[#diagnosticLines]:find('phase=world mode=none',1,true)
                and diagnosticLines[#diagnosticLines]:find('world_cursor=RULEUCC_Transport',1,true))
            assert(press())
            ran,why=nativePress()
            assert(ran and why==pair[1] and diagnosticLines[#diagnosticLines]:find('chord=nil phase=first',1,true),
                'a chordless alias must not consume the Tab repeat even when Tab is held')
            service:BreakQuick()
            selected={disabled}
            assert(not press() and diagnosticLines[#diagnosticLines]:find('source=absent',1,true))
            commandModule.selectionRead=function() error('unavailable selection') end
            assert(not press() and diagnosticLines[#diagnosticLines]:find('phase=context_error',1,true)
                and diagnosticLines[#diagnosticLines]:find('unavailable selection',1,true))
            commandModule.selectionRead=nil
            selected={heavy}
            local start=commandModule.StartCommandMode
            assert(press())
            commandModule.StartCommandMode=function() error('mode rejected') end
            assert(not press() and diagnosticLines[#diagnosticLines]:find('phase=repeat',1,true)
                and diagnosticLines[#diagnosticLines]:find('mode rejected',1,true))
            commandModule.StartCommandMode=start
            selected={disabled}
            for i=1,16 do assert(not press()) end
            local count=#diagnosticLines
            selected={heavy}
            assert(press() and press() and commandMode[2].name==ferry and #diagnosticLines==count,
                'transport diagnostics stop automatically without disabling the double binding')
            runtimeEnvironment.ForkThread=nil
            runtimeEnvironment.WaitFrames=nil
            modules['/lua/ui/game/worldview.lua']=nil
            runtimeEnvironment.IsKeyDown=oldDown
            probeEnabled=true
        end
        for i,selection in ipairs({{light},{heavy},{stinger},{hybrid},{light,heavy},{armed},{disabled}}) do
            service:BreakQuick()
            selected=selection
            local before=#commandCalls
            local ran,why=press()
            if i<=5 then
                assert(ran and why==pair[1] and #commandCalls==before+1 and commandMode[2].name==pair[3],
                    pair[1]..' starts on capable selection '..i..', not on a specific transport tier or primary context')
                testNow=testNow+0.1
                ran,why=press()
                assert(ran and why==pair[2] and #commandCalls==before+2 and commandMode[2].name==pair[4],
                    pair[2]..' replaces the native cursor on the second press for selection '..i)
                assert(selected==selection,'orders do not change the selection')
            else
                assert(not ran and not press() and #commandCalls==before,
                    'a transport category or an unrelated order is not authority to start a transport order')
            end
        end
        service:BreakQuick()
        selected={heavy}
        assert(press())
        heavy.extraOrders={pair[3]}
        local before=#commandCalls
        assert(not press() and #commandCalls==before,
            'the repeat rechecks live command capabilities instead of using the first press snapshot')
        heavy.extraOrders={ferry,unload}
        assert(service.keyboardBindings:Clear({kind='action',id=pair[1]},key,mods))
    end
    mapper.GetKeyMappings=originalMappings
    local sawMixedRepeat=false
    for _,line in ipairs(diagnosticLines) do
        if line:find('native_order chord=Tab phase=repeat first=transport_order second=ferry',1,true)
            and line:find('first_in_selection_caps=false second_in_selection_caps=false',1,true)
            and line:find('count=2 executed=true cursor=RULEUCC_Ferry source=unit',1,true) then sawMixedRepeat=true end
    end
    assert(sawMixedRepeat,'diagnostics show the native repeat and cursor when aggregate caps are missing')
    commandModule.omitMixedTransportCaps=nil
    probeEnabled=oldProbe
    selected={}
    commandModule.EndCommandMode()
end
checkTransportDoubleBindings()

assert(service.keyboardBindings:Set({kind='action',id='append_transport_cargo'},'V',{}))
assert(service.keyboardBindings:SetDoubleForKey('V',{},'append_transport_cargo','ferry'))
local shownDouble
for _,assignment in ipairs(service.keyboardBindings:GetAssignments()) do
    if assignment.key=='V' then shownDouble=assignment.doubleLabel end
end
assert(shownDouble=='Паромный маршрут','assignment exposes the saved repeat action')
service:RefreshKeys()
assert(service.keyboardBindings:GetDoubleForKey('V',{}).second=='ferry','transport pair survives reload')
assert(not service.keyboardBindings:SetDoubleForKey('V',{},'append_transport_cargo','select_transport_map'),'transport action does not offer selection actions')
preferences.ClaretHotbuildKeyboard.assignments.V.doubleSecond='transport_order'
local reloaded=Runtime.Create(false)
assert(reloaded.keyboardBindings:GetDoubleForKey('V',{}).second=='transport_order','previously saved pair survives reload')
-- This fixture explicitly changed the persisted pair above. The former service
-- is now a stale writer and must not overwrite data loaded by the new runtime.
service:Destroy()
service=reloaded
service:Start({Defer=function() end})
assert(not service.keyboardBindings:SetDoubleForKey('V',{},'append_transport_cargo','append_transport_cargo'),'transport action cannot repeat itself')
assert(#doubleChoices==1 and doubleChoices[1].id=='select_all_scouts',
    'scout double press exposes only the same-unit-type safe target')
assert(not service.keyboardBindings:SetDoubleForKey('X',{},'select_scout','select_transport_map'),
    'double press rejects cross-unit-type selection mappings')
assert(service.keyboardBindings:SetDoubleForKey('X',{},'select_scout','select_all_scouts'),
    'safe double press can be persisted per chord')
assert(service.keyboardBindings:GetDoubleForKey('X',{}).second=='select_all_scouts'
    and preferences.ClaretHotbuildKeyboard.version==2,
    'double press is queryable and stored in the migrated profile format')
assert(service.keyboardBindings:Set({kind='composite',id='pair_other'},'X',{}),
    'composite replaces the action in the shared direct-action slot')
assert(preferences.ClaretHotbuildKeyboard.assignments.X.action==nil
    and preferences.ClaretHotbuildKeyboard.assignments.X.composite=='pair_other'
    and preferences.ClaretHotbuildKeyboard.assignments.X.doubleFirst==nil,
    'replacing action with composite clears stale action and double data')
assert(service.keyboardBindings:Set({kind='action',id='select_scout'},'X',{}),
    'action replaces composite in the shared direct-action slot')
assert(preferences.ClaretHotbuildKeyboard.assignments.X.action=='select_scout'
    and preferences.ClaretHotbuildKeyboard.assignments.X.composite==nil,
    'replacing composite with action clears the old composite')
assert(service.keyboardBindings:Clear(pairPreset,'X',{}),'preset can be removed independently of its action')
assert(service.keyboardBindings:Clear({kind='action',id='select_scout'},'X',{}),
    'paired action can be cleared')
assert(service.keyboardBindings:Set({kind='action',id='select_scout'},'X',{}),
    'direct action can be assigned before the preset')
assert(service.keyboardBindings:SetDoubleForKey('X',{},'select_scout','select_all_scouts'),
    'double press can be configured on a native direct action')
assert(service.keyboardBindings:Set(pairPreset,'X',{}),
    'preset can be added after a direct action assignment')
assert(preferences.ClaretHotbuildKeyboard.assignments.X.action=='select_scout'
    and preferences.ClaretHotbuildKeyboard.assignments.X.preset=='pair_preset'
    and preferences.ClaretHotbuildKeyboard.assignments.X.doubleSecond=='select_all_scouts',
    'adding a preset after a direct action preserves action and double configuration')
assert(service.keyboardBindings:Set({kind='composite',id='ctxAbsolute'},'H',{}),
    'direct composite can occupy the action/composite slot')
assert(service.keyboardBindings:Set({kind='action',id='select_scout'},'H',{}),
    'direct action can replace a standalone composite')
assert(preferences.UserKeyMap.H=='ClaretHotkeyPair_'..encoded('H')
    and preferences.ClaretHotbuildKeyboard.assignments.H.composite==nil
    and preferences.ClaretHotbuildKeyboard.assignments.H.action=='select_scout',
    'replacement installs the paired action mapping without stale composite data')
engineerCandidates={makeUnit('ENGINEER','MOBILE','CANNOT_BUILD')}; selected={}
assert(service:ExecuteKeyboardPair('Z') and selected[1]==engineerCandidates[1],
    'same preset dispatches the first chord composite')
selected={}; simulateSelection=makeUnit('COMMAND')
assert(service:ExecuteKeyboardPair('Y') and selected[1]==simulateSelection,
    'same preset dispatches its different second chord composite')
simulateSelection=nil
local oldPairMap=preferences.UserKeyMap.Z
local oldPairAction=preferences.UserKeyActions['ClaretHotkeyPair_5A']
failSave=true
assert(not service.keyboardBindings:Set({kind='composite',id='pair_empty'},'Z',{}),
    'failed pair save reports failure')
assert(preferences.ClaretHotbuildKeyboard.assignments.Z.composite=='pair_other'
    and preferences.ClaretHotbuildKeyboard.assignments.Z.preset=='pair_preset'
    and preferences.UserKeyMap.Z==oldPairMap
    and preferences.UserKeyActions['ClaretHotkeyPair_5A'].action==oldPairAction.action
    and preferences.UserKeyActions['ClaretHotkeyPair_5A'].category==oldPairAction.category,
    'failed pair save restores profile slots, native map and action definition')
assert(service.keyboardBindings:Clear({kind='composite',id='pair_other'},'Z',{}),'clearing a pair slot succeeds')
assert(preferences.ClaretHotbuildKeyboard.assignments.Z.composite==nil
    and preferences.ClaretHotbuildKeyboard.assignments.Z.preset=='pair_preset',
    'clearing composite leaves the preset slot intact')
assert(service.keyboardBindings:Clear(pairPreset,'Z',{}),'independent preset slot can be cleared')
assert(preferences.ClaretHotbuildKeyboard.assignments.Z==nil,
    'clearing final slot removes the empty chord assignment')
local allowed,_,incompatible=service.keyboardBindings:Validate({kind='composite',id='ctxEngineer'},'F1',{})
assert(not allowed and incompatible==nil,
    'an incompatible slot assignment is rejected without replacing the existing pair')
assert(service.keyboardBindings:Set(pairPreset,'V',{}),'preset slot accepts a free chord before compatibility is checked')
local incompatibleForward=service.keyboardBindings:Set({kind='composite',id='ctxAcu'},'V',{})
assert(not incompatibleForward and preferences.ClaretHotbuildKeyboard.assignments.V.preset=='pair_preset'
    and preferences.ClaretHotbuildKeyboard.assignments.V.composite==nil,
    'adding an incompatible builder composite to a preset is rejected')
assert(service.keyboardBindings:Set({kind='composite',id='ctxAcu'},'W',{}),
    'composite can occupy a free chord before compatibility is checked')
local incompatibleReverse=service.keyboardBindings:Set(pairPreset,'W',{})
assert(not incompatibleReverse and preferences.ClaretHotbuildKeyboard.assignments.W.composite=='ctxAcu'
    and preferences.ClaretHotbuildKeyboard.assignments.W.preset==nil,
    'adding an incompatible preset to a composite is rejected in the reverse direction')
assert(service:CommitContext({id='ctxFactory',name='Factory action',rows={{context='factory',action='pause'}}}))
local factoryForward=service.keyboardBindings:Set({kind='composite',id='ctxFactory'},'J',{})
assert(factoryForward,'standalone factory action can be assigned')
local factoryConflictReverse=service.keyboardBindings:Set(pairPreset,'J',{})
assert(not factoryConflictReverse and preferences.ClaretHotbuildKeyboard.assignments.J.composite=='ctxFactory'
    and preferences.ClaretHotbuildKeyboard.assignments.J.preset==nil,
    'factory context conflicts with a building preset when the preset is added second')
assert(service.keyboardBindings:Set(pairPreset,'K',{}),'building preset can be assigned before factory compatibility check')
local factoryConflictForward=service.keyboardBindings:Set({kind='composite',id='ctxFactory'},'K',{})
assert(not factoryConflictForward and preferences.ClaretHotbuildKeyboard.assignments.K.preset=='pair_preset'
    and preferences.ClaretHotbuildKeyboard.assignments.K.composite==nil,
    'factory context conflicts with a building preset when the composite is added second')
service:Destroy()
service=Runtime.Create(false)
local restoredPair=service.keyboardBindings:GetPair('Y')
assert(restoredPair and restoredPair.preset=='pair_preset' and restoredPair.composite=='pair_empty'
    and preferences.UserKeyMap.Y=='ClaretHotkeyPair_'..encoded('Y'),
    'independent pair and native mapping survive a runtime reload')
preferences.UserKeyMap=nil
preferences.UserDebugKeyMap=nil
assert(service.keyboardBindings:Set({kind='composite',id='ctxEmpty'},'L',{}),
    'assignment initializes nil user maps')
assert(preferences.UserKeyMap.L=='ClaretHotkeyPair_'..encoded('L')
    and preferences.UserKeyMap['Ctrl-D']=='DefaultAction'
    and mapper.GetCurrentKeyMap()['Ctrl-D']=='DefaultAction'
    and engineKeyMap['Ctrl-D'] and engineKeyMap['Ctrl-D'].action=='native:DefaultAction',
    'assignment from nil maps preserves unrelated default mappings: map='..tostring(preferences.UserKeyMap.L)
        ..' profileDefault='..tostring(preferences.UserKeyMap['Ctrl-D'])
        ..' current='..tostring(mapper.GetCurrentKeyMap()['Ctrl-D'])
        ..' engine='..tostring(engineKeyMap['Ctrl-D'] and engineKeyMap['Ctrl-D'].action))
service:Destroy()
preferences.ClaretHotbuildKeyboard.assignments.W={preset='pair_preset',composite='pair_empty'}
preferences.UserKeyMap.W='ForeignAction'
preferences.UserDebugKeyMap.W=nil
service=Runtime.Create(false)
local candidate={kind='action',id='select_scout'}
assert(service.keyboardBindings:Set(candidate,'O',{})
    and preferences.UserKeyMap.O=='ClaretHotkeyContext_'..encoded('select_scout')
    and engineKeyMap.O and engineKeyMap.O.action:find('ExecuteKeyboardAction',1,true),
    'an individual action can still be assigned to an otherwise empty chord')
local valid,reason,conflict=service.keyboardBindings:Validate(candidate,'W',{})
assert(not valid and conflict and conflict.kind=='conflict' and conflict.id
    and reason:find('ForeignAction',1,true), 'stale pair requests an explicit replacement and identifies the FAF occupant')
assert(not service.keyboardBindings:Set(candidate,'W',{})
    and preferences.ClaretHotbuildKeyboard.assignments.W.preset=='pair_preset'
    and preferences.UserKeyMap.W=='ForeignAction', 'unconfirmed recovery preserves both saved and native assignments')
preferences.UserDebugKeyMap.W='AnotherAction'
local ambiguous,_,ambiguousConflict=service.keyboardBindings:Validate(candidate,'W',{})
assert(not ambiguous and ambiguousConflict and ambiguousConflict.kind=='conflict'
    and ambiguousConflict.previous:find('ForeignAction',1,true) and ambiguousConflict.previous:find('AnotherAction',1,true),
    'recovery discloses both distinct native mappings before accepting any replacement')
assert(not service.keyboardBindings:Set(candidate,'W',{},conflict.id)
    and preferences.UserKeyMap.W=='ForeignAction' and preferences.UserDebugKeyMap.W=='AnotherAction',
    'the former single-layer consent cannot clear the newly contested second layer')
preferences.UserDebugKeyMap.W=nil
preferences.UserKeyMap.W='NewNativeAction'
assert(not service.keyboardBindings:Set(candidate,'W',{},conflict.id)
    and preferences.UserKeyMap.W=='NewNativeAction' and preferences.ClaretHotbuildKeyboard.assignments.W,
    'a stale pair confirmation cannot replace a different occupant')
preferences.UserKeyMap.W='ForeignAction'
assert(service.keyboardBindings:Set(candidate,'W',{},conflict.id)
    and preferences.ClaretHotbuildKeyboard.assignments.W==nil
    and preferences.UserKeyMap.W=='ClaretHotkeyContext_'..encoded('select_scout'),
    'confirmed recovery replaces only the stale chord with the requested action')
generatedModifiers['Shift-T']={action='native hotbuild'}
local allowedModifier,_,modifierConflict=service.keyboardBindings:Validate(candidate,'T',{shift=true})
assert(not allowedModifier and modifierConflict and modifierConflict.id and modifierConflict.previous:find('модификатор Hotbuild FAF',1,true),
    'a generated FAF hotbuild modifier requests explicit confirmation')
assert(not service.keyboardBindings:Set(candidate,'T',{shift=true}) and not preferences.UserKeyMap['Shift-T'],
    'unconfirmed replacement leaves the generated modifier active')
assert(service.keyboardBindings:Set(candidate,'T',{shift=true},modifierConflict.id)
    and preferences.UserKeyMap['Shift-T']=='ClaretHotkeyContext_'..encoded('select_scout')
    and not mapper.GenerateHotbuildModifiers()['Shift-T'],
    'confirmed explicit mapping takes precedence over the generated FAF modifier')

-- Confirmed deletion removes only direct composite slots and keeps other data.
assert(service:CommitContext({id='ctxDelete',name='Delete target',rows={{context='empty',action='select_acu'}}}))
assert(service.keyboardBindings:Set({kind='composite',id='ctxDelete'},'M',{}))
assert(service.keyboardBindings:Set(pairPreset,'M',{}),'deletion fixture has an independent preset slot')
assert(service.keyboardBindings:Set(candidate,'N',{}),'deletion fixture has an unrelated direct action')
local historical=service.model:Get('legacy')
historical.grid={context='ctxDelete'}
local beforeDeleteMap=preferences.UserKeyMap.M
local denied=service:CommitContext(nil,'ctxDelete')
assert(not denied and service.contextModel:Get('ctxDelete')
    and preferences.UserKeyMap.M==beforeDeleteMap,
    'unconfirmed deletion leaves its context and keyboard mappings intact')
local deleted,deleteMessage=service:CommitContext(nil,'ctxDelete',assert(service:PrepareDelete('composite','ctxDelete')))
local retained=preferences.ClaretHotbuildKeyboard.assignments.M
assert(deleted and not service.contextModel:Get('ctxDelete') and retained
    and retained.preset=='pair_preset' and retained.composite==nil
    and preferences.UserKeyMap.M=='ClaretHotkeyPair_'..encoded('M')
    and preferences.UserKeyMap.N=='ClaretHotkeyContext_'..encoded('select_scout')
    and historical.grid.context=='ctxDelete',
    'confirmed deletion clears only the composite slot and preserves preset, other action and historical grid data')

-- A keyboard profile write failure rolls back the already staged context deletion.
assert(service:CommitContext({id='ctxDeleteFail',name='Delete rollback',rows={{context='empty',action='select_acu'}}}))
assert(service.keyboardBindings:Set({kind='composite',id='ctxDeleteFail'},'P',{}))
local beforeFailContext=preferences.ClaretHotbuildContexts
local beforeFailKeyboard=preferences.ClaretHotbuildKeyboard
local beforeFailMap=preferences.UserKeyMap.P
failSaveOnCall=saveCount+2 -- context profile save succeeds; keyboard profile save fails
local failDelete=service:CommitContext(nil,'ctxDeleteFail',assert(service:PrepareDelete('composite','ctxDeleteFail')))
assert(not failDelete and service.contextModel:Get('ctxDeleteFail')
    and preferences.ClaretHotbuildContexts==beforeFailContext
    and preferences.ClaretHotbuildKeyboard.assignments.P.composite=='ctxDeleteFail'
    and preferences.UserKeyMap.P==beforeFailMap,
    'failed keyboard write rolls back context model, keyboard pair and native map')

-- Historical direct composite key IDs outside the pair profile are cleared too.
assert(service:CommitContext({id='ctxLegacyDelete',name='Legacy key deletion',rows={{context='empty',action='select_acu'}}}))
local legacyCompositeId='ClaretHotkeyComposite_'..encoded('ctxLegacyDelete')
preferences.UserKeyMap.R=legacyCompositeId
preferences.UserDebugKeyMap.R='ForeignDebugAction'
preferences.UserKeyActions[legacyCompositeId]={action='UI_Lua import("/mods/ClaretHotbuild/modules/Runtime.lua").ExecuteKeyboardComposite("ctxLegacyDelete")',category='Claret Hotbuild'}
assert(service.keyboardBindings:HasDirectAssignment({kind='composite',id='ctxLegacyDelete'}))
assert(service:CommitContext(nil,'ctxLegacyDelete',assert(service:PrepareDelete('composite','ctxLegacyDelete')))
    and preferences.UserKeyMap.R=='ClaretHotkeyPair_'..encoded('R')
    and preferences.ClaretHotbuildKeyboard.assignments.R.preset=='legacy'
    and preferences.ClaretHotbuildKeyboard.assignments.R.composite==nil
    and preferences.UserDebugKeyMap.R=='ForeignDebugAction'
    and preferences.UserKeyActions[legacyCompositeId]==nil,
    'confirmed deletion clears legacy composite mappings while preserving the preset slot')
service:Destroy()
-- Right-click removes only this chord, atomically and without deleting the saved sets.
do
    local kb=service.keyboardBindings
    assert(kb:Set({kind='preset',id='pair_preset'},'F12',{ctrl=true}))
    assert(kb:Set({kind='composite',id='pair_empty'},'F12',{ctrl=true}))
    assert(kb:Set({kind='action',id='select_scout'},'F12',{}))
    local before=preferences.ClaretHotbuildKeyboard.assignments['Ctrl-F12']
    failSave=true
    assert(not kb:ClearChord('F12',{ctrl=true}),'failed write must not clear either slot')
    local after=preferences.ClaretHotbuildKeyboard.assignments['Ctrl-F12']
    assert(after and after.preset==before.preset and after.composite==before.composite)
    preferences.UserDebugKeyMap['Ctrl-F12']='OtherModAction'
    assert(kb:ClearChord('F12',{ctrl=true}))
    assert(not preferences.UserDebugKeyMap['Ctrl-F12'], 'foreign action on the same chord is cleared')
    assert(not preferences.ClaretHotbuildKeyboard.assignments['Ctrl-F12'] and not preferences.UserKeyMap['Ctrl-F12'])
    assert(preferences.UserKeyMap.F12 and service.model:Get('pair_preset') and service.contextModel:Get('pair_empty'),
        'other modifiers and the underlying saved sets remain intact')
    assert(kb:ClearChord('F12',{}),'standalone action can be removed')
    preferences.UserKeyActions.SomeForeign={action='other mod',category='Other'}
    preferences.UserKeyMap.F7='SomeForeign'; preferences.UserDebugKeyMap.F7='OtherModAction'
    preferences.UserKeyMap['Shift-F7']='SomeForeign'; preferences.UserKeyMap.F8='SomeForeign'
    failSave=true
    assert(not kb:ClearChord('F7',{}),'failure rolls back both foreign mappings')
    assert(preferences.UserKeyMap.F7=='SomeForeign' and preferences.UserDebugKeyMap.F7=='OtherModAction')
    assert(kb:ClearChord('F7',{}),'foreign mappings are removable')
    assert(not preferences.UserKeyMap.F7 and not preferences.UserDebugKeyMap.F7
        and preferences.UserKeyMap['Shift-F7']=='SomeForeign' and preferences.UserKeyMap.F8=='SomeForeign'
        and preferences.UserKeyActions.SomeForeign, 'other chords and foreign action definitions are preserved')
    local savedUser,savedDebug,savedCurrent=preferences.UserKeyMap,preferences.UserDebugKeyMap,mapper.GetCurrentKeyMap
    preferences.UserKeyMap=nil; preferences.UserDebugKeyMap={}
    mapper.GetCurrentKeyMap=function()
        local map={}
        for key,id in pairs(preferences.UserKeyMap or defaultKeyMap) do map[key]=id end
        for key,id in pairs(preferences.UserDebugKeyMap or {}) do map[key]=id end
        return map
    end
    assert(kb:ClearChord('D',{ctrl=true}), 'default binding can be removed without a saved user map')
    assert(not mapper.GetCurrentKeyMap()['Ctrl-D'], 'cleared default must not reappear')
    preferences.UserKeyMap=savedUser; preferences.UserDebugKeyMap=savedDebug; mapper.GetCurrentKeyMap=savedCurrent


end
-- FAF has rebound a saved pair to a foreign action. Deleting either slot must respect that rebind.
do
    preferences={
        ClaretHotbuild=preferences.ClaretHotbuild,
        ClaretHotbuildContexts=preferences.ClaretHotbuildContexts,
        ClaretHotbuildKeyboard={version=2,assignments={W={preset=pairPreset.id,composite=pairComposite.id}}},
        UserKeyMap={W='ForeignAction'},UserDebugKeyMap={},UserKeyActions={},
    }
    local service=Runtime.Create(false)
    local function checkForeignBinding(stage)
        assert(preferences.UserKeyMap.W=='ForeignAction' and not preferences.UserDebugKeyMap.W
            and engineKeyMap.W and engineKeyMap.W.action=='native:ForeignAction'
            and not preferences.UserKeyActions['ClaretHotkeyPair_'..encoded('W')],
            'the foreign binding remains active without recreating a Claret binding after '..stage)
    end
    checkForeignBinding('loading the stale pair')
    assert(service:CommitContext(nil,pairComposite.id,assert(service:PrepareDelete('composite',pairComposite.id))))
    local remaining=preferences.ClaretHotbuildKeyboard.assignments.W
    assert(not service.contextModel:Get(pairComposite.id) and remaining
        and remaining.preset==pairPreset.id and remaining.composite==nil,
        'confirmed deletion removes only the stale composite slot')
    checkForeignBinding('confirmed context deletion')
    assert(service:Commit(nil,pairPreset.id,assert(service:PrepareDelete('preset',pairPreset.id))))
    assert(not service.model:Get(pairPreset.id) and not preferences.ClaretHotbuildKeyboard.assignments.W,
        'deleting the last preset removes the empty saved pair')
    checkForeignBinding('deletion of the last preset slot')
    service:Destroy()
end

-- Pair fallback must use the same timed press contract as a bare action.
-- Run real registered UI_Lua commands, not a second implementation of dispatch.
do (function()
    local failures={}
    local function Case(label,fn)
        local ok,err=pcall(fn)
        if not ok then failures[#failures+1]=label..': '..tostring(err) end
    end
    local function World(first,second,withPreset,nativeShift,blueprint)
        preferences={
            ClaretHotbuild={version=1,bindings={{id='press_build',name='Press build',key='',entries={{kind='blueprint',id=blueprint or 'ueb1101'}}}}},
            ClaretHotbuildContexts={version=1,bindings={}},UserKeyMap={},UserDebugKeyMap={},UserKeyActions={},
        }
        generatedModifiers=nativeShift and {['Shift-J']={action='NativeShiftAction'}} or {}
        selected,commandMode,simulateSelection={}, {'normal'},nil
        local service=Runtime.Create(false)
        service:Start({Defer=function()end})
        if withPreset then assert(service:SetKeyboardAssignment({kind='preset',id='press_build'},'J',{})) end
        assert(service:SetKeyboardAssignment({kind='action',id=first},'J',{}))
        if second then assert(service:SetDoubleForKey('J',{},first,second)) end
        return service
    end
    local function Press(chord)
        local action=assert(engineKeyMap[chord],chord..' is not in the effective engine map').action
        if not action:find('^UI_Lua ') then runtimeEnvironment.ConExecute(action); return end
        assert(load(action:gsub('^UI_Lua ',''),'registered '..chord,'t',runtimeEnvironment))()
    end
    local acu=makeUnit('COMMAND','CANNOT_BUILD'); acu.entityId=987
    local engineer=makeUnit('ENGINEER','MOBILE','LAND','CANNOT_BUILD'); engineer.entityId=321
    local other=makeUnit('ENGINEER','MOBILE','LAND','CANNOT_BUILD'); other.entityId=322
    local function SelectOnly()
        local before,selects=#commandCalls,#selectCalls
        Press('J')
        assert(#commandCalls==before and #selectCalls>selects and selected[1]==acu and #selected==1,
            'first/expired/changed press selects ACU, never stops the engineer')
    end
    local function StopOnly()
        local before,selects=#commandCalls,#selectCalls
        Press('J')
        local call=commandCalls[before+1]
        assert(#commandCalls==before+1 and #selectCalls==selects and call[1]=='stop'
            and #call[2]==1 and call[2][1]==acu,'second press stops only the selected ACU')
    end
    for _,withPreset in ipairs({false,true}) do
        Case('timed ACU pair preset='..tostring(withPreset),function()
            local service=World('select_acu_only','stop',withPreset)
            selected,simulateSelection,testNow={engineer},acu,100
            SelectOnly(); testNow=100.1; StopOnly()
            testNow=100.2; SelectOnly() -- one shot; third press is first again
            testNow=101.71; SelectOnly() -- timeout; even selected ACU isn't permission to stop
            selected={other}; testNow=101.8; SelectOnly() -- selection changed without callbacks
            service:QuickSelectionChanged({other}); service:QuickSelectionChanged({acu})
            testNow=101.9; SelectOnly() -- selection changed away and back
            service:Destroy()
        end)
    end
    Case('failed ACU selection cannot arm Stop',function()
        local service=World('select_acu_only','stop',true)
        selected,simulateSelection,testNow={engineer},nil,200
        local before=#commandCalls
        Press('J'); testNow=200.1; Press('J')
        assert(#commandCalls==before and selected[1]==engineer,'failed selector must never arm Stop on the unchanged engineer')
        commandModule.selectFixture=function() selected={acu,engineer} end
        testNow=200.2; Press('J'); testNow=200.3; Press('J')
        commandModule.selectFixture=nil
        assert(#commandCalls==before and #selected==2,'mixed selector result must not arm Stop on the accompanying engineer')
        simulateSelection=acu; testNow=200.4; SelectOnly(); testNow=200.5; StopOnly()
        service:Destroy()
    end)
    Case('buildable preset takes priority and consumes previous repeat',function()
        local service=World('select_acu_only','stop',true)
        selected,simulateSelection,testNow={engineer},acu,300
        SelectOnly()
        acu.canBuild=true; testNow=300.1
        local before=#commandCalls
        Press('J')
        assert(#commandCalls==before+1 and commandCalls[before+1][1]=='build'
            and commandCalls[before+1][2].name=='ueb1101','eligible builder takes priority')
        acu.canBuild=false; testNow=300.2; SelectOnly() -- former repeat must not outlive the build
        service:Destroy()
    end)
    Case('free factory Shift chord does not dispatch base Stop',function()
        local service=World('stop',nil,true)
        selected={engineer}
        local commands,selects,builds,writes=#commandCalls,#selectCalls,#buildCalls,saveCount
        Press('Shift-J')
        assert(#commandCalls==commands and #selectCalls==selects and #buildCalls==builds,
            'free non-factory Shift-J must never execute base Stop')
        assert(saveCount==writes and not preferences.UserKeyMap['Shift-J'],'runtime override is not a saved assignment')
        selected={makeUnit('FACTORY','CANNOT_BUILD')}; Press('Shift-J')
        selected={makeUnit('FACTORY','CANNOT_BUILD'),engineer}; Press('Shift-J')
        assert(#commandCalls==commands and #selectCalls==selects and #buildCalls==builds,
            'ineligible and mixed factory selections must not execute base Stop either')
        preferences.UserDebugKeyMap['Shift-J']='ForeignShift'
        service:RefreshKeys()
        assert(engineKeyMap['Shift-J'].action=='native:ForeignShift','explicit foreign debug Shift retains ownership')
        preferences.UserDebugKeyMap['Shift-J']=nil
        service:RefreshKeys()
        assert(service:SetKeyboardAssignment({kind='action',id='select_acu_only'},'J',{shift=true}))
        simulateSelection=acu; Press('Shift-J')
        assert(#commandCalls==commands and selected[1]==acu,'explicit Shift action wins')
        service:Destroy()
    end)
    Case('Shift convenience interrupts a pending base repeat',function()
        local service=World('select_acu_only','stop',true)
        selected,simulateSelection,testNow={engineer},acu,400
        SelectOnly()
        local before,selects=#commandCalls,#selectCalls
        testNow=400.1; Press('Shift-J')
        assert(#commandCalls==before and #selectCalls==selects,'free shift must stay inert on ACU')
        testNow=400.2; SelectOnly()
        testNow=400.3; StopOnly()
        service:Destroy()
    end)
    Case('free Shift still queues one applicable unit on factory',function()
        local blueprints=runtimeEnvironment.__blueprints
        local oldList=runtimeEnvironment.EntityCategoryGetUnitList
        local path='/lua/ui/game/construction.lua'
        local oldConstruction=modules[path]
        blueprints.uel0105={BlueprintId='uel0105',General={UnitName='Engineer'},Description='Engineer',
            Categories={'UEF','MOBILE','LAND','ENGINEER','TECH1','BUILTBYTIER1FACTORY'}}
        modules[path]={GetCurrentTechTab=function()return 1 end,RefreshUI=function()end}
        runtimeEnvironment.EntityCategoryGetUnitList=function(category)
            if category=='BUILDABLE' then return {'uel0105'} end
            return oldList(category)
        end
        local ok,err=pcall(function()
            local service=World('stop',nil,true,false,'uel0105')
            local factory=makeUnit('FACTORY','STRUCTURE','LAND'); selected={factory}
            local commands,selects,builds=#commandCalls,#selectCalls,#buildCalls
            Press('Shift-J')
            local call=buildCalls[builds+1]
            assert(#buildCalls==builds+1 and call[1]=='UNITCOMMAND_BuildFactory' and call[2]=='uel0105'
                and call[3]==1 and #commandCalls==commands and #selectCalls==selects and selected[1]==factory,
                'applicable factory convenience must queue exactly one unit, never Stop')
            service:Destroy()
        end)
        runtimeEnvironment.EntityCategoryGetUnitList=oldList; modules[path]=oldConstruction; blueprints.uel0105=nil
        assert(ok,err)
    end)
    Case('real generated Shift fallback retained',function()
        local service=World('stop',nil,true,true)
        selected={engineer}; local before,selects=#commandCalls,#selectCalls
        Press('Shift-J')
        assert(#commandCalls==before and #selectCalls==selects+1 and selectCalls[selects+1]=='NativeShiftAction',
            'nonfactory generated native fallback runs once')
        selected={makeUnit('FACTORY','CANNOT_BUILD')}
        Press('Shift-J')
        assert(#selectCalls==selects+2 and selectCalls[selects+2]=='NativeShiftAction',
            'inapplicable factory falls back to actual generated command')
        keyCaptureActive=true; Press('Shift-J'); keyCaptureActive=false
        assert(#selectCalls==selects+2 and #commandCalls==before,'capture blocks generated fallback')
        service:Destroy()
    end)
    assert(#failures==0,table.concat(failures,'\n'))
end)() end

print('PASS: context runtime migration, per-key pair dispatch, independent slot edits and rollback')
