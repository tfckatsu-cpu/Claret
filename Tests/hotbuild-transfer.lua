-- Synthetic data only. The reader runs with normal Lua tables, no saved
-- player files, mod commands, or installed game assets.
local F=dofile('Tests/hotbuild-p1-world-helper.lua')
local function wrapper(key) return 'ClaretHotkeyPair_'..F.Enc(key) end
local function World()
    local w=F.New()
    local p=w.profile
    local groups=w.modules['/lua/keymap/unitkeygroups.lua'].unitkeygroups
    groups.Builders={'Factories','Engineers','Gates'}
    groups.Factories={'ueb0101','ueb0102','uab0101'}
    groups.Engineers={'uel0105'}
    groups.Gates={'uel0301'}
    groups.Templates={'_templates','uel0105'}
    groups.Upgrades={'_upgrade','uel0105'}
    local function bp(id,faction,kind)
        w.env.__blueprints[id]={BlueprintId=id,General={UnitName=id},
            Categories={faction,kind,'TECH1','BUILTBYTIER3ENGINEER'}}
    end
    bp('ueb0101','UEF','STRUCTURE')
    bp('ueb0102','UEF','STRUCTURE')
    bp('uab0101','AEON','STRUCTURE')
    bp('uel0105','UEF','LAND')
    bp('uel0301','UEF','SUBCOMMANDER')
    p.UserKeyMap={Q='builders',G='templates',M='upgrades',['Alt-Q']='camera',
        ['Shift-NumLock']='t1',Z='softHard',RightBracket='my_factories',Quote='mex',
        K='move',P='missing',B='untrusted',['Ctrl-Alt-C']='menu'}
    p.UserDebugKeyMap={['Alt-F2']='debug'}
    for _,name in ipairs({'Builders','Templates','Upgrades'}) do
        w:Define(name:lower(),'UI_Lua import("/lua/keymap/hotbuild.lua").buildAction("'..name..'")')
    end
    w:Define('t1','UI_Lua import("/lua/keymap/misckeyactions.lua").ReclaimSelectIDLENearestT1()')
    w:Define('softHard',"UI_Lua ReUI.Actions.ProcessAction('Soft_stop_Hard_stop')")
    w:Define('my_factories','UI_Lua ReUI.Hotbuild.ProcessHotbuild("my_factories")')
    w:Define('move','StartCommandMode order RULEUCC_Move')
    w:Define('untrusted',p.UserKeyActions.t1.action..'; UI_Lua error("untrusted")')
    w:Define('camera')
    w:Define('menu')
    w:Define('debug')
    local template={templateData={4,4,{'ueb0102',1,0,0}},name='Test',icon='ueb0102'}
    p.build_templates={F.Copy(template)}
    p.hotbuildoverhaul={
        ['my factories']={Construction={{uef='ueb0102'},{uef='ueb0101',aeon='uab0101'}},
            Land={uef='uel0105'},Air={},Gate={uef='uel0301'},Naval={}},
        mex={Construction={{uef=template}}},
        unassigned={Construction={{uef='ueb0102'}}},
    }
    w.generated['Shift-Q']=F.Copy(p.UserKeyActions.builders)
    w.env.GetPreference=function() return 1 end
    return w
end

F.Case('active keys only, no stock overlay, editable sets, generated keys, template and reload',function()
    local w=World()
    w:Open()
    local before=w:Baseline()
    local preview=assert(w.kb:PreviewTransfer())
    assert(w.writes==0 and w.flushes==0 and F.Equal(before,w:Snapshot()))
    assert(preview.added==5 and #preview.rows==9 and #preview.kept==5,
        string.format('added=%d changed=%d kept=%d',preview.added,#preview.rows,#preview.kept))
    assert(preview:Apply())
    assert(w.flushes==1 and not preview:Apply())
    local p=w.profile
    for _,key in ipairs({'Q','Shift-Q','G','M','RightBracket','Quote','Shift-NumLock','Z','K'}) do
        assert(p.UserKeyMap[key]==wrapper(key) and w.engine[key].action:find('ExecuteKeyboardPair'),key)
    end
    assert(not p.UserKeyMap.W and not p.UserKeyMap['Alt-M'] and p.UserKeyMap['Alt-Q']=='camera')
    assert(p.UserKeyMap['Ctrl-Alt-C']=='menu' and p.UserKeyMap.P=='missing' and p.UserKeyMap.B=='untrusted')
    assert(F.Equal(p.UserDebugKeyMap,before.profile.UserDebugKeyMap))
    assert(F.Equal(p.hotbuildoverhaul,before.profile.hotbuildoverhaul))
    for k,v in pairs(before.profile.UserKeyActions) do assert(F.Equal(v,p.UserKeyActions[k])) end
    local q=w.kb:GetPair('Q')
    assert(w.kb:GetPair('Shift-Q').preset==q.preset)
    local group=w.service.model:Get(q.preset)
    assert(group.grid.buildings[1].AEON=='uab0101' and group.grid.buildings[2].UEF=='ueb0102')
    assert(group.grid.units.LAND.UEF.T1=='uel0105' and group.grid.units.GATE.UEF=='uel0301')
    assert(w.kb:GetPair('G').action=='build_templates' and w.kb:GetPair('M').action=='faf_upgrade_selected')
    local reui=w.service.model:Get(w.kb:GetPair('RightBracket').preset)
    assert(reui.name=='my factories' and reui.grid.buildings[1].UEF=='ueb0102')
    assert(reui.grid.units.GATE.UEF=='uel0301' and reui.grid.units.LAND.UEF.T1=='uel0105')
    local template=w.service.model:Get(w.kb:GetPair('Quote').preset)
    assert(w.service:Catalog():Get(template.grid.buildings[1].UEF).templateData[3][1]=='ueb0102')
    w.generated={}
    w:Restart()
    local c=w.kb:GetPair('Shift-NumLock').composite
    assert(w.service.contextModel:ResolveRow(c,'empty').action=='select_engineer')
    assert(w.service.contextModel:ResolveAction(c,'engineer')=='reclaim')
    assert(w.kb:GetPair('K').action=='move')
    local double=w.kb:GetDouble('Z')
    assert(double.first=='soft_stop' and double.second=='stop')
    local repeated=assert(w.kb:PreviewTransfer())
    assert(#repeated.rows==0 and repeated.added==0 and not repeated:Apply())
    w:Close()
end)

F.Case('Mex Rebuild Hotkey stays outside transfer while its keys remain occupied',function()
    local w=World()
    local p=w.profile
    p.UserKeyMap={C='builders',['Shift-C']='cap',XButton1='upgrade',F='other',Quote='mex'}
    w:Define('cap','UI_Lua import("/mods/Mex Rebuild Hotkey/mex.lua").ImprovedHotkeyToCap()')
    w:Define('upgrade','UI_Lua import("/mods/Mex Rebuild Hotkey/mex.lua").UpgradePauseUnpauseNearestMex()')
    -- This category also contains selection commands with no mod path.
    w:Define('other',p.UserKeyActions.move.action)
    p.UserKeyActions.other.category='Mex Rebuild Hotkey'
    p.UserKeyActions.upgrade.category='Mex Rebuild Hotkey'
    p.ClaretHotbuildKeyboard.assignments.XButton1={composite='context1'}
    w.generated={['Shift-C']=F.Copy(p.UserKeyActions.builders),['Alt-C']=F.Copy(p.UserKeyActions.builders)}
    w:Open()
    local before=w:Baseline()
    local preview=assert(w.kb:PreviewTransfer())
    assert(table.getn(preview.kept)==1 and preview.kept[1].chord=='Alt-F2','only the debug key stays in the unchanged list')
    assert(table.getn(preview.rows)==3,'transfer C, Alt-C and the independent mex template')
    assert(preview:Apply())
    w:Restart()
    for _,key in ipairs({'Shift-C','XButton1','F'}) do
        local id=before.profile.UserKeyMap[key]
        assert(w.profile.UserKeyMap[key]==id and not w.profile.UserKeyActions[wrapper(key)],key)
        assert(F.Equal(w.profile.UserKeyActions[id],before.profile.UserKeyActions[id]),id)
    end
    assert(w.kb:GetPair('XButton1').composite=='context1')
    assert(w.kb:GetPair('C').preset==w.kb:GetPair('Alt-C').preset)
    assert(w.service.model:Get(w.kb:GetPair('Quote').preset).name=='mex')
    assert(table.getn(assert(w.kb:PreviewTransfer()).rows)==0)
    w:Close()
end)

F.Case('moving the same actions between keyboard and mouse keys preserves their meaning',function()
    local keys={'XButton1','Shift-C','Ctrl-7','F8','J','NumPeriod'}
    for offset=1,table.getn(keys) do
        local w=World()
        local p=w.profile
        table.insert(keys,table.remove(keys,1))
        p.UserKeyMap={}
        p.hotbuildoverhaul['Custom layout '..offset]=p.hotbuildoverhaul.mex
        w:Define('skip',p.UserKeyActions.move.action)
        p.UserKeyActions.skip.category='Mex Rebuild Hotkey'
        local ids={'builders','t1','softHard','Custom_layout_'..offset,'skip','move'}
        for i,id in ipairs(ids) do p.UserKeyMap[keys[i]]=id end
        w.generated={}
        w:Open()
        local plan=assert(w.kb:PreviewTransfer())
        assert(table.getn(plan.rows)==5 and plan:Apply())
        w:Restart()
        assert(w.service.model:Get(w.kb:GetPair(keys[1]).preset).grid.buildings[1].UEF=='ueb0101')
        assert(w.service.contextModel:ResolveAction(w.kb:GetPair(keys[2]).composite,'engineer')=='reclaim')
        assert(w.kb:GetDouble(keys[3]).second=='stop')
        assert(w.service.model:Get(w.kb:GetPair(keys[4]).preset).name=='Custom layout '..offset)
        assert(w.profile.UserKeyMap[keys[5]]=='skip' and not w.kb:GetPair(keys[5]))
        assert(w.kb:GetPair(keys[6]).action=='move')
        w:Close()
    end
end)

F.Case('AOE and AKA use actual selection rows and a shared set across modifier keys',function()
    local w=World()
    local p=w.profile
    p.UserKeyMap={A='oc',B='queue',C='moveTransport',D='cargo',E='pause',F='transport',G='scout',H='oc'}
    w.modules['/lua/keymap/unitkeygroups.lua'].unitkeygroups.Sensors={'ueb0101'}
    w:Define('scout','UI_Lua import("/lua/keymap/misckeyactions.lua").SelectAirScoutBuildIntel()')
    w:Define('oc','UI_Lua import("/lua/keymap/misckeyactions.lua").ACUSelectOC()')
    w:Define('queue',"UI_Lua import('/lua/keymap/misckeyactions.lua').OCOrRepeatBuild()")
    w:Define('moveTransport',"UI_Lua ReUI.Actions.ProcessAction('Move_Select_nearest_transport')")
    w:Define('cargo',"UI_Lua ReUI.Actions.ProcessAction('Repeat_queue_Append_unit_for_transportation')")
    w:Define('pause',"UI_Lua ReUI.Actions.ProcessAction('Transportation_Overcharge_Pause')")
    w:Define('transport','UI_Lua import("/lua/keymap/misckeyactions.lua").SelectNearestIdleTransportOrTransport()')
    w.generated={['Shift-C']=F.Copy(p.UserKeyActions.moveTransport)}
    w:Open()
    local preview=assert(w.kb:PreviewTransfer())
    assert(preview:Apply())
    local function check(chord,kind,action)
        local id=assert(w.kb:GetPair(chord),chord).composite
        assert(w.service.contextModel:ResolveRow(id,kind).action==action,chord..' '..kind)
    end
    check('A','empty','select_acu_only')
    check('A','acu','overcharge')
    assert(w.kb:GetPair('H').composite==w.kb:GetPair('A').composite)
    assert(w.service.contextModel:Get(w.kb:GetPair('A').composite).selectionOverride)
    check('B','factory','repeat_queue')
    check('B','sacu','overcharge')
    check('C','empty','select_transport_nearest')
    check('Shift-C','engineer','move')
    assert(w.kb:GetPair('C').composite==w.kb:GetPair('Shift-C').composite)
    check('D','factory','repeat_queue')
    check('D','transport','append_transport_cargo')
    check('E','factory','pause')
    check('F','transport','transport_order')
    check('G','empty','select_scout')
    assert(w.service.model:Get(w.kb:GetPair('G').preset).grid.buildings[1].UEF=='ueb0101')
    w:Close()
end)

F.Case('overhaul, unresolved or incomplete sets, competing owners and stale Claret slots',function()
    local w=World()
    local p=w.profile
    p.UserKeyMap.W='my_factories'
    p.UserKeyMap.Y='hbo'
    p.UserKeyMap.T='ambiguous_name'
    p.hotbuildoverhaul['Ambiguous name']=p.hotbuildoverhaul.mex
    p.hotbuildoverhaul['ambiguous name']=p.hotbuildoverhaul.mex
    p.hotbuildoverhaul['ambiguous:name']=p.hotbuildoverhaul.mex
    p.hotbuildoverhaul.HBO={Construction={{uef='ueb0101'}}}
    w:Define('hbo','UI_Lua import("/lua/keymap/hotbuild.lua").buildAction("HBO")')
    p.UserKeyActions.hbo.category='HotBuild Overhaul'
    p.hotbuildoverhaul['my factories'].Construction[2].uef='missing'
    p.hotbuildoverhaul.mex.Construction[1].uef.templateData[3][4]=2
    p.UserDebugKeyMap.M='debug'
    p.ClaretHotbuildKeyboard.assignments.K={preset='primary'}
    p.UserKeyActions[wrapper('G')]={action='someone else'}
    p.ClaretHotbuildKeyboard.assignments['Shift-Q']={composite='context1'}
    w:Open()
    local before=F.Copy(p)
    local plan=assert(w.kb:PreviewTransfer())
    assert(plan:Apply())
    assert(w.kb:GetPair('Y').preset)
    for _,key in ipairs({'W','RightBracket','Quote','T','K','M','G','Q'}) do
        assert(w.profile.UserKeyMap[key]==before.UserKeyMap[key],key)
    end
    assert(w.profile.UserKeyActions[wrapper('G')].action=='someone else')
    assert(w.kb:GetPair('K').preset=='primary' and w.kb:GetPair('Shift-Q').composite=='context1')
    assert(w.profile.UserDebugKeyMap.M=='debug' and not w.profile.UserKeyMap['Shift-Q'])
    w:Close()
end)

F.Case('active key wins over a genuine dormant wrapper, opt out and old sets survive',function()
    local w=World()
    local p=w.profile
    local key='NumPeriod'
    p.UserKeyMap={[key]='move'}
    local slot={preset='primary',composite='context1'}
    p.ClaretHotbuildKeyboard.assignments[key]=slot
    p.UserKeyActions[wrapper(key)]={category='Claret Hotbuild',
        action='UI_Lua import("/mods/ClaretHotbuild/modules/Runtime.lua").ExecuteKeyboardPair("NumPeriod", IsKeyDown(16))'}
    w:Open()
    local baseline=w:Baseline()
    local skipped=assert(w.kb:PreviewTransfer({[key]=false}))
    assert(not next(skipped.rows) and not skipped:Apply() and F.Equal(baseline,w:Snapshot()))
    local plan=assert(w.kb:PreviewTransfer())
    assert(plan.rows[1].warning:find('Primary') and plan.rows[1].warning:find('context1'))
    w.failFlushAt=1
    assert(not plan:Apply() and F.Equal(baseline,w:Snapshot()))
    assert(plan:Apply())
    w:Restart()
    assert(w.kb:GetPair(key).action=='move' and not w.kb:GetPair(key).preset)
    assert(F.Equal(baseline.profile.ClaretHotbuild,w.profile.ClaretHotbuild))
    assert(F.Equal(baseline.profile.ClaretHotbuildContexts,w.profile.ClaretHotbuildContexts))
    w:Close()
end)

F.Case('partial group needs consent and the list of missing IDs cannot change silently',function()
    local w=World()
    local group=w.modules['/lua/keymap/unitkeygroups.lua'].unitkeygroups.Factories
    group[2]='xxx0001'
    w.profile.UserKeyMap={Q='builders'}
    w:Open()
    local before=w:Baseline()
    local pending=assert(w.kb:PreviewTransfer())
    assert(not next(pending.rows) and pending.kept[1].choice=='Q' and pending.kept[1].name:find('xxx0001'))
    local chosen=assert(w.kb:PreviewTransfer({Q=true}))
    assert(table.getn(chosen.rows)==2 and chosen.rows[1].warning:find('xxx0001'))
    group[2]='xxx0002'
    assert(not chosen:Apply() and F.Equal(before,w:Snapshot()))
    w:OpenEditor()
    w:Click('Перенести мои бинды')
    w:Click('Перенести')
    assert(w:VisibleContains('xxx0002') and w.writes==0)
    w:Click('Пропустить')
    assert(not w:Find('Копия есть, перенести'))
    w:Click('Перенести')
    w:Click('Копия есть, перенести')
    assert(w.flushes==1 and w.kb:GetPair('Q').preset==w.kb:GetPair('Shift-Q').preset)
    w.frame:Destroy()
    w:Close()
end)

F.Case('optional partial ReUI import keeps available factions and leaves source data untouched',function()
    local w=World()
    local p=w.profile
    p.UserKeyMap={F8='my_factories',F9='mex'}
    p.hotbuildoverhaul['my factories'].Construction[2].aeon='uab9999'
    p.hotbuildoverhaul.mex.Construction[1].uef.templateData[3][4]=99
    local before=F.Copy(p.hotbuildoverhaul)
    w:Open()
    assert(not next(assert(w.kb:PreviewTransfer()).rows))
    local partial=assert(w.kb:PreviewTransfer({F8=true,F9=true}))
    assert(table.getn(partial.rows)==1 and partial.rows[1].warning:find('uab9999'))
    assert(partial:Apply())
    local group=w.service.model:Get(w.kb:GetPair('F8').preset)
    assert(group.grid.buildings[2].UEF=='ueb0101' and not group.grid.buildings[2].AEON)
    assert(not w.kb:GetPair('F9') and F.Equal(before,p.hotbuildoverhaul))
    w:Close()
end)

F.Case('UI Party lock requires a working Claret lock and explicit consent',function()
    local w=World()
    w.profile.UserKeyMap={P='toggle'}
    w:Define('toggle',"UI_Lua import('/mods/UI-Party/modules/unitlock.lua').ToggleSelectedUnitsLock()")
    w:Open()
    assert(not next(assert(w.kb:PreviewTransfer({P=true})).rows))
    w.service.selectionLock={}
    local offer=assert(w.kb:PreviewTransfer())
    assert(not next(offer.rows) and offer.kept[1].choice=='P')
    local approved=assert(w.kb:PreviewTransfer({P=true}))
    w.service.selectionLock=nil
    assert(not approved:Apply())
    w.service.selectionLock={}
    assert(assert(w.kb:PreviewTransfer({P=true})):Apply())
    assert(w.kb:GetPair('P').action=='claret_selection_lock')
    w:Close()
end)

F.Case('native selections, context templates, missile types and non-executable lookalikes',function()
    local w=World()
    local commands={A='UI_SelectByCategory +excludeengineers AIR MOBILE',B='UI_SelectByCategory +nearest LAND FACTORY',
        C='UI_ExpandCurrentSelection',D='UI_Lua import("/lua/ui/game/hotkeys/context-based-templates.lua").Cycle()',
        E='UI_Lua import("/lua/ui/game/orders.lua").CycleRetaliateStateUp()',
        F='StartCommandMode order RULEUCC_Nuke',['Shift-G']='StartCommandMode order RULEUCC_Tactical'}
    w.profile.UserKeyMap={T='fake'}
    w:Define('fake',commands.A..'; unsafe')
    for key,command in pairs(commands) do w.profile.UserKeyMap[key]=key; w:Define(key,command) end
    w.generated={}
    w:Open()
    assert(assert(w.kb:PreviewTransfer()):Apply())
    w:Restart()
    assert(not w.kb:GetPair('T'))
    for key,command in pairs(commands) do
        local executed
        w.env.ConExecute=function(s) executed=s end
        w.modules['/lua/ui/game/commandmode.lua'].StartCommandMode=function(kind,data) executed='StartCommandMode '..kind..' '..data.name end
        local a=w.service.contextActions.Get(w.kb:GetPair(key).action)
        assert(w.service.contextActions.Execute(a,{selection={},focusArmy=1}) and executed==command,key)
    end
    w:Close()
end)

F.Case('STP doubles require the same target within one second and Evo uses named presets',function()
    local w=World()
    w.profile.UserKeyMap={O='evo',U='stp'}
    local misc='UI_Lua import("/lua/keymap/misckeyactions.lua").'
    w:Define('evo',misc..'SetWeaponPrioritiesHotkey("ACU")')
    w:Define('stp',misc..'SetWeaponPrioritiesSpecific()')
    w:Open()
    local missing=assert(w.kb:PreviewTransfer())
    assert(not next(missing.rows) and missing.kept[1].choice=='O' and missing.kept[2].choice=='U')
    assert(missing.dependencies==2 and missing.kept[1].details~='')
    assert(assert(w.kb:PreviewTransfer({U=true,O=true})).dependencies==0)
    local target,now,got='ueb0101',2
    w.env.GetSystemTimeSeconds=function() return now end
    w.env.GetRolloverInfo=function() return {blueprintId=target} end
    w.modules['/lua/keymap/misckeyactions.lua']={
        SetWeaponPrioritiesHotkey=function(name) got=name end,
        SetWeaponPrioritiesSpecificCommon=function() got='category' end,
        SetWeaponPrioritiesSpecificType=function() got='exact' end,
        SetDefaultWeaponPriorities=function() got='reset' end}
    assert(assert(w.kb:PreviewTransfer()):Apply())
    w:Restart()
    assert(w.kb:GetDouble('U').second=='priority_exact')
    local function press(key,time,id,expected)
        now,target,got=time,id,nil
        local ok,why=w.service:ExecuteKeyboardPair(key,false)
        assert(ok and got==expected,tostring(got)..' '..tostring(why))
    end
    press('O',1,nil,'ACU')
    press('U',2,'ueb0101','category')
    press('U',2.2,'ueb0102','category')
    press('U',2.4,'ueb0102','exact')
    press('U',4,'ueb0101','category')
    press('U',5,'ueb0101','category')
    press('U',6,nil,nil)
    press('U',6.3,nil,'reset')
    w.persisted.UserKeyActions.evo=nil
    w.persisted.UserKeyActions.stp=nil
    w.modules['/lua/keymap/misckeyactions.lua']={
        SetWeaponPriorities=function(rule,name,exclusive)
            assert(rule=='{categories.COMMAND}' and exclusive==false)
            got=name
        end,
        SetWeaponPrioritiesToUnitType=function() got='fallback' end}
    w:Restart()
    press('O',7,nil,'ACU')
    press('U',8,'ueb0101','fallback')
    w:Close()
end)

F.Case('only allowlisted Evo categories work independently, unknown presets never run',function()
    local w=World()
    w.generated={}
    w.profile.UserKeyMap={}
    local names={'ACU','Power','PD','Units','Shields','EXP','Engies','Arty','Fighters','SMD','Gunship','Mex','Naval','Bships','Destros'}
    local misc='/lua/keymap/misckeyactions.lua'
    local function named(key,name)
        w.profile.UserKeyMap[key]=name
        w:Define(name,'UI_Lua import("'..misc..'").SetWeaponPrioritiesHotkey("'..name..'")')
    end
    for i,name in ipairs(names) do named(string.char(64+i),name) end
    named('W','Default')
    named('X','Snipe')
    named('Y','Unknown')
    w.modules[misc]={SetWeaponPrioritiesHotkey=function() error('unexpected Evo invocation') end}
    w:Open()
    local plan=assert(w.kb:PreviewTransfer({W=true,Y=true}))
    assert(table.getn(plan.rows)==16 and plan.dependencies==2)
    local linked=assert(w.kb:PreviewTransfer({W=true,X=true,Y=true}))
    assert(table.getn(linked.rows)==17 and linked.dependencies==2)
    assert(plan:Apply())
    local got
    w.modules[misc]={SetWeaponPriorities=function(rule,name,exclusive)
        assert(rule:match('^{categories%.') and not exclusive)
        got=name
    end}
    w:Restart()
    assert(w.kb:GetPair('W').action=='faf_reset_priority' and not w.kb:GetPair('X') and not w.kb:GetPair('Y'))
    for i,name in ipairs(names) do
        got=nil
        assert(w.service:ExecuteKeyboardPair(string.char(64+i),false) and got==name,name)
    end
    w:Close()
end)

F.Case('saved ReUI combinations survive restart without their registrations',function()
    local w=World()
    local p=w.profile
    local groups=w.modules['/lua/keymap/unitkeygroups.lua'].unitkeygroups
    groups.Shields,groups.TMD,groups.Sensors={'ueb0101'},{'ueb0102'},{'uab0101'}
    w.generated={}
    p.UserKeyMap={R='Select_nearest_fighter_build_shields',T='Select_nearest_bomber_build_TMD',
        E='Select_nearest_air_scout_build_sensors_Custom_',Z='Transportation_Overcharge_Repeat_queue',
        A='Launch_missile_attack_reclaim_attack_order',F='Select_all_free_factories',
        G='unknown',H='Hard_stop',J='Soft_stop_Hard_stop'}
    for key,id in pairs(p.UserKeyMap) do
        if key~='H' then w:Define(id,"UI_Lua ReUI.Actions.ProcessAction('"..id.."')") end
    end
    p.UserKeyActions.Soft_stop_Hard_stop.action=p.UserKeyActions.Soft_stop_Hard_stop.action..'; invalid'
    w:Open()
    local preview=assert(w.kb:PreviewTransfer())
    assert(preview.dependencies==4 and not w.kb:GetPair('H'))
    assert(preview.kept[1].choice=='E' and preview.kept[1].details~='')
    assert(preview.kept[2].choice=='H' and preview.kept[2].dependency)
    local approved=assert(w.kb:PreviewTransfer({E=true,H=true,G=true,J=true}))
    assert(approved.dependencies==2 and approved:Apply())
    for id in pairs(w.persisted.UserKeyActions) do
        if not id:find('^Claret') then w.persisted.UserKeyActions[id]=nil end
    end
    w:Restart()
    assert(not w.kb:GetPair('G') and not w.kb:GetPair('J'))
    local function check(key,context,action)
        local pair=assert(w.kb:GetPair(key))
        assert(w.service.contextModel:ResolveRow(pair.composite,context).action==action,key..' '..context)
        return pair
    end
    local r=check('R','empty','select_nearest_fighter')
    local t=check('T','empty','select_nearest_bomber')
    local e=check('E','empty','select_scout')
    assert(w.service.model:Get(r.preset).grid.buildings[1].UEF=='ueb0101')
    assert(w.service.model:Get(t.preset).grid.buildings[1].UEF=='ueb0102')
    assert(w.service.model:Get(e.preset).grid.buildings[1].AEON=='uab0101')
    check('E','scout','select_all_scouts')
    check('Z','acu','overcharge')
    check('Z','factory','repeat_queue')
    check('Z','transport','transport_order')
    check('A','missiles','smart_missile')
    check('A','engineer','attack_reclaim')
    check('A','factory','attack_reclaim')
    check('A','units','attack')
    assert(w.kb:GetPair('H').action=='stop')
    local executed
    w.env.ConExecute=function(command) executed=command end
    assert(w.service:ExecuteKeyboardPair('F',false) and executed=='UI_SelectByCategory +idle FACTORY')
    assert(w.service:ExecuteKeyboardPair('T',false) and executed=='UI_SelectByCategory +nearest AIR BOMBER')
    w:Close()
end)

F.Case('camera slots and selection locks can be used without the original mods',function()
    local w=World()
    w.generated={}
    local cam="UI_Lua import('/mods/additionalCameraStuff/modules/ACScamera.lua')."
    w.profile.UserKeyMap={A='save',B='recall',C='previous',D='unsafe',E='badslot',F='locked',G='dbsc_toggle_lock'}
    w:Define('save',cam..'setCameraPosition(1)')
    w:Define('recall',cam..'restoreCameraPosition(3)')
    w:Define('previous',cam..'jumpToPrevPosition()')
    w:Define('unsafe',cam..'setCameraPosition(1); Cheat')
    w:Define('badslot',cam..'restoreCameraPosition(33)')
    w:Define('locked',"UI_Lua import('/mods/UI-Party/modules/unitlock.lua').SelectAllLockedUnits()")
    w:Open()
    assert(assert(w.kb:PreviewTransfer({F=true,G=true})).dependencies==4)
    local called
    local function locks()
        w.service.selectionLock={SelectLocked=function() called='select' return true end,
            Toggle=function() called='toggle' return true end}
        w.service.selectionLockView={Wake=function() end}
    end
    locks()
    local plan=assert(w.kb:PreviewTransfer({F=true,G=true}))
    assert(plan.dependencies==2 and plan:Apply())
    w.modules['/lua/usercamera.lua']={SaveCameraPosition=function(n) called='save'..n end,
        RestoreCameraPosition=function(n) called='recall'..n end,
        RestorePreviousCameraPosition=function() called='previous' end}
    for _,id in ipairs({'save','recall','previous','locked'}) do w.persisted.UserKeyActions[id]=nil end
    w:Restart()
    locks()
    assert(not w.kb:GetPair('D') and not w.kb:GetPair('E'))
    for key,expected in pairs({A='save1',B='recall3',C='previous',F='select',G='toggle'}) do
        called=nil
        assert(w.service:ExecuteKeyboardPair(key,false) and called==expected,key)
    end
    called=nil
    w.service.selectionLock.SelectLocked=nil
    assert(not w.service:ExecuteKeyboardPair('F',false) and not called)
    w:Close()
end)

F.Case('catalog hooks count as dependencies and known lock IDs require consent',function()
    local w=World()
    w.generated={}
    w.profile.UserKeyMap={A='dbsc_hover_lock',B='dbsc_toggle_lock',C='stock'}
    local mappings=w.mapper.GetKeyMappings
    w.mapper.GetKeyMappings=function()
        local map=mappings()
        if w.profile.UserKeyMap.A=='dbsc_hover_lock' then
            map.A={action="UI_Lua import('/mods/DelisBetterSelectionControl/modules/lock.lua').HoverToggle()"}
        end
        map.C={action='native_command'}
        return map
    end
    w:Open()
    local disabled=assert(w.kb:PreviewTransfer({A=true,B=true}))
    assert(disabled.dependencies==2 and not next(disabled.rows))
    w.service.selectionLock={}
    local offered=assert(w.kb:PreviewTransfer())
    assert(offered.dependencies==2 and not next(offered.rows))
    local chosen=assert(w.kb:PreviewTransfer({A=true,B=true}))
    assert(chosen.dependencies==0)
    assert(chosen:Apply())
    assert(w.kb:GetPair('A').action=='claret_selection_lock_hover')
    assert(w.kb:GetPair('B').action=='claret_selection_lock')
    w:Close()
end)

for _,what in ipairs({'preset','context','group','definition','profile','generated','layer'}) do
    F.Case('confirmation expires after changed '..what,function()
        local w=World()
        w:Open()
        local plan=assert(w.kb:PreviewTransfer())
        local p=w.profile
        if what=='preset' then p.ClaretHotbuild.bindings[1].name='Other'
        elseif what=='context' then p.ClaretHotbuildContexts.bindings[1].name='Changed'
        elseif what=='group' then p.hotbuildoverhaul['my factories'].Construction[1].uef='missing'
        elseif what=='definition' then p.UserKeyActions.move.action='changed'
        elseif what=='profile' then w.env.GetPreference=function() return 2 end
        elseif what=='generated' then w.generated['Shift-Q'].action='another modifier'
        else p.UserDebugKeyMap.Q=p.UserKeyMap.Q; p.UserKeyMap.Q=nil end
        local before=w:Baseline()
        assert(not plan:Apply() and w.writes==0 and w.flushes==0 and F.Equal(before,w:Snapshot()))
        w:Close()
    end)
end

for _,what in ipairs({'flush','registration'}) do
    F.Case('rollback restores both set types, map layers, definitions and engine after '..what..' failure',function()
        local w=World()
        w:Open()
        local before=w:Baseline()
        local plan=assert(w.kb:PreviewTransfer())
        if what=='flush' then w.failFlushAt=1 else w.failDefinitionAt=2 end
        assert(not plan:Apply())
        assert(F.Equal(before,w:Snapshot()))
        assert(#w.service.model:List()==1 and #w.service.contextModel:List()==1 and not w.kb:GetPair('Q'))
        assert(plan:Apply())
        w:Close()
    end)
end

F.Case('two spellings of the same chord survive even with identical action IDs',function()
    local w=World()
    w.profile.UserKeyMap['Ctrl-Shift-J']='move'
    w.profile.UserKeyMap['Shift-Ctrl-J']='move'
    w:Open()
    local plan=assert(w.kb:PreviewTransfer())
    assert(plan:Apply())
    assert(w.profile.UserKeyMap['Ctrl-Shift-J']=='move' and w.profile.UserKeyMap['Shift-Ctrl-J']=='move')
    assert(not w.kb:GetPair('Ctrl-Shift-J') and w.kb:GetPair('K').action=='move')
    w:Close()
end)

F.Case('save hook can rebind a key without rollback erasing the later assignment',function()
    local w=World()
    w:Open()
    local before=w:Baseline()
    local plan=assert(w.kb:PreviewTransfer())
    local save=w.env.SavePreferences
    w.env.SavePreferences=function()
        if w.flushes==0 then
            w.profile.UserKeyMap.Q='newer_owner'
            w:Define('newer_owner','newer_command')
        end
        save()
    end
    local ok,message=plan:Apply()
    assert(not ok and message==w.env.ReUI.ClaretCore.Localization.Text('hotbuild.faf.restore_error'))
    assert(w.profile.UserKeyMap.Q=='newer_owner' and w.engine.Q.action=='newer_command')
    assert(w.profile.UserKeyMap.G=='templates' and not w.profile.UserKeyMap['Shift-Q'])
    assert(not w.profile.UserKeyActions[wrapper('Q')] and F.Equal(w.persisted,w.profile))
    assert(F.Equal(before.profile.ClaretHotbuild,w.profile.ClaretHotbuild))
    assert(F.Equal(before.profile.ClaretHotbuildContexts,w.profile.ClaretHotbuildContexts))
    w:Close()
end)

F.Case('a profile switch during save never writes the previous map into the new profile',function()
    local w=World()
    w:Open()
    w:Baseline()
    local plan=assert(w.kb:PreviewTransfer())
    local other=F.Seed()
    other.UserKeyMap.J='other_profile'
    w.env.SavePreferences=function()
        w.profile=F.Copy(other)
        w.env.GetPreference=function() return 2 end
        error('profile switch')
    end
    assert(not plan:Apply() and F.Equal(other,w.profile))
    w:Close()
end)

F.Case('capacity, malformed records and unavailable blueprints never produce partial presets',function()
    for _,kind in ipairs({'sets','presets','broken'}) do
        local w=World()
        local p=w.profile
        if kind=='broken' then p.ClaretHotbuildKeyboard.assignments.K={unknown='keep'}
        elseif kind=='presets' then
            for i=2,64 do table.insert(p.ClaretHotbuild.bindings,F.Preset('b'..i)) end
        else
            for i=2,64 do table.insert(p.ClaretHotbuildContexts.bindings,F.Context('c'..i)) end
        end
        w:Open()
        w:Baseline()
        assert(not w.kb:PreviewTransfer() and w.writes==0 and w.flushes==0)
        w:Close()
    end
end)

F.Case('warning, kept list and Escape are read-only even with transferable keys',function()
    local w=World()
    w:Open()
    w:OpenEditor()
    local before=w:Baseline()
    w:Click('Перенести мои бинды')
    assert(w:VisibleContains('копию Game.prefs') and w:VisibleContains('потерять бинды'))
    local colors=w.env.import('/mods/ClaretCore/modules/Theme.lua').Colors
    local changes,kept=w:Button('Изменения'),w:Button('Без изменений')
    local apply,cancel=w:Button('Копия есть, перенести'),w:Button('Отмена')
    assert(changes.color==colors.selected and kept.color==colors.raised)
    assert(kept.x+kept.Width()<apply.x and apply.x+apply.Width()<cancel.x)
    w:Click('Без изменений')
    assert(changes.color==colors.raised and kept.color==colors.selected)
    assert(w:VisibleContains('Нет команды') and w:VisibleContains('Почему без изменений'))
    w:Click('Изменения')
    assert(changes.color==colors.selected and kept.color==colors.raised)
    assert(w:VisibleContains('После применения'))
    assert(w.escape[#w.escape]())
    assert(w.writes==0 and w.flushes==0 and F.Equal(before,w:Snapshot()))
    w.frame:Destroy()
    w:Close()
end)
F.Case('no matching command still shows the backup warning without a submit button',function()
    local w=F.New()
    w.profile.UserKeyMap.P='unavailable'
    w:Open()
    w:OpenEditor()
    w:Baseline()
    w:Click('Перенести мои бинды')
    assert(w:VisibleContains('копию Game.prefs') and not w:Find('Копия есть, перенести'))
    assert(w:VisibleContains('Нет команды') and w.writes==0 and w.flushes==0)
    w.frame:Destroy()
    w:Close()
end)
F.Finish()
