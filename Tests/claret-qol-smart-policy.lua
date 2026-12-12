table.getn = table.getn or function(t) return #t end
local modules = {}
local function import(path)
    if modules[path] then return modules[path] end
    local filename = string.gsub(path, '^/mods/', '../mods/')
    local env = setmetatable({import=import}, {__index=_G})
    assert(loadfile(filename, 't', env), 'policy dependency loads: ' .. path)()
    modules[path] = env
    return env
end
local policy = import('/mods/ClaretQoL/modules/SmartSelectionPolicy.lua')
assert(not policy.CaptureBuilder(false, 'shift_alt', 'shift_ctrl', true, false, true),
    'disabled option has no policy')
assert(not policy.CaptureBuilder(true, 'shift', 'shift', true, false, false),
    'duplicate chords have no policy')
assert(not policy.CaptureBuilder(true, 'shift_alt', 'shift_ctrl', true, false, false),
    'unmatched chord has no policy')
local snapshot = policy.CaptureBuilder(true, 'shift_alt', 'shift_ctrl', true, false, true)
assert(snapshot and snapshot.builder and snapshot.mode == 'engineer',
    'exact physical chord is snapshotted as engineer mode')
local factorySnapshot = policy.CaptureBuilder(true, 'shift_alt', 'shift_ctrl', true, true, false)
assert(factorySnapshot and factorySnapshot.mode == 'factory', 'factory chord is snapshotted')
local function unit(classes)
    return {
        IsInCategory=function(_, category) return classes[category] == true end,
        GetBlueprint=function() return {} end,
    }
end
local prior, engineer, tank, unconfirmed = unit({SCOUT=true}), unit({ENGINEER=true}), unit({}), unit({})
local candidate = {prior, unconfirmed, engineer, tank}
local result = policy.ApplyBuilder(candidate, {prior}, {engineer, tank}, snapshot)
assert(table.getn(result) == 3 and result[1] == prior
    and result[2] == unconfirmed and result[3] == engineer,
    'policy filters only known new additions and preserves survivors')
assert(policy.ApplyBuilder(candidate, nil, {engineer, tank}, snapshot) == candidate,
    'unknown prior roster fails closed')
assert(policy.ApplyBuilder(candidate, {prior}, {engineer, tank}, {mode='engineer'}) == candidate,
    'missing builder context fails closed')
local hostile = setmetatable({}, {__index=function() error('unsafe context getter') end})
assert(policy.ApplyBuilder(candidate, {prior}, {engineer, tank}, hostile) == candidate,
    'context validation never invokes a metatable getter')
local factory = unit({FACTORY=true})
local broken = {IsInCategory=function() error('unavailable') end}
local mixed = policy.ApplyBuilder({prior, factory, broken, tank}, {prior}, {factory, broken, tank}, factorySnapshot)
assert(table.getn(mixed) == 3 and mixed[1] == prior and mixed[2] == factory and mixed[3] == broken,
    'factory mode retains unknown addition while dropping confirmed nonfactory')
local failed = {broken, {IsInCategory=function() error('unavailable') end}}
local fallback = policy.ApplyBuilder(failed, {}, failed, factorySnapshot)
assert(table.getn(fallback) == 2 and fallback[1] == failed[1] and fallback[2] == failed[2],
    'all failed factory queries retain additions')
local enabled, engineerChord, factoryChord = false, 'shift_alt', 'shift_ctrl'
local keys = {[16]=true, [18]=true}
local liveOptions
local keyReads = 0
local binding = policy.CreateBuilder(function() return liveOptions end, function(code)
    keyReads = keyReads + 1
    return keys[code]
end)
assert(type(binding.Capture) == 'function' and not binding.Capture() and keyReads == 0,
    'provider exists before the match options or native key state are ready')
liveOptions = {
    builderEnabled = {Get=function() return enabled end},
    builderEngineerModifier = {Get=function() return engineerChord end},
    builderFactoryModifier = {Get=function() return factoryChord end},
}
assert(not binding.Capture(), 'default-off never captures context')
enabled = true
local captured = assert(binding.Capture())
assert(captured.mode == 'engineer' and binding.IsCurrent(captured))
keys[18], keys[17] = nil, true
assert(binding.IsCurrent(captured) and binding.Capture().mode == 'factory',
    'deferred correction keeps the event chord and does not reread held keys')
engineerChord = 'alt'
assert(not binding.IsCurrent(captured), 'a settings change invalidates the event snapshot')

local function setting(value)
    return {Get=function(self) return self.value end, value=value}
end
local engineerChoice, factoryChoice = setting('legacy'), setting('legacy')
liveOptions.builderEngineerChoice, liveOptions.builderFactoryChoice = engineerChoice, factoryChoice
engineerChord = 'invalid'
assert(not binding.Capture(), 'untouched malformed legacy pair keeps its original behavior')
factoryChoice.value = 'shift_ctrl'
assert(binding.Capture().mode == 'factory' and engineerChord == 'invalid',
    'explicitly edited assignment works without rewriting a malformed sibling')
engineerChord = 'alt'
enabled = false
assert(binding.Capture().mode == 'factory', 'explicitly edited assignment does not need the legacy switch')
factoryChoice.value = 'none'
local before = keyReads
assert(not binding.Capture() and keyReads == before, 'explicit None disables the only active assignment')
factoryChoice.value = 'legacy'
local skip, engineers, factories = setting(true), setting(false), setting(false)
local land, air, naval = setting('shift_alt'), setting('shift_ctrl'), setting('shift_ctrl_alt')
liveOptions.selectionSkipAssist, liveOptions.selectionSkipAssistEngineers = skip, engineers
liveOptions.selectionSkipAssistFactories = setting(true)
liveOptions.selectionFilterAssistFactories = factories
liveOptions.selectionLandModifier, liveOptions.selectionAirModifier, liveOptions.selectionNavalModifier = land, air, naval
enabled = false
keys = {}
local guardTarget = unit({})
local function activeGuard(classes)
    local u = unit(classes)
    u.GetGuardedEntity = function() return guardTarget end
    return u
end
local oldGuard = activeGuard({LAND=true})
local guardTank = activeGuard({LAND=true})
local guardEngineer = activeGuard({ENGINEER=true, LAND=true})
local guardFactory = activeGuard({FACTORY=true, LAND=true})
local externalFactory = activeGuard({EXTERNALFACTORY=true})
local hybrid = activeGuard({ENGINEER=true, FACTORY=true})
local unknownFactory = activeGuard({LAND=true})
unknownFactory.IsInCategory = function(_, category)
    if category == 'FACTORY' then return nil end
    return false
end
local landUnit, airUnit, navalUnit = unit({LAND=true}), unit({AIR=true}), unit({NAVAL=true})
local selection = {oldGuard, guardTank, guardEngineer, guardFactory, externalFactory, hybrid, unknownFactory, landUnit}
local additions = {guardTank, guardEngineer, guardFactory, externalFactory, hybrid, unknownFactory, landUnit}
local function check(actual, ...)
    local expected = {...}
    assert(#actual == #expected, 'filtered selection size')
    for i, u in ipairs(expected) do assert(rawequal(actual[i], u), 'filtered selection order') end
end
local assistOnly = assert(binding.Capture())
assert(not assistOnly.domain and not assistOnly.builder, 'assist filter runs even without a modifier')
check(binding.Apply(selection, {oldGuard}, additions, assistOnly),
    oldGuard, guardEngineer, guardFactory, externalFactory, hybrid, unknownFactory, landUnit)
local blueprintEngineer = activeGuard({LAND=true})
blueprintEngineer.GetBlueprint = function() return {CategoriesHash={ENGINEER=true, LAND=true}} end
local idleEngineer = unit({ENGINEER=true, LAND=true})
idleEngineer.GetGuardedEntity = function() return nil end
local box = {guardTank, blueprintEngineer, idleEngineer, landUnit}
check(binding.Apply(box, {}, box, assistOnly), blueprintEngineer, idleEngineer, landUnit)
check(binding.ApplyAssist(box, {}, box, assistOnly), blueprintEngineer, idleEngineer, landUnit)
keys[16] = true
assert(not binding.Capture(), 'plain Shift leaves native selection untouched when no category uses it')
assert(binding.IsCurrent(assistOnly), 'pressing Shift later does not change the prior event')
keys[16] = nil
factories.value = true
assert(not binding.IsCurrent(assistOnly), 'changing the factory option invalidates a deferred assist result')
check(binding.Apply(selection, {oldGuard}, additions, assert(binding.Capture())), oldGuard, guardEngineer, hybrid, landUnit)
factories.value = false
local noFactories = assert(binding.Capture())
check(binding.Apply(selection, {oldGuard}, additions, noFactories),
    oldGuard, guardEngineer, guardFactory, externalFactory, hybrid, unknownFactory, landUnit)
engineers.value = true
assert(not binding.IsCurrent(noFactories), 'changing the engineer option invalidates a deferred assist result')
check(binding.Apply(selection, {oldGuard}, additions, assert(binding.Capture())),
    oldGuard, guardFactory, externalFactory, hybrid, unknownFactory, landUnit)
factories.value = true
check(binding.Apply(selection, {oldGuard}, additions, assert(binding.Capture())), oldGuard, landUnit)
check(binding.Apply({guardTank, guardEngineer}, {}, {guardTank, guardEngineer}, assert(binding.Capture())),
    guardTank, guardEngineer)

skip.value = false
local mixedDomains = {oldGuard, landUnit, airUnit, navalUnit}
local newDomains = {landUnit, airUnit, navalUnit}
for _, scenario in ipairs({
    {false, true, 'land', landUnit}, {true, false, 'air', airUnit}, {true, true, 'naval', navalUnit},
}) do
    keys = {[16]=true, [17]=scenario[1], [18]=scenario[2]}
    local domain = assert(binding.Capture())
    assert(domain.domain == scenario[3] and not domain.builder, 'domain chord works independently of Builder')
    check(binding.Apply(mixedDomains, {oldGuard}, newDomains, domain), oldGuard, scenario[4])
    check(binding.Apply({guardEngineer, landUnit}, {}, {guardEngineer, landUnit}, domain), guardEngineer, landUnit)
    factories.value, engineers.value = not factories.value, not engineers.value
    assert(binding.IsCurrent(domain), 'disabled assist child choices do not invalidate a domain capture')
end
keys = {[16]=true, [18]=true}
air.value = 'shift_alt'
assert(not binding.Capture(), 'an ambiguous domain chord is inert')
keys = {[16]=true, [17]=true, [18]=true}
assert(assert(binding.Capture()).domain == 'naval', 'duplicate domain chord leaves other domains usable')
air.value = 'shift_ctrl'
keys = {[16]=true, [18]=true}
enabled, engineerChord, skip.value = true, 'shift_alt', true
engineers.value, factories.value = true, true
local combined = assert(binding.Capture())
assert(combined.mode == 'engineer' and combined.domain == 'land' and not combined.skipAssisting,
    'assigned categories can share a Shift chord without skipping assisting units')
keys[16] = nil
local landEngineer = unit({ENGINEER=true, LAND=true})
check(binding.Apply({oldGuard, airUnit, guardEngineer, landEngineer}, {oldGuard},
    {airUnit, guardEngineer, landEngineer}, combined), oldGuard, guardEngineer, landEngineer)

local view = {CursorOverWorld=true, IsInputLocked=function() return false end}
modules['/lua/ui/game/worldview.lua'] = {viewLeft=view}
modules['/lua/ui/game/gamemain.lua'] = {}
modules['/lua/ui/game/commandmode.lua'] = {GetCommandMode=function() return {} end}
local hovered, expire, handled
function policy.GetRolloverInfo()
    return {userUnit=hovered, entityId=1, blueprintId='tank'}
end
function policy.GetFocusArmy() return 1 end
function policy.GetInputCapture() return false end
function policy.IsDestroyed() return false end
function policy.ForkThread(fn) expire = fn end
function policy.WaitFrames() end
function policy.Class() return function(class) return class end end
local takeClick = policy.InstallAssistClick({Core={Hook=function(_, _, wrap)
    view.HandleEvent = wrap({HandleEvent=function() return handled end}).HandleEvent
end}}, function() return true end)
local clickPolicy = policy.CreateBuilder(function() return liveOptions end, function() return false end, takeClick)
local otherTarget = {}
guardTank.GetGuardedEntity = function() return otherTarget end
for _, tank in ipairs({oldGuard, guardTank, landUnit}) do
    tank.GetUnitId = function() return 'tank' end
    tank.GetEntityId = function() return 1 end
    tank.GetArmy = function() return 1 end
    tank.IsDead = function() return false end
end
airUnit.GetUnitId = function() return 'plane' end
landUnit.GetGuardedEntity = function() return nil end
local double = {Type='ButtonDClick', Modifiers={Left=true}}
hovered = oldGuard
view:HandleEvent(double)
local clickContext = assert(clickPolicy.Capture())
local sameType = {oldGuard, guardTank, landUnit}
check(clickPolicy.Apply(sameType, {oldGuard}, {guardTank, landUnit}, clickContext), oldGuard, guardTank)
check(clickPolicy.ApplyAssist({oldGuard, landUnit}, {oldGuard}, {guardTank, landUnit}, clickContext), oldGuard)
check(clickPolicy.Apply({oldGuard, guardTank, airUnit}, {oldGuard}, {guardTank, airUnit}, clickContext), oldGuard, airUnit)
check(clickPolicy.Apply(sameType, {oldGuard}, {guardTank, landUnit}, clickPolicy.Capture()), oldGuard, landUnit)
view:HandleEvent(double)
expire()
assert(not clickPolicy.Capture().assistClick, 'unused double-click expires')
handled = true
assert(view:HandleEvent(double) and not clickPolicy.Capture().assistClick,
    'already handled double-click stays handled without marking a selection')
handled, hovered = nil, landUnit
view:HandleEvent(double)
assert(not clickPolicy.Capture().assistClick, 'double-click on an idle unit uses the ordinary assist filter')
print('PASS: builder, assist click and filters, and domain selection policies')
