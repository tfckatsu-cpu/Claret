table.getn = table.getn or function(t) return #t end
local calls = {}
local game = {gameUIHidden = false}
function game.HideGameUI(value)
    game.gameUIHidden = value ~= 'off' and not game.gameUIHidden
end
local render = {}
local fail = false
local env = setmetatable({
    ConExecute = function(command)
        if fail then error('simulated console failure') end
        local name, value = command:match('^(%S+) (.+)$')
        render[name] = value
        if name == 'ren_UI' then table.insert(calls, command) end
    end,
    import = function(path)
        if path == '/lua/ui/game/gamemain.lua' then return game end
        if path == '/lua/user/prefs.lua' then return {GetOption = function() return 0 end} end
        error(path)
    end,
    WARN = function() end,
}, {__index = _G})
assert(loadfile('../mods/ClaretCinema/modules/Commands.lua', 't', env))()
local controls = env.Create()
assert(controls.BeginFlight() and calls[1] == 'ren_UI false', 'hide a visible HUD for a flight')
assert(controls.EndFlight() and calls[2] == 'ren_UI true', 'restore a HUD hidden by the flight')
assert(controls.Run('hud') and controls.BeginFlight() and controls.EndFlight()
    and table.getn(calls) == 3, 'do not restore a HUD hidden before the flight')
assert(controls.Run('hud') and controls.BeginFlight() and controls.Run('hud') and controls.EndFlight()
    and table.getn(calls) == 6, 'a manual HUD action takes ownership from the flight')
assert(controls.BeginFlight(), 'hide HUD before simulated restore failure')
fail = true
assert(not controls.EndFlight() and not controls.Run('hud'), 'preserve ownership when restoring or manually changing HUD fails')
fail = false
assert(controls.EndFlight() and calls[8] == 'ren_UI true', 'retry a failed HUD restore after the flight')
fail = true
local hideOk, hideError = controls.BeginFlight()
assert(not hideOk and hideError, 'propagate a failed initial HUD hide')
fail = false

assert(controls.Run('icons') and game.gameUIHidden and render.ui_AlwaysRenderStrategicIcons == '1'
    and render.UI_RenderUnitBars == 'false' and render.ren_UI == 'true', 'hide panels without disabling icon render')
assert(controls.BeginFlight() and render.ui_RenderIcons == 'false' and render.ren_UI == 'false'
    and controls.EndFlight() and game.gameUIHidden and render.ui_RenderIcons == 'true',
    'a blank flight restores a manually selected icons-only view')
assert(controls.Restore() and not game.gameUIHidden and render.ui_AlwaysRenderStrategicIcons == '0'
    and render.UI_RenderUnitBars == 'true', 'reset restores the saved strategic icon option and panels')
game.gameUIHidden = true
assert(controls.BeginFlight('icons') and game.gameUIHidden and controls.EndFlight() and game.gameUIHidden,
    'never reveal panels already hidden outside Cinema')

local directorEnv = setmetatable({WARN = function() end}, {__index = _G})
assert(loadfile('../mods/ClaretCinema/modules/Director.lua', 't', directorEnv))()
local now, frame, transitions = 0, nil, {}
local pose = {Focus = {x = 0, y = 0, z = 0}, Heading = 0, Pitch = 0, Zoom = 1}
local camera = {
    SaveSettings = function() return pose end,
    SnapTo = function() end,
}
local director = directorEnv.Create(function() return camera end, function() end, function() end,
    function(callback) frame = callback end, function() return now end,
    function(starting) table.insert(transitions, starting); return starting end)
assert(director.Capture('move', 'target') and director.Play('move', false), 'start a flight')
now = 3
assert(not frame() and transitions[1] and transitions[2] == false, 'completion releases the HUD')
assert(director.Play('move', false) and director.Stop()
    and transitions[3] and transitions[4] == false, 'stopping releases the HUD')
assert(director.Play('move', false), 'start flight before teardown')
director.Destroy()
assert(transitions[5] and transitions[6] == false, 'teardown releases the HUD')
local snaps, frameSetup = 0, 0
local failedCamera = {
    SaveSettings = function() return pose end,
    SnapTo = function() snaps = snaps + 1 end,
}
local failed = directorEnv.Create(function() return failedCamera end, function() end, function() end,
    function() frameSetup = frameSetup + 1 end, function() return 0 end,
    function(starting) if starting then return false, 'cinema.camera_unavailable' end end)
assert(failed.Capture('move', 'origin') and failed.Capture('move', 'target'),
    'capture a saved origin and target before failed HUD setup')
local ok, problem = failed.Play('move', false)
assert(not ok and problem and snaps == 0 and frameSetup == 0 and not failed.IsActive(),
    'failed HUD hide prevents camera motion and frame registration')
print('PASS: Cinema flight HUD ownership and lifecycle')
