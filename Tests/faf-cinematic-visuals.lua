-- Drive the actual Cinema service with the scene player's per-frame callback.
local commands, markers = {}, {}
local function execute(command) table.insert(commands, command) end
local env = setmetatable({table = dofile('Tests/lua50-sizes-helper.lua')()}, {__index = _G})
assert(loadfile('../mods/ClaretCinema/modules/Director.lua', 't', env))()
local director = env.Create(nil, nil, execute)
local visuals = setmetatable({
    import = function(path)
        if path == '/mods/ClaretCinema/modules/Director.lua' then return env end
        assert(path == '/mods/ClaretCinema/modules/Runtime.lua')
        return {GetDirector = function() return director end}
    end,
    LOG = function(message) markers[message] = true end,
    ConExecute = execute,
}, {__index = _G})
assert(loadfile('KnowledgeBase/cinematic/Camera/visuals.lua', 't', visuals))()
local update = visuals.Create({
    nearFov = {{0, 80}, {20, 100}, {30, 70}},
    farFov = {{0, 90}},
    nearPitch = {{0, 30}, {10, 50}},
    farPitch = {{0, 85}},
    shadowLod = {{0, 440}, {10, 600}},
    shadowSize = {{0, 4096}, {10, 2048}},
})
update(0)
assert(#commands == 6) -- even when the drawer already caches 80
assert(markers['FAF-CINE visual nearFov 0 80'])
update(0)
assert(#commands == 6)
update(5)
assert(director.GetVisual('nearFov') == 83.125)
assert(director.GetVisual('nearPitch') == 40)
assert(director.GetVisual('shadowLod') == 520)
assert(director.GetVisual('shadowSize') == 4096)
update(10)
assert(director.GetVisual('shadowSize') == 2048)
assert(director.GetVisual('nearFov') == 90)
assert(director.GetVisual('farFov') == 90)
update(30.1)
assert(markers['FAF-CINE visual nearFov 20 100'] and markers['FAF-CINE visual nearFov 30 70'])
assert(director.GetVisual('nearFov') == 70 and not director.IsActive())
local before = #commands
update(50)
assert(#commands == before)
assert(not pcall(visuals.Create({nearFov = {{0, 999}}}), 0))

-- Run the private camera hook at quarter-tick intervals, including a delayed walk.
local function play(shot)
    local step, snaps, sent, log = -1, {}, {}, {}
    local function noop() end
    local camera = {
        HoldRotation = noop,
        SnapTo = function(self, focus, angles, zoom)
            snaps[step] = {focus = focus, angles = angles, zoom = zoom}
        end,
        GetTargetZoom = function() return snaps[step - 1].zoom end,
    }
    local modules = {
        ['/mods/Camera/route.lua'] = shot,
        ['/lua/ui/dialogs/eschandler.lua'] = {PushEscapeHandler = noop, PopEscapeHandler = noop, SafeQuit = noop},
        ['/lua/user/prefs.lua'] = {GetOption = function() return 4096 end},
    }
    local game = setmetatable({
        table = env.table,
        import = function(path) return assert(modules[path]) end,
        CreateUI = noop,
        SessionIsMultiplayer = function() return false end,
        SessionGetScenarioInfo = function() return {map = '/maps/fafcinema/fafcinema.scmap'} end,
        ForkThread = function(f) f() end,
        GetCamera = function() return camera end,
        GetFrame = function() return {Width = function() return 2560 end, Height = function() return 1440 end} end,
        GetCursor = function() return {Hide = noop} end,
        AddOnSyncHashedCallback = function(f) f({start = 17, completed = 8}) end,
        RemoveOnSyncHashedCallback = noop,
        GetGameTimeSeconds = function() return (17 + step / 4) / 10 end,
        GetSystemTimeSeconds = function() return step / 10 end,
        GetGameSpeed = function() return -6 end,
        WaitFrames = function(n) step = step + n assert(step < 420) end,
        ConExecute = function(command) sent[command] = true end,
        LOG = function(message) table.insert(log, message) end,
    }, {__index = _G})
    assert(loadfile('KnowledgeBase/cinematic/Camera/hook/lua/ui/game/gamemain.lua', 't', game))()
    game.CreateUI(false)
    return snaps, sent, log
end

local snaps, sent, log = play({route = false, cinema = false,
    overhead = {x = 145, y = 19, z = 118, zoom = 80, moveTick = 65, ticks = 101, speed = -6}})
assert(sent['WLD_GameSpeed -6'] and sent['cam_ShakeMult 0'] and sent['ren_ShadowSize 4096'])
assert(not sent['cam_NearFOV 75'] and not sent['cam_FarFOV 75'] and not sent['ren_ShadowLOD 450'])
assert(log[2]:find('FAF-CINE overhead speed=-6 zoom=80 ticksPerSecond=2.5', 1, true))
for i = -1, 404 do
    local s = snaps[i]
    assert(s.zoom == 80 and s.angles[1] == 0 and s.angles[2] == math.rad(90) and s.focus[2] == 19)
    if i <= 264 then
        assert(s.focus[1] == 145 and s.focus[3] == 118)
    else
        local delta = s.focus[3] - snaps[i - 1].focus[3]
        assert(delta > 0 and delta < 0.042501)
        if i >= 306 then assert(math.abs(delta - 0.0425) < 0.000001) end
    end
end
local regular, defaults = play({overhead = false, cinema = false,
    route = {{0, 145, 19, 118, 0, 80, 120}, {36, 145, 19, 125, 0, 80, 100}}})
assert(regular[0].zoom == 120 and regular[144].zoom == 100)
assert(defaults['cam_NearFOV 75'] and defaults['cam_FarFOV 75'] and defaults['ren_ShadowLOD 450'])
assert(not defaults['cam_ShakeMult 0'] and not defaults['WLD_GameSpeed -6'])

-- Exercise the offline map's transition from a neutral opening to live combat.
-- The lead must never switch to ground fire, even briefly when orders clear.
local units, tick = {}, 0
local function noop() end
local function spawn(id, army)
    local unit = {
        GetArmy = function() return army end,
        GetPosition = function() return {50, 0, 60} end,
        SetFireState = function(self, state)
            if id ~= 'escort' then assert(state == 1) end
            self.fire = state
        end,
        GetFireState = function(self) return self.fire end,
    }
    table.insert(units, unit)
    return unit
end
local battle = setmetatable({
    import = function() return {FireState = {HOLD_FIRE = 1, GROUND_FIRE = 2}, CreateVisibleAreaLocation = noop} end,
    math = setmetatable({mod = math.fmod}, {__index = math}),
    expectedProfile = 'test', settleTicks = 15, whiteArmy = true,
    holdFire = {lead = true, late = true},
    events = {
        {tick = 0, op = 'spawn', name = 'lead', unit = 'lead', army = 'blue', x = 50, z = 60},
        {tick = 0, op = 'spawn', name = 'escort', unit = 'escort', army = 'blue', x = 40, z = 60},
        {tick = 0, op = 'move', name = 'lead', x = 50, z = 113},
        {tick = 3, op = 'spawn', name = 'late', unit = 'late', army = 'red', x = 35, z = 60, count = 2, dx = 2},
    },
    ArmyBrains = {{Human = true, Nickname = 'test'}, {Civilian = true, Name = 'ARMY_17'}},
    ScenarioInfo = {map = '/maps/fafcinema/fafcinema.scmap', Options = {Victory = 'sandbox'}, size = {256, 256}},
    SessionIsReplay = function() return false end, IsEnemy = function() return true end,
    ForkThread = function(f) f() end, Sync = {}, LOG = noop, SetAlliance = noop,
    SetArmyColor = function(army, r, g, b)
        if army == 1 then assert(r == 255 and g == 255 and b == 255) end
    end,
    CreateUnitHPR = spawn, GetSurfaceHeight = function() return 0 end,
    GetGameTick = function() return tick end,
    WaitTicks = function(n)
        tick = tick + n
        if tick == 17 then assert(units[1].fire == 1 and units[2].fire == 1) end
    end,
    IssueClearCommands = function(group) group[1].fire = nil end,
    IssueMove = function(group)
        assert(tick == 17 and group[1] == units[1] and group[1].fire == 1)
        group[1].moved = true
    end,
}, {__index = _G})
assert(loadfile('KnowledgeBase/cinematic/battle.lua', 't', battle))()
battle.OnStart()
assert(units[1].moved and units[1].fire == 1 and units[2].fire == 2)
assert(units[3].fire == 1 and units[4].fire == 1)
assert(battle.Sync.FafCinematic.completed == 4)
