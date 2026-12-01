table.getn = function(value) return #value end
local defaults = {Options={Mods={},OptionValue=function(value) return value end}}
local optionEnv = setmetatable({ReUI=defaults}, {__index=_G})
assert(loadfile('../mods/ClaretQoL/Options.lua','t',optionEnv))()
assert(defaults.Options.Mods.ClaretQoL.fpsLimit==false
    and defaults.Options.Mods.ClaretQoL.fpsRate==144, 'legacy enabled setting inherits 144 rate')
local lifecycle = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/Lifecycle.lua','t',lifecycle))()
local starts, writes = {}, {}
local event = {callbacks={}}
function event:Add(fn) self.callbacks[fn]=true end
function event:Remove(fn) self.callbacks[fn]=nil end
function event:Fire()
    for fn in pairs(self.callbacks) do fn() end
end
local rate = {value=144, OnChanged=event}
function rate:Get() return self.value end
function rate:Set(value) self.value=value; self.OnChanged:Fire() end
local rates = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretQoL/modules/FpsRate.lua','t',rates))()
local env=setmetatable({
    ReUI={
        Require=function() end,
        Options={OptionValue=function() return {} end, Mods={ClaretQoL={fpsLimit={},fpsRate=rate}}},
        ClaretCore={HasCapability=function() return true end, APIv1={
            Localization={Register=function() return true end},
            RegisterModule=function() return true end,
            RegisterFeature=function(id,start) starts[id]=start; return true end,
        }},
    },
    import=function(path)
        if path == '/mods/ClaretCore/modules/OfficialModules.lua' then return {RegisterQoL=function() return true end} end
        if path == '/mods/ClaretQoL/modules/FpsRate.lua' then return rates end
        return {Strings={}}
    end,
    LOG=function() end,
    ConExecute=function(command) table.insert(writes,command) end,
}, {__index=_G})
assert(loadfile('../mods/ClaretQoL/Main.lua','t',env))()
env.Main(true)
local feature = lifecycle.Create(starts['claretqol.fps_limit'], function(message) error(message) end)
rate:Set(90)
assert(#writes==0, 'inactive rate changes do not write')
feature:SetEnabled(true)
assert(writes[1]=='sc_FrameTimeClamp 11.111111', '90 FPS')
local stale
for callback in pairs(event.callbacks) do stale=callback end
rate:Set(120)
rate:Set(144)
rate:Set('invalid')
assert(writes[2]=='sc_FrameTimeClamp 8.333333', '120 FPS')
assert(writes[3]=='sc_FrameTimeClamp 6.944444', '144 FPS')
assert(writes[4]=='sc_FrameTimeClamp 6.944444', 'invalid rate falls back to 144')
feature:SetEnabled(false)
assert(writes[5]=='sc_FrameTimeClamp 0', 'disable clears clamp')
rate:Set(90)
stale()
assert(#writes==5, 'inactive and stale callbacks cannot write')
feature:SetEnabled(true)
feature:Destroy()
assert(writes[6]=='sc_FrameTimeClamp 11.111111' and writes[7]=='sc_FrameTimeClamp 0',
    'teardown resets the active clamp')
assert(next(event.callbacks)==nil, 'teardown removes rate listener')
print('PASS: FPS rates, lifecycle and stale callbacks')
