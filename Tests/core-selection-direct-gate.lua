-- Real Core/Hotbuild Main and selection factories; fake ReUI sequencing, engine and UI controls.
table.getn = table.getn or function(t) return #t end
local gamePath = '/lua/ui/game/gamemain.lua'
local filter, selection = 'DeselectSelens', 'OnSelectionChanged'
local corePath, hotbuildPath = '/mods/ClaretCore/', '/mods/ClaretHotbuild/'
local delis = {name='Delis Better Selection Control', uid='delis-better-selection-control-v6'}
local function noOp() end
local function yes() return true end
local function copy(t)
    local result = {}
    for k, v in pairs(t) do result[k] = v end
    return result
end

local function session(config)
    config = config or {}
    local s = {jobs={}, groups={}, quick=0, stock=0, stockFilter=0, writes=0, routed=0, routedFilter=0}
    local hooks, pre, post, units, cache = {}, {}, {}, {}, {}
    local partialFailureInjected = false
    local selected = {}
    local function group(parent)
        local function coord() return {Set=noOp} end
        local node = {parent=parent, Left=coord(), Right=coord(), Top=coord(), Bottom=coord(), Depth=coord(),
            DisableHitTest=noOp, SetNeedsFrameUpdate=noOp, OnDestroy=noOp}
        function node:Destroy()
            if self.dead then return end
            self.dead = true
            self:OnDestroy()
            for _, child in ipairs(s.groups) do if child.parent == self then child:Destroy() end end
        end
        table.insert(s.groups, node)
        return node
    end
    local function scopeEvent() return {Add=noOp, Remove=noOp, Clear=noOp, Invoke=noOp} end
    local function modInfo(path)
        local result = {}
        assert(loadfile('..' .. path .. 'mod_info.lua', 't', result))()
        return {name=result.name, uid=result.uid}
    end
    local coreInfo, hotbuildInfo = modInfo(corePath), modInfo(hotbuildPath)
    local stock = {IsIgnoredSelection=function() return s.ignored end, ObserveSelection={AddObserver=noOp}}
    stock[filter] = function(value)
        s.stockFilter = s.stockFilter + 1
        return value, false
    end
    stock[selection] = function(old, new, added, removed)
        s.stock = s.stock + 1
        s.last = {old, new, added, removed}
        stock[filter](new)
        if s.duringStock then s.duringStock() end
        return 'stock-selection'
    end
    local function select(value)
        local old, added, removed = selected, value, {}
        selected = value
        return stock[selection](old, value, added, removed)
    end
    s.gameMain, s.select = stock, select
    function s.unit(id)
        local u = {GetEntityId=function() return id end, GetArmy=function() return 1 end, IsDead=function() return false end}
        units[id] = u
        return u
    end
    local env = setmetatable({
        __active_mods = config.noHotbuild and {coreInfo, modInfo('/mods/ClaretQoL/')} or {coreInfo, hotbuildInfo},
        GetInputCapture=function() return s.capture end,
        AddOnSyncHashedCallback=function(fn, event, key)
            assert(event=='FocusArmyChanged')
            s.focus, s.focusKey = fn, key
        end,
        RemoveOnSyncHashedCallback=function(event, key)
            assert(event=='FocusArmyChanged' and key==s.focusKey)
            s.focus = nil
        end,
        ReUI = {
            Require=noOp,
            Core={
                Hook=function(path, field, factory)
                    if config.partial and not partialFailureInjected and path == gamePath and field == selection then
                        partialFailureInjected = true
                        error('failed to register second Core factory')
                    end
                    table.insert(hooks, {path=path, field=field, factory=factory})
                end,
                OnPreCreateUI=function(fn) table.insert(pre, fn) end,
                OnPostCreateUI=function(fn) table.insert(post, fn) end,
                Events={Event=scopeEvent},
            },
            Options={Mods={ClaretCore={language={Get=function() return 'en' end, OnChanged=scopeEvent()},
                welcomeDismissed={Get=yes}}}},
            UI={FloorLayoutFor=function() return {Fill=noOp} end},
        },
        doscript=function(path, context) assert(loadfile('..' .. path, 't', context))() end,
        GetFrame=function() return s end,
        GetFocusArmy=function() return config.army or 1 end,
        GetUnitById=function(id) return units[id] end,
        GetSelectedUnits=function() return selected end,
        IsKeyDown=function() return false end, -- These selection scenarios do not hold Shift.
        SelectUnits=function(value) s.writes = s.writes + 1; select(value) end,
        ForkThread=function(callback) table.insert(s.jobs, callback) end,
        IsDestroyed=function(node) return node.dead == true end,
        LOG=noOp, WARN=noOp,
    }, {__index=_G})
    env._G, s.env = env, env
    local mocks = {
        [gamePath]=stock, ['/lua/ui/game/tabs.lua']={AddToMenu=noOp},
        ['/lua/ui/game/worldview.lua']={}, ['/lua/ui/game/commandmode.lua']={GetCommandMode=function() return {s.command} end},
        ['/lua/maui/group.lua']={Group=group}, ['/lua/maui/bitmap.lua']={}, ['/lua/maui/layouthelpers.lua']={},
        [corePath..'modules/Localization.lua']={Localization={Initialize=function(value) return value end,
            Text=function(value) return value end, Register=yes}},
        [corePath..'modules/PublicLocalization.lua']={Create=function() return {Destroy=noOp} end},
        [corePath..'modules/TransportCargo.lua']={Create=function() return {Destroy=noOp} end},
        [corePath..'modules/StrategicRings.lua']={Create=function() return {Destroy=noOp} end},
        [corePath..'modules/MenuKey.lua']={Create=function() return {Initialize=noOp, Start=noOp, Destroy=noOp} end},
        [corePath..'modules/Menu.lua']={Create=function() return {Register=yes, RegisterOfficial=yes, IsKeyCaptureActive=noOp, Destroy=noOp} end},
        [corePath..'modules/Minimap.lua']={Create=function() return {Start=function()
            if config.coreFailure then error('Core owner initialization failed') end
            return noOp
        end} end},
        [corePath..'modules/Welcome.lua']={ShouldShowWelcome=function() return false end},
        [corePath..'modules/Theme.lua']={},
        [hotbuildPath..'modules/BuildKeyLabels.lua']={},
        [hotbuildPath..'modules/Runtime.lua']={Create=function()
            local runtime = {
                Start=function(self, scope)
                    self.active = not config.inactive
                    scope:Defer(function() self.active = false end)
                end,
                QuickSelectionChanged=function(_, value) s.quick, s.lastQuick = s.quick + 1, value end,
                Destroy=function(self) self.active = false end,
            }
            s.runtime = runtime
            return runtime
        end},
    }
    if config.viewFailure then
        mocks[hotbuildPath..'modules/SelectionLockView.lua']={Create=function() error('view construction failed') end}
    end
    env.import = function(path)
        if mocks[path] then return mocks[path] end
        if cache[path] then return cache[path] end
        local module = setmetatable({}, {__index=env})
        assert(loadfile('..' .. path, 't', module))()
        cache[path] = module
        return module
    end
    local qol
    setmetatable(env.ReUI, {__index=function(_, key)
        if key == 'ClaretQoL' then return assert(qol, 'ClaretQoL is not loaded') end
    end})
    local function PublishQoL()
        if config.noQoL then return end
        if config.oldQoL then qol = {}; return end
        if config.badQoL then qol = {SelectionLockFilterV1=true}; return end
        local builder = {
            Capture=function() if s.builder then return {} end end,
            Apply=function(units) return {units[2]} end,
            IsCurrent=yes,
            AttachBox=function(owner)
                assert(owner and not s.attached)
                s.attached = true
                return {
                    Take=function() local gesture=s.gesture; s.gesture=nil; return gesture end,
                    Apply=function(units) return {units[1]} end,
                    CancelGesture=function() s.gesture=nil end,
                    Destroy=function() s.detached=true end,
                }
            end,
        }
        qol = {BuilderSelectionV1=builder}
        local register=env.ReUI.ClaretCore.RegisterSelectionPolicyV1
        if register then assert(register(builder) and not register(builder)) end
    end
    if config.denseDelis then table.insert(env.__active_mods, delis) end
    local replay = config.replay or false
    local core = env.import(corePath..'Main.lua').Main(replay)
    env.ReUI.ClaretCore = core
    local claim = core.ClaimSelectionGateV1
    if config.partial or config.replay or config.denseDelis or config.noHotbuild then assert(claim == nil) end
    if claim and not config.oldCore then
        assert(not claim(env.__active_mods, copy(hotbuildInfo)), 'cloned record must not claim')
        s.claim = claim
        core.ClaimSelectionGateV1 = function(roster, record)
            local gate = claim(roster, record)
            if not gate then return end
            s.gate = gate
            local onSelection, onFilter = gate.Selection, gate.Filter
            gate.Selection = function(...) s.routed = s.routed + 1; return onSelection(...) end
            gate.Filter = function(...) s.routedFilter = s.routedFilter + 1; return onFilter(...) end
            if config.throwBind then gate[config.throwBind] = function() error('optional bind fault') end end
            return gate
        end
    else
        core.ClaimSelectionGateV1 = nil
    end
    if config.replaceAtClaim then env.__active_mods[2] = copy(hotbuildInfo) end
    if config.delisAtClaim then env.__active_mods.keyed = delis end
    if config.interpose then
        env.ReUI.Core.Hook(gamePath, filter, function(original) return function(...) return original(...) end end)
    end
    if config.qolFirst then PublishQoL() end
    if not config.oldHotbuild and not config.noHotbuild then env.import(hotbuildPath..'Main.lua').Main(replay) end
    if not config.qolFirst then PublishQoL() end
    if s.gate then assert(not claim(env.__active_mods, hotbuildInfo), 'claim is single-use') end
    -- Same ordering for the two real factories as ReUI, with unrelated engine hooks omitted.
    for _, hook in ipairs(hooks) do
        if hook.path == gamePath then stock[hook.field] = hook.factory(stock[hook.field], stock) end
    end
    if claim then assert(not claim(env.__active_mods, hotbuildInfo), 'claim closes before CreateUI') end
    for _, callback in ipairs(pre) do callback(replay) end
    function s.start()
        if config.delisAtCommit then env.__active_mods.keyed = delis end
        if config.replaceAtCommit then env.__active_mods = copy(env.__active_mods) end
        if config.duplicateAtCommit then env.__active_mods.duplicate = hotbuildInfo end
        if config.replaceOuter then
            local original = stock[selection]
            stock[selection] = function(...)
                if s.skipOuter then return 'external-selection' end
                return original(...)
            end
        end
        for _, callback in ipairs(post) do callback(replay) end
    end
    return s
end

local ok = session()
assert(ok.gate and not ok.gate.IsActive(), 'bound factories do not activate the gate')
local lone = {ok.unit(1)}
assert(ok.select(lone) == 'stock-selection' and ok.stock == 1 and ok.stockFilter == 1 and ok.routed == 0)
ok.start()
assert(ok.gate.IsActive() and ok.runtime.selectionLockView:IsReady(), 'the real PostCreate handshake activates both hooks')
local output, changed = ok.gameMain[filter](lone)
assert(output == lone and changed == false, 'filter preserves both return values')
assert(ok.select(lone) == 'stock-selection' and ok.stock == 2 and ok.stockFilter == 3)
assert(ok.routed == 1 and ok.routedFilter == 2 and ok.quick == 1 and ok.lastQuick == lone)
assert(ok.last[1] == lone and ok.last[2] == lone and type(ok.last[3]) == 'table' and type(ok.last[4]) == 'table')
ok.ignored = true
ok.select(lone)
assert(ok.quick == 1, 'ignored events still do not notify quick-repeat')
ok.duringStock = function() error('stock failure') end
local called, err = pcall(ok.select, lone)
assert(not called and string.find(err, 'stock failure', 1, true) and ok.stock == 4 and ok.quick == 1,
    'an active dispatch error does not retry the stock function')
ok.duringStock = nil
ok.groups[3]:Destroy()
assert(not ok.gate.IsActive(), 'independent view destruction revokes authorization')
ok.ignored = false
ok.select(lone)
assert(ok.routed == 3 and ok.quick == 2, 'view destruction restores legacy routing without a second writer')

local earlyProvider = session({qolFirst=true})
earlyProvider.start()
assert(earlyProvider.gate.IsActive(), 'provider published before Hotbuild Main works as well')

for _, config in ipairs({
    {oldCore=true}, {oldHotbuild=true}, {partial=true}, {replaceAtClaim=true}, {replaceAtCommit=true},
    {duplicateAtCommit=true}, {interpose=true}, {replaceOuter=true}, {delisAtClaim=true}, {delisAtCommit=true},
    {throwBind='BindFilter'}, {throwBind='BindSelection'}, {coreFailure=true}, {viewFailure=true},
    {inactive=true}, {army=0}, {replay=true}, {denseDelis=true},
}) do
    local s = session(config)
    s.start()
    local value = {s.unit(1)}
    assert(s.select(value) == 'stock-selection' and s.stock == 1 and s.stockFilter == 1)
    assert(s.routed == 0 and s.routedFilter == 0 and (not s.gate or not s.gate.IsActive()))
    assert(s.quick == (config.oldHotbuild and 0 or 1), 'each installed legacy wrapper stays functional')
    if config.replay or config.denseDelis or config.viewFailure or config.army or config.inactive or config.coreFailure
        or config.delisAtClaim then
        assert(not s.runtime.selectionLock)
    end
end

local function withPendingCorrection(config, legacy)
    local s = session(config)
    s.start()
    assert((s.gate and s.gate.IsActive() or false) == (not legacy))
    local a, b = s.unit(1), s.unit(2)
    s.select({a})
    assert(s.runtime.selectionLock:Toggle())
    s.select({a, b})
    assert(#s.jobs == 1 and s.quick == 1)
    return s, a, b
end
for _, config in ipairs({{noQoL=true},{oldQoL=true},{badQoL=true}}) do
    local s, _, free = withPendingCorrection(config)
    s.jobs[1]()
    assert(not s.attached and s.writes==1 and s.lastQuick[1]==free,'Hotbuild locks work without QoL')
end

local solo = session({noHotbuild=true})
local tank, plane = solo.unit(11), solo.unit(12)
assert(not solo.attached and not solo.runtime)
solo.start()
assert(solo.attached and solo.focus and not solo.runtime)
solo.gesture = {}
solo.select({tank, plane})
assert(#solo.jobs==1 and solo.stock==1 and solo.stockFilter==1)
table.remove(solo.jobs,1)()
assert(solo.writes==1 and solo.last[2][1]==tank and not solo.last[2][2])
solo.select({})
solo.builder = true
solo.select({tank,plane})
table.remove(solo.jobs,1)()
assert(solo.writes==2 and solo.last[2][1]==plane and not solo.last[2][2])
solo.gesture = {}
assert(solo.env.ReUI.ClaretCore.SelectExplicitRosterV1(1,{tank,plane}))
assert(not solo.gesture and #solo.jobs==0 and solo.writes==3)
solo.capture = true
solo.select({tank,plane})
assert(#solo.jobs==0)
solo.capture = false
solo.select({tank,plane})
solo.focus({new=2})
solo.focus({new=1})
table.remove(solo.jobs,1)()
assert(solo.writes==3)
solo.select({tank,plane})
solo.groups[1]:Destroy()
table.remove(solo.jobs,1)()
assert(solo.detached and not solo.focus and solo.writes==3)
solo.select({tank,plane})
assert(#solo.jobs==0)
for _, config in ipairs({{replay=true},{denseDelis=true},{noQoL=true},{army=0},
    {coreFailure=true},{delisAtCommit=true},{replaceAtCommit=true}}) do
    config.noHotbuild=true
    local s=session(config)
    s.start()
    s.select({s.unit(10),s.unit(11)})
    assert(not s.attached and not s.focus and #s.jobs==0 and s.stock==1 and s.stockFilter==1)
end

local correction, _, unlocked = withPendingCorrection()
correction.jobs[1]()
assert(correction.writes == 1 and correction.stock == 3 and correction.quick == 2
    and correction.lastQuick[1] == unlocked and #correction.lastQuick == 1,
    'one correction and one quick notification after the nested settled selection')

local bypass = session({replaceOuter=true})
bypass.start()
local a, b = bypass.unit(1), bypass.unit(2)
bypass.select({a})
assert(bypass.runtime.selectionLock:Toggle())
bypass.skipOuter = true
assert(bypass.select({a, b}) == 'external-selection' and #bypass.jobs == 0
    and bypass.stock == 1 and bypass.writes == 0, 'outer ReUI bypass does not start a correction')
local pending, locked, free = withPendingCorrection({replaceOuter=true}, true)
pending.skipOuter = true
assert(pending.select({locked, free}) == 'external-selection' and #pending.jobs == 1)
pending.jobs[1]()
assert(pending.writes == 1 and #pending.jobs == 1,
    'an unseen event with the same live roster cannot cancel the existing correction')

local broken = session()
broken.start()
local p, q = broken.unit(1), broken.unit(2)
broken.select({p})
assert(broken.runtime.selectionLock:Toggle())
p.IsDead = function() error('locked unit validation fault') end
broken.select({p, q})
assert(not broken.runtime.selectionLock and not broken.gate.IsActive() and broken.runtime.active
    and #broken.jobs == 0 and broken.writes == 0, 'a faulty filter revokes only the lock and its gate')

local cancelled = withPendingCorrection()
cancelled.groups[1]:Destroy()
cancelled.jobs[1]()
assert(not cancelled.gate.IsActive() and cancelled.writes == 0 and cancelled.quick == 1,
    'owner destruction cancels queued work even without a newer selection')

for _, config in ipairs({{oldCore=true}, {replaceAtCommit=true}}) do
    local s = withPendingCorrection(config, true)
    assert((s.gate ~= nil) == (config.replaceAtCommit == true))
    local lock = s.runtime.selectionLock
    s.groups[1]:Destroy()
    assert(s.runtime.selectionLock == lock and lock:HasLocks(), 'rejected commit keeps legacy ownership')
    s.jobs[1]()
    assert(s.writes == 1 and s.quick == 2, 'pending legacy correction survives Core-first teardown')
    s.groups[2]:Destroy()
    assert(not s.runtime.selectionLock and not lock:HasLocks(), 'Hotbuild owner tears down its legacy lock')
end

for _, ownerIndex in ipairs({1, 2}) do
    local s, a, b = withPendingCorrection()
    s.duringStock = function() s.groups[ownerIndex]:Destroy() end
    s.select({a, b})
    assert(not s.gate.IsActive() and not s.runtime.selectionLock and #s.jobs == 1)
    s.jobs[1]()
    assert(s.writes == 0 and s.stock == 3 and s.quick == 1,
        'owner destruction re-entering stock cancels pending correction without notification or retry')
end
print('PASS: real selection gate factories, legacy downgrade and teardown')
