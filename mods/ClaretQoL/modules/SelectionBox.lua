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

-- Generic MAUI events and the native dragger expose different forms of
-- the mouse key. A contradictory explicit code cannot identify a left release.
local function LeftEventCode(event)
    local key, raw = event.KeyCode, event.RawKeyCode
    if key ~= nil and key ~= 1 and key ~= 'LBUTTON' then return false end
    -- Native mouse packets initialise RawKeyCode to zero; only keyboard
    -- packets populate the raw key. Zero is absent evidence, not a conflict.
    if raw == 0 then raw = nil end
    if raw ~= nil and raw ~= 1 then return false end
    if key ~= nil or raw ~= nil then return true end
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
    local inputEpoch = 0
    local edges, top = {}
    local listeners, cleanupOk = {}, true

    -- FAF-RE sends motion and release straight to the native dragger. MAUI
    -- still hit-tests first and delivers hover transitions at the event's
    -- actual coordinates. Leave the press and click tolerance in WorldView:
    -- replacing the hovered control here can clear the native click target.
    -- Only alternate layers after the pointer crosses the drag threshold.
    -- An unpaired hover or a later cursor sample is not a release.
    -- Record a matching source-view release without consuming native input.
    local function CaptureRelease(event, hover)
        if not drag or drag.releaseInvalid or hover and not drag.landFirst then return end
        local m = event.Modifiers
        local good = Coordinate(event.MouseX) and Coordinate(event.MouseY)
            and not (m and (m.Right or m.Middle or m.Shift or m.Ctrl or m.Alt))
        if hover then
            -- A matching native dragger owns ButtonRelease. MAUI hit-tests first,
            -- so the same packet may instead publish an up-state hover immediately
            -- before the synchronous selection event. Never use a later frame.
            if drag.releaseX then return end
            if not good or IsKeyDown(1) then
                if drag.sensorEnd then drag.sensorEnd, drag.sensorInvalid = nil, true end
                return
            end
            if not drag.heldHover or drag.released or drag.sensorInvalid or not m or m.Left then return end
            if drag.sensorEnd and (drag.sensorEnd.x ~= event.MouseX or drag.sensorEnd.y ~= event.MouseY) then
                drag.sensorEnd, drag.sensorInvalid = nil, true
                return
            end
            drag.sensorEnd = {x=event.MouseX, y=event.MouseY, l=view.Left(), t=view.Top(),
                r=view.Right(), b=view.Bottom()}
            return
        end
        local button = LeftEventCode(event)
        -- An explicit contradictory packet supersedes a tentative up-hover;
        -- it must not allow the weaker evidence to recover a missing unit.
        if not good or IsKeyDown(1) or button == false or button == nil and not (m and m.Left)
            or drag.releaseX and (drag.releaseX ~= event.MouseX or drag.releaseY ~= event.MouseY) then
            drag.releaseX, drag.releaseY, drag.sensorEnd = nil, nil, nil
            drag.sensorInvalid, drag.releaseInvalid = true, true
            return
        end
        if not drag.landFirst then return end
        drag.releaseX, drag.releaseY = event.MouseX, event.MouseY
        drag.l, drag.t, drag.r, drag.b = view.Left(), view.Top(), view.Right(), view.Bottom()
    end

    local function Track(self, event)
        if not drag or not alive then return false end
        if event.Type == 'ButtonRelease' then CaptureRelease(event); return false end
        if event.Type ~= 'MouseEnter' and event.Type ~= 'MouseExit' then return false end
        local m = event.Modifiers
        if m and m.Left and IsKeyDown(1) then
            if drag.sensorEnd then drag.sensorEnd, drag.sensorInvalid = nil, true end
            drag.heldHover = true
        else
            CaptureRelease(event, true)
        end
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
        if event.Type ~= 'ButtonPress' or not PlainLeft(event.Modifiers) or LeftEventCode(event) == false then return end
        local method, landFirst = Method(options), LandFirst(options)
        if method ~= 'wheel' and method ~= 'direction' and not (method == 'off' and landFirst) then return end
        if not Available() or view:IsInputLocked() or GetInputCapture()
            or not Coordinate(event.MouseX) or not Coordinate(event.MouseY) then return end
        local pos = GetMouseScreenPos()
        drag = {method=method, landFirst=landFirst, army=GetFocusArmy(), x=event.MouseX, y=event.MouseY,
            epoch=inputEpoch,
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
        -- A second physical press before the pending release was consumed
        -- cannot inherit the first drag, even if it went to another control.
        if drag.released then Clear(); return end
        if drag.scrolled then
            local pos = GetMouseScreenPos()
            if pos and Coordinate(pos[1]) and Coordinate(pos[2])
                and (pos[1] ~= drag.screenX or pos[2] ~= drag.screenY) then
                MoveIcon(pos[1], pos[2])
            end
        end
    end

    local function ReadEnd(current)
        if current.releaseX or current.endX then
            local dx, dy = (current.releaseX or current.endX) - current.x, (current.releaseY or current.endY) - current.y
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
        if current.releaseInvalid then Clear(); return end
        local endPoint = current.sensorEnd
        if not current.releaseX and endPoint and not current.released and not current.sensorInvalid then
            current.releaseX, current.releaseY = endPoint.x, endPoint.y
            current.l, current.t, current.r, current.b = endPoint.l, endPoint.t, endPoint.r, endPoint.b
        end
        Clear()
        if not Available() or current.army ~= GetFocusArmy()
            or IsKeyDown(16) or IsKeyDown(17) or IsKeyDown(18) then return end
        if current.method == 'wheel' and current.step == 0 and not current.landFirst then return end
        ReadEnd(current)
        if current.clicked and not current.dx and not current.scrolled then return end
        return current
    end

    local function InsideRelease(gesture, u)
        local position = u:GetInterpolatedPosition()
        local p = position and view:Project(position)
        if not p or not Coordinate(p.x) or not Coordinate(p.y) then return false end
        local x, y = p.x + gesture.l, p.y + gesture.t
        return x >= gesture.l and x < gesture.r and y >= gesture.t and y < gesture.b
            and x >= math.min(gesture.x, gesture.releaseX) and x <= math.max(gesture.x, gesture.releaseX)
            and y >= math.min(gesture.y, gesture.releaseY) and y <= math.max(gesture.y, gesture.releaseY)
    end

    local function SourceFits(gesture, candidate)
        if gesture.epoch ~= inputEpoch then return false end
        if not gesture.releaseX then return true end -- native-only narrowing, never recovery
        if not gesture.dx or not gesture.dy or gesture.l ~= view.Left() or gesture.t ~= view.Top()
            or gesture.r ~= view.Right() or gesture.b ~= view.Bottom() then return false end
        if not candidate or not candidate[1] then return false end
        for _, u in ipairs(candidate) do if not InsideRelease(gesture, u) then return false end end
        return true
    end

    local function EligibleSACU(u, army)
        return u and not IsDestroyed(u) and not u:IsDead() and u:GetArmy() == army
            and (u:IsInCategory('SUBCOMMANDER') or u:IsInCategory('SACU_BEHAVIOR'))
            and u:GetFractionComplete() >= 1
    end

    local function StockAllows(u)
        if type(UnitData) ~= 'table' then return false end
        local id = u:GetEntityId()
        local a, b = UnitData[id], UnitData[tostring(id)]
        return (a == nil or type(a) == 'table' and not a.LowPriority)
            and (b == nil or type(b) == 'table' and not b.LowPriority)
    end

    local function IsCurrentGesture(gesture, candidate, nativeMembers)
        local function Ready()
            return Available() and not view:IsInputLocked() and not GetInputCapture() and not IsKeyDown(1)
                and gesture.army == GetFocusArmy() and gesture.epoch == inputEpoch
                and Method(options) == gesture.method and LandFirst(options) == gesture.landFirst
        end
        if not Ready() or not SourceFits(gesture, candidate) then return false end
        -- Only recovered additions require the stricter live SACU admission
        -- check. Native survivors retain their own selection policy.
        if nativeMembers then
            for _, u in ipairs(candidate) do
                if not nativeMembers[u] and (not EligibleSACU(u, gesture.army) or not StockAllows(u)) then
                    return false
                end
            end
        end
        -- Projection and metadata queries can enter foreign hooks.
        return Ready()
    end

    local reports, known = 0, {}
    local function ReportBox(gesture, found, added, native, idle, synced)
        if reports >= 5 then return end
        reports = reports + 1
        LOG('[ClaretQoL] SACU box release=' .. tostring(gesture.releaseX ~= nil)
            .. ' dx=' .. tostring(gesture.dx) .. ' dy=' .. tostring(gesture.dy)
            .. ' native=' .. tostring(native) .. ' idle=' .. tostring(idle) .. ' synced=' .. tostring(synced)
            .. ' available=' .. tostring(found) .. ' inside=' .. tostring(added))
    end

    local function MissingSACUsV2(gesture, candidate)
        if not gesture.releaseX or not gesture.landFirst or gesture.step ~= 0
            or not IsCurrentGesture(gesture, candidate) then return end
        if not gesture.dy or gesture.dy == 0 or gesture.dx == 0 then
            ReportBox(gesture, 'unknown', 0)
            return
        end
        if gesture.method == 'direction' and gesture.dx < 0 then return end
        local seen, extra, found, native = {}, {}, 0, 0
        local roster = {}
        local function Remember(u)
            if EligibleSACU(u, gesture.army) then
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
                if StockAllows(u) and InsideRelease(gesture, u) then
                    table.insert(extra, u)
                end
            end
        end
        table.sort(extra, function(a, b) return a:GetEntityId() < b:GetEntityId() end)
        ReportBox(gesture, found, table.getn(extra), native, idle, synced)
        return extra
    end

    local function Apply(units, gesture, native)
        if not IsCurrentGesture(gesture, native or units) then return end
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

    local function Invalidate()
        inputEpoch = inputEpoch + 1
        Clear()
    end
    local function ClearDirection()
        inputEpoch = inputEpoch + 1
        if drag then
            if drag.method == 'direction' then Clear()
            else drag.epoch = inputEpoch end
        end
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
        if kind == 'ButtonPress' or kind == 'ButtonDClick' then inputEpoch = inputEpoch + 1 end
        if drag and kind == 'ButtonRelease' then CaptureRelease(event) end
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
        Listen(option.OnChanged, Invalidate)
        Listen(options.selectionBoxLandFirst.OnChanged, Invalidate)
        Listen(left.OnChanged, ClearDirection)
        view.HandleEvent = wrapper
    end)
    if not installed then
        Destroy()
        error(err, 0)
    end
    return {Take=Take, Apply=Apply, MissingSACUsV2=MissingSACUsV2, IsCurrentGesture=IsCurrentGesture, CancelGesture=Invalidate, Destroy=Destroy}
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
        MissingSACUsV2=function(gesture, candidate)
            if Owns(gesture) then return controller.MissingSACUsV2(gesture, candidate) end
        end,
        IsCurrentGesture=function(gesture, candidate, nativeMembers)
            if Owns(gesture) then return controller.IsCurrentGesture(gesture, candidate, nativeMembers) end
        end,
        Apply=function(units, gesture, native)
            if Owns(gesture) then return controller.Apply(units, gesture, native) end
        end,
        CancelGesture=function()
            if controller then controller.CancelGesture() end
        end,
        Destroy=Destroy,
    }
end
