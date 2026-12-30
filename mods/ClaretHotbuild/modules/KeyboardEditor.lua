local function T(key, first, second, third)
    local core = ReUI and ReUI.ClaretCore
    local localization=core and core.Localization
    if localization and type(localization.Text)=='function' then return localization.Text(key, first, second, third) end
    return key
end

-- Standalone Hotbuild keyboard map. Assignment storage and conflict policy live in service.
-- Keyboard rows use logical UI units.
local keyRows = {
    {0, 0, {{'Esc','Esc'}, {'F1','F1',1,1}, {'F2','F2'}, {'F3','F3'}, {'F4','F4'}, {'F5','F5',1,0.35}, {'F6','F6'}, {'F7','F7'}, {'F8','F8'}, {'F9','F9',1,0.35}, {'F10','F10'}, {'F11','F11'}, {'F12','F12'}}},
    {0, 70, {{'~','Tilde'},{'1','1'},{'2','2'},{'3','3'},{'4','4'},{'5','5'},{'6','6'},{'7','7'},{'8','8'},{'9','9'},{'0','0'},{'-','Minus'},{'=','Equals'},{'Backspace','Backspace',2}}},
    {0, 126, {{'Tab','Tab',1.5},{'Q','Q'},{'W','W'},{'E','E'},{'R','R'},{'T','T'},{'Y','Y'},{'U','U'},{'I','I'},{'O','O'},{'P','P'},{'[','LeftBracket'},{']','RightBracket'},{'\\','Backslash',1.5}}},
    {0, 182, {{'Caps','CapsLock',1.75},{'A','A'},{'S','S'},{'D','D'},{'F','F'},{'G','G'},{'H','H'},{'J','J'},{'K','K'},{'L','L'},{';','Semicolon'},{"'",'Quote'},{'Enter','Enter',2.25}}},
    {0, 238, {{'Shift',false,2.25,0,'shift'},{'Z','Z'},{'X','X'},{'C','C'},{'V','V'},{'B','B'},{'N','N'},{'M','M'},{',','Comma'},{'.','Period'},{'/','Slash'},{'Shift',false,2.75,0,'shift'}}},
    {0, 294, {{'Ctrl',false,1.25,0,'ctrl'},{'Alt',false,1.25,1.25,'alt'},{'Space','Space',6.25},{'Alt',false,1.25,0,'alt'},{'Ctrl',false,1.25,2.5,'ctrl'}}},
    {850, 0, {{'Print','PrintScreen'},{'Scroll','ScrollLock'},{'Pause','Pause'}}},
    {850, 70, {{'Insert','Insert'},{'Home','Home'},{'Page Up','PageUp'}}},
    {850, 126, {{'Delete','Delete'},{'End','End'},{'Page Down','PageDown'}}},
    {850, 238, {{'hotbuild.keyboard.mouse5','XButton2',1.5}}},
    {850, 294, {{'hotbuild.keyboard.mouse4','XButton1',1.5}}},
    {0, 370, {{'Num Lock','NumLock'},{'/','NumSlash'},{'*','NumStar'},{'-','NumMinus'}}},
    {0, 424, {{'Num7','Num7'},{'Num8','Num8'},{'Num9','Num9'},{'+','NumPlus',1,0,false,104}}},
    {0, 478, {{'Num4','Num4'},{'Num5','Num5'},{'Num6','Num6'}}},
    {0, 532, {{'Num1','Num1'},{'Num2','Num2'},{'Num3','Num3'}}},
    {0, 586, {{'Num0','Num0',2},{'.','NumPeriod'}}},
}
local comboNames = {'','Ctrl','Shift','Ctrl+Shift','Alt','Ctrl+Alt','Shift+Alt','Ctrl+Shift+Alt'}
local function ComboIndex(m)
    local n=1
    if m and m.ctrl then n=n+1 end
    if m and m.shift then n=n+2 end
    if m and m.alt then n=n+4 end
    return n
end
local function CloneModifiers(m)
    return {ctrl=m and m.ctrl or false,shift=m and m.shift or false,alt=m and m.alt or false}
end
local function Short(s,n)
    s=tostring(s or '')
    local p,count=1,0
    while p<=string.len(s) and count<n do
        local b=string.byte(s,p); p=p+(b<128 and 1 or (b<224 and 2 or (b<240 and 3 or 4))); count=count+1
    end
    return p<=string.len(s) and string.sub(s,1,p-1)..'…' or s
end
local function Fold(text)
    local folded=string.gsub(string.lower(tostring(text or '')),'\208[\129\144-\175]',function(letter)
        local b=string.byte(letter,2)
        if b==129 then return string.char(209,145) end
        if b<160 then return string.char(208,b+32) end
        return string.char(209,b-32)
    end)
    return string.gsub(folded,'\209\145','\208\181')
end
local function FormatContext(context)
    if type(context)=='string' then return context end
    if type(context)~='table' then return '' end
    local labels={}
    for _,value in ipairs(context) do
        local raw=tostring(value)
        local key='hotbuild.context.'..raw
        local label=T(key)
        table.insert(labels,label~=key and label or raw)
    end
    return table.concat(labels,', ')
end

local function ActionSection(id)
    if id=='build_storage_nearest' or id=='build_fabs_nearest' then return 5 end
    if string.find(id,'^split_') or id=='cycle_unit_types_in_sel' then return 2 end
    if string.find(id,'^select_') or id=='cycle_idle_factories' then return 1 end
    if string.find(id,'^acu_') or id=='overcharge' or id=='teleport' then return 3 end
    if id=='dock' or id=='dock_damaged' then return 8 end
    if string.find(id,'transport') or id=='ferry' then return 4 end
    if string.find(id,'upgrade') or id=='create_template_factory' or id=='repeat_queue' or id=='remove_queue'
        or id=='reclaim' or id=='repair' or id=='capture' or id=='cap' or id=='assist'
        or id=='filter_highest_engineer_and_assist' then return 5 end
    if string.find(id,'^toggle_') or id=='shield' or id=='stealth' or id=='discharge'
        or string.find(id,'pause') then return 6 end
    if string.find(id,'^ping_') then return 9 end
    return 7
end

local function T(key, first, second, third)
    local core = ReUI and ReUI.ClaretCore
    local localization=core and core.Localization
    if localization and type(localization.Text)=='function' then return localization.Text(key,first,second,third) end
    return key
end

local exclusiveGroups={
    build_storage_nearest=1, build_fabs_nearest=1,
    ping_object_marker=2,
    claret_strategic_rings_create=3, claret_strategic_rings_vision=3,
    claret_selection_lock=4, claret_selection_lock_hover=4,
}

-- FAF's action categories describe what a key does; ownership stays separate
-- so a native order can share the action color and retain its warning outline.
local nativeKinds={
    orders='action', ordersAdvanced='action', ordersQueueBased='action', ordersContextBased='action',
    selection='action', selectionQuickSelect='action', selectionSubgroups='action',
    selectionControlGroups='groups', camera='camera', ui='interface', chat='communication',
    game='game', debug='system', ai='system',
    hotbuilding='building', hotbuildingAlternative='building', hotbuildingExtra='building',
}
local nativeOverrides={
    ClaretCore_OpenMenu='interface', pause='game', quick_save='game', quick_load='game',
}
local function AssignmentKind(ref)
    if not ref then return nil end
    if ref.kind=='preset' then return 'building' end
    if ref.kind=='composite' then return 'composite' end
    local id=ref.id or ''
    if type(id)~='string' then return nil end
    if ref.kind=='action' and exclusiveGroups[id] then return 'exclusive' end
    if string.find(id,'^ping_') then return 'communication' end
    if ref.kind=='action' then return 'action' end
    if ref.kind=='foreign' then return nativeOverrides[id] or nativeKinds[ref.category] end
    return nil
end
local kindTokens={
    building='keyBuilding', action='keyAction', composite='keyComposite', exclusive='keyExclusive',
    groups='keyGroups', camera='keyCamera', interface='keyInterface', communication='keyCommunication',
    game='keyGame', system='keySystem', mixed='keyMixed',
}

local function AssignmentTitle(env,box,modifiers,caption,ratio)
    local C,L,Theme=env.C,env.L,env.Theme
    local title=T('hotbuild.keyboard_editor.s001')
    env.Panel(box,24,16,4,24,C.accent):DisableHitTest()
    local heading=env.Text(box,title,36,16,20,C.text)
    local x=52+math.ceil(heading:GetStringAdvance(title)/ratio)
    local function Keycap(value,main)
        local cap=env.Panel(box,x,12,36,32,main and C.selected or C.raised)
        cap:DisableHitTest()
        local label=env.Text(cap,value,0,0,Theme.Metrics.text,main and C.accentText or C.text)
        local width=math.max(36,math.ceil(label:GetStringAdvance(value)/ratio)+20)
        L(cap):Width(width)
        L(label):AtCenterIn(cap)
        Theme.Outline(cap,L,width,32,main and C.selectedBorder or C.border)
        if not main then
            env.Text(box,'+',x+width+6,18,Theme.Metrics.text,C.muted)
            x=x+width+24
        end
    end
    if modifiers.ctrl then Keycap('Ctrl') end
    if modifiers.shift then Keycap('Shift') end
    if modifiers.alt then Keycap('Alt') end
    Keycap(caption,true)
end

local function BuildColorLegend(env,ratio)
    local legend=env.Group(env.frame)
    local width=616
    env.L(legend):AtLeftTopIn(env.frame,440,88):Width(width):Height(44)
    legend:DisableHitTest()
    local entries={}
    for _,kind in ipairs({
        'building','action','composite','exclusive','mixed','game',
        'interface','groups','camera','communication','system','foreign',
    }) do
        local token=kindTokens[kind]
        local swatch=env.Panel(legend,0,0,14,14,token and rawget(env.C,token) or env.C.accent)
        swatch:DisableHitTest()
        local text=T('hotbuild.keyboard.colors.short.'..kind)
        local label=env.Text(legend,text,0,0,13,env.C.text)
        table.insert(entries,{kind=kind,swatch=swatch,label=label,width=18+math.ceil(label:GetStringAdvance(text)/ratio)})
    end
    return legend,function(used)
        local total,gap=0,10
        for _,entry in ipairs(entries) do
            if used[entry.kind] then total=total+entry.width+gap end
        end
        local x,y=0,total-gap>width and 0 or 11
        for _,entry in ipairs(entries) do
            if used[entry.kind] then
                -- Balance the two lines at the nearest gap to the midpoint.
                if y==0 and x+entry.width+gap>total-x then x,y=0,22 end
                env.L(entry.swatch):AtLeftTopIn(legend,x,y+4)
                env.L(entry.label):AtLeftTopIn(legend,x+18,y+3)
                entry.swatch:Show(); entry.label:Show()
                x=x+entry.width+gap
            else
                entry.swatch:Hide(); entry.label:Hide()
            end
        end
    end
end

local function OrganizeChoices(choices, exclusive)
    if exclusive then
        local names={'hotbuild.keyboard.picker.exclusive_build','hotbuild.keyboard.picker.exclusive_ping',
            'hotbuild.keyboard.picker.exclusive_rings','hotbuild.keyboard.group.selection'}
        local sections={{},{},{},{}}
        for _,choice in ipairs(choices) do
            local id=(choice.ref or choice).id or ''
            local group=exclusiveGroups[id]
            if group then table.insert(sections[group],choice) end
        end
        local result={}
        for i,items in ipairs(sections) do
            table.sort(items,function(a,b) return (a.label or '')<(b.label or '') end)
            if table.getn(items)>0 then
                table.insert(result,{heading=T(names[i]),id='exclusive'..i,level=1})
                for _,item in ipairs(items) do table.insert(result,item) end
            end
        end
        return result
    end
    local names={'hotbuild.keyboard.group.selection','hotbuild.keyboard.group.split','hotbuild.keyboard.group.acu','hotbuild.keyboard.group.transport',
        'hotbuild.keyboard.group.build','hotbuild.keyboard.group.toggle','hotbuild.keyboard.group.orders','hotbuild.keyboard.group.air',
        'hotbuild.keyboard.group.communication'}
    local sections={{},{},{},{},{},{},{},{},{}}
    for _,choice in ipairs(choices) do
        local ref=choice.ref or choice
        if not exclusiveGroups[ref.id or ''] then
            table.insert(sections[ActionSection(ref.id or '')],choice)
        end
    end
    local selectionNames={'hotbuild.keyboard.picker.factories','hotbuild.keyboard.picker.air',
        'hotbuild.keyboard.picker.land','hotbuild.keyboard.picker.naval',
        'hotbuild.keyboard.picker.builders','hotbuild.keyboard.picker.other'}
    local selection={{},{},{},{},{},{}}
    for _,choice in ipairs(sections[1]) do
        local id=(choice.ref or choice).id or ''
        local category=6
        if string.find(id,'factor') then category=1
        elseif string.find(id,'air') or string.find(id,'bomber') or string.find(id,'fighter')
            or string.find(id,'gunship') or string.find(id,'scout') or string.find(id,'transport') then category=2
        elseif string.find(id,'land') or id=='select_experimentals' or id=='select_t3_stealth'
            or id=='select_t3_mml' then category=3
        elseif string.find(id,'naval') then category=4
        elseif string.find(id,'engineer') or string.find(id,'acu') then category=5 end
        table.insert(selection[category],choice)
    end
    local result={}
    for i,items in ipairs(sections) do
        table.sort(items,function(a,b) return (a.label or '')<(b.label or '') end)
        if table.getn(items)>0 then
            table.insert(result,{heading=T(names[i]),id='section'..i,level=1})
            if i==1 then
                for j,subitems in ipairs(selection) do
                    if table.getn(subitems)>0 then
                        table.insert(result,{heading=T(selectionNames[j]),id='selection'..j,level=2})
                        for _,item in ipairs(subitems) do table.insert(result,item) end
                    end
                end
            else
                for _,item in ipairs(items) do table.insert(result,item) end
            end
        end
    end
    return result
end

-- Measure the rendered label. Character counts alone cannot keep wide mod
-- names clear of the next column or of the per-key action.
local function FitCell(label,value,width)
    if label:GetStringAdvance(value)<=width then return value end
    local low,high=0,string.len(value)
    while low<high do
        local mid=math.ceil((low+high)/2)
        if label:GetStringAdvance(Short(value,mid))>width then high=mid-1 else low=mid end
    end
    return Short(value,low)
end

local function OpenTransfer(env,Button,Tooltip,decisions,showKept,initialPage)
    env.CloseDialog()
    env.ShowKeyTooltip(nil)
    decisions=decisions or {}
    local preview,why=env.service:PreviewTransfer(decisions)
    local changes=preview and preview.rows or {}
    local kept=preview and preview.kept or {}
    local count=table.getn(changes)
    local state,L,C=env.uiState,env.L,env.C
    local Text,Panel=env.Text,env.Panel
    local box=env.Controls.KeyboardDialog(env,'hotbuild.transfer.title',844,true)
    local warning=Panel(box,24,52,984,36,C.warningSurface)
    warning:DisableHitTest()
    Text(warning,'hotbuild.transfer.warning',12,8,16,C.warning)
    local summary=why or (count==0 and T('hotbuild.transfer.current')
        or T('hotbuild.transfer.summary',count,preview.added,table.getn(kept)))
    Text(box,summary,24,100,15,why and C.danger or C.text)
    Text(box,'hotbuild.transfer.chord',36,150,15,C.muted)
    if preview and (preview.dependencies or 0)>0 then
        Text(box,T('hotbuild.transfer.dependencies',preview.dependencies),24,124,14,C.warning)
    elseif (changes[1] and changes[1].warning) or (kept[1] and kept[1].choice) then
        Text(box,'hotbuild.transfer.review',24,124,14,C.warning)
    end
    Text(box,'hotbuild.transfer.source',196,150,15,C.muted)
    local heading=Text(box,'',504,150,15,C.muted)
    local page,size,pages,items=1,16,1,changes
    local number=Text(box,'',92,792,15)
    local changeTab,keptTab
    local rows={}
    for index=1,size do
        local row=Panel(box,24,176+(index-1)*36,984,35,C.surface)
        local slot={row=row,key=Text(row,'',12,7,16),before=Text(row,'',172,7,16,C.muted),
            after=Text(row,'',480,7,16)}
        slot.toggle=Button(row,'',852,1,128,32,function()
            local item=slot.item
            if not item or not item.choice then return end
            decisions[item.choice]=items==kept
            OpenTransfer(env,Button,Tooltip,decisions,items==kept,page)
        end,false,nil,nil,function() return state.dialog==box and not IsDestroyed(box) end)
        Tooltip.AddAutoUpdatedControlTooltip(row,function() return slot.item and slot.item.chord or '' end,
            function()
                if not slot.item then return '' end
                local details=slot.item.details
                return (slot.item.previous~='' and slot.item.previous or '—')..' → '..slot.item.name
                    ..(details and details~='' and ('\n'..details) or '')
            end)
        rows[index]=slot
    end
    local function SelectTab(tab,active)
        tab:SetBaseStyle(active and C.selected or C.raised,active and C.selectedBorder or C.border)
        tab:SetTextColor(active and C.accentText or C.text)
    end
    local function Draw(value,list)
        items=list or items
        if changeTab then
            SelectTab(changeTab,items==changes)
            SelectTab(keptTab,items==kept)
        end
        heading:SetText(items==changes and T('hotbuild.faf.after') or T('hotbuild.transfer.reason'))
        pages=math.max(1,math.ceil(table.getn(items)/size))
        page=math.max(1,math.min(pages,value))
        number:SetText(page..' / '..pages)
        for i,slot in ipairs(rows) do
            local item=items[(page-1)*size+i]
            slot.item=item
            if item then
                slot.row:Show()
                local toggle=item.choice and item.choice==item.chord
                local before=item.warning or (item.previous~='' and item.previous or '—')
                slot.key:SetText(FitCell(slot.key,item.chord,L:ScaleNumber(148)))
                slot.before:SetText(FitCell(slot.before,before,L:ScaleNumber(296)))
                slot.before:SetColor(item.warning and C.warning or C.muted)
                slot.after:SetText(FitCell(slot.after,item.name,L:ScaleNumber(toggle and 360 or 492)))
                slot.after:SetColor(item.dependency and C.warning or C.text)
                if toggle then
                    slot.toggle:SetLabel(T(items==kept and 'hotbuild.transfer.include' or 'hotbuild.transfer.skip'))
                    slot.toggle:Show()
                else slot.toggle:Hide() end
            else slot.row:Hide() end
        end
    end
    if preview then
        Text(box,'hotbuild.transfer.rules',24,758,14,C.muted)
        Button(box,'<',24,784,48,36,function() Draw(page-1) end)
        Button(box,'>',164,784,48,36,function() Draw(page+1) end)
        if next(kept) and count>0 then
            changeTab=Button(box,'hotbuild.transfer.changes',236,784,156,36,function() Draw(1,changes) end)
            keptTab=Button(box,'hotbuild.transfer.kept',400,784,172,36,function() Draw(1,kept) end)
        end
    end
    Draw(initialPage or 1,(count==0 or (showKept and kept[1] and kept[1].choice)) and kept or changes)
    Button(box,'hotbuild.common.cancel',864,784,144,36,env.CloseDialog)
    if count>0 then
        Button(box,'hotbuild.transfer.apply',588,784,264,36,function()
            if state.dialog~=box or IsDestroyed(box) then return end
            local saved,message=preview:Apply()
            env.CloseDialog()
            env.LoadAssignments()
            env.Refresh()
            env.Status(message,not saved)
        end,true,nil,nil,function() return state.dialog==box and not IsDestroyed(box) end)
    end
    state.dialogEscape=function() env.CloseDialog(); return true end
    env.Escape.PushEscapeHandler(state.dialogEscape)
end

function Create(parent, service, embedded, perf)
    local shellStart=perf and perf:Now()
    local Theme=import('/mods/ClaretCore/modules/Theme.lua'); local C=Theme.Colors
    local function HoverFill(fill)
        if fill==C.accent then return C.accentHover end
        for _,token in pairs(kindTokens) do
            if fill==rawget(C,token) then return rawget(C,token..'Hover') or C.accentHover end
        end
        return C.hover
    end
    local Group=import('/lua/maui/group.lua').Group
    local Helpers=import('/lua/maui/layouthelpers.lua')
    local Tooltip=import('/lua/ui/game/tooltip.lua')
    local Escape=embedded and embedded.lesson and embedded.lesson.escape or import('/lua/ui/dialogs/eschandler.lua')
    local pixel=Helpers.GetPixelScaleFactor()
    local scale=embedded and embedded.scale or math.max(0.25,math.min(pixel,(parent.Width()-24)/1080,(parent.Height()-24)/920))
    local ratio=scale/pixel; local L=ReUI.UI.FloorLayouter(scale)
    local frame=Group(parent)
    frame:DisableHitTest()
    local uiState={dialog=nil,overlay=nil,dialogEscape=nil,confirmation=nil}
    local CloseDialog
    local oldDestroy=frame.OnDestroy
    frame.OnDestroy=function(self)
        if uiState.confirmation then Escape.PopEscapeHandler(); uiState.confirmation=nil end
        if uiState.dialogEscape then Escape.PopEscapeHandler(); uiState.dialogEscape=nil end
        if uiState.dialog then uiState.dialog:Destroy(); uiState.dialog=nil end
        if uiState.overlay then uiState.overlay:Destroy(); uiState.overlay=nil end
        Tooltip.DestroyMouseoverDisplay(); oldDestroy(self)
    end
    local ok,err=pcall(function()
        -- Keep setup-only locals inside the protected function: LuaPlus
        -- counts captures used by its nested callbacks against its limit too.
        local keyButtons,modifierButtons={},{}
        local UpdateHeight
        local Bitmap=import('/lua/maui/bitmap.lua').Bitmap
        local UI=import('/lua/ui/uiutil.lua')
        local Controls=import('/mods/ClaretHotbuild/modules/EditorControls.lua')
        L(frame):Width(1080):Height(920):AtCenterIn(parent)
        if embedded then
            L(frame):AtLeftTopIn(parent,0,0)
            frame.Depth:Set(function() return parent.Depth()+1 end)
        else frame.Depth:Set(1000) end
        if not embedded then Theme.AnimateCentered(frame,parent,L) end
        local function Panel(owner,x,y,w,h,color)
            local p=Bitmap(owner); p:SetSolidColor(color or C.surface); L(p):AtLeftTopIn(owner,x,y):Width(w):Height(h)
            p.Depth:Set(function() return owner.Depth()+1 end)
            if uiState.dialog then
                local ancestor=owner
                while ancestor and ancestor~=uiState.dialog do ancestor=ancestor.GetParent and ancestor:GetParent() or ancestor.parent end
                if ancestor==uiState.dialog then
                    if owner==uiState.dialog then p.Depth:Set(function() return uiState.dialog.Depth()+2 end)
                    else p.Depth:Set(function() return owner.Depth()+1 end) end
                end
            end
            return p
        end
        local function Text(owner,value,x,y,size,color)
            if type(value)=='string' and string.sub(value,1,9)=='hotbuild.' then value=T(value) end
            local t=UI.CreateText(owner,value or '',(size or 14)*ratio,Theme.Fonts.body); t:SetColor(color or C.text); t:DisableHitTest(); L(t):AtLeftTopIn(owner,x,y)
            t.Depth:Set(function() return owner.Depth()+2 end)
            if uiState.dialog then
                local ancestor=owner
                while ancestor and ancestor~=uiState.dialog do ancestor=ancestor.GetParent and ancestor:GetParent() or ancestor.parent end
                if ancestor==uiState.dialog then
                    if owner==uiState.dialog then t.Depth:Set(function() return uiState.dialog.Depth()+2 end)
                    else t.Depth:Set(function() return owner.Depth()+1 end) end
                end
            end
            return t
        end
        local function Button(owner,value,x,y,w,h,callback,primary,hoverColor,style,releaseOwner)
            local normal=primary and C.accent or C.raised
            local b=Panel(owner,x,y,w,h,normal); local border=Theme.Outline(b,L,w,h,primary and C.selectedBorder or C.border)
            local title=Text(b,value,12,7,style=='tab' and Theme.Metrics.heading or Theme.Metrics.buttonText)
            if style~='heading' then L(title):AtCenterIn(b) end
            local baseColor,baseBorder=normal,primary and C.selectedBorder or C.border
            local hovered=false
            local function Paint()
                if b.pressed then b:SetSolidColor(baseColor==C.accent and C.accentPressed or C.pressed); border(C.selectedBorder)
                elseif hovered then b:SetSolidColor(hoverColor or (baseColor==C.accent and C.accentHover or C.hover)); border(C.selectedBorder)
                else b:SetSolidColor(baseColor); border(baseBorder) end
            end
            local function Restore() Paint() end
            local function IsLeft(e)
                if e.Modifiers and (e.Modifiers.Right or e.Modifiers.Middle) then return false end
                if e.KeyCode~=nil and e.KeyCode~='LBUTTON' and e.KeyCode~=1 then return false end
                -- Native MAUI emits RawKeyCode=0 for mouse events. Zero is
                -- absent evidence, not a competing button; explicit KeyCode
                -- (or documented numeric mouse code) must still identify release.
                if e.RawKeyCode~=nil and e.RawKeyCode~=0 and e.RawKeyCode~=1 then return false end
                return e.KeyCode=='LBUTTON' or e.KeyCode==1 or e.RawKeyCode==1
                    or (e.Type=='ButtonPress' and e.Modifiers and e.Modifiers.Left==true)
            end
            local function Inside(e)
                if type(e.MouseX)~='number' or type(e.MouseY)~='number' then return false end
                return e.MouseX>=b.Left() and e.MouseY>=b.Top()
                    and e.MouseX<b.Left()+b.Width() and e.MouseY<b.Top()+b.Height()
            end
            b.HandleEvent=function(self,e)
                if releaseOwner then
                    if not releaseOwner() or IsDestroyed(self) then self.pressed=false; return true end
                    if e.Type=='MouseEnter' then hovered=true
                    elseif e.Type=='MouseExit' then hovered=false; self.pressed=false
                    elseif e.Type=='ButtonPress' then
                        self.pressed=IsLeft(e) and Inside(e) and not self.pressed
                    elseif e.Type=='ButtonRelease' then
                        local apply=self.pressed and IsLeft(e) and Inside(e)
                        self.pressed=false; Paint()
                        if apply then callback() end
                        return true
                    elseif e.Type=='ButtonDClick' then self.pressed=false end
                    Paint(); return true
                end
                if e.Type=='MouseEnter' then hovered=true; Paint()
                elseif e.Type=='MouseExit' then hovered=false; self.pressed=false; Paint()
                elseif e.Type=='ButtonRelease' then self.pressed=false; Paint()
                elseif e.Type=='ButtonPress' and not (e.Modifiers and e.Modifiers.Right) then self.pressed=true; Paint(); callback(); return true end
                return true
            end
            function b:SetBaseStyle(color,outline)
                baseColor,baseBorder=color,outline or C.border
                if not hovered then Restore() end
            end
            function b:SetTextColor(color) title:SetColor(color) end
            function b:SetLabel(value) title:SetText(value) end
            function b:ResetHover() hovered=false; Restore() end
            return b
        end
        local status=Text(frame,'',24,540,13,C.muted)
        if service.RestoreStatus and service:RestoreStatus() then
            Text(frame,service:RestoreStatus(),24,54,16,C.warning)
            return
        end
        local colorError=false
        local function Status(message,isError,arg1,arg2,arg3)
            if type(message)=='string' and string.sub(message,1,9)=='hotbuild.' then message=T(message,arg1,arg2,arg3) end
            colorError=false
            status:SetText(Short(message,140)); status:SetColor(isError and C.danger or C.muted)
        end
        Panel(frame, 24, 20, 4, 24, C.accent):DisableHitTest()
        Text(frame, 'hotbuild.page.keyboard.title', 40, 16, Theme.Metrics.title)
        Text(frame, 'hotbuild.keyboard.instructions', 24, 54, Theme.Metrics.secondaryText, C.muted)
        local lesson=embedded and embedded.lesson
        local modifier={ctrl=false,shift=lesson and lesson.shift or false,alt=false}
        local Prefs=lesson and lesson.prefs or import('/lua/user/prefs.lua')
        local colorPreference='ClaretHotbuildKeyboardColors'
        local paletteAvailable=true
        for _,token in pairs(kindTokens) do
            if not rawget(C,token) then paletteAvailable=false; break end
        end
        local prefOk,prefValue=pcall(Prefs.GetFromCurrentProfile,colorPreference)
        local colorsEnabled=paletteAvailable and prefOk and prefValue==true or false
        local manual={ctrl=false,shift=false,alt=false}
        local held={ctrl=false,shift=false,alt=false}
        local assignments={}; local keys={}
        local Refresh
        local choiceEnv
        local hoverKey,hoverPopup
        local function LoadAssignments()
            local assignmentStart=perf and perf:Now()
            assignments=service:GetAssignments(perf,true) or {}; keys={}
            if choiceEnv then choiceEnv.assignments=assignments end
            if perf then perf:Add('assignments',assignmentStart); perf:Emit('assignments') end
            for _,row in ipairs(keyRows) do for _,key in ipairs(row[3]) do if key[2] then keys[key[2]]=true end end end
            for _,a in ipairs(assignments) do if a.key then keys[a.key]=true end end
        end
        local function ShowKeyTooltip(key)
            if hoverPopup then hoverPopup:Destroy(); hoverPopup=nil end
            if not key or uiState.dialog then return end
            local button=keyButtons[key]
            if not button then return end
            local lines={}
            local function Add(value,color) table.insert(lines,{text=value,color=color or C.text}) end
            for _,a in ipairs(assignments) do
                if a.key==key and ComboIndex(a.modifiers)==ComboIndex(modifier) then
                    local ref=a.ref or {}
                    local detail=tostring(a.label or ref.id or T('hotbuild.keyboard.no_assignment'))
                    local suffix=(a.legacy or ref.legacy) and T('hotbuild.keyboard.legacy') or ''
                    local context=FormatContext(a.context)
                    local kind=AssignmentKind(ref)
                    if kind and (colorsEnabled or a.foreign) then Add(T('hotbuild.keyboard.colors.kind.'..kind),C.muted) end
                    if colorsEnabled then
                        local linkedKind=AssignmentKind(a.linkedRef)
                        if linkedKind then Add(T('hotbuild.keyboard.colors.kind.'..linkedKind),C.muted) end
                    end
                    if ref.kind=='preset' then
                        Add(T('hotbuild.keyboard.claret_hotbuild'),C.accentText)
                        Add(T('hotbuild.keyboard.building',tostring(a.presetLabel or detail)..suffix))
                        if a.linkedLabel then
                            local kind=a.linkedRef and a.linkedRef.kind=='action' and T('hotbuild.keyboard.bindings') or T('hotbuild.keyboard.multifunction')
                            Add(T('hotbuild.keyboard.claret_prefix',kind),C.accentText)
                            Add(T('hotbuild.keyboard.action',a.linkedLabel))
                        end
                    elseif ref.kind=='action' then
                        Add(T('hotbuild.keyboard.action',detail..suffix))
                    elseif ref.kind=='composite' then
                        Add(T('hotbuild.keyboard.claret_multi'),C.accentText)
                        Add(T('hotbuild.keyboard.action',detail..suffix))
                    else
                        if not kind then Add('FAF',C.hudValue) end
                        Add(detail..suffix)
                    end
                    if a.doubleLabel then Add(T('hotbuild.keyboard.repeat',a.doubleLabel)) end
                    if context~='' then Add(T('hotbuild.keyboard.contexts',context),C.muted) end
                end
            end
            if table.getn(lines)==0 then Add(T('hotbuild.keyboard.no_assignment')) end
            -- Measure the actual font at the shared UI scale; split at UTF-8 boundaries.
            local measure=Text(frame,'',0,0,13,C.text); measure:Hide()
            local wrapped={}
            for _,entry in ipairs(lines) do
                local line=entry.text
                local part=''; local pos=1
                while pos<=string.len(line) do
                    local byte=string.byte(line,pos)
                    local size=byte<128 and 1 or (byte<224 and 2 or (byte<240 and 3 or 4))
                    local char=string.sub(line,pos,pos+size-1); pos=pos+size
                    if part~='' and measure:GetStringAdvance(part..char)>456*ratio then
                        table.insert(wrapped,{text=part,color=entry.color}); part=''
                    end
                    part=part..char
                end
                if part~='' then table.insert(wrapped,{text=part,color=entry.color}) end
            end
            local contentWidth=0
            for _,line in ipairs(wrapped) do contentWidth=math.max(contentWidth,measure:GetStringAdvance(line.text)/ratio) end
            measure:Destroy()
            local combo=comboNames[ComboIndex(modifier)]
            local title=button.display..(combo~='' and (' · '..combo) or '')
            local titleMeasure=Text(frame,'',0,0,14,C.text); titleMeasure:Hide()
            contentWidth=math.max(contentWidth,titleMeasure:GetStringAdvance(title)/ratio)
            titleMeasure:Destroy()
            local width=math.max(200,math.min(480,math.ceil(contentWidth)+32))
            local count=table.getn(wrapped)
            local height=52+count*24
            local x=math.min(1056-width,24+button.x)
            local y=148+button.y+button.height+6
            if y+height>890 then y=math.max(0,148+button.y-height-6) end
            hoverPopup=Group(frame); L(hoverPopup):AtLeftTopIn(frame,x,y):Width(width):Height(height)
            hoverPopup.Depth:Set(function() return frame.Depth()+60 end)
            hoverPopup:DisableHitTest()
            local back=Panel(hoverPopup,0,0,width,height,C.surface); back:DisableHitTest()
            Theme.Outline(hoverPopup,L,width,height,C.border)
            local titleText=Text(hoverPopup,title,0,12,14,C.accentText)
            L(titleText):AtLeftTopIn(hoverPopup,(width-titleText:GetStringAdvance(title)/ratio)/2,12)
            for i=1,count do
                local line=Text(hoverPopup,wrapped[i].text,0,38+(i-1)*24,13,wrapped[i].color)
                L(line):AtLeftTopIn(hoverPopup,(width-line:GetStringAdvance(wrapped[i].text)/ratio)/2,38+(i-1)*24)
            end
        end
        CloseDialog=function()
            local hadDialog=uiState.dialog~=nil
            Tooltip.DestroyMouseoverDisplay()
            if uiState.confirmation then Escape.PopEscapeHandler(); uiState.confirmation=nil end
            if uiState.dialogEscape then Escape.PopEscapeHandler(); uiState.dialogEscape=nil end
            if uiState.dialog then uiState.dialog:Destroy(); uiState.dialog=nil end
            if uiState.overlay then uiState.overlay:Destroy(); uiState.overlay=nil end
            for _,button in pairs(keyButtons) do
                button.cell:SetSolidColor(button.fill); button.label:SetColor(button.textColor)
                button.outline(button.hasForeign and C.danger or button.outlineColor)
            end
            for _,button in ipairs(modifierButtons or {}) do if button.ResetHover then button:ResetHover() end end
            if hadDialog and UpdateHeight then UpdateHeight() end
        end
        choiceEnv={
            CloseDialog=CloseDialog, ShowKeyTooltip=ShowKeyTooltip, CloneModifiers=CloneModifiers,
            modifier=modifier, embedded=embedded, Panel=Panel, frame=frame, C=C, Group=Group,
            L=L, Theme=Theme, Controls=Controls, ComboIndex=ComboIndex, Text=Text,
            ReUI=ReUI, assignments=assignments, service=service, Escape=Escape,
            LoadAssignments=LoadAssignments, Refresh=function() if Refresh then Refresh() end end,
            Status=Status,
            OrganizeChoices=OrganizeChoices, Short=Short, FormatContext=FormatContext,
            Fold=Fold, uiState=uiState, ratio=ratio,
        }
        if not lesson and service.BackupCode then
            Button(frame,'hotbuild.backup.title',584,16,210,36,function()
                hoverKey=nil
                import('/mods/ClaretHotbuild/modules/BackupDialog.lua').Open(choiceEnv,Button)
            end)
        end
        Button(frame,'hotbuild.transfer.title',808,16,248,36,function()
            hoverKey=nil
            OpenTransfer(choiceEnv,Button,Tooltip)
        end)
        local function OpenChoices(key,caption)
            local env=choiceEnv
            local CloseDialog,ShowKeyTooltip,CloneModifiers=env.CloseDialog,env.ShowKeyTooltip,env.CloneModifiers
            local modifier,embedded,Panel,frame,C,Group=env.modifier,env.embedded,env.Panel,env.frame,env.C,env.Group
            local L,Theme,ComboIndex,Text=env.L,env.Theme,env.ComboIndex,env.Text
            local ReUI,assignments,service,Escape=env.ReUI,env.assignments,env.service,env.Escape
            local Refresh=env.Refresh
            local function LoadAssignments()
                env.LoadAssignments()
                assignments=env.assignments
            end
            local Status=env.Status
            local OrganizeChoices,Short,FormatContext,Fold=env.OrganizeChoices,env.Short,env.FormatContext,env.Fold
            local chosenModifier=CloneModifiers(modifier)
            CloseDialog()
            hoverKey=nil; ShowKeyTooltip(nil)
            if embedded and embedded.setHeight then embedded.setHeight(920) end
            local overlay=Panel(frame,0,0,1080,920,C.transparent)
            overlay.Depth:Set(function() return frame.Depth()+80 end)
            env.uiState.overlay=overlay
            overlay.HandleEvent=function() return true end
            local box=Group(overlay)
            env.uiState.dialog=box
            L(box):Width(760):Height(760):AtCenterIn(overlay)
            Theme.AnimateCentered(box,overlay,L)
            box.Depth:Set(function() return overlay.Depth()+1 end)
            local dialogBack=Panel(box,0,0,760,760,C.canvas); dialogBack.Depth:Set(function() return box.Depth()+1 end)
            dialogBack:DisableHitTest(); Theme.Outline(box,L,760,760,C.border)
            AssignmentTitle(env,box,chosenModifier,caption,ratio)
            local modalStatus=Text(box,'',24,724,12,C.muted)
            local function DialogStatus(message,isError) modalStatus:SetText(Short(message,48)); modalStatus:SetColor(isError and C.danger or C.muted) end
            local function Slot(y,title,empty)
                local row=Panel(box,24,y,712,28,C.surface)
                row:DisableHitTest()
                Text(row,title,12,5,Theme.Metrics.buttonText,C.text)
                local value=Text(row,'',116,5,Theme.Metrics.buttonText,C.muted)
                local slot={row=row}
                function slot:ShowValue(full,ref)
                    local shown=full or T(empty)
                    local width=432*ratio
                    if value:GetStringAdvance(shown)>width then
                        local low,high=0,string.len(shown)
                        while low<high do
                            local mid=math.ceil((low+high)/2)
                            if value:GetStringAdvance(Short(shown,mid))>width then high=mid-1 else low=mid end
                        end
                        shown=Short(shown,low)
                        if not self.overflow then
                            self.overflow=Panel(row,116,0,432,28,C.transparent)
                            Tooltip.AddAutoUpdatedControlTooltip(self.overflow,function() return T(title) end,
                                function() return self.full end)
                        end
                        self.full=full
                        self.overflow:Show()
                    elseif self.overflow then self.overflow:Hide() end
                    value:SetText(shown)
                    value:SetColor(full and C.text or C.muted)
                    if ref then self.clear:Show() else self.clear:Hide() end
                end
                return slot
            end
            local buildingSlot=Slot(48,'hotbuild.keyboard_editor.s005','hotbuild.keyboard_editor.s002')
            local actionsSlot=Slot(76,'hotbuild.keyboard_editor.s006','hotbuild.keyboard_editor.s003')
            local choices=service:GetChoices() or {}
            for _,values in ipairs({choices.presets or {},choices.composites or {}}) do
                table.sort(values,function(a,b) return (a.label or '')<(b.label or '') end)
            end
            local claret={title='hotbuild.keyboard.picker.claret',groups={
                {title='hotbuild.keyboard_editor.s023',items=OrganizeChoices(choices.actions or {})},
                {title='hotbuild.keyboard.picker.exclusive',items=OrganizeChoices(choices.actions or {},true)},
                {title='hotbuild.keyboard_editor.s024',items=choices.composites or {}},
                {title='hotbuild.keyboard_editor.s025',items=choices.presets or {}},
            }}
            local faf={title='hotbuild.keyboard.picker.faf',groups={
                {title='hotbuild.keyboard.native.regular',native='regular'},
                {title='hotbuild.keyboard.native.technical',native='technical'},
            }}
            local selectedGroup=claret.groups[1]
            local buildingRef,actionsRef,doubleButton,DrawChoices
            local nativeHint=Text(box,'hotbuild.keyboard.native.hint',152,692,13,C.muted)
            local function UpdateSlots()
                local building,actions,other=nil,nil,{}
                local external
                buildingRef,actionsRef=nil,nil
                for _,assignment in ipairs(assignments) do
                    if assignment.key==key and ComboIndex(assignment.modifiers)==ComboIndex(chosenModifier) then
                        local ref=assignment.ref or {}
                        if ref.kind=='preset' then
                            building=assignment.presetLabel or assignment.label
                            buildingRef=assignment.ref
                            if assignment.linkedLabel then
                                actions=assignment.linkedLabel
                                actionsRef=assignment.linkedRef
                            end
                        elseif ref.kind=='composite' or ref.kind=='action' then
                            actions=assignment.label
                            actionsRef=assignment.ref
                        else
                            external=ref
                            table.insert(other,tostring(assignment.label or ref.id))
                        end
                        if assignment.doubleLabel then
                            actions=actions or T('hotbuild.keyboard_editor.s003')
                            if actionsRef and actionsRef.kind=='action' and (actionsRef.id=='stop' or actionsRef.id=='soft_stop') then
                                actions=actions..' · '..ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s008')
                            else
                                actions=actions..ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s004')..assignment.doubleLabel
                            end
                        end
                    end
                end
                if not buildingRef and not actionsRef and table.getn(other)==1
                    and service.IsFafAction and service:IsFafAction(external.id) then
                    actionsRef={kind='native',id=external.id}
                    actions=other[1]; other={}
                end
                if table.getn(other)>0 then
                    actions=(actions and (actions..' · ') or '')..T('hotbuild.keyboard_editor.s007')..table.concat(other,', ')
                end
                buildingSlot:ShowValue(building,buildingRef)
                actionsSlot:ShowValue(actions,actionsRef)
                if actionsRef then
                    local available,reason=service:GetChoiceAvailability(actionsRef)
                    if not available then DialogStatus(reason,true) end
                end
                if doubleButton then
                    local options=not selectedGroup.native and actionsRef and actionsRef.kind=='action' and service:GetDoubleChoices(actionsRef.id) or {}
                    if table.getn(options)>0 then doubleButton:Show() else doubleButton:Hide() end
                end
            end
            local function OpenDouble(ref)
                local options=service:GetDoubleChoices(ref.id) or {}
                if table.getn(options)==0 then return false end
                local targetModifier=CloneModifiers(chosenModifier)
                local receipt,why=service:DoubleReceipt(key,targetModifier,ref.id)
                if not receipt then DialogStatus(why,true); return false end
                local shield=Panel(box,0,0,760,760,C.transparent); shield.Depth:Set(function() return box.Depth()+25 end)
                shield.HandleEvent=function() return true end
                local popup=Group(shield); env.uiState.confirmation=shield
                local height=160+table.getn(options)*40
                L(popup):Width(600):Height(height):AtCenterIn(shield)
                popup.Depth:Set(function() return shield.Depth()+1 end)
                local back=Panel(popup,0,0,600,height,C.surface); back:DisableHitTest()
                Theme.Outline(popup,L,600,height,C.border)
                Text(popup,ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s008'),24,20,20)
                local hint=(ref.id=='stop' or ref.id=='soft_stop') and 'hotbuild.keyboard_editor.stop_pair_hint'
                    or 'hotbuild.keyboard_editor.s009'
                Text(popup,ReUI.ClaretCore.Localization.Text(hint),24,54,14,C.muted)
                local current=service:GetDoubleForKey(key,targetModifier)
                local function Owns() return env.uiState.confirmation==shield and not IsDestroyed(shield) end
                local function Cancel()
                    if not Owns() then return end
                    Escape.PopEscapeHandler(); env.uiState.confirmation=nil; shield:Destroy()
                end
                for i,option in ipairs(options) do
                    local choice=option
                    local selected=current and current.first==ref.id and current.second==choice.id
                    Button(popup,(selected and '✓ ' or '')..choice.label,24,76+(i-1)*40,552,34,function()
                        if not Owns() then return end
                        local saved,message=service:SetDoubleForKey(key,targetModifier,ref.id,choice.id,receipt)
                        if saved==false then DialogStatus(message or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s010'),true); return end
                        Cancel(); LoadAssignments(); Refresh(); UpdateSlots(); DialogStatus(ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s011'))
                    end,selected,nil,nil,Owns)
                end
                Button(popup,ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s012'),24,height-48,160,32,function()
                    if not Owns() then return end
                    local saved,message=service:ClearDoubleForKey(key,targetModifier,receipt,ref.id)
                    if saved==false then DialogStatus(message or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s013'),true); return end
                    Cancel(); LoadAssignments(); Refresh(); UpdateSlots(); DialogStatus(ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s014'))
                end,false,nil,nil,Owns)
                Button(popup,ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s015'),464,height-48,112,32,Cancel,false)
                Escape.PushEscapeHandler(Cancel)
                return true
            end
            local function ClearSlot(which)
                local ref
                if which=='building' then ref=buildingRef else ref=actionsRef end
                if not ref then DialogStatus(ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s016'),false); return end
                local cleared,message=service:Clear(ref,key,CloneModifiers(chosenModifier))
                if cleared==false then DialogStatus(message or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s017'),true); return end
                LoadAssignments(); Refresh(); UpdateSlots()
                -- Native rows include the assigned keys in search and tooltip text.
                for _,group in ipairs(faf.groups) do group.stale=true end
                DrawChoices()
                DialogStatus(message or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s018'),false)
                Status(message or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s019'))
            end
            buildingSlot.clear=Button(buildingSlot.row,'hotbuild.keyboard_editor.s020',564,2,144,24,function() ClearSlot('building') end,false)
            actionsSlot.clear=Button(actionsSlot.row,'hotbuild.keyboard_editor.s021',564,2,144,24,function() ClearSlot('actions') end,false)
            doubleButton=Button(box,'hotbuild.keyboard_editor.s022',500,688,236,28,function()
                if actionsRef and actionsRef.kind=='action' then OpenDouble(actionsRef) end
            end,false)
            local top,visible,rowStep=1,12,36
            local currentChoices={}
            local rangeLabel=Text(box,'',24,694,12,C.muted)
            local search=Controls.Field(box,L,ratio,24,200,712,96,T('hotbuild.common.search'))
            local searchText=''
            local listHeight=visible*rowStep+8
            local list=Group(box); L(list):AtLeftTopIn(box,24,244):Width(712):Height(listHeight)
            list.Depth:Set(function() return box.Depth()+2 end)
            local scrollBg=Panel(list,0,0,712,listHeight,C.surface); scrollBg.Depth:Set(function() return list.Depth()+1 end)
            scrollBg:DisableHitTest()
            function list:GetScrollValues(axis) return 1,math.max(visible,table.getn(currentChoices)),top,top+visible-1 end
            function list:IsScrollable() return table.getn(currentChoices)>visible end
            function list:ScrollSetTop(axis,value) top=math.floor(value); DrawChoices(true) end
            function list:ScrollLines(axis,value) self:ScrollSetTop(axis,top+value) end
            function list:ScrollPages(axis,value) self:ScrollLines(axis,value*visible) end
            list.HandleEvent=function(self,e)
                if e.Type=='WheelRotation' then self:ScrollLines(nil,e.WheelRotation>0 and -1 or 1) end
                return true
            end
            list.scrollbar=Controls.Scrollbar(list,L,-20)
            local rows,shiftButtons={},{}
            for i=1,visible do
                local y=(i-1)*rowStep
                rows[i]=Button(list,'',8,y+6,676,34,function() end,false)
            end
            local function FilterChoices(items)
                local filtered,heading,subheading={},nil,nil
                for _,choice in ipairs(items) do
                    if choice.heading then
                        if choice.level==1 then heading=choice; subheading=nil
                        else subheading=choice end
                        if searchText=='' and (choice.level==1 or (heading and heading.expanded)) then
                            table.insert(filtered,choice)
                        end
                    else
                        if searchText=='' then
                            if (not heading or heading.expanded) and (not subheading or subheading.expanded) then
                                table.insert(filtered,choice)
                            end
                        else
                            local ref=choice.ref or choice
                            local values={choice.label or '',choice.searchLabel or '',ref.id or ''}
                            if type(choice.context)=='table' then
                                for _,context in ipairs(choice.context) do table.insert(values,context) end
                            elseif choice.context then table.insert(values,choice.context) end
                            if string.find(Fold(table.concat(values,' ')),searchText,1,true) then
                                table.insert(filtered,choice)
                            end
                        end
                    end
                end
                return filtered
            end
            local SaveChoice
            local function ConfirmChoiceConflict(message,onConfirm,details)
                local shield=Panel(box,0,0,760,760,C.transparent); shield.Depth:Set(function() return box.Depth()+25 end)
                shield.HandleEvent=function() return true end
                local layers=details and details.layers or {}
                local height=180+table.getn(layers)*24
                local confirm=Group(shield); env.uiState.confirmation=shield; L(confirm):Width(600):Height(height):AtCenterIn(shield)
                confirm.Depth:Set(function() return shield.Depth()+1 end)
                local back=Panel(confirm,0,0,600,height,C.surface); back:DisableHitTest()
                Theme.Outline(confirm,L,600,height,C.border)
                Text(confirm,ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s032'),24,20,20)
                Text(confirm,Short(message or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s033'),72),24,60,14,C.text)
                for i,layer in ipairs(layers) do
                    local full=layer
                    local row=Panel(confirm,24,84+i*24,552,22,C.surface)
                    Text(row,Short(full,76),0,0,14,C.text)
                    Tooltip.AddAutoUpdatedControlTooltip(row,function() return full end,function() return '' end)
                end
                local function Owns() return env.uiState.confirmation==shield and not IsDestroyed(shield) end
                local function Cancel()
                    if not Owns() then return end
                    Escape.PopEscapeHandler(); env.uiState.confirmation=nil; shield:Destroy()
                end
                Button(confirm,ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s037'),280,height-60,132,36,Cancel,false)
                Button(confirm,ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s039'),424,height-60,152,36,function()
                    if not Owns() then return end
                    Cancel(); onConfirm()
                end,true,nil,nil,Owns)
                Escape.PushEscapeHandler(Cancel)
            end
            SaveChoice=function(ref,confirmed,addShift,stage,shiftConfirmed)
                stage=stage or 1
                local targetModifier=CloneModifiers(chosenModifier)
                if addShift and stage==2 then targetModifier.shift=true end
                if addShift and stage==1 then
                    local valid,message,details=service:Validate(ref,key,targetModifier)
                    if not valid and not (details and details.kind=='conflict' and details.id==confirmed) then
                        if details and details.kind=='conflict' then
                            ConfirmChoiceConflict(message,function() SaveChoice(ref,details.id,true,1,shiftConfirmed) end,details)
                        else DialogStatus(message or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s026'),true) end
                        return
                    end
                    local shiftedModifier=CloneModifiers(targetModifier); shiftedModifier.shift=true
                    valid,message,details=service:Validate(ref,key,shiftedModifier)
                    if not valid and not (details and details.kind=='conflict' and details.id==shiftConfirmed) then
                        if details and details.kind=='conflict' then
                            ConfirmChoiceConflict(message,function() SaveChoice(ref,confirmed,true,1,details.id) end,details)
                        else DialogStatus(message or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s026'),true) end
                        return
                    end
                end
                local saved,saveMessage
                if addShift then
                    saved,saveMessage=service:SetWithShift(ref,key,targetModifier,confirmed,shiftConfirmed)
                else
                    saved,saveMessage=service:Set(ref,key,targetModifier,confirmed)
                end
                if saved==false then DialogStatus(saveMessage or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s026'),true); return end
                LoadAssignments(); Refresh(); UpdateSlots(); Status(saveMessage or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s027'))
                DrawChoices()
                if not addShift and ref.kind=='action' and OpenDouble(ref) then
                    return
                else
                    CloseDialog()
                end
            end
            local function DrawHeading(choice,i)
                local prefix=choice.expanded and '▾ ' or '▸ '
                local indent=choice.level==2 and 24 or 8
                local row=Button(list,prefix..choice.heading,indent,(i-1)*rowStep+6,684-indent,34,function()
                    choice.expanded=not choice.expanded
                    DrawChoices()
                end,false,nil,'heading')
                row:SetBaseStyle(C.surface,C.surface)
                row:SetTextColor(choice.expanded and C.accentText or C.text)
                row.Depth:Set(function() return list.Depth()+2 end)
                local handler=row.HandleEvent
                row.HandleEvent=function(self,e)
                    if e.Type=='WheelRotation' then return list.HandleEvent(list,e) end
                    return handler(self,e)
                end
                return row
            end
            local function LoadNative(group)
                local ok,items=pcall(service.GetFafChoices,service,group.native=='technical')
                if not ok or not items or not next(items) then
                    group.items=nil
                    DialogStatus(T('hotbuild.keyboard.native.unavailable'),true)
                    return
                end
                local expanded={}
                for _,item in ipairs(group.items or {}) do
                    if item.heading and item.expanded then expanded[item.heading]=true end
                end
                for _,item in ipairs(items) do
                    if item.heading then item.expanded=expanded[item.heading] end
                end
                group.items,group.stale=items,false
            end
            DrawChoices=function(scrolling)
                if not scrolling then
                    if selectedGroup.native and (not selectedGroup.items or selectedGroup.stale) then LoadNative(selectedGroup) end
                    currentChoices=FilterChoices(selectedGroup.items or {})
                end
                if embedded and embedded.lesson then embedded.lesson.results=currentChoices end
                local count=table.getn(currentChoices)
                top=math.max(1,math.min(top,count-visible+1))
                if list:IsScrollable() then list.scrollbar:Show() else list.scrollbar:Hide() end
                for i=1,visible do
                    local choice=currentChoices[top+i-1]; local row=rows[i]
                    if choice and choice.heading then
                        if shiftButtons[i] then shiftButtons[i]:Destroy(); shiftButtons[i]=nil end
                        row:Destroy()
                        rows[i]=DrawHeading(choice,i)
                    elseif choice then
                        if shiftButtons[i] then shiftButtons[i]:Destroy(); shiftButtons[i]=nil end
                        local selectedChoice=choice
                        local ref=choice.ref or choice
                        local available,reason=service:GetChoiceAvailability(ref)
                        local assigned=choice.assigned
                        if ref.kind~='native' then
                            for _,assignment in ipairs(assignments) do
                                local own=assignment.ref
                                local linked=assignment.linkedRef
                                if not assignment.foreign and ((own and own.kind==ref.kind and own.id==ref.id)
                                    or (linked and linked.kind==ref.kind and linked.id==ref.id)) then
                                    assigned=true; break
                                end
                            end
                        end
                        row:Show(); local label=choice.label or (choice.ref and choice.ref.id) or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s028')
                        if not available then label=label..' — '..reason end
                        if choice.legacy then label=ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s029')..label end
                        -- Labels are immutable controls; replace the row with a fresh one when its item changes.
                        row:Destroy()
                        rows[i]=Button(list,Short(label,66),8,(i-1)*rowStep+6,ref.kind=='native' and 676 or 588,34,function()
                            local ref=selectedChoice.ref or selectedChoice
                            local valid,message,details=service:Validate(ref,key,CloneModifiers(chosenModifier))
                            if valid==false then
                                if not details or (details.kind~='conflict' and details.kind~='link') then DialogStatus(message or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s030'),true); return end
                                if details.kind=='conflict' then
                                    ConfirmChoiceConflict(message,function() SaveChoice(ref,details.id,false,1) end,details)
                                    return
                                end
                                local Group,L,Theme,Text=env.Group,env.L,env.Theme,env.Text
                                local shield=Panel(box,0,0,760,760,C.transparent); shield.Depth:Set(function() return box.Depth()+25 end)
                                shield.HandleEvent=function() return true end
                                local confirm=Group(shield); env.uiState.confirmation=shield; L(confirm):Width(600):Height(210):AtCenterIn(shield)
                                confirm.Depth:Set(function() return shield.Depth()+1 end)
                                local back=Panel(confirm,0,0,600,210,C.surface); back:DisableHitTest()
                                Theme.Outline(confirm,L,600,210,C.border)
                                Text(confirm,details.kind=='link' and ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s031') or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s032'),24,20,20)
                                Text(confirm,Short(message or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s033'),72),24,60,14,C.text)
                                if details.kind=='link' then
                                    Text(confirm,details.previous and Short(ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s034')..details.previous,70) or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s035'),24,84,13,C.muted)
                                    Text(confirm,ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s036'),24,104,13,C.muted)
                                elseif ref.kind=='native' and details.previous then
                                    Text(confirm,Short(T('hotbuild.faf.before')..': '..details.previous,64),24,86,13,C.muted)
                                    Text(confirm,Short(T('hotbuild.faf.after')..': '..selectedChoice.label,64),24,108,13,C.text)
                                end
                                local function Cancel() Escape.PopEscapeHandler(); env.uiState.confirmation=nil; shield:Destroy() end
                                Button(confirm,ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s037'),280,162,132,36,Cancel,false)
                                Button(confirm,details.kind=='link' and ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s038') or ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s039'),424,162,152,36,function() Cancel(); SaveChoice(ref,details.id,false,1) end,true)
                                Escape.PushEscapeHandler(Cancel)
                                return
                            end
                            SaveChoice(ref,nil,false)
                        end,false)
                        if available and ref.kind~='native' then
                            local shiftButton=Button(list,ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s047'),604,(i-1)*rowStep+6,72,34,function()
                                if chosenModifier.shift then
                                    DialogStatus(ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s048'),false)
                                    return
                                end
                                SaveChoice(selectedChoice.ref or selectedChoice,nil,true)
                            end,false,C.accent)
                            shiftButtons[i]=shiftButton
                            shiftButton.Depth:Set(function() return list.Depth()+2 end)
                        end
                        if not available then rows[i]:SetTextColor(C.disabledText)
                        elseif assigned then rows[i]:SetTextColor(C.muted) end
                        rows[i].Depth:Set(function() return list.Depth()+2 end)
                        local rowHandler=rows[i].HandleEvent
                        rows[i].HandleEvent=function(self,e)
                            if e.Type=='WheelRotation' then return list.HandleEvent(list,e) end
                            if not available then return true end
                            return rowHandler(self,e)
                        end
                        Tooltip.AddAutoUpdatedControlTooltip(rows[i],function() return label end,function()
                            if not available then return reason end
                            local context=FormatContext(selectedChoice.context)
                            return context~='' and T('hotbuild.keyboard.contexts',context) or (selectedChoice.description or '')
                        end)
                    else
                        row:Hide()
                        if shiftButtons[i] then shiftButtons[i]:Hide() end
                    end
                end
                local range=count==0 and ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s040') or (top..'–'..math.min(count,top+visible-1)..ReUI.ClaretCore.Localization.Text('hotbuild.keyboard_editor.s041')..count)
                rangeLabel:SetText(range)
            end
            local previousSearchChanged=search.OnTextChanged
            local restoringSearch=false
            search.OnTextChanged=function(self,value,previous)
                if previousSearchChanged then previousSearchChanged(self,value,previous) end
                if restoringSearch then return end
                selectedGroup.query=value or (self.GetText and self:GetText()) or ''
                searchText=Fold(selectedGroup.query)
                self:ShowSearchHint(searchText=='')
                top=1; DrawChoices()
            end
            local tabs={claret,faf}
            local function PickGroup(tab,group)
                Tooltip.DestroyMouseoverDisplay()
                selectedGroup.top=top
                tab.current=group
                selectedGroup=group
                top=group.top or 1
                restoringSearch=true
                search:SetText(group.query or '')
                restoringSearch=false
                searchText=Fold(group.query or '')
                search:ShowSearchHint(searchText=='')
                for _,source in ipairs(tabs) do
                    local active=source==tab
                    source.button:SetBaseStyle(active and C.accent or C.raised,active and C.selectedBorder or C.border)
                    for _,category in ipairs(source.groups) do
                        local button=category.button
                        if active then
                            button:Show()
                            local selected=category==group
                            button:SetBaseStyle(selected and C.selected or C.surface,selected and C.selectedBorder or C.surface)
                            button:SetTextColor(selected and C.accentText or C.text)
                        else
                            button:Hide()
                        end
                    end
                end
                if group.native then nativeHint:Show() else nativeHint:Hide() end
                DialogStatus('')
                UpdateSlots()
                DrawChoices()
            end
            for i,source in ipairs(tabs) do
                local tab=source
                tab.button=Button(box,tab.title,24+(i-1)*360,112,352,Theme.Metrics.rowHeight,function()
                    PickGroup(tab,tab.current or tab.groups[1])
                end,false,nil,'tab')
                local step=720/table.getn(tab.groups)
                for j,category in ipairs(tab.groups) do
                    local group=category
                    group.button=Button(box,group.title,24+(j-1)*step,160,step-8,32,function() PickGroup(tab,group) end,false)
                end
            end
            Button(box,'hotbuild.keyboard_editor.s042',638,12,98,32,function() CloseDialog() end,false)
            env.uiState.dialogEscape=function() CloseDialog(); return true end
            Escape.PushEscapeHandler(env.uiState.dialogEscape)
            local sample=embedded and embedded.lesson
            if sample and sample.search then sample.field=search end
            if sample and sample.native then PickGroup(faf,faf.groups[1])
            else PickGroup(claret,sample and claret.groups[sample.group] or selectedGroup) end
            if sample and sample.query then
                search:SetText(sample.query)
                searchText=Fold(sample.query)
                search:ShowSearchHint(false)
                DrawChoices()
            end
            if sample and sample.double and actionsRef then OpenDouble(actionsRef) end
            return true
        end
        local function DrawModifiers()
            for _,b in ipairs(modifierButtons) do
                local selected=modifier[b.modifierField]
                b:SetBaseStyle(selected and C.selected or C.raised,selected and C.selectedBorder or C.border)
            end
        end
        local keyboard=Group(frame); keyboard:DisableHitTest(); L(keyboard):AtLeftTopIn(frame,24,148):Width(1032):Height(640)
        local numpad,BuildNumpad
        local numpadOpen=service.keyboardNumpadOpen==true
        local legend=Text(frame,T('hotbuild.keyboard_editor.s043'),24,510,13,C.muted)
        local colorLegend,UpdateLegend=BuildColorLegend(choiceEnv,ratio)
        if not colorsEnabled then colorLegend:Hide() end
        UpdateHeight=function()
            local desired=numpadOpen and 850 or 570
            uiState.keyboardHeight=desired
            L(legend):AtLeftTopIn(frame,24,numpadOpen and 800 or 510)
            L(status):AtLeftTopIn(frame,24,numpadOpen and 824 or 540)
            if embedded and embedded.setHeight then embedded.setHeight(desired) end
        end
        local toggleNumpad
        toggleNumpad=Button(frame,T('hotbuild.keyboard.numpad_closed'),24,92,160,36,function()
            numpadOpen=not numpadOpen
            service.keyboardNumpadOpen=numpadOpen
            if numpadOpen then
                BuildNumpad()
            else
                hoverKey=nil; ShowKeyTooltip(nil)
                numpad:Destroy(); numpad=nil
                for _,row in ipairs(keyRows) do
                    if row[2]>=370 then for _,spec in ipairs(row[3]) do keyButtons[spec[2]]=nil end end
                end
            end
            Refresh()
            toggleNumpad:SetLabel(numpadOpen and T('hotbuild.keyboard.numpad_open') or T('hotbuild.keyboard.numpad_closed'))
            UpdateHeight()
        end,false)
        local colorRow=Panel(frame,200,92,224,36,C.raised)
        local colorLabel=Text(colorRow,T('hotbuild.keyboard.colors.setting'),12,9,14,C.text)
        colorLabel:DisableHitTest()
        local paintColorSwitch=Theme.SettingsSwitch(colorRow,L,224,36,ratio,true)
        paintColorSwitch(colorsEnabled)
        colorRow.HandleEvent=function(self,event)
            if lesson then return true end
            if event.Type=='ButtonPress' and event.Modifiers and event.Modifiers.Left then
                if not paletteAvailable then Status(T('hotbuild.keyboard.colors.core_required'),true); colorError=true; return true end
                local previous=colorsEnabled
                local readOk,savedValue=pcall(Prefs.GetFromCurrentProfile,colorPreference)
                if not readOk then Status(T('hotbuild.keyboard.colors.save_error'),true); colorError=true; return true end
                local ok=pcall(function()
                    Prefs.SetToCurrentProfile(colorPreference,not previous)
                    SavePreferences()
                end)
                if not ok then
                    local restored=pcall(Prefs.SetToCurrentProfile,colorPreference,savedValue)
                    Status(T(restored and 'hotbuild.keyboard.colors.save_error' or 'hotbuild.keyboard.colors.restore_error'),true)
                    colorError=true
                    return true
                end
                colorsEnabled=not previous
                paintColorSwitch(colorsEnabled)
                if colorsEnabled then colorLegend:Show() else colorLegend:Hide() end
                if colorError then Status('',false) end
                Refresh()
            end
            return true
        end
        local function DrawKey(owner,key,x,y,w,display,height)
            local h=height or 50; local cell=Panel(owner,x,y,w,h,C.raised); local outline=Theme.Outline(cell,L,w,h,C.border)
            local caption=display or key
            if type(caption)=='string' and string.sub(caption,1,9)=='hotbuild.' then caption=T(caption) end
            local label=Text(cell,caption,0,9,string.len(caption)>6 and 11 or 14,C.text); L(label):AtCenterIn(cell)
            cell.HandleEvent=function(self,e)
                local state=keyButtons[key]
                if e.Type=='MouseEnter' then hoverKey=key; ShowKeyTooltip(key); self:SetSolidColor(HoverFill(state.fill)); label:SetColor(C.text); outline(state.hasForeign and C.danger or C.selectedBorder)
                elseif e.Type=='MouseExit' then
                    if hoverKey==key then hoverKey=nil; ShowKeyTooltip(nil) end
                    self:SetSolidColor(state.fill); label:SetColor(state.textColor); outline(state.hasForeign and C.danger or state.outlineColor)
                elseif e.Type=='ButtonPress' then
                    if e.Modifiers and e.Modifiers.Right then
                        LOG('[Claret][keyboard-clear] key='..tostring(key)..' combo='..tostring(ComboIndex(modifier))..' event=right')
                        local assigned=false
                        for _,assignment in ipairs(assignments) do
                            if assignment.key==key
                                and ComboIndex(assignment.modifiers)==ComboIndex(modifier) then assigned=true; break end
                        end
                        if not assigned then
                            LOG('[Claret][keyboard-clear] key='..tostring(key)..' result=no_assignment')
                            Status(T('hotbuild.keyboard_editor.s044'),false); return true
                        end
                        local cleared,message=service:ClearChord(key,CloneModifiers(modifier))
                        if not cleared then
                            LOG('[Claret][keyboard-clear] key='..tostring(key)..' result=failed reason='..tostring(message))
                            Status(message or T('hotbuild.keyboard_editor.s045'),true); return true
                        end
                        LOG('[Claret][keyboard-clear] key='..tostring(key)..' result=cleared')
                        LoadAssignments(); Refresh(); Status(T('hotbuild.keyboard_editor.s046'),false)
                    else OpenChoices(key,caption) end
                    return true
                end
                return true
            end
            keyButtons[key]={cell=cell,label=label,outline=outline,x=x,y=y,height=h,display=caption,fill=C.raised,textColor=C.text,outlineColor=C.border,hasForeign=false}
        end
        if perf then perf:Add('frame_shell',shellStart); perf:Emit('frame_shell') end
        local keysStart=perf and perf:Now()
        local function DrawRows(wantNumpad,owner)
            for _,row in ipairs(keyRows) do
                if (row[2]>=370)==wantNumpad then
                    local x=row[1]
                    for _,spec in ipairs(row[3]) do
                        local display,key,units,offset,field=spec[1],spec[2],spec[3] or 1,spec[4] or 0,spec[5]
                        x=x+offset*56
                        local width=units*56-4
                        if key then
                            DrawKey(owner,key,x,row[2],width,display,spec[6])
                        else
                            local button=Button(owner,display,x,row[2],width,50,function()
                                manual[field]=not manual[field]; modifier[field]=manual[field] or held[field]
                                DrawModifiers(); Refresh()
                            end,false)
                            button.modifierField=field
                            table.insert(modifierButtons,button)
                        end
                        x=x+units*56
                    end
                end
            end
        end
        BuildNumpad=function()
            numpad=Group(keyboard); numpad:DisableHitTest(); L(numpad):AtLeftTopIn(keyboard,0,0):Width(1032):Height(640)
            DrawRows(true,numpad)
        end
        if numpadOpen then
            BuildNumpad()
            toggleNumpad:SetLabel(T('hotbuild.keyboard.numpad_open'))
        end
        DrawRows(false,keyboard)
        if perf then perf:Add('key_controls',keysStart); perf:Emit('key_controls') end
        UpdateHeight()
        Refresh=function()
            for _,button in pairs(keyButtons) do
                button.fill=C.raised; button.textColor=C.text; button.outlineColor=C.border; button.hasForeign=false
                button.kinds=colorsEnabled and {} or nil
            end
            for _,a in ipairs(assignments) do
                local button=keyButtons[a.key]
                if button and ComboIndex(a.modifiers)==ComboIndex(modifier) then
                    button.fill=C.accent; button.outlineColor=C.selectedBorder
                    if a.foreign then button.hasForeign=true end
                    if colorsEnabled then
                        local kind=AssignmentKind(a.ref)
                        if kind then button.kinds[kind]=true end
                        local linked=AssignmentKind(a.linkedRef)
                        if linked then button.kinds[linked]=true end
                    end
                end
            end
            local used=colorsEnabled and {} or nil
            for key,button in pairs(keyButtons) do
                if colorsEnabled then
                    local count,kind=0,nil
                    for name in pairs(button.kinds) do count=count+1; kind=name end
                    if count>1 then kind='mixed'
                    elseif not kind and button.hasForeign then kind='foreign' end
                    if kind then
                        used[kind]=true
                        button.fill=kind=='foreign' and C.accent or rawget(C,kindTokens[kind])
                    else button.fill=C.raised end
                end
                if button.hasForeign then button.outlineColor=C.danger end
                button.cell:SetSolidColor(hoverKey==key and not uiState.dialog and HoverFill(button.fill) or button.fill)
                button.label:SetColor(button.textColor); button.outline(button.outlineColor)
            end
            if colorsEnabled then UpdateLegend(used) end
            if hoverKey then ShowKeyTooltip(hoverKey) end
        end
        -- Poll while the editor is visible without taking keyboard focus.
        local watcher=Group(frame)
        watcher:DisableHitTest()
        local function UpdateHeld(ctrl,shift,alt)
            if held.ctrl==ctrl and held.shift==shift and held.alt==alt then return end
            held.ctrl,held.shift,held.alt=ctrl,shift,alt
            modifier.ctrl=manual.ctrl or ctrl; modifier.shift=manual.shift or shift; modifier.alt=manual.alt or alt
            DrawModifiers(); Refresh()
        end
        watcher.OnFrame=function()
            if lesson then return end
            UpdateHeld(IsKeyDown(17),IsKeyDown(16),IsKeyDown(18))
        end
        local oldHide=frame.OnHide
        frame.OnHide=function(self,hidden)
            if not lesson then
                watcher:SetNeedsFrameUpdate(not hidden)
                if hidden then UpdateHeld(false,false,false) else watcher:OnFrame() end
            end
            if oldHide then return oldHide(self,hidden) end
        end
        if not lesson then watcher:SetNeedsFrameUpdate(true); watcher:OnFrame() end
        LoadAssignments()
        local paintStart=perf and perf:Now()
        Refresh(); DrawModifiers()
        if lesson then
            if lesson.key then OpenChoices(lesson.key,lesson.key)
            elseif lesson.layout then OpenTransfer(choiceEnv,Button,Tooltip) end
        end
        local pairProblems
        if service.keyboardBindings and service.keyboardBindings.GetPairWarnings then
            pairProblems=service.keyboardBindings:GetPairWarnings()
        end
        if pairProblems and table.getn(pairProblems)>0 then
            Status(T('hotbuild.problems.summary',table.getn(pairProblems),pairProblems[1].reason),true)
        end
        if perf then perf:Add('initial_paint',paintStart); perf:Emit('initial_paint'); perf=nil end
    end)
    if not ok then frame:Destroy(); error(err) end
    frame.RequestClose=function()
        if CloseDialog then CloseDialog() elseif not embedded then frame:Destroy() end
    end
    frame.CanLeave=function(intent,allowTransition)
        if CloseDialog then CloseDialog() end
        return true
    end
    return frame
end
