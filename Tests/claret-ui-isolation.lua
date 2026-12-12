local reports = {}
local env = setmetatable({
    table = dofile('Tests/lua50-sizes-helper.lua')(),
    WARN = function(message) table.insert(reports, message) end,
}, { __index = _G })
local lifecycle = setmetatable({}, { __index = env })
assert(loadfile('../mods/ClaretCore/modules/Lifecycle.lua', 't', lifecycle))()

local function Signal()
    return {
        Add = function(self, fn)
            assert(not self.fn, 'a previous subscription is still live')
            self.fn = fn
        end,
        Remove = function(self, fn)
            assert(self.fn == fn, 'remove only the active subscription')
            self.fn = nil
        end,
    }
end
local visibility, setting = Signal(), Signal()
local broken, shown, live, cleaned = true, 0, 0, 0
local features = {
    EngineerIndicators = {
        Start = function(_, scope)
            scope:Defer(function() cleaned = cleaned + 1 end)
            scope:Bind(setting, function() error('mock setting failure') end)
            if broken then error('mock startup failure') end
        end,
        SetVisible = function(_, value)
            if not value then error('mock visibility failure') end
            shown = shown + 1
        end,
    },
    SelectionHud = {
        Start = function(_, scope)
            live = live + 1
            scope:Defer(function() live = live - 1 end)
        end,
    },
}
env.import = function(path)
    if path == '/mods/ClaretCore/modules/Lifecycle.lua' then return lifecycle end
    return features[path:match('/features/(%w+)%.lua$')] or { Start = function() end }
end
assert(loadfile('../mods/ClaretUI/modules/Runtime.lua', 't', env))()
local runtime = env.Create(false, { engineerIndicators = { OnChanged = visibility, Get = function() return true end } })
local parent = lifecycle.Create(function(scope) runtime:Start(scope) end, env.WARN)
assert(parent:SetEnabled(true) and live == 1, 'a partial startup failure leaves the other HUD running')
assert(cleaned == 1 and not setting.fn and not visibility.fn and shown == 0,
    'a failed feature unwinds its subscriptions and never receives visibility')
broken = false
assert(parent:SetEnabled(false) and parent:SetEnabled(true), 'the UI can restart after a feature failure')
local old = setting.fn
assert(shown == 1 and live == 1 and old and visibility.fn, 'successful restart subscribes exactly once')
old()
assert(parent:IsActive() and live == 1 and not setting.fn and not visibility.fn and cleaned == 2,
    'a guarded setting failure destroys just its feature')
assert(parent:SetEnabled(false) and parent:SetEnabled(true), 'restart after callback failure')
old()
assert(cleaned == 2 and setting.fn and shown == 2, 'a stale callback cannot kill the replacement')
visibility.fn(nil, false)
assert(cleaned == 3 and live == 1 and not visibility.fn and not setting.fn,
    'a visibility failure also cleans up only its own feature')
parent:Destroy()
assert(live == 0 and cleaned == 3 and #reports == 3, 'all failures reported once, all cleanups run once')
for _, message in ipairs(reports) do
    assert(message:find('engineerIndicators', 1, true), 'diagnostic identifies the failed feature')
end
print('PASS: independent UI lifecycle on startup, option and visibility failures, restart and teardown')
