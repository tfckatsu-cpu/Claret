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
    if not unit:IsInCategory('MOBILE') then return end
    if unit:IsInCategory('ENGINEER') and not unit:IsInCategory('COMMAND')
        and not unit:IsInCategory('SUBCOMMANDER') then return end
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

local function Moved(dx, dy)
    return math.abs(dx) >= 12 or math.abs(dy) >= 12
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

function Create(owner, options, blocked)
    local option, left = options.selectionBoxMethod, options.selectionBoxLeft
    local world = import('/lua/ui/game/worldview.lua')
    local game = import('/lua/ui/game/gamemain.lua')
    local commands = import('/lua/ui/game/commandmode.lua')
    local view = world.viewLeft
    if not view or IsDestroyed(view) or type(view.HandleEvent) ~= 'function' then return end
    local previous = view.HandleEvent
    local driver = import('/lua/maui/group.lua').Group(owner)
    driver:DisableHitTest()
    driver:SetNeedsFrameUpdate(false)
    local alive, drag, icon, wrapper = true

    local function Clear()
        drag = nil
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
        if current.scrolled then return current end
        local pos = GetMouseScreenPos()
        if pos and Coordinate(pos[1]) and Coordinate(pos[2]) then
            local dx, dy = pos[1] - current.screenX, pos[2] - current.screenY
            if Moved(dx, dy) then current.dx = dx end
        end
        return current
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
    local function Detach()
        if not alive then return end
        alive, drag = false, nil
        if not IsDestroyed(view) and view.HandleEvent == wrapper then view.HandleEvent = previous end
        option.OnChanged:Remove(Clear)
        options.selectionBoxLandFirst.OnChanged:Remove(Clear)
        left.OnChanged:Remove(ClearDirection)
    end
    local function Destroy()
        if not IsDestroyed(driver) then driver:Destroy() else Detach() end
    end
    local function Fail(err)
        WARN('[ClaretQoL] Box selection disabled: ' .. tostring(err))
        Destroy()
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
    option.OnChanged:Add(Clear)
    options.selectionBoxLandFirst.OnChanged:Add(Clear)
    left.OnChanged:Add(ClearDirection)
    view.HandleEvent = wrapper
    return {Take=Take, Apply=Apply, Destroy=Destroy}
end
