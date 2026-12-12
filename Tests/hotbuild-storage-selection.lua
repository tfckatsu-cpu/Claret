table.getn = table.getn or function(t) return #t end

local engineer, other = {}, {}
local original = { engineer, other }
local selected = original
local ignore, mode = false, 'Move'
local visible, callbacks, pending = 0, 0, nil
local mexResults, failSearch = {}, false
local mex = { GetPosition = function() return { 0, 0, 0 } end, GetEntityId = function() return 7 end }
local mex2 = { GetPosition = function() return { 0, 0, 0 } end, GetEntityId = function() return 8 end }
local category = setmetatable({}, { __add = function() return {} end, __sub = function() return {} end })
local game = { SetIgnoreSelection = function(value) ignore = value end }
local commands
commands = {
    CacheAndClearCommandMode = function() commands.saved = mode; mode = nil end,
    RestoreCommandMode = function() mode = commands.saved; commands.saved = nil end,
}
local env = setmetatable({
    import = function(path)
        if path == '/lua/ui/game/gamemain.lua' then return game end
        if path == '/lua/ui/game/commandmode.lua' then return commands end
        error('unexpected import ' .. path)
    end,
    categories = { ENGINEER = category, COMMAND = category, TECH1 = category },
    EntityCategoryFilterDown = function() return { engineer } end,
    GetSelectedUnits = function() return selected end,
    SelectUnits = function(units)
        selected = units
        if not ignore then visible = visible + 1; mode = nil end
    end,
    GetMouseWorldPos = function() return { 0, 0, 0 } end,
    ConExecute = function()
        if failSearch then error('search failed') end
        selected = mexResults
        if not ignore then visible = visible + 1; mode = nil end
    end,
    ForkThread = function(fn) pending = coroutine.create(fn) end,
    WaitSeconds = function() coroutine.yield() end,
    SimCallback = function(data)
        assert(ignore and selected[1] == engineer and table.getn(selected) == 1,
            'build callback must receive only the eligible engineers')
        assert(data.Args.target == 7 + callbacks, 'build callback must target the discovered mex')
        callbacks = callbacks + 1
    end,
    VDist2 = function() return 0 end,
}, { __index = _G })
local module = setmetatable({}, { __index = env })
assert(loadfile('../mods/ClaretHotbuild/modules/StorageFabs.lua', 't', module))()

assert(not module.buildStorageNearest(), 'a missing mex must not issue an order')
assert(selected == original, 'a missing mex must preserve the entire original selection')
assert(mode == 'Move', 'a hidden search must preserve the active command mode')
assert(visible == 0, 'a hidden search must not publish temporary selections')
assert(callbacks == 0 and not pending, 'a missing mex must not start a build thread')

failSearch = true
assert(not pcall(module.buildStorageNearest), 'a failing search must report the error')
assert(selected == original and mode == 'Move' and not ignore,
    'a failing search must restore selection without restarting command mode')
failSearch = false

mexResults = { mex, mex2 }
assert(module.buildFabsNearest(), 'a nearby mex must start a build')
assert(selected == original and mode == 'Move' and not ignore,
    'successful discovery must restore the mixed selection and command mode')
local ok, err = coroutine.resume(pending)
assert(ok, tostring(err))
assert(callbacks == 1 and selected == original and mode == 'Move' and not ignore,
    'build selection must be restored before waiting')
local newer = { other }
selected = newer
mode = 'Attack'
ok, err = coroutine.resume(pending)
assert(ok, tostring(err))
assert(callbacks == 2, 'the second mex must be dispatched after the wait')
assert(selected == newer and mode == 'Attack' and not ignore,
    'the next build callback must not overwrite newer selection or command mode')
ok, err = coroutine.resume(pending)
assert(ok, tostring(err))
assert(selected == newer and mode == 'Attack' and not ignore,
    'finishing the build thread must preserve the newer selection and command mode')
assert(visible == 0, 'temporary selections must not be published to stock selection observers')
print('PASS: storage search and build preserve selection and command mode')
