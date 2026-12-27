-- Simulation ticks, focus XYZ, heading, depression, distance.
local shot = import('/mods/Camera/route.lua')
local route = shot.route

local function Fly(camera, t)
    local n = table.getn(route)
    local i = 1
    while i < n - 1 and t > route[i + 1][1] do i = i + 1 end
    local a, b = route[math.max(1, i - 1)], route[i]
    local c, d = route[i + 1], route[math.min(n, i + 2)]
    local span = c[1] - b[1]
    local u = math.min(1, (t - b[1]) / span)
    local v = 1 - u
    -- Hermite tangents share velocity at each join, including the pull-up.
    local function Value(k)
        local enter = (c[k] - a[k]) * span / (c[1] - a[1])
        local leave = i == n - 1 and 0 or (d[k] - b[k]) * span / (d[1] - b[1])
        return b[k] + (c[k] - b[k]) * u * u * (1 + 2 * v)
            + u * v * (v * enter - u * leave)
    end
    camera:SnapTo({Value(2), Value(3), Value(4)}, {math.rad(Value(5)), math.rad(Value(6)), 0}, Value(7))
end

local function Screen()
    local exit = import('/lua/ui/dialogs/eschandler.lua')
    local camera = GetCamera('WorldCamera')
    local frame = GetFrame(0)
    local clock
    AddOnSyncHashedCallback(function(data)
        clock = data
    end, 'FafCinematic', 'Camera')
    exit.PushEscapeHandler(function()
        RemoveOnSyncHashedCallback('FafCinematic', 'Camera')
        LOG('FAF-CINE skipped')
        exit.SafeQuit()
    end)
    camera:HoldRotation()
    ConExecute('ren_Oblivion true')
    local prefs = import('/lua/user/prefs.lua')
    local resolution = prefs.GetOption('shadow_resolution') == 4096 and 4096 or 2048
    local tracks = shot.cinema or {}
    if not tracks.nearFov then ConExecute('cam_NearFOV 75') end
    if not tracks.farFov then ConExecute('cam_FarFOV 75') end
    if not tracks.shadowLod then ConExecute('ren_ShadowLOD 450') end
    if not tracks.shadowSize then ConExecute('ren_ShadowSize ' .. resolution) end
    local visuals
    if shot.cinema then
        visuals = import('/mods/Camera/visuals.lua').Create(tracks)
        visuals(0)
    end
    ConExecute('ren_SelectBoxes false')
    ConExecute('UI_RenderUnitBars false')
    ConExecute('ui_RenderIcons false')
    ConExecute('ren_UI false')
    GetCursor():Hide()
    -- Wait for the map clock, keeping the opening composition through startup.
    repeat
        Fly(camera, 0)
        WaitFrames(1)
    until clock and GetGameTimeSeconds() * 10 >= clock.start
    GetCursor():Hide()
    ConExecute('ren_Oblivion false')
    LOG('FAF-CINE camera ' .. frame.Width() .. 'x' .. frame.Height()
        .. ' adapter=' .. tostring(prefs.GetOption('primary_adapter'))
        .. ' shadows=' .. resolution .. ' quality=' .. tostring(prefs.GetOption('shadow_quality'))
        .. ' fidelity=' .. tostring(prefs.GetOption('fidelity')))
    local duration = route[table.getn(route)][1]
    local t
    repeat
        t = math.max(0, GetGameTimeSeconds() * 10 - clock.start)
        if visuals then visuals(t) end
        Fly(camera, t)
        WaitFrames(1)
    until t >= duration
    RemoveOnSyncHashedCallback('FafCinematic', 'Camera')
    LOG('FAF-CINE complete events=' .. clock.completed .. ' game=' .. GetGameTimeSeconds())
    exit.PopEscapeHandler()
    exit.SafeQuit()
end

local previousCreateUI = CreateUI
function CreateUI(isReplay)
    previousCreateUI(isReplay)
    if not isReplay and not SessionIsMultiplayer()
        and SessionGetScenarioInfo().map == '/maps/fafcinema/fafcinema.scmap' then
        ForkThread(Screen)
    end
end
