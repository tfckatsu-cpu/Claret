-- Build a deterministic, read-only proposal from the active map. Source
-- registrations and saved groups are data, never executable import scripts.
local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
local function SortedKeys(values)
    local result={}
    for key in pairs(values) do table.insert(result,key) end
    table.sort(result)
    return result
end

local function SameRows(saved,rows)
    if not saved or table.getn(saved)~=table.getn(rows) then return false end
    for i,row in ipairs(rows) do
        local old=saved[i]
        if old.context~=row.context or old.action~=row.action or old.quickRepeat or old.fallback
            or (old.mode or 'own')~=(row.mode or 'own') then return false end
    end
    return true
end

local function SetStore(model,reserved,additions)
    local saved=model:List()
    return function(binding)
        for _,old in ipairs(saved) do
            if binding.rows then
                if not old.absolute and not old.keepBuilders and old.selectionOverride==binding.selectionOverride
                    and SameRows(old.rows,binding.rows) then return old end
            elseif plain.Same(old.grid,binding.grid) and plain.Same(old.entries,binding.entries) then
                return old
            end
        end
        binding.id=model:NextId(reserved)
        if not binding.id then return nil,'hotbuild.transfer.full' end
        if not model:Put(binding) then return nil,'hotbuild.transfer.invalid' end
        local added=model:Get(binding.id)
        table.insert(saved,added)
        table.insert(additions,added)
        return added
    end
end

local function ReadSources(runtime,env)
    local prefs=import('/lua/user/prefs.lua')
    local model=import('/mods/ClaretHotbuild/modules/Model.lua')
    local contexts=import('/mods/ClaretHotbuild/modules/ContextModel.lua')
    for _,field in ipairs({'UserKeyMap','UserDebugKeyMap','UserKeyActions'}) do
        local raw=prefs.GetFromCurrentProfile(field)
        if raw~=nil and type(raw)~='table' then return nil,'hotbuild.transfer.damaged' end
    end
    local source,ok=plain.PlainCopy({
        profile=type(GetPreference)=='function' and GetPreference('profile.current') or nil,
        presets=prefs.GetFromCurrentProfile('ClaretHotbuild'),
        contexts=prefs.GetFromCurrentProfile('ClaretHotbuildContexts'),
        overhaul=prefs.GetFromCurrentProfile('hotbuildoverhaul'),
        keyboard=prefs.GetFromCurrentProfile('ClaretHotbuildKeyboard'),
        actions=env.actions,maps=env.maps,
    })
    if not ok or not plain.Same(source.keyboard and source.keyboard.assignments or {},env.pairs) then
        return nil,'hotbuild.transfer.damaged'
    end
    local actual=runtime.model:Export()
    if not source.presets and not runtime:HasInitialPresets() then return nil,'hotbuild.transfer.changed' end
    local presetModel=model.Create(source.presets or actual)
    local contextModel=contexts.Create(source.contexts,runtime.contextActions)
    if not presetModel:CanWrite() or not contextModel:CanSave()
        or next(presetModel:GetQuarantine()) or next(contextModel:GetQuarantine()) then
        return nil,'hotbuild.transfer.damaged'
    end
    if not plain.Same(presetModel:Export(),actual)
        or not plain.Same(contextModel:Export(),runtime.contextModel:Export()) then
        return nil,'hotbuild.transfer.changed'
    end
    return source,presetModel,contextModel
end

local function Index(env)
    local owners,debug,generated,spellings={},{},{},{}
    for index,map in ipairs(env.maps) do
        for key,id in pairs(map) do
            assert(type(key)=='string' and type(id)=='string')
            local chord=env.normalize(key)
            if index==2 or index==4 then debug[chord]=true end
            -- KeyboardMaps.Edit replaces every spelling of a physical
            -- chord. Preserve duplicate aliases even when the IDs match.
            if owners[chord] and (owners[chord]~=id or spellings[chord]~=key) then
                owners[chord]=true
            else
                owners[chord],spellings[chord]=id,key
            end
        end
    end
    for key,definition in pairs(env.generated) do
        local chord=env.normalize(key)
        if generated[chord] then generated[chord]=true else generated[chord]=definition end
    end
    return owners,debug,generated
end

-- Generated modifiers disappear with the source action. Only materialize
-- matching commands on free keys. Never displace an explicit Shift/Alt key.
local function Family(env,owners,debug,generated,key,definition)
    local chord=env.normalize(key)
    local family={chord}
    if chord=='' or key~=chord or debug[chord] or owners[chord]==true then return end
    local competing=generated[chord]
    if competing and (competing==true or not definition or competing.action~=definition.action) then return end
    if definition then
        for _,modifier in ipairs({'Ctrl','Shift','Alt'}) do
            local raw=modifier..'-'..key
            local target=env.normalize(raw)
            local auto=env.generated[raw]
            if target~=chord and auto and not owners[target] then
                if generated[target]~=auto or auto.action~=definition.action then return end
                table.insert(family,target)
            end
        end
    end
    local displaced,ask={},false
    for _,target in ipairs(family) do
        local wrapper=env.pairId(target)
        local saved=env.pairs[target]
        local registered=env.actions[wrapper]
        if owners[target]==true or debug[target] then return end
        if registered~=nil and not plain.Same(registered,{action=env.pairScript(target),category='Claret Hotbuild'}) then return end
        if saved or registered then
            -- A live wrapper on another spelling or key must never be repurposed.
            for _,map in ipairs(env.maps) do
                for _,owner in pairs(map) do if owner==wrapper then return end end
            end
            if saved then
                if not env.validSlot(saved) then return end
                local label=env.label({kind='pair',id=target})
                if saved.doubleSecond then
                    label=label..' → '..env.label({kind='action',id=saved.doubleSecond})
                end
                table.insert(displaced,target..' · '..label)
                -- A slot without its registration needs explicit confirmation.
                if not registered then ask=true end
            end
        end
    end
    return family,next(displaced) and table.concat(displaced,', ') or nil,ask
end

-- Some Mex Rebuild Hotkey actions are plain selection commands. Check
-- their owner before matching commands, without freeing any occupied key.
local function IsMexRebuildHotkey(definition)
    if type(definition)~='table' then return false end
    local category,command=definition.category,definition.action
    return (type(category)=='string' and string.lower(category)=='mex rebuild hotkey')
        or (type(command)=='string' and string.find(string.lower(command),'/mods/mex rebuild hotkey/',1,true)~=nil)
end

function Plan(runtime,env)
    local source,model,contexts=ReadSources(runtime,env)
    if not source then return nil,model end
    local plan={source=source,additions={},composites={},changes={},rows={},kept={},ownership={},proposed=env.pairs,
        dependencies=0}
    local kb=runtime.keyboardBindings
    local presets=kb:ReservedSetIds('preset')
    local sets=kb:ReservedSetIds('composite')
    if not presets or not sets then return nil,'hotbuild.identity.unreadable' end
    local addPreset=SetStore(model,presets,plan.additions)
    local addSet=SetStore(contexts,sets,plan.composites)
    local resolve=import('/mods/ClaretHotbuild/modules/TransferActions.lua').Resolver(runtime,source.overhaul)
    local owners,debug,generated=Index(env)
    local effective=env.maps[3]
    local function External(key,id)
        local binding=env.bindings[key]
        if not binding or env.actions[id]~=nil then return true end
        -- Hooks can add actions directly to FAF's catalog, outside UserKeyActions.
        local command=type(binding)=='table' and binding.action
        if type(command)~='string' then return false end
        command=string.lower(command)
        return string.find(command,'/mods/',1,true)~=nil or string.find(command,'reui.',1,true)~=nil
    end
    local function Keep(chord,previous,reason,detail,choice,details)
        local id=effective[chord]
        local external=reason~='hotbuild.transfer.existing' and not debug[env.normalize(chord)]
            and External(chord,id)
        if external then
            plan.dependencies=plan.dependencies+1
            if reason=='hotbuild.transfer.native' then reason='hotbuild.transfer.needsMod' end
        end
        local label=env.text(reason)
        if detail then label=label..' · '..detail end
        table.insert(plan.kept,{chord=chord,previous=previous,name=label,choice=choice,dependency=external,details=details})
    end
    local function Visit(key,id)
        local definition=env.bindings[key]
        if IsMexRebuildHotkey(definition or env.actions[id]) then return end
        local chord=env.normalize(key)
        if env.own[id] or string.find(id,'^Claret') then
            Keep(key,env.own[id] and env.label(env.own[id]) or env.actionName(id) or id,'hotbuild.transfer.existing')
            return
        end
        local previous=env.actionName(id) or id
        if string.sub(chord,-1)=='-' then
            Keep(key,previous,'hotbuild.transfer.modifier')
            return
        end
        local family,displaced,ask=Family(env,owners,debug,generated,key,definition)
        if not family then
            local slot=env.pairs[chord] and env.label({kind='pair',id=chord})
            Keep(key,previous,debug[chord] and 'hotbuild.transfer.native' or 'hotbuild.transfer.conflict',slot)
            return
        end
        local ok,spec,missing=pcall(resolve,id,definition or env.actions[id])
        if not ok or not spec then
            local why=(not ok or missing) and 'hotbuild.transfer.invalid'
                or (definition and 'hotbuild.transfer.native' or 'hotbuild.transfer.unknown')
            Keep(key,previous,why,missing)
            return
        end
        local notes={}
        if displaced then table.insert(notes,env.text('hotbuild.transfer.detach')..' '..displaced) end
        if spec.omitted then table.insert(notes,env.text('hotbuild.transfer.omit')..' '..spec.omitted) end
        if spec.note then table.insert(notes,env.text(spec.note)) end
        if spec.recovered then table.insert(notes,env.text('hotbuild.transfer.recovered')) end
        local details={}
        if spec.composite then
            if spec.nameKey then spec.composite.name=env.text(spec.nameKey) end
            for _,row in ipairs(spec.composite.rows) do
                local label=env.label({kind='action',id=row.action})
                table.insert(details,env.text('hotbuild.context.'..row.context)..' → '..label)
            end
        end
        local choice=env.choices[key]
        if choice==false or (choice~=true and (ask or spec.omitted or spec.optIn)) then
            if spec.preset then table.insert(details,1,spec.preset.name) end
            if spec.action then table.insert(details,env.label({kind='action',id=spec.action})) end
            if spec.second then table.insert(details,env.label({kind='action',id=spec.second})) end
            Keep(key,previous,'hotbuild.transfer.skipped',next(notes) and table.concat(notes,' · ') or nil,key,
                table.concat(details,'\n'))
            return
        end
        local pair={action=spec.action,doubleFirst=spec.second and spec.action,doubleSecond=spec.second}
        local names={}
        for _,kind in ipairs({'preset','composite'}) do
            if spec[kind] then
                local add=kind=='preset' and addPreset or addSet
                local saved,why=add(spec[kind])
                if not saved then
                    if why=='hotbuild.transfer.full' or pair.preset then return why end
                    Keep(key,previous,why)
                    return
                end
                pair[kind]=saved.id
                if kind=='preset' then plan.first=plan.first or saved.id end
                table.insert(names,saved.name)
            end
        end
        if pair.preset and pair.composite then
            local linked=model:Get(pair.preset)
            linked.grid.context=pair.composite
            local compatibility=import('/mods/ClaretHotbuild/modules/Compatibility.lua')
            if not compatibility.ValidateBinding(linked,contexts,runtime:Catalog()) then return 'hotbuild.transfer.invalid' end
        end
        if spec.action then table.insert(names,env.label({kind='action',id=spec.action})) end
        if spec.second then table.insert(names,env.label({kind='action',id=spec.second})) end
        local name=table.concat(names,spec.second and ' → ' or ' · ')
        local warning=next(notes) and table.concat(notes,' · ') or nil
        if warning then table.insert(details,1,warning) end
        if spec.dependency then plan.dependencies=plan.dependencies+1 end
        for _,target in ipairs(family) do
            local wrapper=env.pairId(target)
            local receipt=env.receipt({kind='transfer',id=wrapper},target,env)
            if not receipt or plan.changes[target] then return 'hotbuild.transfer.changed' end
            plan.ownership[target]=receipt
            plan.proposed[target]=pair
            plan.changes[target]={replace=true,id=wrapper}
            table.insert(plan.rows,{chord=target,previous=previous,name=name,details=table.concat(details,'\n'),
                choice=key,warning=warning,dependency=spec.dependency,fromMod=External(key,id)})
        end
    end
    for _,key in ipairs(SortedKeys(effective)) do
        local why=Visit(key,effective[key])
        if why then return nil,why end
    end
    local quiet={[env.text('hotbuild.transfer.native')]=true,[env.text('hotbuild.transfer.existing')]=true}
    table.sort(plan.rows,function(a,b)
        if a.fromMod~=b.fromMod then return a.fromMod end
        if (a.warning~=nil)~=(b.warning~=nil) then return a.warning~=nil end
        if a.choice~=b.choice then return a.choice<b.choice end
        if a.chord==a.choice then return b.chord~=b.choice end
        if b.chord==b.choice then return false end
        return a.chord<b.chord
    end)
    table.sort(plan.kept,function(a,b)
        if (a.choice~=nil)~=(b.choice~=nil) then return a.choice~=nil end
        if a.dependency~=b.dependency then return a.dependency end
        if quiet[a.name]~=quiet[b.name] then return quiet[b.name]==true end
        return a.chord<b.chord
    end)
    return plan
end

-- A save hook can write another binding before raising an error. Revert
-- only what this transfer still owns. Retain later edits to individual keys
-- and refuse to replace a newer set list with an earlier snapshot.
function RestoreValue(field,before,attempted,current)
    if plain.Same(current,before) then return before,true end
    if plain.Same(current,attempted) then return before,true end
    if field=='UserKeyMap' or field=='UserDebugKeyMap' or field=='UserKeyActions' then
        if type(current)~='table' or type(attempted)~='table' then return current,false end
        local restored,ok=plain.PlainCopy(current)
        if not ok then return current,false end
        local complete=true
        for key,value in pairs(attempted) do
            local old=before and before[key]
            if not plain.Same(value,old) then
                if plain.Same(current[key],value) then restored[key]=old
                elseif not plain.Same(current[key],old) then complete=false end
            end
        end
        if before==nil and not next(restored) then return nil,complete end
        return restored,complete
    end
    return current,false
end
