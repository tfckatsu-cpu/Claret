local function T(key, first, second, third)
    local core = ReUI and ReUI.ClaretCore
    local localization=core and core.Localization
    if localization and type(localization.Text)=='function' then return localization.Text(key, first, second, third) end
    return key
end

local Model = import('/mods/ClaretHotbuild/modules/Model.lua')
local Catalog = import('/mods/ClaretHotbuild/modules/Catalog.lua')
local Adapter = import('/mods/ClaretHotbuild/modules/Adapter.lua')
local Keys = import('/mods/ClaretHotbuild/modules/Keys.lua')
local ContextActions = import('/mods/ClaretHotbuild/modules/ContextActions.lua')
local ContextModel = import('/mods/ClaretHotbuild/modules/ContextModel.lua')
local Compatibility = import('/mods/ClaretHotbuild/modules/Compatibility.lua')
local KeyboardBindings = import('/mods/ClaretHotbuild/modules/KeyboardBindings.lua')
local current

local CompositeSupports = ContextActions.SupportsComposite

local function IsKeyCaptureActive()
    local core=ReUI.ClaretCore
    return core and core.IsKeyCaptureActive and core.IsKeyCaptureActive() or false
end

-- The Core probe is developer-only. Keep a bounded transport trace in normal
-- matches as well; neither command dispatch nor the repeat may depend on it.
local nativeSamples=0
local function NativeMode()
    local mode=import('/lua/ui/game/commandmode.lua').GetCommandMode()
    return tostring(mode[2] and mode[2].name or mode[1] or 'none')
end

local function SampleWorldCursor(owner,sample)
    if not owner or current~=owner or not owner.active then return end
    local world=import('/lua/ui/game/worldview.lua')
    local view=world.viewLeft
    if world.viewRight and world.viewRight.CursorOverWorld then view=world.viewRight end
    LOG('[Claret][keys] native_order sample='..sample..' phase=world mode='..NativeMode()
        ..' over_world='..tostring(view and view.CursorOverWorld)
        ..' world_cursor='..tostring(view and view.CursorLastIdentifier))
end

local function LogNativeOrder(action,second,context,chord,phase,result,detail)
    local options=ReUI.Options and ReUI.Options.Mods and ReUI.Options.Mods['ClaretCore']
    local probe=options and options.probeEnabled
    if nativeSamples>=16 and not (probe and probe:Get()) then return end
    nativeSamples=nativeSamples+1
    local sample=nativeSamples
    local prefix='[Claret][keys] native_order chord='..tostring(chord)..' phase='..phase
        ..' first='..action.id..' second='..tostring(second and second.id)
    if detail then prefix=prefix..' detail='..string.sub(tostring(detail),1,180) end
    if not context then LOG(prefix..' sample='..sample); return end
    local orders=context.orders or {}
    local unit=context.selection[1]
    local bp=unit and unit.GetBlueprint and unit:GetBlueprint()
    LOG(prefix
        ..' first_in_selection_caps='..tostring(orders[action.order]==true)
        ..' second_in_selection_caps='..tostring(second and orders[second.order]==true or false)
        ..' cohort='..ContextActions.Classify(context.selection)..' count='..table.getn(context.selection)
        ..' executed='..tostring(result==true)..' cursor='..NativeMode()
        ..' source='..tostring(context.nativeOrderSource)
        ..' sample='..sample..' time='..GetSystemTimeSeconds()
        ..' bp='..tostring(bp and bp.BlueprintId)..' entity='..tostring(unit and unit:GetEntityId()))
    if result then
        local owner=current
        ForkThread(function()
            WaitFrames(2)
            local ok,err=pcall(SampleWorldCursor,owner,sample)
            if not ok then WARN('[Claret][keys] native_order sample='..sample..' world_error='..tostring(err)) end
        end)
    end
end

local function TraceNativeOrder(action,second,context,chord,phase,result,detail)
    if (action and action.traceTransport) or (second and second.traceTransport) then
        local ok,err=pcall(LogNativeOrder,action,second,context,chord,phase,result,detail)
        if not ok then
            WARN('[Claret][keys] native_order phase='..phase..' trace_error='..tostring(err)
                ..(detail and ' detail='..string.sub(tostring(detail),1,180) or ''))
        end
    end
end

-- Diagnostic wrapper: the game action IDs encode the underlying model IDs.
local function Dispatch(method,prefix,id,kind,chord,shiftHeld)
    local options=ReUI.Options and ReUI.Options.Mods and ReUI.Options.Mods['ClaretCore']
    local probe=options and options.probeEnabled
    local tracing=probe and probe:Get()
    local action
    if tracing then
        action=prefix..string.gsub(tostring(id),'.',function(c) return string.format('%02X',string.byte(c)) end)
        LOG('[Claret][keys] invoke action='..action..' kind='..tostring(kind)..' shift='..tostring(shiftHeld))
    end
    local status
    if not current then status='skipped:no_session'
    elseif not current.active then status='skipped:inactive'
    elseif current.isReplay then status='skipped:replay'
    elseif IsKeyCaptureActive() then status='skipped:key_capture' end
    if status then
        if kind=='action' then TraceNativeOrder(ContextActions.Get(id),nil,nil,chord,status,false) end
        if tracing then LOG('[Claret][keys] dispatch action='..action..' result='..status) end
        return false
    end
    if tracing then
        if kind=='preset' and not current.model:Get(id) then status='unknown_id'
        elseif kind=='composite' and not current.contextModel:Get(id) then status='unknown_id'
        elseif kind=='action' and not ContextActions.Get(id) then status='unknown_id'
        elseif type(current[method])~='function' then status='no_handler' end
    end
    if type(current[method])~='function' then
        if tracing then LOG('[Claret][keys] dispatch action='..action..' result=no_handler') end
        return false,'no_handler'
    end
    local quickId
    if kind=='pair' then quickId='keyboard:pair:'..id
    elseif chord then quickId='keyboard:pair:'..chord
    elseif kind=='action' then quickId='keyboard:action:'..id
    elseif method=='ExecuteAbsolute' then quickId='absolute:'..id
    elseif method=='ExecuteKeyboardComposite' then quickId='keyboard:composite:'..id
    else quickId=id end
    current:TouchQuick(quickId)
    local result,message
    if method=='Execute' then
        result,message=current[method](current,id,nil,nil,nil,shiftHeld)
    elseif method=='ExecuteKeyboardPair' then
        result,message=current[method](current,id,shiftHeld)
    else
        result,message=current[method](current,id,chord)
    end
    if tracing then
        status=status or (result and 'handled' or 'skipped:unavailable')
        if kind=='preset' and not result and status=='skipped:unavailable' then
            local diagnostic=current.unavailableDiagnostic
            LOG('[Claret][keys] unavailable reason='..(diagnostic and diagnostic.reason or 'execution_unavailable')
                ..' details=execution_unavailable')
        end
        LOG('[Claret][keys] dispatch action='..action..' result='..status)
    end
    return result,message
end
function Execute(id,shiftHeld) return Dispatch('Execute','ClaretHotbuild_',id,'preset',nil,shiftHeld) end
function ExecuteMappedPreset(id,chord) return Dispatch('ExecuteMappedPreset','ClaretHotbuild_',id,'preset',chord) end
function ExecuteMappedAbsolute(id,chord) return Dispatch('ExecuteMappedAbsolute','ClaretHotbuildAbsolute_',id,'composite',chord) end
function ExecuteMappedComposite(id,chord) return Dispatch('ExecuteMappedComposite','ClaretHotkeyComposite_',id,'composite',chord) end
function ExecuteAbsolute(id,chord) return Dispatch('ExecuteAbsolute','ClaretHotbuildAbsolute_',id,'composite',chord) end
function ExecuteKeyboardAction(id,chord) return Dispatch('ExecuteKeyboardAction','ClaretHotkeyContext_',id,'action',chord) end
function ExecuteKeyboardComposite(id,chord) return Dispatch('ExecuteKeyboardComposite','ClaretHotkeyComposite_',id,'composite',chord) end
function ExecuteKeyboardPair(chord,shiftHeld) return Dispatch('ExecuteKeyboardPair','ClaretHotkeyPair_',chord,'pair',nil,shiftHeld) end
function ExecuteFactoryShift(chord,nativeAction)
    if current and type(current.ExecuteFactoryShift)=='function' then
        return current:ExecuteFactoryShift(chord,nativeAction)
    end
    if IsKeyCaptureActive() then return false end
    if type(nativeAction)=='string' and type(ConExecute)=='function' then ConExecute(nativeAction); return true end
    return false
end

function RefreshKeys()
    if current then return current:RefreshKeys() end
end

-- ReUI.Actions rebuilds the engine map with GetKeyMappings() one frame
-- after CreateUI. Explicit GetKeyMappings(true) calls in Refresh and the
-- editor must still see the original definitions for ownership checks.
function WrapKeyMappings(original)
    return function(includeDebug)
        if includeDebug~=nil then return original(includeDebug) end
        local mappings=original()
        local keys=current and current.active and not current.isReplay and current.keyboardBindings
        if not keys then return mappings end
        local ok,result=pcall(keys.WithDoubleChords,keys,mappings)
        if ok then return result end
        WARN('[ClaretHotbuild] Double binding map failed: '..tostring(result))
        return mappings
    end
end

---@param isReplay boolean
function Create(isReplay)
    local Prefs = import('/lua/user/prefs.lua')
    local service = { active = false, editor = nil, isReplay = isReplay }
    local saved = Prefs.GetFromCurrentProfile('ClaretHotbuild')
    local initialPresetMissing=saved==nil
    if saved == nil then
        saved = { version = 1, bindings = {
            { id = 'b1', name = 'T1 air scout', key = '', entries = {
                { kind = 'blueprint', id = 'uea0101' }, { kind = 'blueprint', id = 'uaa0101' },
                { kind = 'blueprint', id = 'ura0101' }, { kind = 'blueprint', id = 'xsa0101' },
            } },
            { id = 'b2', name = 'Context: reclaim / assist / move', key = '', entries = {
                { kind = 'action', id = 'claret.order.reclaim' },
                { kind = 'action', id = 'claret.order.assist' },
                { kind = 'action', id = 'claret.order.move' },
            } },
        } }
        -- A missing preset profile may coexist with a retained keyboard
        -- profile. Do not assign new default content to old dormant IDs.
        local blocked={}
        local keyboard=Prefs.GetFromCurrentProfile('ClaretHotbuildKeyboard')
        local readable=keyboard==nil or (type(keyboard)=='table' and (keyboard.version==1 or keyboard.version==2)
            and type(keyboard.assignments)=='table')
        if readable and keyboard then
            for field in pairs(keyboard) do if field~='version' and field~='assignments' then readable=false end end
            for _,pair in pairs(keyboard.assignments) do
                if type(pair)=='table' and type(pair.preset)=='string' then blocked[pair.preset]=true end
            end
        end
        local function Reserve(action)
            if action=='ClaretHotbuild_6231' then blocked.b1=true
            elseif action=='ClaretHotbuild_6232' then blocked.b2=true end
        end
        for _,field in ipairs({'UserKeyMap','UserDebugKeyMap','UserKeyActions'}) do
            local raw=Prefs.GetFromCurrentProfile(field)
            if raw~=nil and type(raw)~='table' then readable=false
            else
                for key,value in pairs(raw or {}) do Reserve(field=='UserKeyActions' and key or value) end
            end
        end
        local mapper=import('/lua/keymap/keymapper.lua')
        for _,method in ipairs({'GetCurrentKeyMap','GetUserDebugKeyMap'}) do
            if type(mapper[method])=='function' then
                local ok,map=pcall(mapper[method])
                if not ok or (map~=nil and type(map)~='table') then readable=false
                else for _,action in pairs(map or {}) do Reserve(action) end end
            end
        end
        for i=table.getn(saved.bindings),1,-1 do
            if not readable or blocked[saved.bindings[i].id] then table.remove(saved.bindings,i) end
        end
    end
    service.model = Model.Create(saved)
    local initialUnsavedPreset=initialPresetMissing and service.model:Export() or nil
    function service:HasInitialPresets()
        return initialUnsavedPreset and import('/mods/ClaretHotbuild/modules/ProfileData.lua').Same(initialUnsavedPreset,self.model:Export())
    end
    service.contextActions = ContextActions
    service.contextModel = ContextModel.Create(Prefs.GetFromCurrentProfile('ClaretHotbuildContexts'), ContextActions)
    local keyboardBindings=KeyboardBindings.Create(service)
    service.keyboardBindings=keyboardBindings
    Adapter.RegisterActions(service.model)
    local catalog
    function service:Catalog()
        if not catalog then
            local base=Catalog.Create(__blueprints,LOC)
            local templates=import('/mods/ClaretHotbuild/modules/TemplateCatalog.lua').Create(base,function()
                return Prefs.GetFromCurrentProfile('build_templates')
            end,import('/lua/keymap/unitkeygroups.lua').unitkeygroups)
            -- Factory queue templates extend the same catalog API and stay faction-bound.
            catalog=import('/mods/ClaretHotbuild/modules/UnitTemplateCatalog.lua').Create(templates,function()
                return Prefs.GetFromCurrentProfile('build_templates_factory')
            end)
        end
        return catalog
    end
    local cycleMenu
    local lastPlacementBinding
    local lastPlacementOwner
    local adapter
    local contextTemplates
    local keys = Keys.Create()
    local continuation = import('/mods/ClaretHotbuild/modules/ContextRepeat.lua').Create(ContextActions)

    local function RunAction(action,context,id)
        if action.id=='build_templates' then
            local initialized,initError=pcall(function()
              if not contextTemplates then
                local base=Catalog.Create(__blueprints,LOC)
                local groups=import('/lua/keymap/unitkeygroups.lua').unitkeygroups
                local equivalents=import('/mods/ClaretHotbuild/modules/Equivalents.lua').Create(base,groups)
                local strict={Variants=function(_,blueprintId) return equivalents:CertainVariants(blueprintId) end}
                local templates=import('/mods/ClaretHotbuild/modules/TemplateCatalog.lua').Create(base,function()
                    return Prefs.GetFromCurrentProfile('build_templates')
                end,nil,strict,function()
                    local settings=Prefs.GetFromCurrentProfile('options') or {}
                    return settings.gui_all_race_templates~=0
                end)
                local strip
                local presenter={}
                function presenter:Show(name,records,selected,owner)
                    if not strip then strip=import('/mods/ClaretHotbuild/modules/CycleMenu.lua').Create(GetFrame(0)) end
                    strip:Show(name,records,selected,owner)
                end
                function presenter:HideNow() if strip then strip:HideNow() end end
                function presenter:Destroy() if strip then strip:Destroy(); strip=nil end end
                local function HideNative()
                    if cycleMenu then cycleMenu:HideNow() end
                    local native=import('/lua/keymap/hotbuild.lua')
                    local hide=rawget(native,'hideCycleMap')
                    if type(hide)~='function' then return false end
                    return pcall(hide)
                end
                contextTemplates=import('/mods/ClaretHotbuild/modules/ContextTemplates.lua').Create(
                    templates,Adapter.Create(templates),equivalents,presenter,HideNative,function()
                        return Prefs.GetFromCurrentProfile('options')
                    end)
              end
            end)
            if not initialized then
                WARN('[ClaretHotbuild] Context templates unavailable: '..tostring(initError))
            else
                local handled,result=contextTemplates:Run(context)
                if handled then return result end
            end
        end
        return ContextActions.Execute(action,context,id)
    end

    function service:QuickSelectionChanged(selection)
        continuation:SelectionChangedQuick(selection)
    end
    function service:BreakQuick() continuation:ClearQuick() end
    function service:TouchQuick(id) continuation:TouchQuick(id) end

    local function RememberComposite(id,action,context)
        if action.continuation=='double' then
            continuation:Clear()
        else
            continuation:Remember(id,action,context)
        end
    end


    local contextGroup = {
        land='units',air='units',navy='units',fighter='units',bomber='units',gunship='units',
        acu='builder',sacu='builder',engineer='builder',
        silo_tactical='missiles',silo_nuclear='missiles',
    }
    local function BindingContexts(binding,selection)
        -- Stinger contributes one vote. An effective Gunships row wins;
        -- only an unassigned gunship may use a Transport row instead.
        local useTransport
        return ContextActions.PresentContexts(selection,function(primary,secondary)
            if useTransport==nil then
                useTransport=not service.contextModel:ResolveRow(binding,primary)
                    and service.contextModel:ResolveRow(binding,secondary)~=nil
                for _,row in ipairs(binding.rows) do
                    if row.context==primary and row.mode=='disabled' then useTransport=false end
                end
            end
            return useTransport
        end)
    end

    local function ResolveContext(binding, selection, unitsOnly)
        if ContextActions.MatchesContext(selection,'empty') then
            if unitsOnly then return false end
            local row=service.contextModel:ResolveRow(binding,'empty')
            local id=row and row.action
            return id~=nil and id~='load_transports',id,'empty'
        end
        local count, assigned = 0, 0
        local actionId, winningKind
        local allArmy, conflict = true, false
        local present=BindingContexts(binding,selection)
        for _,kind in ipairs(ContextActions.Priority()) do
            if present[kind] then
                count=count+1
                allArmy=allArmy and ContextActions.IsArmyContext(kind)
                local row=service.contextModel:ResolveRow(binding,kind)
                local id=row and row.action
                if id and (id~='load_transports' or kind=='transport') then
                    assigned=assigned+1
                    if not CompositeSupports(id,kind) or (actionId and actionId~=id) then conflict=true end
                    actionId=id
                    if not winningKind or (contextGroup[kind] and contextGroup[kind]==contextGroup[winningKind]) then
                        winningKind=kind
                    end
                end
            end
        end
        if assigned==0 and allArmy and count>0 and not unitsOnly then
            local row=service.contextModel:ResolveRow(binding,'other')
            local id=row and row.action
            return id~=nil and id~='load_transports',id,'other',true
        end
        if assigned==0 or (unitsOnly and count==1 and not allArmy) then return false end
        -- Native loading requires a mixed selection; cargo can have no action of its own.
        if conflict or (assigned~=count and actionId~='load_transports') then return true,nil,winningKind end
        return true,actionId,winningKind
    end

    local function ExecuteRow(binding,kind,action,context,id)
        local row=service.contextModel:ResolveRow(binding,kind)
        if not row or not row.fallback or not ContextActions.IsSelection(action.id) then
            return RunAction(action,context,id)
        end
        local result,outcome=ContextActions.ExecuteWithOutcome(action,context,id)
        if outcome~='not_found' then return result end
        local fallback=ContextActions.Get(row.fallback)
        if not fallback or not CompositeSupports(row.fallback,kind) then return result end
        local fresh=adapter:Context(service.isReplay)
        fresh.absolute=context.absolute or kind=='empty'
        fresh.legacyUnits=context.legacyUnits
        fresh.resolvedContext=kind
        local fallbackResult=RunAction(fallback,fresh,id)
        return fallbackResult or result
    end

    local function RunResolved(binding,context,id,unitsOnly,targetOrderOnly)
        local matched,actionId,kind,legacyUnits=ResolveContext(binding,context.selection,unitsOnly)
        if not matched then return false end
        local action=actionId and ContextActions.Get(actionId)
        if targetOrderOnly and not ContextActions.StartsTargetOrder(action) then return false end
        context.legacyUnits=legacyUnits
        context.resolvedContext=kind
        -- All represented rows have agreed, so any of them may supply the
        -- capability (e.g. Dive on the nuclear submarine in a mixed fleet).
        context.rowsAgree=action~=nil and not legacyUnits and kind~='empty' and actionId~='load_transports'
        if not action or not CompositeSupports(actionId,kind) or not ContextActions.Available(action,context) then
            return true,false,T('hotbuild.runtime.s001')
        end
        local called,result=pcall(ExecuteRow,binding,kind,action,context,id)
        if not called then return true,false,tostring(result) end
        if result then
            RememberComposite(id,action,context)
        end
        return true,result,result and actionId or T('hotbuild.runtime.s002')
    end

    local function RunEngineerStart(binding,context,id)
        if not binding or not ContextActions.MatchesContext(context.selection,'empty') then return false end
        local row=service.contextModel:ResolveRow(binding,'empty')
        local action=row and row.action and ContextActions.Get(row.action)
        if not action or not action.special or not string.find(action.special,'^next_engineer_') then return false end
        continuation:Clear()
        local called,result=pcall(ExecuteRow,binding,'empty',action,context,id)
        if not called then return true,false,tostring(result) end
        if result then
            continuation:Remember(id,action,context)
        end
        return true,result,result and action.id or T('hotbuild.runtime.s005')
    end

    local function HasOwnSelectionRows(binding,selected)
        local assigned={}
        for _,row in ipairs(binding.rows) do
            if (row.mode or 'own')=='own' then assigned[row.context]=row.action end
        end
        for kind in pairs(selected) do
            if not assigned[kind] then return false end
        end
        return next(selected)~=nil
    end

    local function RunSelectionOverride(binding,context,id)
        if not binding or not binding.selectionOverride then return false end
        local present=BindingContexts(binding,context.selection)
        if binding.keepBuilders and (present.acu or present.sacu or present.engineer) then return false end
        local row=service.contextModel:ResolveRow(binding,'empty')
        local action=row and ContextActions.Get(row.action)
        if not action or not ContextActions.IsSelection(action.id) or not CompositeSupports(action.id,'empty') then
            return false
        end
        if ContextActions.SelectionMatches(action,context.selection)
            or (not binding.absolute and HasOwnSelectionRows(binding,present)) then
            local matched,result,message=continuation:Continue(id,context)
            if matched then return true,result,message end
            if not binding.absolute then
                matched,result,message=RunResolved(binding,context,id,false)
                if matched then return true,result,message end
            end
            return true,true,action.id
        end

        context.absolute=true
        if not ContextActions.Available(action,context) then return true,false,T('hotbuild.runtime.s001') end
        local original=context.selection or {}
        local commands=import('/lua/ui/game/commandmode.lua')
        local mode=commands.GetCommandMode()
        local replacingTargetOrder=table.getn(original)>0 and mode[1]=='order'
        local priorOrderData=mode[2]
        local replacingMove=replacingTargetOrder and priorOrderData and priorOrderData.name=='RULEUCC_Move'
            and IsKeyDown('Control')
        local priorCancel=priorOrderData and priorOrderData.isCancel
        if replacingMove then
            -- End the old cursor before changing selection so Ctrl can distinguish
            -- a Hotbuild replacement from a move the player actually issued.
            local previousMarker=priorOrderData.claretHotbuildReplacingMove
            priorOrderData.claretHotbuildReplacingMove=true
            local ended,endError=pcall(commands.EndCommandMode,true)
            priorOrderData.claretHotbuildReplacingMove=previousMarker
            if not ended then return true,false,tostring(endError) end
        end
        if table.getn(original)>0 then SelectUnits({}) end
        context.selection={}
        context.resolvedContext='empty'
        continuation:Clear()
        local matched,result,message=RunEngineerStart(binding,context,id)
        if not matched then
            local called,executed=pcall(ExecuteRow,binding,'empty',action,context,id)
            if called then
                result=executed
                message=result and action.id or T('hotbuild.runtime.s002')
                if result then RememberComposite(id,action,context) end
            else
                result=false
                message=tostring(executed)
            end
        end
        local selected=GetSelectedUnits() or {}
        if table.getn(selected)==0 then
            if table.getn(original)>0 then
                if service.selectionLock then service.selectionLock:Restore(original)
                else SelectUnits(original) end
            end
            if not row.fallback and result then result=false; message=T('hotbuild.runtime.s002') end
        elseif result and replacingTargetOrder and ContextActions.SelectionMatches(action,selected) then
            -- Selection changes can end command mode before the new order is ready.
            local currentMode=commands.GetCommandMode()
            if currentMode[1]=='order' and currentMode[2]==priorOrderData then commands.EndCommandMode(true) end
            if not binding.absolute then
                local contextOk,fresh=pcall(adapter.Context,adapter,service.isReplay)
                if contextOk then
                    local orderMatched,ordered,orderMessage=RunResolved(binding,fresh,id,false,true)
                    if orderMatched and ordered then return true,ordered,orderMessage end
                end
            end
        end
        if replacingTargetOrder and priorOrderData and not commands.GetCommandMode()[1] then
            priorOrderData.isCancel=priorCancel
            commands.StartCommandMode('order',priorOrderData)
        end
        return true,result,message
    end

    local function RunCursor(binding,context,id)
        if not binding or binding.absolute then return false end
        local row=service.contextModel:ResolveRow(binding,'cursor')
        local action=row and row.action and ContextActions.Get(row.action)
        if not action or not ContextActions.Supports(action.id,'cursor') then return false end
        local previous=context.resolvedContext
        context.resolvedContext='cursor'
        local available,eligible=pcall(ContextActions.Available,action,context)
        if not available or not eligible then context.resolvedContext=previous; return false end
        continuation:Clear()
        local called,result=pcall(ExecuteRow,binding,'cursor',action,context,id)
        context.resolvedContext=previous
        if not called then return true,false,tostring(result) end
        return true,result,result and action.id or T('hotbuild.runtime.s003')
    end

    function service:RefreshKeys()
        if self.backupRestored then return false,T('hotbuild.backup.blocked') end
        local ok, message = true, nil
        if self.model:CanWrite() then
            local preserved=self.model:GetQuarantinedIds()
            -- A dangling direct binding is still user-owned; keep it inert instead
            -- of erasing it while refreshing definitions for another preset.
            local reserved=keyboardBindings:ReservedSetIds('preset')
            if reserved then for id in pairs(reserved) do preserved[id]=true end end
            ok, message = keys:Apply(self.model:List(), preserved, not reserved)
        end
        if type(keys.ApplyAbsolute)=='function' and self.contextModel:CanSave() then
            local reserved=keyboardBindings:ReservedSetIds('composite')
            local contextKeysOk, contextKeysMessage = keys:ApplyAbsolute(self.contextModel:List(),reserved,not reserved)
            if not contextKeysOk then ok, message = contextKeysOk, contextKeysMessage end
        end
        if not keyboardBindings:GetPairError() then
            local applied,reason=keyboardBindings:Refresh()
            if applied==false then ok,message=false,reason end
        end
        if not ok then WARN('[ClaretHotbuild] ' .. tostring(message)) end
        return ok, message
    end

    function service:Start(scope)
        if self.backupRestored then return end
        scope:Defer(function()
            self.active = false
            continuation:Clear()
            if cycleMenu then cycleMenu:Destroy(); cycleMenu=nil end
            if contextTemplates then contextTemplates:Destroy(); contextTemplates=nil end
            keys:Stop()
        end)
        self.active = true
        self:RefreshKeys()
    end

    function service:Execute(id, pairedContext, chord, quickChord, shiftHeld)
        if shiftHeld==nil then
            local ok,down=pcall(IsKeyDown,16)
            shiftHeld=ok and down==true
        end
        self.unavailableDiagnostic=nil
        if not self.active or self.isReplay or IsKeyCaptureActive() then return false end
        self:Catalog():RefreshTemplates()
        if not adapter then adapter = Adapter.Create(self:Catalog()) end
        local contextOk, context = pcall(adapter.Context, adapter, self.isReplay)
        if not contextOk then
            WARN('[ClaretHotbuild] Selection context failed: ' .. tostring(context))
            self.unavailableDiagnostic={reason='context_error',details=tostring(context)}
            return false, tostring(context)
        end
        local options=ReUI.Options and ReUI.Options.Mods and ReUI.Options.Mods['ClaretCore']
        local probe=options and options.probeEnabled
        context.trace=probe and probe:Get() or false
        local activeBinding=self.model:Get(id)
        context.bindingEntries=activeBinding and activeBinding.entries or nil
        context.shiftHeld=shiftHeld==true
        local activeContext=pairedContext
        if not chord and keyboardBindings:GetPairError() then
            activeContext=activeBinding and activeBinding.grid and activeBinding.grid.context
        end
        local activeChord=chord or quickChord
        local dispatchId=activeChord and ('keyboard:pair:'..activeChord) or id
        local composite=activeContext and self.contextModel:Get(activeContext)
        local selectionMatched,selectionResult,selectionMessage=RunSelectionOverride(composite,context,dispatchId)
        if selectionMatched then return selectionResult,selectionMessage end
        local cursorMatched,cursorResult,cursorMessage=RunCursor(composite,context,dispatchId)
        if cursorMatched then return cursorResult,cursorMessage end
        local engineerMatched,engineerResult,engineerMessage=RunEngineerStart(composite,context,dispatchId)
        if engineerMatched then return engineerResult,engineerMessage end
        local continued, continuationResult, continuationMessage = continuation:Continue(dispatchId, context)
        if continued then return continuationResult, continuationMessage end
        local commandMode = import('/lua/ui/game/commandmode.lua').GetCommandMode()
        local afterBlueprint
        if lastPlacementBinding == dispatchId and commandMode[1] == 'build'
            and commandMode[2] and commandMode[2] == lastPlacementOwner then
            afterBlueprint = commandMode[2].claretEntry or commandMode[2].name
        end
        local binding = self.model:Get(id)
        local contextId = activeContext
        local kind = contextId and ContextActions.Classify(context.selection)
        local function RunContext(unitsOnly)
            if not contextId then return false end
            local composite = self.contextModel:Get(contextId)
            if not composite then return true, nil, T('hotbuild.runtime.s006')..tostring(contextId) end
            return RunResolved(composite,context,dispatchId,unitsOnly)
        end
        local matched, ok, message
        local hotbuildPriority = false
        if ContextActions.HasOrdinaryBuilder(context.selection) and binding then
            local builderContext={selection=ContextActions.OrdinaryBuilders(context.selection),isReplay=context.isReplay,
                focusArmy=context.focusArmy,orders=context.orders,plans={},sources=nil,
                bindingEntries=binding.entries,
                factorySelection=context.factorySelection,factoryTechTab=context.factoryTechTab}
            for _, entry in ipairs(binding.entries or {}) do
                if entry.kind == 'blueprint' then
                    local ok,canBuild=pcall(adapter.CanBuild,adapter,entry.id,builderContext)
                    if ok and canBuild then hotbuildPriority=true; break end
                end
            end
        end
        matched, ok, message = RunContext(true)
        local mobileFactoryPriority = ContextActions.HasMobileFactory(context.selection)
        if not matched and mobileFactoryPriority and not hotbuildPriority then matched, ok, message = RunContext() end
        if not matched and hotbuildPriority then
            ok, message = self.model:Execute(id, context, adapter, afterBlueprint)
        elseif not matched then
            matched, ok, message = RunContext()
            if not matched then ok, message = self.model:Execute(id, context, adapter, afterBlueprint) end
        end
        local newMode = import('/lua/ui/game/commandmode.lua').GetCommandMode()
        if ok and newMode[1] == 'build' and newMode[2] and (newMode[2].claretEntry or newMode[2].name) == message then
            lastPlacementBinding = dispatchId
            lastPlacementOwner = newMode[2]
            if contextTemplates then contextTemplates:HideNow() end
            -- Presentation failures must never suppress a successful build command.
            local shown,showError=pcall(function()
                local binding=self.model:Get(id)
                local records={}
                for _,entry in ipairs(binding.entries) do
                    if entry.kind=='blueprint' and adapter:CanBuild(entry.id,context) then
                        local plan=context.plans[entry.id]
                        if plan and plan.placement then table.insert(records,self:Catalog():Get(entry.id)) end
                    end
                end
                if not cycleMenu then cycleMenu=import('/mods/ClaretHotbuild/modules/CycleMenu.lua').Create(GetFrame(0)) end
                cycleMenu:Show(binding.name,records,message,newMode[2])
            end)
            if not shown then WARN('[ClaretHotbuild] Cycle preview failed: '..tostring(showError)) end
        else
            lastPlacementBinding = nil
            lastPlacementOwner = nil
            if cycleMenu then cycleMenu:Hide() end
        end
        if ok == nil then WARN('[ClaretHotbuild] ' .. tostring(message)) end
        if not ok then
            local options=ReUI.Options and ReUI.Options.Mods and ReUI.Options.Mods['ClaretCore']
            local probe=options and options.probeEnabled
            if probe and probe:Get() then
                local entries=binding and binding.entries or {}
                local parts={}
                local blueprintCount, missingCount, unbuildableCount=0,0,0
                for _,entry in ipairs(entries) do
                    if entry.kind=='blueprint' then
                        blueprintCount=blueprintCount+1
                        local present=self:Catalog():Get(entry.id)~=nil
                        if not present then missingCount=missingCount+1 end
                        local plan=context.plans[entry.id]
                        if plan==false then unbuildableCount=unbuildableCount+1 end
                        table.insert(parts,entry.id..':'..(not present and 'catalog_missing' or
                            (plan==false and 'not_buildable' or (plan and 'buildable' or 'unchecked'))))
                    else table.insert(parts,'action:'..entry.id) end
                end
                local reason
                if ok==nil then reason='execution_error'
                elseif matched then reason='context_unavailable'
                elseif not binding then reason='unknown_id'
                elseif table.getn(entries)==0 then reason='empty_preset'
                elseif table.getn(context.selection)==0 then reason='no_selection'
                elseif context.focusArmy < 1 then reason='no_focus_army'
                elseif blueprintCount>0 and missingCount==blueprintCount and blueprintCount==table.getn(entries) then reason='catalog_missing'
                elseif blueprintCount>0 and unbuildableCount+missingCount==blueprintCount and blueprintCount==table.getn(entries) then reason='not_buildable'
                else reason='no_applicable_entry' end
                self.unavailableDiagnostic={reason=reason,details='id='..tostring(id)..',selection='..tostring(table.getn(context.selection))
                    ..',focus='..tostring(context.focusArmy)..',entries='..table.concat(parts,'|')..',message='..tostring(message or 'none')}
            end
        end
        return ok, message
    end

    function service:ExecuteAbsolute(id,chord,quickChord)
        if not self.active or self.isReplay or IsKeyCaptureActive() then return false end
        local composite=self.contextModel:Get(id)
        if not composite or not composite.absolute then return false, T('hotbuild.runtime.s007') end
        local actionId
        for _,row in ipairs(composite.rows or {}) do
            if row.context=='empty' then actionId=row.action; break end
        end
        local action=actionId and CompositeSupports(actionId,'empty') and ContextActions.Get(actionId)
        if not action then return false, T('hotbuild.runtime.s008') end
        local activeChord=chord or quickChord
        local continuationId=activeChord and ('keyboard:pair:'..activeChord) or ('absolute:'..id)
        local contextOk,context=pcall(function()
            if not adapter then adapter=Adapter.Create(self:Catalog()) end
            return adapter:Context(self.isReplay)
        end)
        if not contextOk then return false, tostring(context) end
        local selectionMatched,selectionResult,selectionMessage=RunSelectionOverride(composite,context,continuationId)
        if selectionMatched then return selectionResult,selectionMessage end
        context.absolute=true
        local actual=context
        if action.continuation=='accumulate' and action.special and string.find(action.special,'^next_engineer_') then
            continuation:Clear()
            local called,result=pcall(ExecuteRow,composite,'empty',action,actual,continuationId)
            if not called then return nil,'Absolute context action failed: '..tostring(result) end
            if result then RememberComposite(continuationId,action,actual) end
            return result,result and action.id or T('hotbuild.runtime.s009')
        end
        local continued,result,message=continuation:Continue(continuationId,actual)
        if continued then return result,message end
        local called,executed=pcall(ExecuteRow,composite,'empty',action,actual,continuationId)
        if not called then return nil,'Absolute context action failed: '..tostring(executed) end
        if executed then RememberComposite(continuationId,action,actual) end
        return executed,executed and action.id or T('hotbuild.runtime.s010')
    end

    function service:KeyboardAssignments() return keyboardBindings:GetAssignments() end
    function service:KeyboardChoices() return keyboardBindings:GetChoices() end
    function service:SetKeyboardAssignment(ref,key,mods)
        local ok,message=keyboardBindings:Set(ref,key,mods)
        if ok then continuation:Clear() end
        return ok,message
    end
    function service:ClearKeyboardAssignment(ref,key,mods)
        local ok,message=keyboardBindings:Clear(ref,key,mods)
        if ok then continuation:Clear() end
        return ok,message
    end
    function service:ValidateKeyboardAssignment(ref,key,mods) return keyboardBindings:Validate(ref,key,mods) end
    function service:GetDoubleForKey(key,mods) return keyboardBindings:GetDoubleForKey(key,mods) end
    function service:GetDoubleChoices(actionId) return keyboardBindings:GetDoubleChoices(actionId) end
    function service:DoubleReceipt(key,mods,first) return keyboardBindings:DoubleReceipt(key,mods,first) end
    function service:SetDoubleForKey(key,mods,first,second,receipt)
        local ok,message=keyboardBindings:SetDoubleForKey(key,mods,first,second,receipt)
        if ok then continuation:Clear(); keyboardBindings:Refresh() end
        return ok,message
    end
    function service:ClearDoubleForKey(key,mods,receipt,first)
        local ok,message=keyboardBindings:ClearDoubleForKey(key,mods,receipt,first)
        if ok then continuation:Clear(); keyboardBindings:Refresh() end
        return ok,message
    end

    function service:ExecuteMappedPreset(id,chord) return self:Execute(id,nil,nil,chord) end
    function service:ExecuteMappedAbsolute(id,chord) return self:ExecuteAbsolute(id,nil,chord) end
    function service:ExecuteMappedComposite(id,chord) return self:ExecuteKeyboardComposite(id,nil,chord) end

    function service:SelectionLockAvailability()
        if self.active and not self.isReplay and self.selectionLock then return true end
        return false, self.selectionLockReason or 'hotbuild.selection_lock.unavailable'
    end

    function service:ExecuteKeyboardAction(actionId,chord)
        if not self.active or self.isReplay or IsKeyCaptureActive() then return false end
        if actionId=='claret_selection_lock' or actionId=='claret_selection_lock_hover' or actionId=='claret_select_locked' then
            local available, reason = self:SelectionLockAvailability()
            if not available then return false,T(reason) end
            local toggle=self.selectionLock.Toggle
            if actionId=='claret_select_locked' then toggle=self.selectionLock.SelectLocked
            elseif actionId=='claret_selection_lock_hover' then toggle=self.selectionLock.ToggleHovered end
            if type(toggle)~='function' then return false,T('hotbuild.selection_lock.unavailable') end
            local ok,toggled=pcall(toggle,self.selectionLock)
            if not ok then
                if self.selectionLockFail then self.selectionLockFail(toggled) end
                return false,T('hotbuild.selection_lock.unavailable')
            end
            if toggled then self.selectionLockView:Wake() end
            return toggled,toggled and actionId or T('hotbuild.runtime.s012')
        end
        local action=ContextActions.Get(actionId)
        if not action then return false,T('hotbuild.runtime.s011') end
        local good,context=pcall(function()
            if not adapter then adapter=Adapter.Create(self:Catalog()) end
            return adapter:Context(self.isReplay)
        end)
        if not good then
            TraceNativeOrder(action,nil,nil,chord,'context_error',false,context)
            return false,tostring(context)
        end
        context.keyboardAction=true
        local double=chord and keyboardBindings:GetDouble(chord)
        local second=double and double.first==actionId and ContextActions.Get(double.second)
        local stopPair
        if second and (actionId=='stop' or actionId=='soft_stop') then
            -- The saved order of this pair does not change its selection-based behavior.
            second=context.factorySelection and ContextActions.Get('stop') or nil
            stopPair=second~=nil
            actionId=second and 'soft_stop' or 'stop'
            action=ContextActions.Get(actionId)
        end
        if second and second.id=='load_transports' then
            continuation:Clear()
            if ContextActions.Available(second,context) then
                action=second
                actionId=second.id
            end
            second=nil
        end
        if ContextActions.Supports(actionId,'empty') then context.absolute=true end
        local id='keyboard:action:'..actionId
        local quickId=chord and ('keyboard:pair:'..chord) or id
        local quickHandled,quickResult,quickMessage=continuation:ContinueQuick(quickId,context,id)
        if quickHandled then
            TraceNativeOrder(action,second,context,chord,'repeat',quickResult,not quickResult and quickMessage or nil)
            return quickResult,quickMessage
        end
        if not ContextActions.Available(action,context) then
            TraceNativeOrder(action,second,context,chord,'unavailable',false)
            return false,T('hotbuild.runtime.s012')
        end
        local continued,result,message=continuation:Continue(id,context)
        if continued then return result,message end
        local stopReceipt=stopPair and continuation:BeginStopQuick(context)
        local called,executed=pcall(RunAction,action,context,id)
        if stopPair then
            continuation:FinishStopQuick(stopReceipt,quickId,second,context,called and executed)
        end
        if not called then
            TraceNativeOrder(action,second,context,chord,'execution_error',false,executed)
            return false,tostring(executed)
        end
        if executed then
            continuation:Remember(id,action,context)
            if second and not stopPair then
                -- Native selection commands do not acknowledge that an ACU
                -- was actually selected. Never arm its orders on a failed or
                -- mixed selection, even if the command itself returned success.
                local canRepeat=true
                if actionId=='select_acu' or actionId=='select_acu_only' then
                    local selected=GetSelectedUnits() or {}
                    canRepeat=table.getn(selected)==1 and ContextActions.MatchesContext(selected,'acu')
                end
                if canRepeat then continuation:RememberQuick(quickId,second,context,true) end
            end
        end
        TraceNativeOrder(action,second,context,chord,'first',executed)
        return executed,executed and actionId or T('hotbuild.runtime.s013')
    end

    function service:ExecuteKeyboardComposite(compositeId,chord,quickChord)
        if not self.active or self.isReplay or IsKeyCaptureActive() then return false end
        local composite=self.contextModel:Get(compositeId)
        if not composite then return false,T('hotbuild.runtime.s014') end
        if composite.absolute then return self:ExecuteAbsolute(compositeId,chord,quickChord) end
        local good,context=pcall(function()
            if not adapter then adapter=Adapter.Create(self:Catalog()) end
            return adapter:Context(self.isReplay)
        end)
        if not good then return false,tostring(context) end
        local activeChord=chord or quickChord
        local continuationId=activeChord and ('keyboard:pair:'..activeChord) or ('keyboard:composite:'..compositeId)
        local selectionMatched,selectionResult,selectionMessage=RunSelectionOverride(composite,context,continuationId)
        if selectionMatched then return selectionResult,selectionMessage end
        local cursorMatched,cursorResult,cursorMessage=RunCursor(composite,context,continuationId)
        if cursorMatched then return cursorResult,cursorMessage end
        local engineerMatched,engineerResult,engineerMessage=RunEngineerStart(composite,context,continuationId)
        if engineerMatched then return engineerResult,engineerMessage end
        local continued,continueResult,continueMessage=continuation:Continue(continuationId,context)
        if continued then return continueResult,continueMessage end
        local matched,result,message=RunResolved(composite,context,continuationId,false)
        if matched then return result,message end
        return false,T('hotbuild.runtime.s015')
    end

    function service:ExecuteKeyboardPair(chord,shiftHeld)
        if not self.active or self.isReplay or IsKeyCaptureActive() then return false end
        if shiftHeld==nil then
            local ok,down=pcall(IsKeyDown,16)
            shiftHeld=ok and down==true
        end
        local pair=keyboardBindings:GetPair(chord)
        if not pair then return false,T('hotbuild.runtime.s016') end
        if pair.preset and not pair.action then return self:Execute(pair.preset,pair.composite,chord,nil,shiftHeld) end
        if pair.preset then
            self:Catalog():RefreshTemplates()
            local binding=self.model:Get(pair.preset)
            local eligible=false
            if not adapter then adapter=Adapter.Create(self:Catalog()) end
            local contextOk,context=pcall(adapter.Context,adapter,self.isReplay)
            if binding and contextOk and ContextActions.HasOrdinaryBuilder(context.selection) then
                local builders={selection=ContextActions.OrdinaryBuilders(context.selection),isReplay=context.isReplay,
                    focusArmy=context.focusArmy,orders=context.orders,plans={},sources=nil,
                    bindingEntries=binding.entries,
                    factorySelection=context.factorySelection,factoryTechTab=context.factoryTechTab}
                for _,entry in ipairs(binding.entries or {}) do
                    if entry.kind=='blueprint' then
                        local ok,canBuild=pcall(adapter.CanBuild,adapter,entry.id,builders)
                        if ok and canBuild then eligible=true; break end
                    end
                end
            end
            if eligible then
                -- A build press consumes the action route, not a queued
                -- double press waiting to execute after the build.
                continuation:ClearQuick()
                return self:Execute(pair.preset,pair.composite,chord,nil,shiftHeld)
            end
        end
        -- The unbuildable preset fallback is the same keyboard action as a
        -- standalone assignment, including its timed one-shot continuation
        -- and the explicit transport+cargo loading exception.
        if pair.action then return self:ExecuteKeyboardAction(pair.action,chord) end
        if pair.preset then return self:Execute(pair.preset,pair.composite,chord,nil,shiftHeld) end
        if pair.composite then return self:ExecuteKeyboardComposite(pair.composite,chord) end
        return false,T('hotbuild.runtime.s017')
    end

    function service:ExecuteFactoryShift(chord,nativeAction)
        if IsKeyCaptureActive() then return false end
        if self.active and not self.isReplay then
            -- This is a distinct physical chord, even when it has no native
            -- fallback outside the factory context.
            continuation:ClearQuick()
            if not adapter then adapter=Adapter.Create(self:Catalog()) end
            local ok,context=pcall(adapter.Context,adapter,self.isReplay)
            local pair=keyboardBindings:GetPair(chord)
            if ok and context.factorySelection and pair and pair.preset then
                local options=ReUI.Options and ReUI.Options.Mods and ReUI.Options.Mods['ClaretCore']
                local probe=options and options.probeEnabled
                if probe and probe:Get() then
                    LOG('[Claret][keys] factory_shift_intercept chord='..chord..' active=true')
                end
                local executed,message = self:Execute(pair.preset,pair.composite,chord,nil,true)
                if executed then return executed,message end
            end
        end
        if type(nativeAction)=='string' and type(ConExecute)=='function' then
            ConExecute(nativeAction)
            return true
        end
        return false
    end

    -- New IDs must not adopt a dormant raw pair or saved native wrapper.
    local function NewSetBlock(kind, model, binding)
        if type(binding)~='table' or type(binding.id)~='string' or model:Get(binding.id) then return end
        local used, why = keyboardBindings:ReservedSetIds(kind)
        if not used then return why end
        if used[binding.id] then return T('hotbuild.identity.reserved') end
    end

    function service:NextBindingId(kind)
        local model = kind=='preset' and self.model or self.contextModel
        local used,why=keyboardBindings:ReservedSetIds(kind)
        if not used then return nil,why end
        return model:NextId(used)
    end

    function service:ValidatePreset(binding)
        local blocked=NewSetBlock('preset',self.model,binding)
        if blocked then return false,blocked end
        if not self.model:CanWrite() then return false, T('hotbuild.runtime.s018') end
        local candidate=Model.Create(self.model:Export())
        local ok,message=candidate:Put(binding)
        if not ok then return false,message end
        local previous=self.model:Get(binding.id)
        if previous and table.getn(previous.entries)==table.getn(binding.entries or {}) then
            local unchanged=true
            for index,entry in ipairs(previous.entries) do
                local nextEntry=binding.entries[index]
                if not nextEntry or entry.kind~=nextEntry.kind or entry.id~=nextEntry.id then unchanged=false; break end
            end
            if unchanged then return true end
        end
        local warning
        for _,paired in ipairs(keyboardBindings:PairedBindings(candidate)) do
            if paired.id==binding.id then
                local valid,why,details=Compatibility.ValidateBinding(paired,self.contextModel,self:Catalog())
                if not valid then return false,why,details end
                warning=warning or why
            end
        end
        return true,warning
    end

    -- A prompt owns a particular set and the precise assignments it lists.
    -- Compare plain snapshots before the first profile write; this is not a
    -- generalized profile switch or a new persistence mechanism.
    function service:PrepareDelete(kind,id)
        local model,field
        if kind=='preset' then model=self.model; field='ClaretHotbuild'
        elseif kind=='composite' then model=self.contextModel; field='ClaretHotbuildContexts'
        else return nil,T('hotbuild.identity.unreadable') end
        local row=model:Get(id)
        if not row then return nil,T('hotbuild.keyboard_bindings.s037') end
        local assignments,why=keyboardBindings:DeleteReceipt(kind,id)
        if not assignments then return nil,why end
        local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
        local receipt,known=plain.PlainCopy({kind=kind,id=id,record=row,assignments=assignments,
            saved=Prefs.GetFromCurrentProfile(field)})
        if not known then return nil,T('hotbuild.identity.unreadable') end
        if receipt.saved~=nil then
            local stored=kind=='preset' and Model.Create(receipt.saved) or ContextModel.Create(receipt.saved,ContextActions)
            if not plain.Same(stored:Export(),model:Export()) then return nil,T('hotbuild.keyboard_bindings.s037') end
        elseif kind~='preset' or not initialUnsavedPreset or not plain.Same(initialUnsavedPreset,model:Export()) then
            -- A removed persisted profile is not the never-saved default model.
            return nil,T('hotbuild.keyboard_bindings.s037')
        end
        return receipt
    end
    local function CheckDelete(self,kind,id,receipt)
        local live,why=self:PrepareDelete(kind,id)
        if not live then return false,why end
        if receipt~=nil then
            local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
            local copy,known=plain.PlainCopy(receipt)
            if not known or type(copy)~='table' or not plain.Same(copy,live) then return false,T('hotbuild.keyboard_bindings.s037') end
        elseif table.getn(live.assignments.keys)>0 then return false,T('hotbuild.runtime.s025') end
        return true,nil,live.assignments
    end

    local function DeleteWrite(field,before,after)
        local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
        local old,oldKnown=plain.PlainCopy(before)
        local proposed,newKnown=plain.PlainCopy(after)
        if not oldKnown or not newKnown then return nil end
        return {field=field,original=before,before=old,after=proposed}
    end
    local function ProfileMatches(write,value)
        local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
        local current,known=plain.PlainCopy(Prefs.GetFromCurrentProfile(write.field))
        return known and plain.Same(current,value)
    end
    local function RestoreDeletedProfile(write)
        if not ProfileMatches(write,write.before) then
            -- Another owner may have changed the profile inside a save hook.
            -- Do not overwrite that third value when compensating our write.
            if not ProfileMatches(write,write.after) then return false end
            local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
            local original,known=plain.PlainCopy(write.original)
            local value=write.before
            if known and plain.Same(original,value) then value=write.original end
            if not pcall(Prefs.SetToCurrentProfile,write.field,value) then return false end
        end
        return pcall(SavePreferences) and ProfileMatches(write,write.before)
    end

    -- Save only after validation of the entire proposed configuration.
    function service:Commit(binding, removeId, receipt)
        if not self.model:CanWrite() then return false, T('hotbuild.runtime.s018') end
        if not removeId and type(binding)=='table' and type(binding.name)=='string' and string.find(binding.name, '[^ -~]') then
            return false, T('hotbuild.runtime.s019')
        end
        local deleteAssignments
        if removeId then
            local owned,reason,assignments=CheckDelete(self,'preset',removeId,receipt)
            if not owned then return false,reason end
            deleteAssignments=assignments
        end
        local blocked=NewSetBlock('preset',self.model,binding)
        if blocked then return false,blocked end
        local candidate = Model.Create(self.model:Export())
        local ok, message
        if removeId then ok, message = candidate:Delete(removeId)
        else ok, message = candidate:Put(binding) end
        if not ok then return false, message end
        local compatibilityMessage
        if binding then
            local compatible,message=self:ValidatePreset(binding)
            if not compatible then return false,message end
            compatibilityMessage=message
        end
        ok, message = keys:Validate(candidate:List())
        if not ok then return false, message end
        local before = self.model:Export()
        if removeId then before=Prefs.GetFromCurrentProfile('ClaretHotbuild') end
        local exported = candidate:Export()
        local deletion=removeId and DeleteWrite('ClaretHotbuild',before,exported)
        if removeId and not deletion then return false,T('hotbuild.identity.unreadable') end
        initialUnsavedPreset=nil -- from the first attempted preset write onwards
        ok, message = pcall(function()
            Prefs.SetToCurrentProfile('ClaretHotbuild', exported)
            SavePreferences()
        end)
        if not ok then
            if removeId then
                if not RestoreDeletedProfile(deletion) then return false,T('hotbuild.faf.restore_error') end
            else Prefs.SetToCurrentProfile('ClaretHotbuild', before) end
            return false, 'Could not save: ' .. tostring(message)
        end
        if deletion and not ProfileMatches(deletion,deletion.after) then return false,T('hotbuild.faf.restore_error') end
        if removeId and not keyboardBindings:GetPairError() then
            local cleared,clearMessage=keyboardBindings:ClearPresetAssignments(removeId,deleteAssignments)
            if not cleared then
                if not RestoreDeletedProfile(deletion) then return false,T('hotbuild.faf.restore_error') end
                return false,clearMessage
            end
        end
        if deletion and not ProfileMatches(deletion,deletion.after) then return false,T('hotbuild.faf.restore_error') end
        if removeId then self.model:Delete(removeId) else self.model:Put(binding) end
        continuation:Clear()
        self:RefreshKeys()
        return true, compatibilityMessage or T('hotbuild.runtime.s021')
    end

    function service:RegisterAction(definition)
        return self.model:RegisterAction(definition)
    end

    function service:CommitContext(binding, removeId, receipt)
        if not self.contextModel:CanSave() then return false, T('hotbuild.runtime.s022') end
        local deleteAssignments
        if removeId then
            local owned,reason,assignments=CheckDelete(self,'composite',removeId,receipt)
            if not owned then return false,reason end
            deleteAssignments=assignments
        end
        local blocked=NewSetBlock('composite',self.contextModel,binding)
        if blocked then return false,blocked end
        local before=Prefs.GetFromCurrentProfile('ClaretHotbuildContexts')
        local candidate=ContextModel.Create(self.contextModel:Export(),ContextActions)
        local ok,message
        if removeId then ok,message=candidate:Delete(removeId) else ok,message=candidate:Put(binding) end
        if not ok then return false,message end
        local compatibilityMessage
        if binding then
            local compatible, message, details = Compatibility.ValidateContext(candidate:Get(binding.id), keyboardBindings:PairedBindings(self.model), self:Catalog())
            if not compatible then return false, message, details end
            compatibilityMessage=message
        end
        local exported=candidate:Export()
        local deletion=removeId and DeleteWrite('ClaretHotbuildContexts',before,exported)
        if removeId and not deletion then return false,T('hotbuild.identity.unreadable') end
        ok,message=pcall(function()
            Prefs.SetToCurrentProfile('ClaretHotbuildContexts',exported)
            SavePreferences()
        end)
        if not ok then
            if removeId then
                if not RestoreDeletedProfile(deletion) then return false,T('hotbuild.faf.restore_error') end
            else Prefs.SetToCurrentProfile('ClaretHotbuildContexts',before) end
            return false,T('hotbuild.runtime.s026')..tostring(message)
        end
        if deletion and not ProfileMatches(deletion,deletion.after) then return false,T('hotbuild.faf.restore_error') end
        if removeId and not keyboardBindings:GetPairError() then
            local cleared,clearMessage=keyboardBindings:ClearCompositeAssignments(removeId,deleteAssignments)
            if not cleared then
                if not RestoreDeletedProfile(deletion) then return false,T('hotbuild.faf.restore_error') end
                return false,clearMessage
            end
        end
        if deletion and not ProfileMatches(deletion,deletion.after) then return false,T('hotbuild.faf.restore_error') end
        self.contextModel=candidate
        continuation:Clear()
        self:RefreshKeys()
        return true,compatibilityMessage or T('hotbuild.runtime.s027')
    end

    function service:OpenContextEditor(parent,layout,memory)
        if self.backupRestored then return self:OpenKeyboardEditor(parent,layout) end
        if self.editor and not IsDestroyed(self.editor) then return self.editor end
        continuation:Clear()
        if cycleMenu then cycleMenu:Hide() end
        keys:Stop()
        local window
        local ok,err=pcall(function()
            window=import('/mods/ClaretHotbuild/modules/ContextEditor.lua').Create(parent,self,layout,memory)
        end)
        if not ok then self:RefreshKeys(); error(err) end
        self.editor=window
        local oldDestroy=window.OnDestroy
        window.OnDestroy=function(control)
            self.editor=nil
            oldDestroy(control)
            self:RefreshKeys()
        end
        return window
    end

    function service:OpenEditor(parent, layout, memory)
        if self.backupRestored then return self:OpenKeyboardEditor(parent,layout) end
        if self.editor and not IsDestroyed(self.editor) then return self.editor end
        if keyboardBindings.firstInstalled then
            memory=memory or {}
            memory.bindingId=keyboardBindings.firstInstalled
            keyboardBindings.firstInstalled=nil
        end
        continuation:Clear()
        if cycleMenu then cycleMenu:Hide() end
        keys:Stop()
        self:Catalog():RefreshTemplates()
        local Editor = import('/mods/ClaretHotbuild/modules/Editor.lua')
        local window
        local ok, openError = pcall(function() window = Editor.Create(parent, self, layout, memory) end)
        if not ok then self:RefreshKeys(); error(openError) end
        self.editor = window
        local oldDestroy = window.OnDestroy
        window.OnDestroy = function(control)
            self.editor = nil
            oldDestroy(control)
            self:RefreshKeys()
        end
        return window
    end

    function service:OpenKeyboardEditor(parent,layout,perf)
        if self.editor and not IsDestroyed(self.editor) then return self.editor end
        local prepareStart=perf and perf:Now()
        continuation:Clear()
        if cycleMenu then cycleMenu:Hide() end
        keys:Stop()
        if perf then perf:Add('runtime_prepare',prepareStart); perf:Emit('runtime_prepare') end
        local window
        local ok,err=pcall(function()
            window=import('/mods/ClaretHotbuild/modules/KeyboardEditor.lua').Create(parent,keyboardBindings,layout,perf)
        end)
        if not ok then self:RefreshKeys(); error(err) end
        self.editor=window
        local oldDestroy=window.OnDestroy
        window.OnDestroy=function(control)
            self.editor=nil
            oldDestroy(control)
            local measuring=perf and perf:Enabled()
            local closeStart=measuring and perf:Now()
            self:RefreshKeys()
            if measuring then perf:Add('close_refresh',closeStart); perf:Emit('close_refresh') end
        end
        return window
    end

    function service:Destroy()
        self.active = false
        continuation:Clear()
        if self.editor and not IsDestroyed(self.editor) then self.editor:Destroy() end
        self.editor = nil
        if cycleMenu then cycleMenu:Destroy(); cycleMenu=nil end
        if contextTemplates then contextTemplates:Destroy(); contextTemplates=nil end
        keys:Stop()
        if current == self then current = nil end
    end

    for _, warning in ipairs(service.model:GetLoadWarnings()) do WARN('[ClaretHotbuild] ' .. warning) end
    for _, warning in ipairs(service.contextModel:GetLoadWarnings()) do WARN('[ClaretHotbuild] ' .. warning) end
    current = service
    service:RefreshKeys()
    return service
end
