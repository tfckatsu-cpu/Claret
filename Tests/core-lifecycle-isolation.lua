local env = setmetatable({table=dofile('Tests/lua50-sizes-helper.lua')()}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/Lifecycle.lua', 't', env))()

local function joined(values) return table.concat(values, ',') end
local function state(controller)
    local name, failure = controller:GetState()
    return name, failure
end
local poison = setmetatable({}, {__tostring=function() error('formatter failed') end})

do
    local cleanups, starts, reports = {}, 0, 0
    local controller=env.Create(function(scope)
        starts=starts+1
        local run=starts
        scope:Defer(function() table.insert(cleanups, 'first' .. run) end)
        scope:Defer(function() table.insert(cleanups, 'second' .. run) end)
    end, function() reports=reports+1 end)
    for cycle=1,5 do
        assert(controller:SetEnabled(true) and controller:IsActive(), 'enable cycle ' .. cycle)
        assert(controller:SetEnabled(false) and not controller:IsActive(), 'disable cycle ' .. cycle)
        assert(joined(cleanups)=='second' .. cycle .. ',first' .. cycle,
            'only the current cleanups run once in reverse order on cycle ' .. cycle)
        assert(reports==0, 'successful cleanup emits no diagnostics on cycle ' .. cycle)
        cleanups={}
    end
end

do
    local controller, cleanups, reentrant = nil, {}, nil
    controller=env.Create(function(scope)
        scope:Defer(function() table.insert(cleanups, 'first') end)
        controller:Destroy()
        reentrant=controller:SetEnabled(false)
        scope:Defer(function() table.insert(cleanups, 'second') end)
    end, function() end)
    assert(not controller:SetEnabled(true), 'destroyed startup must not report a successful enable')
    assert(reentrant==false, 'reentrant SetEnabled remains rejected while startup is busy')
    assert(joined(cleanups)=='second,first', 'all startup cleanups run once in reverse order')
    assert(state(controller)=='disposed' and not controller:IsActive(), 'startup destruction is terminal')
    controller:Destroy()
    assert(joined(cleanups)=='second,first' and not controller:SetEnabled(true),
        'disposed controller neither cleans twice nor restarts')
end

do
    local controller, cleanups = nil, {}
    controller=env.Create(function(scope)
        scope:Defer(function() table.insert(cleanups, 'first') end)
        scope:Defer(function()
            assert(not controller:IsActive(), 'controller is inactive before cleanup')
            table.insert(cleanups, 'second')
            controller:Destroy()
            controller:Destroy()
        end)
    end, function() end)
    assert(controller:SetEnabled(true), 'feature starts')
    assert(controller:SetEnabled(false), 'disable succeeds even when cleanup requests destruction')
    assert(joined(cleanups)=='second,first' and state(controller)=='disposed',
        'reentrant destruction during cleanup is terminal and does not repeat cleanup')
    local _, failure=controller:GetState()
    assert(failure==nil, 'disposed state contains no stale failure')
end

do
    local controller, observedState, observedActive = nil, nil, nil
    controller=env.Create(function(scope)
        scope:Defer(function()
            observedState=state(controller)
            observedActive=controller:IsActive()
        end)
    end, function() end)
    assert(controller:SetEnabled(true), 'feature for direct destruction starts')
    controller:Destroy()
    assert(observedState=='disabled' and observedActive==false,
        'direct destruction exposes inactive disabled state during cleanup')
    assert(state(controller)=='disposed', 'direct destruction finishes in disposed state')
end

do
    local controller, reports, cleanupCount = nil, {}, 0
    controller=env.Create(function(scope)
        scope:Defer(function() cleanupCount=cleanupCount+1 end)
        controller:Destroy()
        error('failure after destroy')
    end, function(message) table.insert(reports, message) end)
    assert(not controller:SetEnabled(true), 'destroyed failing startup remains unsuccessful')
    assert(cleanupCount==1 and state(controller)=='disposed',
        'startup error after destruction still cleans and disposes once')
    assert(reports[1]:find('start failed: ',1,true)
        and reports[1]:find('failure after destroy',1,true),
        'startup error after a destroy request remains diagnostic')
end

do
    local controller, reports, cleanupCount = nil, {}, 0
    controller=env.Create(function(scope)
        scope:Defer(function() cleanupCount=cleanupCount+1 end)
        controller:Destroy()
        scope:Guard(function() error(poison) end)()
    end, function(message) table.insert(reports, message) end)
    assert(not controller:SetEnabled(true), 'destroyed guarded startup does not enable')
    assert(cleanupCount==1 and state(controller)=='disposed',
        'guarded startup failure after a destroy request cleans and disposes')
    assert(reports[1]:find('start failed: <unprintable error>',1,true),
        'guarded startup failure after destruction is reported')
end

do
    local controller, reports, cleanupCount = nil, {}, 0
    controller=env.Create(function(scope)
        scope:Defer(function() cleanupCount=cleanupCount+1 end)
        error('startup failure')
    end, function(message)
        table.insert(reports, message)
        controller:Destroy()
        error('reporter failed')
    end)
    assert(not controller:SetEnabled(true), 'startup reporter case does not enable')
    assert(cleanupCount==1 and reports[1]:find('start failed:',1,true)
        and state(controller)=='disposed', 'startup reporter can request destruction then throw')
end

do
    local controller, reports, cleanups = nil, {}, {}
    controller=env.Create(function(scope)
        scope:Defer(function() table.insert(cleanups, 'first') end)
        scope:Defer(function() table.insert(cleanups, 'second'); error(poison) end)
        error(poison)
    end, function(message)
        table.insert(reports, message)
        controller:Destroy()
        error('reporter failed')
    end)
    assert(not controller:SetEnabled(true), 'failed startup does not enable')
    assert(joined(cleanups)=='second,first', 'reporter failure does not interrupt startup cleanup')
    assert(reports[1]:find('cleanup failed: <unprintable error>',1,true)
        and reports[2]:find('start failed: <unprintable error>',1,true),
        'cleanup and startup preserve phase-specific safe diagnostics')
    assert(state(controller)=='disposed' and not controller:IsActive(),
        'destruction requested by a throwing startup reporter remains terminal')
end

do
    local controller, cleanups, reports = nil, {}, {}
    controller=env.Create(function(scope)
        scope:Defer(function() table.insert(cleanups, 'first') end)
        scope:Defer(function() table.insert(cleanups, 'second'); error(poison) end)
    end, function(message)
        table.insert(reports, message)
        controller:Destroy()
        error('reporter failed')
    end)
    assert(controller:SetEnabled(true), 'feature with failing teardown starts')
    assert(controller:SetEnabled(false), 'cleanup failure and destruction still complete disable')
    assert(joined(cleanups)=='second,first' and state(controller)=='disposed',
        'throwing cleanup reporter cannot suppress remaining cleanup or terminal destruction')
    assert(reports[1]:find('cleanup failed: <unprintable error>',1,true),
        'cleanup error object is safely reported')
end

do
    local controller, oldGuard, runs, cleanups, reports = nil, nil, 0, 0, 0
    controller=env.Create(function(scope)
        runs=runs+1
        scope:Defer(function() cleanups=cleanups+1 end)
        if runs==1 then
            oldGuard=scope:Guard(function()
                assert(controller:SetEnabled(false), 'old run can be stopped from its callback')
                assert(controller:SetEnabled(true), 'replacement run can be started')
                error('old callback error')
            end)
        end
    end, function() reports=reports+1 end)
    assert(controller:SetEnabled(true), 'first run starts')
    oldGuard()
    assert(runs==2 and cleanups==1 and reports==0 and controller:IsActive() and state(controller)=='running',
        'error from a closed old scope cannot fail its replacement')
    oldGuard()
    assert(runs==2 and cleanups==1, 'closed guard is inert on later delivery')
    controller:Destroy()
    assert(cleanups==2, 'replacement run is cleaned once')
end

do
    local controller, guard, reports, cleanups = nil, nil, {}, {}
    controller=env.Create(function(scope)
        scope:Defer(function() table.insert(cleanups, 'first') end)
        scope:Defer(function() table.insert(cleanups, 'second') end)
        guard=scope:Guard(function() error(poison) end)
    end, function(message)
        table.insert(reports, message)
        controller:Destroy()
        error('reporter failed')
    end)
    assert(controller:SetEnabled(true), 'guarded feature starts')
    guard()
    assert(joined(cleanups)=='second,first', 'active guard failure cleans independently')
    assert(reports[1]:find('feature failed: <unprintable error>',1,true),
        'active guard failure retains a safe phase-specific diagnostic')
    assert(state(controller)=='disposed' and not controller:IsActive(),
        'active failure reporter can destroy the controller without state being overwritten')
end

do
    local controller, guard, cleanups = nil, nil, 0
    controller=env.Create(function(scope)
        scope:Defer(function() cleanups=cleanups+1 end)
        guard=scope:Guard(function()
            error(setmetatable({}, {__tostring=function()
                controller:Destroy()
                error('formatter failed')
            end}))
        end)
    end, function() end)
    assert(controller:SetEnabled(true), 'feature for reentrant formatter starts')
    guard()
    assert(cleanups==1 and state(controller)=='disposed' and not controller:IsActive(),
        'destruction requested by error formatting is finalized exactly once')
end

do
    local controller, cleanups, removed, reports = nil, 0, 0, {}
    controller=env.Create(function(scope)
        scope:Defer(function() cleanups=cleanups+1 end)
        scope:Bind({
            Add=function(_, callback) callback(); error('add failed') end,
            Remove=function() removed=removed+1 end,
        }, function() error(poison) end)
    end, function(message) table.insert(reports, message) end)
    assert(not controller:SetEnabled(true), 'guarded failure during subscription aborts startup')
    assert(cleanups==1 and removed==1 and state(controller)=='error',
        'partial subscription and previously acquired resource are cleaned immediately')
    assert(reports[1]:find('start failed: <unprintable error>',1,true),
        'first guarded startup failure is retained over later Add error')
end

print('PASS: lifecycle reentrant destruction, error isolation, stale guards and reverse cleanup')
