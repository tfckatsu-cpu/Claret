local function T(key,a,b,c)
    return ReUI.ClaretCore.Localization.Text('hotbuild.backup.'..key,a,b,c)
end

function Open(env,Button)
    env.CloseDialog()
    env.ShowKeyTooltip(nil)
    local state,frame,L,C=env.uiState,env.frame,env.L,env.C
    local Text,Panel,service=env.Text,env.Panel,env.service
    local box=env.Controls.KeyboardDialog(env,'hotbuild.backup.title',532,false)
    local function Live() return state.dialog==box and not IsDestroyed(box) end
    Text(box,'hotbuild.backup.scope',24,56,16)
    Text(box,'hotbuild.backup.mods',24,84,15,C.muted)
    Text(box,'hotbuild.backup.save',24,116,15,C.warning)
    local copied=Text(box,'',280,164,15)
    Button(box,'hotbuild.backup.copy',24,156,236,36,function()
        local code,counts=service:BackupCode()
        local ok,result=false,false
        if code then ok,result=pcall(CopyToClipboard,code) end
        copied:SetColor(ok and result and C.success or C.danger)
        if not code then copied:SetText(ReUI.ClaretCore.Localization.Text(counts))
        elseif not ok or not result then copied:SetText(T('copyError'))
        else copied:SetText(T('copied',string.len(code))) end
    end,false,nil,nil,Live)
    Panel(box,24,216,984,2,C.border):DisableHitTest()
    Panel(box,24,240,4,24,C.accent):DisableHitTest()
    Text(box,'hotbuild.backup.paste',36,240,19)
    local input=env.Controls.Field(box,L,env.ratio,24,280,984,
        import('/mods/ClaretHotbuild/modules/BackupCode.lua').MaxLength)
    local summary=Text(box,'',24,332,16)
    local warning=Panel(box,24,372,984,36,C.warningSurface)
    warning:DisableHitTest()
    Text(warning,'hotbuild.backup.warning',12,8,15,C.warning)
    Text(box,'hotbuild.backup.restart',24,420,15,C.muted)
    local prepared,reviewed,apply
    local function Clear()
        prepared,reviewed=nil,nil
        apply:Hide()
        input:SetInvalid(false)
        summary:SetText('')
    end
    local function Status(key)
        summary:SetText(ReUI.ClaretCore.Localization.Text(key))
        summary:SetColor(C.danger)
    end
    Button(box,'hotbuild.backup.check',24,472,208,36,function()
        Clear()
        input:AbandonKeyboardFocus()
        reviewed=input:GetText()
        local why
        prepared,why=service:PreviewRestore(reviewed)
        if not prepared then input:SetInvalid(why=='hotbuild.backup.invalid'); Status(why); return end
        summary:SetColor(C.success)
        summary:SetText(T('counts',prepared.keys,prepared.sets,prepared.buildings)..T('queues',prepared.queues))
        apply:Show()
    end,false,nil,nil,Live)
    Button(box,'hotbuild.backup.clear',244,472,156,36,function()
        input:SetText('')
        Clear()
    end,false,nil,nil,Live)
    Button(box,'hotbuild.common.cancel',864,472,144,36,env.CloseDialog,false,nil,nil,Live)
    apply=Button(box,'hotbuild.backup.restore',588,472,264,36,function()
        if not prepared or input:GetText()~=reviewed then Clear(); Status('hotbuild.transfer.changed'); return end
        local ok,message=prepared:Apply()
        if not ok and not service:RestoreStatus() then Clear(); Status(message); return end
        env.CloseDialog()
        local cover=Panel(frame,0,0,1080,920,C.canvas)
        cover.Depth:Set(function() return frame.Depth()+80 end)
        cover.HandleEvent=function() return true end
        Text(cover,message,24,54,16,C.warning)
    end,true,nil,nil,Live)
    Clear()
    local previous=input.OnTextChanged
    input.OnTextChanged=function(self,value,old)
        if previous then previous(self,value,old) end
        if Live() then Clear() end
    end
    state.dialogEscape=function() env.CloseDialog(); return true end
    env.Escape.PushEscapeHandler(state.dialogEscape)
end
