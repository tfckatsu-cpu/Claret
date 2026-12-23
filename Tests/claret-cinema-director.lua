local table = setmetatable({ getn = function(t) return #t end }, { __index = table })
local warnings = {}
local env = setmetatable({
    table = dofile('Tests/lua50-sizes-helper.lua')(),
    WARN = function(message) table.insert(warnings, message) end,
}, {__index = _G})
assert(loadfile('../mods/ClaretCinema/modules/Director.lua', 't', env))()

local function Pose(x, y, z)
    return {Focus = {x = x, y = y, z = z}, Heading = 0.6, Pitch = 0.2, Zoom = 45}
end
local camera = {pose = Pose(10, 4, 20), holds = 0, reverts = 0, calls = {}}
local timers, commands, statuses = {}, {}, {}
local frame, now, failStart, failSchedule = nil, 0, false, false
function camera:SaveSettings() table.insert(self.calls, 'save'); return self.pose end
function camera:RestoreSettings(pose) table.insert(self.calls, 'restore'); self.pose = pose end
function camera:GetMinZoom() return 5 end
function camera:GetMaxZoom() return self.maximum or 200 end
function camera:HoldRotation() table.insert(self.calls, 'hold'); self.holds = self.holds + 1 end
function camera:RevertRotation() table.insert(self.calls, 'revert'); self.reverts = self.reverts + 1 end
function camera:MoveTo(focus, rotation, zoom, seconds) table.insert(self.calls, 'move'); self.move = {focus, rotation, zoom, seconds}; self.started = self.pose end
function camera:SnapTo(focus, rotation, zoom)
    table.insert(self.calls, 'snap')
    if self.failSnap then error('simulated camera error') end
    self.frozen = {focus, rotation, zoom}
    self.pose = {Focus = {x = focus.x or focus[1], y = focus.y or focus[2], z = focus.z or focus[3]},
        Heading = rotation[1], Pitch = rotation[2], Zoom = zoom}
end
function camera:Spin(heading, zoom) table.insert(self.calls, 'spin'); self.spin = {heading, zoom} end

local director = env.Create(function() return camera end,
    function(seconds, done)
        if failSchedule then error('simulated schedule error') end
        table.insert(timers, {seconds, done})
    end,
    function(command) table.insert(commands, command) end,
    function(callback)
        if failStart then error('simulated frame setup error') end
        frame = callback
    end,
    function() return now end)
director.Listen(function(status) table.insert(statuses, status or 'idle') end)
assert(not director.Play('move', false) and not director.ToggleOrigin('pan'),
    'require captured poses only for the operations that need them')
assert(director.Capture('move', 'origin'), 'capture a starting camera pose')
camera.pose = Pose(30, 6, 50)
assert(director.Capture('move', 'target'), 'capture a destination camera pose')
local afterCapture = Pose(5, 9, 15)
camera.pose = afterCapture
assert(director.Set('move', env.Motion.move[1], 3) and director.Play('move', true),
    'start a timed preview from the chosen position')
assert(camera.pose.Focus.x == 10 and director.IsActive(),
    'start the preview at the saved origin')
now = 3
assert(frame() and camera.pose.Focus.x == 30, 'preview reaches the target on completion')
assert(not frame() and camera.pose.Focus.x == afterCapture.Focus.x
    and statuses[1] == 'cinema.previewing' and statuses[2] == 'idle',
    'completed previews restore the pre-preview view and clear status')
assert(director.Play('move', true), 'start a preview for endpoint cancellation')
now = 6
assert(frame() and camera.pose.Focus.x == 30 and director.Stop(),
    'stop after the endpoint cancels the pending preview return')
local endCalls = table.getn(camera.calls)
assert(not frame() and table.getn(camera.calls) == endCalls and camera.pose.Focus.x == 30,
    'cancelled preview does not restore its previous pose')
camera.pose = afterCapture
assert(director.Play('move', true), 'start a preview for restore failure')
now = 9
assert(frame() and camera.pose.Focus.x == 30, 'preview reaches endpoint before restore failure')
camera.failSnap = true
assert(not frame() and not director.IsActive(), 'failed preview return stops frame processing')
camera.failSnap = false
camera.pose = afterCapture
failStart = true
local beforeOriginFailure = table.getn(camera.calls)
assert(not director.Play('move', false) and table.getn(camera.calls) == beforeOriginFailure + 1,
    'failed frame setup does not apply the captured origin')
failStart = false
camera.failSnap = true
local previousFrame = frame
assert(not director.Play('move', false) and not director.IsActive(),
    'failed origin snap invalidates the registered frame callback')
camera.failSnap = false
local afterOriginFailure = table.getn(camera.calls)
assert(frame ~= previousFrame and not frame() and table.getn(camera.calls) == afterOriginFailure,
    'a callback registered before origin failure cannot write later')

assert(director.Capture('pan', 'origin') and director.Set('pan', env.Motion.pan[1], 1.25)
    and director.Set('pan', env.Motion.pan[2], -0.5) and director.Set('pan', env.Motion.pan[3], 4)
    and director.Play('pan', true), 'start a pan with independent signed axes and adjustable time')
assert(camera.move[1][1] == 10 and camera.move[1][2] == 9 and camera.move[1][3] == 13 and camera.move[4] == 4,
    'apply pan rates over the actual duration without changing the camera height')
assert(director.Jump('move', 'target') and camera.frozen and camera.pose.Focus.x == 30,
    'jump interrupts the previous movement and restores the selected pose')
timers[1][2]()
assert(camera.pose.Focus.x == 30, 'a cancelled preview cannot unexpectedly restore its old camera later')

assert(director.Play('spin', true) and timers[2][1] == 5 and camera.spin[1] == 0.1,
    'preview spin uses the reference duration and initial rates')
assert(director.Play('spin', false) and director.IsActive() and not timers[3],
    'continuous spin has no preview timer')
local beforeSpinStop = camera.pose.Focus.x
assert(director.Stop() and camera.spin[1] == 0 and camera.spin[2] == 0 and not director.IsActive(),
    'stop deactivates continuous rotation')
assert(camera.pose.Focus.x == beforeSpinStop, 'stop preserves coordinates from keyed engine vectors')

camera.pose = {Focus = {x = 0, y = 0, z = 0}, Heading = 3, Pitch = 0, Zoom = 10}
assert(director.Capture('move', 'target') and director.ToggleOrigin('move'),
    'capture the flight target and disable the saved start')
camera.pose = {Focus = {x = 10, y = 20, z = 30}, Heading = -3, Pitch = 1, Zoom = 20}
now = 10
assert(director.Set('move', env.Motion.move[1], 4) and director.Play('move', false),
    'start the frame-driven flight from the current pose')
local oldTarget = director.Get('move', 'target')
oldTarget.Focus.x = 99
director.Set('move', env.Motion.move[1], 10)
now = 11
assert(frame() and math.abs(camera.pose.Focus.x - 8.4375) < 0.00001
    and math.abs(camera.pose.Heading - (-3 + (-2 * math.pi + 6) * 0.15625)) < 0.00001,
    'quarter progress uses smoothstep and the shortest heading arc, with frozen inputs')
now = 15
assert(not frame() and not director.IsActive() and camera.pose.Focus.x == 0
    and camera.pose.Heading == 3 and camera.pose.Zoom == 10,
    'a delayed frame reaches the original exact target')
assert(director.Play('move', true), 'start a preview that can be stopped')
local oldFrame = frame
assert(director.Stop(), 'stop the frame-driven preview')
local afterStop = table.getn(camera.calls)
assert(not oldFrame() and table.getn(camera.calls) == afterStop,
    'stop cancels all frame writes and preview restoration')
failStart = true
local beforeFailure = table.getn(camera.calls)
assert(not director.Play('move', false) and not director.IsActive()
    and table.getn(camera.calls) == beforeFailure + 1,
    'failed frame setup does not write the camera or leave an active run')
failStart = false
assert(director.Play('move', false), 'start a flight before a simulated camera failure')
camera.failSnap = true
local warningsBeforeFrame = table.getn(warnings)
assert(not frame() and not director.IsActive() and table.getn(warnings) == warningsBeforeFrame + 1
    and statuses[table.getn(statuses)] == 'cinema.camera_unavailable',
    'camera failure stops recurring frame writes')
camera.failSnap = false
assert(director.Play('move', false), 'start a flight before replacement')
oldFrame = frame
assert(director.Play('spin', false), 'replace the flight with a spin')
local beforeStale = table.getn(camera.calls)
assert(not oldFrame() and table.getn(camera.calls) == beforeStale and director.IsActive(),
    'stale frame cannot write the camera or clear the replacement')
assert(director.Stop(), 'stop the replacement spin')
assert(director.SetVisual(env.Visual[1], 65) and commands[1] == 'cam_NearFOV 65', 'apply a visual slider through its fixed engine command')
assert(not director.SetVisual(env.Visual[1], 200) and not commands[2], 'reject out-of-range slider values')
assert(director.ResetVisual() and commands[2] == 'cam_NearFOV 80' and not commands[3],
    'reset only the visual settings Cinema adjusted')
camera.pose = Pose(0, 0, 0)
assert(director.Capture('move', 'target'), 'capture a fresh B pose for the multi-leg route')
for index = 1, env.MaxWaypoints do
    camera.pose = Pose(index * 10, 0, 0)
    assert(director.CaptureWaypoint(), 'append a waypoint in capture order')
end
assert(not director.CaptureWaypoint() and director.LastPoint() == 16 and not director.InsertAfter(1),
    'bound the route to A through P for append and insertion')
while director.LastPoint() > 8 do assert(director.RemovePoint(director.LastPoint())) end
assert(director.RemoveWaypoint(2) and director.GetWaypoint(2).Focus.x == 30,
    'removing a middle waypoint closes the gap without reordering the survivors')
assert(director.JumpWaypoint(2) and camera.pose.Focus.x == 30, 'visit a selected waypoint')
camera.pose = Pose(20, 0, 0)
assert(director.CaptureWaypoint(2) and director.GetWaypoint(2).Focus.x == 20,
    'replace an existing pose without adding a route step')
assert(director.WaypointCount() == 5 and director.GetWaypoint(3).Focus.x == 40,
    'replacement keeps the waypoint count and the next pose intact')
camera.pose = Pose(-17, 0, 0)
now = 20
assert(director.Set('move', env.Motion.move[1], 2) and director.SetCurvePreset('linear')
    and director.Play('move', true), 'start a linear multi-leg preview from the current view')
now = 22
assert(frame() and camera.pose.Focus.x == 0, 'request the exact B pose at its boundary')
assert(director.RemoveWaypoint(1) and director.Set('move', env.Motion.move[1], 9) and director.SetCurvePreset('easeIn'),
    'edit the next route while the preview is running')
now = 27
assert(frame() and math.abs(camera.pose.Focus.x - 30) < 0.00001,
    'a late frame advances across several legs using the original route, timing and easing')
now = 100
assert(frame() and camera.pose.Focus.x == 60 and director.IsActive(), 'snap the original final point before returning')
assert(not frame() and camera.pose.Focus.x == -17, 'return to the pre-preview pose on the following frame')
assert(director.Play('move', true), 'start a replacement preview with the edited route')
now = 200
assert(frame() and camera.pose.Focus.x == 60 and director.Stop(), 'allow Stop between the final point and preview return')
assert(not frame() and camera.pose.Focus.x == 60, 'a stopped route never restores the earlier view')

while director.WaypointCount() > 0 do
    assert(director.RemoveWaypoint(1), 'clear the previous route')
end
assert(director.WaypointCount() == 0 and not director.GetWaypoint(1),
    'removing the last extra waypoint leaves only the target')
local start = Pose(0, 0, 0)
local corner = Pose(20, 0, 0)
local finish = Pose(20, 0, 20)
start.Heading, corner.Heading, finish.Heading = 3, -3.1, -2.9
start.Zoom, corner.Zoom, finish.Zoom = 20, 40, 50
camera.pose = corner
assert(director.Capture('move', 'target'), 'capture the corner of the continuous route')
camera.pose = finish
assert(director.CaptureWaypoint(), 'capture the end of the continuous route')
assert(director.WaypointCount() == 1 and director.GetWaypoint(1).Focus.z == 20,
    'the first waypoint added after clearing the route becomes its new final leg')
camera.pose, now = start, 210
assert(director.Set('move', env.Motion.move[1], 2) and director.SetCurvePreset('smooth')
    and director.Play('move', false), 'start a continuous right-angle flight')
local function Sample(time)
    now = time
    assert(frame(), 'the sampled route is still active')
    return camera.pose
end
local nearStart = Sample(210.001)
assert(math.abs(nearStart.Focus.x) < 0.0001, 'smooth easing starts the whole route at rest')
local before, at, after = Sample(211.999), Sample(212), Sample(212.001)
assert(at.Focus.x == 20 and at.Focus.z == 0 and at.Heading == corner.Heading and at.Zoom == 40,
    'the curve passes through the saved position and camera settings')
local dx, dz = at.Focus.x - before.Focus.x, at.Focus.z - before.Focus.z
assert(dx > 0.005 and dz > 0.005 and math.abs(after.Focus.x - at.Focus.x - dx) < 0.0001
    and math.abs(after.Focus.z - at.Focus.z - dz) < 0.0001,
    'the corner has the same nonzero velocity on both sides')
local headingStep = at.Heading - before.Heading + 2 * math.pi
assert(headingStep > 0 and math.abs(after.Heading - at.Heading - headingStep) < 0.00001
    and math.abs(after.Zoom - at.Zoom - (at.Zoom - before.Zoom)) < 0.0001,
    'rotation takes the short arc across the wrap and zoom is smooth at the join')
local nearFinish = Sample(213.999)
assert(math.abs(nearFinish.Focus.z - 20) < 0.0001, 'smooth easing brings the whole route to rest')
now = 214
assert(not frame() and camera.pose.Focus.x == 20 and camera.pose.Focus.z == 20,
    'the flight ends at the exact final pose after four seconds')

local transitions = {}
local steps = env.Create(function() return camera end, nil, nil,
    function(fn) frame = fn end, function() return now end,
    function(on) table.insert(transitions, on); return on end)
camera.pose = start
assert(steps.SavePoint())
camera.pose = finish
assert(steps.SavePoint())
camera.pose = corner
assert(steps.InsertAfter(1) and steps.Point(2).Focus.z == 0 and steps.Point(3).Focus.z == 20,
    'insert a new B without losing the previous destination')
steps.ToggleSteps()
frame = nil
assert(steps.Play('move', false) and steps.IsWaiting() and camera.pose.Focus.x == 0 and not frame,
    'step mode snaps to A without starting a frame loop')
now = 500
assert(steps.Next() and not steps.Next() and not steps.IsWaiting(), 'allow one advance at a time')
now = 502
assert(not frame() and steps.IsWaiting() and camera.pose.Focus.x == 20 and camera.pose.Focus.z == 0
    and table.getn(transitions) == 1, 'stop on B without releasing the HUD')
oldFrame = frame
assert(steps.RemovePoint(1) and steps.Point(1).Focus.x == 20 and steps.LastPoint() == 2,
    'deleting A promotes B and preserves the remaining sequence')
now = 1000
assert(steps.Next() and not oldFrame(), 'a previous segment cannot run during the next one')
now = 1002
assert(not frame() and not steps.IsActive() and camera.pose.Focus.z == 20 and transitions[2] == false,
    'finish the original snapshot at C after a long hold and release the HUD')
assert(steps.Play('move', false) and steps.Stop() and not steps.Next() and transitions[4] == false,
    'Stop at a waiting point cancels further advances and releases the HUD')

local savedTarget = director.Point(2)
local beforePoint = camera.reverts
camera.pose, now = Pose(10, 4, 20), 1100
assert(director.Set('move', env.Motion.move[1], 2) and director.SetCurvePreset('linear'))
assert(director.FlyTo({30, 8, 40}))
assert(Sample(1100.5).Focus.x == 15 and director.ZoomFlight(1))
assert(Sample(1101).Focus.x == 20 and camera.pose.Zoom < 45,
    'zooming in during the flight keeps its position and timing')
assert(director.ZoomFlight(-2))
local oldClick = frame
camera.pose.Heading, camera.pose.Pitch = -2, 1
assert(director.FlyTo({40, 8, 60}) and not oldClick() and camera.reverts == beforePoint,
    'a retarget replaces only the point flight and keeps camera rotation held')
local redirected = Sample(1101.01)
assert(redirected.Focus.x > 20 and redirected.Focus.x < 21 and redirected.Heading == 0.6
    and redirected.Pitch == 0.2 and redirected.Zoom < 45,
    'retarget from the current position and carry heading, pitch and in-progress zoom forward')
assert(Sample(1101.5).Zoom > 45, 'zooming out keeps settling after retargeting')
now = 1102.99
assert(frame() and director.ZoomFlight(1))
now = 1103
assert(frame() and camera.pose.Focus.x == 40 and camera.pose.Focus.z == 60
    and director.IsPointFlight() and camera.reverts == beforePoint,
    'a final wheel notch keeps settling without extending travel to the new point')
local zoomAtArrival = camera.pose.Zoom
now = 1104
assert(not frame() and camera.pose.Focus.x == 40 and camera.pose.Zoom < zoomAtArrival,
    'finish the zoom smoothly after arriving instead of handing it to the native camera')
assert(camera.reverts == beforePoint + 1 and camera.calls[#camera.calls] == 'revert',
    'hand the angle back to native zoom only after the final snap and eased zoom')
assert(director.Point(2) == savedTarget and not director.ZoomFlight(1), 'the saved route and ordinary zoom stay available')

local function BeginWheel(time, mode)
    camera.pose, now = Pose(10, 4, 20), time
    assert(director.FlyTo({30, 8, 40}) and frame() and director.ZoomFlight(1, mode))
    return Sample(time + 0.02).Zoom
end
local fast = BeginWheel(1110, 'vanilla')
assert(director.Stop())
local standard = BeginWheel(1115, 'standard')
assert(director.Stop())
local soft = BeginWheel(1120, 'smooth')
assert(fast < standard and standard < soft and soft < 45 and 45 - soft < 0.1,
    'the three speeds have distinct easing without an immediate notch-sized jump')
local before = Sample(1120.09).Zoom
local during = Sample(1120.10).Zoom
assert(director.ZoomFlight(1, 'smooth'))
local after = Sample(1120.11).Zoom
assert(after < during and math.abs((during - before) - (after - during)) < 0.05,
    'another wheel notch accelerates smoothly rather than restarting or jumping')
local settled = Sample(1121.9)
assert(math.abs(settled.Zoom - 45 / (1.15 * 1.15)) < 0.005 and math.abs(settled.Focus.x - 29) < 0.00001,
    'both notches accumulate without shifting the flight or its timing')
assert(director.Stop())

camera.pose, now = Pose(10, 4, 20), 1130
camera.pose.Zoom = 220
assert(director.FlyTo({30, 8, 40}) and frame() and director.ZoomFlight(1, 'standard'))
local narrowed = Sample(1130.01).Zoom
assert(narrowed < 220 and narrowed > 219, 'do not snap to the wheel bounds when starting above stock max zoom')
assert(director.Stop())

camera.pose, now = Pose(10, 4, 20), 1140
local beforeStop = camera.reverts
assert(director.FlyTo({30, 8, 40}) and frame() and director.FlyTo({40, 8, 60}))
local cancelledClick = frame
assert(director.Stop() and camera.reverts == beforeStop + 1 and not cancelledClick(),
    'stopping just after a retarget releases the previous point flight hold exactly once')
assert(director.FlyTo({30, 8, 40}) and frame())
camera.failSnap = true
assert(not frame() and not director.IsActive() and camera.reverts == beforeStop + 2,
    'a failed frame releases the already acquired hold')
camera.failSnap = false
assert(director.FlyTo({30, 8, 40}) and frame())
now = 1142.1
assert(not frame() and camera.reverts == beforeStop + 3 and camera.pose.Focus.x == 30,
    'a flight without wheel input returns rotation control without resetting the destination')

camera.pose, now = Pose(10, 4, 20), 1150
assert(director.FlyTo({30, 8, 40}) and frame())
now = 1151.99
assert(frame() and director.ZoomFlight(1, 'smooth'))
now = 1152
assert(frame() and camera.pose.Focus.x == 30 and director.IsPointFlight())
local arrivalFrame, arrivedPose = frame, camera.pose
assert(not director.ZoomFlight(-1, 'smooth') and not director.IsFlying()
    and not arrivalFrame() and camera.reverts == beforeStop + 4 and camera.pose == arrivedPose,
    'the first wheel event after reaching the point returns to stock without a final snap or swallowed notch')

camera.pose, camera.maximum, now = Pose(10, 4, 20), 800, 1160
assert(director.FlyTo({30, 800, 40}))
local peek = Sample(1161)
assert(peek.Zoom == 45 and peek.Focus.x == 20 and peek.Focus.y == 4 and peek.Pitch == 0.2,
    'a point flight changes only X and Z even if the clicked terrain is higher')
local previousClick = frame
assert(director.FlyTo({40, -100, 60}) and not previousClick())
assert(Sample(1161).Focus.y == 4 and Sample(1162).Zoom == 45)
now = 1163
assert(not frame() and camera.pose.Focus.x == 40 and camera.pose.Focus.y == 4 and camera.pose.Zoom == 45)

camera.pose, now = Pose(10, 4, 20), 1180
assert(director.FlyTo({30, 8, 40}))
local manualBase = Sample(1181).Zoom
assert(director.ZoomFlight(1, 'standard') and director.FlyTo({40, 8, 60}))
assert(math.abs(Sample(1181).Zoom - manualBase) < 0.00001, 'wheel input takes over from the displayed zoom')
now = 1183
assert(not frame() and camera.pose.Focus.x == 40 and math.abs(camera.pose.Zoom - manualBase / 1.15) < 0.00001,
    'carry manual zoom through a retarget')

local beforeSaved = camera.reverts
assert(director.Play('move', false), 'start a flight before teardown')
oldFrame = frame
director.Destroy()
local afterDestroy = table.getn(camera.calls)
assert(not oldFrame() and table.getn(camera.calls) == afterDestroy and not director.IsActive()
    and camera.reverts == beforeSaved,
    'frame callback cannot modify the camera after teardown')
print('PASS: Cinema camera poses, eased flight, preview, pan timing, spin, stop, and visual controls')
