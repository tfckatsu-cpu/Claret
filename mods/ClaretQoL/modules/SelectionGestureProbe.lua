-- Local, explicit diagnostic only; not imported by the mod. Do not ship.
-- UI_Lua import('/mods/ClaretQoL/modules/SelectionGestureProbe.lua').Arm()
-- UI_Lua import('/mods/ClaretQoL/modules/SelectionGestureProbe.lua').ArmDomain()
-- For ArmDomain, drag without modifiers, scroll twice while holding left,
-- then release. All events, including wheel input, go to the original handler.
-- UI_Lua import('/mods/ClaretQoL/modules/SelectionGestureProbe.lua').ArmWheel()
-- ArmWheel alone consumes wheel input during one plain drag. Scroll once
-- more after releasing left to measure ordinary zoom through the same view.
local used = false
local key = 'ClaretQoLBuilderGestureProbe'
local limit = 12
local deadline = 20

local function TargetZoom(view)
    local ok, value = pcall(function() return GetCamera(view._cameraName):GetTargetZoom() end)
    if ok and type(value) == 'number' then return tostring(value) end
    return '?'
end

local function Offset(start, finish)
    if type(start) == 'number' and type(finish) == 'number' and start == start and finish == finish then
        return finish - start
    end
    return '?'
end

local function Direction(dx)
    if type(dx) == 'number' and dx ~= 0 then return dx > 0 and 'ltr' or 'rtl' end
end

local function ScreenX()
    local ok, x = pcall(function() return GetMouseScreenPos()[1] end)
    if ok then return x end
end

local function SelectedCount()
    local ok, units = pcall(function() return GetSelectedUnits() end)
    if not ok then return '?' end
    if type(units) == 'table' then return tostring(table.getn(units)) end
    return tostring(units)
end

local function PlainLeft(m)
    return m and m.Left and not (m.Right or m.Middle or m.Shift or m.Ctrl or m.Alt)
end

local function Start(domain, intercept)
    if used then return false end
    used = true
    local tag = domain and '[Claret][domain-gesture] ' or '[Claret][builder-gesture] '
    if intercept then tag = '[Claret][wheel-gesture] ' end
    local drag = domain and {moves=0, wheels=0}
    local world, view, owner, observable, original, wrapper
    local active, observed = true, false
    local phase, button = 'idle', nil
    local handlerDepth = 0
    local rows = {}

    local function Close(reason, ownerDying)
        if not active then return end
        active = false
        if observable then
            pcall(function() observable:AddObserver(nil, key) end)
        end
        if wrapper then
            pcall(function()
                if not IsDestroyed(view) and view.HandleEvent == wrapper then view.HandleEvent = original end
            end)
        end
        if owner and not ownerDying then
            pcall(function() if not IsDestroyed(owner) then owner:Destroy() end end)
        end
        local summary = ''
        if drag then
            summary = ' moves=' .. drag.moves .. ' lastMoveDx=' .. Offset(drag.x, drag.lastX)
                .. ' heldWheels=' .. drag.wheels .. ' zoom=' .. (drag.zoom or '?') .. '->' .. (drag.finalZoom or '?')
                .. ' selected=' .. (drag.initialCount or '?') .. '->' .. (drag.finalCount or '?')
            if intercept then
                summary = summary .. ' releaseZoom=' .. (drag.releaseZoom or '?')
                    .. ' controlZoom=' .. (drag.controlZoom or '?')
            elseif reason == 'complete' then
                if not drag.direction then reason = 'no-horizontal-drag'
                elseif drag.wheels == 0 then reason = 'no-held-wheel' end
            end
        end
        local status = reason == 'complete' and 'observed' or 'inconclusive'
        LOG(tag .. status .. ' ' .. reason .. summary .. ' ' .. table.concat(rows, '; '))
    end

    local function Safe(fn, value)
        if not active then return end
        local ok, marker = pcall(fn, value)
        if ok then return marker end
        pcall(Close, 'probe-failure')
    end

    local function Current()
        if IsDestroyed(view) then Close('view-destroyed')
        elseif not rawequal(world.viewLeft, view) then Close('view-replaced')
        elseif view.HandleEvent ~= wrapper then Close('handler-replaced') end
        return active
    end

    local function Record(message)
        local count = table.getn(rows)
        if count >= limit then Close('record-cap'); return end
        rows[count + 1] = tostring(count + 1) .. ':' .. message
    end

    local function Count(info, name)
        local roster = type(info) == 'table' and rawget(info, name)
        return type(roster) == 'table' and tostring(table.getn(roster)) or '?'
    end

    local function Observe(info)
        if not Current() then return end
        if intercept and phase == 'idle' then return end
        if phase ~= 'idle' then observed = true end
        local boundary = handlerDepth > 0 and '/lua' or '/outside'
        local position = drag and (' screenDx=' .. Offset(drag.screenX, ScreenX())) or ''
        Record('selection@' .. phase .. boundary .. ' +' .. Count(info, 'added') .. ' -' .. Count(info, 'removed') .. position)
    end

    local function Flag(modifiers, name)
        local value = modifiers and modifiers[name]
        if value == true then return '1' end
        if value == false then return '0' end
        return value == nil and '-' or '?'
    end

    local function EndDrag()
        if not intercept then return end
        phase = 'released'
        owner:SetNeedsFrameUpdate(false)
        drag.releaseZoom = TargetZoom(view)
    end

    local function TestWheel(event)
        local m = event.Modifiers
        if type(event.WheelRotation) ~= 'number' or event.WheelRotation == 0 then return end
        if phase == 'released' and not (m and m.Left) and not IsKeyDown(1) then
            phase = 'control'
            drag.controlZoom = TargetZoom(view)
            Record('pass rotation=' .. event.WheelRotation)
            return 'control'
        end
        if (phase ~= 'idle' and phase ~= 'held') or not PlainLeft(m) or not IsKeyDown(1) then return end
        local dx, dy = Offset(drag.x, event.MouseX), Offset(drag.y, event.MouseY)
        if phase == 'idle' then
            -- The native drag can hide motion events. Require displacement
            -- at the wheel event itself, not just a held left button.
            if not ((type(dx) == 'number' and math.abs(dx) >= 12)
                or (type(dy) == 'number' and math.abs(dy) >= 12)) then return end
            phase, drag.down = 'held', true
            drag.initialCount, drag.zoom = SelectedCount(), TargetZoom(view)
            owner:SetNeedsFrameUpdate(true)
        end
        drag.wheels = drag.wheels + 1
        Record('consume rotation=' .. event.WheelRotation .. ' dx=' .. dx .. ' dy=' .. dy)
        return 'consume'
    end

    local function Before(event)
        if not Current() or not event then return end
        local modifiers = event.Modifiers
        if intercept then
            if event.Type == 'WheelRotation' then return TestWheel(event) end
            if phase == 'idle' then
                -- Ignore preliminary clicks. Arm only on a fresh world press;
                -- capture may belong to the native drag by the first wheel.
                if event.Type == 'ButtonPress' or event.Type == 'ButtonDClick' or event.Type == 'ButtonRelease' then
                    drag.x, drag.y = nil, nil
                    if event.Type == 'ButtonPress' and PlainLeft(modifiers) and not view:IsInputLocked()
                        and not GetInputCapture() and not import('/lua/ui/game/gamemain.lua').gameUIHidden
                        and not import('/lua/ui/game/commandmode.lua').GetCommandMode()[1] then
                        drag.x, drag.y, drag.screenX = event.MouseX, event.MouseY, ScreenX()
                        button = event.KeyCode
                        return 'candidate'
                    end
                end
                return
            elseif phase == 'held' and (event.Type == 'ButtonPress' or event.Type == 'ButtonDClick') then
                Close('interrupted')
                return
            end
        end
        if drag and event.Type == 'MouseMotion' and phase == 'held' then
            -- Bound the trace even when the mouse reports hundreds of samples.
            drag.moves = drag.moves + 1
            drag.lastX = event.MouseX
            return
        elseif drag and event.Type == 'WheelRotation' then
            if phase == 'held' then drag.wheels = drag.wheels + 1 end
            Record('wheel@' .. phase .. ' L=' .. Flag(modifiers, 'Left')
                .. ' rotation=' .. tostring(event.WheelRotation) .. ' delta=' .. tostring(event.WheelDelta)
                .. ' dx=' .. Offset(drag.x, event.MouseX) .. ' screenDx=' .. Offset(drag.screenX, ScreenX()))
            return
        end
        if phase == 'idle' and event.Type == 'ButtonPress' and modifiers
            and modifiers.Left and not (modifiers.Right or modifiers.Middle)
            and ((domain and PlainLeft(modifiers))
                or (not domain and modifiers.Shift)) then
            phase, button = 'press', event.KeyCode
            if drag then
                drag.x, drag.y = event.MouseX, event.MouseY
                drag.screenX = ScreenX()
                drag.zoom = TargetZoom(view)
                drag.initialCount = SelectedCount()
            end
            Record('press-in')
            return 'press'
        elseif phase == 'held' and event.Type == 'ButtonRelease'
            and ((button ~= nil and button == event.KeyCode) or (modifiers and modifiers.Left)) then
            phase = 'release'
            if drag then
                local dx = Offset(drag.x, event.MouseX)
                drag.direction = Direction(dx)
                Record('release-in dir=' .. (drag.direction or '?') .. ' dx=' .. dx .. ' dy=' .. Offset(drag.y, event.MouseY))
            else
                Record('release-in')
            end
            return 'release'
        elseif event.Type == 'ButtonPress' or event.Type == 'ButtonRelease' then
            Record('unmatched-' .. event.Type .. '@' .. phase
                .. ' L=' .. Flag(modifiers, 'Left') .. ' S=' .. Flag(modifiers, 'Shift'))
        end
    end

    local function Complete(reason)
        if not Current() then return end
        if drag then
            drag.finalZoom = TargetZoom(view)
            drag.finalCount = SelectedCount()
        end
        Close(reason or (observed and 'complete' or 'no-visible-notification'))
    end

    local function FinishSoon()
        ForkThread(function()
            WaitFrames(2)
            Safe(Complete)
        end)
    end

    -- Native box drags may skip WorldView motion and release. Independently
    -- sample key 1 only during this probe, and label that boundary separately.
    local function SampleButton()
        if phase ~= 'held' or not Current() then return end
        local ok, down = pcall(IsKeyDown, 1)
        if not ok then
            owner:SetNeedsFrameUpdate(false)
            Record('key1-unavailable')
            return
        end
        if down == true and not drag.down then
            drag.down = true
            Record('key1-down')
        elseif down == false and drag.down then
            local dx = Offset(drag.screenX, ScreenX())
            drag.direction = Direction(dx)
            phase = 'post-key-up'
            Record('key1-up dir=' .. (drag.direction or '?') .. ' screenDx=' .. dx)
            if active then
                if intercept then EndDrag() else FinishSoon() end
            end
        end
    end

    local function After(marker)
        if not Current() then return end
        Record(marker .. '-return')
        if not active then return end
        if marker == 'press' then
            phase = 'held'
            if drag then owner:SetNeedsFrameUpdate(true) end
        elseif marker == 'control' then
            FinishSoon()
        elseif intercept then
            EndDrag()
        else
            phase = 'post-release'
            FinishSoon()
        end
    end

    local ok = pcall(function()
        world = import('/lua/ui/game/worldview.lua')
        view = world.viewLeft
        if not view or IsDestroyed(view) then Close('no-live-left-view'); return end
        original = view.HandleEvent
        if type(original) ~= 'function' then Close('no-handler'); return end
        observable = import('/lua/ui/game/gamemain.lua').ObserveSelection
        local Group = import('/lua/maui/group.lua').Group
        owner = Group(GetFrame(0))
        owner:DisableHitTest()
        if drag then
            owner.OnFrame = function() Safe(SampleButton) end
            owner:SetNeedsFrameUpdate(false)
        end
        local onDestroy = owner.OnDestroy
        owner.OnDestroy = function(self)
            pcall(Close, 'frame-destroyed', true)
            if onDestroy then return onDestroy(self) end
        end
        wrapper = function(self, event)
            if not active then return original(self, event) end
            local marker = Safe(Before, event)
            if not active then return original(self, event) end
            if marker == 'consume' then return true end
            -- The FAF WorldView.HandleEvent ABI has one handled result.
            handlerDepth = handlerDepth + 1
            local forwarded, handled = pcall(original, self, event)
            handlerDepth = handlerDepth - 1
            if not forwarded then
                pcall(Close, 'handler-failure')
                error(handled, 0)
            end
            if marker == 'candidate' then
                if handled then drag.x, drag.y = nil, nil end
            elseif marker then
                Safe(After, marker)
            end
            return handled
        end
        view.HandleEvent = wrapper
        observable:AddObserver(function(info) Safe(Observe, info) end, key)
        ForkThread(function()
            WaitSeconds(deadline)
            Safe(Complete, 'timeout')
        end)
        if intercept then
            LOG(tag .. 'armed: scroll inside a plain left drag, release, scroll again')
        else
            LOG(tag .. (domain and 'armed v2: plain left drag with wheel and key sample' or 'armed for one left Shift drag'))
        end
    end)
    if not ok then pcall(Close, 'arm-failure') end
    return active
end

function Arm()
    return Start(false)
end

function ArmDomain()
    return Start(true)
end

function ArmWheel()
    return Start(true, true)
end

-- Compare repeated native drags without replacing selection handlers.
-- UI_Lua import('/mods/ClaretQoL/modules/SelectionGestureProbe.lua').CheckBox()
function CheckBox()
    if used then return false end
    used = true
    local game = import('/lua/ui/game/gamemain.lua')
    local commands = import('/lua/ui/game/commandmode.lua')
    local method = ReUI.Options.Mods.ClaretQoL.selectionBoxMethod
    local world = import('/lua/ui/game/worldview.lua')
    local view = world.viewLeft
    local original, wrapper = view.HandleEvent
    local active, n, current = true, 0
    local function Log(text) LOG('[Claret][box-check] ' .. text) end
    local function Close()
        if not active then return end
        active = false
        game.ObserveSelection:AddObserver(nil, key)
        if not IsDestroyed(view) and view.HandleEvent == wrapper then view.HandleEvent = original end
        Log('end presses=' .. n)
    end
    local function ObservePress(event, handled)
        if event.Type ~= 'ButtonPress' and event.Type ~= 'ButtonDClick' then return end
        current = nil
        if not PlainLeft(event.Modifiers) then return end
        if n >= 10 then Close(); return end
        n = n + 1
        current = {id=n, x=event.MouseX, screen=ScreenX(), previews=0}
        Log(n .. ' ' .. event.Type .. ' x=' .. tostring(current.x) .. ' handled=' .. tostring(handled)
            .. ' locked=' .. tostring(view:IsInputLocked()) .. ' capture=' .. tostring(not not GetInputCapture())
            .. ' command=' .. tostring(commands.GetCommandMode()[1]) .. ' menu=' .. tostring(ReUI.ClaretCore.IsMenuOpen()))
    end
    wrapper = function(self, event)
        local handled = original(self, event)
        if active then
            local ok, err = pcall(ObservePress, event, handled)
            if not ok then Close(); Log(tostring(err)) end
        end
        return handled
    end
    view.HandleEvent = wrapper
    local function Describe(info)
        local press = current
        if not press then return end
        if IsKeyDown(1) then press.previews = press.previews + 1; return end
        current = nil
        local units = info.newSelection
        local land, air, naval, dx = 0, 0, 0, 0
        for _, u in ipairs(units or {}) do
            if u:IsInCategory('LAND') then land = land + 1 end
            if u:IsInCategory('AIR') then air = air + 1 end
            if u:IsInCategory('NAVAL') then naval = naval + 1 end
            local p = view:Project(u:GetInterpolatedPosition())
            local x = p and p.x + view.Left() - press.x
            if x and math.abs(x)>math.abs(dx) then dx=x end
        end
        Log(press.id .. ' previews=' .. press.previews .. ' land/air/naval=' .. land .. '/' .. air .. '/' .. naval
            .. ' capture=' .. tostring(not not GetInputCapture()) .. ' command=' .. tostring(commands.GetCommandMode()[1])
            .. ' dx=' .. Offset(press.screen, ScreenX()) .. ' projected=' .. tostring(dx))
        ForkThread(function()
            WaitFrames(2)
            Log(press.id .. ' settled=' .. SelectedCount())
        end)
    end
    game.ObserveSelection:AddObserver(function(info)
        if not active then return end
        local ok, err = pcall(Describe, info)
        if not ok then Log(tostring(err)) end
    end, key)
    ForkThread(function()
        WaitSeconds(30)
        Close()
    end)
    Log('series method=' .. tostring(method:Get()))
    return true
end
