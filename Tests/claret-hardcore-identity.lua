-- Explicit Hardcore OFF must respect the current stock name option before
-- republishing rosters. No native session/profile is involved in this fixture.
-- Source route: FAF 3841 (f643861f), options.lua:1008-1024, ArmiesTable.lua:37-56
-- and SessionClients.lua:41-59. The setter changes both modules immediately;
-- stock's raw-roster postprocessing happens on a subsequent update.
local function New(armyMode, clientMode, focus)
    local w = { focus = focus or 1, armyEvents = {}, clientEvents = {}, nativeCalls = {} }
    local function Raw()
        return {armiesTable = {
            {nickname = 'SAMPLE-OWN', color = 'own'},
            {nickname = 'SAMPLE-ALLY', color = 'ally'},
            {nickname = 'SAMPLE-ENEMY', color = 'enemy'},
            {nickname = 'SAMPLE-CIVILIAN', color = 'civilian', civilian = true},
        }}, {
            {name = 'SAMPLE-OWN', authorizedCommandSources = {1}},
            {name = 'SAMPLE-ALLY', authorizedCommandSources = {2}},
            {name = 'SAMPLE-ENEMY', authorizedCommandSources = {3}},
        }
    end
    w.armies, w.clients = Raw()
    local function armySet(_, roster)
        local names = {}
        for i, record in ipairs(roster.armiesTable) do names[i] = record.nickname end
        table.insert(w.armyEvents, names)
    end
    local function clientSet(_, roster)
        local names = {}
        for i, record in ipairs(roster) do names[i] = record.name end
        table.insert(w.clientEvents, names)
    end
    w.armyModule = {OptionShowPlayerNames = armyMode or 'on', Observable = {Set = armySet}}
    w.clientModule = {OptionShowPlayerNames = clientMode or 'on', Observable = {Set = clientSet}}
    w.armySet, w.clientSet = armySet, clientSet
    w.chat = {OnReceive = function(sender) return sender end}
    w.ping = {DisplayPing = function(data) return data[1].Color end,
        SimCallback = function(request) return request.Args.Color end}
    local mfd = {TeamColorHandler = function() end, TeamColorSettingStartup = function() end}
    local function native(value) table.insert(w.nativeCalls, value) end
    w.native = native
    local routes = {
        ['/lua/ui/override/armiestable.lua'] = w.armyModule,
        ['/lua/ui/override/sessionclients.lua'] = w.clientModule,
        ['/lua/ui/game/chat/ChatController.lua'] = w.chat,
        ['/lua/ui/game/ping.lua'] = w.ping,
        ['/lua/ui/game/multifunction.lua'] = mfd,
    }
    local env = setmetatable({
        import = function(path) return assert(routes[path], 'unexpected identity import: ' .. path) end,
        GetFocusArmy = function()
            if w.focusFault then error('unavailable focus') end
            return w.focus
        end,
        IsAlly = function(_, army) return army == 2 end,
        IsEnemy = function(army, _)
            if w.enemyFault then error('unavailable relationship') end
            return army == 3
        end,
        GetArmiesTable = function() return w.armies end,
        GetSessionClients = function() return w.clients end,
        TeamColorMode = native,
        SavePreferences = function() error('identity handoff must not write preferences') end,
        WARN = function() end,
        table = setmetatable({getn = function(t) return #t end}, {__index = table}),
        math = setmetatable({mod = math.fmod}, {__index = math}),
    }, {__index = _G})
    env._G = env
    assert(loadfile('../mods/ClaretHardcore/modules/Identity.lua', 't', env))()
    w.env = env
    function w:Install()
        self.off, self.paint = env.Install({Text = function(key)
            return key == 'clarethardcore.player' and 'Player %d' or 'Observer %d'
        end})
        self.paint()
    end
    function w:StockMode(mode)
        self.clientModule.OptionShowPlayerNames = mode
        self.armyModule.OptionShowPlayerNames = mode
    end
    function w:StockRefresh()
        self.armies, self.clients = Raw()
        -- Model only the relevant policy: in this fixed roster, slot 3 is
        -- the opponent. The stock client policy distinguishes the own slot.
        local mode = self.armyModule.OptionShowPlayerNames
        if mode == 'allies-only' then
            self.armies.armiesTable[3].nickname = 'Player 3'
        elseif mode == 'off' then
            for i = 1, 3 do self.armies.armiesTable[i].nickname = 'Player ' .. i end
        end
        mode = self.clientModule.OptionShowPlayerNames
        if mode == 'allies-only' then
            self.clients[3].name = 'Player 3'
        elseif mode == 'off' then
            self.clients[2].name, self.clients[3].name = 'Player 2', 'Player 3'
        end
        self.armyModule.Observable:Set(self.armies)
        self.clientModule.Observable:Set(self.clients)
    end
    function w:AssertPublished(armyNames, clientNames)
        local lastArmy = assert(self.armyEvents[#self.armyEvents])
        local lastClient = assert(self.clientEvents[#self.clientEvents])
        for i, name in ipairs(armyNames) do
            assert(self.armies.armiesTable[i].nickname == name and lastArmy[i] == name,
                'army ' .. i .. ' expected ' .. name .. ', got ' .. tostring(lastArmy[i]))
        end
        for i, name in ipairs(clientNames) do
            assert(self.clients[i].name == name and lastClient[i] == name,
                'client ' .. i .. ' expected ' .. name .. ', got ' .. tostring(lastClient[i]))
        end
        assert(self.armies.armiesTable[4].nickname == 'SAMPLE-CIVILIAN', 'civilian is untouched')
    end
    return w
end

local unrestricted = {'SAMPLE-OWN', 'SAMPLE-ALLY', 'SAMPLE-ENEMY'}
local alliesOnly = {'SAMPLE-OWN', 'SAMPLE-ALLY', 'Player 3'}
local hiddenArmy = {'Player 1', 'Player 2', 'Player 3'}
local hiddenClient = {'SAMPLE-OWN', 'Player 2', 'Player 3'}

for _, refreshed in ipairs({false, true}) do
    local w = New()
    w:Install()
    w:StockMode('allies-only')
    if refreshed then w:StockRefresh() end
    w.off(true)
    w:AssertPublished(alliesOnly, alliesOnly)
    assert(w.armyModule.OptionShowPlayerNames == 'allies-only' and w.clientModule.OptionShowPlayerNames == 'allies-only')
    assert(w.armyModule.Observable.Set == w.armySet and w.clientModule.Observable.Set == w.clientSet)
end
print('Hardcore identity: immediate and post-refresh stock restrictive handoff')

do
    local w = New()
    w:Install()
    w:StockMode('off')
    w.off(true)
    w:AssertPublished(hiddenArmy, hiddenClient)
end
do
    local w = New('off', 'off')
    w:Install()
    w.off(true)
    w:AssertPublished(hiddenArmy, hiddenClient)
    assert(w.armyModule.OptionShowPlayerNames == 'off' and w.clientModule.OptionShowPlayerNames == 'off',
        'return own temporary option override to its previous value')
end
do
    local w = New()
    w:Install()
    w.off(true)
    w:AssertPublished(unrestricted, unrestricted)
    assert(w.armies.armiesTable[3].color == 'enemy' and w.env.TeamColorMode == w.native)
end
do
    local w = New('allies-only', 'allies-only', -1)
    w:Install()
    w.off(true)
    w:AssertPublished(unrestricted, unrestricted)
end
print('Hardcore identity: exact stock unrestricted, off and observer controls')

for _, fault in ipairs({'focusFault', 'enemyFault'}) do
    local w = New()
    w:Install()
    w:StockMode('allies-only')
    w[fault] = true
    w.off(true)
    local lastArmy, lastClient = w.armyEvents[#w.armyEvents], w.clientEvents[#w.clientEvents]
    assert(lastArmy[3] == 'Player 3' and lastClient[3] == 'Player 3',
        'a failed relationship/focus read must not restore an opposing name')
end
do
    local w = New()
    w:Install()
    w:StockMode('unknown-mode')
    w.off(true)
    w:AssertPublished(hiddenArmy, hiddenClient)
    assert(w.armyModule.OptionShowPlayerNames == 'unknown-mode' and w.clientModule.OptionShowPlayerNames == 'unknown-mode',
        'do not rewrite unknown options during handoff')
end
print('Hardcore identity: unknown policy/failed reads fail closed for owned names')

do
    local w = New()
    w:Install()
    local capturedArmies, capturedClients = w.armyModule.Observable.Set, w.clientModule.Observable.Set
    local capturedChat = w.chat.OnReceive
    local function laterArmy(self, roster) return capturedArmies(self, roster) end
    local function laterClient(self, roster) return capturedClients(self, roster) end
    local function laterChat(sender, payload) return capturedChat(sender, payload) end
    local function laterNative() end
    w.armyModule.Observable.Set, w.clientModule.Observable.Set = laterArmy, laterClient
    w.chat.OnReceive, w.env.TeamColorMode = laterChat, laterNative
    w.armies.armiesTable[2].nickname, w.armies.armiesTable[2].color = 'foreign-name', 'foreign-color'
    w.clients[2].name = 'foreign-client'
    local armiesBefore, clientsBefore, nativeBefore = #w.armyEvents, #w.clientEvents, #w.nativeCalls
    w.off(true)
    assert(w.armyModule.Observable.Set == laterArmy and w.clientModule.Observable.Set == laterClient)
    assert(w.chat.OnReceive == laterChat and w.env.TeamColorMode == laterNative)
    assert(w.armies.armiesTable[2].nickname == 'foreign-name' and w.armies.armiesTable[2].color == 'foreign-color')
    assert(w.clients[2].name == 'foreign-client')
    assert(#w.armyEvents == armiesBefore and #w.clientEvents == clientsBefore and #w.nativeCalls == nativeBefore,
        'do not publish through a stale captured owner or call a superseded palette setter')
    local nextArmies = {armiesTable = {{nickname = 'later-army', color = 'later-color'}}}
    local nextClients = {{name = 'later-client'}}
    w.armyModule.Observable:Set(nextArmies)
    w.clientModule.Observable:Set(nextClients)
    assert(nextArmies.armiesTable[1].nickname == 'later-army' and nextArmies.armiesTable[1].color == 'later-color'
        and nextClients[1].name == 'later-client', 'retired roster callbacks forward untouched')
    assert(w.chat.OnReceive('SAMPLE-OWN') == 'SAMPLE-OWN', 'retired chat wrapper forwards untouched')
end
print('Hardcore identity: foreign fields and forwarding owners preserved')

do
    local w = New()
    w:Install()
    local n, m = #w.armyEvents, #w.clientEvents
    w.off()
    assert(#w.armyEvents == n and #w.clientEvents == m, 'scope teardown does not republish a roster')
    assert(w.armies.armiesTable[3].nickname == 'SAMPLE-ENEMY')
    w:Install()
    w:StockMode('allies-only')
    w.off(true)
    w:AssertPublished(alliesOnly, alliesOnly)
end
print('Hardcore identity: scope teardown and fresh generation')
