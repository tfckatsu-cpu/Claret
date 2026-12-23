table.getn = table.getn or function(t) return #t end
local hud, visible, locked, failures = true, true, false, 0
local jobs, flight = {}, nil
local cursor = {}
local currentCursor = cursor
function cursor:Hide() visible = false end
function cursor:Show()
    if failures > 0 then failures = failures - 1; error('cursor unavailable') end
    visible = true
end
local commandEnv = setmetatable({
    WARN = function() end,
    ConExecute = function(value) if value:match('^ren_UI ') then hud = value == 'ren_UI true' end end,
}, {__index = _G})
assert(loadfile('../mods/ClaretCinema/modules/Commands.lua', 't', commandEnv))()
local mode = {
    Configure = function() return true end,
    Disable = function() return true end,
}
local dockPreferences = setmetatable({}, {__index = _G})
assert(loadfile('../mods/ClaretCinema/modules/DockPreferences.lua', 't', dockPreferences))()
local stubs = {
    ['/mods/ClaretCinema/modules/DockPreferences.lua'] = dockPreferences,
    ['/mods/ClaretCinema/modules/Commands.lua'] = commandEnv,
    ['/mods/ClaretCinema/modules/NativeActions.lua'] = {Build = function() return {} end, GuardedCommand = function() end},
    ['/mods/ClaretCinema/modules/KeyboardLayout.lua'] = {IsAssignable = function() return false end},
    ['/mods/ClaretCinema/modules/InputMode.lua'] = {Create = function() return mode end},
    ['/mods/ClaretCinema/modules/Director.lua'] = {Create = function(a, b, c, d, e, callback)
        flight = callback
        return {Destroy = function() callback(false) end}
    end},
    ['/lua/keymap/keymapper.lua'] = {NormalizeKeyBinding = function(key) return key end},
    ['/lua/ui/game/worldview.lua'] = {IsInputLocked = function() return locked end},
    ['/lua/user/prefs.lua'] = {GetFromCurrentProfile = function(key)
        if key == 'ClaretCinemaAutoHideHud' then return true end
        if key == 'ClaretCinemaBindings' then
            return {stagingDefaults = 1, routeDefaults = 3, actions = {caster = 'Alt-V', move_cursor = 'MiddleMouse'}}
        end
    end},
}
local env = setmetatable({
    import = function(path) return assert(stubs[path], 'unexpected import: ' .. path) end,
    IN_ClearKeyMap = function() end, IN_AddKeyMapTable = function() end, IN_RemoveKeyMapTable = function() end,
    SessionIsMultiplayer = function() return false end, DebugFacilitiesEnabled = function() return false end,
    GetCursor = function() return currentCursor end,
    ForkThread = function(fn) table.insert(jobs, fn) end,
    WaitFrames = function() end, LOG = function() end, WARN = function() end,
    SavePreferences = function() end,
}, {__index = _G})
env._G = env
assert(loadfile('../mods/ClaretCinema/modules/Runtime.lua', 't', env))()
local function RunJobs()
    local pending = jobs
    jobs = {}
    for _, job in ipairs(pending) do job() end
end
local dispose = env.Start(false)
assert(flight(true) and not hud and not visible, 'runtime hides both resources')
failures = 1
flight(false)
assert(hud and not visible and table.getn(jobs) == 1, 'queue cursor restoration after failure')
assert(flight(true) and not visible and not hud, 'start a replacement flight')
RunJobs()
assert(not hud and not visible, 'a previous flight retry cannot undo the replacement')
flight(false)
assert(hud and visible, 'replacement flight restores both resources')
assert(flight(true), 'start before FAF locks world input')
locked = true
flight(false)
assert(not visible and hud, 'do not show cursor while FAF world input is locked')
locked = false
cursor:Show()
assert(flight(true), 'start before teardown failures')
failures = 3
dispose()
assert(not visible and table.getn(jobs) > 0, 'retain bounded recovery after teardown failures')
RunJobs()
assert(visible and hud, 'retry cursor restoration after disposal')
dispose = env.Start(false)
assert(flight(true), 'start another session')
failures = 3
dispose()
assert(not visible, 'leave a pending outgoing-session retry')
dispose = env.Start(false)
assert(flight(true), 'start a newer flight before old retry runs')
RunJobs()
assert(not visible and not hud, 'an old retry cannot show the new session cursor')
dispose()
dispose = env.Start(false)
assert(flight(true), 'start a flight before cursor replacement')
local otherShown = false
currentCursor = {Show = function() otherShown = true end}
flight(false)
assert(not otherShown, 'restoring a replaced cursor does not modify the new cursor')
dispose()
currentCursor, visible = cursor, true
dispose = env.Start(false)
assert(flight(true), 'start a flight before a delayed session handoff')
failures = 5
dispose()
local notStarted = env.Start(false)
assert(not notStarted and not visible, 'do not replace the pending owner if cleanup continues to fail')
RunJobs()
assert(visible, 'pending cleanup eventually restores the cursor without a new flight')
dispose = env.Start(false)
assert(dispose and visible, 'a later session starts only after cursor cleanup succeeds')
dispose()
print('PASS: Cinema runtime cursor retries, locks, replacement and teardown')
