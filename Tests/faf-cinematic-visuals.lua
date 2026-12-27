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
