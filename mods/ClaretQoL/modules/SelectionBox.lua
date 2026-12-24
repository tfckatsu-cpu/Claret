-- Match-local input for Hotbuild's existing selection transaction. Native
-- drags can hide motion and release from WorldView. A wheel event carries
-- a fresh mouse position, but the normal cursor query can stay at the press.
local domains = {[-1]='naval', [1]='air'}

-- Older profiles encoded land priority in the method itself.
function Method(options)
    local method = options.selectionBoxMethod:Get()
    if method == 'priority' then return 'off' end
    return method
end

function LandFirst(options)
    local value = options.selectionBoxLandFirst:Get()
    if value ~= 'legacy' then return value == true end
    local method = options.selectionBoxMethod:Get()
    return method == 'priority' or method == 'wheel' or method == 'direction'
end

local function Domain(unit)
    if unit:IsInCategory('SUBCOMMANDER') or unit:IsInCategory('SACU_BEHAVIOR') then return 'land' end
    if not unit:IsInCategory('MOBILE') then return end
    if unit:IsInCategory('ENGINEER') and not unit:IsInCategory('COMMAND') then return end
    if unit:IsInCategory('LAND') then return 'land' end
    if unit:IsInCategory('NAVAL') then return 'naval' end
    if unit:IsInCategory('AIR') then return 'air' end
end

local function Filter(units, preferred, landFirst)
    if not preferred and not landFirst then return end
    local byUnit, present = {}, {}
    for i, unit in ipairs(units) do
        local domain = Domain(unit)
        if domain then byUnit[i], present[domain] = domain, true end
    end
    local target = preferred
    if not target or not present[target] then
        if not landFirst then return end
        target = present.land and 'land' or present.naval and 'naval' or 'air'
    end
    local result = {}
    for i, unit in ipairs(units) do
        if not byUnit[i] or byUnit[i] == target then table.insert(result, unit) end
    end
    return result
end

local function PlainLeft(m)
    return m and m.Left and not (m.Shift or m.Ctrl or m.Alt or m.Right or m.Middle)
end

local function Coordinate(value)
    return type(value) == 'number' and value - value == 0
end

local DRAG_DISTANCE = 12
local function Moved(dx, dy)
    return math.abs(dx) >= DRAG_DISTANCE or math.abs(dy) >= DRAG_DISTANCE
end

local function IconPosition(cursor, low, high, size)
    local gap = math.floor(size / 2)
    local pos = cursor + gap
    if pos + size > high then pos = cursor - gap - size end
    return math.floor(math.max(low, math.min(high - size, pos)))
end

-- In a native box the enclosed units lie on the dragged side of the press.
-- Use the farthest horizontal point to tolerate an icon straddling the edge.
local function ProjectBox(view, units, gesture)
    local anchorX, anchorY = gesture.x - view.Left(), gesture.y - view.Top()
    local farthest, moved = 0, false
    for _, unit in ipairs(units) do
        local position = unit:GetInterpolatedPosition()
        local point = position and view:Project(position)
        if point and Coordinate(point.x) then
            local dx = point.x - anchorX
            local dy = Coordinate(point.y) and point.y - anchorY or 0
            if Moved(dx, dy) then
                moved = true
                if gesture.method ~= 'direction' then return dx end
            end
            if math.abs(dx) > math.abs(farthest) then farthest = dx end
        end
    end
    if moved then return farthest end
end

local function CreateForView(owner, options, blocked, view, onFailure)
    local option, left = options.selectionBoxMethod, options.selectionBoxLeft
    local world = import('/lua/ui/game/worldview.lua')
    local game = import('/lua/ui/game/gamemain.lua')
    local commands = import('/lua/ui/game/commandmode.lua')
    if not view or IsDestroyed(view) or type(view.HandleEvent) ~= 'function' then return end
    local previous = view.HandleEvent
    local Group = import('/lua/maui/group.lua').Group
    local driver = Group(owner)
    local alive, drag, icon, wrapper = true
    local edges, top = {}
    local listeners, cleanupOk = {}, true

    -- FAF-RE sends motion and release straight to the native dragger. MAUI
    -- still hit-tests first and delivers hover transitions at the event's
    -- actual coordinates. Leave the press and click tolerance in WorldView:
    -- replacing the hovered control here can clear the native click target.
    -- Only alternate layers after the pointer crosses the drag threshold.
    local function Track(self, event)
        if not drag or not alive then return false end
        if event.Type ~= 'MouseEnter' and event.Type ~= 'MouseExit' then return false end
        if Coordinate(event.MouseX) and Coordinate(event.MouseY) then
            drag.endX, drag.endY = event.MouseX, event.MouseY
        end
        if event.Type == 'MouseEnter' then
            if self == top then top:DisableHitTest() else top:EnableHitTest() end
        end
        return true
    end

    local function Sensor(group, x1, y1, x2, y2, offset)
        if not group then
            group = Group(view)
            group:DisableHitTest()
            group.Depth:Set(function() return view.Depth() + offset end)
            group.HandleEvent = Track
        end
        group.Left:Set(x1)
        group.Top:Set(y1)
        group.Right:Set(x2)
        group.Bottom:Set(y2)
        return group
    end

    local function StartTracking(x, y)
        local l, t, r, b = view.Left(), view.Top(), view.Right(), view.Bottom()
        x, y = math.max(l, math.min(r, x)), math.max(t, math.min(b, y))
        local x1, x2 = math.max(l, x - DRAG_DISTANCE), math.min(r, x + DRAG_DISTANCE)
        local y1, y2 = math.max(t, y - DRAG_DISTANCE), math.min(b, y + DRAG_DISTANCE)
        edges[1] = Sensor(edges[1], l, t, r, y1, 0.125)
        edges[2] = Sensor(edges[2], l, y2, r, b, 0.125)
        edges[3] = Sensor(edges[3], l, y1, x1, y2, 0.125)
        edges[4] = Sensor(edges[4], x2, y1, r, y2, 0.125)
        top = Sensor(top, l, t, r, b, 0.25)
        for _, edge in ipairs(edges) do
            if edge.Right() > edge.Left() and edge.Bottom() > edge.Top() then edge:EnableHitTest() end
        end
    end

    local function StopTracking()
        for _, edge in ipairs(edges) do
            if not IsDestroyed(edge) then edge:DisableHitTest() end
        end
        if top and not IsDestroyed(top) then top:DisableHitTest() end
    end

    local function Clear()
        drag = nil
        StopTracking()
        driver:SetNeedsFrameUpdate(false)
        if icon then icon:Hide() end
    end

    local function Available()
        return alive and world.viewLeft == view and not IsDestroyed(view) and not view:IsHidden()
            and not game.gameUIHidden and not blocked() and not commands.GetCommandMode()[1]
    end

    local function MoveIcon(x, y)
        local size = icon.Width()
        icon.Left:Set(IconPosition(x, view.Left(), view.Right(), size))
        icon.Top:Set(IconPosition(y, view.Top(), view.Bottom(), size))
    end

    local function ShowIcon(x, y)
        local created = not icon
        if created then
            icon = import('/lua/maui/bitmap.lua').Bitmap(driver)
            icon:DisableHitTest()
            icon.Depth:Set(function() return view.Depth() + 100 end)
        end
        if not drag.scrolled then
            local pixels = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
            local size = math.max(1, math.floor(32 * pixels))
            icon.Width:Set(size)
            icon.Height:Set(size)
        end
        MoveIcon(x, y)
        if created then icon:SetTexture('/mods/ClaretQoL/textures/box-wheel.png', 0) end
        -- The fourth tile represents an unfiltered box at the center stop.
        local tile = drag.step == 0 and not drag.landFirst and 3 or drag.step + 1
        local u = tile / 4
        icon:SetUV(u, 0, u + 0.25, 1)
        icon:Show()
    end

    local function Start(event)
        if drag then Clear() end
        if event.Type ~= 'ButtonPress' or not PlainLeft(event.Modifiers) then return end
        local method, landFirst = Method(options), LandFirst(options)
        if method ~= 'wheel' and method ~= 'direction' and not (method == 'off' and landFirst) then return end
        if not Available() or view:IsInputLocked() or GetInputCapture()
            or not Coordinate(event.MouseX) or not Coordinate(event.MouseY) then return end
        local pos = GetMouseScreenPos()
        drag = {method=method, landFirst=landFirst, army=GetFocusArmy(), x=event.MouseX, y=event.MouseY,
            screenX=pos and Coordinate(pos[1]) and pos[1] or event.MouseX,
            screenY=pos and Coordinate(pos[2]) and pos[2] or event.MouseY, travel=0, step=0}
        if method == 'direction' then drag.left = left:Get() end
        if landFirst then
            local info = GetRolloverInfo()
            drag.clicked = info and info.userUnit ~= nil
            StartTracking(drag.x, drag.y)
        end
        driver:SetNeedsFrameUpdate(true)
    end

    local function Wheel(event)
        if not PlainLeft(event.Modifiers) or not IsKeyDown(1) or not Available()
            or drag.army ~= GetFocusArmy() then Clear(); return false end
        if drag.method ~= 'wheel' or not Coordinate(event.MouseX) or not Coordinate(event.MouseY)
            or not Coordinate(event.WheelRotation) or event.WheelRotation == 0 then return false end
        if not drag.scrolled and not Moved(event.MouseX - drag.x, event.MouseY - drag.y) then return false end
        local delta = event.WheelDelta
        local steps = Coordinate(delta) and delta > 0 and event.WheelRotation / delta
            or (event.WheelRotation > 0 and 1 or -1)
        -- Clamp the input itself: extra rotation at either stop must not build
        -- up a backlog. High-resolution wheels still need one full detent.
        drag.travel = math.max(-1, math.min(1, drag.travel + steps))
        local changed = math.abs(drag.travel - drag.step) >= 1
        if changed then
            drag.step = drag.travel < 0 and math.ceil(drag.travel) or math.floor(drag.travel)
        end
        if changed or not drag.scrolled then ShowIcon(event.MouseX, event.MouseY)
        else MoveIcon(event.MouseX, event.MouseY) end
        drag.scrolled = true
        drag.released = nil
        return true
    end

    local function Update()
        if not drag then return end
        if not Available() or drag.army ~= GetFocusArmy() then Clear(); return end
        if not IsKeyDown(1) then
            -- A frame can see the button up before the selection callback.
            -- Hide the icon immediately and allow only the current frame to settle.
            if drag.released then Clear()
            else
                drag.released = true
                StopTracking()
                if icon then icon:Hide() end
            end
            return
        end
        drag.released = nil
        if drag.scrolled then
            local pos = GetMouseScreenPos()
            if pos and Coordinate(pos[1]) and Coordinate(pos[2])
                and (pos[1] ~= drag.screenX or pos[2] ~= drag.screenY) then
                MoveIcon(pos[1], pos[2])
            end
        end
    end

    local function ReadEnd(current)
        if current.endX then
            local dx, dy = current.endX - current.x, current.endY - current.y
            if Moved(dx, dy) then current.dx, current.dy = dx, dy end
            return
        end
        local pos = GetMouseScreenPos()
        if pos and Coordinate(pos[1]) and Coordinate(pos[2]) then
            local dx, dy = pos[1] - current.screenX, pos[2] - current.screenY
            if Moved(dx, dy) then current.dx, current.dy = dx, dy end
        end
    end

    local function Take()
        local current = drag
        if not current then return end
        -- Intermediate callbacks are optional and can belong to other UI.
        -- Only a plain press followed by a button-up selection may qualify.
        if IsKeyDown(1) then return end
        Clear()
        if not Available() or current.army ~= GetFocusArmy()
            or IsKeyDown(16) or IsKeyDown(17) or IsKeyDown(18) then return end
        if current.method == 'wheel' and current.step == 0 and not current.landFirst then return end
        ReadEnd(current)
        if current.clicked and not current.dx and not current.scrolled then return end
        return current
    end

    -- Native box priority can drop engineers before the Lua selection event.
    -- Only recover SACUs when both corners are known, never from ProjectBox's
    -- direction estimate. Scan synced IDs once per eligible release.
    local function NeedsEnd(gesture, candidate)
        if gesture.landFirst and gesture.step == 0 and not gesture.endX and not gesture.dx and not gesture.scrolled then
            -- A cursor movement after a click must not manufacture a box.
            return ProjectBox(view, candidate, gesture) ~= nil
        end
        return false
    end

    local reports, known = 0, {}
    local function ReportBox(gesture, found, added, native, idle, synced)
        if reports >= 5 then return end
        reports = reports + 1
        LOG('[ClaretQoL] SACU box hover=' .. tostring(gesture.endX ~= nil) .. ' retry=' .. tostring(gesture.retryEnd)
            .. ' dx=' .. tostring(gesture.dx) .. ' dy=' .. tostring(gesture.dy)
            .. ' native=' .. tostring(native) .. ' idle=' .. tostring(idle) .. ' synced=' .. tostring(synced)
            .. ' available=' .. tostring(found) .. ' inside=' .. tostring(added))
    end

    local function MissingSACUs(gesture, candidate)
        if gesture.retryEnd and not drag and not IsKeyDown(1) then ReadEnd(gesture) end
        if not gesture.landFirst or gesture.step ~= 0
            or not Available() or Method(options) ~= gesture.method or not LandFirst(options) then return end
        if not gesture.dy or gesture.dy == 0 or gesture.dx == 0 then
            ReportBox(gesture, 'unknown', 0)
            return
        end
        if gesture.method == 'direction' and gesture.dx < 0 then return end
        local x, y = gesture.x - view.Left(), gesture.y - view.Top()
        local x2, y2 = x + gesture.dx, y + gesture.dy
        local seen, extra, found, native = {}, {}, 0, 0
        local roster = {}
        local function Remember(u)
            if u and not IsDestroyed(u) and not u:IsDead() and u:GetArmy() == gesture.army
                and (u:IsInCategory('SUBCOMMANDER') or u:IsInCategory('SACU_BEHAVIOR'))
                and u:GetFractionComplete() >= 1 then
                roster[u:GetEntityId()] = u
                return true
            end
        end
        for _, u in ipairs(candidate) do
            seen[u] = true
            if Remember(u) then native = native + 1 end
        end
        -- UnitData only contains synced fields. FAF's avatar panel also
        -- discovers SACUs through the engine's idle engineer list. Keep the
        -- same live handles while they work, never a recycled entity ID.
        for id, u in pairs(known) do
            if GetUnitById(id) == u then Remember(u) end
        end
        local idle, synced = 0, 0
        for _, u in ipairs(GetIdleEngineers() or {}) do
            if Remember(u) then idle = idle + 1 end
        end
        for key, data in pairs(UnitData) do
            local id = tonumber(key)
            if id and type(data) == 'table' and Remember(GetUnitById(id)) then synced = synced + 1 end
        end
        known = roster
        for _, u in pairs(roster) do
            if not seen[u] then
                found = found + 1
                local p = view:Project(u:GetInterpolatedPosition())
                if p and Coordinate(p.x) and Coordinate(p.y)
                    and p.x >= math.min(x, x2) and p.x <= math.max(x, x2)
                    and p.y >= math.min(y, y2) and p.y <= math.max(y, y2) then
                    table.insert(extra, u)
                end
            end
        end
        ReportBox(gesture, found, table.getn(extra), native, idle, synced)
        return extra
    end

    local function Apply(units, gesture)
        if not Available() or Method(options) ~= gesture.method or LandFirst(options) ~= gesture.landFirst then return end
        local domain = domains[gesture.step]
        if not gesture.scrolled then
            local dx = gesture.dx or ProjectBox(view, units, gesture)
            if not dx then return end
            if gesture.method == 'direction' and dx < 0 then
                if left:Get() ~= gesture.left then return end
                domain = gesture.left == 'naval' and 'naval' or 'air'
            end
        end
        return Filter(units, domain, gesture.landFirst)
    end

    local function ClearDirection()
        if drag and drag.method == 'direction' then Clear() end
    end
    local function Cleanup(ok, err)
        if not ok then
            cleanupOk = false
            WARN('[ClaretQoL] Box selection cleanup: ' .. tostring(err))
        end
    end
    local function Listen(signal, callback)
        -- Record the attempted registration before calling the external signal:
        -- an Add implementation can install a listener and then raise.
        table.insert(listeners, {signal=signal, callback=callback})
        signal:Add(callback)
    end
    local function Detach()
        if not alive then return cleanupOk end
        alive, drag = false, nil
        for _, edge in ipairs(edges) do
            Cleanup(pcall(function() if not IsDestroyed(edge) then edge:Destroy() end end))
        end
        Cleanup(pcall(function() if top and not IsDestroyed(top) then top:Destroy() end end))
        Cleanup(pcall(function()
            if not IsDestroyed(view) and view.HandleEvent == wrapper then view.HandleEvent = previous end
        end))
        for _, item in ipairs(listeners) do
            Cleanup(pcall(function() item.signal:Remove(item.callback) end))
        end
        listeners = {}
        return cleanupOk
    end
    local function Destroy()
        if not IsDestroyed(driver) then Cleanup(pcall(driver.Destroy,driver)) end
        return Detach()
    end
    local function Fail(err)
        WARN('[ClaretQoL] Box selection disabled: ' .. tostring(err))
        Destroy()
        onFailure()
    end
    local onDestroy = driver.OnDestroy
    driver.OnDestroy = function(self)
        Detach()
        if onDestroy then onDestroy(self) end
    end
    driver.OnFrame = function()
        local ok, err = pcall(Update)
        if not ok then Fail(err) end
    end
    wrapper = function(self, event)
        if not alive then return previous(self, event) end
        local kind = event.Type
        if drag and kind == 'WheelRotation' then
            local ok, used = pcall(Wheel, event)
            if not ok then Fail(used)
            elseif used then return true end
        end
        local handled = previous(self, event)
        if alive and (kind == 'ButtonPress' or kind == 'ButtonDClick') then
            if handled then
                if drag then Clear() end
            else
                local ok, err = pcall(Start, event)
                if not ok then Fail(err) end
            end
        end
        return handled
    end
    local installed, err = pcall(function()
        driver:DisableHitTest()
        driver:SetNeedsFrameUpdate(false)
        Listen(option.OnChanged, Clear)
        Listen(options.selectionBoxLandFirst.OnChanged, Clear)
        Listen(left.OnChanged, ClearDirection)
        view.HandleEvent = wrapper
    end)
    if not installed then
        Destroy()
        error(err, 0)
    end
    return {Take=Take, Apply=Apply, NeedsEnd=NeedsEnd, MissingSACUs=MissingSACUs, Destroy=Destroy}
end


-- Keep the optional selection host alive across the stock split/unsplit
-- factory. A child owns one primary view only; no idle frame polling.
function Create(owner, options, blocked)
    local world = import('/lua/ui/game/worldview.lua')
    local previousFactory = world.CreateMainWorldView
    local alive, controller, boundView, lease = true
    local factoryDepth = 0
    local waitForFactory = false
    local factoryHook

    local function Retire()
        local old = controller
        controller, boundView, lease = nil, nil, nil
        if old then
            local ok, result = pcall(old.Destroy)
            if not ok or result == false then WARN('[ClaretQoL] Box selection teardown incomplete: ' .. tostring(result)) end
            return ok and result ~= false
        end
        return true
    end

    local function Destroy()
        if not alive then return end
        alive = false
        if factoryHook and world.CreateMainWorldView == factoryHook then
            world.CreateMainWorldView = previousFactory
        end
        Retire()
    end

    local function Rebind()
        if not alive or factoryDepth > 0 or waitForFactory then return end
        if IsDestroyed(owner) then Destroy(); return end
        local target = world.viewLeft
        if not target or IsDestroyed(target) or type(target.HandleEvent) ~= 'function' then target = nil end
        if target == boundView then return end
        if not Retire() then Destroy(); return end
        if target then
            controller = CreateForView(owner, options, blocked, target, Destroy)
            if controller then boundView, lease = target, {} end
        end
    end

    local function SafeRebind()
        local ok, err = pcall(Rebind)
        if not ok then
            WARN('[ClaretQoL] Box selection disabled: ' .. tostring(err))
            Destroy()
        end
    end

    if type(previousFactory) == 'function' then
        factoryHook = function(parent, mapGroup, mapGroupRight)
            if not alive then return previousFactory(parent, mapGroup, mapGroupRight) end
            -- Stock creates and publishes the new view before returning.
            -- Clean up our old lease even if the native factory raises.
            factoryDepth = factoryDepth + 1
            local ok, result = pcall(previousFactory, parent, mapGroup, mapGroupRight)
            factoryDepth = factoryDepth - 1
            if factoryDepth == 0 then
                if ok then
                    waitForFactory = false
                    SafeRebind()
                elseif world.viewLeft ~= boundView or not boundView or IsDestroyed(boundView) then
                    -- A failed stock constructor can publish an incomplete view.
                    -- Do not attach lazily until a later factory completes.
                    waitForFactory = true
                    if not Retire() then Destroy() end
                end
            end
            if not ok then error(result, 0) end
            return result
        end
        world.CreateMainWorldView = factoryHook
    end
    SafeRebind()
    if not alive or (not controller and not factoryHook) then
        Destroy()
        return
    end

    local function Take()
        if factoryDepth > 0 then return end
        SafeRebind()
        if not controller then return end
        local gesture = controller.Take()
        if gesture then gesture.boxLease = lease end
        return gesture
    end

    local function Owns(gesture)
        if factoryDepth > 0 then return false end
        SafeRebind()
        return controller and type(gesture) == 'table' and lease and gesture.boxLease == lease
    end

    return {
        Take=Take,
        NeedsEnd=function(gesture, candidate)
            if Owns(gesture) then return controller.NeedsEnd(gesture, candidate) end
        end,
        MissingSACUs=function(gesture, candidate)
            if Owns(gesture) then return controller.MissingSACUs(gesture, candidate) end
        end,
        Apply=function(units, gesture)
            if Owns(gesture) then return controller.Apply(units, gesture) end
        end,
        Destroy=Destroy,
    }
end
