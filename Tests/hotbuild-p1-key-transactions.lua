-- Keyboard safety: same physical chord may exist in separate saved native
-- layers. Test actual Runtime/KeyboardBindings and direct editor callbacks.
-- Controller callbacks are not a physical MAUI or Windows input test.
local F=dofile('Tests/hotbuild-p1-world-helper.lua')
local target={kind='preset',id='primary'}
local function Pair(chord) return 'ClaretHotkeyPair_'..F.Enc(chord) end
local function Action(id) return 'ClaretHotkeyContext_'..F.Enc(id) end
local function Prompt(w,key,mods,ref)
    local valid,message,details=w.kb:Validate(ref or target,key,mods or {})
    assert(not valid and details and details.kind=='conflict' and details.id,'explicit conflict receipt required: '..tostring(message))
    return details
end
local function Refused(w,callback,message)
    local before=w:Snapshot(); local flushes,writes=w.flushes,w.writes
    assert(not callback(),message)
    assert(F.Equal(before,w:Snapshot()) and flushes==w.flushes and writes==w.writes,'refusal performed a partial write or engine mutation')
end
F.Case('normal Claret Move plus foreign debug must be explicitly disclosed before replacement',function()
    local seed=F.Seed(); seed.UserKeyMap.F9=Action('move'); seed.UserDebugKeyMap.F9='ForeignDebugAction'
    local w=F.New(seed); w:Define('ForeignDebugAction'); w:Open(); local before=w:Baseline()
    local receipt=Prompt(w,'F9')
    assert(type(receipt.layers)=='table','prompt must distinguish both keymap layers')
    local lines=table.concat(receipt.layers,'\n')
    assert(not lines:find(Action('move'),1,true) and lines:find('ForeignDebugAction',1,true),'discloses both owners but hides technical Claret wrapper')
    assert(receipt.id:find(F.Enc(Action('move')),1,true),'exact receipt still includes native owner identity')
    Refused(w,function() return w.kb:Set(target,'F9',{}) end,'no implicit consent to erase debug binding')
    assert(w.kb:Set(target,'F9',{},receipt.id))
    assert(w.profile.UserKeyMap.F9==Pair('F9') and not w.profile.UserDebugKeyMap.F9 and w.kb:GetPair('F9').preset=='primary')
    assert(w.profile.UserKeyActions.ForeignDebugAction and w.flushes==1,'one explicitly authorized transaction, foreign action definition retained')
    assert(not F.Equal(before,w:Snapshot()))
    w:Restart(); assert(w.profile.UserKeyMap.F9==Pair('F9') and not w.profile.UserDebugKeyMap.F9 and w.kb:GetPair('F9').preset=='primary')
    w:Close()
end)
F.Case('a healthy same-layer Claret action still links without confirmation',function()
    local seed=F.Seed(); seed.UserKeyMap.F9=Action('move')
    local w=F.New(seed); w:Open(); w:Baseline()
    assert(w.kb:Validate(target,'F9',{}) and w.kb:Set(target,'F9',{}),'legitimate compatible linkage needs no extra dialog')
    local pair=w.kb:GetPair('F9'); assert(pair.preset=='primary' and pair.action=='move')
    assert(w.profile.UserKeyMap.F9==Pair('F9') and not w.profile.UserDebugKeyMap.F9 and w.flushes==1)
    w:Restart(); assert(w.kb:GetPair('F9').preset=='primary' and w.kb:GetPair('F9').action=='move'); w:Close()
end)
F.Case('a confirmation for an occupied chord is invalid after it becomes free',function()
    local seed=F.Seed(); seed.UserKeyMap.J='OldAction'
    local w=F.New(seed); w:Define('OldAction'); w:Open(); w:Baseline()
    local receipt=Prompt(w,'J')
    w.profile.UserKeyMap.J=nil; w.kb:Refresh(); w:Baseline()
    Refused(w,function() return w.kb:Set(target,'J',{},receipt.id) end,'stale dialog may not replace even a now-free chord')
    assert(w.kb:Set(target,'J',{}) and w.kb:GetPair('J').preset=='primary','fresh operation on a free chord succeeds')
    w:Close()
end)
F.Case('generated Hotbuild action payload change invalidates prior consent',function()
    local w=F.New(); w.generated.J={action='generated before',category='hotbuild'}; w:Open(); w:Baseline()
    local old=Prompt(w,'J')
    w.generated.J.action='generated after'; w.kb:Refresh(); w:Baseline()
    local fresh=Prompt(w,'J')
    Refused(w,function() return w.kb:Set(target,'J',{},old.id) end,'same generated type but different action must not reuse token')
    assert(old.id~=fresh.id and w.kb:Set(target,'J',{},fresh.id))
    assert(w.profile.UserKeyMap.J==Pair('J') and w.kb:GetPair('J').preset=='primary'); w:Close()
end)
F.Case('changing definition of the same foreign action ID invalidates a prior prompt',function()
    local seed=F.Seed(); seed.UserKeyMap.J='SameAction'
    local w=F.New(seed); w:Define('SameAction','before'); w:Open(); w:Baseline()
    local old=Prompt(w,'J')
    w:Define('SameAction','after'); w.kb:Refresh(); w:Baseline()
    Refused(w,function() return w.kb:Set(target,'J',{},old.id) end,'same action ID now executes a different command')
    local fresh=Prompt(w,'J'); assert(old.id~=fresh.id and w.kb:Set(target,'J',{},fresh.id)); w:Close()
end)
F.Case('same physical owner ID moved from normal to debug invalidates token',function()
    local seed=F.Seed(); seed.UserKeyMap.J='SameAction'
    local w=F.New(seed); w:Define('SameAction'); w:Open(); w:Baseline()
    local old=Prompt(w,'J')
    w.profile.UserKeyMap.J=nil; w.profile.UserDebugKeyMap.J='SameAction'; w.kb:Refresh(); w:Baseline()
    Refused(w,function() return w.kb:Set(target,'J',{},old.id) end,'layer change matters even with identical displayed action')
    local fresh=Prompt(w,'J'); assert(old.id~=fresh.id and w.kb:Set(target,'J',{},fresh.id))
    assert(w.profile.UserKeyMap.J==Pair('J') and not w.profile.UserDebugKeyMap.J); w:Close()
end)
F.Case('changed unrelated slot of a stale pair invalidates confirmation',function()
    local seed=F.Seed(); seed.ClaretHotbuildKeyboard.assignments.J={preset='primary',action='move'}
    seed.UserKeyMap.J='ForeignAction'
    local w=F.New(seed); w:Define('ForeignAction'); w:Open(); w:Baseline()
    local old=Prompt(w,'J')
    -- Another editor/reloaded runtime changed the saved pair, not native owner.
    w.profile.ClaretHotbuildKeyboard.assignments.J.action='attack'
    w.persisted=F.Copy(w.profile); w:Restart(); w:Baseline()
    assert(w.kb:GetPair('J').action=='attack')
    Refused(w,function() return w.kb:Set(target,'J',{},old.id) end,'a stale prompt cannot silently discard a newly edited slot')
    local fresh=Prompt(w,'J'); assert(old.id~=fresh.id and w.kb:Set(target,'J',{},fresh.id)); w:Close()
end)
F.Case('actual collision dialog discloses both owners and rejects stale confirmation callback',function()
    local seed=F.Seed(); seed.UserKeyMap.F9=Action('move'); seed.UserDebugKeyMap.F9='ForeignDebugAction'
    local w=F.New(seed); w:Define('ForeignDebugAction'); w:Open(); w:Baseline(); w:OpenEditor()
    w:Click('F9'); w:Click('Пресеты Hotbuild'); w:Click('Primary')
    assert(not w:VisibleContains(Action('move')) and w:VisibleContains('ForeignDebugAction'), 'dialog displays friendly known action without technical wrapper')
    local oldConfirm=w:Button('Переназначить'); local before=w:Snapshot()
    local stack=#w.escape; assert(stack==2)
    w.escape[stack]()
    assert(#w.escape==stack-1 and F.Equal(before,w:Snapshot()) and w.flushes==0,'cancel leaves chooser open without changes')
    w:Click('Primary')
    local current=w:Button('Переназначить'); assert(current~=oldConfirm)
    w:Event(oldConfirm,'ButtonPress',{Left=true},'LBUTTON'); w:Event(oldConfirm,'ButtonRelease',{},'LBUTTON')
    assert(F.Equal(before,w:Snapshot()) and w.flushes==0,'old confirmation cannot act on newer modal')
    w:Define('ForeignDebugAction','changed command'); w.kb:Refresh(); local changed=w:Baseline()
    w:Event(current,'ButtonPress',{Left=true},'LBUTTON'); w:Event(current,'ButtonRelease',{},'LBUTTON')
    assert(w.flushes==0 and F.Equal(changed,w:Snapshot()),'active UI refuses a stale confirmation of modified command')
    w.frame:Destroy(); w:Close()
end)
F.Case('native RawKeyCode zero permits a complete deliberate replacement', function()
    local seed=F.Seed(); seed.UserKeyMap.F9=Action('move'); seed.UserDebugKeyMap.F9='ForeignDebugAction'
    local w=F.New(seed); w:Define('ForeignDebugAction'); w:Open(); w:Baseline(); w:OpenEditor()
    w:Click('F9'); w:Click('Пресеты Hotbuild'); w:Click('Primary')
    local b=w:Button('Переназначить')
    local function clickEvent(kind,raw)
        return b:HandleEvent({Type=kind,KeyCode='LBUTTON',RawKeyCode=raw,
            Modifiers={Left=kind=='ButtonPress'},MouseX=b.Left()+b.Width()/2,MouseY=b.Top()+b.Height()/2})
    end
    clickEvent('ButtonPress',0); clickEvent('ButtonRelease',2)
    assert(w.flushes==0,'contradictory nonzero code must not replace')
    clickEvent('ButtonPress',0)
    assert(w.flushes==0,'press alone is not consent')
    clickEvent('ButtonRelease',0)
    assert(w.flushes==1 and w.kb:GetPair('F9').preset=='primary' and not w.profile.UserDebugKeyMap.F9,
        'native button release applies one authorized transaction')
    w:Restart(); assert(w.kb:GetPair('F9').preset=='primary')
    w:Close()
end)
F.Case('actual native Split Screen to Disable Split replacement succeeds on raw-zero release',function()
    local seed=F.Seed(); seed.UserKeyMap.F9='split_screen_enable'
    local w=F.New(seed)
    -- FAF 3841 keyactions.lua, pinned f643861f, lines 1915–1922.
    local actions={
        split_screen_enable={action='UI_Lua import("/lua/ui/game/borders.lua").SplitMapGroup(true)',category='ui'},
        split_screen_disable={action='UI_Lua import("/lua/ui/game/borders.lua").SplitMapGroup(false)',category='ui'},
    }
    w.modules['/lua/keymap/keyactions.lua']={keyActions=actions}
    w.modules['/lua/keymap/debugkeyactions.lua']={debugKeyActions={}}
    w.modules['/lua/keymap/keycategories.lua']={keyCategories={ui='UI'},keyCategoryOrder={'ui'}}
    for id,d in pairs(actions) do w.profile.UserKeyActions[id]=d end
    w.descriptions.split_screen_enable='Split Screen'
    w.descriptions.split_screen_disable='Disable Split'
    w:Open(); w:Baseline(); w:OpenEditor()
    w:Click('F9'); w:Click('FAF'); w:Click('▸ UI'); w:Click('Disable Split')
    assert(w:VisibleContains('Split Screen') and w.flushes==0)
    local b=w:Button('Переназначить')
    for _,kind in ipairs({'ButtonPress','ButtonRelease'}) do
        b:HandleEvent({Type=kind,KeyCode='LBUTTON',RawKeyCode=0,Modifiers={Left=kind=='ButtonPress'},
            MouseX=b.Left()+b.Width()/2,MouseY=b.Top()+b.Height()/2})
    end
    assert(w.flushes==1 and w.profile.UserKeyMap.F9=='split_screen_disable'
        and w.engine.F9.action==actions.split_screen_disable.action)
    w:Restart(); assert(w.profile.UserKeyMap.F9=='split_screen_disable')
    w:Close()
end)
F.Case('occupied construction slots need separate exact consent in an atomic Shift batch',function()
    local seed=F.Seed(); table.insert(seed.ClaretHotbuild.bindings,F.Preset('other','Other Preset'))
    local w=F.New(seed); w:Open()
    local other={kind='preset',id='other'}
    assert(w.kb:SetWithShift(other,'J',{})); assert(w.kb:Set({kind='action',id='move'},'J',{}))
    w:Baseline()
    local a,b=Prompt(w,'J'),Prompt(w,'J',{shift=true})
    Refused(w,function() return w.kb:Set(target,'J',{}) end,'no consent for occupied build slot')
    Refused(w,function() return w.kb:SetWithShift(target,'J',{},a.id,nil) end,'Shift cannot overwrite its occupied slot without its own consent')
    assert(w.kb:SetWithShift(target,'J',{},a.id,b.id))
    assert(w.kb:GetPair('J').preset=='primary' and w.kb:GetPair('J').action=='move'
        and w.kb:GetPair('Shift-J').preset=='primary' and w.flushes==1)
    w:Restart()
    assert(w.kb:GetPair('J').preset=='primary' and w.kb:GetPair('J').action=='move'
        and w.kb:GetPair('Shift-J').preset=='primary')
    w:Close()
end)
F.Case('occupied Build slot popup cancels cleanly and replaces only the preset',function()
    local seed=F.Seed(); table.insert(seed.ClaretHotbuild.bindings,F.Preset('other','Other Preset'))
    local w=F.New(seed); w:Open()
    assert(w.kb:Set({kind='preset',id='other'},'J',{}))
    assert(w.kb:Set({kind='action',id='move'},'J',{})); local before=w:Baseline()
    w:OpenEditor(); w:Click('J'); w:Click('Пресеты Hotbuild'); w:Click('Primary')
    assert(w:VisibleContains('Other Preset') and w:VisibleContains('Заменить строительный пресет'))
    w:Click('Отмена')
    assert(w.flushes==0 and F.Equal(before,w:Snapshot()))
    w:Click('Primary'); w:Click('Переназначить')
    assert(w.flushes==1 and w.kb:GetPair('J').preset=='primary' and w.kb:GetPair('J').action=='move')
    w:Close()
end)
local function OpenShift(w)
    w:OpenEditor()
    w:Click('J'); w:Click('Пресеты Hotbuild')
    return w:Button('+ Shift')
end
F.Case('+ Shift popup is one profile commit, two driven bindings, one persisted flush',function()
    local w=F.New(); w:Open(); w:Baseline()
    local button=OpenShift(w)
    button:HandleEvent({Type='ButtonPress',Modifiers={Left=true}})
    assert(w.kb:GetPair('J').preset=='primary' and w.kb:GetPair('Shift-J').preset=='primary')
    assert(w.flushes==1,'base plus Shift must flush together, never as two independent saves')
    assert(w.profile.UserKeyMap.J==Pair('J') and w.profile.UserKeyMap['Shift-J']==Pair('Shift-J'))
    w.frame:Destroy(); w:Restart()
    assert(w.kb:GetPair('J').preset=='primary' and w.kb:GetPair('Shift-J').preset=='primary'); w:Close()
end)
F.Case('+ Shift rollback if second definition fails preserves both layers and persisted restart',function()
    local seed=F.Seed(); seed.UserKeyMap.F12='UnrelatedNormal'; seed.UserDebugKeyMap.F12='UnrelatedDebug'
    local w=F.New(seed); w:Define('UnrelatedNormal'); w:Define('UnrelatedDebug'); w:Open(); w:Baseline()
    local button=OpenShift(w); local before=w:Snapshot()
    w.failDefinitionAt=2
    button:HandleEvent({Type='ButtonPress',Modifiers={Left=true}})
    assert(not w.failDefinitionAt and w.definitionAttempts==2 and w.definitionIds[Pair('J')] and w.definitionIds[Pair('Shift-J')],
        'both distinct candidate chord definitions must actually be reached, regardless of iteration order')
    assert(not w.kb:GetPair('J') and not w.kb:GetPair('Shift-J') and F.Equal(before,w:Snapshot()),'failed second definition must roll back base too, and preserve both unrelated layers')
    w.frame:Destroy(); w:Restart()
    assert(not w.kb:GetPair('J') and not w.kb:GetPair('Shift-J') and w.profile.UserKeyMap.F12=='UnrelatedNormal' and w.profile.UserDebugKeyMap.F12=='UnrelatedDebug')
    w:Close()
end)
F.Case('batch transaction one-time flush failure restores pairs, saved prefs, descriptions and active map',function()
    local seed=F.Seed(); seed.UserKeyMap.F12='UnrelatedNormal'; seed.UserDebugKeyMap.F12='UnrelatedDebug'
    local w=F.New(seed); w:Define('UnrelatedNormal'); w:Define('UnrelatedDebug'); w:Open(); w:Baseline()
    local button=OpenShift(w); local before=w:Snapshot()
    w.failFlushAt=1
    button:HandleEvent({Type='ButtonPress',Modifiers={Left=true}})
    assert(not w.failFlushAt and F.Equal(before,w:Snapshot()) and not w.kb:GetPair('J') and not w.kb:GetPair('Shift-J'))
    w.frame:Destroy(); w:Restart()
    assert(not w.kb:GetPair('J') and not w.kb:GetPair('Shift-J')); w:Close()
end)
-- Exercise real OpenTransfer and Button handlers, while keeping the confirmed plan
-- inert: if it calls Apply, the counter is the evidence. PreviewTransfer's actual
-- profile transaction is separately covered by hotbuild-transfer.
local function OpenImport(w)
    local count=0
    w.kb.PreviewTransfer=function() return {rows={{chord='J',previous='Old',name='New'}},added=1,kept={},
        Apply=function() count=count+1; return true,'applied' end} end
    w:OpenEditor(); w:Click('Перенести мои бинды')
    return w:Button('Копия есть, перенести'),function() return count end
end
local function Event(control,kind,mods,key,x,y)
    local button=key or (mods and mods.Right and 'RBUTTON') or (mods and mods.Middle and 'MBUTTON') or 'LBUTTON'
    return control:HandleEvent({Type=kind,Modifiers=mods or {},KeyCode=button,
        MouseX=x or control.Left()+control.Width()/2,MouseY=y or control.Top()+control.Height()/2})
end
F.Case('bulk Apply accepts exactly complete left click inside live modal',function()
    local w=F.New(); w:Open(); local button,applied=OpenImport(w)
    Event(button,'ButtonRelease',{Left=true}); assert(applied()==0,'orphan release must not apply')
    Event(button,'ButtonPress',{Left=true}); assert(applied()==0,'press alone is not consent')
    Event(button,'ButtonRelease',{},'RBUTTON'); assert(applied()==0,'right release after left press never applies')
    Event(button,'ButtonPress',{Left=true}); Event(button,'ButtonRelease',{},'LBUTTON',button.Left()-1,button.Top()+1)
    assert(applied()==0,'release outside bounds cancels even without MouseExit')
    Event(button,'ButtonPress',{Left=true})
    button:HandleEvent({Type='ButtonRelease',Modifiers={},MouseX=button.Left()+1,MouseY=button.Top()+1})
    assert(applied()==0,'ambiguous release with no button code is refused')
    Event(button,'ButtonPress',{Left=true})
    button:HandleEvent({Type='ButtonRelease',KeyCode='LBUTTON',RawKeyCode=2,Modifiers={},MouseX=button.Left()+1,MouseY=button.Top()+1})
    assert(applied()==0,'contradictory release codes are refused')
    Event(button,'ButtonPress',{Left=true})
    Event(button,'ButtonRelease'); assert(applied()==1,'normal release after arm applies exactly once')
    Event(button,'ButtonRelease',{Left=true}); assert(applied()==1,'stale release cannot duplicate operation')
    w.frame:Destroy(); w:Close()
end)
for _,name in ipairs({'Right','Middle'}) do
    F.Case('bulk Apply rejects '..name..' button',function()
        local w=F.New(); w:Open(); local button,applied=OpenImport(w)
        Event(button,'ButtonPress',{[name]=true}); Event(button,'ButtonRelease',{[name]=true})
        assert(applied()==0,name..' click does not authorize transferring assignments')
        Event(button,'ButtonPress',{Left=true}); Event(button,'ButtonRelease',{Left=true}); assert(applied()==1,'subsequent deliberate left click works')
        w.frame:Destroy(); w:Close()
    end)
end
F.Case('bulk Apply drag-out and stale modal release cannot commit',function()
    local w=F.New(); w:Open(); local button,applied=OpenImport(w)
    Event(button,'ButtonPress',{Left=true}); Event(button,'MouseExit'); Event(button,'ButtonRelease')
    assert(applied()==0,'dragging outside cancels the gesture')
    Event(button,'ButtonPress',{Left=true})
    assert(w.escape[#w.escape](),'Escape consumes the open preview')
    Event(button,'ButtonRelease',{Left=true}); assert(applied()==0,'closed modal cannot apply')
    w:Click('Перенести мои бинды'); local nextButton=w:Button('Копия есть, перенести')
    Event(button,'ButtonRelease',{Left=true}); assert(applied()==0,'old button cannot apply a reopened modal')
    Event(nextButton,'ButtonPress',{Left=true}); Event(nextButton,'ButtonRelease'); assert(applied()==1)
    w.frame:Destroy(); w:Close()
end)
for _,mode in ipairs({'single','batch'}) do
    F.Case(mode..': unrelated saved-pair edit invalidates stale writer without discarding it',function()
        local seed=F.Seed(); seed.UserKeyMap.F9='ForeignAction'
        local w=F.New(seed); w:Define('ForeignAction'); w:Open()
        assert(w.kb:Set(target,'F8',{})); local receipt=Prompt(w,'F9')
        -- A second owner edited another chord in the same profile, without
        -- changing F9. A receipt for F9 does not authorize rewriting F8.
        w.profile.ClaretHotbuildKeyboard.assignments.F8.action='move'
        w:Baseline()
        if mode=='single' then
            Refused(w,function() return w.kb:Set(target,'F9',{},receipt.id) end,'stale writer cannot undo unrelated saved pair edits')
        else
            Refused(w,function() return w.kb:SetWithShift(target,'F9',{},receipt.id,nil) end,'batch cannot undo unrelated saved pair edits')
        end
        w:Restart(); assert(w.kb:GetPair('F8').action=='move' and w.profile.UserKeyMap.F9=='ForeignAction' and not w.kb:GetPair('Shift-F9'))
        w:Close()
    end)
end
F.Finish()
