table.getn = table.getn or function(values) return #values end
local env = setmetatable({}, { __index = _G })
local beat, receive, receiveTis, rendered, renderedSilos, renderedList, selectionObserver
local shownList, shownWorld, canInteract
local laterBeats = 0
-- LuaPlus rejects numeric entries here; Fengari's concat accepts them.
env.table = setmetatable({ concat = function(values, separator)
    for _, value in ipairs(values) do
        assert(type(value) == 'string', 'LuaPlus table.concat requires string entries')
    end
    return table.concat(values, separator)
end }, { __index = table })
env.math = setmetatable({}, { __index = function(_, key)
    if key ~= 'huge' then return math[key] end
end })
env.LOG = function() end
local time = 0
local sync, packets, callbacks, tisPackets, tisSilos = {}, {}, {}, {}, {}
local smd = { BlueprintId = 'ueb4302', CategoriesHash = { STRUCTURE = true, TECH3 = true, ANTIMISSILE = true, SILO = true } }
local exp = { BlueprintId = 'uel0401', CategoriesHash = {}, TechCategory = 'EXPERIMENTAL',
    General = { UnitName = 'Fatboy' } }
local armies = {
    { human = true, nickname = 'Self', authorizedCommandSources = { 1 } },
    { human = true, nickname = 'Ally', authorizedCommandSources = { 2 } },
    { human = true, nickname = 'Enemy', authorizedCommandSources = { 3 } },
}
local fraction = 0.42
local missileProgress, missileStock, siloDead = 0, 0, false
local unit = {
    IsDead = function() return siloDead end, GetArmy = function() return 1 end,
    GetEntityId = function() return 11 end, GetBlueprint = function() return smd end,
    GetFractionComplete = function() return fraction end, GetPosition = function() return { 1, 2, 3 } end,
    GetWorkProgress = function() return missileProgress end,
    GetMissileInfo = function() return { tacticalSiloStorageCount = missileStock } end,
}
local beatFunctions = {}
local game = {
    OriginalFocusArmy = 1,
    ObserveSelection = { AddObserver = function(_, callback) selectionObserver = callback end },
    RegisterChatFunc = function(callback, channel)
        if channel == 'TIS' then receiveTis = callback
        elseif channel == 'ClaretUI.InfoShare' then receive = callback end
    end,
    AddBeatFunction = function(callback)
        beat = callback
        beatFunctions[1] = callback
        beatFunctions[2] = function() laterBeats = laterBeats + 1 end
    end,
    RemoveBeatFunction = function() beat, beatFunctions = nil, {} end,
}
env.import = function(path)
    if path == '/lua/ui/game/gamemain.lua' then return game end
    assert(path == '/mods/ClaretUI/modules/InfoShareDisplay.lua')
    return { Create = function(_, _, validate)
        canInteract = validate
        return { Render = function(_, rows, showList, showWorld, silos, listRows)
            rendered, renderedSilos, renderedList = rows, silos, listRows
            shownList, shownWorld = showList, showWorld
        end }
    end }
end
env.ReUI = { ClaretCore = { Localization = { Text = function(key)
    if key == 'claretui.notifications.upgrade.Shield' then return 'Персональный щит — готов.' end
    if key == 'claretui.infoshare.hqT2' then return 'HQ T2' end
    if key == 'claretui.infoshare.hqT3' then return 'HQ T3' end
    return key
end } } }
env.UnitData = { ['11'] = {} }
env.__blueprints = { ueb4302 = smd, uel0401 = exp }
env.LOC = function(text) return text end
env.GetUnitById = function(id) if id == 11 then return unit end end
env.GetFocusArmy = function() return 1 end
local observer = false
env.IsObserver = function() return observer end
env.GetArmiesTable = function() return { armiesTable = armies } end
env.GetSelectedUnits = function() return {} end
env.GetSystemTimeSeconds = function() return time end
env.GetGameTimeSeconds = env.GetSystemTimeSeconds
env.GameTick = function() return math.floor(time * 10) end
env.IsAlly = function(a, b) return a == 1 and b == 2 end
local clients = {
    { connected = true, authorizedCommandSources = { 1 } },
    { connected = true, authorizedCommandSources = { 2 } },
    { connected = true, authorizedCommandSources = { 3 } },
    { connected = true, authorizedCommandSources = { 4 } },
}
local expectedClients = { [2] = true }
env.GetSessionClients = function() return clients end
local clientOrder
env.pairs = function(values)
    if values ~= clients or not clientOrder then return pairs(values) end
    local offset = 0
    return function()
        offset = offset + 1
        local id = clientOrder[offset]
        if id ~= nil then return id, values[id] end
    end
end
env.SessionSendChatMessage = function(clients, packet)
    local missing = {}
    for id in pairs(expectedClients) do missing[id] = true end
    for _, id in ipairs(clients) do
        assert(missing[id], 'Only connected allies receive InfoShare packets, by numeric client ID')
        missing[id] = nil
    end
    assert(next(missing) == nil, 'All expected allies receive the packet')
    if packet.TIS then
        assert(packet.Identifier == nil and packet.to == 'allies', 'TIS must use the legacy chat envelope')
        table.insert(packet.text.nuke and tisSilos or tisPackets, packet.text)
    else
        table.insert(packets, packet)
    end
end
env.AddOnSyncHashedCallback = function(callback, key) sync[key] = callback end
env.RemoveOnSyncHashedCallback = function(key) sync[key] = nil end

local scope = {
    Guard = function(_, callback) return callback end,
    Bind = function(_, event, callback) callbacks[event] = callback end,
    Defer = function() end,
}
local function Option(value)
    local option = { OnChanged = {} }
    function option:Get() return value end
    function option:Set(nextValue)
        value = nextValue
        callbacks[self.OnChanged]()
    end
    return option
end
local options = {}
for _, name in ipairs({ 'Own', 'Allies', 'Smd', 'Silo', 'Experimental', 'Acu', 'SendSmd', 'SendExperimental', 'SendAcu' }) do
    options['infoShare' .. name] = Option(true)
end
for _, name in ipairs({ 'List', 'World', 'Hq' }) do options['infoShare' .. name] = Option(false) end
local function Advance(seconds)
    time = time + seconds
    for _, callback in ipairs(beatFunctions) do callback() end
end
local function Latest() return packets[table.getn(packets)] end

assert(loadfile('../mods/ClaretUI/modules/features/InfoShare.lua', 't', env))()
local startUpvalues, index = 0, 1
while true do
    local name = debug.getupvalue(env.Start, index)
    if not name then break end
    if name ~= '_ENV' then startUpvalues = startUpvalues + 1 end
    index = index + 1
end
assert(startUpvalues <= 32, 'InfoShare.Start exceeds the FAF LuaPlus limit: ' .. startUpvalues .. ' upvalues')
do
    local lifecycle = setmetatable({}, {__index=env})
    assert(loadfile('../mods/ClaretCore/modules/Lifecycle.lua', 't', lifecycle))()
    local register = game.RegisterChatFunc
    game.RegisterChatFunc = function(callback, channel)
        register(callback, channel)
        if callback and channel == 'ClaretUI.InfoShare' then error('chat registration failed') end
    end
    local failure
    local controller = lifecycle.Create(function(child) env:Start(child, false, options) end,
        function(message) failure = message end)
    assert(not controller:SetEnabled(true) and failure:find('chat registration failed', 1, true))
    assert(not next(sync) and not receiveTis and not receive and not beat and not env.SetPreview(true),
        'partial chat registration unwinds sync, both chat channels and the preview listener')
    game.RegisterChatFunc = register
end
env.Start(env, scope, false, options)
assert(beat and Latest().rows[1].progress == 42 and Latest().rows[1].position[3] == 3)
assert(rendered == nil, 'Automatic sharing works with both HUD modes disabled')
local beforePreview = table.getn(packets)
assert(env.SetPreview(true) and shownList and shownWorld and renderedList[1].preview and rendered[2].preview,
    'Preview uses sample rows for both displays even when both options are off')
local previewRow = renderedList[1]
assert(canInteract(previewRow) and canInteract(nil, renderedList), 'Explicit preview remains interactive without enabling either option')
assert(table.getn(packets) == beforePreview and not options.infoShareList:Get() and not options.infoShareWorld:Get(),
    'Opening the preview neither sends a snapshot nor changes display preferences')
env.SetPreview(false)
assert(not shownList and not shownWorld, 'Closing the preview restores the saved display modes')
assert(not canInteract(previewRow), 'A closed preview cannot authorize an old gesture')
options.infoShareList:Set(true)
assert(rendered[1].status == '42%')
fraction = 0.50
Advance(1)
assert(rendered[1].eta == 7, 'SMD ETA uses simulation seconds and incremental construction progress')
Advance(2)
assert(rendered[1].eta == nil and Latest().rows[1].eta == nil, 'A stalled build stops showing an ETA')
Advance(8)
assert(table.getn(renderedList) == 0 and table.getn(rendered) == 1, 'An own build hides only from the list after ten seconds of stall')
fraction = 0.51
Advance(0.5)
assert(renderedList[1] and renderedList[1].status == '51%', 'Resuming an own build restores its HUD row')
options.infoShareList:Set(false)
fraction = 1
Advance(2)
assert(Latest().rows[2].phase == 'done', 'The SMD construction completion remains in the snapshot briefly')
assert(Latest().rows[1].kind == 'silo' and Latest().rows[1].stock == 0 and tisSilos[1].init,
    'A completed SMD starts a separate native and legacy missile production stream')
missileProgress = 0.25
Advance(1.5)
assert(table.getn(Latest().rows) == 1 and Latest().rows[1].kind == 'silo' and Latest().rows[1].eta == 5,
    'The construction result expires while the live missile production ETA remains')
assert(tisSilos[table.getn(tisSilos)].progress == 0.25 and tisSilos[table.getn(tisSilos)].eta == 5,
    'TIS receives real missile production progress and ETA')
options.infoShareWorld:Set(true)
assert(table.getn(renderedSilos) == 1, 'Own missile production appears on the map')
local nativeBefore, tisBefore = table.getn(packets), table.getn(tisSilos)
options.infoShareSilo:Set(false)
assert(table.getn(renderedSilos) == 0, 'Missile label option hides own production immediately')
assert(table.getn(packets) == nativeBefore and table.getn(tisSilos) == tisBefore,
    'Changing missile label visibility does not send network updates')
missileProgress = 0.30
Advance(2)
assert(table.getn(packets) > nativeBefore and table.getn(tisSilos) > tisBefore
    and Latest().rows[1].kind == 'silo' and Latest().rows[1].progress == 30
    and tisSilos[table.getn(tisSilos)].progress == 0.30,
    'Hiding missile labels does not disable native or TIS sharing')
options.infoShareSilo:Set(true)
assert(table.getn(renderedSilos) == 1, 'Missile label option restores own production immediately')
options.infoShareWorld:Set(false)
missileProgress, missileStock = 0, 1
Advance(2)
assert(Latest().rows[1].stock == 1 and Latest().rows[1].eta == nil,
    'A finished interceptor increases stock and clears the previous missile ETA')
siloDead = true
Advance(0.5)
assert(table.getn(Latest().rows) == 0 and tisSilos[table.getn(tisSilos)].remove,
    'Destroyed silos are removed from both protocols')
options.infoShareList:Set(true)
local packet = { version = 1, sequence = 1, enabled = { smd = true }, rows = {
    { key = '1', kind = 'smd', blueprint = 'ueb4302', phase = 'active', progress = 20 },
    { key = '2', kind = 'smd', blueprint = 'ueb4302', phase = 'active', progress = 70, eta = 31 },
} }
receive('Enemy', packet)
Advance(1)
assert(table.getn(rendered) == 0)
receive('Ally', packet)
Advance(1)
assert(table.getn(rendered) == 2 and rendered[2].status == '70%')
assert(rendered[2].eta == 30, 'The ETA in a native snapshot counts down on the receiving client')
local cachedRow = renderedList[1]
armies[2].outOfGame = true
Advance(0.5)
assert(table.getn(rendered) == 0 and table.getn(renderedList) == 0,
    'Previously shared native work is filtered from both displays when the allied sender is defeated')
assert(type(canInteract) == 'function' and not canInteract(cachedRow), 'A defeated sender cannot authorize an old row click')
armies[2].outOfGame = false
Advance(0.5)
assert(table.getn(rendered) == 2 and canInteract(renderedList[1]), 'A permitted cached row can return before its original expiry')
for _, change in ipairs({ 'outOfGame', 'civilian' }) do
    armies[2][change] = true
    assert(not canInteract(cachedRow), 'Revalidate allied membership before the next presentation beat: ' .. change)
    armies[2][change] = nil
end
armies[2].human = false
assert(not canInteract(cachedRow), 'A nonhuman is no longer an eligible sender')
armies[2].human = true
observer = true
assert(not canInteract(cachedRow), 'Observer cannot operate a stale player row')
observer = false
assert(canInteract(cachedRow), 'The recovered permitted player can operate the same row')
receive('Ally', { version = 1, sequence = 2, enabled = {}, rows = {} })
Advance(1)
assert(table.getn(rendered) == 0, 'Withdrawal clears the previous snapshot')
options.infoShareWorld:Set(true)
receive('Ally', { version = 1, sequence = 2.1, enabled = { silo = true, smd = true }, rows = {
    { key = 'silo', kind = 'silo', blueprint = 'ueb4302', phase = 'active', progress = 35, position = { 1, 0, 3 } },
    { key = 'smd', kind = 'smd', blueprint = 'ueb4302', phase = 'active', progress = 40, position = { 4, 0, 6 } },
} })
Advance(0.5)
assert(table.getn(renderedSilos) == 1, 'Native allied missile production appears on the map')
options.infoShareSilo:Set(false)
assert(table.getn(renderedSilos) == 0, 'Missile label option hides native allied production')
assert(table.getn(rendered) == 1 and rendered[1].kind == 'smd',
    'Hiding missile production leaves SMD construction visible')
options.infoShareSilo:Set(true)
assert(table.getn(renderedSilos) == 1, 'Missile label option restores native allied production')
receive('Ally', { version = 1, sequence = 2.2, enabled = {}, rows = {} })
Advance(0.5)
options.infoShareWorld:Set(false)
env.ReceiveNotify('Ally', { notifyFrom = 2,
    data = { category = 'experimentals', source = 'uel0401', trigger = 'started' } })
Advance(1)
assert(table.getn(rendered) == 1 and rendered[1].phase == 'active')
local cachedStock = renderedList[1]
armies[2].outOfGame = true
assert(not canInteract(cachedStock), 'Already painted stock Notify row cannot act for a defeated sender')
Advance(0.5)
assert(table.getn(rendered) == 0 and table.getn(renderedList) == 0, 'Defeat also hides earlier stock Notify work')
armies[2].outOfGame = false
Advance(0.5)
assert(table.getn(rendered) == 1 and rendered[1].phase == 'active', 'Permitted stock work remains available until ordinary expiry')
env.ReceiveNotify('Ally', { notifyFrom = 2,
    data = { category = 'experimentals', source = 'uel0401', trigger = 'cancelled' } })
Advance(1)
assert(table.getn(rendered) == 1 and rendered[1].phase == 'cancelled')
Advance(9)
assert(table.getn(rendered) == 0)

env.__blueprints.uel0001 = {
    CategoriesHash = { COMMAND = true },
    Enhancements = { Shield = { Name = 'Shield' } },
}
local import = env.import
env.import = function(path)
    if path == '/mods/ClaretUI/modules/features/InfoShare.lua' then return env end
    return import(path)
end
local stockOverlayCalls, removedStockOverlay = 0, false
env.processNotification = function() stockOverlayCalls = stockOverlayCalls + 1 end
env.overlays = { [25] = { Destroy = function() removedStockOverlay = true end } }
assert(loadfile('../mods/ClaretUI/hook/lua/ui/notify/notifyoverlay.lua', 't', env))()
local overlayPacket = { NotifyOverlay = true,
    data = { id = 25, category = 'uef', source = 'Shield', progress = 60, pos = { 12, 0, 16 } } }
env.processNotification('Ally', overlayPacket)
assert(stockOverlayCalls == 1 and not removedStockOverlay, 'List-only mode keeps the stock map overlay')
options.infoShareWorld:Set(true)
env.processNotification('Ally', overlayPacket)
assert(stockOverlayCalls == 1 and removedStockOverlay and not env.overlays[25],
    'The Claret map label replaces the existing local stock ETA overlay')
Advance(1)
assert(rendered[1].status == '60%' and rendered[1].position[1] == 12)
assert(rendered[1].name == 'Персональный щит' and rendered[1].enhancement == 'Shield')
options.infoShareAcu:Set(false)
env.processNotification('Ally', overlayPacket)
assert(stockOverlayCalls == 2, 'Disabling Claret commander labels restores the stock map overlay')
options.infoShareAcu:Set(true)
env.processNotification('Ally', { NotifyOverlay = true, data = { id = 25, destroy = true } })
assert(stockOverlayCalls == 3, 'Stock teardown packets still reach the original handler')
Advance(1)
assert(rendered[1].phase == 'active' and rendered[1].position == nil,
    'The stock overlay ending does not establish cancellation')
sync.ChatMessages({ { From = 2, notifyFrom = 2, to = 'notify', Id = 'shield-complete',
    data = { category = 'uef', source = 'Shield', trigger = 'completed' } } })
Advance(1)
assert(table.getn(rendered) == 1 and rendered[1].phase == 'done')

local delayedFraction = 1
local experimental = {
    IsDead = function() return false end, GetArmy = function() return 1 end,
    GetEntityId = function() return 12 end, GetBlueprint = function() return exp end,
    GetFractionComplete = function() return delayedFraction end, GetPosition = function() return { 4, 0, 8 } end,
}
local getUnit = env.GetUnitById
env.GetUnitById = function(id)
    if id == 12 then return experimental end
    return getUnit(id)
end
env.UnitData['12'] = {}
sync.UnitData({ ['12'] = {} })
sync.EnhanceMessage({ { army = 1, category = 'experimentals', source = 'uel0401', trigger = 'started' } })
Advance(1)
assert(table.getn(rendered) == 0)
delayedFraction = 0.43
Advance(1)
assert(table.getn(rendered) == 1 and rendered[1].progress == 43 and rendered[1].blueprint == 'uel0401',
    'A late build fraction is retried without a selection event')

assert(tisPackets[1].init and tisPackets[1].exp and tisPackets[1].id == 12 and tisPackets[1].pos[3] == 8
    and tisPackets[1].blueprint == 'uel0401', 'A legacy init packet carries the position and optional Claret blueprint')
assert(tisPackets[2].progress == 0.43 and tisPackets[2].eta == -1,
    'TIS receives the exact construction fraction and unknown ETA')
assert(tisPackets[2].pos[1] == 4 and tisPackets[2].blueprint == 'uel0401',
    'Claret progress includes enough information to recover a missed init')
delayedFraction = 0.50
local beforeExperimentalBeat = laterBeats
Advance(0.5)
assert(table.getn(tisPackets) == 3 and tisPackets[3].progress == 0.5 and tisPackets[3].eta == 4
    and not tisPackets[3].init, 'A legacy heartbeat carries the measured construction ETA')
assert(laterBeats == beforeExperimentalBeat + 1 and rendered[1].status == '50%' and renderedList[1].status == '50%',
    'Publishing TIS does not interrupt experimental progress in the views or later OnBeat callbacks')
delayedFraction = 1
Advance(0.5)
assert(tisPackets[4].is_done and tisPackets[5].remove and tisPackets[5].id == 12,
    'Completion ends the legacy overlay and releases the entity ID')
Advance(2)

local originalCalls = 0
env.ReceiveChat = function(sender, message)
    originalCalls = originalCalls + 1
    if receiveTis and (message.Identifier == 'TIS' or not message.Identifier and message.TIS) then
        receiveTis(sender, message)
    end
end
assert(loadfile('../mods/ClaretUI/hook/lua/ui/game/gamemain.lua', 't', env))()
local function ReceiveTis(sender, data)
    receiveTis(sender, { TIS = true, to = 'allies', text = data })
end
local init = { exp = true, init = true, id = '90', pos = { 9, 0, 8 } }
ReceiveTis('Enemy', init)
ReceiveTis('Ally', { nuke = 'true', init = 'true', id = 'unit:91', pos = { '9', '0', '8' } })
Advance(0.5)
assert(table.getn(rendered) == 0 and table.getn(renderedSilos) == 1,
    'Enemy traffic is ignored and legacy silo data stays out of the list')
ReceiveTis('Ally', { nuke = 'true', id = 'unit:91', progress = '0.75', eta = '61', silo = '2' })
Advance(1)
assert(renderedSilos[1].status == '75%' and renderedSilos[1].eta == 60 and renderedSilos[1].stock == 2,
    'The silo map label keeps production progress, a countdown and missile stock')
options.infoShareSilo:Set(false)
assert(table.getn(renderedSilos) == 0, 'Missile label option hides legacy production immediately')
options.infoShareSilo:Set(true)
assert(table.getn(renderedSilos) == 1, 'Missile label option restores legacy production immediately')
Advance(1)
ReceiveTis('Ally', { nuke = true, id = 'unit:91', progress = 0.80, eta = -1, silo = 2 })
Advance(0.5)
assert(renderedSilos[1].eta and renderedSilos[1].eta <= 9,
    'If TIS stops estimating ETA, Claret derives it from the observed production progress')
ReceiveTis('Ally', { nuke = true, id = 'unit:91', remove = true })
Advance(0.5)
assert(table.getn(renderedSilos) == 0, 'Legacy silo removal clears the map label')
options.infoShareList:Set(false)
ReceiveTis('Ally', init)
ReceiveTis('Ally', { exp = true, id = 90, progress = 0.375, eta = 90 })
ReceiveTis('Ally', { exp = true, id = 90, progress = 99 })
options.infoShareList:Set(true)
assert(originalCalls == 0, 'Legacy packets reach InfoShare through the registered channel alone')
assert(table.getn(rendered) == 1 and rendered[1].status == '~37%'
    and rendered[1].position[1] == 9 and rendered[1].eta == 90,
    'A TIS row uses approximate progress and registered ETA even if the list was disabled at receipt')
env.ReceiveNotify('Ally', { notifyFrom = 2,
    data = { category = 'experimentals', source = 'uel0401', trigger = 'started' } })
Advance(0.5)
assert(table.getn(rendered) == 1 and renderedList[1].status == '~37%'
    and renderedList[1].blueprint == 'uel0401' and renderedList[1].name == 'Fatboy',
    'A unique Notify start adds its blueprint to the TIS progress row without a duplicate')
ReceiveTis('Ally', { exp = true, init = true, id = 93, pos = { 30, 0, 31 } })
Advance(0.5)
assert(table.getn(rendered) == 2 and not rendered[1].blueprint and not rendered[2].blueprint,
    'Unidentified simultaneous experimental rows do not borrow an ambiguous blueprint')
ReceiveTis('Ally', { exp = true, id = 93, remove = true })
local findExistingUnit = env.GetUnitById
env.GetUnitById = function(id)
    if id == 93 then return { GetArmy = function() return 2 end, IsDead = function() return false end,
        GetPosition = function() return { 30, 0, 31 } end, GetBlueprint = function() return exp end } end
    return findExistingUnit(id)
end
ReceiveTis('Ally', { exp = true, init = true, id = 93, pos = { 30, 0, 31 } })
ReceiveTis('Ally', { exp = true, id = 93, progress = 0.25 })
Advance(0.5)
assert(table.getn(rendered) == 2 and rendered[2].blueprint == 'uel0401' and rendered[2].status == '~25%',
    'An allied entity identifies its own TIS row while progress remains marked approximate')
ReceiveTis('Ally', { exp = true, id = 93, remove = true })
receive('Ally', { version = 1, sequence = 3, enabled = { experimental = true }, rows = {
    { key = 'exp', kind = 'experimental', blueprint = 'uel0401', phase = 'active', progress = 30 },
} })
Advance(0.5)
assert(table.getn(rendered) == 2, 'A positionless native row must not mask an unrelated TIS row')
receive('Ally', { version = 1, sequence = 3.5, enabled = { experimental = true }, rows = {
    { key = 'exp', kind = 'experimental', blueprint = 'uel0401', phase = 'active', progress = 30, position = { 9, 0, 8 } },
} })
Advance(0.5)
assert(table.getn(rendered) == 1 and rendered[1].status == '30%',
    'The native Claret row takes precedence for the same work at the same position')
receive('Ally', { version = 1, sequence = 3.6, enabled = { experimental = true }, rows = {
    { key = 'exp', kind = 'experimental', blueprint = 'uel0401', phase = 'active', position = { 9, 0, 8 } },
} })
Advance(0.5)
assert(table.getn(rendered) == 1 and rendered[1].status == '~37%',
    'A native row with no progress uses the matching TIS sample instead of hiding it')
receive('Ally', { version = 1, sequence = 4, enabled = {}, rows = {} })
ReceiveTis('Ally', { exp = true, id = 90, is_done = true, progress = 1, eta = -1 })
Advance(0.5)
assert(table.getn(rendered) == 0, 'The TIS completion heuristic clears the overlay without claiming completion')
ReceiveTis('Ally', init)
Advance(0.5)
assert(table.getn(rendered) == 1, 'A fresh legacy init can recreate the row')
ReceiveTis('Ally', { exp = true, id = 90, remove = true })
Advance(0.5)
assert(table.getn(rendered) == 0, 'An explicit legacy removal clears the row')
ReceiveTis('Ally', { exp = true, id = 90, progress = 0.6, pos = { 9, 0, 11 }, blueprint = 'uel0401' })
Advance(0.5)
assert(table.getn(rendered) == 1 and rendered[1].status == '~60%',
    'A self-contained progress packet recreates a row if its init was missed')
ReceiveTis('Ally', { exp = true, id = 90, remove = true })
ReceiveTis('Ally', init)
Advance(12)
assert(table.getn(rendered) == 0, 'A stale TIS overlay expires without a completion claim')

receive('Ally', { version = 1, sequence = 5, enabled = { acu = true }, rows = {
    { key = 'shield', kind = 'acu', blueprint = 'uel0001', enhancement = 'Shield',
        phase = 'active', progress = 65, position = { 12, 0, 16 } },
} })
env.processNotification('Ally', overlayPacket)
assert(stockOverlayCalls == 3, 'A native Claret upgrade label also supersedes stock ETA')
env.processNotification('Ally', { NotifyOverlay = true,
    data = { id = 26, category = 'uef', source = 'Shield', progress = 20, pos = { 60, 0, 80 } } })
assert(stockOverlayCalls == 4, 'An overlay for a different commander remains visible')
receive('Ally', { version = 1, sequence = 6, enabled = { acu = true }, rows = {
    { key = 'shield', kind = 'acu', blueprint = 'uel0001', enhancement = 'Shield', phase = 'active' },
} })
env.processNotification('Ally', overlayPacket)
assert(stockOverlayCalls == 5, 'Stock ETA remains available while a native row has no map position')

receive('Ally', { version = 1, sequence = 7, enabled = { smd = true }, rows = {
    { key = 'defense', kind = 'smd', blueprint = 'ueb4302', phase = 'active', position = init.pos },
} })
ReceiveTis('Ally', { nuke = true, init = true, id = 91, pos = init.pos })
Advance(0.5)
assert(table.getn(renderedSilos) == 0, 'A silo fallback does not overlap an existing Claret SMD label')
receive('Ally', { version = 1, sequence = 8, enabled = { smd = true }, rows = {} })
Advance(0.5)
assert(table.getn(renderedSilos) == 1, 'The silo fallback can appear when the construction label clears')
receive('Ally', { version = 1, sequence = 9, enabled = { silo = true }, rows = {
    { key = 'production', kind = 'silo', blueprint = 'ueb4302', phase = 'active',
        position = init.pos, progress = 50, stock = 2, eta = 25 },
} })
Advance(0.5)
assert(table.getn(renderedSilos) == 1 and renderedSilos[1].blueprint == 'ueb4302'
    and renderedSilos[1].stock == 2 and renderedSilos[1].eta == 25,
    'Native silo production takes precedence over a legacy marker for the same allied silo')

local sentCount = table.getn(tisPackets)
env._G = env
env.__active_mods = { { uid = 'teaminfo-share-v11' } }
local originalTis = function() end
receiveTis = originalTis
delayedFraction = 0.5
env.Start(env, scope, false, options)
Advance(0.5)
assert(table.getn(tisPackets) == sentCount and Latest().rows[1].progress == 50,
    'A locally active TIS sends its own packets while native Claret sharing continues')
assert(receiveTis == originalTis, 'Claret leaves the locally installed TIS channel handler registered')
env.ReceiveChat('Ally', { TIS = true, to = 'allies', text = init })
Advance(0.5)
assert(originalCalls == 1 and rendered[2] and rendered[2].key == 'tis:2:90',
    'When TIS is installed locally the chat hook forwards packets to both receivers')

local commander = {
    IsDead = function() return false end, GetArmy = function() return 1 end,
    GetBlueprint = function() return { BlueprintId = 'uel0001' } end,
    GetWorkProgress = function() return 0.5 end, GetPosition = function() return { 10, 0, 12 } end,
}
local getTeamUnit = env.GetUnitById
env.GetUnitById = function(id)
    if id == 27 then return commander end
    return getTeamUnit(id)
end
sync.EnhanceMessage({ { army = 1, id = 27, category = 'uef', source = 'Shield', trigger = 'started' } })
Advance(0.5)
local ownOverlayPacket = { NotifyOverlay = true,
    data = { id = 27, category = 'uef', source = 'Shield', progress = 50, pos = { 10, 0, 12 } } }
env.processNotification('Self', ownOverlayPacket)
assert(stockOverlayCalls == 5, 'Claret also suppresses duplicate ETA for the local commander')
options.infoShareOwn:Set(false)
env.processNotification('Self', ownOverlayPacket)
assert(stockOverlayCalls == 6, 'The own-work filter leaves the original FAF overlay available')

local nuclearBlueprint = { BlueprintId = 'ueb2305', CategoriesHash = { STRUCTURE = true, SILO = true, NUKE = true } }
local nuclearSilo = {
    IsDead = function() return false end, GetArmy = function() return 1 end, GetEntityId = function() return 37 end,
    GetBlueprint = function() return nuclearBlueprint end, GetFractionComplete = function() return 1 end,
    GetMissileInfo = function() return { nukeSiloStorageCount = 3 } end, GetWorkProgress = function() return 0.65 end,
    GetPosition = function() return { 30, 0, 20 } end,
}
local getExistingUnit = env.GetUnitById
env.GetUnitById = function(id)
    if id == 37 then return nuclearSilo end
    return getExistingUnit(id)
end
sync.UnitData({ ['37'] = {} })
Advance(2)
local observedNuke = false
for _, row in ipairs(Latest().rows) do
    if row.blueprint == 'ueb2305' then observedNuke = row.kind == 'silo' and row.progress == 65 and row.stock == 3 end
end
assert(observedNuke, 'Stationary nuclear silos use strategic missile stock and production progress')

local function HasRow(rows, key)
    for _, row in ipairs(rows) do
        if row.key == key then return true end
    end
    return false
end
local slow = { key = 'slow', kind = 'experimental', blueprint = 'uel0401', phase = 'active',
    progress = 40, position = { 16, 0, 20 } }
local fast = { key = 'fast', kind = 'smd', blueprint = 'ueb4302', phase = 'active',
    progress = 65, position = { 24, 0, 20 } }
local upgrade = { key = 'shield', kind = 'acu', blueprint = 'uel0001', enhancement = 'Shield',
    phase = 'active', progress = 20 }
local function ReceiveConstruction(sequence)
    receive('Ally', { version = 1, sequence = sequence, enabled = { experimental = true, smd = true, acu = true },
        rows = { slow, fast, upgrade } })
end
ReceiveConstruction(10)
Advance(9)
assert(renderedList[1].key == 'remote:2:fast' and renderedList[2].key == 'remote:2:slow'
    and renderedList[3].key == 'remote:2:shield', 'The HUD sorts active work by descending progress')
slow.progress = 35
fast.progress = 66
ReceiveConstruction(11)
Advance(1)
assert(not HasRow(renderedList, 'remote:2:slow') and HasRow(rendered, 'remote:2:slow')
    and HasRow(renderedList, 'remote:2:shield'), 'A drop does not reset the ten-second HUD timer, and other views keep the row')
slow.progress, slow.fraction = 34, 0.34
ReceiveConstruction(12)
Advance(0.5)
assert(not HasRow(renderedList, 'remote:2:slow'), 'Decreasing again does not wake up a hidden build')
slow.fraction = 0.341
ReceiveConstruction(13)
Advance(0.5)
assert(HasRow(renderedList, 'remote:2:slow'), 'New growth restores the row even below its previous high')
env.ReceiveChat('Ally', { TIS = true, to = 'allies', text = { exp = true, id = 101, init = true, pos = { 16, 0, 20 }, blueprint = 'uel0401' } })
env.ReceiveChat('Ally', { TIS = true, to = 'allies', text = { exp = true, id = 101, progress = 0.35 } })
ReceiveConstruction(14)
Advance(10)
env.ReceiveChat('Ally', { TIS = true, to = 'allies', text = { exp = true, id = 101, progress = 0.36 } })
Advance(0.5)
local advancingFallback
local diagnostic = {}
for _, row in ipairs(renderedList) do
    table.insert(diagnostic, row.key .. '=' .. row.status)
    if row.key == 'tis:2:101' and row.status == '~36%' then advancingFallback = true end
end
assert(advancingFallback and not HasRow(rendered, 'remote:2:slow'),
    'An advancing TIS sample replaces a stalled matching native row without a duplicate: ' .. table.concat(diagnostic, ', '))
slow.progress, slow.fraction = 50, 0.5
ReceiveConstruction(15)
Advance(0.5)
assert(HasRow(renderedList, 'remote:2:slow') and not HasRow(rendered, 'tis:2:101'),
    'Fresh native progress takes precedence again after the sender resumes')

local focus, probes, selectedBuilders, probeById = nil, 0, {}, {}
for id = 100, 109 do
    local builderId = id
    table.insert(selectedBuilders, {
        IsDead = function() return false end, GetArmy = function() return 1 end,
        GetEntityId = function() return builderId end,
        GetBlueprint = function() return { CategoriesHash = { ENGINEER = true } } end,
        GetFocus = function()
            probes = probes + 1
            probeById[builderId] = (probeById[builderId] or 0) + 1
            return focus
        end,
    })
end
selectionObserver({ newSelection = selectedBuilders })
probes, probeById = 0, {}
selectionObserver({ newSelection = {} })
siloDead, fraction, focus = false, 0.5, unit
Advance(0.5)
assert(probes == 8, 'A watch sample checks no more than eight builders')
Advance(0.5)
assert(probes == 16, 'The watch continues round-robin on the next sample')
for id = 100, 109 do
    assert(probeById[id] and probeById[id] >= 1, 'Round-robin visits every watched builder')
end
local foundSmd
for _, row in ipairs(Latest().rows) do
    if row.kind == 'smd' and row.blueprint == 'ueb4302' and row.progress == 50 then foundSmd = true end
end
assert(foundSmd, 'An unselected SMD reached through a previously selected builder is shared')
fraction, missileProgress = 1, 0.4
Advance(2)
local foundProduction
for _, row in ipairs(Latest().rows) do
    if row.kind == 'silo' and row.blueprint == 'ueb4302' and row.progress == 40 then foundProduction = true end
end
assert(foundProduction, 'A watched SMD transitions from construction to interceptor production')
local gameTime = time
env.GetGameTimeSeconds = function() return gameTime end
probes = 0
Advance(1)
Advance(1)
assert(probes == 0, 'Watch does not repeatedly probe builders while game time is paused')
env.GetGameTimeSeconds = env.GetSystemTimeSeconds
Advance(55)
env.GetSelectedUnits = function() return selectedBuilders end
options.infoShareWorld:Set(false)
options.infoShareWorld:Set(true)
env.GetSelectedUnits = function() return {} end
Advance(5)
probes = 0
Advance(1)
assert(probes == 0, 'Watches expire after 60 seconds and display settings do not renew them')
selectionObserver({ newSelection = { selectedBuilders[1] } })
local actualFocusArmy = env.GetFocusArmy
env.GetFocusArmy = function() return 2 end
sync.FocusArmyChanged()
env.GetFocusArmy = actualFocusArmy
sync.FocusArmyChanged()
probes = 0
Advance(1)
assert(probes == 0, 'Focus loss clears watches and focus return does not rearm them')
local crowded, states, crowdedProbes, sampleVisits = {}, {}, {}, {}
focus = nil
for id = 200, 328 do
    local builderId = id
    local state = { dead = false, army = 1 }
    states[id] = state
    crowded[id - 199] = {
        IsDead = function() return state.dead end, GetArmy = function() return state.army end,
        GetEntityId = function() return builderId end,
        GetBlueprint = function() return { CategoriesHash = { ENGINEER = true } } end,
        GetFocus = function()
            crowdedProbes[builderId] = (crowdedProbes[builderId] or 0) + 1
            sampleVisits[builderId] = (sampleVisits[builderId] or 0) + 1
        end,
    }
end
selectionObserver({ newSelection = crowded })
crowdedProbes, sampleVisits = {}, {}
Advance(0.5)
states[200].dead, states[201].army = true, 2
for index = 1, 16 do
    sampleVisits = {}
    Advance(0.5)
    for _, count in pairs(sampleVisits) do
        assert(count == 1, 'Removal and cursor wrap do not revisit a builder in one sample')
    end
end
assert(not crowdedProbes[328], 'The 129th builder is not admitted when the watch is full')
local beforeDead, beforeTransferred = crowdedProbes[200], crowdedProbes[201]
Advance(9)
assert(crowdedProbes[200] == beforeDead and crowdedProbes[201] == beforeTransferred,
    'Dead or transferred builders are removed without further focus probes')
local function ExtraBuilder(id)
    return {
        IsDead = function() return false end, GetArmy = function() return 1 end,
        GetEntityId = function() return id end,
        GetBlueprint = function() return { CategoriesHash = { ENGINEER = true } } end,
        GetFocus = function() crowdedProbes[id] = (crowdedProbes[id] or 0) + 1 end,
    }
end
selectionObserver({ newSelection = { crowded[129], ExtraBuilder(329) } })
-- Let all retained entries expire without running a beat, then select the overflow builder.
time = time + 61
selectionObserver({ newSelection = { ExtraBuilder(330) } })
crowdedProbes[330] = 0
Advance(0.5)
assert(crowdedProbes[330] == 1, 'A full queue reclaims expired entries for a new selection')
env.GetFocusArmy = function() return 2 end
sync.FocusArmyChanged()
env.GetFocusArmy = actualFocusArmy
sync.FocusArmyChanged()
local almostFull = {}
for id = 400, 526 do table.insert(almostFull, ExtraBuilder(id)) end
selectionObserver({ newSelection = almostFull })
time = time + 61
selectionObserver({ newSelection = { ExtraBuilder(527), ExtraBuilder(528) } })
crowdedProbes[527], crowdedProbes[528] = 0, 0
Advance(0.5)
assert(crowdedProbes[527] == 1 and crowdedProbes[528] == 1,
    'A multi-builder selection reclaims expired slots when admission first reaches capacity')

-- A fresh legacy stream tests roster changes independently of the earlier scenarios.
env.__active_mods = {}
delayedFraction = 0.30
env.Start(env, scope, false, options)
Advance(0.5)
local beforeRoster = table.getn(tisPackets)
armies[4] = { human = true, nickname = 'Second ally', authorizedCommandSources = { 5 } }
env.IsAlly = function(a, b) return a == 1 and (b == 2 or b == 4) end
local second = { connected = true, authorizedCommandSources = { 5 } }
clients[7], clients.metadata = second, second
expectedClients[7] = true
clientOrder = { 7, 'metadata', 4, 3, 2, 1 }
delayedFraction = 0.40
Advance(0.5)
assert(tisPackets[beforeRoster + 1].remove and tisPackets[beforeRoster + 2].init
    and tisPackets[beforeRoster + 3].progress == 0.40,
    'Changing the numeric recipient set restarts the stream for the current allies')
beforeRoster = table.getn(tisPackets)
clientOrder = { 2, 7, 1, 3, 4, 'metadata' }
delayedFraction = 0.50
Advance(1)
assert(table.getn(tisPackets) == beforeRoster + 1 and tisPackets[beforeRoster + 1].progress == 0.50
    and not tisPackets[beforeRoster + 1].init and Latest().rows[1].progress == 50,
    'A fresh enumeration of the same recipients at ten ticks sends progress without reinitializing')
beforeRoster = table.getn(tisPackets)
clients[2].connected, clients[7].connected = false, false
expectedClients = {}
Advance(0.5)
assert(table.getn(tisPackets) == beforeRoster, 'Disconnected allies receive no legacy traffic')
clients[2].connected, expectedClients[2] = true, true
delayedFraction = 0.60
Advance(0.5)
assert(tisPackets[beforeRoster + 1].init and tisPackets[beforeRoster + 2].progress == 0.60,
    'An ally coming back after the recipient set emptied receives a fresh initialization')
beforeRoster = table.getn(tisPackets)
Advance(1.5)
assert(tisPackets[beforeRoster + 1].remove and tisPackets[beforeRoster + 2].init,
    'A gap longer than ten simulation ticks still restarts the stream')

local hqProgress = 0.41
local hqBp = { BlueprintId = 'ueb0201', CategoriesHash = { FACTORY = true, RESEARCH = true },
    General = { UpgradesFrom = 'ueb0101', UnitName = 'Land HQ' } }
env.__blueprints.ueb0201 = hqBp
local hq = {
    IsDead = function() return false end, GetArmy = function() return 1 end,
    GetEntityId = function() return 700 end, GetBlueprint = function() return hqBp end,
    GetFocus = function() return nil end,
    GetFractionComplete = function() return hqProgress end, GetPosition = function() return { 1, 2, 3 } end,
}
local factoryBp = { BlueprintId = 'ueb0101', CategoriesHash = { FACTORY = true } }
local factory = {
    IsDead = function() return false end, GetArmy = function() return 1 end,
    GetEntityId = function() return 701 end, GetBlueprint = function() return factoryBp end,
    GetFocus = function() return hq end,
}
local function FindHq(rows)
    for _, row in ipairs(rows) do
        if row.kind == 'hq' then return row end
    end
end
options.infoShareList:Set(true)
options.infoShareOwn:Set(true)
selectionObserver({ newSelection = { factory } })
Advance(0.5)
assert(not FindHq(renderedList), 'HQ upgrades are hidden by default')
options.infoShareHq:Set(true)
factoryBp.CategoriesHash = { ENGINEER = true }
Advance(0.5)
assert(not FindHq(renderedList), 'An HQ reached through an engineer is not a factory upgrade')
factoryBp.CategoriesHash = { FACTORY = true }
hqBp.CategoriesHash.RESEARCH = nil
Advance(0.5)
assert(not FindHq(renderedList), 'Support factory upgrades are excluded')
hqBp.CategoriesHash.RESEARCH = true
sync.EnhanceMessage({ { army = 1, category = 'tech', trigger = 'started', source = 'researchlandtech2' } })
Advance(2)
local hqRow = FindHq(renderedList)
assert(hqRow and hqRow.name == 'HQ T2' and hqRow.progress == 41 and hqRow.position[3] == 3,
    'Owned factory upgrades show the target HQ tier, progress and position')
assert(not FindHq(Latest().rows) and not Latest().enabled.hq, 'HQ progress stays out of the native exchange')
hqProgress = 1
Advance(0.5)
assert(FindHq(renderedList).phase == 'done', 'HQ completion follows the normal work result flow')
options.infoShareHq:Set(false)
assert(not FindHq(renderedList), 'Turning off HQ display hides even a result immediately')

print('PASS: InfoShare HUD, HQ progress, preview and native/Notify/TIS exchange; Start upvalues: ' .. startUpvalues)
