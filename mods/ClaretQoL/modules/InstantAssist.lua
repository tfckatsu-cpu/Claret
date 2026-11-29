-- Best-effort UI-side guard: the simulation callback is not tied to an order.
function Install(reui, canUse)
    local generation = 0
    local function Valid(unit)
        return unit and not unit:IsDead()
    end
    local function TargetAllowed(target)
        if not Valid(target) or not target:IsInCategory('STRUCTURE') then return false end
        return target:GetFractionComplete() < 1 or target:IsInCategory('FACTORY')
    end
    local function InRange(target, unit)
        local targetPhysics = target:GetBlueprint().Physics or {}
        local targetSize = math.max(targetPhysics.SkirtSizeX or 1, targetPhysics.SkirtSizeZ or 1)
        local bp = unit:GetBlueprint()
        local foot = bp.Footprint or {}
        local economy = bp.Economy or {}
        local radius = (economy.MaxBuildDistance or 5)
            + math.max(foot.SizeX or 0, foot.SizeZ or 0) + targetSize
        return VDist3(target:GetPosition(), unit:GetPosition()) < radius
    end
    local function Candidates(target, units)
        local result = {}
        local army = GetFocusArmy()
        for _, unit in ipairs(units or {}) do
            if Valid(unit) and unit:GetArmy() == army
                and EntityCategoryContains(categories.ENGINEER, unit)
                and InRange(target, unit) then
                table.insert(result, unit)
            end
        end
        return result
    end

    reui.Core.Hook('/lua/ui/game/commandmode.lua', 'OnCommandIssued', function(original)
        return function(command)
            local kind = command and command.CommandType
            -- FAF 3841 can follow an entity Guard with an empty Guard notification.
            -- With neither recipients nor an entity it cannot replace the pending assist.
            if kind == 'Guard' and command.Clear and command.Target and not command.Target.EntityId
                and command.Units and table.getn(command.Units) == 0 then
                return original(command)
            end
            generation = generation + 1
            local ticket = generation
            local result = original(command)
            if not canUse() or not command or not command.Clear
                or (kind ~= 'Guard' and kind ~= 'Repair')
                or not command.Target or not command.Target.EntityId or not command.Units then
                return result
            end
            local id = command.Target.EntityId
            local target = GetUnitById(id)
            if not TargetAllowed(target) then return result end
            local units = Candidates(target, command.Units)
            if table.getn(units) == 0 then return result end
            ForkThread(function()
                WaitTicks(1)
                if ticket ~= generation or not canUse() then return end
                target = GetUnitById(id)
                if not TargetAllowed(target) then return end
                units = Candidates(target, units)
                if table.getn(units) == 0 then return end
                reui.Units.HiddenSelect(function()
                    local ok, message = pcall(function()
                        SelectUnits(units)
                        if ticket ~= generation or not canUse() then return end
                        local selected = GetSelectedUnits() or {}
                        if table.getn(selected) ~= table.getn(units) then return end
                        local expected = {}
                        for _, unit in ipairs(units) do expected[unit] = true end
                        for _, unit in ipairs(selected) do
                            if not expected[unit] then return end
                            expected[unit] = nil
                        end
                        SimCallback({Func='AbortNavigation', Args={}}, true)
                    end)
                    if not ok then WARN('[ClaretQoL] Instant Assist: ' .. tostring(message)) end
                end)
            end)
            return result
        end
    end)
    return function() generation = generation + 1 end
end
