local function T(key, first, second, third)
    local core=ReUI and ReUI.ClaretCore
    local localization=core and core.Localization
    if localization and type(localization.Text)=='function' then return localization.Text(key, first, second, third) end
    return key
end
local function SearchText(key)
    local core=ReUI and ReUI.ClaretCore
    local localization=core and core.Localization
    if localization and type(localization.SearchText)=='function' then return localization.SearchText(key) end
    return T(key)
end
local function ActionLabel(action)
    if not action then return '' end
    if action.labelKey then return T(action.labelKey) end
    if action.label then return action.label end
    return action.id or ''
end

-- Editor for saved composite context actions. Profile writes go through service.
local function Short(value, limit)
    value = tostring(value or '')
    local p, count = 1, 0
    while p <= string.len(value) and count < limit do
        local b = string.byte(value, p)
        p = p + (b < 128 and 1 or (b < 224 and 2 or (b < 240 and 3 or 4)))
        count = count + 1
    end
    return p <= string.len(value) and string.sub(value, 1, p - 1) .. '…' or value
end

local function Fold(value)
    local core=ReUI and ReUI.ClaretCore
    local localization=core and core.Localization
    if localization and type(localization.Fold)=='function' then return localization.Fold(value) end
    return string.lower(tostring(value or ''))
end

function Create(parent, service, embedded, memory)
    local ContinuationTargets=service.contextActions.ContinuationTargets
    local Theme = import('/mods/ClaretCore/modules/Theme.lua')
    local C = Theme.Colors
    local Group = import('/lua/maui/group.lua').Group
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local UI = import('/lua/ui/uiutil.lua')
    local Helpers = import('/lua/maui/layouthelpers.lua')
    local Tooltip = import('/lua/ui/game/tooltip.lua')
    local Escape = import('/lua/ui/dialogs/eschandler.lua')
    local pixel = Helpers.GetPixelScaleFactor()
    local scale = embedded and embedded.scale or math.max(0.25, math.min(pixel,
        (parent.Width() - 24) / 1080, (parent.Height() - 24) / 920))
    local ratio = scale / pixel
    local L = ReUI.UI.FloorLayouter(scale)
    local frame = Group(parent)
    local Cleanup
    local oldDestroy = frame.OnDestroy
    frame.OnDestroy = function(self)
        if Cleanup then Cleanup() end
        Tooltip.DestroyMouseoverDisplay()
        oldDestroy(self)
    end

    local ok, err = pcall(function()
        local Controls = import('/mods/ClaretHotbuild/modules/EditorControls.lua')
        L(frame):Width(1080):Height(920):AtCenterIn(parent)
        if embedded then
            L(frame):AtLeftTopIn(parent, 0, 0)
            frame.Depth:Set(function() return parent.Depth()+1 end)
        else frame.Depth:Set(1000) end
        if not embedded then Theme.AnimateCentered(frame,parent,L) end
        local function Panel(owner, x, y, w, h, color)
            local p = Bitmap(owner); p:SetSolidColor(color or C.surface)
            p.Depth:Set(function() return owner.Depth()+1 end)
            local panelLayout=L(p)
            if x~=nil and y~=nil then panelLayout:AtLeftTopIn(owner,x,y) end
            panelLayout:Width(w):Height(h)
            return p
        end
        local function Text(owner, value, x, y, size, color, font)
            if type(value)=='string' and string.sub(value,1,9)=='hotbuild.' then value=T(value) end
            local t = UI.CreateText(owner, value or '', (size or 14) * ratio, font or Theme.Fonts.body)
            t.Depth:Set(function() return owner.Depth()+2 end)
            t:SetColor(color or C.text); t:DisableHitTest(); L(t):AtLeftTopIn(owner, x, y)
            return t
        end
        local function Fit(text, value, width)
            value=tostring(value or '')
            if not text.GetStringAdvance then text:SetText(Short(value,math.floor(width/7))); return end
            local pixelWidth=math.floor(width*scale)
            if text:GetStringAdvance(value)<=pixelWidth then text:SetText(value); return end
            local shown=value
            while text:GetStringAdvance(shown..'…')>pixelWidth and string.len(shown)>0 do
                local finish=string.len(shown)
                while finish>1 and string.byte(shown,finish)>=128 and string.byte(shown,finish)<192 do finish=finish-1 end
                shown=string.sub(shown,1,finish-1)
            end
            text:SetText(shown..'…')
        end
        local function Button(owner, label, x, y, w, callback, primary, pressOwner)
            local normal = primary and C.accent or C.raised
            local selected = false
            local hovered = false
            local enabled = true
            local h = Theme.Metrics.buttonHeight
            local b = Panel(owner, x, y, w, h, normal)
            local outline = Theme.Outline(b, L, w, h)
            local title = Text(b, label, 4, 0, Theme.Metrics.buttonText); L(title):AtCenterIn(b)
            local function Paint()
                title:SetColor(enabled and C.text or C.disabledText)
                if not enabled then
                    b:SetSolidColor(C.surface)
                    outline(C.border)
                elseif hovered and not selected then
                    b:SetSolidColor(b.pressed and (primary and C.accentPressed or C.pressed) or (primary and C.accentHover or C.hover))
                    outline(C.selectedBorder)
                else
                    b:SetSolidColor(selected and C.selected or normal)
                    outline(selected and C.selectedBorder or C.border)
                end
            end
            b.HandleEvent = function(self, e)
                if e.Type == 'MouseEnter' then hovered = true; Paint()
                elseif e.Type == 'MouseExit' then hovered = false; self.pressed = false; Paint()
                elseif e.Type == 'ButtonRelease' then self.pressed = false; Paint()
                elseif e.Type == 'ButtonPress' and not (e.Modifiers and e.Modifiers.Right) then
                    if pressOwner and (not pressOwner() or not e.Modifiers or not e.Modifiers.Left or e.Modifiers.Middle) then return true end
                    if enabled and not selected then self.pressed = true; Paint(); callback() end
                    return true
                end
                return true
            end
            function b:SetLabel(value)
                label=value
                Fit(title,(selected and '● ' or '')..label,w-16)
            end
            function b:SetSelected(value)
                selected=value
                self:SetLabel(label)
                Paint()
            end
            function b:SetEnabled(value)
                enabled=value
                if not enabled then self.pressed=false end
                Paint()
            end
            return b
        end
        local bg = Panel(frame, 0, 0, 1080, 920, C.canvas)
        bg.Depth:Set(frame.Depth); bg.HandleEvent = function() return true end
        Panel(frame, 24, 20, 4, 24, C.accent):DisableHitTest()
        Text(frame, 'hotbuild.page.contexts.title', 40, 16, Theme.Metrics.title, C.text, Theme.Fonts.heading)
        Text(frame, 'hotbuild.context_editor.s002', 24, 50, Theme.Metrics.secondaryText, C.muted)
        Panel(frame, 24, 232, 1032, 1, C.border):DisableHitTest()
        Panel(frame, 24, 872, 1032, 1, C.border):DisableHitTest()

        memory = type(memory)=='table' and memory or {}
        local draft, dirty, loading = nil, false, false
        local saveButton
        local selectedContext, leaveDialog, leaveOverlay, leaveContinuation, leaveEscape
        local conflictDialog, conflictOverlay, conflictEscape
        local catalogTop, savedTop = 1, 1
        local RefreshRows, RefreshCatalog, RefreshSaved, ClearSearch
        local name
        local Load, SaveDraft
        local draftStatus
        local statusArea = Panel(frame, 24, 880, 1032, 36, C.canvas)
        local status = Text(statusArea, '', 0, 10, 14, C.muted)
        local statusMessage = ''
        Tooltip.AddAutoUpdatedControlTooltip(statusArea,function()
            return status:GetText()~=statusMessage and statusMessage or ''
        end,function() return '' end)
        local function Status(message, isError)
            statusMessage=message or ''
            Fit(status,statusMessage,1032); status:SetColor(isError and C.danger or C.muted)
        end
        local function Change()
            if not loading then
                dirty = true
                Status('')
                if draftStatus then draftStatus:SetText(T('hotbuild.context_editor.s004')); draftStatus:SetColor(C.warning) end
                if saveButton then saveButton:SetEnabled(true) end
            end
        end
        local function CloseLeaveDialog()
            if leaveEscape then Escape.PopEscapeHandler(); leaveEscape=nil end
            if leaveDialog then leaveDialog:Destroy(); leaveDialog=nil end
            if leaveOverlay then leaveOverlay:Destroy(); leaveOverlay=nil end
        end
        local function CloseConflictDialog()
            if conflictEscape then Escape.PopEscapeHandler(); conflictEscape=nil end
            if conflictDialog then conflictDialog:Destroy(); conflictDialog=nil end
            if conflictOverlay then conflictOverlay:Destroy(); conflictOverlay=nil end
        end
        local function WrapMessage(message, limit)
            local lines, current = {}, ''
            local source, position = tostring(message or ''), 1
            while position <= string.len(source) do
                local first, last = string.find(source, '%S+', position)
                if not first then break end
                local word = string.sub(source, first, last)
                position = last + 1
                local candidate = current == '' and word or (current .. ' ' .. word)
                if current ~= '' and Short(candidate, limit) ~= candidate then
                    table.insert(lines, current); current = word
                else current = candidate end
            end
            if current ~= '' then table.insert(lines, current) end
            return lines
        end
        local function ShowConflictDialog(message)
            CloseConflictDialog()
            Status('', false)
            conflictOverlay=Panel(frame,0,0,1080,920,C.transparent); conflictOverlay.Depth:Set(function() return frame.Depth()+80 end)
            conflictOverlay.HandleEvent=function() return true end
            local dialogWidth=680
            local lines=WrapMessage(message,76)
            local bodyHeight=math.max(22,table.getn(lines)*22)
            local dialogHeight=96+bodyHeight
            conflictDialog=Group(frame); L(conflictDialog):AtCenterIn(frame):Width(dialogWidth):Height(dialogHeight); conflictDialog.Depth:Set(function() return frame.Depth()+90 end)
            Theme.AnimateCentered(conflictDialog,frame,L)
            Escape.PushEscapeHandler(function() CloseConflictDialog() end); conflictEscape=true
            local back=Panel(conflictDialog,0,0,dialogWidth,dialogHeight,C.surface); back.Depth:Set(conflictDialog.Depth)
            Theme.Outline(back,L,dialogWidth,dialogHeight,C.selectedBorder)
            Text(conflictDialog,T('hotbuild.context_editor.s005'),24,20,20)
            for index,line in ipairs(lines) do Text(conflictDialog,line,24,58+(index-1)*22,14,C.text) end
            Button(conflictDialog,T('hotbuild.context_editor.s006'),dialogWidth-172,dialogHeight-44,148,function() CloseConflictDialog() end,true)
        end
        local function FinishLeave(accepted)
            local continuation=leaveContinuation; leaveContinuation=nil
            if continuation then
                local ok,err=pcall(continuation,accepted)
                if not ok then Status(T('hotbuild.context_editor.s007')..tostring(err),true) end
            end
        end
        local function ShowLeaveDialog(intent,continuation)
            CloseLeaveDialog(); leaveContinuation=continuation
            leaveOverlay=Panel(frame,0,0,1080,920,C.transparent); leaveOverlay.Depth:Set(function() return frame.Depth()+80 end)
            leaveOverlay.HandleEvent=function() return true end
            local dialogWidth,dialogHeight=560,224
            leaveDialog=Group(frame); L(leaveDialog):AtCenterIn(frame):Width(dialogWidth):Height(dialogHeight); leaveDialog.Depth:Set(function() return frame.Depth()+90 end)
            Theme.AnimateCentered(leaveDialog,frame,L)
            Escape.PushEscapeHandler(function()
                CloseLeaveDialog()
                if leaveContinuation then FinishLeave(false) end
            end); leaveEscape=true
            local back=Panel(leaveDialog,0,0,dialogWidth,dialogHeight,C.surface); back.Depth:Set(leaveDialog.Depth)
            Theme.Outline(back,L,dialogWidth,dialogHeight,C.selectedBorder)
            Text(leaveDialog,T('hotbuild.context_editor.s008'),24,20,20)
            Text(leaveDialog,T('hotbuild.context_editor.s009'),24,64,14,C.muted)
            Button(leaveDialog,T('hotbuild.context_editor.s010'),24,156,160,function()
                local saved=SaveDraft and SaveDraft()
                if saved then
                    CloseLeaveDialog()
                    if leaveContinuation then FinishLeave(true)
                    elseif intent=='close' and not embedded then frame:Destroy() end
                end
            end,true)
            Button(leaveDialog,T('hotbuild.context_editor.s011'),200,156,160,function()
                local current=draft and service.contextModel:Get(draft.id)
                Load(current or service.contextModel:List()[1])
                RefreshSaved(); RefreshRows(); RefreshCatalog()
                CloseLeaveDialog()
                if leaveContinuation then FinishLeave(true)
                elseif intent=='close' and not embedded then frame:Destroy() end
            end)
            Button(leaveDialog,T('hotbuild.context_editor.s012'),376,156,160,function()
                CloseLeaveDialog()
                if leaveContinuation then FinishLeave(false) end
            end)
        end
        local function MayLeave(intent,continuation)
            if dirty then
                if not leaveDialog then ShowLeaveDialog(intent,continuation)
                elseif continuation then leaveContinuation=continuation end
                return false
            end
            return true
        end
        local contexts = service.contextActions.Contexts()
        local actions = service.contextActions.List()
        local keyHint=Text(frame,'',344,144,13,C.muted)
        local assignedKeys=''
        draftStatus=Text(frame,'',888,144,14,C.muted)
        local function CreateSelectionOptions()
            local height=Theme.Metrics.buttonHeight
            local hint=Text(frame,'',24,210,Theme.Metrics.label,C.muted)
            local Refresh
            local function CreateOption(x,width,field,labelKey,hintKey,requiresOverride)
                local row=Panel(frame,x,168,width,height,C.raised)
                local outline=Theme.Outline(row,L,width,height)
                local label=Text(row,'',12,9,Theme.Metrics.secondaryText)
                Fit(label,T(labelKey),width-120)
                local paint=Theme.SettingsSwitch(row,L,width,height,ratio,true)
                local hovered=false
                local function Available(binding)
                    return binding and (not requiresOverride or binding.selectionOverride)
                end
                row.HandleEvent=function(self,event)
                    if event.Type=='MouseEnter' or event.Type=='MouseExit' then
                        hovered=event.Type=='MouseEnter'
                        Refresh(draft)
                    elseif event.Type=='ButtonPress' and event.Modifiers and event.Modifiers.Left and Available(draft) then
                        draft[field]=not draft[field] or nil
                        Refresh(draft)
                        Change()
                        return true
                    end
                    return false
                end
                Tooltip.AddAutoUpdatedControlTooltip(row,function() return T(labelKey) end,function() return T(hintKey) end)
                return function(binding)
                    if not binding then hovered=false; row:Hide(); return end
                    local enabled=Available(binding)
                    row:Show()
                    row:SetSolidColor(enabled and (hovered and C.hover or C.raised) or C.surface)
                    outline(enabled and hovered and C.selectedBorder or C.border)
                    label:SetColor(enabled and C.text or C.disabledText)
                    paint(enabled and binding[field] or false,not enabled)
                end
            end
            local reset=CreateOption(24,300,'selectionOverride','hotbuild.context_editor.selection_override',
                'hotbuild.context_editor.selection_override_hint')
            local keep=CreateOption(344,396,'keepBuilders','hotbuild.context_editor.keep_builders',
                'hotbuild.context_editor.keep_builders_hint',true)
            Refresh=function(binding)
                reset(binding)
                keep(binding)
                local key=binding and (binding.selectionOverride and 'hotbuild.context_editor.selection_override_hint'
                    or 'hotbuild.context_editor.keep_builders_disabled')
                Fit(hint,key and T(key) or '',1032)
            end
            return Refresh
        end
        local RefreshSelectionOptions=CreateSelectionOptions()
        local function NewBinding()
            local id, reason=service:NextBindingId('composite')
            if not id then return nil, reason end
            return {id=id,name=T('hotbuild.context_editor.s140'),rows={}}
        end
        local function RefreshNameWarning(value)
            local invalid=string.find(value,'[^ -~]')~=nil
            name:SetInvalid(invalid)
            Fit(keyHint,invalid and T('hotbuild.editor.status.invalid_name') or assignedKeys,520)
            keyHint:SetColor(invalid and C.danger or C.muted)
        end
        Load=function(binding, preservedContext)
            loading = true
            draft = binding
            RefreshSelectionOptions(binding)
            memory.bindingId = binding and binding.id or nil
            dirty = false
            selectedContext = preservedContext
            if not preservedContext then
                catalogTop=1
                if ClearSearch then ClearSearch() end
            end
            if draft then
                if draft.absolute then selectedContext='empty'
                elseif not selectedContext then
                    for _, row in ipairs(draft.rows) do selectedContext=row.context; break end
                end
            end
            local value=draft and draft.name or ''
            name:SetText(value)
            memory.contextId=selectedContext
            local keyboard=service.keyboardBindings
            local keys=draft and keyboard and keyboard.KeysFor and keyboard:KeysFor({kind='composite',id=draft.id}) or {}
            assignedKeys=table.getn(keys)>0 and (T('hotbuild.context_editor.s013')..table.concat(keys,', '))
                or T('hotbuild.context_editor.keys_empty')
            RefreshNameWarning(value)
            draftStatus:SetText('')
            Status('')
            loading = false
            if saveButton then saveButton:SetEnabled(false) end
        end
        name = Controls.Field(frame,L,ratio,344,96,354,128)
        local previousNameChanged=name.OnTextChanged
        name.OnTextChanged = function(self, value, previous)
            if previousNameChanged then previousNameChanged(self,value,previous) end
            RefreshNameWarning(value)
            if draft and not loading then draft.name = value; Change() end
        end
        Text(frame, T('hotbuild.context_editor.s014'), 24, 76, 13, C.muted)
        Text(frame, T('hotbuild.context_editor.s015'), 344, 76, Theme.Metrics.secondaryText, C.text, Theme.Fonts.heading)
        local savedPicker = Panel(frame, 24, 96, 300, 38, C.raised)
        local savedPickerOutline = Theme.Outline(savedPicker, L, 300, 38)
        local savedPickerLabel = Text(savedPicker, '', 12, 10, 15)
        Text(savedPicker,'▾',272,10,15,C.muted)
        local savedList, savedOverlay, savedEscape
        local OpenSavedList
        local function CloseSavedList()
            if savedEscape then Escape.PopEscapeHandler(); savedEscape=nil end
            if savedList then savedList:Destroy(); savedList=nil end
            if savedOverlay then savedOverlay:Destroy(); savedOverlay=nil end
        end
        Cleanup=function()
            CloseConflictDialog()
            CloseLeaveDialog()
            CloseSavedList()
        end
        local function ConfirmDelete(record)
            local receipt,why=service:PrepareDelete('composite',record.id)
            if not receipt then Status(why,true); return end
            CloseSavedList()
            local dialog
            local function Owns() return dialog and conflictDialog==dialog and not IsDestroyed(dialog) end
            local function ReturnToList()
                if not Owns() then return end
                CloseConflictDialog()
                OpenSavedList()
            end
            conflictOverlay=Panel(frame,0,0,1080,920,C.transparent)
            conflictOverlay.Depth:Set(function() return frame.Depth()+80 end)
            conflictOverlay.HandleEvent=function() return true end
            conflictDialog=Group(frame); dialog=conflictDialog
            L(conflictDialog):AtCenterIn(frame):Width(560):Height(208)
            conflictDialog.Depth:Set(function() return frame.Depth()+90 end)
            Theme.AnimateCentered(conflictDialog,frame,L)
            Escape.PushEscapeHandler(ReturnToList); conflictEscape=true
            local back=Panel(conflictDialog,0,0,560,208,C.surface)
            back.Depth:Set(conflictDialog.Depth)
            Theme.Outline(back,L,560,208,C.warningBorder)
            Text(conflictDialog,'hotbuild.context_editor.s016',24,20,20,C.text,Theme.Fonts.heading)
            local title=Text(conflictDialog,'',24,56,16)
            Fit(title,receipt.record.name,512)
            local keys=receipt.assignments.keys
            Tooltip.AddAutoUpdatedControlTooltip(back,function() return receipt.record.name end,function() return table.concat(keys,', ') end)
            local hasKeys=table.getn(keys)>0
            local detail=Text(conflictDialog,hasKeys and 'hotbuild.context_editor.delete_keys'
                or 'hotbuild.context_editor.s019',24,88,14,C.muted)
            if hasKeys then Fit(detail,T('hotbuild.context_editor.delete_keys',table.concat(keys,', ')),512) end
            Button(conflictDialog,T('hotbuild.context_editor.s020'),240,148,136,ReturnToList)
            Button(conflictDialog,T('hotbuild.context_editor.s021'),392,148,144,function()
                if not Owns() then return end
                local success,message=service:CommitContext(nil,record.id,receipt)
                if success then
                    if draft and draft.id==record.id then Load(service.contextModel:List()[1] or NewBinding()) end
                    RefreshSaved(); RefreshRows(); RefreshCatalog()
                end
                ReturnToList()
                Status(success and T('hotbuild.context_editor.s022') or message,not success)
            end,true,Owns)
        end
        OpenSavedList=function()
            CloseSavedList()
            local list=service.contextModel:List()
            savedOverlay=Panel(frame,0,0,1080,920,C.transparent); savedOverlay.Depth:Set(function() return frame.Depth()+80 end)
            savedOverlay.HandleEvent=function(self,e) if e.Type=='ButtonPress' then CloseSavedList() end; return true end
            local visibleRows=9
            local listHeight=12+math.max(1,math.min(visibleRows,table.getn(list)))*38
            savedList=Group(frame); local panel=savedList
            L(savedList):AtLeftTopIn(frame,24,140):Width(372):Height(listHeight)
            Theme.AnimateAnchored(savedList,frame,L,24,140)
            savedList.Depth:Set(function() return frame.Depth()+90 end)
            local back=Panel(savedList,0,0,372,listHeight,C.canvas); back.Depth:Set(savedList.Depth)
            Theme.Outline(back,L,372,listHeight)
            if table.getn(list)==0 then
                Text(back,'hotbuild.context_editor.s032',12,16,14,C.muted)
            end
            local slots={}
            local function MaxTop() return math.max(1,table.getn(list)-visibleRows+1) end
            local function PaintSelect(slot,hovered)
                local selected=slot.record and draft and draft.id==slot.record.id
                slot.mark:SetText(selected and '✓' or '')
                if hovered then slot.button:SetSolidColor(C.hover); slot.outline(C.selectedBorder)
                else
                    slot.button:SetSolidColor(selected and C.selected or C.raised)
                    slot.outline(selected and C.selectedBorder or C.border)
                end
            end
            local function RenderSaved()
                savedTop=math.max(1,math.min(savedTop,MaxTop()))
                for i,slot in ipairs(slots) do
                    local item=list[savedTop+i-1]; slot.record=item
                    if item then
                        slot.button:Show(); Fit(slot.label,item.name,256)
                        slot.delete:Show(); PaintSelect(slot,false)
                        slot.delete:SetSolidColor(C.raised); slot.deleteOutline(C.border)
                    else
                        slot.button:Hide(); slot.delete:Hide()
                    end
                end
            end
            local function MoveTop(delta)
                savedTop=math.max(1,math.min(MaxTop(),savedTop+delta))
                RenderSaved()
            end
            back.HandleEvent=function(self,e) if e.Type=='WheelRotation' then MoveTop(e.WheelRotation>0 and -1 or 1) end; return true end
            function savedList:GetScrollValues() return 1,math.max(visibleRows,table.getn(list)),savedTop,math.max(savedTop,math.min(table.getn(list),savedTop+visibleRows-1)) end
            function savedList:IsScrollable() return table.getn(list)>visibleRows end
            function savedList:ScrollSetTop(axis,value) savedTop=math.max(1,math.min(MaxTop(),math.floor(value))); RenderSaved() end
            function savedList:ScrollLines(axis,delta) self:ScrollSetTop(axis,savedTop+delta) end
            function savedList:ScrollPages(axis,delta) self:ScrollSetTop(axis,savedTop+delta*visibleRows) end
            for i=1,math.min(visibleRows,table.getn(list)) do
                local slot={}
                slot.button=Panel(savedList,8,6+(i-1)*38,300,34,C.raised)
                slot.outline=Theme.Outline(slot.button,L,300,34)
                slot.mark=Text(slot.button,'',8,8,Theme.Metrics.text,C.accentText)
                slot.label=Text(slot.button,'',28,8,Theme.Metrics.secondaryText)
                slot.delete=Panel(savedList,314,6+(i-1)*38,34,34,C.raised)
                slot.deleteOutline=Theme.Outline(slot.delete,L,34,34)
                local deleteLabel=Text(slot.delete,'×',0,0,19,C.muted); L(deleteLabel):AtCenterIn(slot.delete)
                slot.delete:Hide()
                slot.delete.HandleEvent=function(self,e)
                    if savedList~=panel or IsDestroyed(self) then return true end
                    local record=slot.record
                    if not record then return true end
                    if e.Type=='MouseEnter' then
                        self:SetSolidColor(C.hover)
                        slot.deleteOutline(C.warningBorder)
                    elseif e.Type=='MouseExit' then
                        self:SetSolidColor(C.raised)
                        slot.deleteOutline(C.border)
                    elseif e.Type=='WheelRotation' then
                        MoveTop(e.WheelRotation>0 and -1 or 1)
                    elseif e.Type=='ButtonPress' and e.Modifiers and e.Modifiers.Left
                        and not e.Modifiers.Right and not e.Modifiers.Middle then
                        if dirty then Status(T('hotbuild.editor.status.save_or_confirm'),true); return true end
                        ConfirmDelete(record)
                    end
                    return true
                end
                Tooltip.AddAutoUpdatedControlTooltip(slot.delete,function() return slot.record and (T('hotbuild.context_editor.s023')..slot.record.name..'»') or T('hotbuild.context_editor.s024') end,function()
                    local keyboard=service.keyboardBindings
                    local keys=slot.record and keyboard and keyboard.KeysFor and keyboard:KeysFor({kind='composite',id=slot.record.id}) or {}
                    return table.getn(keys)>0 and (T('hotbuild.context_editor.s025')..table.concat(keys,', ')) or T('hotbuild.context_editor.s026')
                end)
                slot.button.HandleEvent=function(self,e)
                    if e.Type=='MouseEnter' then PaintSelect(slot,true)
                    elseif e.Type=='MouseExit' then PaintSelect(slot,false)
                    elseif e.Type=='WheelRotation' then MoveTop(e.WheelRotation>0 and -1 or 1)
                    elseif e.Type=='ButtonPress' and slot.record and not (e.Modifiers and e.Modifiers.Right) then
                        local record=slot.record
                        CloseSavedList()
                        if draft and draft.id==record.id then return true end
                        local function SelectSaved(accepted)
                            if accepted then
                                Load(service.contextModel:Get(record.id)); RefreshSaved(); RefreshRows(); RefreshCatalog()
                            else
                                OpenSavedList()
                            end
                        end
                        if MayLeave('select:'..record.id,SelectSaved) then SelectSaved(true) end
                        return true
                    end
                    return true
                end
                Tooltip.AddAutoUpdatedControlTooltip(slot.button,function() return slot.record and slot.record.name or '' end,function() return T('hotbuild.context_editor.s027') end)
                slots[i]=slot
            end
            Escape.PushEscapeHandler(function() CloseSavedList() end); savedEscape=true
            RenderSaved()
            if savedList:IsScrollable() then Controls.Scrollbar(savedList,L,-20) end
        end
        savedPicker.HandleEvent=function(self,e)
            if e.Type=='KeyDown' and e.RawKeyCode==27 and savedList then CloseSavedList(); return true end
            if e.Type=='MouseEnter' then self:SetSolidColor(C.hover); savedPickerOutline(C.selectedBorder)
            elseif e.Type=='MouseExit' then self:SetSolidColor(C.raised); savedPickerOutline(C.border)
            elseif e.Type=='ButtonPress' and not (e.Modifiers and e.Modifiers.Right) then
                if savedList then CloseSavedList() else OpenSavedList() end
                return true
            end
            return true
        end
        frame.HandleEvent=function(self,e)
            if e.Type=='KeyDown' and e.RawKeyCode==27 and savedList then CloseSavedList(); return true end
            return false
        end
        Tooltip.AddAutoUpdatedControlTooltip(savedPicker,function() return T('hotbuild.context_editor.s028') end,function() return T('hotbuild.context_editor.s029') end)
        RefreshSaved=function()
            local list = service.contextModel:List()
            savedTop = math.max(1, math.min(savedTop, math.max(1, table.getn(list) - 8)))
            local saved=draft and service.contextModel:Get(draft.id)
            Fit(savedPickerLabel,saved and saved.name or T(table.getn(list)==0
                and 'hotbuild.context_editor.s030' or 'hotbuild.context_editor.s031'),248)
        end
        Button(frame,T('hotbuild.context_editor.s033'),720,96,156,function()
            local function CreateNew(accepted)
                if not accepted then return end
                CloseSavedList()
                local binding, reason=NewBinding()
                if not binding then Status(reason,true); return end
                Load(binding)
                RefreshSaved(); Change(); RefreshRows(); RefreshCatalog()
            end
            if MayLeave('new',CreateNew) then CreateNew(true) end
        end)
        SaveDraft=function()
            if not draft then Status(T('hotbuild.context_editor.s034'),true); return end
            if not dirty then Status(T('hotbuild.context_editor.s035')); return true end
            if string.find(draft.name, '[^ -~]') then
                Status(T('hotbuild.editor.status.invalid_name'),true); return false
            end
            local success,message,compatibilityDetails=service:CommitContext(draft)
            if success then Load(service.contextModel:Get(draft.id),selectedContext); RefreshSaved(); RefreshRows(); RefreshCatalog() end
            if not success and compatibilityDetails then
                ShowConflictDialog(message)
            else
                Status(success and (message or T('hotbuild.context_editor.s036')) or message,not success)
            end
            return success
        end
        saveButton=Button(frame,T('hotbuild.context_editor.s037'),888,96,168,function() SaveDraft() end,true)
        saveButton:SetEnabled(false)

        Text(frame,'hotbuild.context_editor.s038',24,244,Theme.Metrics.heading,C.text,Theme.Fonts.heading)
        local usageText=Text(frame,'',268,248,13,C.muted)
        local contextPanel=Panel(frame,24,272,480,596,C.canvas)
        local contextButtons={}
        local function ApplyContextTileStyle(item)
            local color
            if item.contextSelected then color=C.selected
            elseif item.hovered then color=C.hover
            elseif item.blocked then color=C.disabled
            elseif item.isGroup then color=C.raised
            elseif item.hasAction then color=C.raised
            else color=C.surface end
            local outlineColor
            if item.contextSelected or (item.hovered and not item.blocked) then outlineColor=C.selectedBorder
            elseif item.blocked then outlineColor=C.warningBorder
            else outlineColor=C.transparent end
            item.button:SetSolidColor(color)
            item.outline(outlineColor)
        end
        local hoveredContextTile
        local function SetContextTileHover(item, hovered)
            if hovered then
                if hoveredContextTile and hoveredContextTile~=item then
                    hoveredContextTile.hovered=false
                    ApplyContextTileStyle(hoveredContextTile)
                end
                hoveredContextTile=item
                item.hovered=true
                ApplyContextTileStyle(item)
            elseif hoveredContextTile==item then
                hoveredContextTile=nil
                item.hovered=false
                ApplyContextTileStyle(item)
            end
        end
        local RowsFor
        local function CurrentRow(context)
            if draft then for i,row in ipairs(draft.rows) do if row.context==context then return row,i end end end
        end
        local function ContextLabel(id)
            for _,c in ipairs(contexts) do if c.id==id then return c.labelKey and T(c.labelKey) or c.label end end
            return id
        end
        local function Obsolete(context, id)
            return id and ((id=='suicide') or id=='mode' or id=='dock' or id=='set_default_target_priority' or id=='nuke' or id=='tactical' or id=='upgrade_structure' or (id=='sacu_tech' and context=='sacu')
                or ((id=='upgrade_structure_under_cursor' or id=='upgrade_structure_pause') and context~='cursor')
                or (id=='soft_stop' and context~='factory')
                or (id=='attack' and context=='transport')
                or (id=='remove_queue' and context=='factory')
                or (id=='transport_order' and context=='other')
                or (id=='shield' and context=='factory')
                or (service.contextActions.Get(id) or {}).obsolete
                or not service.contextActions.Get(id) or not service.contextActions.SupportsComposite(id,context))
        end
        local function CatalogGroup(action,context)
            local id=action.id or ''
            if string.find(id,'^select_.*_factories_') then return 6 end
            if id=='overcharge' or string.find(id,'^acu_') or string.find(id,'^sacu_') or string.find(id,'select_acu') then return 1 end
            if action.order then return 7 end
            if context=='acu' or context=='sacu' then
                -- Keep commander abilities on the first page, ahead of shared orders.
                if action.pauseState~=nil or id=='discharge' or string.find(id,'^split_') then return 7 end
                return 1
            end
            if context=='engineer' or string.find(id,'engineer') then return 2 end
            if string.find(id,'air_experimentals') then return 4 end
            if context=='units' or context=='land' or context=='navy'
                or string.find(id,'land_army') or string.find(id,'naval_army') or string.find(id,'experimentals') then return 3 end
            if context=='air' or context=='fighter' or context=='bomber' or context=='gunship'
                or context=='scout' or string.find(id,'scout') or string.find(id,'bomber')
                or string.find(id,'fighter') or string.find(id,'gunship') or string.find(id,'air_army') then return 4 end
            if context=='transport' or string.find(id,'transport') then return 5 end
            if context=='factory' or context=='mex' or context=='missiles' or context=='silo_tactical'
                or context=='silo_nuclear' or string.find(id,'radar') or string.find(id,'sensor')
                or string.find(id,'silo') or string.find(id,'structure') or string.find(id,'mex') then return 6 end
            return 7
        end
        local function ParentContext(id) return service.contextModel:ParentContext(id) end
        local function TileLock(id)
            for _,row in ipairs(draft and draft.rows or {}) do
                local action=row.action and service.contextActions.Get(row.action)
                if id=='engineer' and row.context=='empty' and action
                    and action.continuation=='accumulate' and action.special
                    and string.find(action.special,'^next_engineer_') then
                    return T('hotbuild.context_editor.s041')..ActionLabel(action), row.context
                end
                if row.context~='cursor' and row.context~=id and row.action and row.mode~='inherit' and row.mode~='disabled' then
                    for _,target in ipairs(ContinuationTargets(action)) do
                        if target==id then return T('hotbuild.context_editor.s041')..ActionLabel(action), row.context end
                    end
                end
            end
        end
        local function HasReservedAssignment(target)
            if ParentContext(target) then
                local row=CurrentRow(target)
                return row and row.action and row.mode~='inherit' and row.mode~='disabled'
            end
            return service.contextModel:ResolveRow(draft,target)~=nil
        end
        local function ActionLock(action)
            if selectedContext=='cursor' then return nil end
            for _,target in ipairs(ContinuationTargets(action)) do
                if target~=selectedContext and HasReservedAssignment(target) then
                    return T('hotbuild.context_editor.s042')..ContextLabel(target)..T('hotbuild.context_editor.s043')
                end
            end
        end
        local function ConflictsWithEmpty() return false end
        local function EmptySelectionPolicy() return nil end
        local function RowIsActive(row) return row and row.action ~= nil and row.mode ~= 'disabled' and row.mode ~= 'inherit' end
        local function PolicyDescription(policy)
            if policy == 'double' then return T('hotbuild.context_editor.s044') end
            if policy == 'accumulate' then return T('hotbuild.context_editor.s045') end
        end
        local currentPanel=Panel(frame,536,244,520,112,C.surface)
        Theme.Outline(currentPanel,L,520,112)
        local selectedContextTitle=Text(currentPanel,'',16,10,Theme.Metrics.heading,C.text,Theme.Fonts.heading)
        local currentActionText=Text(currentPanel,'',16,38,Theme.Metrics.text)
        local currentModeText=Text(currentPanel,'',260,14,Theme.Metrics.label,C.muted)
        Text(frame,'hotbuild.context_editor.actions_heading',552,368,Theme.Metrics.heading,C.text,Theme.Fonts.heading)
        local catalogHint=Text(frame,'',752,372,Theme.Metrics.label,C.muted)
        local editTarget='action'
        local disableChildButton,resetChildButton,clearContextButton
        local treeRowStep=28
        local treeRowHeight=26
        local function Assignment(id)
            local row=CurrentRow(id)
            local parent=ParentContext(id)
            local mode=parent and (row and (row.mode or 'own') or 'inherit')
            local resolved=draft and service.contextModel:ResolveRow(draft,id)
            local effective=resolved and resolved.action
            local staleId=(mode=='own' and row.action) or effective
            local stale=Obsolete(id,staleId)
            local action=staleId and service.contextActions.Get(staleId)
            local label=staleId and (action and ActionLabel(action) or staleId)
            if stale then label=T('hotbuild.context_editor.s052')..label end
            local lock,source=TileLock(id)
            return row, mode, label, lock, stale, source
        end
        RefreshRows=function()
            local treeY=4
            for i,item in ipairs(contextButtons) do
                local showContext=not (draft and draft.absolute and item.context~='empty')
                if showContext then
                    if item.displayY~=treeY then
                        L(item.button):AtLeftTopIn(contextPanel,item.treeX,treeY)
                        item.displayY=treeY
                    end
                    treeY=treeY+treeRowStep
                    item.button:Show()
                else item.button:Hide() end
                local row,mode,label,locked,stale=Assignment(item.context)
                item.blocked=locked~=nil
                item.contextSelected=selectedContext==item.context
                item.hasAction=label~=nil
                ApplyContextTileStyle(item)
                item.mark:SetText(item.contextSelected and '›' or ((locked or stale) and '!' or (label and '•' or '')))
                item.mark:SetColor((locked or stale) and C.warning or C.accentText)
                local modeKey
                if mode=='inherit' and (row or label) then modeKey='hotbuild.context_editor.s047'
                elseif mode=='disabled' then modeKey='hotbuild.context_editor.s048'
                elseif mode=='own' then modeKey='hotbuild.context_editor.s049' end
                item.mode:SetText(modeKey and not locked and T(modeKey) or '')
                item.mode:SetColor(mode=='own' and C.accentText or C.muted)
                item.action:SetColor((locked or stale) and C.warning or (mode=='inherit' and C.muted or C.text))
                Fit(item.action,locked or label or '',168)
            end
            local stats=draft and service.contextModel:EffectiveStats(draft) or {effective=0,overrides=0}
            local effectiveTotal=stats.effective
            for _,item in ipairs(contextButtons) do
                if not item.child and not item.isGroup then
                    local row=CurrentRow(item.context)
                    if row and row.action then effectiveTotal=effectiveTotal+1 end
                end
            end
            Fit(usageText,T('hotbuild.context_editor.s053')..effectiveTotal..T('hotbuild.context_editor.s054')..stats.overrides,236)
            local selectedChild=ParentContext(selectedContext)~=nil
            local selectedRow=selectedContext and CurrentRow(selectedContext)
            if draft and selectedChild then
                local mode=selectedRow and (selectedRow.mode or 'own') or 'inherit'
                disableChildButton:Show()
                resetChildButton:Show()
                resetChildButton:SetSelected(mode=='inherit')
                resetChildButton:SetEnabled(not TileLock(selectedContext))
                disableChildButton:SetSelected(mode=='disabled')
                if selectedRow then clearContextButton:Show() else clearContextButton:Hide() end
            else
                disableChildButton:Hide(); resetChildButton:Hide()
                if draft and selectedContext and selectedRow then clearContextButton:Show()
                else clearContextButton:Hide() end
            end
        end
        local function SelectContext(id,repair)
            if type(id)~='string' or id=='' then Status(T('hotbuild.context_editor.s055'),true); return end
            if draft and draft.absolute and id~='empty' and not repair then Status(T('hotbuild.context_editor.s056'),true); return end
            if ConflictsWithEmpty(id,EmptySelectionPolicy()) and not RowIsActive(CurrentRow(id)) then
                Status(T('hotbuild.context_editor.s057'),true); return
            end
            if id~=selectedContext then ClearSearch() end
            selectedContext=id; memory.contextId=id; editTarget='action'; catalogTop=1
            Status(''); RefreshRows(); RefreshCatalog()
        end
        local function SetChildMode(contextId,mode)
            if not draft then return end
            local lock=TileLock(contextId)
            if mode~='disabled' and lock then Status(lock..T('hotbuild.context_editor.s058'),true); return end
            local row=CurrentRow(contextId)
            if (row and (row.mode or 'own') or 'inherit')==mode then return end
            if not row then row={context=contextId}; table.insert(draft.rows,row) end
            row.mode=mode
            Change(); RefreshRows(); RefreshCatalog()
        end
        disableChildButton=Button(currentPanel,T('hotbuild.context_editor.s059'),144,64,116,function()
            if ParentContext(selectedContext) then
                SetChildMode(selectedContext,'disabled')
            end
        end)
        resetChildButton=Button(currentPanel,T('hotbuild.context_editor.s060'),268,64,128,function()
            if ParentContext(selectedContext) then
                SetChildMode(selectedContext,'inherit')
            end
        end)
        clearContextButton=Button(currentPanel,T('hotbuild.context_editor.s061'),404,64,100,function()
            local index
            if selectedContext then local row; row,index=CurrentRow(selectedContext) end
            if draft and index then
                table.remove(draft.rows,index); Change(); RefreshRows(); RefreshCatalog()
                Status(T(ParentContext(selectedContext) and 'hotbuild.context_editor.s062'
                    or 'hotbuild.context_editor.cleared'))
            end
        end)
        local sourceContext
        local function GoToSource()
            if sourceContext then SelectContext(sourceContext) end
        end
        local sourceButton=Button(currentPanel,'',16,64,120,GoToSource)
        Tooltip.AddAutoUpdatedControlTooltip(sourceButton,function()
            return sourceContext and ContextLabel(sourceContext) or ''
        end,function() return '' end)
        disableChildButton:Hide(); resetChildButton:Hide(); clearContextButton:Hide()
        local function CreateContextTile(contextId, depth, isGroup)
            local index=table.getn(contextButtons)+1
            local y=4+(index-1)*treeRowStep
            local x=8+depth*16
            local w=480-x
            local button=Panel(contextPanel,x,y,w,treeRowHeight,C.surface)
            local title=Text(button,'',24,4,14,C.text,isGroup and Theme.Fonts.heading or Theme.Fonts.body)
            Fit(title,ContextLabel(contextId),208-x-24)
            local item={context=contextId,child=depth>0,isGroup=isGroup,button=button,
                mark=Text(button,'',6,2,16,C.accentText),
                mode=Text(button,'',208-x,5,12,C.muted),
                action=Text(button,'',300-x,4,14,C.muted),
                outline=Theme.Outline(button,L,w,treeRowHeight),treeX=x,displayY=y}
            button.HandleEvent=function(self,e)
                if e.Type=='MouseEnter' then SetContextTileHover(item,true)
                elseif e.Type=='MouseExit' then SetContextTileHover(item,false)
                elseif e.Type=='ButtonPress' and not (e.Modifiers and e.Modifiers.Right) then
                    SelectContext(contextId); return true
                end
                return false
            end
            Tooltip.AddAutoUpdatedControlTooltip(button,function() return ContextLabel(contextId) end,function()
                local row,mode,label,lock=Assignment(contextId)
                if lock then return lock..T('hotbuild.context_editor.s063') end
                if mode=='disabled' then return T('hotbuild.context_editor.s064') end
                local detail=mode=='inherit' and T('hotbuild.context_editor.inherits_from',ContextLabel(ParentContext(contextId)))
                    or (mode=='own' and T('hotbuild.context_editor.s065'))
                    or T(isGroup and 'hotbuild.context_editor.s067' or 'hotbuild.context_editor.current_action')
                local action=contextId=='empty' and row and row.action and service.contextActions.Get(row.action)
                local policy=action and PolicyDescription(action.selectionPolicy)
                return detail..': '..(label or T('hotbuild.context_editor.unassigned'))..(policy and (' · '..policy) or '')
            end)
            contextButtons[index]=item
        end
        CreateContextTile('cursor',0)
        CreateContextTile('empty',0)
        local function CreateGroup(id,children)
            CreateContextTile(id,0,true)
            for _,childId in ipairs(children) do
                CreateContextTile(childId,1,childId=='air')
                if childId=='air' then
                    for _,aircraft in ipairs({'fighter','bomber','gunship','transport','scout'}) do
                        CreateContextTile(aircraft,2)
                    end
                end
            end
        end
        CreateGroup('units',{'land','air','navy'})
        CreateGroup('builder',{'acu','sacu','engineer'})
        CreateContextTile('factory',0)
        CreateGroup('missiles',{'silo_tactical','silo_nuclear'})
        CreateContextTile('mex',0)
        CreateContextTile('other',0)
        local catalogMetrics={height=440,rowHeight=Theme.Metrics.buttonHeight,groupHeight=24,gap=4,inset=8}
        local catalogPanel=Panel(frame,536,428,520,catalogMetrics.height,C.canvas)
        local catalogScrollbar
        local actionSlots={}
        local groupHeaders={}
        local visibleActions=1
        local catalogMaxTop=1
        local searchField, searchPlate=Controls.Field(frame,L,ratio,552,392,448,128,
            T('hotbuild.context_editor.search_placeholder'))
        local searchValue, searchWords='',{}
        local clearSearchButton=Button(frame,'×',1008,392,36,function()
            ClearSearch()
            catalogTop=1
            RefreshCatalog()
        end)
        Tooltip.AddAutoUpdatedControlTooltip(clearSearchButton,function()
            return T('hotbuild.context_editor.search_clear')
        end,function() return '' end)
        local function SetQuery(value)
            searchValue=value
            searchWords={}
            for word in string.gmatch(Fold(value),'%S+') do table.insert(searchWords,word) end
            searchField:ShowSearchHint(value=='')
            clearSearchButton:SetEnabled(value~='')
        end
        ClearSearch=function()
            if searchValue=='' then return end
            SetQuery('')
            searchField:SetText('')
        end
        SetQuery('')
        local previousSearchChanged=searchField.OnTextChanged
        searchField.OnTextChanged=function(self,value,previous)
            if previousSearchChanged then previousSearchChanged(self,value,previous) end
            if searchValue==value then return end
            SetQuery(value); catalogTop=1; RefreshCatalog()
        end
        local AddAction
        local groupNames={'ACU',T('hotbuild.context_editor.s079'),T('hotbuild.context_editor.s080'),T('hotbuild.context_editor.s081'),T('hotbuild.context_editor.s082'),T('hotbuild.context_editor.s083'),T('hotbuild.context_editor.s084')}
        local function Matches(action, group)
            if table.getn(searchWords)==0 then return true end
            local parts={action.id,ActionLabel(action),groupNames[group]}
            if action.labelKey then table.insert(parts,SearchText(action.labelKey)) end
            for _,key in ipairs(action.searchKeys or {}) do table.insert(parts,SearchText(key)) end
            local searchable=Fold(table.concat(parts,' '))
            for _,word in ipairs(searchWords) do
                if not string.find(searchable,word,1,true) then return false end
            end
            return true
        end
        RowsFor=function(context)
            if context=='__obsolete' then
                local result={}
                for _,row in ipairs(draft and draft.rows or {}) do
                    for _,field in ipairs({'action','fallback'}) do
                        local id=row[field]
                        if Obsolete(row.context,id) then
                            local action=service.contextActions.Get(id)
                            local fieldLabel=field=='action' and T('hotbuild.context_editor.s076')
                                or 'fallback'
                            table.insert(result,{id=id,label=T('hotbuild.context_editor.s078')..fieldLabel..' · '..ContextLabel(row.context)..' · '..(action and ActionLabel(action) or id),obsoleteContext=row.context,obsoleteField=field})
                        end
                    end
                end
                return result
            end
            local groups={{items={}},{items={}},{items={}},{items={}},{items={}},{items={}},{items={}}}
            local total=0
            for _,action in ipairs(actions) do
                local cursorOnly=action.id=='upgrade_structure_under_cursor' or action.id=='upgrade_structure_pause'
                if (not action.hidden or action.compositeOnly) and service.contextActions.SupportsComposite(action.id,context)
                    and (context=='cursor' or not cursorOnly) and not Obsolete(context,action.id) then
                    local group=CatalogGroup(action,context)
                    total=total+1
                    if Matches(action,group) then table.insert(groups[group].items,action) end
                end
            end
            local compatible={}
            for _,group in ipairs(groups) do for _,action in ipairs(group.items) do
                table.insert(compatible,action)
            end end
            return compatible,total
        end
        local function GroupFor(action) return CatalogGroup(action,selectedContext) end
        local emptyCatalogText=Text(catalogPanel,'',16,40,16,C.text)
        local emptyCatalogHelp=Text(catalogPanel,'',16,68,14,C.muted)
        local available={}
        local RenderCatalog
        local function DestroyActionRows()
            if table.getn(actionSlots)>0 then Tooltip.DestroyMouseoverDisplay() end
            for i=table.getn(actionSlots),1,-1 do
                actionSlots[i].button:Destroy()
                actionSlots[i]=nil
            end
            for i=table.getn(groupHeaders),1,-1 do groupHeaders[i].control:Destroy(); groupHeaders[i]=nil end
        end
        local function CreateActionRow(y,action)
            local button=Panel(catalogPanel,16,y,476,catalogMetrics.rowHeight,C.raised)
            button.Depth:Set(function() return catalogPanel.Depth()+2 end)
            local border=Theme.Outline(button,L,476,catalogMetrics.rowHeight)
            local effective=draft and service.contextModel:ResolveRow(draft,selectedContext)
            local active=effective and effective.action==action.id
            local blocked=ActionLock(action)
            button:SetSolidColor(blocked and C.disabled or (active and C.selected or C.raised))
            local mark=Text(button,blocked and '!' or (active and '✓' or ''),12,8,16,blocked and C.warning or C.accentText)
            local label=Text(button,'',32,8,15,blocked and C.muted or C.text)
            Fit(label,ActionLabel(action),432)
            mark.Depth:Set(function() return button.Depth()+1 end)
            label.Depth:Set(function() return button.Depth()+1 end)
            border(active and C.selectedBorder or C.border)
            button.HandleEvent=function(self,e)
                if self.destroyed then return false end
                if e.Type=='WheelRotation' then
                    catalogTop=catalogTop+(e.WheelRotation>0 and -1 or 1)
                    RenderCatalog(); return true
                end
                if e.Type=='MouseEnter' and not ActionLock(action) then self:SetSolidColor(C.hover); border(C.selectedBorder)
                elseif e.Type=='MouseExit' then
                    local current=draft and service.contextModel:ResolveRow(draft,selectedContext)
                    local selected=current and current.action==action.id
                    local blockedNow=ActionLock(action)
                    self:SetSolidColor(blockedNow and C.disabled or (selected and C.selected or C.raised))
                    border(blockedNow and C.warningBorder or (selected and C.selectedBorder or C.border))
                elseif e.Type=='ButtonPress' and not (e.Modifiers and e.Modifiers.Right) then
                    local blockedNow=ActionLock(action)
                    if blockedNow then Status(blockedNow,true); return true end
                    if action.obsoleteContext then
                        SelectContext(action.obsoleteContext,true)
                        editTarget=action.obsoleteField or 'action'
                        RefreshRows(); RefreshCatalog()
                    else AddAction(action) end
                    return true end
                return false
            end
            Tooltip.AddAutoUpdatedControlTooltip(button,function() return ActionLabel(action) end,function()
                local policy=selectedContext=='empty' and PolicyDescription(action.selectionPolicy)
                return (ActionLock(action) or action.description or T('hotbuild.context_editor.s085'))..(policy and (' '..policy) or '')
            end)
            return {button=button,label=label,mark=mark,outline=border,action=action}
        end
        local function RefreshDetail(id, mode, label, lock, stale, source)
            Fit(selectedContextTitle,id and ContextLabel(id) or T('hotbuild.context_editor.current_action'),232)
            local modeLabel=''
            if lock then modeLabel=T('hotbuild.context_editor.chain')
            elseif stale then modeLabel=T('hotbuild.context_editor.obsolete')
            elseif mode=='inherit' then
                modeLabel=T('hotbuild.context_editor.inherits_from',ContextLabel(ParentContext(id)))
            elseif mode=='disabled' then modeLabel=T('hotbuild.context_editor.s064')
            elseif mode=='own' then modeLabel=T('hotbuild.context_editor.s065') end
            currentModeText:SetColor((lock or stale) and C.warning or C.muted)
            Fit(currentModeText,modeLabel,240)
            local detail=lock or label or T(id and 'hotbuild.context_editor.unassigned' or 'hotbuild.context_editor.s095')
            if mode=='disabled' and not lock then detail=T('hotbuild.context_editor.disabled_detail') end
            Fit(currentActionText,detail,488)
            currentActionText:SetColor((lock or stale) and C.warning or (label and C.text or C.muted))
            sourceContext=source or (draft and id and ParentContext(id)) or nil
            if sourceContext then
                sourceButton:SetLabel(T(source and 'hotbuild.context_editor.open_chain' or 'hotbuild.context_editor.open_group'))
                sourceButton:Show()
            else sourceButton:Hide() end
            return detail,modeLabel
        end
        local detailTitle, detailMode
        Tooltip.AddAutoUpdatedControlTooltip(currentPanel,function() return detailTitle or '' end,
            function() return detailMode or '' end)
        RefreshCatalog=function()
            local id=selectedContext
            local row,mode,label,lock,stale,source
            if id then row,mode,label,lock,stale,source=Assignment(id) end
            detailTitle,detailMode=RefreshDetail(id,mode,label,lock,stale,source)
            local total=0
            available={}
            if id and not lock then available,total=RowsFor(id) end
            if editTarget=='fallback' and not (row and RowIsActive(row) and service.contextActions.IsSelection(row.action)) then
                available,total={},0
            end
            total=total or table.getn(available)
            local count=table.getn(available)
            local canSearch=id and not lock and total>0
            if canSearch then
                searchPlate:Show(); searchField:Show()
                clearSearchButton:Show()
            else
                searchField:AbandonKeyboardFocus()
                searchPlate:Hide(); searchField:Hide(); clearSearchButton:Hide()
            end
            local heading,help
            if lock then
                heading=T('hotbuild.context_editor.chain')
                help=T('hotbuild.context_editor.chain_help')
            elseif not id then
                heading=T('hotbuild.context_editor.start')
                help=T('hotbuild.context_editor.start_hint')
            elseif count==0 then
                heading=T(total>0 and 'hotbuild.context_editor.search_empty' or 'hotbuild.context_editor.s100')
                if total>0 then help=T('hotbuild.context_editor.search_empty_help') end
            end
            Fit(emptyCatalogText,heading,488)
            Fit(emptyCatalogHelp,help,488)
            catalogHint:SetText(canSearch and (table.getn(searchWords)>0 and T('hotbuild.context_editor.search_results',count,total)
                or (T('hotbuild.context_editor.s091')..total)) or '')
            -- Reserve a full heading for every group on the last page.
            local used,lastGroup=0,nil
            catalogMaxTop=math.max(1,count)
            local metrics=catalogMetrics
            for i=count,1,-1 do
                local group=GroupFor(available[i])
                local height=metrics.rowHeight+(i<count and metrics.gap or 0)
                    +(group~=lastGroup and metrics.groupHeight or 0)
                if used+height>metrics.height-2*metrics.inset then break end
                used=used+height; lastGroup=group; catalogMaxTop=i
            end
            catalogTop=math.min(catalogTop,catalogMaxTop)
            if catalogMaxTop>1 then
                if not catalogScrollbar then catalogScrollbar=Controls.Scrollbar(catalogPanel,L,-24) end
                if catalogScrollbar and catalogScrollbar.Show then catalogScrollbar:Show() end
            elseif catalogScrollbar and catalogScrollbar.Hide then catalogScrollbar:Hide() end
            RenderCatalog()
        end
        RenderCatalog=function()
            catalogTop=math.max(1,math.min(catalogTop,catalogMaxTop))
            DestroyActionRows()
            local metrics=catalogMetrics
            local y,lastGroup=metrics.inset,nil
            visibleActions=0
            for index=catalogTop,table.getn(available) do
                local action=available[index]
                local group=GroupFor(action)
                local headingHeight=group~=lastGroup and metrics.groupHeight or 0
                if y+headingHeight+metrics.rowHeight>metrics.height-metrics.inset then break end
                if group~=lastGroup then
                    local heading=Panel(catalogPanel,16,y,476,headingHeight,C.canvas)
                    Text(heading,groupNames[group],0,4,13,C.muted,Theme.Fonts.heading)
                    groupHeaders[table.getn(groupHeaders)+1]={control=heading}
                    y=y+headingHeight
                end
                visibleActions=visibleActions+1
                actionSlots[visibleActions]=CreateActionRow(y,action)
                lastGroup=group
                y=y+metrics.rowHeight+metrics.gap
            end
        end
        AddAction=function(action)
            if not draft then Status(T('hotbuild.context_editor.s103'),true); return end
            if editTarget=='fallback' then
                local row=CurrentRow(selectedContext)
                if not row or row.mode=='inherit' or row.mode=='disabled' or not row.action
                    or not service.contextActions.IsSelection(row.action) then
                    Status(T('hotbuild.context_editor.s107'),true); return
                end
                if not service.contextActions.Supports(action.id,selectedContext) then
                    Status(T('hotbuild.context_editor.s108'),true); return
                end
                row.fallback=action.id; editTarget='action'; Change(); RefreshRows(); RefreshCatalog()
                Status(T('hotbuild.context_editor.s109')..ActionLabel(action)); return
            end
            if TileLock(selectedContext) then Status(TileLock(selectedContext),true); return end
            if draft.absolute and selectedContext~='empty' then Status(T('hotbuild.context_editor.s110'),true); return end
            local old=CurrentRow(selectedContext)
            if old and old.action==action.id and (not ParentContext(selectedContext) or old.mode==nil or old.mode=='own') then return end
            local actionLock=ActionLock(action)
            if actionLock then Status(actionLock,true); return end
            local policy=selectedContext=='empty' and action.selectionPolicy or EmptySelectionPolicy()
            if selectedContext~='empty' and ConflictsWithEmpty(selectedContext,policy) then
                Status(T('hotbuild.context_editor.s115')..ActionLabel(action)..T('hotbuild.context_editor.s116')..ContextLabel(selectedContext)..T('hotbuild.context_editor.s117'),true)
                return
            end
            for _,row in ipairs(draft.rows) do
                if RowIsActive(row) and ConflictsWithEmpty(row.context,policy) then
                    local emptyRow=CurrentRow('empty')
                    local otherAction=row.context=='empty' and action or (emptyRow and emptyRow.action and service.contextActions.Get(emptyRow.action))
                    local policyName=policy=='exclusive' and T('hotbuild.context_editor.s118') or (policy=='accumulate' and T('hotbuild.context_editor.s119') or T('hotbuild.context_editor.s120'))
                    Status(T('hotbuild.context_editor.s121')..ActionLabel(action)..'»: '..policyName..T('hotbuild.context_editor.s122')..ContextLabel(row.context)..'» ('..(otherAction and ActionLabel(otherAction) or T('hotbuild.context_editor.s123'))..T('hotbuild.context_editor.s124'),true)
                    return
                end
            end
            local row=CurrentRow(selectedContext)
            if row then
                row.action=action.id
            else
                row={context=selectedContext,action=action.id}
                if ParentContext(selectedContext) then row.mode='own' end
                table.insert(draft.rows,row)
            end
            if ParentContext(selectedContext) then row.mode='own' end
            Change(); RefreshRows(); RefreshCatalog()
            Status(T('hotbuild.context_editor.s125')..ActionLabel(action))
            if selectedContext=='missiles' and action.id=='smart_missile' then
                CloseConflictDialog()
                conflictOverlay=Panel(frame,0,0,1080,920,C.transparent); conflictOverlay.Depth:Set(function() return frame.Depth()+80 end)
                conflictOverlay.HandleEvent=function() return true end
                conflictDialog=Group(frame); L(conflictDialog):AtCenterIn(frame):Width(560):Height(270); conflictDialog.Depth:Set(function() return frame.Depth()+90 end)
                Theme.AnimateCentered(conflictDialog,frame,L)
                Escape.PushEscapeHandler(function() CloseConflictDialog() end); conflictEscape=true
                local back=Panel(conflictDialog,0,0,560,270,C.surface); back.Depth:Set(conflictDialog.Depth)
                Theme.Outline(back,L,560,270,C.selectedBorder)
                Text(conflictDialog,T('hotbuild.context_editor.s126'),24,18,18)
                Text(conflictDialog,T('hotbuild.context_editor.s127'),24,48,13,C.muted)
                local function OfferTarget(context,y)
                    local stored=CurrentRow(context)
                    local effective=service.contextModel:ResolveAction(draft,context)
                    local hasStored=stored and (stored.mode~='inherit' or stored.action or stored.quickRepeat or stored.fallback)
                    if hasStored or effective then
                        local occupied=(stored and stored.action and service.contextActions.Get(stored.action))
                            or (effective and service.contextActions.Get(effective))
                        local reason=stored and stored.mode=='disabled' and T('hotbuild.context_editor.s128')
                            or (stored and stored.mode=='inherit' and T('hotbuild.context_editor.s129')
                            or (occupied and occupied.label or T('hotbuild.context_editor.s130')))
                        Text(conflictDialog,ContextLabel(context)..': '..reason,24,y+6,13,C.warning)
                    else
                        local button
                        button=Button(conflictDialog,T('hotbuild.context_editor.s131')..string.upper(context),24,y,190,function()
                            local storedNow=CurrentRow(context)
                            local effectiveNow=service.contextModel:ResolveAction(draft,context)
                            local hasStoredNow=storedNow and (storedNow.mode~='inherit' or storedNow.action or storedNow.quickRepeat or storedNow.fallback)
                            if hasStoredNow or effectiveNow then
                                local occupiedAction=(storedNow and storedNow.action and service.contextActions.Get(storedNow.action))
                                    or (effectiveNow and service.contextActions.Get(effectiveNow))
                                Status(ContextLabel(context)..T('hotbuild.context_editor.s132')..(occupiedAction and occupiedAction.label or T('hotbuild.context_editor.s133')),true)
                                return
                            end
                            local current=CurrentRow(context)
                            if not current then current={context=context}; table.insert(draft.rows,current) end
                            current.mode='own'; current.action='smart_missile'
                            button:SetLabel('✓ '..string.upper(context))
                            Change(); RefreshRows(); RefreshCatalog()
                        end,true)
                    end
                end
                OfferTarget('acu',82); OfferTarget('sacu',126)
                Button(conflictDialog,T('hotbuild.context_editor.s134'),424,214,112,function() CloseConflictDialog() end,true)
            end
            local sacu=CurrentRow('sacu')
            if selectedContext=='acu' and action.id=='overcharge' and (not sacu or sacu.mode=='inherit') then
                CloseConflictDialog()
                conflictOverlay=Panel(frame,0,0,1080,920,C.transparent); conflictOverlay.Depth:Set(function() return frame.Depth()+80 end)
                conflictOverlay.HandleEvent=function() return true end
                conflictDialog=Group(frame); L(conflictDialog):AtCenterIn(frame):Width(560):Height(176); conflictDialog.Depth:Set(function() return frame.Depth()+90 end)
                Theme.AnimateCentered(conflictDialog,frame,L)
                Escape.PushEscapeHandler(function() CloseConflictDialog() end); conflictEscape=true
                local back=Panel(conflictDialog,0,0,560,176,C.surface); back.Depth:Set(conflictDialog.Depth)
                Theme.Outline(back,L,560,176,C.selectedBorder)
                Text(conflictDialog,T('hotbuild.context_editor.s135'),24,24,20)
                Button(conflictDialog,T('hotbuild.context_editor.s136'),208,112,148,function()
                    local current=CurrentRow('sacu')
                    if not current then current={context='sacu'}; table.insert(draft.rows,current) end
                    if current.mode=='inherit' or not current.mode then
                        current.mode='own'; current.action='overcharge'
                        Change(); RefreshRows(); RefreshCatalog()
                    end
                    CloseConflictDialog()
                end,true)
                Button(conflictDialog,T('hotbuild.context_editor.s137'),368,112,148,function() CloseConflictDialog() end)
            end
        end
        catalogPanel.HandleEvent=function(self,e)
            if e.Type=='WheelRotation' then self:ScrollLines('Vert',e.WheelRotation>0 and -1 or 1); return true end
            return false
        end
        function catalogPanel:GetScrollValues()
            local n=table.getn(available)
            return 1,math.max(1,n),catalogTop,math.max(catalogTop,math.min(n,catalogTop+visibleActions-1))
        end
        function catalogPanel:IsScrollable(axis)
            return catalogMaxTop>1
        end
        function catalogPanel:ScrollSetTop(axis,value) catalogTop=math.floor(value); RenderCatalog() end
        function catalogPanel:ScrollLines(axis,delta) self:ScrollSetTop(axis,catalogTop+delta) end
        function catalogPanel:ScrollPages(axis,delta) self:ScrollLines(axis,delta*math.max(1,visibleActions)) end
        local closeButton=Button(frame,T('hotbuild.context_editor.s138'),744,16,128,function()
            local function Close(accepted) if accepted and not embedded then frame:Destroy() end end
            if MayLeave('close',Close) then Close(true) end
        end)
        if embedded then closeButton:Hide() end
        frame.RequestClose=function()
            local function Close(accepted) if accepted and not embedded then frame:Destroy() end end
            if MayLeave('close',Close) then Close(true) end
        end
        frame.CanLeave=MayLeave
        local first=memory.bindingId and service.contextModel:Get(memory.bindingId)
        local rememberedContext=first and memory.contextId
        local lesson=embedded and embedded.lesson
        if lesson then
            Load(lesson.binding,lesson.context)
            if lesson.context=='fighter' then
                lesson.setMode=function(mode) SetChildMode('fighter',mode) end
            elseif lesson.context=='mex' then
                lesson.goToSource=GoToSource
            end
            if lesson.dirty then Change() end
            if lesson.query then
                SetQuery(lesson.query)
                searchField:SetText(lesson.query)
            end
        else
            Load(first or service.contextModel:List()[1] or NewBinding(),rememberedContext)
        end
        RefreshRows(); RefreshSaved(); RefreshCatalog()
        local problems=service.contextModel:GetQuarantine()
        if table.getn(problems)>0 then
            Status(T('hotbuild.problems.summary',table.getn(problems),problems[1].reason),true)
        end
    end)
    if not ok then frame:Destroy(); error(err) end
    return frame
end

