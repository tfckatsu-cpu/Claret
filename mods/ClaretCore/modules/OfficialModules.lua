-- Internal integration for the Claret mods shipped together. Not a public API.
local binding

function Bind(registerModule, registerFeature)
    if binding then return nil, 'Claret module registry already has an owner' end
    binding = {module=registerModule,feature=registerFeature}
    return binding
end

local function RegisterModule(id, definition)
    if not binding then return false, 'Claret module registry is unavailable' end
    if type(definition) ~= 'table' then return false, 'Module definition required' end
    local copy = {}
    for key,value in pairs(definition) do copy[key]=value end
    copy.id=id
    return binding.module(copy)
end

local function RegisterFeature(id, start, option)
    if not binding then return false, 'Claret module registry is unavailable' end
    return binding.feature(id,start,option)
end

function RegisterHotbuild(definition)
    return RegisterModule('claret.hotbuild',definition)
end

function RegisterUI(definition)
    return RegisterModule('claret.ui',definition)
end

function RegisterQoL(definition)
    return RegisterModule('claret.qol',definition)
end

function RegisterCinema(definition)
    return RegisterModule('claret.cinema',definition)
end

function RegisterHardcore(definition)
    return RegisterModule('claret.hardcore',definition)
end

function RegisterHotbuildFeature(start, option)
    return RegisterFeature('claret.hotbuild',start,option)
end

function RegisterUIFeature(start, option)
    return RegisterFeature('claret.ui',start,option)
end

function Unbind(owner)
    if owner == binding then binding = nil end
end
