local function T(key, first, second, third)
    local core = ReUI and ReUI.ClaretCore
    local localization=core and core.Localization
    if localization and type(localization.Text)=='function' then return localization.Text(key, first, second, third) end
    return key
end

-- Continuations belong to a particular hotkey and the selection it produced.
-- No background timer: state is checked only when a key is pressed.
local DOUBLE_WINDOW=0.5
function Create(actions)
    local pending
    local quick
    local stopReceipt
    local self={}

    local function Snapshot(selection,exact)
        local ids={}
        for _,unit in ipairs(selection or {}) do
            if unit:IsDead() then return nil end
            local id=unit:GetEntityId()
            if exact and (id==nil or ids[id] and ids[id]~=unit) then return nil end
            ids[id]=exact and unit or true
        end
        return ids
    end

    local function SameSelection(expected, selection, exact)
        if not expected then return false end
        local actual=Snapshot(selection,exact)
        if not actual then return false end
        for id,owner in pairs(expected) do if actual[id]~=owner then return false end end
        for id in pairs(actual) do if not expected[id] then return false end end
        return true
    end

    function self:Clear() pending=nil; quick=nil; stopReceipt=nil end
    function self:ClearQuick() quick=nil; stopReceipt=nil end
    function self:TouchQuick(bindingId)
        -- A reentrant key dispatch is a different action, even on this chord.
        stopReceipt=nil
        if quick and quick.bindingId~=bindingId then quick=nil end
    end

    -- Unlike a selection action, SoftStop owns the original explicit roster.
    -- Keep it provisional while stock temporarily selects each factory; a
    -- genuine conflicting selection notification must retire it, not retarget it.
    function self:BeginStopQuick(context)
        local selected=Snapshot(context.selection,true)
        if not selected or not next(selected) then return nil end
        stopReceipt={selected=selected,army=context.focusArmy}
        return stopReceipt
    end

    function self:FinishStopQuick(receipt,bindingId,action,context,executed)
        if not receipt or receipt~=stopReceipt then return end
        local read,valid,at=pcall(function()
            if not executed or GetFocusArmy()~=receipt.army then return false end
            local selected=GetSelectedUnits()
            return selected==nil or SameSelection(receipt.selected,selected,true),GetSystemTimeSeconds()
        end)
        -- Keep the receipt provisional even during the post-call validation.
        if receipt~=stopReceipt then return end
        stopReceipt=nil
        if not read or not valid then return end
        -- An unavailable post-call read is not proof of a new selection.
        -- The next press must still match every original live unit handle.
        quick={bindingId=bindingId,action=action,army=receipt.army,selected=receipt.selected,
            exact=true,absolute=context.absolute==true,released=true,window=1.5,at=at}
    end

    -- The caller supplies selection changes and either release events or
    -- mapped key actions known to fire once per physical press.
    function self:RememberQuick(bindingId, action, context, keyEventsAreEdges)
        stopReceipt=nil
        local window=tonumber(keyEventsAreEdges)
        if keyEventsAreEdges~=true and (not window or window~=window or window<=0 or window==1/0) then
            quick=nil; return
        end
        local selected=Snapshot(GetSelectedUnits() or {})
        if not action or not selected then quick=nil; return end
        quick={bindingId=bindingId,action=action,army=context.focusArmy,selected=selected,
            absolute=context.absolute==true,resolvedContext=context.resolvedContext,
            legacyUnits=context.legacyUnits,released=keyEventsAreEdges==true,
            window=window or 1.5,at=GetSystemTimeSeconds()}
        if action.id=='priority_exact' then
            quick.blueprint=(GetRolloverInfo() or {}).blueprintId or 'unknown'
            quick.window=1
        end
    end

    function self:ReleaseQuick(bindingId)
        if quick and quick.bindingId==bindingId then quick.released=true end
    end

    function self:SelectionChangedQuick(selection)
        if stopReceipt and not SameSelection(stopReceipt.selected,selection,true) then stopReceipt=nil end
        if quick and not SameSelection(quick.selected,selection,quick.exact) then quick=nil end
    end

    function self:ContinueQuick(bindingId, context, continuationId)
        stopReceipt=nil
        local state=quick
        if not state then return false end
        if state.bindingId~=bindingId or context.isReplay or state.army~=context.focusArmy
            or not SameSelection(state.selected,context.selection,state.exact) then
            if state.exact and quick~=state then return true,false,T('hotbuild.context_repeat.s002') end
            quick=nil; return false
        end
        if not state.released then return true,false,T('hotbuild.context_repeat.s001') end
        local elapsed
        if state.exact then
            -- A destructive repeat needs one last live check, after clock and
            -- capability/selection reads that may have retired the receipt.
            local read,valid,age=pcall(function()
                local seconds=GetSystemTimeSeconds()-(state.at or 0)
                local selected=GetSelectedUnits()
                return selected~=nil and SameSelection(state.selected,selected,true)
                    and GetFocusArmy()==state.army,seconds
            end)
            if not read or not valid then
                if quick==state then quick=nil end
                return true,false,T('hotbuild.context_repeat.s002')
            end
            -- This press is stale even if the roster is back; do not
            -- fall through to a soft order or overwrite a newer receipt.
            if quick~=state then return true,false,T('hotbuild.context_repeat.s002') end
            elapsed=age
        else
            elapsed=GetSystemTimeSeconds()-(state.at or 0)
        end
        if elapsed<0 or elapsed > (state.window or 1.5) then quick=nil; return false end
        if state.blueprint then
            local target=(GetRolloverInfo() or {}).blueprintId or 'unknown'
            if elapsed>=1 or state.blueprint~=target then quick=nil; return false end
            context.priorityRepeat=true
        end
        quick=nil
        pending=nil
        local oldAbsolute,oldResolved,oldLegacy=context.absolute,context.resolvedContext,context.legacyUnits
        context.absolute=state.absolute or nil
        context.resolvedContext=state.resolvedContext
        context.legacyUnits=state.legacyUnits
        local called,result=pcall(actions.Execute,state.action,context,bindingId)
        context.priorityRepeat=nil
        if called and result and state.action.continuation then self:Remember(continuationId or bindingId,state.action,context) end
        context.absolute=oldAbsolute
        context.resolvedContext=oldResolved
        context.legacyUnits=oldLegacy
        if not called then return true,false,'Context action failed: '..tostring(result) end
        return true,result,result and state.action.id or T('hotbuild.context_repeat.s002')
    end

    function self:Remember(bindingId, action, context)
        if not action.continuation then pending=nil; return end
        local selected=GetSelectedUnits() or {}
        if table.getn(selected)==0 then pending=nil; return end
        pending={bindingId=bindingId,action=action,army=context.focusArmy,
            selected=Snapshot(selected),absolute=context.absolute==true,
            at=GetSystemTimeSeconds()}
    end

    function self:Continue(bindingId, context)
        local state=pending
        pending=nil
        if not state or state.bindingId~=bindingId or context.isReplay or state.army~=context.focusArmy
            or not SameSelection(state.selected,context.selection) then return false end
        if state.action.continuation=='double'
            and GetSystemTimeSeconds()-(state.at or 0) > DOUBLE_WINDOW then return false end
        context.isRepeat=true
        context.absolute=state.absolute or nil
        local called,result=pcall(actions.Execute,state.action,context,bindingId)
        context.isRepeat=nil
        if not called then return true,nil,'Context action failed: '..tostring(result) end
        if result and state.action.continuation~='double' then self:Remember(bindingId,state.action,context) end
        return true,result,result and state.action.id or T('hotbuild.context_repeat.s003')
    end
    return self
end
