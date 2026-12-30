-- Render the normal editors with small deterministic examples. No runtime,
-- live profile, key writer or order handler is passed to these views.
local function T(key) return ReUI.ClaretCore.Localization.Text(key) end
local function SampleCatalog(scene)
    local records,byId={},{}
    local function Family(label,kind,ids)
        local row={}
        for i,faction in ipairs({'UEF','AEON','CYBRAN','SERAPHIM'}) do
            local id=ids[i]
            local name=T('hotbuild.tour.'..label)
            local item={id=id,name=name,search=name..' '..id,kind=kind,tech='T1',faction=faction,
                icon='/icons/units/'..id..'_icon.dds'}
            table.insert(records,item)
            byId[id]=item
            row[faction]=id
        end
        return row
    end
    local factory=Family('factory','STRUCTURE',{'ueb0101','uab0101','urb0101','xsb0101'})
    local power=Family('energy','STRUCTURE',{'ueb1101','uab1101','urb1101','xsb1101'})
    local engineers=Family('engineer','LAND',{'uel0105','ual0105','url0105','xsl0105'})
    Family('air','STRUCTURE',{'ueb0102','uab0102','urb0102','xsb0102'})
    if scene=='powerSet' then
        local flow=import('/mods/ClaretHotbuild/modules/TutorialFlow.lua')
        for _,power in ipairs(flow.Power) do
            byId[power.id]={id=power.id,name=T('hotbuild.tour.energy'),kind='STRUCTURE',tech=power.tier,
                faction='UEF',icon='/icons/units/'..power.id..'_icon.dds'}
        end
        byId.powerRing={id='powerRing',name='Power + 16',kind='STRUCTURE',tech='T3',
            faction='UEF',icon=byId.ueb1301.icon,templateData=flow.PowerTemplate()}
    elseif scene=='templates' then
        table.insert(records,{name='Power x2',id='power2',faction='UEF',tech='T1',kind='STRUCTURE',
            icon=byId.ueb1101.icon,templateData={4,2,{'ueb1101',0,0,0},{'ueb1101',0,2,0}}})
    elseif scene=='queue' then
        table.insert(records,{name='Engineers x2',id='engineers2',faction='UEF',tech='T1',kind='LAND',
            icon=byId.uel0105.icon,unitTemplate=true,unitCount=2,queueData={{'uel0105',2}}})
    end
    local catalog={}
    function catalog:Get(id) return byId[id] end
    function catalog:DisplayName(name) return name end
    function catalog:List(filter)
        if not filter then return records end
        local items={}
        for _,item in ipairs(records) do
            if filter.kind==item.kind and (filter.faction=='ALL' or filter.faction==item.faction) then
                table.insert(items,item)
            end
        end
        return items
    end
    return catalog,factory,power,engineers
end

local function Building(parent,layout,scene)
    local sample=layout.lesson
    local catalog,factory,power,engineers=SampleCatalog(scene)
    local buildings,land={},{}
    sample.enterName=scene=='draft'
    if scene=='powerSet' then
        sample.name='Power'
        local flow=import('/mods/ClaretHotbuild/modules/TutorialFlow.lua')
        for i,item in ipairs(flow.Power) do buildings[i]={UEF=item.id} end
        buildings[4]={UEF='powerRing'}
    else
        if scene~='new' and scene~='pick' then buildings[1]=factory end
        if scene=='order' then buildings[2]=power end
        if scene=='swapped' or scene=='overview' then buildings={power,factory} end
        for faction,id in pairs(engineers) do land[faction]={T1=id} end
    end
    local preset={id='start',name=sample.enterName and sample.form.name or sample.name,
        entries={},grid={buildings=buildings,units={LAND=land}}}
    for _,row in ipairs(buildings) do
        for _,id in pairs(row) do table.insert(preset.entries,{kind='blueprint',id=id}) end
    end
    sample.dirty=scene~='overview'
    if scene=='pick' then sample.picker='STRUCTURE'; sample.query=sample.form.pick
    elseif scene=='templates' then sample.picker='STRUCTURE'
    elseif scene=='queue' then sample.picker='LAND'; sample.tier='T1'
    elseif scene=='overview' then sample.overview=true end
    local model={}
    function model:List() return {preset} end
    function model:Get(id) if id==preset.id then return preset end end
    function model:GetQuarantine() return {} end
    local keys={}
    function keys:KeysFor() return scene~='powerSet' and table.getn(buildings)>1 and {'W'} or {} end
    function keys:PresetKeys() return {start={'W'}} end
    local service={model=model,keyboardBindings=keys}
    function service:Catalog() return catalog end
    function service:NextBindingId() return 'example' end
    local memory={bindingId=preset.id}
    return import('/mods/ClaretHotbuild/modules/Editor.lua').Create(parent,service,layout,memory)
end

local function Context(parent,layout,scene)
    local sample=layout.lesson
    local actions=import('/mods/ClaretHotbuild/modules/ContextActions.lua')
    local model=import('/mods/ClaretHotbuild/modules/ContextModel.lua').Create(nil,actions)
    local rows={}
    sample.binding={id='command',name='Commander',rows=rows}
    sample.dirty=true
    if scene=='airSet' then
        sample.binding.name='Air'
        sample.context='fighter'
        for i,row in ipairs(import('/mods/ClaretHotbuild/modules/TutorialFlow.lua').Air) do
            rows[i]={context=row.context,action=row.action,mode=row.mode}
        end
    elseif scene=='noselection' then
        sample.context='empty'
        sample.query=T('hotbuild.action.select_acu.label')
    elseif scene=='chain' then
        sample.binding.name='Mex'
        sample.context='mex'
        rows[1]={context='empty',action='upgrade_mex_select_next'}
    elseif scene=='inherit' then
        sample.binding.name='Patrol'
        sample.context='fighter'
        rows[1]={context='air',action='patrol',mode='own'}
    else
        rows[1]={context='empty',action='select_acu'}
        sample.context='acu'
        if scene=='shot' then sample.query='Overcharge'
        else
            rows[2]={context='acu',action='overcharge',mode='own'}
            sample.binding.selectionOverride=true
        end
    end
    return import('/mods/ClaretHotbuild/modules/ContextEditor.lua').Create(parent,
        {contextModel=model,contextActions=actions},layout,{})
end

local function Keyboard(parent,layout,scene)
    local sample=layout.lesson
    local groups={presets=4,shiftpick=4,search=1,pair=1,double=1,exclusive=2,locks=2,powerAssign=4,airAssign=3}
    sample.group=groups[scene]
    if sample.group then sample.key=(scene=='search' or scene=='double') and 'V' or 'W' end
    if scene=='powerAssign' then sample.key='F'; sample.name='Power'
    elseif scene=='airAssign' then sample.key='C' end
    if scene=='search' then sample.search=true; sample.query=sample.form.search end
    sample.shift=scene=='shiftpick'
    sample.double=scene=='double'
    sample.layout=scene=='layout'
    if scene=='locks' then sample.query='claret_selection_lock' end
    sample.prefs={GetFromCurrentProfile=function()
        return scene=='bothKeys' or sample.shift
    end}
    local service={}
    local function Action(id) return T('hotbuild.action.'..id..'.label') end
    function service:GetAssignments()
        local result={{key='P',foreign=true,modifiers={},label=Action('patrol'),
            ref={kind='foreign',id='patrol',category='orders'}}}
        if scene=='contextRun' then
            table.insert(result,{key='C',label='Commander',modifiers={},ref={kind='composite',id='command'}})
        elseif scene~='free' and scene~='presets' and scene~='exclusive' and scene~='locks'
            and scene~='powerAssign' and scene~='airAssign' then
            local w={key='W',label=sample.name,modifiers={},ref={kind='preset',id='start'}}
            if scene=='idleRun' then
                w.label=Action('select_idle_engineers_all')
                w.ref={kind='action',id='select_idle_engineers_all'}
            elseif scene=='pair' then
                w.linkedLabel=Action('select_acu')
                w.linkedRef={kind='action',id='select_acu'}
            elseif scene=='double' or scene=='tapRun' then
                table.insert(result,{key='V',label=Action('select_acu'),modifiers={},
                    ref={kind='action',id='select_acu'}})
            end
            table.insert(result,w)
            if scene=='bothKeys' then
                table.insert(result,{key='W',label=sample.name,modifiers={shift=true},ref=w.ref})
            end
        end
        return result
    end
    function service:GetChoices()
        local actions={}
        for _,id in ipairs({'select_acu','select_idle_engineers_all','split_layer','overcharge',
            'load_transports','repair','pause_unit','patrol','dock_damaged','ping_marker','build_storage_nearest',
            'build_fabs_nearest','ping_object_marker','claret_strategic_rings_create',
            'claret_strategic_rings_vision','claret_selection_lock','claret_selection_lock_hover'}) do
            table.insert(actions,{label=Action(id),ref={kind='action',id=id}})
        end
        return {actions=actions,presets={{label=sample.name,ref={kind='preset',id='start'}}},
            composites={{label=scene=='airAssign' and 'Air' or 'Commander',ref={kind='composite',id='command'}}}}
    end
    function service:GetChoiceAvailability() return true end
    function service:GetDoubleChoices()
        return {{id='move',label=Action('move')},{id='overcharge',label=Action('overcharge')},
            {id='patrol',label=Action('patrol')}}
    end
    function service:GetDoubleForKey() return nil end
    function service:DoubleReceipt() return {} end
    function service:GetFafChoices()
        return {{heading=T('hotbuild.keyboard.group.orders'),level=1},
            {ref={kind='native',id='patrol'},label=Action('patrol')}}
    end
    function service:PreviewTransfer()
        return {added=1,kept={},rows={
            {chord='W',previous='Builders',name='FAF · Builders'},
            {chord='Shift+W',previous='Builders',name='FAF · Builders'},
            {chord='Alt+W',previous='Builders',name='FAF · Builders'},
        }}
    end
    return import('/mods/ClaretHotbuild/modules/KeyboardEditor.lua').Create(parent,service,layout)
end

-- The tutorial alone owns Esc, including while showing sample dialogs.
local escape={PushEscapeHandler=function() end,PopEscapeHandler=function() end}
function Create(parent,scale,page,scene,lesson)
    lesson.escape=escape
    local layout={scale=scale,lesson=lesson}
    if page=='hotbuild' then return Building(parent,layout,scene) end
    if page=='contexts' then return Context(parent,layout,scene) end
    return Keyboard(parent,layout,scene)
end
