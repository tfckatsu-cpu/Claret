-- Keyboard editor UI interactions with mocked Maui controls; not a FAF rendering test.
local testLocalization = dofile('Tests/localization-test-helper.lua')
table.getn = function(t) return #t end
local controls, escapeHandlers, tooltips = dofile('Tests/ui-controls-helper.lua'), {}, {}
local tooltipDestroys = 0
local heldKeys={}
local function variable(value)
    return setmetatable({value=value,Set=function(self,v) self.value=v end},{__call=function(self)
        return type(self.value)=='function' and self.value() or self.value
    end})
end
local function control(parent,text)
    local c={parent=parent,text=text,visible=true,Width=variable(0),Height=variable(0),Left=variable(0),Top=variable(0),
        Depth=variable(parent and parent.Depth()+1 or 0)}
    function c:SetText(v) self.text=v end
    function c:GetStringAdvance(v) return utf8.len(v)*7 end
    function c:SetColor(v) self.textColor=v end
    function c:SetNeedsFrameUpdate(v) self.needsFrameUpdate=v end
    function c:SetSolidColor(v) self.color=v end
    function c:SetTexture(v) self.texture=v end
    function c:DisableHitTest() self.hitTestDisabled=true end
    function c:Show()
        self.visible=true
        for _,child in ipairs(self.children or {}) do child:Show() end
    end
    function c:Hide()
        self.visible=false
        for _,child in ipairs(self.children or {}) do child:Hide() end
    end
    function c:Destroy() controls:MarkDestroyed(self); if self.OnDestroy then self:OnDestroy() end end
    function c:OnDestroy() end
    controls:Add(c)
    return c
end
local layout=setmetatable({ScaleNumber=function(_,value) return value end}, {__call=function(_,c)
    local l={}
    function l:Width(v) c.Width:Set(v); return self end
    function l:Height(v) c.Height:Set(v); return self end
    function l:AtLeftTopIn(parent,x,y) c.x=x; c.y=y; return self end
    function l:AtCenterIn(parent,top) c.centered=true; c.centerOffset=top or 0; return self end
    return l
end})
local prefs,writes,failSave,failRead,failRestore={},0,false,false,false
local modules={
    ['/lua/user/prefs.lua']={
        GetFromCurrentProfile=function(key) if failRead then error('read failed') end; return prefs[key] end,
        SetToCurrentProfile=function(key,value)
            if failRestore and value==true then error('restore failed') end
            writes=writes+1; prefs[key]=value
        end,
    },
    ['/lua/maui/group.lua']={Group=control},
    ['/lua/maui/bitmap.lua']={Bitmap=control},
    ['/lua/maui/edit.lua']={Edit=function(parent) local c=control(parent); function c:GetText() return self.text or '' end; return c end},
    ['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return 1 end},
    ['/lua/ui/game/tooltip.lua']={
        AddAutoUpdatedControlTooltip=function(c,title,detail) tooltips[c]={title=title,detail=detail} end,
        DestroyMouseoverDisplay=function() tooltipDestroys=tooltipDestroys+1 end,
    },
    ['/lua/ui/dialogs/eschandler.lua']={
        PushEscapeHandler=function(fn) escapeHandlers[#escapeHandlers+1]=fn end,
        PopEscapeHandler=function() table.remove(escapeHandlers) end,
    },
    ['/lua/ui/uiutil.lua']={bodyFont='Arial',CreateText=control,SetupEditStd=function() end},
}
local theme=setmetatable({},{__index=_G})
theme.import=function(path) return assert(modules[path],path) end
assert(loadfile('../mods/ClaretCore/modules/Theme.lua','t',theme))()
modules['/mods/ClaretCore/modules/Theme.lua']=theme
dofile('Tests/hotbuild-editor-controls-helper.lua').Load(modules,control)
local env=setmetatable({LOG=function() end,IsDestroyed=function(c) return not c or c.destroyed end,SavePreferences=function() if failSave then error('save failed') end end,IsKeyDown=function(key) return heldKeys[key] or false end, ReUI={ClaretCore={Localization=testLocalization},UI={FloorLayouter=function() return layout end}},
    import=function(path) return assert(modules[path],path) end},{__index=_G})
local editorModule=setmetatable({},{__index=env})
assert(loadfile('../mods/ClaretHotbuild/modules/KeyboardEditor.lua','t',editorModule))()

local assignments={
    {key='PageUp',modifiers={ctrl=true,shift=true},label='Preset Existing',context={'Engineer','ACU'},ref={kind='preset',id='existing'}},
    {key='PageUp',modifiers={},label='Foreign binding',foreign=true,ref={kind='foreign',id='OtherAction'}},
    {key='F1',modifiers={},label='Foreign only with a deliberately long binding name that must remain fully visible in the custom tooltip' ,foreign=true,ref={kind='foreign',id='ForeignOnly'}},
    {key='Q',modifiers={ctrl=true},label='Выбрать все истребители',foreign=true,ref={kind='foreign',id='select_anti_air_fighters',category='selection'}},
    {key='F3',modifiers={},label='Foreign only',foreign=true,ref={kind='foreign',id='another'}},
    {key='F2',modifiers={},label='Foreign',foreign=true,ref={kind='foreign',id='other'}},
    {key='F2',modifiers={},label='Claret',ref={kind='action',id='action'}},
    {key='W',modifiers={},label='Second binding',ref={kind='action',id='action'}},
    {key='Q',modifiers={},label='Claret binding',ref={kind='action',id='action'}},
    {key='B',modifiers={},label='Building · Composite',presetLabel='Building',linkedLabel='Composite',linkedRef={kind='composite',id='comp'},ref={kind='preset',id='existing'}},
    {key='V',modifiers={},label='Action only',ref={kind='action',id='action'}},
    {key='N',modifiers={},label='Building only',ref={kind='preset',id='existing'}},
    {key='T',modifiers={},label='Exclusive',ref={kind='action',id='ping_object_marker'}},
    {key='Y',modifiers={},label='Multi',ref={kind='composite',id='comp'}},
    {key='C',modifiers={ctrl=true,alt=true},label='Open Claret',foreign=true,ref={kind='foreign',id='ClaretCore_OpenMenu',category='Claret'}},
    {key='Num8',modifiers={},label='Camera',foreign=true,ref={kind='foreign',id='cam_free',category='camera'}},
    {key='B',modifiers={alt=true},label='Mixed',ref={kind='preset',id='existing'},linkedRef={kind='action',id='action'}},
}
local nativeKeys={
    {'P','patrol','orders','keyAction'}, {'1','set_group1','selectionControlGroups','keyGroups'},
    {'F','cam_free','camera','keyCamera'}, {'F10','toggle_key_bindings','ui','keyInterface'},
    {'M','ping_move','ui','keyCommunication'}, {'Pause','pause','ui','keyGame'},
    {'F2','debug_create_unit','debug','keySystem'},
}
for _,item in ipairs(nativeKeys) do
    table.insert(assignments,{key=item[1],modifiers={ctrl=true},label=item[2],foreign=true,
        ref={kind='foreign',id=item[2],category=item[3]}})
end
local calls={sets={},clears={},validates={},chords={}}
local choices={
    presets={{ref={kind='preset',id='fresh'},label='Preset Fresh'},{ref={kind='preset',id='blocked'},label='Blocked Choice'},{ref={kind='preset',id='link'},label='Link Choice'}},
    composites={{ref={kind='composite',id='comp'},label='Composite Choice'}},
    actions={{ref={kind='action',id='action'},label='Select Engineer',context={'Engineer'},description='Select nearby engineers'},
        {ref={kind='action',id='select_air_factories_map'},label='Air factory map'},
        {ref={kind='action',id='build_storage_nearest'},label='Mex storage'},
        {ref={kind='action',id='build_fabs_nearest'},label='Mex fabs'},
        {ref={kind='action',id='ping_object_marker'},label='Object marker'},
        {ref={kind='action',id='claret_selection_lock'},label='Selection lock'},
        {ref={kind='action',id='claret_selection_lock_hover'},label='Selection lock hover'},
        {ref={kind='action',id='claret_strategic_rings_create'},label='Range ring'},
        {ref={kind='action',id='claret_strategic_rings_vision'},label='Vision ring'},
        {ref={kind='action',id='select_experimentals'},label='Land experimental'},
        {ref={kind='action',id='select_t3_stealth'},label='Land stealth'},
        {ref={kind='action',id='select_t3_mml'},label='Land mml'}},
}
local service={}
function service:GetAssignments(_,withCategories)
    assert(withCategories,'the keyboard requests FAF categories with its assignments')
    return assignments
end
function service:GetChoices() return choices end
function service:IsFafAction(id) return id=='patrol' or id=='cam_free' end
function service:GetFafChoices(technical)
    if technical then return {
        {heading='Отладка',level=1},
        {label='Debug chat',ref={kind='native',id='blocked'}},
    } end
    local items={
        {heading='Камера FAF',level=1},
        {label='Free camera',ref={kind='native',id='cam_free'},description='cam_free · Ctrl-F',assigned=true},
    }
    for i=2,14 do items[#items+1]={heading='Category '..i,level=1} end
    return items
end
function service:GetChoiceAvailability(ref)
    if self.lockUnavailable and (ref.id=='claret_selection_lock' or ref.id=='claret_selection_lock_hover') then
        return false,'Requires QoL'
    end
    return true
end
function service:GetDoubleChoices(id) return id=='action' and {{id='all_same',label='Все такие юниты'}} or {} end
function service:GetDoubleForKey() return self.double end
function service:DoubleReceipt(key,mods,first) self.doubleReceipt={key=key,first=first}; return self.doubleReceipt end
function service:SetDoubleForKey(key,mods,first,second,receipt)
    assert(receipt==self.doubleReceipt and receipt.key==key and receipt.first==first,'double save uses its current preview')
    self.double={first=first,second=second,key=key}; return true
end
function service:ClearDoubleForKey(key,mods,receipt,first)
    assert(receipt==self.doubleReceipt and receipt.key==key and receipt.first==first,'double clear uses its current preview')
    self.double=nil; return true
end
function service:Validate(ref,key,mods)
    calls.validates[#calls.validates+1]={ref=ref,key=key,mods=mods}
    local available,reason=self:GetChoiceAvailability(ref)
    if not available then return false,reason end
    if self.shiftConflict and key=='Q' and (mods.shift or self.baseConflict) then
        return false,'Чужое сочетание занято.',{kind='conflict',id=mods.shift and 'faf-shift-q' or 'faf-q'}
    end
    if ref.id=='blocked' then return false,'Чужое сочетание занято.',{kind='conflict',id='foreign'} end
    if ref.id=='link' then return false,'Связать назначения?',{kind='link',id='composite-occupant'} end
    return true
end
function service:Set(ref,key,mods,confirmed)
    calls.sets[#calls.sets+1]={ref=ref,key=key,mods=mods,confirmed=confirmed}
    table.insert(assignments,{key=key,modifiers=mods,ref=ref,label='Saved '..ref.id})
    return true,'Назначение сохранено.'
end
function service:SetWithShift(ref,key,mods,baseReceipt,shiftReceipt)
    calls.batches=calls.batches or {}
    calls.batches[#calls.batches+1]={ref=ref,key=key,mods=mods,baseReceipt=baseReceipt,shiftReceipt=shiftReceipt}
    assert(not mods.shift, 'the batch starts from the original modifiers')
    local shifted={ctrl=mods.ctrl,alt=mods.alt,shift=true}
    table.insert(assignments,{key=key,modifiers=mods,ref=ref,label='Saved '..ref.id})
    table.insert(assignments,{key=key,modifiers=shifted,ref=ref,label='Saved '..ref.id})
    return true,'Назначение сохранено.'
end
function service:ClearChord(key,mods)
    calls.chords[#calls.chords+1]={key=key,mods=mods}
    if self.failChord then return false,'Ошибка снятия.' end
    for i=#assignments,1,-1 do
        local a=assignments[i]
        if a.key==key and (a.modifiers.ctrl==true)==(mods.ctrl==true)
            and (a.modifiers.shift==true)==(mods.shift==true) and (a.modifiers.alt==true)==(mods.alt==true) then
            table.remove(assignments,i)
        end
    end
    return true
end
function service:Clear(ref,key,mods)
    calls.clears[#calls.clears+1]={ref=ref,key=key,mods=mods}
    if self.failClear then return false,'Симулированная ошибка очистки.' end
    for i=#assignments,1,-1 do
        local a=assignments[i]
        if a.key==key and (a.modifiers.ctrl==true)==(mods.ctrl==true)
            and (a.modifiers.shift==true)==(mods.shift==true) and (a.modifiers.alt==true)==(mods.alt==true) then
            if a.linkedRef==ref then a.linkedRef=nil; a.linkedLabel=nil
            elseif a.ref==ref or (ref.kind=='native' and a.foreign and a.ref.id==ref.id) then table.remove(assignments,i) end
        end
    end
    return true,'Назначение снято.'
end

local parent=control(nil)
parent.Width:Set(1080); parent.Height:Set(1050)
local requestedHeight
local frame=editorModule.Create(parent,service,{scale=0.75,setHeight=function(height) requestedHeight=height end})
assert(frame and frame.Width()==1080 and frame.Height()==920 and frame.x==0 and frame.y==0,
    'embedded editor returns a frame fitted to the inline host at requested scale')
assert(theme.Colors.keyCombo0=='ff7f8794' and theme.Colors.keyCombo1=='ff64b5f6'
    and theme.Colors.keyCombo2=='ffc792ea' and theme.Colors.keyCombo3=='ff4db6ac'
    and theme.Colors.keyCombo4=='ffffba66' and theme.Colors.keyCombo5=='ffff7785'
    and theme.Colors.keyCombo6=='ff9ccc65' and theme.Colors.keyCombo7=='ff7986cb',
    'modifier legend tokens use canonical bit order')

local function findText(value)
    for _,c in controls:Live() do
        if c.text==value then
            local node=c
            while node and node.visible and not node.destroyed do node=node.parent end
            if not node then return c end
        end
    end
end
local function hasOutlineColor(control,color)
    for _,child in ipairs(control.children or {}) do if child.color==color then return true end end
    return false
end
local function clickText(value)
    local text=findText(value); assert(text,'missing visible text: '..value)
    assert(text.parent and text.parent.HandleEvent,'text has no clickable control: '..value)
    local button=text.parent
    local x,y=button.Left()+button.Width()/2,button.Top()+button.Height()/2
    button:HandleEvent({Type='ButtonPress',KeyCode='LBUTTON',Modifiers={Left=true},MouseX=x,MouseY=y})
    if not button.destroyed then button:HandleEvent({Type='ButtonRelease',KeyCode='LBUTTON',Modifiers={},MouseX=x,MouseY=y}) end
    return button
end
local function slotValue(title)
    local label=assert(findText(title),title)
    for _,c in ipairs(label.parent.children) do
        if c~=label and c.text then return c.text end
    end
    error('missing slot value: '..title)
end
local function findKey(title)
    local label=findText(title)
    return label and label.parent and label.parent.HandleEvent and label.parent
end
local function pressKey(title)
    local key=findKey(title); assert(key,'missing key cell: '..title)
    key:HandleEvent({Type='ButtonPress',Modifiers={Left=true}})
    return key
end
local q=findKey('Q'); assert(q and q.color==theme.Colors.accent)
assert(writes==0,'opening keyboard does not write profile settings')
clickText('Цвета клавиш')
assert(prefs.ClaretHotbuildKeyboardColors==true and q.color==theme.Colors.keyAction
    and findKey('N').color==theme.Colors.keyBuilding and findKey('Y').color==theme.Colors.keyComposite
    and findKey('T').color==theme.Colors.keyExclusive and findKey('B').color==theme.Colors.keyMixed,
    'enabled colors distinguish action, building, multifunction, exclusive and mixed')
assert(findText('Строительный') and findText('Действие') and findText('Мульт.')
    and findText('Эксклюзив') and findText('Смеш.') and findText('FAF')
    and not findText('Интерфейс') and not findText('Камера'),
    'legend includes only colors on visible keys')
for _,c in ipairs(controls) do assert(c.text~='Num7', 'numpad controls do not exist before expansion') end
clickText('▸ NumPad')
assert(findText('Камера'),'expanding NumPad adds its colors to the legend')
clickText('▾ NumPad')
assert(not findText('Камера'),'collapsing NumPad removes its unique colors')
assert(findKey('F3').color==theme.Colors.accent and hasOutlineColor(findKey('F3'),theme.Colors.danger),
    'unknown assignments keep the burgundy fallback and warning outline')
local lastLegend=findText('FAF')
assert(lastLegend.x+lastLegend:GetStringAdvance(lastLegend.text)/0.75<=lastLegend.parent.Width(),
    'the expanded legend fits beside the settings switch')
clickText('Ctrl')
assert(findText('Камера') and findText('Группы') and findText('Игра') and findText('Система')
    and findText('Действие') and findText('Связь') and not findText('Смеш.') and not findText('Строительный'),
    'modifier changes replace all visible legend entries')
assert(not findText('FAF') and q.color==theme.Colors.keyAction and hasOutlineColor(q,theme.Colors.danger),
    'native unit selection is an action, with external ownership still visible')
q:HandleEvent({Type='MouseEnter'})
assert(q.color==theme.Colors.keyActionHover and findText('Тип: действие')
    and findText('Выбрать все истребители') and not findText('FAF'),
    'Ctrl+Q shows the native fighter selection name and type instead of a generic source')
q:HandleEvent({Type='MouseExit'})
for _,item in ipairs(nativeKeys) do
    local cell=findKey(item[1])
    assert(cell.color==theme.Colors[item[4]] and hasOutlineColor(cell,theme.Colors.danger),item[2])
    cell:HandleEvent({Type='MouseEnter'})
    assert(cell.color==theme.Colors[item[4]..'Hover'],item[2]..' hover')
    cell:HandleEvent({Type='MouseExit'})
end
clickText('Alt')
assert(findKey('C').color==theme.Colors.keyInterface and not findText('FAF'),'Ctrl+Alt+C is an interface shortcut')
assert(findText('Интерфейс').x==18 and not findText('Действие') and not findText('Мульт.'),
    'a single legend entry moves to the start without gaps')
clickText('Ctrl')
assert(findText('Смеш.') and not findText('Действие') and not findText('Строительный'),
    'only the final mixed fill counts, not its component colors')
findKey('B'):HandleEvent({Type='ButtonPress',Modifiers={Right=true}})
assert(not findText('Смеш.') and not findText('FAF'),'clearing the last shortcut empties the legend immediately')
clickText('Alt')
assert(findText('FAF'),'the fallback legend reappears when an unknown key is visible')
local foreignMixed=findKey('F2')
assert(foreignMixed.color==theme.Colors.keyAction and hasOutlineColor(foreignMixed,theme.Colors.danger),
    'foreign warning survives a later Claret assignment')
foreignMixed:HandleEvent({Type='MouseEnter'})
assert(foreignMixed.color==theme.Colors.keyActionHover and hasOutlineColor(foreignMixed,theme.Colors.danger),
    'hover brightens the category fill and retains the foreign warning')
foreignMixed:HandleEvent({Type='MouseExit'})
assert(foreignMixed.color==theme.Colors.keyAction,'mouse exit restores the category fill')
failRead=true
local beforeReadFailure=writes
clickText('Цвета клавиш')
assert(writes==beforeReadFailure and prefs.ClaretHotbuildKeyboardColors==true,
    'a failed profile read aborts without writing')
failRead=false
failSave=true
clickText('Цвета клавиш')
assert(prefs.ClaretHotbuildKeyboardColors==true and q.color==theme.Colors.keyAction
    and findText('Не удалось сохранить цвета клавиш.'),'failed save restores the last preference and UI')
failSave=false
clickText('Цвета клавиш')
assert(prefs.ClaretHotbuildKeyboardColors==false and q.color==theme.Colors.accent
    and not findText('Не удалось сохранить цвета клавиш.'),
    'disabling restores the legacy key palette')
q:HandleEvent({Type='MouseEnter'})
assert(q.color==theme.Colors.accentHover,'hover retains the occupied appearance in legacy mode')
q:HandleEvent({Type='MouseExit'})
clickText('Цвета клавиш')
failSave=true; failRestore=true
clickText('Цвета клавиш')
assert(findText('Не удалось восстановить настройку цветов.'),'failed rollback reports an actionable error')
failSave=false; failRestore=false
prefs.ClaretHotbuildKeyboardColors=true
clickText('Цвета клавиш')
service.failChord=true; q:HandleEvent({Type='ButtonPress',Modifiers={Right=true}})
assert(q.color==theme.Colors.accent and findText('Ошибка снятия.'),'failed right-click preserves the key')
clickText('Цвета клавиш')
assert(findText('Ошибка снятия.'),'changing colors does not clear unrelated keyboard errors')
clickText('Цвета клавиш')
service.failChord=false; q:HandleEvent({Type='ButtonPress',Modifiers={Right=true}})
assert(q.color==theme.Colors.raised and calls.chords[#calls.chords].key=='Q','right-click clears the Claret chord')
findKey('W'):HandleEvent({Type='ButtonPress',Modifiers={Right=true}})
assert(calls.chords[#calls.chords].key=='W' and findKey('W').color==theme.Colors.raised, 'a second key can be cleared without reopening the editor')
local mixed=findKey('F2'); mixed:HandleEvent({Type='ButtonPress',Modifiers={Right=true}})
assert(mixed.color==theme.Colors.raised and calls.chords[#calls.chords].key=='F2','right-click clears both Claret and foreign assignments for the chord')
local foreignOnlyKey=findKey('F3'); foreignOnlyKey:HandleEvent({Type='ButtonPress',Modifiers={Right=true}})
assert(foreignOnlyKey.color==theme.Colors.raised and calls.chords[#calls.chords].key=='F3','right-click clears a foreign-only assignment')
assert(requestedHeight==570, 'collapsed keyboard requests compact panel height')
do
    local applied=0
    local wide=string.rep('Щ',80)
    function service:PreviewTransfer()
        local rows={}
        for i=1,17 do rows[i]={chord='Key '..i,previous='Old '..i,name='New '..i} end
        rows[2]={chord='Key 2',previous=wide,name=wide,choice='Key 2'}
        return {rows=rows,added=20,kept={},Apply=function()
            applied=applied+1
            return true,'Applied'
        end}
    end
    clickText('Перенести мои бинды')
    assert(requestedHeight==920 and #escapeHandlers==1 and findText('Old 1') and not findText('New 17'))
    local row=findText('Key 2').parent
    local fitted=0
    for _,cell in ipairs(row.children) do
        if cell.text and cell.text:sub(-3)=='…' then
            fitted=fitted+1
            local edge=cell.x<480 and 480 or findText('Пропустить').parent.x
            assert(cell.x+cell:GetStringAdvance(cell.text)<edge and utf8.len(cell.text))
        end
    end
    assert(fitted==2 and tooltips[row].detail()==wide..' → '..wide)
    clickText('>')
    assert(findText('New 17') and not findText('Old 1') and applied==0)
    assert(escapeHandlers[1]() and #escapeHandlers==0 and applied==0 and requestedHeight==570)
    clickText('Перенести мои бинды')
    clickText('Копия есть, перенести')
    assert(applied==1 and #escapeHandlers==0 and requestedHeight==570 and findText('Applied'))
end
assert(not findText('Сочетание для назначения:') and not findKey('Num7'), 'modifier bar is removed and numpad starts collapsed')
clickText('▸ NumPad')
assert(findKey('Num7') and findText('▾ NumPad') and requestedHeight==850, 'numpad expands panel')
clickText('▾ NumPad')
assert(not findKey('Num7') and findText('▸ NumPad') and requestedHeight==570, 'numpad collapses panel again')
clickText('▸ NumPad')
pressKey('Num7'); assert(requestedHeight==920, 'chooser requests full height'); clickText('Пресеты Hotbuild'); clickText('Preset Fresh')
assert(calls.sets[#calls.sets].key=='Num7' and requestedHeight==850, 'assignment restores expanded numpad height')
clickText('▾ NumPad'); assert(not findKey('Num7'), 'collapse destroys numpad controls')
clickText('▸ NumPad'); assert(findKey('Num7').color==theme.Colors.accent, 'recreated numpad restores saved assignment state')
calls.sets={}
local esc=findKey('Esc')
local num7,num8,num4,num1,num0=findKey('Num7'),findKey('Num8'),findKey('Num4'),findKey('Num1'),findKey('Num0')
assert(esc and esc.x==0 and findKey('F1').x>esc.x, 'Escape precedes the function row')
assert(num7.x==num4.x and num4.x==num1.x and num1.x==num0.x and num8.x>num7.x
    and num7.y<num4.y and num4.y<num1.y and num1.y<num0.y and num0.Width()>num1.Width(),
    'numpad keeps its physical arrangement below the main keyboard')
assert(findKey('F1').Width()==52 and findKey('Page Up').x+findKey('Page Up').Width()<=1032,
    'larger keys and navigation fit the available width')
assert(findKey('Page Up').x>findKey('Backspace').x and not findKey('↑') and not findKey('←')
    and not findKey('↓') and not findKey('→'), 'navigation stays separate and arrow keys are absent')
pressKey('Esc'); clickText('Пресеты Hotbuild'); clickText('Preset Fresh')
assert(calls.sets[#calls.sets].key=='Esc' and #escapeHandlers==0, 'Escape can be assigned through its on-screen key')
calls.sets={}
local watcher
for _,c in ipairs(controls) do if c.parent==frame and c.OnFrame and c.hitTestDisabled then watcher=c end end
assert(watcher and watcher.needsFrameUpdate,'modifier polling is active while editor is visible')
local function held(code,down) heldKeys[code]=down; watcher:OnFrame() end
held(17,true); findKey('Q'):HandleEvent({Type='ButtonPress',Modifiers={Right=true}})
assert(calls.chords[#calls.chords].key=='Q' and calls.chords[#calls.chords].mods.ctrl,'right-click uses held modifiers')
held(17,false)
local key=findKey('Page Up')
assert(key,'display key title is present')
key:HandleEvent({Type='MouseEnter'})
local popupText=findText('Foreign binding')
local fafSource=findText('FAF')
assert(fafSource and fafSource.textColor=='ffffffff' and fafSource.y<popupText.y,'FAF source is white and above the binding')
assert(popupText and math.abs(popupText.x*2+popupText:GetStringAdvance(popupText.text)/0.75-popupText.parent.Width())<0.01
    and popupText.y+24<popupText.parent.Height() and popupText.parent.Width()<480,
    'tooltip centers its text and sizes its background with bottom padding')
assert(popupText and popupText.parent.hitTestDisabled and popupText.parent.Depth()>frame.Depth(),
    'custom tooltip is above the keyboard and does not intercept pointer input')
assert(popupText and not findText('Стройка: Preset Existing'),
    'custom tooltip shows only the current unmodified binding')
held(17,true)
assert(findText('Нет назначения') and not findText('Foreign binding'),
    'tooltip updates while the pointer stays over the key')
held(16,true)
-- Contexts now render through hotbuild.keyboard.contexts ('Доступно для: %s').
assert(findText('Стройка: Preset Existing') and findText('Доступно для: Engineer, ACU') and not findText('Foreign binding'),
    'tooltip shows only the selected Ctrl+Shift binding')
held(16,false)
held(17,false)
key:HandleEvent({Type='MouseExit'})
findKey('B'):HandleEvent({Type='MouseEnter'})
assert(findText('Стройка: Building') and findText('Действие: Composite')
    and findText('Claret Hotbuild').textColor==theme.Colors.accentText
    and findText('Claret · Мультифункциональные').textColor==theme.Colors.accentText
    and findText('Claret Hotbuild').y<findText('Стройка: Building').y
    and findText('Claret · Мультифункциональные').y<findText('Действие: Composite').y,
    'tooltip shows building and composite in separate typed rows')
findKey('B'):HandleEvent({Type='MouseExit'})
assert(watcher.needsFrameUpdate,'modifier polling continues after pointer leaves')
held(17,true); assert(key.color==theme.Colors.raised,'modifier state updates while pointer is outside')
frame:OnHide(true); assert(not watcher.needsFrameUpdate and key.color==theme.Colors.accent,'hiding the editor stops polling and clears held modifiers')
heldKeys[17]=false; frame:OnHide(false); assert(watcher.needsFrameUpdate,'showing the editor resumes polling')
assert(not findText('Foreign binding'),'tooltip closes on mouse exit')
assert(key.color==theme.Colors.accent,'current unmodified assignment uses the theme accent')
local hasDangerOutline=false
for _,c in ipairs(controls) do if c.parent==key and c.color==theme.Colors.danger then hasDangerOutline=true end end
assert(hasDangerOutline,'mixed foreign and Claret assignments show a danger outline')
key:HandleEvent({Type='MouseEnter'}); key:HandleEvent({Type='MouseExit'})
assert(key.color==theme.Colors.accent and hasOutlineColor(key,theme.Colors.danger),
    'key hover restores current assignment fill and foreign warning outline')
local foreignOnly=findKey('F1')
assert(foreignOnly and foreignOnly.color==theme.Colors.accent and hasOutlineColor(foreignOnly,theme.Colors.danger),'foreign assignment is filled and outlined')
foreignOnly:HandleEvent({Type='MouseEnter'})
local heading=findText('F1'); local popup
for _,c in ipairs(controls) do if c.text=='F1' and c.parent and c.parent.hitTestDisabled and not c.parent.destroyed then popup=c.parent end end
assert(popup,'unmodified tooltip heading contains only the key')
local fragments={}
for _,c in ipairs(controls) do if c.parent==popup and c.text and c.text~='F1' and c.text~='FAF' then fragments[#fragments+1]=c.text end end
assert(#fragments>1 and table.concat(fragments)==assignments[3].label,'long binding wraps without truncation')
foreignOnly:HandleEvent({Type='MouseExit'})
held(17,true)
assert(key.color==theme.Colors.raised and foreignOnly.color==theme.Colors.raised,'holding Ctrl shows only Ctrl assignments')
held(17,false)
assert(key.color==theme.Colors.accent,'releasing Ctrl restores unmodified assignments')

-- Modifier toggles are independent; selecting Page Up must pass canonical PageUp plus all three flags.
local ctrlButton=clickText('Ctrl')
clickText('Shift'); clickText('Alt')
ctrlButton:HandleEvent({Type='MouseEnter'}); ctrlButton:HandleEvent({Type='MouseExit'})
assert(ctrlButton.color==theme.Colors.selected and hasOutlineColor(ctrlButton,theme.Colors.selectedBorder),
    'modifier hover restores the selected modifier style')
ctrlButton:HandleEvent({Type='MouseEnter'})
pressKey('Page Up')
assert(slotValue('Стройка:')=='Не назначено' and slotValue('Действия:')=='Не назначено'
    and not findText('Снять стройку') and not findText('Снять действия'),'empty slots have no clear buttons')
assert(#escapeHandlers==1,'opening chooser pushes a modal Escape handler')
local modal
for _,c in ipairs(controls) do if c.Width()==760 and c.Height()==760 and c.parent and c.parent.Width()==1080 and not c.destroyed then modal=c end end
local overlay=modal and modal.parent
do
    local caps={}
    for _,c in ipairs(controls) do
        if c.parent and c.parent.parent==modal and c.parent.hitTestDisabled and c.centered and c.text then
            caps[#caps+1]=c.text
        end
    end
    assert(table.concat(caps,'+')=='Ctrl+Shift+Alt+Page Up','header uses visible keycaps in chord order')
end
assert(modal and modal.needsFrameUpdate and modal.centerOffset==-8,'chooser starts above its final position')
modal:OnFrame(0.08); assert(modal.centerOffset<0 and modal.centerOffset>-8,'chooser moves toward its final position')
modal:OnFrame(0.08); assert(modal.centerOffset==0 and not modal.needsFrameUpdate,'chooser finishes and stops frame updates')
assert(modal and overlay and overlay.Depth()>frame.Depth() and modal.Depth()>overlay.Depth()
    and overlay.color==theme.Colors.transparent and overlay.HandleEvent({Type='ButtonPress'}),
    'modal overlay is transparent, hit-tests outside clicks, and sits above the keyboard')
local dialogBack
for _,c in ipairs(controls) do if c.parent==modal and c.Width()==760 and c.Height()==760 then dialogBack=c end end
assert(dialogBack and dialogBack.Depth()<modal.Depth()+2 and dialogBack.hitTestDisabled,
    'modal background sits behind interactive content and does not block its hit tests')
assert(not findText('Select Engineer') and findText('▸ Приказы и прочее'), 'action categories start collapsed')
clickText('▸ Выбор юнитов')
assert(findText('▸ Заводы') and not findText('Air factory map'),'nested categories start collapsed')
clickText('▸ Заводы')
assert(findText('Air factory map'),'nested category reveals its actions')
clickText('▸ Наземные')
assert(findText('Land experimental') and findText('Land stealth') and findText('Land mml'),
    'land selectors with non-domain IDs appear under land')
clickText('▾ Выбор юнитов')
local search
for _,c in ipairs(controls) do if c.parent==modal and c.OnTextChanged then search=c end end
assert(search,'picker search field exists')
search:OnTextChanged('factory')
assert(findText('Air factory map') and not findText('▸ Выбор юнитов'),'search finds actions inside collapsed categories')
search:OnTextChanged('')
assert(not findText('Air factory map'),'clearing search restores collapsed category state')
assert(not findText('▸ Обстройка мексов'),'exclusive actions do not appear in ordinary categories')
search:OnTextChanged('Selection lock')
assert(not findText('Selection lock'),'lock is absent from ordinary action search')
search:OnTextChanged('')
clickText('Эксклюзив')
assert(findText('▸ Обстройка мексов') and findText('▸ Пинги') and findText('▸ Радиусы'),
    'exclusive actions are grouped by purpose')
clickText('▸ Обстройка мексов')
assert(findText('Mex storage') and findText('Mex fabs') and not findText('Object marker'),'exclusive groups expand independently')
clickText('▸ Радиусы')
assert(findText('Range ring') and findText('Vision ring'),'both ring actions are available')
search:OnTextChanged('Selection lock')
assert(findText('Selection lock') and findText('Selection lock hover'),'both locks appear in exclusive action search')
service.lockUnavailable=true
search:OnTextChanged('Selection lock')
local inactive=findText('Selection lock — Requires QoL')
assert(inactive and inactive.textColor==theme.Colors.disabledText
    and findText('Selection lock hover — Requires QoL'),'unavailable lock choices are visible and muted')
local beforeInactiveSets=#calls.sets
inactive.parent:HandleEvent({Type='ButtonPress',Modifiers={Left=true}})
assert(#calls.sets==beforeInactiveSets and #escapeHandlers==1,'inactive choice cannot be activated')
inactive.parent:HandleEvent({Type='WheelRotation',WheelRotation=-1})
service.lockUnavailable=false
search:OnTextChanged('Selection lock')
local stale=findText('Selection lock')
service.lockUnavailable=true
stale.parent:HandleEvent({Type='ButtonPress',Modifiers={Left=true}})
assert(#calls.sets==beforeInactiveSets and #escapeHandlers==1,'stale enabled row is revalidated')
service.lockUnavailable=false
search:OnTextChanged('marker')
assert(findText('Object marker'),'exclusive search includes collapsed categories')
search:OnTextChanged('')
assert(findText('Mex storage') and not findText('Object marker'),'clearing search restores exclusive expansion state')
local firstTab=clickText('Мультибинды'); assert(findText('Composite Choice'),'composite choices are displayed')
firstTab:HandleEvent({Type='MouseEnter'}); firstTab:HandleEvent({Type='MouseExit'})
assert(firstTab.color==theme.Colors.selected,'selected category remains selected after hover exit')
local actionTab=clickText('Действия'); clickText('▸ Приказы и прочее')
assert(findText('Select Engineer'),'opening a category displays its actions')
actionTab:HandleEvent({Type='MouseEnter'}); actionTab:HandleEvent({Type='MouseExit'})
assert(actionTab.color==theme.Colors.selected and firstTab.color==theme.Colors.surface,
    'modal tab selection updates and survives hover transitions')
clickText('Пресеты Hotbuild'); assert(findText('Preset Fresh'),'preset choices are displayed')
assert(ctrlButton.color==theme.Colors.selected,'opening the modal clears keyboard hover without clearing modifier selection')
clickText('Link Choice')
assert(findText('Связать назначения?') and #calls.sets==0,'link requires confirmation')
clickText('Отмена')
assert(#calls.sets==0,'cancelling a link preserves assignments')
clickText('Link Choice'); clickText('Связать')
assert(#calls.sets==1 and calls.sets[1].confirmed=='composite-occupant','confirmed link identifies its occupant')
calls.sets={}
pressKey('Page Up')
clickText('Пресеты Hotbuild')
clickText('Blocked Choice')
assert(findText('Хотите переназначить?') and #calls.sets==0 and #escapeHandlers==2,'collision requests confirmation')
clickText('Отмена')
assert(#calls.sets==0 and #escapeHandlers==1,'cancel preserves assignment')
clickText('Blocked Choice')
clickText('Переназначить')
assert(#calls.sets==1 and calls.sets[1].confirmed=='foreign' and #escapeHandlers==0,'confirmation passes the occupant')
calls.sets={}
pressKey('Page Up')
clickText('Пресеты Hotbuild')
clickText('Preset Fresh')
assert(#calls.sets==1 and calls.sets[1].key=='PageUp','UI stores canonical PageUp rather than display label')
assert(calls.sets[1].mods.ctrl and calls.sets[1].mods.shift and calls.sets[1].mods.alt,
    'saved key retains all selected modifiers')
assert(#escapeHandlers==0,'saving closes modal and pops Escape handler')
assert(key.color==theme.Colors.accent, 'closing modal restores the selected combination fill')

-- Escape closes the modal; destroying the editor also tears down an open modal and tooltip state.
clickText('Ctrl'); clickText('Shift'); clickText('Alt')
for _,baseConflict in ipairs({false,true}) do
    service.shiftConflict=true
    service.baseConflict=baseConflict
    calls.sets={}; calls.batches={}
    pressKey('Q'); clickText('Действия'); clickText('▸ Приказы и прочее'); clickText('+ Shift')
    assert(#calls.sets==0 and #calls.batches==0 and #escapeHandlers==2,'+ Shift checks conflicts before saving either chord')
    clickText('Переназначить')
    if baseConflict then
        assert(#calls.sets==0 and #calls.batches==0 and #escapeHandlers==2,'each occupied chord requires its own confirmation')
        clickText('Переназначить')
    end
    assert(#calls.sets==0 and #calls.batches==1 and #escapeHandlers==0,'confirming + Shift uses one atomic batch and closes the chooser')
    local batch=calls.batches[1]
    assert(batch.key=='Q' and not batch.mods.shift and batch.baseReceipt==(baseConflict and 'faf-q' or nil),
        'base shortcut receives only its own confirmation')
    assert(batch.shiftReceipt=='faf-shift-q','Shift+Q receives the confirmed FAF occupant')
    local base,shifted=assignments[#assignments-1],assignments[#assignments]
    assert(base.key=='Q' and not base.modifiers.shift and shifted.key=='Q' and shifted.modifiers.shift and base.ref==shifted.ref,
        'the mock service records the two requested chords as one operation')
end
service.shiftConflict=nil
service.baseConflict=nil
pressKey('C'); clickText('Действия'); clickText('▸ Приказы и прочее'); clickText('Select Engineer')
assert(findText('Двойное нажатие') and findText('Все такие юниты') and #escapeHandlers==2,
    'eligible action immediately offers the allowed second press')
clickText('Все такие юниты')
assert(service.double and service.double.first=='action' and service.double.second=='all_same' and service.double.key=='C',
    'double action is saved for the selected chord')
assert(findText('Двойное нажатие…') and #escapeHandlers==1,'saved option can be edited again')
clickText('Двойное нажатие…'); clickText('Без повтора')
assert(not service.double,'double action can be disabled independently')
escapeHandlers[#escapeHandlers]()
pressKey('B')
assert(slotValue('Стройка:')=='Building' and slotValue('Действия:')=='Composite',
    'a preset linked in another editor is displayed in the two slots')
local bAssignment
for _,a in ipairs(assignments) do if a.key=='B' and not a.foreign then bAssignment=a end end
assert(bAssignment)
service.failClear=true
clickText('Снять действия')
assert(slotValue('Стройка:')=='Building' and slotValue('Действия:')=='Composite'
    and findText('Симулированная ошибка очистки.') and calls.clears[#calls.clears].ref==bAssignment.linkedRef,
    'failed action-slot clear preserves its ref and displayed state and reports the error')
service.failClear=false
local linkedRef=bAssignment.linkedRef
clickText('Снять действия')
assert(calls.clears[#calls.clears].ref==linkedRef and calls.clears[#calls.clears].key=='B'
    and slotValue('Стройка:')=='Building' and slotValue('Действия:')=='Не назначено' and not findText('Снять действия'),
    'action-slot clear targets linkedRef and leaves the building slot assigned')
local presetRef=bAssignment.ref
clickText('Снять стройку')
assert(calls.clears[#calls.clears].ref==presetRef and calls.clears[#calls.clears].key=='B'
    and slotValue('Стройка:')=='Не назначено' and slotValue('Действия:')=='Не назначено' and not findText('Снять стройку'),
    'building-slot clear targets the preset ref and refreshes the open dialog')
escapeHandlers[#escapeHandlers]()
pressKey('V')
assert(not findText('Снять стройку') and findText('Снять действия') and slotValue('Действия:')=='Action only',
    'only the assigned action can be cleared')
escapeHandlers[#escapeHandlers]()
pressKey('N')
assert(not findText('Снять действия') and findText('Снять стройку') and slotValue('Стройка:')=='Building only',
    'only the assigned building can be cleared')
escapeHandlers[#escapeHandlers]()
pressKey('F1')
do
    local row=findText('Действия:').parent
    local full
    for control,tip in pairs(tooltips) do if control.parent==row then full=tip.detail() end end
    assert(full and full:find('custom tooltip',1,true) and slotValue('Действия:'):find('…',1,true)
        and not findText('Снять действия'),'long external bindings have a full tooltip and no misleading clear button')
end
escapeHandlers[#escapeHandlers]()
pressKey('A'); local modal
for _,c in ipairs(controls) do if c.Width()==760 and c.Height()==760 and c.parent and c.parent.Width()==1080 and not c.destroyed then modal=c end end
assert(modal and #escapeHandlers==1)
escapeHandlers[#escapeHandlers]()
assert(modal.destroyed and #escapeHandlers==0,'Escape destroys modal and removes handler')
do
    held(17,true)
    pressKey('P')
    assert(slotValue('Действия:')=='patrol','a native binding is shown in the removable action slot')
    clickText('Снять действия')
    assert(calls.clears[#calls.clears].ref.kind=='native' and slotValue('Действия:')=='Не назначено')
    held(17,false)
    clickText('▸ Приказы и прочее')
    local picker=findText('Claret').parent.parent
    assert(findText('Действия') and not findText('Технические'))
    clickText('FAF')
    assert(#escapeHandlers==1 and findText('▸ Камера FAF') and not findText('▸ Отладка')
        and not findText('Действия') and not findText('Select Engineer') and findText('Основные'),
        'FAF replaces Claret categories inside the same picker')
    local list=findText('▸ Камера FAF').parent.parent
    list:ScrollPages(nil,1)
    assert(findText('▸ Category 14') and not findText('▸ Камера FAF'),'last category is reachable')
    clickText('Claret'); clickText('FAF')
    assert(findText('▸ Category 14') and not findText('▸ Камера FAF'),'FAF restores its scroll position')
    local input
    for _,c in ipairs(controls) do if c.parent==picker and c.OnTextChanged then input=c end end
    input:OnTextChanged('cam_free')
    local camera=findText('Free camera')
    assert(camera and camera.textColor==theme.Colors.muted and tooltips[camera.parent].detail()=='cam_free · Ctrl-F',
        'search by native ID includes collapsed categories and shows existing bindings')
    clickText('Claret')
    assert(input:GetText()=='' and not findText('Free camera') and findText('Select Engineer'),
        'Claret restores its own search and expanded groups')
    clickText('FAF')
    assert(input:GetText()=='cam_free' and findText('Free camera'),'FAF restores its search')
    clickText('Технические')
    assert(input:GetText()=='' and findText('▸ Отладка') and not findText('Free camera'))
    clickText('▸ Отладка')
    clickText('Debug chat')
    assert(#escapeHandlers==2 and findText('Хотите переназначить?'))
    clickText('Отмена')
    assert(#escapeHandlers==1 and findText('Debug chat'))
    clickText('Claret'); clickText('FAF')
    assert(findText('Debug chat'),'FAF remembers the last category and its expansion')
    clickText('Основные'); clickText('Free camera')
    local saved=calls.sets[#calls.sets]
    assert(#escapeHandlers==0 and saved.ref.id=='cam_free' and saved.key=='P' and saved.mods.ctrl,
        'switching tabs keeps the original chord and saving closes the picker')
end
pressKey('A'); local finalModal
for _,c in ipairs(controls) do if c.Width()==760 and c.Height()==760 and c.parent and c.parent.Width()==1080 and not c.destroyed then finalModal=c end end
assert(finalModal and #escapeHandlers==1)
clickText('FAF'); clickText('Технические'); clickText('▸ Отладка'); clickText('Debug chat')
assert(#escapeHandlers==2)
local tooltipBeforeDestroy=tooltipDestroys
frame:Destroy()
assert(finalModal.destroyed and #escapeHandlers==0 and tooltipDestroys==tooltipBeforeDestroy+1,
    'destroying frame cleans modal, Escape handler and active tooltip')

-- Early warning only: LuaPlus uses a 32-upvalue limit.
local visited={}
local function checkUpvalues(fn)
    if type(fn)~='function' or visited[fn] then return end
    visited[fn]=true
    local count,index=0,0
    while true do
        local name,value=debug.getupvalue(fn,index+1)
        if not name then break end
        index=index+1
        -- Fengari (Lua 5.3) lists _ENV as an upvalue; LuaPlus 5.1 resolves globals without one.
        if name~='_ENV' then count=count+1 end
        if type(value)=='function' then checkUpvalues(value) end
    end
    assert(count<=32,'keyboard editor closure exceeds 32 captured values: '..count..' at '..tostring(debug.getinfo(fn).linedefined))
end
checkUpvalues(editorModule.Create)
for _,c in ipairs(controls) do for _,value in pairs(c) do checkUpvalues(value) end end
print('PASS: keyboard editor canonical keys, modifiers, tooltip, choices, independent slot clear, collisions, modal cleanup, scale and closure limits')

