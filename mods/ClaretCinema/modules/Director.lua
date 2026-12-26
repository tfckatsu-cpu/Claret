Visual = {
    {id = 'nearFov', label = 'cinema.near_fov', command = 'cam_NearFOV', min = 10, max = 180, step = 1, initial = 80},
    {id = 'farFov', label = 'cinema.far_fov', command = 'cam_FarFOV', min = 10, max = 180, step = 1, initial = 80},
    {id = 'nearPitch', label = 'cinema.near_pitch', command = 'cam_NearPitch', min = 10, max = 180, step = 1, initial = 45},
    {id = 'farPitch', label = 'cinema.far_pitch', command = 'cam_FarPitch', min = 10, max = 180, step = 1, initial = 90},
    {id = 'shadowLod', label = 'cinema.shadow_lod', command = 'ren_ShadowLOD', min = 100, max = 1000, step = 10, initial = 260},
    {id = 'shadowSize', label = 'cinema.shadow_size', command = 'ren_ShadowSize', min = 100, max = 4096, step = 1, initial = 1024},
}

Motion = {
    move = {
        {id = 'seconds', label = 'cinema.leg_duration', min = 1, max = 20, step = 0.5, initial = 2},
    },
    pan = {
        {id = 'x', label = 'cinema.pan_x', min = -2, max = 2, step = 0.05, initial = 0},
        {id = 'z', label = 'cinema.pan_z', min = -2, max = 2, step = 0.05, initial = 0},
        {id = 'seconds', label = 'cinema.duration', min = 1, max = 30, step = 0.5, initial = 10},
    },
    spin = {
        {id = 'heading', label = 'cinema.spin_heading', min = -0.2, max = 0.2, step = 0.005, initial = 0.1},
        {id = 'zoom', label = 'cinema.spin_zoom', min = -3, max = 3, step = 0.1, initial = 0.4},
    },
}

MaxPoints = 16
MaxWaypoints = MaxPoints - 2 -- Keep the original A/B shortcut IDs.

CurvePresets = {
    smooth = {0, 1},
    linear = {1 / 3, 2 / 3},
    easeIn = {0, 1 / 3},
    easeOut = {2 / 3, 1},
}

function CurveValue(progress, first, second)
    if progress <= 0 then return 0 end
    if progress >= 1 then return 1 end
    if first == 0 and second == 1 then
        return progress * progress * (3 - 2 * progress)
    end
    local inverse = 1 - progress
    return 3 * inverse * inverse * progress * first
        + 3 * inverse * progress * progress * second + progress * progress * progress
end

local function Validate(spec, value)
    return type(value) == 'number' and value == value and value >= spec.min and value <= spec.max
end

local coordinateRange = {min = -1e20, max = 1e20}
local wheelZoomRate = math.log(1.15)
local pointZoomRates = {vanilla = 18, standard = 9, smooth = 6}

local function Restore(camera, pose)
    camera:RestoreSettings(pose)
    camera:HoldRotation()
end

local function CopyPose(pose)
    return {
        Focus = {x = pose.Focus.x, y = pose.Focus.y, z = pose.Focus.z},
        Heading = pose.Heading, Pitch = pose.Pitch, Zoom = pose.Zoom,
    }
end

local function Snap(camera, pose, zoom)
    camera:SnapTo({pose.Focus.x, pose.Focus.y, pose.Focus.z},
        {pose.Heading, pose.Pitch, 0}, zoom or pose.Zoom)
end

local function HeadingDelta(start, target)
    local heading = math.mod(target - start, 2 * math.pi)
    if heading > math.pi then return heading - 2 * math.pi end
    if heading < -math.pi then return heading + 2 * math.pi end
    return heading
end

local function LegDelta(a, b)
    return {
        x = b.Focus.x - a.Focus.x, y = b.Focus.y - a.Focus.y, z = b.Focus.z - a.Focus.z,
        heading = HeadingDelta(a.Heading, b.Heading), pitch = b.Pitch - a.Pitch, zoom = b.Zoom - a.Zoom,
    }
end

local function PrepareShot(leg, start, presentation, teamTransfer)
    -- A Caster leg leaves the last displayed pose, including any hold drift.
    local delta = LegDelta(start, leg.target)
    leg.start, leg.delta = start, delta
    leg.inSlope, leg.outSlope = delta, delta
    local distance = math.sqrt(delta.x * delta.x + delta.z * delta.z)
    local travel = distance + math.abs(delta.zoom) * 0.6
    local widest = math.max(start.Zoom, leg.target.Zoom)
    leg.lift = math.max(0, math.min(distance * 0.22, presentation.maximum - widest))
    leg.clearance = presentation.Clearance(start, leg.target, delta.heading)
    if teamTransfer then
        leg.crestZoom = math.max(widest, presentation.transferZoom)
        leg.teamTransfer = true
    end
    return 2.8 + math.min(1.7, travel / 300 + math.abs(delta.heading) * 0.16) + (teamTransfer and 1.5 or 0)
end

local function MonotoneSlope(before, after)
    if before * after <= 0 then return 0 end
    return 2 * before * after / (before + after)
end

local function JoinSlope(before, after)
    local a = math.sqrt(before.x * before.x + before.z * before.z)
    local b = math.sqrt(after.x * after.x + after.z * after.z)
    local x, z = 0, 0
    if a > 0 and b > 0 then
        -- Blend directions, bounded by the shorter leg to avoid wide swings at tight turns.
        local scale = 0.5 * math.min(a, b)
        x = (before.x / a + after.x / b) * scale
        z = (before.z / a + after.z / b) * scale
    end
    return {x = x, y = MonotoneSlope(before.y, after.y), z = z,
        heading = MonotoneSlope(before.heading, after.heading),
        pitch = MonotoneSlope(before.pitch, after.pitch), zoom = MonotoneSlope(before.zoom, after.zoom)}
end

local function RoutePose(run, elapsed)
    local step = run.step and run.legs[run.step]
    local legCount = step and 1 or table.getn(run.legs)
    local target = (step or run.legs[legCount]).target
    if elapsed >= run.duration then return target, true end
    local position
    if run.presentation then
        -- Ease only at the two ends of the shot.
        local t = elapsed / run.duration
        position = t * t * t * (10 + t * (6 * t - 15))
    elseif run.curveFirst == 1 / 3 and run.curveSecond == 2 / 3 then
        position = elapsed * legCount / run.duration
    else
        position = CurveValue(elapsed / run.duration, run.curveFirst, run.curveSecond) * legCount
    end
    local index = math.floor(position) + 1
    if index > legCount then return target, false end
    local leg = step or run.legs[index]
    local a, d = leg.start, leg.delta
    local t = position - (index - 1)
    if t <= 0 then return a, false end
    -- Cubic Hermite: both sides of each waypoint share the same tangent.
    local blend = t * t * (3 - 2 * t)
    local u, v = t * (1 - t) * (1 - t), -t * t * (1 - t)
    local m, n = leg.inSlope, leg.outSlope
    local y = a.Focus.y + d.y * blend + m.y * u + n.y * v
    local pitch = a.Pitch + d.pitch * blend + m.pitch * u + n.pitch * v
    local zoom
    if leg.crestZoom then
        -- Zoom eases over the crest; position keeps moving along the same leg.
        local side = t < 0.5 and a.Zoom or leg.target.Zoom
        local rise = 1 - math.abs(2 * t - 1)
        zoom = side + (leg.crestZoom - side) * (rise * rise * (3 - 2 * rise))
    else
        zoom = a.Zoom + d.zoom * blend + m.zoom * u + n.zoom * v
            + (leg.lift or 0) * 4 * blend * (1 - blend)
    end
    if leg.clearance then
        local profile = leg.clearance
        local envelope = 4 * t * (1 - t)
        envelope = envelope * (2 - envelope)
        local tilt = math.max(0, profile.pitch - pitch)
        pitch = pitch + tilt * tilt / (tilt + 0.015) * envelope
        y = y + profile.ground(t) * envelope
        if not leg.crestZoom then
            local room = math.max(0, run.presentation.maximum - zoom)
            local extra = profile.zoom * envelope
            if room + extra > 0 then zoom = zoom + room * extra / (room + extra) end
        end
    end
    return {
        Focus = {x = a.Focus.x + d.x * blend + m.x * u + n.x * v,
            y = y,
            z = a.Focus.z + d.z * blend + m.z * u + n.z * v},
        Heading = a.Heading + d.heading * blend + m.heading * u + n.heading * v,
        Pitch = pitch,
        Zoom = zoom,
    }, false
end

local function ClampZoom(run, zoom)
    return math.max(run.minZoom, math.min(run.maxZoom, zoom))
end

local function AdvancePointZoom(state, time)
    if state.settled or time <= state.time then return end
    -- Dampen in log space, keeping both zoom and zoom speed continuous
    -- when another notch changes the target.
    local elapsed = time - state.time
    local error = state.value - state.target
    local drift = state.speed + state.rate * error
    local decay = math.exp(-state.rate * elapsed)
    state.value = state.target + (error + drift * elapsed) * decay
    state.speed = (state.speed - state.rate * drift * elapsed) * decay
    state.time = time
    if state.value < state.lower or state.value > state.upper then
        state.value = math.max(state.lower, math.min(state.upper, state.value))
        state.speed = 0
    end
    if math.abs(state.value - state.target) < 0.00005 and math.abs(state.speed) < 0.001 then
        state.value, state.speed, state.settled = state.target, 0, true
    end
end

local function ShowFlightPose(run, pose, time)
    run.baseZoom = pose.Zoom
    local zoom = pose.Zoom
    if run.pointZoom then
        AdvancePointZoom(run.pointZoom, time)
        zoom = math.exp(run.pointZoom.value)
    elseif run.zoomTarget then
        local blend = 1 - math.exp(-16 * math.max(0, time - run.zoomTime))
        run.zoomScale = run.zoomScale + (run.zoomTarget - run.zoomScale) * blend
        if math.abs(run.zoomScale - run.zoomTarget) < 0.003 then run.zoomScale = run.zoomTarget end
        run.zoomTime = time
        zoom = ClampZoom(run, zoom * run.zoomScale)
    end
    Snap(run.camera, pose, zoom)
    if run.pointFlight then
        -- SnapTo enters rotated mode but does not clear a pending native revert.
        run.pointRotation = true
        run.camera:HoldRotation()
        run.pointElapsed = time - run.started
    end
end

function Create(cameraFor, schedule, execute, startFrames, clock, flightChange, spinStarted, nextAvailable, readOption)
    local service = {}
    local tabs = {move = {}, pan = {}, spin = {}}
    local waypoints = {}
    local curve = {first = 0, second = 1, preset = 'smooth'}
    local visual, touched = {}, {}
    local active, listener, closed
    local function EndFlight(run, completed)
        if run and run.pointRotation then
            run.pointRotation = false
            -- Return pitch control to stock zoom; do not reset position or zoom.
            local ok, message = pcall(function() run.camera:RevertRotation() end)
            if not ok then WARN('[ClaretCinema] Camera rotation: ' .. tostring(message)) end
        end
        if run and run.hudOwned then
            run.hudOwned = false
            if flightChange then return flightChange(false, nil, run.presentation, completed) end
        end
    end
    for _, spec in ipairs(Visual) do visual[spec.id] = spec.initial end
    for name, specs in pairs(Motion) do
        for _, spec in ipairs(specs) do tabs[name][spec.id] = spec.initial end
    end

    local function Notify(problem)
        if listener then listener(problem or active and active.waiting and 'cinema.waiting'
            or active and active.preview and 'cinema.previewing'
            or active and 'cinema.motion_running' or nil) end
    end

    local function StopMove(run)
        active = nil
        local restored = EndFlight(run) ~= false
        Notify()
        return restored
    end

    local function Guard(action)
        if closed then return false, 'cinema.camera_unavailable' end
        local ok, message = pcall(action)
        if not ok then
            WARN('[ClaretCinema] Camera: ' .. tostring(message))
            return false, 'cinema.camera_unavailable'
        end
        return true
    end

    local function Freeze(camera, kind)
        local pose = camera:SaveSettings()
        if kind == 'spin' then camera:Spin(0, 0) end
        camera:SnapTo(pose.Focus, {pose.Heading, pose.Pitch, 0}, pose.Zoom)
        camera:HoldRotation()
    end

    -- The stock primary view has been replaced. It already chose the new
    -- camera pose; retire only our old run and presentation/HUD ownership.
    function service.RetireCamera()
        local run = active
        if not run then return true end
        run.pointRotation = false -- the previous native camera may be destroyed
        return StopMove(run)
    end

    -- A manual route with another wait must remain reachable through the
    -- drawer when its Next chord disappears. Never release a Caster view
    -- or an unrelated/manual hide; EndFlight restores only this run's lease.
    function service.ReleaseStepHud()
        local run = active
        if run and run.hudOwned and run.waiting and not run.presentation then
            return EndFlight(run)
        end
    end

    function service.Listen(callback) listener = callback end
    function service.GetVisual(id)
        -- Before Cinema sets the distance, report the stock slider setting.
        -- prefs.GetOption reads the profile/default, not arbitrary console writes.
        if id == 'shadowLod' and readOption then
            local ok, value = pcall(readOption, 'shadow_render_distance')
            if ok and type(value) == 'number' and value >= 200 and value <= 440
                and math.mod(value - 200, 20) == 0 then return value end
        end
        return visual[id]
    end
    function service.Get(tab, id) return tabs[tab][id] end
    function service.IsActive() return active ~= nil end
    function service.IsFlying() return active and active.kind == 'move' or false end
    function service.IsPointFlight() return active and active.pointFlight or false end
    function service.IsWaiting()
        return active ~= nil and (active.waiting == true or active.matchup == true and not active.dismissMatchup)
    end
    function service.ToggleSteps()
        tabs.move.stepped = not tabs.move.stepped
    end
    function service.GetCurve() return curve.first, curve.second, curve.preset end
    function service.WaypointCount() return table.getn(waypoints) end
    function service.GetWaypoint(index) return waypoints[index] end

    function service.SetCurve(first, second)
        if type(first) ~= 'number' or type(second) ~= 'number'
            or first ~= first or second ~= second or first < 0 or second > 1 or first > second then
            return false
        end
        curve = {first = first, second = second, preset = 'custom'}
        return true
    end

    function service.SetCurvePreset(id)
        local preset = CurvePresets[id]
        if not preset then return false end
        curve = {first = preset[1], second = preset[2], preset = id}
        return true
    end

    function service.SetVisual(spec, value)
        if not Validate(spec, value) then return false end
        if service.GetVisual(spec.id) == value then return true end
        local ok, message = Guard(function()
            execute(spec.command .. ' ' .. string.format('%.5g', value))
        end)
        if ok then
            visual[spec.id], touched[spec.id] = value, true
            if spec.id == 'shadowLod' then readOption = nil end
        end
        return ok, message
    end

    function service.ResetVisual()
        local failure
        for _, spec in ipairs(Visual) do
            if touched[spec.id] then
                local ok, message = service.SetVisual(spec, spec.initial)
                if ok then touched[spec.id] = nil else failure = message end
            end
        end
        return not failure, failure
    end

    function service.Set(tab, spec, value)
        if not Validate(spec, value) then return false end
        tabs[tab][spec.id] = value
        return true
    end

    function service.Capture(tab, slot)
        return Guard(function()
            tabs[tab][slot] = cameraFor():SaveSettings()
            if slot == 'origin' then tabs[tab].useOrigin = true end
        end)
    end

    function service.CaptureWaypoint(index)
        if not tabs.move.target then return false, 'cinema.no_target' end
        local count = table.getn(waypoints)
        index = index or count + 1
        if index < 1 or index > count + 1 or index > MaxWaypoints or index ~= math.floor(index) then
            return false, 'cinema.route_full'
        end
        return Guard(function()
            -- Keep the native settings for RestoreSettings; only playback needs CopyPose.
            local pose = cameraFor():SaveSettings()
            if index > count then table.insert(waypoints, pose)
            else waypoints[index] = pose end
        end)
    end

    function service.RemoveWaypoint(index)
        if not waypoints[index] then return false, 'cinema.pose_empty' end
        table.remove(waypoints, index)
        return true
    end

    function service.Point(index)
        if index == 1 then return tabs.move.origin end
        if index == 2 then return tabs.move.target end
        return waypoints[index - 2]
    end

    function service.LastPoint()
        if tabs.move.target then return 2 + table.getn(waypoints) end
        return tabs.move.origin and 1 or 0
    end

    function service.SavePoint(index)
        index = index or service.LastPoint() + 1
        if index == 1 then return service.Capture('move', 'origin') end
        if index == 2 then return service.Capture('move', 'target') end
        return service.CaptureWaypoint(index - 2)
    end

    function service.InsertAfter(index)
        if not service.Point(index) then return false, 'cinema.pose_empty' end
        if service.LastPoint() >= MaxPoints then return false, 'cinema.route_full' end
        if index == service.LastPoint() then return service.SavePoint() end
        return Guard(function()
            local pose = cameraFor():SaveSettings()
            if index == 1 then
                table.insert(waypoints, 1, tabs.move.target)
                tabs.move.target = pose
            else
                table.insert(waypoints, index - 1, pose)
            end
        end)
    end

    function service.RemovePoint(index)
        if not service.Point(index) then return false, 'cinema.pose_empty' end
        if index > 2 then return service.RemoveWaypoint(index - 2) end
        if index == 1 then
            tabs.move.origin = tabs.move.target
            if not tabs.move.origin then tabs.move.useOrigin = false end
        end
        tabs.move.target = waypoints[1]
        if waypoints[1] then table.remove(waypoints, 1) end
        return true
    end

    function service.ClearRoute()
        local route = tabs.move
        route.origin, route.target, route.useOrigin = nil, nil, false
        waypoints = {}
        if active and active.kind == 'move' and not active.presentation and not active.pointFlight then
            if not StopMove(active) then return false, 'cinema.hud_restore_failed' end
        end
        return true
    end

    function service.ToggleOrigin(tab)
        local entry = tabs[tab]
        if not entry.origin then return false, 'cinema.no_origin' end
        entry.useOrigin = not entry.useOrigin
        return true
    end

    function service.Stop(force)
        if not active then return true end
        local run = active
        if run.kind == 'move' then
            StopMove(run)
            return true
        end
        local ok, message = Guard(function() Freeze(run.camera, run.kind) end)
        if ok or force then active = nil; Notify() end
        return ok, message
    end

    local function JumpTo(pose, missing)
        if not pose then return false, missing end
        local ok, message = service.Stop()
        if not ok then return false, message end
        return Guard(function() Restore(cameraFor(), pose) end)
    end

    function service.Jump(tab, slot)
        local pose = tabs[tab][slot]
        return JumpTo(pose, slot == 'origin' and 'cinema.no_origin' or 'cinema.no_target')
    end

    function service.JumpWaypoint(index)
        return JumpTo(waypoints[index], 'cinema.pose_empty')
    end

    function service.JumpPoint(index)
        return JumpTo(service.Point(index), 'cinema.pose_empty')
    end

    function service.ZoomFlight(steps, zoomMode)
        local run = active
        if not service.IsFlying() or run.waiting and not run.drift then return false end
        if run.finalOverview or run.matchup or run.matchupPending or run.returnNext then return true end
        if type(steps) ~= 'number' or steps ~= steps or steps == 0 then return false end
        if run.pointArrived then
            -- A new wheel event after landing is ordinary camera input. Do
            -- not extend the endpoint hold or swallow the first native notch.
            service.Stop()
            return false
        end
        return Guard(function()
            local base = run.baseZoom or run.start.Zoom
            if base <= 0 then return end
            local shift = -wheelZoomRate * math.max(-8, math.min(8, steps))
            if run.pointFlight then
                local time = clock()
                local state = run.pointZoom
                if not state then
                    local start = math.log(base)
                    local minimum, maximum = math.log(run.camera:GetMinZoom()), math.log(run.camera:GetMaxZoom())
                    state = {value = start, speed = 0, target = start, time = time, settled = true,
                        minimum = minimum, maximum = maximum,
                        lower = math.min(start, minimum), upper = math.max(start, maximum)}
                    run.pointZoom = state
                end
                AdvancePointZoom(state, time)
                state.target = math.max(state.minimum, math.min(state.maximum, state.target + shift))
                state.rate, state.time = pointZoomRates[zoomMode] or pointZoomRates.vanilla, time
                state.settled = state.value == state.target and state.speed == 0
                return
            end
            if not run.zoomTarget then
                run.minZoom, run.maxZoom = run.camera:GetMinZoom(), run.camera:GetMaxZoom()
                run.zoomScale, run.zoomTarget, run.zoomTime = 1, 1, clock()
            end
            local target = ClampZoom(run, base * run.zoomTarget)
            run.zoomTarget = ClampZoom(run, target * math.exp(shift)) / base
        end)
    end

    local function StartFrames(run)
        local step = run.step
        startFrames(function()
            if active ~= run or step ~= run.step or run.waiting and not run.drift then return false end
            local holding = run.waiting
            local done = false
            local frameOk = Guard(function()
                if run.returnNext then
                    Snap(run.camera, run.previous)
                    done = true
                    return
                end
                local time = clock()
                local elapsed = time - run.started
                if holding then
                    run.heldPose = run.drift(math.max(0, elapsed))
                    ShowFlightPose(run, run.heldPose, time)
                    return
                end
                if run.matchupPending then
                    -- SnapTo writes camera fields, but the world-view projection
                    -- is rebuilt by the engine's frame. Sample on the next frame.
                    run.matchupPending = nil
                    run.presentation.Matchup()
                    run.matchup = true
                    return
                end
                if run.matchup then
                    if not run.outro then
                        run.outro = run.presentation.Leave()
                        run.started, elapsed = clock(), 0
                    end
                    done = not run.outro or run.outro(elapsed)
                    return
                end
                if run.departing then
                    if not run.departing(math.max(0, elapsed)) then return end
                    run.teamExit = run.presentation.Depart(step)
                    run.departing = nil
                    -- A late exit frame must not advance the camera mid-leg.
                    run.started, elapsed = clock(), 0
                end
                if run.teamExit then
                    local exitDuration = run.legs[step].teamTransfer and run.duration * 0.5 or run.duration
                    if run.teamExit(elapsed / exitDuration) then run.teamExit = nil end
                end
                local pose, finished = RoutePose(run, math.max(0, elapsed))
                ShowFlightPose(run, pose, time)
                if finished then
                    if run.pointFlight then run.pointArrived = true end
                    if run.presentation then run.camera:HoldRotation() end
                    if step and step < table.getn(run.legs) then
                        run.waiting = true
                        if run.presentation then
                            run.heldPose = pose
                            run.drift = run.presentation.Arrive(step)
                            run.started = clock()
                        end
                    elseif run.presentation then
                        run.matchupPending = true
                    elseif run.pointZoom and not run.pointZoom.settled then return
                    elseif run.preview then run.returnNext = true
                    else done = true end
                end
            end)
            if not frameOk or done then
                active = nil
                EndFlight(run, frameOk and done)
                Notify(not frameOk and 'cinema.camera_unavailable' or nil)
                return false
            end
            if run.waiting then
                if not holding then
                    if not run.presentation and nextAvailable and not nextAvailable() then service.ReleaseStepHud() end
                    Notify()
                end
                return run.drift ~= nil
            end
            -- The board animates its own entrance. Park the camera loop until Next.
            return not run.matchup or run.dismissMatchup
        end)
    end

    function service.FlyTo(position)
        if active and not active.pointFlight or type(position) ~= 'table' then return false end
        local x, z = position[1], position[3]
        if not Validate(coordinateRange, x) or not Validate(coordinateRange, z) then return false end
        local previous = active
        local ok, message = Guard(function()
            local camera = previous and previous.camera or cameraFor()
            local start = CopyPose(camera:SaveSettings())
            if previous then
                start.Heading, start.Pitch = previous.start.Heading, previous.start.Pitch
            end
            local target = CopyPose(start)
            target.Focus.x, target.Focus.z = x, z
            local delta = LegDelta(start, target)
            local duration = tabs.move.seconds
            local first, second = curve.first, curve.second
            local incoming, outgoing = delta, delta
            local elapsed = previous and previous.pointElapsed
            if elapsed and elapsed > 0 and elapsed < previous.duration then
                -- Match the previous path's direction and speed at the last
                -- displayed frame. Bound the tangent for very close retargets.
                local dt = math.min(0.01, elapsed)
                local pose, before = RoutePose(previous, elapsed), RoutePose(previous, elapsed - dt)
                local vx = (pose.Focus.x - before.Focus.x) * duration / dt
                local vz = (pose.Focus.z - before.Focus.z) * duration / dt
                local travel = math.sqrt(delta.x * delta.x + delta.z * delta.z)
                local tangent = math.sqrt(vx * vx + vz * vz)
                local scale = tangent > 0 and math.min(1, travel / tangent) or 0
                incoming = {x = vx * scale, y = 0, z = vz * scale, heading = 0, pitch = 0, zoom = 0}
                outgoing = {x = 0, y = 0, z = 0, heading = 0, pitch = 0, zoom = 0}
                first, second = 1 / 3, 2 / 3
            end
            local run = {kind = 'move', pointFlight = true, camera = camera, start = start, started = clock(),
                duration = duration, curveFirst = first, curveSecond = second,
                legs = {{start = start, target = target, delta = delta, inSlope = incoming, outSlope = outgoing}}}
            if previous then
                run.pointZoom, run.pointRotation = previous.pointZoom, previous.pointRotation
            end
            active = run
            StartFrames(run)
        end)
        if not ok then active = previous end
        Notify(message)
        return ok, message
    end

    function service.Next()
        if not service.IsWaiting() then return false, 'cinema.not_waiting' end
        local run = active
        local ok, message = Guard(function()
            if run.matchup then
                run.dismissMatchup = true
                run.started = clock()
                StartFrames(run)
                return
            end
            run.step, run.waiting, run.started = run.step + 1, false, clock()
            if run.presentation then
                local start = run.heldPose or CopyPose(run.camera:SaveSettings())
                if run.presentation.finalOverview and run.step == table.getn(run.legs) then
                    run.finalOverview = true
                    if run.zoomTarget and run.heldPose then
                        -- The previous player shot retains manual zoom. Start
                        -- the overview from its last displayed correction.
                        start = CopyPose(start)
                        start.Zoom = ClampZoom(run, start.Zoom * run.zoomScale)
                    end
                    run.zoomTarget = nil
                end
                run.drift, run.heldPose = nil, nil
                local transfer = run.presentation.IsTeamTransfer and run.presentation.IsTeamTransfer(run.step)
                run.duration = PrepareShot(run.legs[run.step], start, run.presentation, transfer)
                run.departing = run.presentation.Leave()
                if not run.departing then run.teamExit = run.presentation.Depart(run.step) end
                run.started = clock()
            end
            StartFrames(run)
        end)
        if not ok then active = nil; EndFlight(run) end
        Notify(message)
        return ok, message
    end

    function service.Play(tab, preview, presentation)
        local entry = tabs[tab]
        if presentation then
            entry = {stepped = true, target = presentation.points[1]}
        end
        if tab == 'move' and not entry.target then return false, 'cinema.no_target' end
        local stopped, stopError = service.Stop()
        if not stopped then return false, stopError end
        local run = {kind = tab, preview = preview, presentation = presentation}
        if tab == 'move' then
            local ok, message = Guard(function()
                run.camera = cameraFor()
                run.previous = CopyPose(run.camera:SaveSettings())
                run.start = CopyPose(entry.useOrigin and entry.origin or run.previous)
                local legCount = presentation and table.getn(presentation.points) or table.getn(waypoints) + 1
                if entry.stepped and not preview then run.step, run.waiting = 0, true end
                if not presentation then
                    run.duration = entry.seconds * (run.waiting and 1 or legCount)
                    run.curveFirst, run.curveSecond = curve.first, curve.second
                end
                run.started = clock()
                run.legs = {}
                local start, previous = run.start, nil
                for index = 1, legCount do
                    if presentation then
                        run.legs[index] = {target = CopyPose(presentation.points[index])}
                    else
                        local target = CopyPose(service.Point(index + 1))
                        local delta = LegDelta(start, target)
                        local slope = previous and JoinSlope(previous.delta, delta) or delta
                        local leg = {start = start, target = target, delta = delta, inSlope = slope, outSlope = delta}
                        if previous then previous.outSlope = slope end
                        run.legs[index] = leg
                        start, previous = target, leg
                    end
                end
            end)
            if not ok then return false, message end
            if flightChange then
                local started, startError = flightChange(true, run.waiting, presentation)
                if startError then return false, startError end
                run.hudOwned = started == true
            end
            active = run
            local setupOk, setupError = Guard(function()
                if not run.waiting then StartFrames(run) end
                if entry.useOrigin and entry.origin then Snap(run.camera, run.start) end
            end)
            if not setupOk then active = nil; EndFlight(run); return false, setupError end
            Notify()
            return true
        end
        local ok, message = Guard(function()
            local camera = cameraFor()
            local previous = camera:SaveSettings()
            local start = entry.useOrigin and entry.origin or previous
            if start ~= previous then Restore(camera, start) end
            run.camera, run.previous = camera, previous
            if tab == 'pan' then
                local focus = start.Focus
                camera:MoveTo({focus.x + entry.x * entry.seconds, focus.y, focus.z + entry.z * entry.seconds},
                    {start.Heading, start.Pitch, 0}, start.Zoom, entry.seconds)
            else
                camera:Spin(entry.heading, entry.zoom)
            end
        end)
        if not ok then return false, message end
        active = run
        if tab == 'spin' and spinStarted then
            -- Native Spin has released tracking but does not notify the HUD.
            -- A display callback failure must not orphan the active motion.
            local displayed, problem = pcall(spinStarted)
            if not displayed then WARN('[ClaretCinema] Tracking display: ' .. tostring(problem)) end
        end
        local duration = tab ~= 'spin' and entry.seconds or preview and 5 or nil
        if duration then
            schedule(duration, function()
                if active ~= run then return end
                if preview then
                    Guard(function()
                        if tab == 'spin' then run.camera:Spin(0, 0) end
                        Restore(run.camera, run.previous)
                    end)
                end
                active = nil
                Notify()
            end, function() return active == run end)
        end
        Notify()
        return true
    end

    function service.Destroy()
        listener = nil
        service.Stop()
        EndFlight(active)
        active = nil
        closed = true
    end

    return service
end
