table.getn = table.getn or function(t) return #t end
local hud, visible, locked = true, true, false
local failHide, failShow, failHud = false, false, false
local env = setmetatable({
    WARN = function() end,
    ConExecute = function(command)
        if failHud then error('HUD command failed') end
        if command:match('^ren_UI ') then hud = command == 'ren_UI true' end
    end,
}, {__index = _G})
assert(loadfile('../mods/ClaretCinema/modules/Commands.lua', 't', env))()
local controls = env.Create({
    Hide = function()
        if locked then return false end
        visible = false
        if failHide then error('cursor hide failed') end
        return true
    end,
    Show = function()
        if failShow then error('cursor show failed') end
        if not locked then visible = true end
    end,
})
assert(controls.BeginFlight() and not hud and not visible, 'hide HUD and cursor during flight')
assert(controls.EndFlight() and hud and visible, 'restore both after flight')
assert(controls.Run('hud') and not hud and controls.BeginFlight() and not visible,
    'hide the cursor even if Cinema already hid the HUD')
assert(controls.EndFlight() and not hud and not visible, 'retain the manually hidden HUD and cursor')
assert(controls.Run('hud') and visible, 'restore the manually hidden HUD and cursor')
assert(controls.BeginFlight() and controls.Run('hud') and hud and controls.EndFlight() and visible,
    'manual HUD action does not transfer cursor ownership')
locked = true
assert(controls.BeginFlight() and visible and controls.EndFlight() and visible,
    'leave cursor visibility to FAF when world input is locked')
locked = false
failHide = true
local ok = controls.BeginFlight()
assert(not ok and hud and visible, 'roll back both resources after a partially failed cursor hide')
failHide = false
assert(controls.BeginFlight(), 'start before cursor restore failure')
failShow = true
assert(not controls.EndFlight() and hud and not visible, 'restore HUD even when cursor restoration fails')
failShow = false
assert(controls.EndFlight() and visible, 'retry cursor restoration')
assert(controls.BeginFlight(), 'start before HUD restore failure')
failHud = true
assert(not controls.EndFlight() and not hud and visible, 'restore cursor even when HUD restoration fails')
failHud = false
assert(controls.EndFlight() and hud, 'retry HUD restoration')
local generation = controls.GetFlightGeneration()
controls.InvalidateRetries()
assert(controls.GetFlightGeneration() ~= generation, 'invalidate deferred retries during teardown')
print('PASS: Cinema flight cursor ownership, rollback and independent restoration')
