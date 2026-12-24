-- Actual Runtime, saved data, key mapper and keyboard popup adapters.
-- No Windows profile, game input or native filesystem durability is claimed.
local F=dofile('Tests/hotbuild-p1-world-helper.lua')
local function Model(w,kind) return kind=='preset' and w.service.model or w.service.contextModel end
local function Id(kind) return kind=='preset' and 'primary' or 'context1' end
local function Field(kind) return kind=='preset' and 'ClaretHotbuild' or 'ClaretHotbuildContexts' end
local function Ref(kind) return {kind=kind,id=Id(kind)} end
local function Delete(w,kind,receipt)
    if kind=='preset' then return w.service:Commit(nil,Id(kind),receipt) end
    return w.service:CommitContext(nil,Id(kind),receipt)
end
local function Preview(w,kind)
    -- Older code has only name/key labels and a boolean confirmation. This
    -- fallback exercises the original destructive path when reproducing red.
    if w.service.PrepareDelete then return assert(w.service:PrepareDelete(kind,Id(kind))) end
    return true
end
local function Refuse(w,operation)
    local before=w:Baseline(); local saved,message=operation()
    assert(not saved and message,'must refuse with an explanation')
    assert(w.writes==0 and w.flushes==0 and F.Equal(w:Snapshot(),before),'no profile, persisted data, or action map changes')
end
for _,kind in ipairs({'preset','composite'}) do
    F.Case(kind..': current consent removes only owned set, preserves other layer',function()
        local w=F.New(); w:Open(); assert(w.kb:Set(Ref(kind),'F7',{}))
        w:Define('Foreign'); w.profile.UserDebugKeyMap.F7='Foreign'; w.profile.UserKeyMap.F10='Other';w:Define('Other')
        local receipt=Preview(w,kind)
        w:Baseline(); assert(Delete(w,kind,receipt)); assert(not Model(w,kind):Get(Id(kind)))
        assert(not w.profile.UserKeyMap.F7 and w.profile.UserDebugKeyMap.F7=='Foreign' and w.profile.UserKeyMap.F10=='Other')
        w:Restart(); assert(not Model(w,kind):Get(Id(kind)) and w.profile.UserDebugKeyMap.F7=='Foreign' and w.profile.UserKeyMap.F10=='Other')
        w:Close()
    end)
    F.Case(kind..': newly assigned chord after prompt is not authorized by old receipt',function()
        local w=F.New(); w:Open(); assert(w.kb:Set(Ref(kind),'F7',{})); local receipt=Preview(w,kind)
        assert(w.kb:Set(Ref(kind),'F9',{}))
        Refuse(w,function() return Delete(w,kind,receipt) end)
        assert(Model(w,kind):Get(Id(kind)) and w.kb:GetPair('F7')[kind]==Id(kind) and w.kb:GetPair('F9')[kind]==Id(kind))
        local fresh=Preview(w,kind); assert(Delete(w,kind,fresh),'new prompt may explicitly authorize both keys'); w:Close()
    end)
    F.Case(kind..': same chord moved to another layer after preview',function()
        local w=F.New(); w:Open(); assert(w.kb:Set(Ref(kind),'F7',{})); local receipt=Preview(w,kind)
        w.profile.UserDebugKeyMap.F7=w.profile.UserKeyMap.F7; w.profile.UserKeyMap.F7=nil
        Refuse(w,function() return Delete(w,kind,receipt) end)
        assert(Delete(w,kind,Preview(w,kind)) and not w.profile.UserDebugKeyMap.F7); w:Close()
    end)
    F.Case(kind..': changing the named record invalidates old prompt',function()
        local w=F.New(); w:Open(); assert(w.kb:Set(Ref(kind),'F7',{})); local receipt=Preview(w,kind)
        local row=Model(w,kind):Get(Id(kind)); row.name='New content'
        local ok
        if kind=='preset' then ok=w.service:Commit(row) else ok=w.service:CommitContext(row) end
        assert(ok)
        Refuse(w,function() return Delete(w,kind,receipt) end)
        assert(Model(w,kind):Get(Id(kind)).name=='New content'); w:Close()
    end)
    F.Case(kind..': raw changed profile after (and before) preview is preserved',function()
        local seed=F.Seed(); local other=kind=='preset' and F.Preset('other') or F.Context('other')
        table.insert(seed[Field(kind)].bindings,other)
        local w=F.New(seed); w:Open(); assert(w.kb:Set(Ref(kind),'F7',{})); local receipt=Preview(w,kind)
        w.profile[Field(kind)].bindings[2].name='External new value'
        Refuse(w,function() return Delete(w,kind,receipt) end)
        assert(w.service.PrepareDelete and not w.service:PrepareDelete(kind,Id(kind)),'cannot freshly authorize an already stale model')
        w:Restart(); assert(Model(w,kind):Get('other').name=='External new value'); w:Close()
    end)
    F.Case(kind..': assigned delete requires the exact preview, not bare boolean',function()
        local w=F.New();w:Open(); assert(w.kb:Set(Ref(kind),'F7',{}))
        Refuse(w,function() return Delete(w,kind,true) end)
        Refuse(w,function() return Delete(w,kind,nil) end)
        assert(Delete(w,kind,Preview(w,kind))); w:Close()
    end)
    F.Case(kind..': dormant pair must be included, existing foreign action survives',function()
        local seed=F.Seed(); seed.ClaretHotbuildKeyboard.assignments.F8={[kind]=Id(kind)};seed.UserKeyMap.F8='Foreign'
        local w=F.New(seed);w:Define('Foreign');w:Open(); local receipt=Preview(w,kind)
        assert(type(receipt)=='table' and table.concat(receipt.assignments.keys,',')=='F8','deletion must disclose dormant assignment')
        w:Baseline(); assert(Delete(w,kind,receipt)); assert(w.profile.UserKeyMap.F8=='Foreign' and not w.kb:GetPair('F8'))
        w:Restart(); assert(w.profile.UserKeyMap.F8=='Foreign' and not Model(w,kind):Get(Id(kind)));w:Close()
    end)
    F.Case(kind..': failed initial flush after durable write is compensated',function()
        local w=F.New();w:Open();assert(w.kb:Set(Ref(kind),'F7',{}));local receipt=Preview(w,kind);local before=w:Baseline()
        local save=w.env.SavePreferences;local once=true
        w.env.SavePreferences=function() save(); if once then once=false;error('injected failure after durable copy') end end
        assert(not Delete(w,kind,receipt));assert(w.flushes==2 and F.Equal(w:Snapshot(),before),'original persisted data restored')
        w:Restart();assert(Model(w,kind):Get(Id(kind)) and w.kb:GetPair('F7')[kind]==Id(kind));w:Close()
    end)
    F.Case(kind..': ownership changes during first flush, rollback preserves newer external owner',function()
        local w=F.New();w:Open();assert(w.kb:Set(Ref(kind),'F7',{}));local receipt=Preview(w,kind);w:Baseline()
        local original=w.profile.UserKeyMap.F7; local save=w.env.SavePreferences;local once=true
        w.env.SavePreferences=function() save();if once then once=false;w.profile.UserDebugKeyMap.F7=original;w.profile.UserKeyMap.F7=nil end end
        assert(not Delete(w,kind,receipt),'fresh native change must not be added during commit')
        assert(w.flushes==2 and Model(w,kind):Get(Id(kind)) and w.profile.UserDebugKeyMap.F7==original and not w.profile.UserKeyMap.F7)
        w:Restart();assert(Model(w,kind):Get(Id(kind)) and w.profile.UserDebugKeyMap.F7==original);w:Close()
    end)
end
F.Case('never-saved default set may be deleted but disappeared persisted profile cannot be recreated',function()
    local seed=F.Seed();seed.ClaretHotbuild=nil;local w=F.New(seed);w:Open();assert(w.service.model:Get('b1'))
    if w.service.PrepareDelete then assert(w.service:Commit(nil,'b1',assert(w.service:PrepareDelete('preset','b1'))))
    else assert(w.service:Commit(nil,'b1')) end
    assert(w.service.model:Get('b2'));w.profile.ClaretHotbuild=nil
    Refuse(w,function() return w.service:Commit(nil,'b2') end);w:Close()
end)
for _,kind in ipairs({'preset','composite'}) do
    F.Case(kind..': deleting persisted profile before a fresh preview fails closed',function()
        local seed=F.Seed();table.insert(seed[Field(kind)].bindings,kind=='preset' and F.Preset('other') or F.Context('other'))
        local w=F.New(seed);w:Open();w.profile[Field(kind)]=nil;w:Baseline()
        assert(w.service.PrepareDelete and not w.service:PrepareDelete(kind,Id(kind)),'must not recreate an erased profile')
        Refuse(w,function() return Delete(w,kind,nil) end);assert(Model(w,kind):Get('other'));w:Close()
    end)
end
for _,kind in ipairs({'preset','composite'}) do
    for _,change in ipairs({'mapped command','mapped category','unbound pair command','wrong chord wrapper'}) do
        F.Case(kind..': newly captured receipt cannot claim '..change,function()
            local w=F.New();w:Open();assert(w.kb:Set(Ref(kind),'F7',{}));local id=w.profile.UserKeyMap.F7
            local oldReceipt=Preview(w,kind)
            if change=='mapped command' then w.profile.UserKeyActions[id].action='foreign replacement under Claret ID'
            elseif change=='mapped category' then w.profile.UserKeyActions[id].category='foreign category'
            elseif change=='unbound pair command' then w.profile.UserKeyMap.F7=nil;w.profile.UserKeyActions[id].action='foreign dormant definition'
            elseif change=='wrong chord wrapper' then w.profile.UserKeyMap.F9=id end
            local before=w:Baseline()
            local receipt=w.service.PrepareDelete and w.service:PrepareDelete(kind,Id(kind)) or nil
            -- The old boolean path is exercised when the new preview API is absent.
            if not w.service.PrepareDelete then Delete(w,kind,true) end
            assert(not receipt and Model(w,kind):Get(Id(kind)) and w.writes==0 and w.flushes==0 and F.Equal(w:Snapshot(),before),'unverified wrapper is not ours to erase')
            Refuse(w,function() return Delete(w,kind,nil) end)
            Refuse(w,function() return Delete(w,kind,oldReceipt) end);w:Close()
        end)
    end
end
for _,kind in ipairs({'preset','composite'}) do
    for _,fails in ipairs({false,true}) do
        F.Case(kind..': a newer raw profile during first save is never overwritten ('..tostring(fails)..')',function()
            local w=F.New();w:Open();assert(w.kb:Set(Ref(kind),'F7',{}));local receipt=Preview(w,kind);w:Baseline()
            local newer=F.Copy(w.profile[Field(kind)])
            newer.bindings[1].name='External new profile';table.insert(newer.bindings,kind=='preset' and F.Preset('incoming') or F.Context('incoming'))
            local save=w.env.SavePreferences;local once=true
            w.env.SavePreferences=function() save();if once then once=false;w.profile[Field(kind)]=F.Copy(newer);if fails then error('after durable write') end end end
            local ok,message=Delete(w,kind,receipt)
            assert(not ok and message==w.env.ReUI.ClaretCore.Localization.Text('hotbuild.faf.restore_error'),'report uncertain ownership')
            assert(w.flushes==1 and F.Equal(w.profile[Field(kind)],newer) and w.kb:GetPair('F7')[kind]==Id(kind),'preserve newer field and existing keyboard mapping')
            assert(Model(w,kind):Get(Id(kind)),'do not publish stale model deletion');w:Close()
        end)
    end
    F.Case(kind..': a newer raw field during keyboard flush is preserved, result uncertain',function()
        local w=F.New();w:Open();assert(w.kb:Set(Ref(kind),'F7',{}));local receipt=Preview(w,kind);w:Baseline()
        local newer=F.Copy(w.profile[Field(kind)]);newer.bindings[1].name='External new profile'
        local save=w.env.SavePreferences
        w.env.SavePreferences=function() save();if w.flushes==2 then w.profile[Field(kind)]=F.Copy(newer) end end
        local ok,message=Delete(w,kind,receipt)
        assert(not ok and message==w.env.ReUI.ClaretCore.Localization.Text('hotbuild.faf.restore_error') and w.flushes==2,
            'a completed keyboard stage cannot authorize overwriting a third profile value')
        assert(F.Equal(w.profile[Field(kind)],newer) and Model(w,kind):Get(Id(kind)),'preserve newer data, do not claim model deletion')
        w:Close()
    end)
    F.Case(kind..': failed rollback flush explicitly reports uncertainty',function()
        local w=F.New();w:Open();assert(w.kb:Set(Ref(kind),'F7',{}));local receipt=Preview(w,kind);w:Baseline()
        local save=w.env.SavePreferences
        w.env.SavePreferences=function() save();error('injected flush failure') end
        local ok,message=Delete(w,kind,receipt)
        assert(not ok and message==w.env.ReUI.ClaretCore.Localization.Text('hotbuild.faf.restore_error') and w.flushes==2,'failed compensation cannot report an ordinary save result')
        assert(Model(w,kind):Get(Id(kind)) and w.kb:GetPair('F7')[kind]==Id(kind));w:Close()
    end)
end
local first,second='select_scout','select_all_scouts'
local function DoubleWorld(pair)
    local w=F.New(); w:Open()
    if pair then assert(w.kb:Set({kind='preset',id='primary'},'F8',{})) end
    assert(w.kb:Set({kind='action',id=first},'F8',{})); return w
end
local function DoublePreview(w)
    if w.kb.DoubleReceipt then return assert(w.kb:DoubleReceipt('F8',{},first)) end
    return 'old prompt'
end
for _,pair in ipairs({false,true}) do
    local label=pair and 'paired' or 'direct'
    F.Case(label..': normal set, clear and persisted restart',function()
        local w=DoubleWorld(pair);local receipt=DoublePreview(w);w:Baseline()
        assert(w.kb:SetDoubleForKey('F8',{},first,second,receipt));assert(w.kb:GetDoubleForKey('F8',{}).second==second)
        w:Restart();assert(w.kb:GetDoubleForKey('F8',{}).second==second)
        assert(w.kb:ClearDoubleForKey('F8',{},DoublePreview(w),first));w:Restart();assert(not w.kb:GetDoubleForKey('F8',{}));w:Close()
    end)
    for _,change in ipairs({'normal','missing','debug','command','runtime_debug','generated'}) do
        F.Case(label..': stale '..change..' owner refuses set/clear even without popup receipt',function()
            local w=DoubleWorld(pair);assert(w.kb:SetDoubleForKey('F8',{},first,second));local receipt=DoublePreview(w)
            local id=w.profile.UserKeyMap.F8;w:Define('Foreign')
            if change=='normal' then w.profile.UserKeyMap.F8='Foreign'
            elseif change=='missing' then w.profile.UserKeyMap.F8=nil
            elseif change=='debug' then w.profile.UserDebugKeyMap.F8='Foreign'
            elseif change=='command' then w.profile.UserKeyActions[id].action='foreign replacement under same ID'
            elseif change=='runtime_debug' then w.runtimeDebug.F8='Foreign'
            elseif change=='generated' then w.generated.F8={category='hotbuilding',action='foreign generated'} end
            Refuse(w,function() return w.kb:SetDoubleForKey('F8',{},first,second) end)
            Refuse(w,function() return w.kb:SetDoubleForKey('F8',{},first,second,receipt) end)
            Refuse(w,function() return w.kb:ClearDoubleForKey('F8',{}) end)
            Refuse(w,function() return w.kb:ClearDoubleForKey('F8',{},receipt,first) end)
            w:Close()
        end)
    end
    F.Case(label..': same owner moved to debug or pair updated after preview',function()
        local w=DoubleWorld(pair); local receipt=DoublePreview(w)
        w.profile.UserDebugKeyMap.F8=w.profile.UserKeyMap.F8;w.profile.UserKeyMap.F8=nil
        Refuse(w,function() return w.kb:SetDoubleForKey('F8',{},first,second,receipt) end)
        local fresh=DoublePreview(w);assert(w.kb:SetDoubleForKey('F8',{},first,second,fresh))
        Refuse(w,function() return w.kb:ClearDoubleForKey('F8',{},fresh,first) end)
        assert(w.kb:ClearDoubleForKey('F8',{},DoublePreview(w),first));w:Close()
    end)
    F.Case(label..': healthy unrelated edit does not invalidate current chord receipt',function()
        local w=DoubleWorld(pair);local receipt=DoublePreview(w)
        assert(w.kb:Set({kind='action',id='select_acu'},'F10',{}))
        assert(w.kb:SetDoubleForKey('F8',{},first,second,receipt) and w.profile.UserKeyMap.F10);w:Close()
    end)
end
for _,pair in ipairs({false,true}) do
    local label=pair and 'paired' or 'direct'
    for _,mode in ipairs({'set','clear'}) do
        local function Edit(w,receipt)
            if mode=='set' then return w.kb:SetDoubleForKey('F8',{},first,second,receipt) end
            return w.kb:ClearDoubleForKey('F8',{},receipt,first)
        end
        for _,fail in ipairs({false,true}) do
            F.Case(label..': '..mode..' preserves later raw keyboard writer ('..tostring(fail)..')',function()
                local w=DoubleWorld(pair);if mode=='clear' then assert(w.kb:SetDoubleForKey('F8',{},first,second)) end
                local receipt=DoublePreview(w); local before=w.kb:GetDoubleForKey('F8',{});w:Baseline()
                local save=w.env.SavePreferences;local once=true;local newer
                w.env.SavePreferences=function() save();if once then
                    once=false;newer=F.Copy(w.profile.ClaretHotbuildKeyboard);newer.assignments.F10={action='move'}
                    w.profile.ClaretHotbuildKeyboard=F.Copy(newer);if fail then error('after durable write') end
                end end
                local ok,message=Edit(w,receipt)
                assert(not ok and message==w.env.ReUI.ClaretCore.Localization.Text('hotbuild.faf.restore_error') and w.flushes==1)
                assert(F.Equal(w.profile.ClaretHotbuildKeyboard,newer) and F.Equal(w.kb:GetDoubleForKey('F8',{}),before),'do not erase newer pair data or publish stale runtime state')
                Refuse(w,function() return Edit(w,receipt) end);w:Close()
            end)
        end
        F.Case(label..': '..mode..' compensates when native owner changes during flush',function()
            local w=DoubleWorld(pair);if mode=='clear' then assert(w.kb:SetDoubleForKey('F8',{},first,second)) end
            local receipt=DoublePreview(w);w:Baseline();local previous=F.Copy(w.profile.ClaretHotbuildKeyboard);local before=w.kb:GetDoubleForKey('F8',{})
            local save=w.env.SavePreferences;local once=true
            w.env.SavePreferences=function() save();if once then once=false;w:Define('Foreign');w.profile.UserDebugKeyMap.F8='Foreign' end end
            assert(not Edit(w,receipt) and w.flushes==2,'do not publish a double edit after its owner changed')
            assert(F.Equal(w.profile.ClaretHotbuildKeyboard,previous) and F.Equal(w.persisted.ClaretHotbuildKeyboard,previous)
                and w.profile.UserDebugKeyMap.F8=='Foreign' and w.persisted.UserDebugKeyMap.F8=='Foreign'
                and F.Equal(w.kb:GetDoubleForKey('F8',{}),before),'compensate only own keyboard profile, preserve foreign owner');w:Close()
        end)
    end
end
F.Case('actual double popup only commits from same live popup and matching owner',function()
    local w=DoubleWorld(true);w:OpenEditor();w:Click('F8');w:Click('Двойное нажатие…')
    local button=w:Button('Воздушные разведчики на карте')
    local escape=w.escape[#w.escape];assert(escape);escape()
    w:Click('Двойное нажатие…');local live=w:Button('Воздушные разведчики на карте')
    local before=w:Baseline();w:Event(button,'ButtonPress',{Left=true},'LBUTTON');w:Event(button,'ButtonRelease',{},'LBUTTON')
    assert(w.writes==0 and w.flushes==0 and F.Equal(before,w:Snapshot()),'destroyed popup handler cannot commit')
    w:Event(live,'ButtonPress',{Middle=true},'MBUTTON');w:Event(live,'ButtonRelease',{},'MBUTTON')
    assert(w.flushes==0,'middle click is not consent')
    w:Define('Foreign');w.profile.UserDebugKeyMap.F8='Foreign';before=w:Baseline()
    w:Event(live,'ButtonPress',{Left=true},'LBUTTON');w:Event(live,'ButtonRelease',{},'LBUTTON')
    assert(w.writes==0 and w.flushes==0 and F.Equal(before,w:Snapshot()),'live delayed popup refuses changed native owner')
    w.frame:Destroy();w:Close()
end)
F.Case('actual multifunction popup discloses newly acquired keys only after a new confirmation',function()
    local w=F.New();w:Open();assert(w.kb:Set(Ref('composite'),'F7',{}))
    local root=w.control(nil);root.Width:Set(1080);root.Height:Set(1050)
    local frame=w.import('/mods/ClaretHotbuild/modules/ContextEditor.lua').Create(root,w.service,{scale=.75,setHeight=function() end},{bindingId='context1'})
    local selector
    for _,c in w.controls:Live() do if c.parent==frame and c.Width()==300 and c.Height()==38 and c.HandleEvent then selector=c;break end end
    assert(selector,'saved-set picker present')
    local function OpenDelete()
        for _,c in w.controls:Live() do
            if c.HandleEvent and c.Width()==34 and c.Height()==34 and c.x==314 then
                local owner=c
                while owner and owner.visible and not owner.destroyed do owner=owner.parent end
                if not owner then w:Event(c,'ButtonPress',{Left=true},'LBUTTON');return w:Button('Удалить') end
            end
        end
        error('missing saved delete row')
    end
    w:Event(selector,'ButtonPress',{Left=true},'LBUTTON')
    local canceled=OpenDelete();w:Click('Отмена'); local live=OpenDelete()
    local before=w:Baseline();w:Event(canceled,'ButtonPress',{Left=true},'LBUTTON')
    assert(w.writes==0 and w.flushes==0 and F.Equal(w:Snapshot(),before),'closed delete cannot commit or consume the new dialog')
    assert(w:VisibleContains('F7'));assert(w.kb:Set(Ref('composite'),'F9',{}));before=w:Baseline()
    w:Event(live,'ButtonPress',{Middle=true},'MBUTTON');assert(w.writes==0 and w:Find('Удалить'),'middle press cannot delete')
    w:Event(live,'ButtonPress',{Left=true},'LBUTTON')
    assert(w.writes==0 and w.flushes==0 and F.Equal(w:Snapshot(),before),'stale live delete refuses before mutation')
    local fresh=OpenDelete();assert(w:VisibleContains('F7, F9'),'new preview discloses both affected keys')
    w:Event(fresh,'ButtonPress',{Left=true},'LBUTTON');assert(not w.service.contextModel:Get('context1') and not w.kb:GetPair('F7') and not w.kb:GetPair('F9'))
    frame:Destroy();w:Close()
end)
F.Finish()
