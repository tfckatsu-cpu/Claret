table.getn = table.getn or function(t) return #t end
local root = '../mods/ClaretCinema/'
local keys = {}
local hud, failAction, failKey = true, nil, nil
local menuAction = 'UI_Lua import("/mods/ClaretCore/modules/MenuKey.lua").Open()'
local function Normalize(key) return string.lower(key) end
local function Clear() keys = {} end
local function Add(batch)
    for key, definition in pairs(batch) do
        keys[Normalize(key)] = definition.action
        if definition.action == failAction then failAction = nil; error('injected failure after native action write') end
        if Normalize(key) == failKey then failKey = nil; error('injected failure after native key write') end
    end
end
local function Remove(batch)
    for key in pairs(batch) do keys[Normalize(key)] = nil end
end
local input = setmetatable({}, {__index = _G})
assert(loadfile(root .. 'modules/InputMode.lua', 't', input))()
local layout = setmetatable({}, {__index = _G})
assert(loadfile(root .. 'modules/KeyboardLayout.lua', 't', layout))()
local native = setmetatable({}, {__index = _G})
assert(loadfile(root .. 'modules/NativeActions.lua', 't', native))()
local director = setmetatable({WARN = function(message) error(message) end}, {__index = _G})
assert(loadfile(root .. 'modules/Director.lua', 't', director))()
local nativeDefinitions = {
    ['lock_zoom'] = {action = 'native lock zoom', category = 'camera', repeatable = true},
    ['pause'] = {action = 'native pause', category = 'ui'},
    ['decrease_game_speed'] = {action = 'native slower', category = 'game'},
    ['increase_game_speed'] = {action = 'native faster', category = 'game'},
    ['reset_game_speed'] = {action = 'native speed reset', category = 'game'},
    ['toggle_lifebars'] = {action = 'native unit bars', category = 'ui'},
    ['Render_Unit_Bars'] = {action = 'native unit bars', category = 'ui'},
    ['debug_bones'] = {action = 'native bone names', category = 'debug'},
    ['debug_collision'] = {action = 'native collision', category = 'debug'},
    ['show_fps'] = {action = 'native fps', category = 'debug'},
    ['track_unit'] = {action = 'UI_TrackUnit WorldCamera', category = 'camera'},
    ['debug_create_unit'] = {action = 'PopupCreateUnitMenu', category = 'debug'},
    ['debug_copy_units'] = {action = 'CopySelectedUnitsToClipboard', category = 'debug'},
    ['debug_paste_units'] = {action = 'ExecutePasteBuffer', category = 'debug'},
}
local multiplayer, debugAllowed = false, false
local keyMap, debugMap = {A = 'FAF'}, {}
local settings, writes, failSave = {}, 0, false
local console, camera = {}, {}
local trackingOff = 0
local free, freeCameraWrites = false, 0
local failHudRestore = false
local function ConExecute(command)
    table.insert(console, command)
    if command == 'ren_UI true' and failHudRestore then
        failHudRestore = false
        error('injected HUD restore failure')
    end
    if command == 'ren_UI true' or command == 'ren_UI false' then hud = command == 'ren_UI true' end
    if command == 'cam_Free' then free = not free end
end
local commandEnv = setmetatable({
    ConExecute = ConExecute,
    GetCamera = function()
        return {
            SaveSettings = function() freeCameraWrites = freeCameraWrites + 1; return {} end,
            RestoreSettings = function() freeCameraWrites = freeCameraWrites + 1 end,
            Reset = function() table.insert(camera, 'reset') end,
            RevertRotation = function() table.insert(camera, 'rotation') end,
            DisableEaseInOut = function() table.insert(camera, 'disable ease') end,
            EnableEaseInOut = function() table.insert(camera, 'enable ease') end,
        }
    end,
    WARN = function(message) error(message) end,
}, {__index = _G})
assert(loadfile(root .. 'modules/Commands.lua', 't', commandEnv))()
local prefs = {
    GetFromCurrentProfile = function(key) return settings[key] end,
    SetToCurrentProfile = function(key, value) settings[key] = value end,
}
local dockPreferences = setmetatable({}, {__index = _G})
assert(loadfile(root .. 'modules/DockPreferences.lua', 't', dockPreferences))()
local events = {}
local worldViews, worldInputLocked = {}, true
local env = setmetatable({
    IN_ClearKeyMap = Clear,
    IN_AddKeyMapTable = Add,
    IN_RemoveKeyMapTable = Remove,
    LOG = function(message) table.insert(events, message) end,
    WARN = function(message) table.insert(events, message) end,
    ConExecute = ConExecute,
    DebugFacilitiesEnabled = function() return debugAllowed end,
    SessionIsMultiplayer = function() return multiplayer end,
    SavePreferences = function()
        if failSave then error('injected preference save failure') end
        writes = writes + 1
    end,
    import = function(path)
        if path == '/lua/user/prefs.lua' then return prefs end
        if path == '/lua/ui/game/tracking.lua' then
            return {OnTrackUnit = function(name, enabled)
                assert(name == 'WorldCamera' and enabled == false, 'only stock primary tracking OFF')
                trackingOff = trackingOff + 1
            end}
        end
        if path == '/lua/ui/game/worldview.lua' then
            return {IsInputLocked = function() return worldInputLocked end, GetWorldViews = function() return worldViews end}
        end
        if path == '/mods/ClaretCinema/modules/Commands.lua' then return commandEnv end
        if path == '/mods/ClaretCinema/modules/DockPreferences.lua' then return dockPreferences end
        if path == '/mods/ClaretCinema/modules/NativeActions.lua' then return native end
        if path == '/mods/ClaretCinema/modules/Director.lua' then return director end
        if path == '/mods/ClaretCinema/modules/KeyboardLayout.lua' then return layout end
        if path == '/lua/keymap/keymapper.lua' then
            return {
                NormalizeKeyBinding = Normalize,
                GetCurrentKeyMap = function() return keyMap end,
                GetUserDebugKeyMap = function() return debugMap end,
                GetActionName = function(id) return id .. ' action' end,
                GetKeyActions = function() return nativeDefinitions end,
            }
        end
        assert(path == '/mods/ClaretCinema/modules/InputMode.lua', 'unexpected runtime import: ' .. path)
        return input
    end,
}, {__index = _G})
env._G = env
assert(loadfile(root .. 'modules/Runtime.lua', 't', env))()
Add({P = {action = 'preexisting'}})
local dispose = env.Start(false)
assert(env.GetChord('move_origin') == 'Ctrl-Q' and not env.GetChord('move_target')
    and env.GetChord('move_jump_origin') == 'Ctrl-A' and env.GetChord('move_jump_target') == 'Ctrl-S'
    and env.GetChord('move_play') == 'Ctrl-Z' and env.GetChord('move_cursor') == 'MiddleMouse',
    'install the requested default flight shortcuts')
assert(env.GetChord('motion_stop') == 'Ctrl-X' and env.GetChord('move_append') == 'Ctrl-W'
    and env.GetChord('move_remove_last') == 'Ctrl-E' and env.GetChord('move_clear') == 'Alt-E'
    and env.GetChord('faf:track_unit') == 'R' and env.GetChord('faf:debug_create_unit') == 'Alt-F2'
    and env.GetChord('faf:debug_copy_units') == 'Ctrl-C' and env.GetChord('faf:debug_paste_units') == 'Ctrl-V'
    and env.GetChord('faf:pause') == 'Pause', 'install fresh footage defaults without replacing the existing flight controls')
assert(not env.Perform('faf:track_unit') and console[1] == nil, 'stock staging commands are inactive outside Cinema')
writes = 0
env.IN_AddKeyMapTable({A = {action = 'late'}})
env.Toggle()
assert(keys.p == 'preexisting' and keys.a == 'late' and not keys['ctrl-alt-f9'],
    'never replace a partially observed native map')

env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({
    A = {action = 'FAF'}, F9 = {action = 'foreign'},
    ['Ctrl-Alt-X'] = {action = menuAction}, ['Ctrl-Alt-C'] = {action = 'ordinary command'},
})
local shifted = {action = 'Hotbuild override'}
env.IN_AddKeyMapTable({A = shifted, B = {action = 'mod'}})
shifted.action = 'mutated caller table'
assert(keys.f9 == 'foreign' and keys['alt-9']:find('Toggle', 1, true),
    'reserve a free alternate chord without stealing a normal binding')
local action, known = env.GetNormalAction('A')
assert(known and action == 'FAF action', 'show the ordinary mapped action for a switched chord')
action, known = env.GetNormalAction('B')
assert(known and not action, 'identify a runtime-only assignment without leaking its command string')
assert(not env.Assign('hud', 'Alt-9') and not env.Assign('hud', 'Esc') and writes == 0,
    'reserve the return key and Escape without writing preferences')
assert(not env.Assign('hud', 'Ctrl-Alt-X'), 'do not let a Cinema command claim the Claret menu chord')
env.Toggle()
assert(not keys.a and not keys.b and not keys.f9 and keys.h and keys['alt-9'],
    'remove all ordinary bindings including keys not assigned to Cinema')
assert(keys.minus == 'native slower' and keys.equals == 'native faster' and keys['shift-equals'] == 'native faster'
    and keys.numminus == 'native slower' and keys.numplus == 'native faster' and keys.backspace == 'native speed reset',
    'bind the main row, shifted plus, NumPad and reset to native speed actions')
assert(keys['ctrl-capslock']:find('force_reset') and keys.v:find('move_next') and keys['shift-h']:find('icons'))
assert(keys['ctrl-alt-x'] == menuAction and not keys['ctrl-alt-c'],
    'pass through the actual menu action, not the default Claret chord or other bindings')
assert(env.Perform('faf:track_unit') and console[1] == 'UI_TrackUnit WorldCamera'
    and not env.Perform('faf:debug_create_unit') and not env.Perform('faf:debug_copy_units')
    and not env.Perform('faf:debug_paste_units') and console[2] == nil,
    'follow using FAF, but do not run any staging debug command without debug facilities')
assert(not env.Assign('mode', 'G') and writes == 0, 'keep the active exit chord unchanged')
assert(not env.Assign('hud', 'Alt-9') and writes == 0 and keys['alt-9'] and keys.h,
    'an active mode exit cannot be reassigned to the HUD action')
assert(env.Assign('hud', 'A') and keys.a:find('Perform("hud")', 1, true) and not keys.h
    and keys['ctrl-alt-x'] == menuAction and keys['alt-9'],
    'capture an ordinary Hotbuild chord while active without removing the retained menu and exit')
assert(env.Assign('hud', 'H') and keys.h and not keys.a, 'move the active HUD chord back to H')
-- Make the candidate native write fail after installing it, then repeat with a failed save.
failAction = keys.h
assert(not env.Assign('hud', 'G') and keys.h and not keys.g, 'recover the previous overlay after a partial native write')
failSave = true
assert(not env.Assign('hud', 'B') and keys.h and not keys.b
    and settings.ClaretCinemaBindings.actions.hud == 'H', 'roll back a failed save without leaving Cinema')
failSave = false
writes = 0
env.Perform('hud')
assert(not hud, 'hide the HUD with the Cinema action')
env.Toggle()
assert(hud and keys.a == 'Hotbuild override' and keys.b == 'mod' and keys.f9 == 'foreign',
    'restore the HUD and native override order using the original batch contents')

env.Toggle()
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({C = {action = 'rebuilt'}, D = {action = 'remove me'}})
env.IN_RemoveKeyMapTable({D = true})
assert(not keys.c and not keys.d and keys.h and keys['alt-9'],
    'a normal-map rebuild cannot leak game bindings into the active Cinema map')
assert(not keys['ctrl-alt-x'], 'a rebuild drops a menu chord no longer present in the normal map')
env.Toggle()
assert(keys.c == 'rebuilt' and not keys.a and not keys.d and not keys.h and keys.f9,
    'apply the latest rebuilt normal map and its removals on exit')
assert(env.Toggle(), 'enter Cinema before exercising failed overlay and preference recovery')
env.IN_AddKeyMapTable({B = {action = 'Hotbuild while isolated'}})
failSave, failKey = true, 'h'
local savedOk, recovery = env.Assign('hud', 'G')
failSave = false
assert(not savedOk and recovery == 'cinema.binding_recovery' and not env.GetState()
    and keys.b == 'Hotbuild while isolated' and keys.c == 'rebuilt' and not keys.g and not keys.h,
    'exit to the latest normal map when a failed save cannot restore the previous overlay')
assert(env.Toggle() and keys.h and not keys.g, 're-enter with the saved chord, not the failed candidate')
failSave, failKey, failAction = true, 'h', 'rebuilt'
savedOk, recovery = env.Assign('hud', 'G')
failSave = false
assert(not savedOk and recovery == 'cinema.binding_recovery' and env.GetState()
    and keys.h and not keys.g and not keys.c and settings.ClaretCinemaBindings.actions.hud == 'H',
    'if both rollback and normal replay fail, restore the committed Cinema layout, never the unsaved candidate')
assert(env.Toggle(), 'resume ordinary keys for entry failure testing')

failAction = keys.f9
env.Toggle()
assert(keys.c == 'rebuilt' and not keys.h and keys.f9,
    'undo a partially applied Cinema map when entering fails')
env.Toggle()
failAction = 'rebuilt'
env.Toggle()
assert(not keys.c and keys.h and keys.f9,
    'preserve the working Cinema map when restoring the normal map fails')
env.Perform('hud')
dispose()
assert(hud and keys.c == 'rebuilt' and not keys.h and not keys.f9,
    'teardown restores the normal map and removes the temporary toggle')
assert(env.IN_ClearKeyMap == Clear and env.IN_AddKeyMapTable == Add and env.IN_RemoveKeyMapTable == Remove,
    'teardown releases the native map hooks')

dispose = env.Start()
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({G = {action = 'normal G'}})
assert(env.Assign('hud', 'G') and settings.ClaretCinemaBindings.actions.hud == 'G' and writes == 1,
    'allow deliberate overlap and save only the Cinema assignment')
failSave = true
assert(not env.Assign('hud', 'Shift-G') and settings.ClaretCinemaBindings.actions.hud == 'G' and writes == 1,
    'failed saves roll back the preference and pending Cinema layout')
failSave = false
env.Toggle()
assert(not keys.h and not keys['shift-g'] and keys.g:find('Perform("hud")', 1, true),
    'the selected HUD chord replaces H only in Cinema mode')
env.Toggle()
assert(keys.g == 'normal G', 'editing a Cinema chord must not overwrite an ordinary assignment')
assert(env.Clear('G') and writes == 2, 'clearing an assignment persists an explicit unbound state')
dispose()
dispose = env.Start()
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({G = {action = 'normal G'}})
env.Toggle()
assert(not keys.g and not keys.h and keys.f9, 'an explicit unbound value survives reload')
env.Toggle()
assert(not env.Assign('mode', 'G') and keys.g == 'normal G', 'never steal the switch chord from an ordinary action')
assert(env.Assign('mode', 'Ctrl-J') and not keys.f9 and keys['ctrl-j'], 'move the mode key without leaving the old chord active')
failSave = true
assert(not env.Assign('mode', 'Ctrl-K') and keys['ctrl-j'] and not keys['ctrl-k'],
    'restore the previous switch if the preference cannot be saved')
failSave = false
assert(env.Assign('free', 'F6') and not env.Assign('boxes', 'F6'), 'do not overwrite another Cinema command')
assert(env.Assign('faf:lock_zoom', 'F5'), 'native camera actions can use an isolated Cinema chord')
assert(not env.Assign('faf:Render_Unit_Bars', 'F4'), 'duplicate aliases cannot be installed')
assert(env.Assign('faf:pause', 'Shift-F5') and env.Assign('faf:decrease_game_speed', 'Shift-F6')
    and env.Assign('faf:increase_game_speed', 'Shift-F7') and env.Assign('faf:reset_game_speed', 'Shift-F8'),
    'all four game and replay controls can be assigned in a match')
assert(env.Toggle() and keys['ctrl-j'] and keys.f6:find('Perform("free")', 1, true),
    'the new switch stays available in both layouts')
assert(keys.f5 == 'native lock zoom', 'install the unchanged native action instead of a copy of the engine command')
assert(keys['shift-f5'] == 'native pause' and keys['shift-f6'] == 'native slower'
    and keys['shift-f7'] == 'native faster' and keys['shift-f8'] == 'native speed reset',
    'use the same native controls in an active Cinema layout during a match')
console, camera = {}, {}
for _, id in ipairs({'free', 'decals', 'boxes', 'reset', 'ease'}) do env.Perform(id) end
env.Toggle()
assert(table.concat(console, ',') == 'cam_Free,ren_IgnoreDecalLOD,ren_SelectBoxes,cam_Free,ren_IgnoreDecalLOD,ren_SelectBoxes',
    'dispatch and undo the technical console toggles on exit')
assert(table.concat(camera, ',') == 'reset,rotation,disable ease,enable ease', 'dispatch reset and restore easing on exit')
env.IN_AddKeyMapTable({['Ctrl-J'] = {action = 'now occupied'}})
assert(keys['ctrl-j'] == 'now occupied' and keys.f9, 'fall back when the preferred switch becomes occupied')
env.IN_RemoveKeyMapTable({['Ctrl-J'] = true})
assert(keys['ctrl-j'] and not keys.f9, 'restore the preferred switch when it is free again')
dispose()
dispose = env.Start()
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({G = {action = 'normal G'}})
assert(keys['ctrl-j'] and env.Toggle() and keys.f6, 'reload the saved switch and technical bindings together')
env.IN_AddKeyMapTable({F6 = {action = menuAction}})
assert(keys.f6 == menuAction and keys['ctrl-j'], 'prioritize a moved menu shortcut over a Cinema command')
env.IN_RemoveKeyMapTable({F6 = true})
env.IN_AddKeyMapTable({['Ctrl-Alt-Y'] = {action = menuAction}})
assert(keys.f6:find('Perform("free")', 1, true) and keys['ctrl-alt-y'] == menuAction,
    'track menu reassignment during Cinema and restore the formerly shadowed Cinema command')
env.Toggle()
assert(env.Clear('Ctrl-J') and keys.f9 and not keys['ctrl-j'], 'clearing the switch restores automatic selection')
assert(env.Assign('faf:debug_bones', 'F4') and not env.Assign('faf:debug_collision', 'F3'),
    'client visuals can be bound offline without enabling debug, but dbg tools require debug facilities')
dispose()
debugAllowed = true
dispose = env.Start(false)
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({G = {action = 'normal G'}})
assert(env.Toggle() and keys['alt-f2']:find('Perform', 1, true)
    and keys['ctrl-c']:find('Perform', 1, true) and keys['ctrl-v']:find('Perform', 1, true),
    'all offline staging chords use the guarded runtime path')
local before = table.getn(console)
assert(env.Perform('faf:debug_create_unit') and env.Perform('faf:debug_copy_units') and env.Perform('faf:debug_paste_units')
    and console[before + 1] == 'PopupCreateUnitMenu' and console[before + 2] == 'CopySelectedUnitsToClipboard'
    and console[before + 3] == 'ExecutePasteBuffer', 'dispatch the exact FAF offline debug commands')
nativeDefinitions.debug_paste_units.action = 'Wrong command'
assert(not env.Perform('faf:debug_paste_units') and console[before + 4] == nil,
    'do not dispatch an unexpected command supplied under the stock action ID')
nativeDefinitions.debug_paste_units.action = 'ExecutePasteBuffer'
multiplayer = true
before = table.getn(console)
assert(not env.Perform('faf:debug_create_unit') and not env.Perform('faf:debug_copy_units')
    and not env.Perform('faf:debug_paste_units') and table.getn(console) == before,
    'recheck the cheat availability at dispatch rather than trusting a prior snapshot')
dispose()
dispose = env.Start(false)
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({G = {action = 'normal G'}})
assert(env.Toggle() and not keys.f4 and settings.ClaretCinemaBindings.actions['faf:debug_bones'] == 'F4',
    'skip an unavailable saved diagnostic without deleting its preference')
dispose()
dispose = env.Start(true)
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({G = {action = 'normal G'}})
assert(env.Toggle() and keys.f4 == 'native bone names', 'reuse the saved bone binding in a replay')
assert(not keys['alt-f2'] and not keys['ctrl-c'] and not keys['ctrl-v']
    and not env.Perform('faf:debug_create_unit') and not env.Perform('faf:debug_copy_units')
    and not env.Perform('faf:debug_paste_units'), 'never run or install the debug staging keys in a replay')
assert(not env.Assign('hud', 'Alt-F2'), 'do not silently overwrite an unavailable action’s saved chord')
assert(env.Assign('faf:debug_create_unit', '') and env.Assign('hud', 'Alt-F2')
    and keys['alt-f2']:find('Perform("hud")', 1, true),
    'clear an unavailable command explicitly, then reuse its saved chord')
assert(env.Assign('hud', ''), 'keep the explicitly unbound HUD state for the remaining checks')
dispose()

local poses, flights, snaps, spins = 0, 0, 0, {}
local threads, time = {}, 0
local cameraStub = {
    SaveSettings = function()
        poses = poses + 1
        return {Focus = {x = poses, y = 0, z = 0}, Heading = 0, Pitch = 0, Zoom = 1}
    end,
    RestoreSettings = function() end,
    HoldRotation = function() end,
    RevertRotation = function() end,
    MoveTo = function() flights = flights + 1 end,
    Spin = function(self, heading, zoom) table.insert(spins, {heading, zoom}) end,
    SnapTo = function() snaps = snaps + 1 end,
}
env.GetCamera = function() return cameraStub end
env.ForkThread = function(callback) table.insert(threads, coroutine.create(callback)) end
env.WaitFrames = function() coroutine.yield() end
env.GetSystemTimeSeconds = function() return time end
multiplayer = false
dispose = env.Start(false)
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({G = {action = 'normal G'}})
assert(env.Assign('move_origin', 'F1') and env.Assign('move_target', 'F2') and env.Assign('move_play', 'F3'))
assert(env.Assign('pan_origin', 'Shift-F1') and env.Assign('pan_play', 'Shift-F2')
    and env.Assign('spin_origin', 'Shift-F3') and env.Assign('spin_play', 'Shift-F4')
    and env.Assign('motion_stop', 'Shift-F9'))
assert(env.GetChord('move_origin') == 'F1')
env.Perform('move_origin')
assert(poses == 0, 'shortcuts do not execute outside Cinema mode')
assert(env.Toggle() and keys.f1:find('Perform("move_origin")', 1, true)
    and keys.f2:find('Perform("move_target")', 1, true) and keys.f3:find('Perform("move_play")', 1, true))
env.Perform('move_origin')
env.Perform('move_target')
assert(env.RunDrawer('move_jump_origin') and env.RunDrawer('move_jump_target'), 'jump to each captured flight pose')
env.Perform('move_play')
assert(poses == 3 and flights == 0 and snaps == 1,
    'shortcuts capture two poses and start the SnapTo flight from the saved origin')
assert(coroutine.resume(threads[1]), 'the flight thread waits for its first UI frame')
time = 1
assert(coroutine.resume(threads[1]) and snaps == 2,
    'the shortcut drives a frame of SnapTo flight with the runtime clock')
assert(env.Perform('faf:debug_copy_units') and env.Perform('faf:debug_paste_units') and env.GetDirector().IsActive(),
    'copying and pasting in an offline debug game does not stop the flight')
assert(env.Perform('motion_stop') and not env.GetDirector().IsActive(), 'the Stop shortcut still cancels flight')
env.GetDirector().ToggleSteps()
assert(env.Perform('move_append') and env.GetDirector().LastPoint() == 3)
assert(env.Perform('move_play') and env.GetDirector().IsWaiting() and env.Perform('move_next'))
assert(env.Perform('free') and env.Perform('hud') and not hud and env.Perform('move_play'))
assert(env.GetDirector().SetVisual(director.Visual[1], 54))
assert(env.Perform('force_reset') and hud and not env.GetDirector().IsActive() and not env.Perform('move_next')
    and env.GetState() and keys.f1 and env.GetDirector().LastPoint() == 3 and not free
    and env.GetDirector().GetVisual('nearFov') == 80 and camera[table.getn(camera)] == 'rotation',
    'reset cancels the waiting route and applied effects without discarding the route or leaving Cinema')
env.Perform('pan_origin')
env.Perform('pan_play')
env.Perform('motion_stop')
env.Perform('spin_origin')
env.Perform('spin_play')
env.Perform('motion_stop')
assert(flights == 1, 'pan and spin commands use the existing director and shared stop')
assert(spins[1] and spins[2] and not spins[3] and spins[1][1] ~= 0 and spins[2][1] == 0 and spins[2][2] == 0,
    'spin starts and the shared stop cancels rotation')
assert(trackingOff == 1, 'only successful spin start not pan or stop clears stock tracking display')
local changedCount = 0
env.Subscribe('conflict-test', function() changedCount = changedCount + 1 end)
env.IN_AddKeyMapTable({F1 = {action = menuAction}})
local chord, blocked = env.GetChord('move_origin')
assert(chord == 'F1' and blocked and changedCount > 0, 'report a menu conflict without losing the assignment')
env.IN_RemoveKeyMapTable({F1 = true})
chord, blocked = env.GetChord('move_origin')
assert(chord == 'F1' and not blocked, 'clear the conflict when the menu moves away')
env.Unsubscribe('conflict-test')
env.Toggle()
dispose()
dispose = env.Start(true)
assert(env.GetChord('move_origin') == 'F1' and env.GetChord('move_target') == 'F2'
    and env.GetChord('move_play') == 'F3', 'new assignments survive reload')
assert(env.Clear('Ctrl-A'), 'allow clearing a default jump shortcut')
dispose()
dispose = env.Start(true)
assert(not env.GetChord('move_jump_origin'), 'explicitly cleared defaults stay unbound on reload')
dispose()
local preserved = settings.ClaretCinemaBindings
local raw = {toggle = 'F8', other = {future = true}, actions = {
    ['faf:track_unit'] = 'T', ['faf:debug_create_unit'] = 'Ctrl-Shift-U',
    ['faf:debug_copy_units'] = '', unknown = 'ctrl-v', quarantine = {value = 'raw'},
}}
settings.ClaretCinemaBindings = raw
debugMap = {['Alt-F2'] = 'ClaretCore_OpenMenu'}
failSave = true
dispose = env.Start(false)
assert(env.GetChord('faf:track_unit') == 'T' and settings.ClaretCinemaBindings == raw and not raw.stagingDefaults,
    'a failed default save restores the same profile and keeps the previous live chord')
dispose()
failSave = false
dispose = env.Start(false)
local upgraded = settings.ClaretCinemaBindings
assert(env.GetChord('faf:track_unit') == 'R' and env.GetChord('faf:debug_create_unit') == 'Ctrl-Shift-U'
    and not env.GetChord('faf:debug_copy_units') and not env.GetChord('faf:debug_paste_units')
    and env.GetChord('motion_stop') == 'Ctrl-X',
    'change the old track default but preserve an explicit clear and conflicts with existing normalized chords')
assert(upgraded ~= raw and upgraded.stagingDefaults == 1 and upgraded.toggle == 'F8'
    and upgraded.other == raw.other and upgraded.actions.quarantine == raw.actions.quarantine
    and raw.actions['faf:track_unit'] == 'T', 'save a copied record without rewriting unknown metadata')
assert(env.Assign('faf:track_unit', 'T'), 'allow an explicit override back to the old chord')
dispose()
debugMap = {}
dispose = env.Start(false)
assert(env.GetChord('faf:track_unit') == 'T' and env.GetChord('faf:debug_create_unit') == 'Ctrl-Shift-U',
    'the one-time upgrade does not override user edits or retry a skipped conflict later')
dispose()
settings.ClaretCinemaBindings = {actions = {hud = 'G', move_origin = 'F1'}}
dispose = env.Start(true)
assert(env.GetChord('move_origin') == 'F1' and not env.GetChord('move_target')
    and not env.GetChord('move_play'), 'existing profiles never acquire missing defaults')
dispose()
settings.ClaretCinemaBindings = preserved
settings.ClaretCinemaBindings = {stagingDefaults = 1, actions = {
    move_target = 'Ctrl-W', move_append = 'Ctrl-E', move_origin = 'F1', move_jump_origin = '',
    ['faf:debug_copy_units'] = 'Ctrl-Shift-C', ['faf:debug_paste_units'] = 'Ctrl-Shift-V',
    boxes = 'Ctrl-V', decals = 'V',
}}
dispose = env.Start(false)
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({G = {action = 'normal'}, ['Ctrl-E'] = {action = 'ordinary Ctrl-E'}})
assert(env.GetChord('move_target') == 'Ctrl-W' and env.GetChord('move_append') == 'Ctrl-E'
    and not env.GetChord('move_next') and env.GetChord('force_reset') == 'Ctrl-CapsLock',
    'new shortcuts fill free slots only and never reinterpret an old W')
assert(env.Toggle())
failSave = true
assert(not env.ApplyDefaults() and keys['ctrl-w']:find('move_target'), 'rollback the whole active layout on save failure')
failSave = false
assert(env.ApplyDefaults() and keys['ctrl-w']:find('move_append') and keys['ctrl-e']:find('move_remove_last')
    and keys['alt-e']:find('move_clear') and not keys['ctrl-a']
    and keys.f1:find('move_origin') and keys['ctrl-c']:find('debug_copy') and keys['ctrl-shift-v']:find('debug_paste')
    and keys.v:find('decals') and keys['ctrl-v']:find('boxes'), 'upgrade old defaults without losing edits or clears')
local route = env.GetDirector()
assert(env.Perform('move_origin') and env.Perform('move_append'))
local b = route.Point(2)
assert(env.Perform('move_append') and env.Perform('move_append') and route.LastPoint() == 4
    and route.Point(2) == b and route.Point(3) ~= route.Point(4), 'repeated Ctrl+W appends C and D without replacing B')
route.ToggleSteps()
assert(env.Assign('move_next', 'J'))
assert(env.SetAutoHideHud(true) and env.Perform('move_play') and route.IsWaiting() and not hud)
assert(env.Perform('move_remove_last') and route.LastPoint() == 3 and not route.Point(4) and route.Point(2) == b
    and route.IsWaiting() and not hud, 'Ctrl+E removes only the last saved point and leaves playback alone')
assert(env.Perform('move_clear') and not route.IsActive() and route.LastPoint() == 0
    and not route.Point(1) and not route.Point(2) and not route.Point(3) and not route.Get('move', 'useOrigin')
    and hud and env.GetState(), 'Alt+E stops the route, restores the HUD, and clears all points without leaving Cinema')
assert(env.Perform('move_append') and route.Point(1) and not route.Point(2), 'the next Ctrl+W starts over at A')
assert(env.Perform('move_remove_last') and route.LastPoint() == 0 and not route.Get('move', 'useOrigin')
    and not env.Perform('move_remove_last'), 'Ctrl+E can remove A and is safe on an empty route')
assert(env.Perform('move_append'))
assert(env.Perform('move_append') and env.Perform('move_play') and not hud)
local cmdWarn = commandEnv.WARN
commandEnv.WARN = env.WARN
failHudRestore = true
local ok, failure = env.Perform('move_clear')
commandEnv.WARN = cmdWarn
assert(not ok and failure == 'cinema.hud_restore_failed' and route.LastPoint() == 0 and not route.IsActive() and not hud,
    'a failed HUD restore is reported without undoing route clear')
local restoreHud = threads[#threads]
assert(coroutine.resume(restoreHud) and coroutine.resume(restoreHud) and hud and env.SetAutoHideHud(false))
assert(env.Toggle() and keys['ctrl-e'] == 'ordinary Ctrl-E' and not env.Perform('move_clear'),
    'cleaning a route never changes the normal keyboard layout')
dispose()
local previousRoute = {stagingDefaults = 1, routeDefaults = 1, actions = {caster = 'Alt-V', move_append = 'Ctrl-W'}}
settings.ClaretCinemaBindings = previousRoute
dispose = env.Start(false)
assert(env.GetChord('move_remove_last') == 'Ctrl-E' and env.GetChord('move_clear') == 'Alt-E'
    and settings.ClaretCinemaBindings.routeDefaults == 3 and previousRoute.routeDefaults == 1,
    'add both free chords to established profiles')
assert(env.Clear('Alt-E'))
dispose()
dispose = env.Start(false)
assert(not env.GetChord('move_clear'), 'an explicit clear survives reload')
dispose()
settings.ClaretCinemaBindings = {stagingDefaults = 1, routeDefaults = 1, actions = {caster = 'Alt-V', pan_play = 'Ctrl-E'}}
dispose = env.Start(false)
assert(env.GetChord('pan_play') == 'Ctrl-E' and not env.GetChord('move_remove_last')
    and env.GetChord('move_clear') == 'Alt-E', 'never reclaim an occupied Ctrl+E')
dispose()
settings.ClaretCinemaBindings = {stagingDefaults = 1, routeDefaults = 1, actions = {caster = 'Alt-V', move_target = 'Ctrl-W'}}
dispose = env.Start(false)
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({G = {action = 'normal'}})
assert(env.ApplyDefaults() and env.GetChord('move_target') == 'Ctrl-W' and not env.GetChord('move_append')
    and env.GetChord('move_remove_last') == 'Ctrl-E' and env.GetChord('move_clear') == 'Alt-E',
    'one intentional Set B assignment is not the old default pair')
dispose()
settings.ClaretCinemaBindings = {stagingDefaults = 1, routeDefaults = 2, actions = {
    move_clear = 'Ctrl-E', pan_play = 'Alt-E',
}}
dispose = env.Start(false)
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({G = {action = 'normal'}})
assert(env.ApplyDefaults() and env.GetChord('move_clear') == 'Ctrl-E' and not env.GetChord('move_remove_last')
    and env.GetChord('pan_play') == 'Alt-E', 'keep the old clear chord when Alt+E is taken')
assert(env.Clear('Alt-E') and env.ApplyDefaults() and env.GetChord('move_clear') == 'Alt-E'
    and env.GetChord('move_remove_last') == 'Ctrl-E' and not env.GetChord('pan_play'),
    'move the old shortcut pair only on explicit request with both keys available')
dispose()
settings.ClaretCinemaBindings = {stagingDefaults = 1, routeDefaults = 2, actions = {move_clear = 'Ctrl-E'}}
settings.ClaretCinemaHudKey = 'Alt-E'
dispose = env.Start(false)
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({G = {action = 'normal'}})
assert(env.Toggle() and env.ApplyDefaults() and env.GetChord('hud') == 'Alt-E'
    and keys['alt-e']:find('"hud"') and keys['ctrl-e']:find('move_clear') and not env.GetChord('move_remove_last'),
    'an explicit upgrade preserves the legacy HUD key in the active layout')
dispose()
settings.ClaretCinemaHudKey = nil
settings.ClaretCinemaBindings = preserved

local function Catalogue(isReplay, isMultiplayer, debugAllowed)
    local result = {}
    local mockMapper = {
        GetKeyActions = function() return nativeDefinitions end,
        GetActionName = function(id) return id end,
    }
    for _, choice in ipairs(native.Build(commandEnv.Choices, mockMapper, isReplay, isMultiplayer, debugAllowed)) do
        assert(not result[choice.id], 'catalogue entries have stable unique IDs')
        result[choice.id] = choice
    end
    return result
end
local live = Catalogue(false, true, false)
local replay = Catalogue(true, false, false)
local offlineDebug = Catalogue(false, false, true)
assert(live['faf:debug_bones'].reason == 'cinema.needs_local_view'
    and replay['faf:debug_bones'].definition.action == 'native bone names'
    and not replay['faf:debug_bones'].reason and not live['faf:show_fps'].reason,
    'distinguish replay/offline rendering diagnostics from client FPS')
assert(replay['faf:debug_collision'].reason == 'cinema.needs_offline_debug'
    and not offlineDebug['faf:debug_collision'].reason, 'only install dbg visualization in an offline debug session')
assert(not live['faf:pause'].reason and not replay['faf:pause'].reason,
    'Cinema does not add a context restriction to the native pause action')
assert(replay['faf:lock_zoom'].definition.repeatable and not replay['faf:cam_free'] and not replay['faf:Render_Unit_Bars'],
    'preserve native flags and omit aliases of existing actions')

local freeCamera = commandEnv.Create()
assert(freeCamera.Run('free') and free and freeCameraWrites == 0, 'use only the native command on free-camera entry')
assert(freeCamera.Run('free') and not free and freeCameraWrites == 0,
    'never capture or restore a pose during the native free-camera transition')

-- Retired camera presets remain in the profile without reserving any keys.
local jipFly = 'UI_Lua import("/mods/fa-casting-cinematics/src/Actions.lua").MoveToRight()'
env.SessionIsReplay = function() return true end
env.IsObserver = function() return false end
settings.ClaretCinemaBindings = {stagingDefaults = 1, routeDefaults = 1, casterCameraDefaults = 2, actions = {
    move_next = 'V', motion_stop = 'Ctrl-X', hud = 'A',
    caster_zoom_1 = 'A', caster_zoom_2 = '', caster_fly_right = 'E', caster_manual = 'Alt-V',
}}

local presentationPose = {Focus = {x = 30, y = 0, z = 25}, Heading = 0, Pitch = 0, Zoom = 60}
local clearedShow, shownFinal, showSpawnCards, mirrorSecondTeam = 0, false, nil, nil
local presentation = {
    points = {presentationPose, presentationPose}, maximum = 100,
    Clear = function() clearedShow = clearedShow + 1; shownFinal = false end,
    Clearance = function() end, Leave = function() end, Depart = function() end,
    Arrive = function() return function() return presentationPose end end,
    Matchup = function() shownFinal = true end,
}
local game = {gameUIHidden = false}
game.HideGameUI = function(state) game.gameUIHidden = state == 'on' end
prefs.GetOption = function() return false end
local pendingSurvey, surveyCancelled
local sampledStarts, missingPlayers = {}, {}
local openingSnapshot = {}
local receivedOpening, cancelledOpening
local casterImport = env.import
env.import = function(path)
    if path == '/mods/ClaretCinema/modules/Caster.lua' then
        return {
            CaptureOpeningStarts = function()
                return openingSnapshot, function() cancelledOpening = true end
            end,
            ResolveStarts = function(_, opening)
                receivedOpening = opening
                return sampledStarts, missingPlayers
            end,
            SearchCommanders = function(positions, missing, callback)
                assert(positions == sampledStarts and missing == missingPlayers)
                pendingSurvey = callback
                return function() surveyCancelled = true end
            end,
            Build = function(positions, camera, scale, classic, layout, labels, mirror)
                assert(positions == sampledStarts)
                showSpawnCards, mirrorSecondTeam = labels, mirror
                return presentation
            end,
        }
    end
    if path == '/lua/ui/game/gamemain.lua' then return game end
    return casterImport(path)
end
commandEnv.import = env.import
dispose = env.Start(true)
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({E = {action = jipFly}})
assert(env.GetChord('caster') == 'Alt-V' and not env.GetChord('caster_fly_right')
    and not env.GetChord('caster_manual') and env.GetChord('hud') == 'A')
assert(not env.GetAssignment('E') and env.Assign('hud', 'E'))
local stored = settings.ClaretCinemaBindings.actions
assert(stored.caster_fly_right == 'E' and stored.caster_zoom_2 == '' and stored.caster_manual == 'Alt-V')
assert(env.RunDrawer('caster') and env.GetDirector().IsWaiting() and env.IsCasterPresenting(), 'arm the intro')
assert(env.GetShowSpawnCards() and showSpawnCards and env.GetMirrorSecondTeam() and mirrorSecondTeam,
    'show map labels and mirror the fallback roster by default')
assert(not keys.e and not env.Perform('caster_fly_right'), 'retired camera keys are not installed during the intro')
assert(env.Perform('move_next') and not env.GetDirector().IsWaiting())
local drift = threads[#threads]
assert(coroutine.resume(drift))
time = time + 10
assert(coroutine.resume(drift) and env.GetDirector().IsWaiting(), 'the card drifts while waiting for the next player')
assert(env.Perform('caster') and not env.IsCasterPresenting() and not env.GetState() and keys.e == jipFly,
    'stopping the intro restores normal controls if the drawer temporarily entered Cinema')
assert(env.Toggle() and keys.e:find('Perform("hud")', 1, true))
assert(env.Perform('caster') and not keys.e)
assert(env.Perform('motion_stop') and env.GetState() and keys.e:find('Perform("hud")', 1, true),
    'stopping the intro restores prior Cinema controls when they were already active')
assert(env.Assign('move_next', 'J') and env.Toggle() and env.RunDrawer('caster') and keys.j:find('Perform("move_next")', 1, true),
    'restart from the ordinary layout with a rebound Next shortcut')
local function Reveal()
    assert(env.Perform('move_next'))
    local firstLeg = threads[#threads]
    assert(coroutine.resume(firstLeg))
    time = time + 10
    assert(coroutine.resume(firstLeg) and env.GetDirector().IsWaiting())
    assert(env.Perform('move_next'))
    local finale = threads[#threads]
    assert(coroutine.resume(finale))
    time = time + 10
    assert(coroutine.resume(finale) and coroutine.resume(finale) and shownFinal, 'display the final VS panel')
    assert(coroutine.status(finale) == 'dead', 'no timer or camera loop runs while showing the board')
end
Reveal()
time = time + 60
assert(shownFinal and env.IsCasterPresenting() and env.GetState() and game.gameUIHidden)
assert(env.Perform('move_next'))
local outro = threads[#threads]
assert(coroutine.resume(outro) and coroutine.resume(outro) and not env.IsCasterPresenting()
    and not env.GetState() and not game.gameUIHidden and keys.e == jipFly and not keys.j and clearedShow == 3,
    'Next dismisses the board without animation and restores the HUD and previous ordinary layout')
assert(env.SetShowSpawnCards(false) and settings.ClaretCinemaShowSpawnCards == false)
assert(env.SetMirrorSecondTeam(false) and settings.ClaretCinemaMirrorSecondTeam == false)
failSave = true
assert(not env.SetShowSpawnCards(true) and not env.GetShowSpawnCards() and settings.ClaretCinemaShowSpawnCards == false)
failSave = false
assert(env.RunDrawer('caster') and showSpawnCards == false and mirrorSecondTeam == false,
    'pass the saved map and roster settings to the presentation')
Reveal()
assert(env.Perform('motion_stop') and not shownFinal and clearedShow == 4 and not env.GetState()
    and not game.gameUIHidden, 'Stop also cleans up an indefinitely held board')
local playerKey, teamKey = 'ClaretCinemaPlayerCardPosition', 'ClaretCinemaTeamListPosition'
assert(env.SetCardPosition('player', {x = 0.7, y = 0.6}) and env.SetCardPosition('team', {x = 0.8, y = 0.45}))
assert(settings[playerKey].x == 0.7 and settings[teamKey].y == 0.45)
failSave = true
assert(not env.SetCardPosition('player') and env.GetCardPosition('player').y == 0.6 and settings[playerKey].x == 0.7)
failSave = false
assert(not env.SetCardPosition('player', {x = -1, y = 0.5}) and env.SetCardPosition('player')
    and not settings[playerKey] and settings[teamKey].y == 0.45)
settings[playerKey] = {x = 'invalid', y = 0.5}
assert(not env.SetCardPosition('player', {x = 0.7, y = 0.6}) and settings[playerKey].x == 'invalid')
assert(env.SetCardScale(125, 'player') and env.SetCardScale(130, 'player') and not env.SetCardScale(131, 'player')
    and env.GetCardScale('player') == 130, 'accept old scale values and five-point increments')
local previousWrites = writes
local beforeZoom = #console
env.OnUIReady()
assert(env.GetZoomMode() == 'standard' and console[beforeZoom + 1] == 'cam_ZoomSpeedLarge 4'
    and console[beforeZoom + 2] == 'cam_ZoomSpeedSmall 0.4', 'default to slower native zoom in a replay')
assert(env.Toggle() and not env.GetState() and env.GetZoomMode() == 'standard' and keys.e == jipFly,
    'zoom does not depend on the Cinema keyboard')
assert(env.SetZoomMode('vanilla') and console[beforeZoom + 3] == 'cam_ZoomSpeedLarge 5'
    and console[beforeZoom + 4] == 'cam_ZoomSpeedSmall 0.5' and writes == previousWrites + 1
    and settings.ClaretCinemaZoomMode == 'vanilla')
assert(env.SetZoomMode('vanilla') and not env.SetZoomMode('unknown') and #console == beforeZoom + 4
    and writes == previousWrites + 1, 'repeating a saved mode or passing an invalid mode has no side effects')
assert(env.SetZoomMode('smooth') and env.GetZoomMode() == 'smooth' and keys.e == jipFly
    and console[beforeZoom + 5] == 'cam_ZoomSpeedLarge 2.5'
    and console[beforeZoom + 6] == 'cam_ZoomSpeedSmall 0.25' and writes == previousWrites + 2
    and settings.ClaretCinemaZoomMode == 'smooth')
failSave = true
assert(not env.SetZoomMode('standard') and settings.ClaretCinemaZoomMode == 'smooth'
    and env.GetZoomMode() == 'smooth' and console[#console - 1] == 'cam_ZoomSpeedLarge 2.5'
    and console[#console] == 'cam_ZoomSpeedSmall 0.25', 'failed persistence restores profile and engine mode')
failSave = false
settings.ClaretCinemaClickZoom = 650 -- Older profiles may still carry the retired preference.
missingPlayers[1] = {id = 2, name = 'ARMY_2'}
assert(env.RunDrawer('caster') and pendingSurvey and env.IsCasterPresenting() and not env.GetDirector().IsWaiting())
assert(receivedOpening == openingSnapshot, 'pass the opening snapshot to a late presentation')
pendingSurvey(true)
assert(env.GetDirector().IsWaiting() and env.RunDrawer('motion_stop'))
assert(env.RunDrawer('caster') and env.RunDrawer('motion_stop') and surveyCancelled)
pendingSurvey(false)
assert(not env.IsCasterPresenting(), 'cancel acquisition without leaving a presentation pending')
assert(env.Toggle() and env.GetState())
local mapView = {IsHidden = function() return false end, HitTest = function() return true end}
worldViews.WorldCamera = mapView
env.GetMouseScreenPos = function() return {148, 92} end
env.GetActiveBuildTemplate = function() return nil end
env.Vector2 = function(x, y) return {x, y} end
local projectedX = 200
env.UnProject = function(origin, point)
    assert(origin == mapView and point[1] == 148 and point[2] == 92)
    return {projectedX, 6, 300}
end
env.GetMouseWorldPos = function() error('minimap must not reuse the main view cursor position') end
local destination, pointZoom
local snap = cameraStub.SnapTo
cameraStub.GetMinZoom = function() return 0.1 end
cameraStub.GetMaxZoom = function() return 10 end
cameraStub.SnapTo = function(_, focus, _, zoom) destination, pointZoom = focus, zoom end
assert(env.CameraPointClick(mapView, {MouseX = 148, MouseY = 92}, true))
local clickedFlight = threads[#threads]
assert(coroutine.resume(clickedFlight))
assert(env.Perform('move_clear') and env.GetDirector().IsPointFlight(), 'clearing route points does not stop click-to-fly')
local wheel = {WheelRotation = 120, WheelDelta = 120}
assert(env.CameraWheel(wheel))
time = time + 0.02
assert(coroutine.resume(clickedFlight) and pointZoom < 1 and pointZoom > 0.999,
    'forward the Smooth mode to the point flight rather than using Standard')
time = time + 10
assert(coroutine.resume(clickedFlight) and destination[1] == 200 and destination[3] == 300
    and destination[2] == 0 and math.abs(pointZoom - 1 / 1.15) < 0.001)
assert(not env.CameraWheel(wheel), 'the next wheel input after landing follows the ordinary camera path')
cameraStub.GetMaxZoom = function() return 800 end
local middle = {MouseX = 148, MouseY = 92, Modifiers = {Middle = true}}
assert(not keys.middlemouse, 'keep the flight tap out of the native map so holding MiddleMouse still pans')
local fly = assert(env.PrepareMiddleClick(mapView, middle, false))
assert(not env.GetDirector().IsActive(), 'preparing a middle press does not fly')
projectedX = 500
assert(fly())
local mainFlight = threads[#threads]
assert(coroutine.resume(mainFlight))
time = time + 10
assert(coroutine.resume(mainFlight) and destination[1] == 200 and destination[2] == 0 and pointZoom == 1,
    'use the press-time destination and current camera height and zoom despite retired profile data')
assert(env.Assign('move_cursor', 'Ctrl-MiddleMouse') and not keys['ctrl-middlemouse'])
assert(not env.PrepareMiddleClick(mapView, middle, false))
middle.Modifiers.Ctrl = true
fly = assert(env.PrepareMiddleClick(mapView, middle, false))
assert(env.Assign('move_cursor', 'F7') and not fly() and not env.PrepareMiddleClick(mapView, middle, false)
    and keys.f7:find('Perform("move_cursor")', 1, true), 'rebind the real command and cancel the old pending tap')
assert(not env.Perform('move_cursor'), 'do not fly from a bound key while camera input is locked')
worldInputLocked = false
assert(env.Perform('move_cursor'))
local keyFlight = threads[#threads]
assert(coroutine.resume(keyFlight))
time = time + 10
assert(coroutine.resume(keyFlight) and destination[1] == 500 and destination[2] == 0 and pointZoom == 1,
    'a rebound key flies to the current cursor position at the current height')
worldInputLocked = true
assert(env.Assign('move_cursor', 'MiddleMouse'))
middle.Modifiers.Ctrl = nil
fly = assert(env.PrepareMiddleClick(mapView, middle, false))
assert(env.Toggle() and not fly() and not env.PrepareMiddleClick(mapView, middle, false),
    'ignore a pending press if Cinema shortcuts were switched off')
assert(env.Clear('MiddleMouse') and settings.ClaretCinemaBindings.actions.move_cursor == '')
cameraStub.SnapTo = snap
dispose()
assert(cancelledOpening, 'cancel the opening survey at UI teardown')
assert(console[#console - 1] == 'cam_ZoomSpeedLarge 5' and console[#console] == 'cam_ZoomSpeedSmall 0.5'
    and keys.e == jipFly and settings.ClaretCinemaZoomMode == 'smooth',
    'restore stock engine rates and ordinary keys without changing the saved zoom mode')
env.SessionIsReplay = function() return false end
dispose = env.Start(false)
assert(not env.GetShowSpawnCards() and not env.GetMirrorSecondTeam() and env.GetCardScale('player') == 130
    and not env.GetChord('move_cursor'), 'restore presentation settings and a cleared shortcut from the profile')
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({E = {action = jipFly}})
env.OnUIReady()
assert(not env.SetZoomMode('smooth') and env.GetZoomMode() == 'vanilla' and not env.RunDrawer('caster'),
    'players cannot use replay and observer controls')
dispose()
env.IsObserver = function() return true end
dispose = env.Start(false, true)
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({E = {action = jipFly}})
local beforeReload = writes
env.OnUIReady()
assert(not env.GetCardPosition('player') and env.GetCardPosition('team').y == 0.45
    and settings[playerKey].x == 'invalid' and writes == beforeReload,
    'reload a valid position without rewriting malformed data for the other panel')
assert(env.GetZoomMode() == 'smooth' and writes == beforeReload and settings.ClaretCinemaClickZoom == 650
    and console[#console - 1] == 'cam_ZoomSpeedLarge 2.5' and console[#console] == 'cam_ZoomSpeedSmall 0.25',
    'reload the wheel zoom preference without rewriting the retired setting')
surveyCancelled = false
assert(env.RunDrawer('caster') and env.IsCasterPresenting(), 'find missing commanders as a live observer')
dispose()
assert(surveyCancelled and not env.IsCasterPresenting(), 'cancel observer commander probing on exit')
settings.ClaretCinemaClickZoom, settings.ClaretCinemaZoomMode = 'bad', 'unknown'
dispose = env.Start(false, true)
env.IN_ClearKeyMap()
env.IN_AddKeyMapTable({E = {action = jipFly}})
env.OnUIReady()
assert(env.GetZoomMode() == 'standard' and not env.SetZoomMode('smooth')
    and settings.ClaretCinemaClickZoom == 'bad' and settings.ClaretCinemaZoomMode == 'unknown',
    'fall back safely while preserving malformed profile data')
dispose()

-- Stock main Enter opens chat without an ordinary key-map entry.
-- New global mode assignments must not treat it as free. Preserve persisted
-- legacy choices and isolated Cinema-only assignments without profile migration.
do
    local oldSettings, oldWrites = settings, writes
    settings = {ClaretCinemaBindings={stagingDefaults=1,routeDefaults=3,toggle='F9',actions={hud='H',caster='',move_cursor=''}}}
    keyMap, debugMap = {}, {}
    local d = env.Start(false)
    env.IN_ClearKeyMap();env.IN_AddKeyMapTable({A={action='native'}})
    local before = writes
    local name,busy,locKey = env.GetNormalAction('Enter')
    assert(busy and not name and locKey=='cinema.native_chat', 'report stock implicit Enter even without ordinary map')
    local ok,reason = env.Assign('mode','Enter')
    assert(not ok and reason=='cinema.enter_switch_reserved' and writes==before
        and not keys.enter and keys.f9 and settings.ClaretCinemaBindings.toggle=='F9',
        'new mode must not replace normal implicit chat')
    assert(env.Assign('hud','Enter') and keys.enter==nil, 'Cinema-only Enter is explicitly assignable')
    assert(env.Toggle() and keys.enter and env.Toggle() and not keys.enter, 'isolated Enter only affects Cinema layout')
    assert(env.Assign('mode','Ctrl-Enter'), 'modified Enter is not the implicit main Enter')
    d()

    settings = {ClaretCinemaBindings={stagingDefaults=1,routeDefaults=3,toggle='Enter',actions={hud='H',caster='',move_cursor=''}}}
    before=writes
    d=env.Start(false)
    env.IN_ClearKeyMap();env.IN_AddKeyMapTable({A={action='native'}})
    assert(keys.enter and settings.ClaretCinemaBindings.toggle=='Enter' and writes==before,
        'keep explicitly saved legacy switch without silent migration')
    assert(env.Clear('Enter') and not keys.enter and settings.ClaretCinemaBindings.toggle==nil and writes==before+1,
        'an explicit clear returns to stock implicit chat')
    d()
    settings,writes=oldSettings,oldWrites
end

local clicks, wheels, stockEvents, forwards = 0, 0, 0, 0
local useCinemaInput, cameraLocked = true, false
local view = {
    _cameraName = 'WorldCamera',
    HitTest = function() return true end,
    HandleEvent = function() stockEvents = stockEvents + 1; return false end,
}
local mini = {_cameraName = 'MiniMap', HandleEvent = view.HandleEvent}
local clickedView, clickedMinimap
local timers, heldMiddle, buttonChecks, uiTime = {}, false, 0, 0
local boundMiddleCtrl = false
local function TrackClick(origin, isMini)
    clicks, clickedView, clickedMinimap = clicks + 1, origin, isMini
    return useCinemaInput
end
local viewHook = setmetatable({
    CreateMainWorldView = function() return view end,
    RegisterWorldView = function() end,
    UnregisterWorldView = function() end,
    GetWorldViews = function() return {WorldCamera = view, MiniMap = mini} end,
    IsInputLocked = function() return cameraLocked end,
    IsKeyDown = function(key)
        assert(key == 4, 'sample the native MiddleMouse key')
        buttonChecks = buttonChecks + 1
        return heldMiddle
    end,
    GetSystemTimeSeconds = function() return uiTime end,
    ForkThread = function(callback)
        local timer = coroutine.create(callback)
        table.insert(timers, timer)
        local ok, frames = coroutine.resume(timer)
        assert(ok and frames == 1, 'schedule the first UI frame on press')
    end,
    WaitFrames = coroutine.yield,
    ForwardMouseWheelInput = function() forwards = forwards + 1 end,
    MarkStartPositions = function()
        local previous = view.HandleEvent
        view.HandleEvent = function(self, event) previous(self, event) end
    end,
    SessionIsReplay = function() return true end,
    import = function()
        return {
            RememberStarts = function() end,
            CameraPointClick = function(origin, _, isMini) return TrackClick(origin, isMini) end,
            PrepareMiddleClick = function(origin, event, isMini)
                if useCinemaInput and (event.Modifiers.Ctrl == true) == boundMiddleCtrl then
                    return function() TrackClick(origin, isMini) end
                end
            end,
            CameraWheel = function() wheels = wheels + 1; return useCinemaInput end,
        }
    end,
}, {__index = _G})
assert(loadfile('../mods/ClaretCinema/hook/lua/ui/game/worldview.lua', 't', viewHook))()
assert(viewHook.CreateMainWorldView() == view)
viewHook.MarkStartPositions()
local function MiddlePress(origin, modifiers)
    heldMiddle = true
    assert(not origin:HandleEvent({Type = 'ButtonPress', Modifiers = modifiers or {Middle = true}}))
end
local function MiddleRelease(origin)
    heldMiddle = false
    assert(not origin:HandleEvent({Type = 'ButtonRelease', Modifiers = {}}))
end
local function AdvanceTimer(index, frames)
    local timer = assert(timers[index])
    for _ = 1, frames do
        uiTime = uiTime + 1 / 30
        if coroutine.status(timer) ~= 'dead' then
            local ok, wait = coroutine.resume(timer)
            assert(ok and (wait == 1 or coroutine.status(timer) == 'dead'), 'wait one frame or finish')
        end
    end
end
MiddlePress(view)
assert(clicks == 0 and stockEvents == 1 and buttonChecks == 0 and #timers == 1,
    'a press reaches FAF immediately but schedules one delayed check, even after the marker hook')
MiddleRelease(view)
AdvanceTimer(1, 4)
assert(clicks == 0 and buttonChecks == 0, 'do not sample the button before the deadline')
AdvanceTimer(1, 1)
assert(stockEvents == 2 and clicks == 1 and buttonChecks == 1,
    'a quick tap flies only after the delayed sample')
assert(clickedView == view and not clickedMinimap)
MiddlePress(view)
assert(not view:HandleEvent({Type = 'MouseMotion', Modifiers = {Middle = true}}))
local holdStart = uiTime
AdvanceTimer(2, 5)
assert(clicks == 1 and buttonChecks == 2, 'at 30 FPS sample on frame five, not at a later batch')
uiTime = holdStart + 0.18
MiddleRelease(view)
assert(stockEvents == 5 and clicks == 1 and #timers == 2,
    'a held middle press passes its full pan gesture to FAF and never flies on release')
viewHook.RegisterWorldView(mini)
assert(mini:HandleEvent({Type = 'ButtonPress', Modifiers = {Left = true}})
    and mini:HandleEvent({Type = 'ButtonRelease', Modifiers = {Left = true}})
    and clicks == 2 and clickedView == mini and clickedMinimap and stockEvents == 5 and #timers == 2,
    'project a minimap click from the minimap and consume its native pan')
MiddlePress(view)
MiddleRelease(view)
MiddlePress(mini)
MiddleRelease(mini)
AdvanceTimer(3, 5)
assert(clicks == 2 and buttonChecks == 2)
AdvanceTimer(4, 5)
assert(clicks == 3 and buttonChecks == 3 and clickedView == mini and clickedMinimap,
    'a newer middle press replaces the pending press across world views')
MiddlePress(view)
MiddleRelease(view)
cameraLocked = true
AdvanceTimer(5, 5)
assert(clicks == 3 and buttonChecks == 3)
MiddlePress(view)
MiddleRelease(view)
assert(#timers == 5, 'respect the world input lock both at press and at wake')
cameraLocked = false
MiddlePress(view, {Middle = true, Ctrl = true})
MiddleRelease(view)
assert(#timers == 5, 'leave modified middle presses to FAF')
MiddlePress(view)
MiddleRelease(view)
assert(mini:HandleEvent({Type = 'ButtonPress', Modifiers = {Left = true}})
    and mini:HandleEvent({Type = 'ButtonRelease', Modifiers = {Left = true}}))
AdvanceTimer(6, 5)
assert(clicks == 4 and buttonChecks == 3 and clickedView == mini,
    'a newer minimap click is immediate and cannot be redirected by an older middle tap')
MiddlePress(view)
MiddleRelease(view)
viewHook.UnregisterWorldView(view)
AdvanceTimer(7, 5)
assert(clicks == 4 and buttonChecks == 3, 'a retired view cannot launch a delayed flight')
viewHook.RegisterWorldView(view)
local beforeWheel = stockEvents
local wheel = {Type = 'WheelRotation', WheelRotation = 120, WheelDelta = 120}
assert(view:HandleEvent(wheel))
viewHook.ForwardMouseWheelInput(wheel)
assert(wheels == 2 and forwards == 0 and stockEvents == beforeWheel, 'handle wheel events on the world and on forwarding panels')
useCinemaInput = false
assert(not view:HandleEvent(wheel))
viewHook.ForwardMouseWheelInput(wheel)
assert(wheels == 4 and forwards == 1 and stockEvents == beforeWheel + 1, 'fall back to stock when there is no Cinema flight')
MiddlePress(view)
MiddleRelease(view)
assert(#timers == 7 and clicks == 4, 'no timer runs if Cinema does not accept a point flight')
useCinemaInput, boundMiddleCtrl = true, true
MiddlePress(view, {Middle = true, Ctrl = true})
MiddleRelease(view)
AdvanceTimer(8, 5)
assert(clicks == 5, 'offer a modified middle tap to the configured flight shortcut')

print('PASS: Cinema isolates input, preserves ordinary bindings, and saves only its own settings')
