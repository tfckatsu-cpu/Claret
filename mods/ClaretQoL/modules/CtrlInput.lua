local MOVE_ORDER='RULEUCC_Move'
local CONTROLLED_SELECTORS={
    select_gunships=true,
    select_fighters=true,
    select_gunships_screen=true,
    select_fighters_screen=true,
    select_bombers_screen=true,
}

function Install(reui, canUse, hasHotbuild)
    local commands=import('/lua/ui/game/commandmode.lua')
    local selection=import('/lua/ui/game/gamemain.lua').ObserveSelection
    local issuedMove
    local queuedMove
    local issuingOther=0
    local selecting
    local generation=0
    local recentSelection
    local pending
    local observerKey='ClaretQoL.CtrlMove'
    local function ScheduleMove(ticket, issued, changed)
        local candidate={ticket=ticket, issued=issued, changed=changed}
        pending=candidate
        ForkThread(function()
            WaitFrames(1)
            if pending~=candidate then return end
            pending=nil
            if ticket~=generation or not canUse() or not IsKeyDown('Control') or commands.GetCommandMode()[1] then
                return
            end
            local current=GetSelectedUnits() or {}
            if table.getn(current)==0 or not (candidate.issued or candidate.changed) then return end
            commands.StartCommandMode('order',{name=MOVE_ORDER})
        end)
    end

    commands.AddStartBehavior(function()
        generation=generation+1
        queuedMove=nil
        recentSelection=nil
        pending=nil
    end)

    local function OnSelectionChanged(info)
        if not canUse() or not IsKeyDown('Control') or not info then return end
        local added=info.added or {}
        local removed=info.removed or {}
        if table.getn(added)==0 and table.getn(removed)==0 then return end
        if pending then pending.changed=true end
        local mode=commands.GetCommandMode()
        if mode[1]=='order' and mode[2] and mode[2].name==MOVE_ORDER then
            local data=mode[2]
            local signal={data=data}
            recentSelection=signal
            ForkThread(function()
                WaitFrames(1)
                if recentSelection==signal then recentSelection=nil end
            end)
        end
    end

    local function Activate()
        selection:AddObserver(OnSelectionChanged,observerKey)
    end

    reui.Core.Hook('/lua/ui/game/commandmode.lua','OnCommandIssued',function(original)
        return function(command)
            local other=command.CommandType and command.CommandType~='Move' and command.CommandType~='None'
            if other then
                issuingOther=issuingOther+1
                queuedMove=nil
            end
            if pending and command.CommandType and command.CommandType~='None' then
                generation=generation+1
                pending=nil
            end
            if canUse() and command.CommandType=='Move' then
                local mode=commands.GetCommandMode()
                if mode[1]=='order' and mode[2] and mode[2].name==MOVE_ORDER then
                    issuedMove=mode[2]
                    -- FAF ends a queued order on its command-mode beat after Shift is released.
                    if not command.Clear and IsKeyDown('Shift') then queuedMove=issuedMove end
                end
            end
            local result
            if other then
                local ok
                ok,result=pcall(original,command)
                issuingOther=issuingOther-1
                if not ok then error(result,0) end
            else
                result=original(command)
            end
            issuedMove=nil
            return result
        end
    end)

    commands.AddEndBehavior(function(mode,data)
        if not mode then return end
        generation=generation+1
        local ticket=generation
        local completedMove=(issuedMove and issuedMove==data)
            or (queuedMove and queuedMove==data and data.isCancel and not IsKeyDown('Shift') and not IsKeyDown('Escape'))
        issuedMove=nil
        queuedMove=nil
        if issuingOther>0 then recentSelection=nil; return end
        if selecting and mode=='order' and data==selecting.data then
            if not data.claretHotbuildReplacingMove then
                if not data.isCancel and not completedMove then selecting.ticket=ticket end
                local changed=recentSelection and recentSelection.data==data
                recentSelection=nil
                if canUse() and IsKeyDown('Control') then ScheduleMove(ticket,completedMove,changed) end
            end
            return
        end
        local changed=recentSelection and recentSelection.data==data
        recentSelection=nil
        if mode~='order' or not data or data.name~=MOVE_ORDER or data.claretHotbuildReplacingMove
            or not canUse() or not IsKeyDown('Control') then
            return
        end
        ScheduleMove(ticket,completedMove,changed)
    end)

    if hasHotbuild then
        reui.Core.Hook('/mods/ClaretHotbuild/modules/ContextActions.lua','Execute',function(original)
            return function(action,context,id)
                if not action or not CONTROLLED_SELECTORS[action.id] or not context or not context.keyboardAction
                    or selecting or not canUse() or not IsKeyDown('Control') then
                    return original(action,context,id)
                end
                local mode=commands.GetCommandMode()
                local data=mode[2]
                if mode[1]~='order' or not data or data.name~=MOVE_ORDER then return original(action,context,id) end
                local before=GetSelectedUnits() or {}
                local size=table.getn(before)
                if size==0 then return original(action,context,id) end
                local units={}
                for _,unit in ipairs(before) do units[unit]=true end
                local attempt={data=data}
                selecting=attempt
                local ok,result,message=pcall(original,action,context,id)
                selecting=nil
                if not ok then error(result) end
                if result and attempt.ticket and attempt.ticket==generation and not commands.GetCommandMode()[1] then
                    local after=GetSelectedUnits() or {}
                    local changed=table.getn(after)~=size
                    if not changed then
                        for _,unit in ipairs(after) do if not units[unit] then changed=true; break end end
                    end
                    -- Restore before returning so a later cancel or new order
                    -- can act on the cursor normally.
                    if changed and table.getn(after)>0 and canUse() and IsKeyDown('Control') then
                        commands.StartCommandMode('order',{name=MOVE_ORDER})
                    end
                end
                return result,message
            end
        end)
    end

    return function()
        issuedMove=nil
        queuedMove=nil
        recentSelection=nil
        pending=nil
        generation=generation+1
        selection:AddObserver(nil,observerKey)
    end, Activate
end
