table.getn = table.getn or function(t) return #t end
local env = setmetatable({WARN = function() end}, {__index = _G})
assert(loadfile('../mods/ClaretCinema/modules/Director.lua', 't', env))()
local function close(a, b) return math.abs(a - b) < 0.000001 end
for name, pair in pairs(env.CurvePresets) do
    assert(env.CurveValue(0, pair[1], pair[2]) == 0 and env.CurveValue(1, pair[1], pair[2]) == 1,
        name .. ' has exact endpoints')
    local previous = 0
    for index = 1, 100 do
        local value = env.CurveValue(index / 100, pair[1], pair[2])
        assert(value >= previous and value <= 1, name .. ' is monotonic')
        previous = value
    end
end
local t = 0.25
assert(env.CurveValue(t, 0, 1) == t * t * (3 - 2 * t), 'default is the original exact smoothstep')
assert(close(env.CurveValue(t, 1 / 3, 2 / 3), t), 'linear preset has constant speed')
assert(close(env.CurveValue(t, 0, 1 / 3), t * t), 'ease-in is quadratic')
assert(close(env.CurveValue(t, 2 / 3, 1), 1 - (1 - t) * (1 - t)), 'ease-out is quadratic')
local now, frame = 0, nil
local function pose(x) return {Focus = {x = x, y = 0, z = 0}, Heading = 0, Pitch = 0, Zoom = 1} end
local camera = {pose = pose(100)}
function camera:SaveSettings() return self.pose end
function camera:SnapTo(focus, rotation, zoom)
    self.pose = {Focus = {x = focus[1], y = focus[2], z = focus[3]}, Heading = rotation[1], Pitch = rotation[2], Zoom = zoom}
end
local director = env.Create(function() return camera end, function() end, function() end,
    function(callback) frame = callback end, function() return now end)
assert(director.Capture('move', 'target') and director.SetCurvePreset('linear'), 'set up linear flight')
assert(not director.SetCurve(-1, 1) and not director.SetCurve(0.8, 0.2)
    and not director.SetCurvePreset('missing'), 'reject malformed curves')
camera.pose = pose(0)
assert(director.Play('move', false), 'start flight')
assert(director.SetCurve(0, 1), 'editing updates the next flight')
now = 0.5
assert(frame() and close(camera.pose.Focus.x, 25), 'running flight retains its initial curve')
now = 3
assert(not frame() and camera.pose.Focus.x == 100, 'flight finishes exactly at target')
print('PASS: Cinema curve presets, validation and flight snapshot')
