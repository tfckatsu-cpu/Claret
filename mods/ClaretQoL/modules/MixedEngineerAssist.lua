-- One immediate UI-triggered assist; no engineer discovery or background work.
function Install(reui, enabled)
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
    local function canBuild(unit, blueprint)
        local _, _, available = GetUnitCommandData({unit})
        if not available then error('missing builder categories') end
        return EntityCategoryContains(available, blueprint)
    end
    reui.Core.Hook('/lua/ui/game/commandmode.lua', 'OnCommandIssued', function(original)
        return function(command)
            local captured, senior, assistants
            local ok = pcall(function()
                if not enabled() or not command or command.CommandType ~= 'BuildMobile'
                    or (command.Clear ~= true and command.Clear ~= false)
                    or type(command.Blueprint) ~= 'string'
                    or not command.Target or command.Target.Type ~= 'Position' then return end
                local blueprints = rawget(_G, '__blueprints')
                local bp = blueprints and blueprints[command.Blueprint]
                if not bp or not bp.CategoriesHash or not bp.CategoriesHash.STRUCTURE then return end
                local units = command.Units
                if not sameUnits(units, GetSelectedUnits()) then return end
                captured = {}
                local candidates = {}
                local army = GetFocusArmy()
                local seniorTier = 0
                for _, unit in ipairs(units) do
                    table.insert(captured, unit)
                    if not unit:IsDead() and unit:GetArmy() == army
                        and unit:IsInCategory('ENGINEER') and not unit:IsInCategory('COMMAND') then
                        local unitTier = tier(unit)
                        if unitTier then
                            local buildable = canBuild(unit, command.Blueprint)
                            table.insert(candidates, {unit=unit, tier=unitTier, buildable=buildable})
                            if buildable and unitTier > seniorTier then
                                senior, seniorTier = unit, unitTier
                            end
                        end
                    end
                end
                if not senior then return end
                assistants = {}
                for _, candidate in ipairs(candidates) do
                    if candidate.tier <= seniorTier and not candidate.buildable then
                        table.insert(assistants, candidate.unit)
                    end
                end
                if table.getn(assistants) == 0 then senior = nil end
            end)
            if not ok then senior = nil end
            local result = original(command)
            if not senior then return result end
            pcall(function()
                local army = GetFocusArmy()
                if not enabled() or not sameUnits(command.Units, captured)
                    or not sameUnits(GetSelectedUnits(), captured)
                    or senior:IsDead() or senior:GetArmy() ~= army then return end
                for _, unit in ipairs(assistants) do
                    if unit:IsDead() or unit:GetArmy() ~= army then return end
                end
                reui.Units.HiddenSelect(function()
                    pcall(function()
                        SelectUnits(assistants)
                        if not enabled() or not sameUnits(GetSelectedUnits(), assistants) then return end
                        SimCallback({Func='SelectHighestEngineerAndAssist',
                            Args={TargetId=senior:GetEntityId()}}, true)
                    end)
                end)
            end)
            return result
        end
    end)
end
