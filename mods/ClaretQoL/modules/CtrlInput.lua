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
    local issuedMove
    local selecting
    local generation=0
    local function ScheduleMove(selected, ticket)
        local size=table.getn(selected)
        if size==0 then return end
        local units={}
        for _,unit in ipairs(selected) do units[unit]=true end
        ForkThread(function()
            WaitFrames(1)
            if ticket~=generation or not canUse() or not IsKeyDown('Control') or commands.GetCommandMode()[1] then
                return
            end
            local current=GetSelectedUnits() or {}
            if table.getn(current)~=size then return end
            for _,unit in ipairs(current) do if not units[unit] then return end end
            commands.StartCommandMode('order',{name=MOVE_ORDER})
        end)
    end

    commands.AddStartBehavior(function()
        generation=generation+1
    end)

    reui.Core.Hook('/lua/ui/game/commandmode.lua','OnCommandIssued',function(original)
        return function(command)
            if canUse() and command.CommandType=='Move' then
                local mode=commands.GetCommandMode()
                if mode[1]=='order' and mode[2] and mode[2].name==MOVE_ORDER then
                    issuedMove=mode[2]
                end
            end
            return original(command)
        end
    end)

    commands.AddEndBehavior(function(mode,data)
        if not mode then return end
        generation=generation+1
        local ticket=generation
        local completedMove=issuedMove and issuedMove==data
        issuedMove=nil
        if selecting and mode=='order' and data==selecting.data then
            if not data.isCancel and not completedMove and not data.claretHotbuildReplacingMove then
                selecting.ticket=ticket
            end
            return
        end
        if not completedMove or data.claretHotbuildReplacingMove or not canUse() or not IsKeyDown('Control') then
            return
        end
        ScheduleMove(GetSelectedUnits() or {},ticket)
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
        generation=generation+1
    end
end
