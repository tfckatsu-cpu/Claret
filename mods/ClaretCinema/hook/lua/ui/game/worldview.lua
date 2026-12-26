local runtimePath = '/mods/ClaretCinema/modules/Runtime.lua'
local inputHandlers = {}
local middleClickDelay, middleMouseKey = 0.15, 4 -- MiddleMouse in FAF's keyNames.lua.
local pendingMiddle

local function CameraWheel(event)
    local modifiers = event.Modifiers or {}
    if not IsInputLocked() and not modifiers.Left and not modifiers.Right
        and not modifiers.Ctrl and not modifiers.Shift and not modifiers.Alt then
        return import(runtimePath).CameraWheel(event)
    end
end

local function HookCameraInput(view, name)
    if not view or view.HandleEvent == inputHandlers[name] then return end
    local previous = view.HandleEvent
    local minimap = name == 'MiniMap'
    local captured
    local function HandleEvent(self, event)
        if inputHandlers[name] == HandleEvent then
            local kind = event.Type
            local modifiers = event.Modifiers or {}
            if kind == 'WheelRotation' and CameraWheel(event) then return true end
            if kind == 'MouseExit' then captured = nil end
            if captured and kind == 'MouseMotion' and modifiers[captured] then return true end
            if captured and kind == 'ButtonRelease'
                and (modifiers[captured] or not modifiers.Middle and not modifiers.Left and not modifiers.Right) then
                captured = nil
                return true
            end
            if kind == 'ButtonPress' then
                local modified = modifiers.Right or modifiers.Ctrl or modifiers.Shift or modifiers.Alt
                if modifiers.Middle then
                    pendingMiddle = nil
                    if not modifiers.Left and not modifiers.Right and not IsInputLocked() then
                        local deadline = GetSystemTimeSeconds() + middleClickDelay
                        local fly = import(runtimePath).PrepareMiddleClick(self, event, minimap)
                        if fly then
                            pendingMiddle = fly
                            ForkThread(function()
                                -- WaitSeconds can overshoot by several frames on this short delay.
                                -- Only wait for the deadline; sample MiddleMouse once.
                                repeat
                                    WaitFrames(1)
                                until pendingMiddle ~= fly or inputHandlers[name] ~= HandleEvent
                                    or GetSystemTimeSeconds() >= deadline
                                if pendingMiddle ~= fly then return end
                                pendingMiddle = nil
                                if inputHandlers[name] == HandleEvent and not IsInputLocked()
                                    and not IsKeyDown(middleMouseKey) then fly() end
                            end)
                        end
                    end
                    -- FAF needs the real press, motion and release to pan.
                elseif minimap and modifiers.Left and not modified and not IsInputLocked()
                    and import(runtimePath).CameraPointClick(self, event, true) then
                    pendingMiddle = nil
                    captured = 'Left'
                    return true
                end
            end
        end
        return previous(self, event)
    end
    inputHandlers[name] = HandleEvent
    view.HandleEvent = HandleEvent
end

local previousRegister = RegisterWorldView
function RegisterWorldView(view)
    local result = previousRegister(view)
    local name = view._cameraName
    if name == 'WorldCamera' or name == 'MiniMap' then HookCameraInput(view, name) end
    return result
end

local previousUnregister = UnregisterWorldView
function UnregisterWorldView(view)
    local name = view._cameraName
    if name and GetWorldViews()[name] == view then inputHandlers[name] = nil end
    return previousUnregister(view)
end

local previousCreate = CreateMainWorldView
function CreateMainWorldView(parent, mapGroup, mapGroupRight)
    local before = GetWorldViews().WorldCamera
    local result = previousCreate(parent, mapGroup, mapGroupRight)
    local after = GetWorldViews().WorldCamera
    if before and before ~= after then
        local ok, reason = pcall(function() import(runtimePath).PrimaryViewChanged() end)
        if not ok then WARN('[ClaretCinema] Camera owner: ' .. tostring(reason)) end
    end
    HookCameraInput(after, 'WorldCamera')
    return result
end

local previousForwardWheel = ForwardMouseWheelInput
function ForwardMouseWheelInput(event)
    local view = GetWorldViews().WorldCamera
    if view and view:HitTest(event.MouseX, event.MouseY) and CameraWheel(event) then return end
    return previousForwardWheel(event)
end

-- Observe public starts without changing FAF markers.
local previousMark = MarkStartPositions
function MarkStartPositions(positions)
    if SessionIsReplay() or IsObserver() then
        local ok, reason = pcall(function()
            import(runtimePath).RememberStarts(positions)
        end)
        if not ok then WARN('[ClaretCinema] Caster starts: ' .. tostring(reason)) end
    end
    local result = previousMark(positions)
    -- FAF wraps the view's handler when it adds start markers.
    HookCameraInput(GetWorldViews().WorldCamera, 'WorldCamera')
    return result
end
