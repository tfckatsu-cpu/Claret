local root = '../mods/ClaretCinema/'
local env = setmetatable({}, {__index = _G})
env.math = {}
for key, value in pairs(math) do if key ~= 'huge' then env.math[key] = value end end
assert(loadfile(root .. 'modules/DockPreferences.lua', 't', env))()
local raw, saves, notices = nil, 0, 0
local prefs = {
    GetFromCurrentProfile = function(key) assert(key == 'ClaretCinemaDock'); return raw end,
    SetToCurrentProfile = function(key, value) assert(key == 'ClaretCinemaDock'); raw = value end,
}
local function save() saves = saves + 1 end
local function notify() notices = notices + 1 end
local dock = env.Create(prefs, save, notify)
local value = dock.Get()
assert(value.side == 'left' and value.locked and value.scale == 100 and value.y == nil and raw == nil and saves == 0)
value.side = 'right'
assert(dock.Get().side == 'left', 'Get returns a defensive copy')
raw = {side = 'right', locked = false, scale = 200, y = 1}
dock = env.Create(prefs, save, notify)
assert(dock.Get().side == 'right' and dock.Get().scale == 200 and saves == 0)
for _, invalid in ipairs({{}, {side = 'bad', locked = true, scale = 100}, {side = 'left', locked = 1, scale = 100}, {side = 'left', locked = true, scale = 49}, {side = 'left', locked = true, scale = 201}, {side = 'left', locked = true, scale = 100, y = 1.1}, {side = 'left', locked = true, scale = 100, y = 0/0}, {side = 'left', locked = true, scale = 100, y = 1/0}, {side = 'left', locked = true, scale = 100, y = -1/0}}) do
    raw = invalid
    local fresh = env.Create(prefs, save, notify)
    assert(fresh.Get().side == 'left' and fresh.Get().locked and fresh.Get().scale == 100 and fresh.Get().y == nil)
    assert(raw == invalid and saves == 0, 'invalid load must not rewrite profile')
    assert(not fresh.Set({side = 'right', locked = true, scale = 100}), 'quarantine malformed saved records')
    assert(raw == invalid, 'editing cannot overwrite a malformed record')
end
raw = nil
dock = env.Create(prefs, save, notify)
assert(dock.Set({side = 'left', locked = true, scale = 100, y = nil}) and saves == 0 and notices == 0, 'no-op')
assert(dock.Set({side = 'right', locked = false, scale = 50, y = 0}), 'save position without math.huge, as in FAF')
assert(raw.side == 'right' and raw.locked == false and raw.scale == 50 and raw.y == 0 and saves == 1 and notices == 1)
local exposed = dock.Get(); exposed.side = 'left'
assert(dock.Get().side == 'right', 'internal state is protected')
assert(dock.Set({side = 'left', locked = true, scale = 200, y = 1}) and saves == 2, 'upper boundaries')
local before = raw
local failed = env.Create(prefs, function() error('injected save failure') end, notify)
assert(not failed.Set({side = 'right', locked = true, scale = 100, y = nil}))
assert(raw == before and failed.Get().side == 'left' and notices == 2, 'failed save rolls raw preference back and does not notify')
local reads = 0
local badRead = env.Create({
    GetFromCurrentProfile = function() reads = reads + 1; if reads > 1 then error('read failed') end end,
    SetToCurrentProfile = function() error('unexpected write') end,
}, save, notify)
local ok, reason = badRead.Set({side = 'right', locked = true, scale = 100})
assert(not ok and reason == 'save', 'read errors must not escape the callback')
local writes = 0
local badRollback = env.Create({
    GetFromCurrentProfile = function() return nil end,
    SetToCurrentProfile = function() writes = writes + 1; if writes > 1 then error('rollback failed') end end,
}, function() error('save failed') end, notify)
ok, reason = badRollback.Set({side = 'right', locked = true, scale = 100})
assert(not ok and reason == 'rollback', 'report a failed rollback separately')
local startupWrites = 0
local unreadable = env.Create({
    GetFromCurrentProfile = function() error('startup read failed') end,
    SetToCurrentProfile = function() startupWrites = startupWrites + 1 end,
}, save, notify)
ok, reason = unreadable.Set({side = 'right', locked = true, scale = 100})
assert(not ok and reason == 'read' and startupWrites == 0,
    'startup read failure is reported separately and blocks writes')
print('claret-cinema-dock-preferences: OK')
