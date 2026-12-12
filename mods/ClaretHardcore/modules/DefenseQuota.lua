local Limit = 2
local OrderGrace = 1

local function Owned(unit, army)
    return unit and not unit:IsDead() and unit:GetArmy() == army
end

local function HasPosition(position)
    return position and type(position[1]) == 'number' and type(position[3]) == 'number'
end

local function AtPosition(a, b)
    return HasPosition(a) and HasPosition(b) and math.abs(a[1] - b[1]) <= 0.5 and math.abs(a[3] - b[3]) <= 0.5
end

function Create(scope, army, canPlay, tierOf, traceEnabled)
    local game = import('/lua/ui/game/gamemain.lua')
    local commands = import('/lua/ui/game/commandmode.lua')
    local completed = { 0, 0 }
    local counted = {}
    local orders = {}
    local watching = false
    local listener
    local tick

    local function Publish()
        if listener then listener(completed, Limit) end
    end

    local function Trace(event, order, entity)
        if not (traceEnabled and traceEnabled()) then return end
        LOG(string.format('[ClaretHardcore][quota] %s at %.1fs: T%d %s (%.1f, %.1f) entity=%s builtT1=%d builtT2=%d',
            event, GetGameTimeSeconds(), order.tier, order.blueprint, order.position[1], order.position[3],
            tostring(entity or '-'), completed[1], completed[2]))
    end

    local function FindFoundation(order, candidate)
        if Owned(candidate, army) and candidate:GetBlueprint().BlueprintId == order.blueprint
            and AtPosition(candidate:GetPosition(), order.position) then
            order.foundation = candidate
            order.foundationId = candidate:GetEntityId()
            Trace('foundation', order, order.foundationId)
            return true
        end
        return false
    end

    local function IsQueued(order, builder)
        for _, command in ipairs(builder:GetCommandQueue() or {}) do
            if command.type == 'BuildMobile'
                and (not HasPosition(command.position) or AtPosition(command.position, order.position)) then
                return true
            end
        end
        return false
    end

    local function StillPending(order, now)
        local foundation = order.foundation
        if not foundation then
            local queued = false
            for id, builder in pairs(order.builders) do
                if Owned(builder, army) then
                    if FindFoundation(order, builder:GetFocus()) then break end
                    queued = IsQueued(order, builder) or queued
                else
                    order.builders[id] = nil
                end
            end
            foundation = order.foundation
            if not foundation then
                if queued then order.lastQueued = now end
                if now - order.lastQueued < OrderGrace then return true end
                Trace('order no longer visible', order)
                return false
            end
        end
        if not Owned(foundation, army) then
            Trace('unfinished structure unavailable', order, order.foundationId)
            return false
        end
        if foundation:GetFractionComplete() ~= 1 then return true end
        local id = order.foundationId
        if not counted[id] then
            counted[id] = true
            completed[order.tier] = completed[order.tier] + 1
            Trace('completed', order, id)
            return false, true
        end
        return false
    end

    local function Sample()
        local now = GetSystemTimeSeconds()
        local playing = canPlay()
        local changed = false
        for i = table.getn(orders), 1, -1 do
            local order = orders[i]
            local pending, finished
            if playing then pending, finished = StillPending(order, now) end
            if not pending then table.remove(orders, i) end
            changed = changed or finished
        end
        if changed then Publish() end
        if not next(orders) then
            watching = false
            game.RemoveBeatFunction(tick)
        end
    end
    tick = scope:Guard(Sample)

    local function Watch()
        if watching then return end
        watching = true
        game.AddBeatFunction(tick, true)
    end

    local function ObserveOrder(command)
        local tier = tierOf(command.Blueprint)
        local position = command.Target and command.Target.Position
        if (tier ~= 1 and tier ~= 2) or not HasPosition(position) or not canPlay() then return end
        local builders = {}
        for _, unit in ipairs(command.Units or {}) do
            if Owned(unit, army) then builders[unit:GetEntityId()] = unit end
        end
        if not next(builders) then return end

        local now = GetSystemTimeSeconds()
        for _, order in ipairs(orders) do
            if order.blueprint == command.Blueprint and AtPosition(order.position, position) then
                for id, unit in pairs(builders) do order.builders[id] = unit end
                order.lastQueued = now
                return
            end
        end
        local order = {
            tier = tier, blueprint = command.Blueprint, position = position,
            builders = builders, lastQueued = now,
        }
        table.insert(orders, order)
        Trace('order', order)
        Watch()
    end

    local original = commands.OnCommandIssued
    local observe = scope:Guard(ObserveOrder)
    local function OnCommandIssued(command)
        if command.CommandType == 'BuildMobile' then observe(command) end
        return original(command)
    end
    commands.OnCommandIssued = OnCommandIssued
    scope:Defer(function()
        if commands.OnCommandIssued == OnCommandIssued then commands.OnCommandIssued = original end
        if watching then game.RemoveBeatFunction(tick) end
    end)

    return {
        IsFull = function(tier) return completed[tier] >= Limit end,
        Listen = function(callback)
            listener = callback
            Publish()
        end,
    }
end
