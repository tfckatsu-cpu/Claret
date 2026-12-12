table.getn = function(value) return #value end
local lifecycle = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/Lifecycle.lua', 't', lifecycle))()
local registryModule = setmetatable({
    import = function(path)
        assert(path == '/mods/ClaretCore/modules/Lifecycle.lua', 'registry imports Core lifecycle')
        return lifecycle
    end,
}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/Registry.lua', 't', registryModule))()
local registry = registryModule.Create(function(message) error(message) end, function() end)
local cleaned = {a=0, b=0}
local canUseMixed
local mixedInvalidations = 0
local function option(initial)
    local result = {value=initial ~= false}
    result.OnChanged = {
        Add=function(self, callback) self.callback=callback end,
        Remove=function(self) self.callback=nil end,
    }
    result.Get = function(self) return self.value end
    result.Set = function(self, value)
        self.value=value
        self.OnChanged.callback(self, value)
    end
    return result
end
local api = {RegisterFeature=function(id, start, value)
    registry:Register(id, start)
    registry:BindOption(id, value)
    return true
end, Localization={Register=function() return true end}, RegisterModule=function() return true end}
local env = setmetatable({
    ReUI={Require=function() end, Options={OptionValue=option, Mods={ClaretQoL={fpsLimit=option(),fpsRate=option(),startupFactory=option(),mixedEngineerAssist=option(),selectionAssistStars=option(false)}}}, ClaretCore={HasCapability=function() return true end, APIv1=api}},
    import=function(path)
        if path == '/mods/ClaretCore/modules/OfficialModules.lua' then return {RegisterQoL=function() return true end} end
        if path == '/mods/ClaretQoL/modules/MixedEngineerAssist.lua' then
            return {Install=function(_, canUse)
                canUseMixed=canUse
                return function() mixedInvalidations=mixedInvalidations+1 end
            end}
        end
        if path == '/mods/ClaretQoL/modules/StartupFactory.lua' then return {Install=function() return function() end end} end
        if path == '/mods/ClaretQoL/modules/FpsRate.lua' then return {Command=function() return 'clamp' end} end
        if path == '/mods/ClaretQoL/modules/SmartSelectionPolicy.lua' then return {CreateBuilder=function() return {} end} end
        return {Strings={en={},ru={}}}
    end,
    LOG=function() end,
    ConExecute=function() end,
}, {__index=_G})
assert(loadfile('../mods/ClaretQoL/Main.lua', 't', env))()
local qos = env.Main(false)
assert(canUseMixed and canUseMixed(), 'mixed assist is active when its option is enabled')
local a, b = option(), option()
assert(qos.RegisterComponent('a', function(scope)
    scope:Defer(function() cleaned.a=cleaned.a+1 end)
end, a), 'component a registered')
assert(qos.RegisterComponent('b', function(scope)
    scope:Defer(function() cleaned.b=cleaned.b+1 end)
end, b), 'component b registered')
a:Set(false)
assert(cleaned.a == 1 and cleaned.b == 0, 'disabling a cleans only its own scope')
assert(registry:GetState('claretqol.b') == 'running', 'component b stays running')
registry:Destroy()
assert(not canUseMixed() and mixedInvalidations == 1, 'lifecycle teardown also cancels pending template assist')
assert(cleaned.a == 1 and cleaned.b == 1, 'teardown cleans remaining component once')
print('PASS: QoL components use independent Core lifecycle scopes')
