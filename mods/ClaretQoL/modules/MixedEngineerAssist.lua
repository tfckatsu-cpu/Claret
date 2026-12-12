-- Assist the builder through their queue, using only the player's selection.
function Install(reui, enabled)
    local commands = import('/lua/ui/game/commandmode.lua')
    local gameMain = import('/lua/ui/game/gamemain.lua')
    local pending

    local function sameUnits(first, second)
        if type(first) ~= 'table' or type(second) ~= 'table'
            or table.getn(first) ~= table.getn(second) then return false end
        local seen = {}
        for _, unit in ipairs(first) do
            if not unit or seen[unit] then return false end
            seen[unit] = true
        end
        for _, unit in ipairs(second) do
            if not seen[unit] then return false end
            seen[unit] = nil
        end
        return true
    end
    local function tier(unit)
        if unit:IsInCategory('TECH3') then return 3 end
        if unit:IsInCategory('TECH2') then return 2 end
        if unit:IsInCategory('TECH1') then return 1 end
        return nil
    end
    local function isOwned(unit, army)
        return not unit:IsDead() and unit:GetArmy() == army
    end
    local function canBuildAll(unit, blueprints)
        local _, _, available = GetUnitCommandData({unit})
        if not available then error('missing builder categories') end
        for blueprint in pairs(blueprints) do
            if not EntityCategoryContains(available, blueprint) then return false end
        end
        return true
    end
    local function findAssist(units, blueprints, army)
        local senior, seniorTier = nil, 0
        local candidates = {}
        for _, unit in ipairs(units) do
            if isOwned(unit, army) and unit:IsInCategory('ENGINEER') and not unit:IsInCategory('COMMAND') then
                local unitTier = tier(unit)
                if unitTier then
                    if not canBuildAll(unit, blueprints) then
                        table.insert(candidates, {unit=unit, tier=unitTier})
                    elseif unitTier > seniorTier then
                        senior, seniorTier = unit, unitTier
                    end
                end
            end
        end
        local assistants = {}
        for _, candidate in ipairs(candidates) do
            if candidate.tier <= seniorTier then table.insert(assistants, candidate.unit) end
        end
        if assistants[1] then return senior, assistants end
    end
    local function restoreSelection(saved, assistants)
        local ok, reason = pcall(SelectUnits, saved)
        local current = GetSelectedUnits()
        if sameUnits(current, saved) then return true end
        -- Retry only while the temporary roster is still ours. Never schedule
        -- a later selection write that could undo the player's next click.
        if sameUnits(current, assistants) then
            SelectUnits(saved)
            if sameUnits(GetSelectedUnits(), saved) then return true end
        end
        return false, not ok and reason or 'selection mismatch'
    end
    local function releaseSuppression()
        local released, reason = pcall(gameMain.SetIgnoreSelection, false)
        if not released or reason == false then
            WARN('[ClaretQoL] Mixed assist: selection suppression restore failed: ' .. tostring(reason))
        end
    end
    local function issueAssist(placement, senior, assistants)
        local army = GetFocusArmy()
        local selected = GetSelectedUnits()
        if not senior or not enabled() or army ~= placement.army
            or not sameUnits(selected, placement.units) or not isOwned(senior, army) then return end
        for _, unit in ipairs(assistants) do
            if not isOwned(unit, army) then return end
        end
        -- Keep the live build mode and its Shift-release state intact.
        local acquired, result = pcall(gameMain.SetIgnoreSelection, true)
        if not acquired or result == false then
            -- FAF sets its local flag before forwarding to command mode.
            -- A failure in the second step can leave the first flag set.
            releaseSuppression()
            WARN('[ClaretQoL] Mixed assist: could not suppress selection changes: ' .. tostring(result))
            return
        end
        local issued, issueError = pcall(function()
            SelectUnits(assistants)
            if not enabled() or not sameUnits(GetSelectedUnits(), assistants) then return end
            SimCallback({Func='SelectHighestEngineerAndAssist',
                Args={TargetId=senior:GetEntityId()}}, true)
        end)
        local checked, restored, reason = pcall(restoreSelection, selected, assistants)
        releaseSuppression()
        if not checked or not restored then
            WARN('[ClaretQoL] Mixed assist: selection restore failed: ' .. tostring(checked and reason or restored))
        end
        if not issued then WARN('[ClaretQoL] Mixed assist failed: ' .. tostring(issueError)) end
    end
    local function capture(command)
        if not enabled() then pending = nil; return end
        -- None can be sent by FAF after the last order in a build drag.
        if not command or command.CommandType == 'None'
            or type(command.Units) ~= 'table' or not command.Units[1] then return end
        local previous = pending
        pending = nil
        if command.CommandType ~= 'BuildMobile' or not command.Units[2]
            or (command.Clear ~= true and command.Clear ~= false)
            or type(command.Blueprint) ~= 'string'
            or not command.Target or command.Target.Type ~= 'Position' then return end
        local blueprints = rawget(_G, '__blueprints')
        local bp = blueprints and blueprints[command.Blueprint]
        if not bp or not bp.CategoriesHash or not bp.CategoriesHash.STRUCTURE then return end
        if not sameUnits(command.Units, GetSelectedUnits()) then return end

        local mode = commands.GetCommandMode()
        local army = GetFocusArmy()
        -- Clear on the first order can end the cursor before the rest of the template arrives.
        if previous and not command.Clear and (not mode[1] or mode[2] == previous.mode)
            and previous.army == army and previous.blueprints[command.Blueprint]
            and sameUnits(command.Units, previous.units) then
            pending = previous
            return
        end

        local placement = {units={}, army=army}
        for _, unit in ipairs(command.Units) do table.insert(placement.units, unit) end
        local template = mode[1] == 'build' and GetActiveBuildTemplate()
        if type(template) == 'table' and template[3] then
            local required = {}
            for index = 3, table.getn(template) do
                local entry = template[index]
                if type(entry) ~= 'table' or type(entry[1]) ~= 'string' then return end
                required[entry[1]] = true
            end
            if not required[command.Blueprint] then return end
            placement.mode, placement.blueprints = mode[2], required
            pending = placement
            return placement
        end
        local senior, assistants = findAssist(placement.units, {[command.Blueprint]=true}, army)
        if senior then return placement, senior, assistants end
    end
    reui.Core.Hook('/lua/ui/game/commandmode.lua', 'OnCommandIssued', function(original)
        return function(command)
            local ok, placement, senior, assistants = pcall(capture, command)
            local result = original(command)
            if not ok then pending = nil; return result end
            if not placement then return result end
            if not sameUnits(command.Units, placement.units) then
                if pending == placement then pending = nil end
                return result
            end
            if placement.blueprints then
                -- Let FAF enqueue the entire placement before Guard clears the helpers' queues.
                ForkThread(function()
                    WaitFrames(1)
                    if pending ~= placement then return end
                    pending = nil
                    pcall(function()
                        if not enabled() or GetFocusArmy() ~= placement.army
                            or not sameUnits(GetSelectedUnits(), placement.units) then return end
                        local builder, helpers = findAssist(placement.units, placement.blueprints, placement.army)
                        issueAssist(placement, builder, helpers)
                    end)
                end)
            else
                pcall(issueAssist, placement, senior, assistants)
            end
            return result
        end
    end)
    return function() pending = nil end
end
