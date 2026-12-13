-- Match-local input for Hotbuild's existing selection transaction. Native
-- drags can hide motion and release from WorldView. A wheel event carries
-- a fresh mouse position, but the normal cursor query can stay at the press.
local domains = {'land', 'air', 'naval'}
local icons = {
    land = 'land1_directfire',
    air = 'fighter1_antiair',
    naval = 'ship1_generic',
}
local function Domain(unit)
    if not unit:IsInCategory('MOBILE') then return end
    if unit:IsInCategory('ENGINEER') and not unit:IsInCategory('COMMAND')
        and not unit:IsInCategory('SUBCOMMANDER') then return end
    if unit:IsInCategory('LAND') then return 'land' end
    if unit:IsInCategory('NAVAL') then return 'naval' end
    if unit:IsInCategory('AIR') then return 'air' end
end

local function Filter(units, preferred)
    local byUnit, present = {}, {}
    for i, unit in ipairs(units) do
        local domain = Domain(unit)
        if domain then byUnit[i], present[domain] = domain, true end
    end
    local target = present[preferred] and preferred or present.land and 'land' or present.naval and 'naval' or 'air'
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

function Create(owner, option, blocked)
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
        local offset = icon.Width()
        icon.Left:Set(math.floor(math.max(view.Left(), math.min(view.Right() - offset, x + offset))))
        icon.Top:Set(math.floor(math.max(view.Top(), math.min(view.Bottom() - offset, y + offset))))
    end

    local function ShowIcon(domain, x, y)
        if not icon then
            icon = import('/lua/maui/bitmap.lua').Bitmap(driver)
            icon:DisableHitTest()
            icon.Depth:Set(function() return view.Depth() + 100 end)
        end
        icon:SetTexture('/textures/ui/common/game/strategicicons/icon_' .. icons[domain] .. '_rest.dds', 0)
        local pixels = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
        local size = math.max(1, math.floor(24 * pixels))
        icon.Width:Set(size)
        icon.Height:Set(size)
        MoveIcon(x, y)
        icon:Show()
    end

    local function Start(event)
        if drag then Clear() end
        if event.Type ~= 'ButtonPress' or not PlainLeft(event.Modifiers) then return end
        local method = option:Get()
        if method ~= 'priority' and method ~= 'wheel' and method ~= 'direction' then return end
        if not Available() or view:IsInputLocked() or GetInputCapture()
            or not Coordinate(event.MouseX) or not Coordinate(event.MouseY) then return end
        local pos = GetMouseScreenPos()
        drag = {method=method, army=GetFocusArmy(), x=event.MouseX, y=event.MouseY,
            screenX=pos and Coordinate(pos[1]) and pos[1] or event.MouseX,
            screenY=pos and Coordinate(pos[2]) and pos[2] or event.MouseY, steps=0, domain='land'}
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
        drag.steps = drag.steps + steps
        local whole = drag.steps < 0 and math.ceil(drag.steps) or math.floor(drag.steps)
        drag.domain = domains[1 + math.mod(3 + math.mod(whole, 3), 3)]
        drag.scrolled = true
        drag.released = nil
        ShowIcon(drag.domain, event.MouseX, event.MouseY)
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
            if pos and Coordinate(pos[1]) and Coordinate(pos[2]) then MoveIcon(pos[1], pos[2]) end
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
        if current.scrolled then return current end
        local pos = GetMouseScreenPos()
        if pos and Coordinate(pos[1]) and Coordinate(pos[2]) then
            local dx, dy = pos[1] - current.screenX, pos[2] - current.screenY
            if Moved(dx, dy) then current.dx = dx end
        end
        return current
    end

    local function Apply(units, gesture)
        if not Available() or option:Get() ~= gesture.method then return end
        local domain = gesture.domain
        if not gesture.scrolled then
            local dx = gesture.dx or ProjectBox(view, units, gesture)
            if not dx then return end
            if gesture.method == 'direction' and dx < 0 then domain = 'air' end
        end
        return Filter(units, domain)
    end

    local function Detach()
        if not alive then return end
        alive, drag = false, nil
        if not IsDestroyed(view) and view.HandleEvent == wrapper then view.HandleEvent = previous end
        option.OnChanged:Remove(Clear)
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
    view.HandleEvent = wrapper
    return {Take=Take, Apply=Apply, Destroy=Destroy}
end
