-- A physical saved slot is not the same as a currently accepted preset.
-- Test both models and actual profile serialization through Runtime, including
-- a fresh Runtime reading the persisted bytes represented by the fake prefs.
local F=dofile('Tests/hotbuild-p1-world-helper.lua')
local function Model(kind, profile)
    local host=F.New()
    if kind=='preset' then return host.import('/mods/ClaretHotbuild/modules/Model.lua').Create(profile) end
    local actions=host.import('/mods/ClaretHotbuild/modules/ContextActions.lua')
    return host.import('/mods/ClaretHotbuild/modules/ContextModel.lua').Create(profile,actions)
end
local function Record(kind,id) return kind=='preset' and F.Preset(id) or F.Context(id) end
local function Bad(kind,id)
    if kind=='preset' then return {id=id,name='Broken',key='',entries={{kind='opaque',id='raw'}},tag={keep=false}} end
    return {id=id,name='Broken',rows={{context='acu',unknown='raw'}},tag={keep=false}}
end
local function Profile(kind,count)
    local p={version=kind=='preset' and 1 or 3,bindings={}}
    for i=1,count do p.bindings[i]=Record(kind,'row'..i) end
    if kind=='preset' then p.future={false,{nested='keep'}} end
    return p
end
for _,kind in ipairs({'preset','composite'}) do
    F.Case(kind..': safe 63→64 physical slots, then refuse 65th',function()
        local p=Profile(kind,63)
        p.bindings[10]=Bad(kind,'opaque')
        local m=Model(kind,p)
        assert(#m:List()==62 and #m:GetQuarantine()==1 and #m:Export().bindings==63)
        assert(m:Put(Record(kind,'fresh')),'one remaining physical slot must be usable')
        local before=m:Export()
        assert(#before.bindings==64 and F.Equal(before.bindings[10],p.bindings[10]))
        assert(not m:Put(Record(kind,'overflow')),'quarantine consumes a physical slot; no append at 64')
        assert(F.Equal(before,m:Export()),'refusal must not change raw record, neighbors or profile metadata')
        local restart=Model(kind,m:Export())
        assert(restart:Get('fresh') and not restart:Get('overflow') and #restart:GetQuarantine()==1)
    end)
    F.Case(kind..': deletion cannot activate hidden row 65',function()
        local p=Profile(kind,65)
        local m=Model(kind,p); local before=m:Export()
        assert(m:Get('row1') and not m:Get('row65') and #m:GetQuarantine()==1)
        assert(not m:Delete('row1'),'refuse a deletion that would shift unrelated hidden row into active 64 slots')
        assert(F.Equal(before,m:Export()) and not Model(kind,m:Export()):Get('row65'))
        local draft=m:Get('row2'); draft.name='Safe neighbor edit'
        assert(m:Put(draft),'editing a known valid row in place remains allowed')
        local after=m:Export(); assert(#after.bindings==65 and F.Equal(after.bindings[65],p.bindings[65]))
        assert(not Model(kind,after):Get('row65'))
    end)
    F.Case(kind..': raw quarantine reserves ID and prevents resurrection after delete',function()
        local p=Profile(kind,3)
        p.bindings[2]=Bad(kind,'ghost')
        p.bindings[3]=Record(kind,'row1') -- valid duplicate of the first winner
        local m=Model(kind,p); local before=m:Export()
        assert(#m:List()==1 and #m:GetQuarantine()==2 and not m:Get('ghost'))
        assert(not m:Put(Record(kind,'ghost')),'a malformed record reserves its ID even though invisible in editor')
        assert(not m:Delete('row1'),'removing first winner must not resurrect a duplicate after restart')
        assert(F.Equal(before,m:Export()))
        local draft=m:Get('row1'); draft.name='Renamed winner'
        assert(m:Put(draft),'editing the visible winner in place is allowed')
        local restart=Model(kind,m:Export())
        assert(restart:Get('row1').name=='Renamed winner' and not restart:Get('ghost') and #restart:GetQuarantine()==2)
        assert(F.Equal(m:Export().bindings[2],p.bindings[2]) and F.Equal(m:Export().bindings[3],p.bindings[3]))
    end)
    F.Case(kind..': deliberate clean deletion and safe reuse, values preserved on restart',function()
        local p=Profile(kind,3)
        p.bindings[2]=Bad(kind,'opaque')
        if kind=='preset' then p.bindings[3].futurePreset={name='opaque entry data'} end
        local m=Model(kind,p)
        assert(m:Delete('row1') and not m:Get('row1'))
        assert(m:Put(Record(kind,'row1')),'an explicitly removed, unreferenced ID can be reused')
        local reload=Model(kind,m:Export())
        assert(reload:Get('row1') and reload:Get('row3') and #reload:GetQuarantine()==1)
        assert(F.Equal(reload:Export().bindings[1],p.bindings[2]))
        if kind=='preset' then
            assert(F.Equal(reload:Export().future,p.future) and F.Equal(reload:Export().bindings[2].futurePreset,p.bindings[3].futurePreset))
        end
    end)
end
local function Commit(service,kind,record,id)
    if kind=='preset' then return service:Commit(record,id) end
    return service:CommitContext(record,id,true)
end
for _,kind in ipairs({'preset','composite'}) do
    F.Case(kind..': dangling keyboard pair cannot acquire a new target',function()
        local seed=F.Seed(); local ref=kind=='preset' and 'preset' or 'composite'
        seed.ClaretHotbuildKeyboard.assignments.J={[ref]='ghost'}
        local id='ClaretHotkeyPair_'..F.Enc('J')
        seed.UserKeyMap.J=id
        seed.UserKeyActions[id]={category='Claret Hotbuild',action='previous pair command'}
        local w=F.New(seed); w:Open()
        assert(w.kb:GetPair('J')[ref]=='ghost','dangling saved assignment is retained for diagnosis')
        local before=w:Baseline()
        assert(not Commit(w.service,kind,Record(kind,'ghost')),'must not give an old physical chord to a newly created set')
        assert(w.flushes==0 and w.writes==0 and F.Equal(before,w:Snapshot()),'blocked creation did not alter maps, actions or saved prefs')
        w:Restart()
        assert(w.kb:GetPair('J')[ref]=='ghost' and not (kind=='preset' and w.service.model or w.service.contextModel):Get('ghost'))
        w:Close()
    end)
    F.Case(kind..': opaque keyboard quarantine also reserves recognizable target',function()
        local seed=F.Seed(); local ref=kind=='preset' and 'preset' or 'composite'
        local row={[ref]='ghost',unexpected={nested=false}}
        seed.ClaretHotbuildKeyboard.assignments.J=row
        local w=F.New(seed); w:Open(); local before=w:Baseline()
        assert(not Commit(w.service,kind,Record(kind,'ghost')),'do not reactivate an ID referenced by an opaque raw record')
        assert(w.flushes==0 and w.writes==0 and F.Equal(before,w:Snapshot()))
        local safe=Record(kind,'unrelated'); assert(Commit(w.service,kind,safe),'unrelated data remains editable')
        w:Restart()
        assert(F.Equal(w.profile.ClaretHotbuildKeyboard.assignments.J,row),'raw record survives unrelated save and restart')
        w:Close()
    end)
end
for _,layer in ipairs({'UserKeyMap','UserDebugKeyMap'}) do
    for _,kind in ipairs({'preset','composite'}) do
        F.Case(kind..': mapped direct orphan is preserved in '..layer,function()
            local seed=F.Seed()
            local prefix=kind=='preset' and 'ClaretHotbuild_' or 'ClaretHotbuildAbsolute_'
            local id=prefix..F.Enc('ghost')
            seed[layer].Q=id
            seed.UserKeyActions[id]={category='Claret Hotbuild',action='old definition',opaque='keep'}
            local w=F.New(seed); w:Open()
            assert(w.profile[layer].Q==id and F.Equal(w.profile.UserKeyActions[id],seed.UserKeyActions[id]),'startup must not silently erase the mapped orphan')
            local before=w:Baseline()
            assert(not Commit(w.service,kind,Record(kind,'ghost')) and w.flushes==0 and w.writes==0 and F.Equal(before,w:Snapshot()))
            w:Restart(); assert(w.profile[layer].Q==id and F.Equal(w.profile.UserKeyActions[id],seed.UserKeyActions[id]))
            w:Close()
        end)
    end
end
F.Case('unknown keyboard schema: no new ID or delete, valid existing rename preserves opaque data',function()
    local seed=F.Seed(); seed.ClaretHotbuildKeyboard={version=77,assignments={J={preset='ghost'}},future='keep'}
    local w=F.New(seed); w:Open(); local before=w:Baseline()
    assert(not w.service:Commit(F.Preset('unsafe')) and not w.service:Commit(nil,'primary'),'unknown ownership must fail closed for create/delete')
    assert(w.writes==0 and w.flushes==0 and F.Equal(before,w:Snapshot()))
    local draft=w.service.model:Get('primary'); draft.name='Known row rename'; assert(w.service:Commit(draft))
    w:Restart(); assert(w.service.model:Get('primary').name=='Known row rename' and F.Equal(w.profile.ClaretHotbuildKeyboard,seed.ClaretHotbuildKeyboard))
    w:Close()
end)
F.Case('next available editor ID is unreferenced, even across models and saved wrappers',function()
    local seed=F.Seed(); seed.ClaretHotbuild.bindings={Bad('preset','b1'),F.Preset('b2')}
    seed.ClaretHotbuildKeyboard.assignments.Q={preset='b3'}
    seed.UserKeyMap.Q='ClaretHotkeyPair_'..F.Enc('Q')
    local w=F.New(seed); w:Open(); local before=w:Baseline()
    local picked=assert(w.service:NextBindingId('preset'))
    assert(picked~='b1' and picked~='b2' and picked~='b3' and not w.service.model:Get(picked))
    assert(w.writes==0 and w.flushes==0 and F.Equal(w:Snapshot(),before),'ID discovery is read-only')
    assert(w.service:Commit(F.Preset(picked)),'safe generated ID can actually be committed')
    w:Restart(); assert(w.service.model:Get(picked) and w.kb:GetPair('Q').preset=='b3')
    w:Close()
end)
for _,kind in ipairs({'preset','composite'}) do
    F.Case(kind..': a quarantined assignment protects referenced target from deletion',function()
        local seed=F.Seed(); local ref=kind=='preset' and 'preset' or 'composite'
        local id=kind=='preset' and 'primary' or 'context1'
        seed.ClaretHotbuildKeyboard.assignments.J={[ref]=id,unknown={nested='keep'}}
        local w=F.New(seed); w:Open(); local before=w:Baseline()
        assert(not Commit(w.service,kind,nil,id),'raw pair reference prevents deletion')
        assert(w.flushes==0 and w.writes==0 and F.Equal(before,w:Snapshot()),'preflight refuses before writing anything')
        w:Close()
    end)
    F.Case(kind..': unrelated opaque pair permits clean delete and restart',function()
        local seed=F.Seed(); local ref=kind=='preset' and 'preset' or 'composite'
        local id=kind=='preset' and 'primary' or 'context1'; local row={[ref]='other',unknown={nested='keep'}}
        seed.ClaretHotbuildKeyboard.assignments.J=row
        local w=F.New(seed); w:Open(); w:Baseline()
        assert(Commit(w.service,kind,nil,id),'unrelated opaque assignment is not a reason to block a clean delete')
        w:Restart(); assert(F.Equal(w.profile.ClaretHotbuildKeyboard.assignments.J,row))
        assert(not (kind=='preset' and w.service.model or w.service.contextModel):Get(id)); w:Close()
    end)
    F.Case(kind..': canonical unbound orphan definition reserves identity',function()
        local seed=F.Seed(); local prefix=kind=='preset' and 'ClaretHotbuild_' or 'ClaretHotbuildAbsolute_'
        local id=prefix..F.Enc('ghost')
        local old={category='Claret Hotbuild',action='previous',unknown={key='raw'}}
        seed.UserKeyActions[id]=old
        local w=F.New(seed); w:Open(); assert(F.Equal(w.profile.UserKeyActions[id],old),'startup preserves the saved unbound definition')
        local before=w:Baseline(); assert(not Commit(w.service,kind,Record(kind,'ghost')))
        assert(w.flushes==0 and w.writes==0 and F.Equal(before,w:Snapshot())); w:Close()
    end)
end
for _,case in ipairs({'clean','dangling','direct','unknown'}) do
    F.Case('missing preset profile: default seed '..case,function()
        local seed=F.Seed(); seed.ClaretHotbuild=nil
        local pair='ClaretHotkeyPair_'..F.Enc('J')
        local direct='ClaretHotbuild_'..F.Enc('b1')
        if case=='dangling' then
            seed.ClaretHotbuildKeyboard.assignments.J={preset='b1'}; seed.UserKeyMap.J=pair
        elseif case=='direct' then
            seed.UserKeyActions[direct]={category='Claret Hotbuild',action='old dormant definition',unknown={flag=false}}
            seed.UserDebugKeyMap.J=direct
        elseif case=='unknown' then
            seed.ClaretHotbuildKeyboard={version=99,assignments={},preserve=false}
            seed.UserKeyActions[direct]={category='Claret Hotbuild',action='old dormant definition'}
            seed.UserKeyMap.J=direct; seed.UserDebugKeyMap.J=direct
        end
        local w=F.New(seed); w:Open()
        assert(w.profile.ClaretHotbuild==nil and w.flushes==0,'startup must not write new preset data')
        local b1,b2=w.service.model:Get('b1'),w.service.model:Get('b2')
        assert((b1~=nil)==(case=='clean') and (b2~=nil)==(case~='unknown'),'do not seed default content into preexisting orphan IDs; unaffected defaults still work')
        if case=='dangling' then assert(w.kb:GetPair('J').preset=='b1' and w.profile.UserKeyMap.J==pair) end
        if case=='direct' or case=='unknown' then
            assert(F.Equal(w.profile.UserKeyActions[direct],seed.UserKeyActions[direct]) and w.profile.UserDebugKeyMap.J==direct)
        end
        if case=='unknown' then assert(w.profile.UserKeyMap.J==direct and F.Equal(w.profile.ClaretHotbuildKeyboard,seed.ClaretHotbuildKeyboard)) end
        w:Close()
    end)
end
F.Finish()
