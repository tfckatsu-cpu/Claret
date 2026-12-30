-- Hotbuild owns the lock roster, marker queries and lock actions.
local selection = import('/mods/ClaretCore/modules/SelectionService.lua')
local empty = {}

function DelisActive(mods)
    for _, mod in pairs(mods or empty) do
        if type(mod) == 'table' and mod.uid == 'delis-better-selection-control-v6' then return true end
    end
    return false
end

-- Leave an intentionally all-locked selection alone. No engine reads or writes.
local function FilterMixed(selection, isLocked, army)
    local unlocked, hasLocked = {}, false
    for _, unit in ipairs(selection) do
        if isLocked(unit, army) then hasLocked = true
        else table.insert(unlocked, unit) end
    end
    if hasLocked and table.getn(unlocked) > 0 then return unlocked end
end

function Create(config)
    local function Install(service, Valid, FocusReady, CanToggle, SameSelection)
        local locks, alive = {}, true
        local function ArmyLocks(army)
            return FocusReady(army) and locks[army] or empty
        end

        local function Locked(unit, army)
            if IsDestroyed(unit) then return false end
            local id = unit:GetEntityId()
            return ArmyLocks(army)[id] == unit and Valid(unit, army) == id
        end

        function service:Visit(visitor)
            local army = GetFocusArmy()
            local roster = FocusReady(army) and locks[army]
            if not roster then return end
            for id, unit in pairs(roster) do
                if IsDestroyed(unit) or unit:IsDead() or unit:GetArmy() ~= army or unit:GetEntityId() ~= id then
                    roster[id] = nil
                else
                    local actual = GetUnitById(id)
                    if actual == unit then visitor(id, unit)
                    elseif actual then roster[id] = nil end
                    -- No current handle is not proof of death or replacement.
                end
            end
            if not next(roster) then locks[army] = nil end
        end

        function service:SelectLocked()
            if type(config.CanBuildSelection)~='function' then return false end
            local army=GetFocusArmy()
            local roster={}
            self:Visit(function(id,unit) table.insert(roster,unit) end)
            return self:SelectExplicitRoster(army,roster)
        end

        function service:CanFade(id, unit)
            local army = GetFocusArmy()
            return alive and FocusReady(army) and Valid(unit, army) == id
        end

        function service:Toggle()
            if not CanToggle() then return false end
            local army = GetFocusArmy()
            if not FocusReady(army) then return false end
            local ids, unlock = {}, true
            for _, unit in ipairs(GetSelectedUnits() or empty) do
                local id = Valid(unit, army)
                if id then
                    ids[id] = unit
                    if ArmyLocks(army)[id] ~= unit then unlock = false end
                end
            end
            if not next(ids) then return false end
            local roster = locks[army] or {}
            for id, unit in pairs(ids) do roster[id] = not unlock and unit or nil end
            locks[army] = next(roster) and roster or nil
            return true
        end

        function service:ToggleHovered()
            if not CanToggle() or not config.CanHover() then return false end
            local info = GetRolloverInfo()
            local unit = info and info.userUnit
            local army = GetFocusArmy()
            if not FocusReady(army) then return false end
            local id = unit and Valid(unit, army)
            if not id or info.entityId ~= id or info.blueprintId ~= unit:GetUnitId() then return false end
            local roster = locks[army] or {}
            roster[id] = not Locked(unit, army) and unit or nil
            locks[army] = next(roster) and roster or nil
            return true
        end

        local function Mixed(selection)
            return FilterMixed(selection, Locked, GetFocusArmy())
        end

        function service:DoubleClick(view, event)
            if not self:HasLocks() or not CanToggle()
                or not config.CanDoubleClick(view, event) then return false end
            local info = GetRolloverInfo()
            local army = GetFocusArmy()
            local roster = ArmyLocks(army)
            local target = info and roster[info.entityId]
            if not target or info.userUnit ~= target or not Locked(target, army)
                or target:GetUnitId() ~= info.blueprintId then return false end
            local width, height = view.Width(), view.Height()
            local function Inside(unit)
                local position = unit:GetPosition()
                local p = position and view:Project(position)
                return p and p.x >= 0 and p.x < width and p.y >= 0 and p.y < height
            end
            if not Inside(target) then return false end
            local ids = {}
            self:Visit(function(id, unit)
                if unit ~= target and unit:GetUnitId() == info.blueprintId and Inside(unit) then
                    table.insert(ids, id)
                end
            end)
            table.sort(ids)
            local units = { target }
            for _, id in ipairs(ids) do table.insert(units, roster[id]) end
            if not SameSelection(GetSelectedUnits(), units) then
                SelectUnits(units)
            end
            return true
        end

        return {
            HasLocks = function() return next(ArmyLocks(GetFocusArmy())) ~= nil end,
            Locked = Locked,
            Mixed = Mixed,
            Clear = function() alive, locks = false, {} end,
        }
    end
    return selection.Create(config, Install)
end
