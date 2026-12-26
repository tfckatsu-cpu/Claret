local neutral = 'ffb5b5b5'
local ownColor = 'ffe3e8ec'
local enemyColor = 'ffb38280'
-- Eight team colors total: the player's light gray and seven ally colors.
local allyColors = {
    'ff397cbe', -- blue
    'ff80c3a0', -- light green
    'ff6e5d9c', -- violet
    'ffb3a56a', -- sand
    'ff74c9e6', -- light cyan
    'ff32765d', -- deep green
    'ffb1a1d6', -- lavender
}
local allyColorCount = table.getn(allyColors)

-- During an explicit handoff, follow the current stock name option rather
-- than the option that was present when Hardcore installed its own mask.
-- If a restrictive policy cannot be evaluated, do not restore an owned name.
local function HideName(mode, index, focus)
    if mode == 'on' then return false end
    if mode ~= 'allies-only' then return true end
    if type(focus) ~= 'number' or focus ~= focus then return true end
    if focus <= 0 then return false end
    local ok, enemy = pcall(IsEnemy, index, focus)
    return not ok or enemy ~= false
end

function Install(loc)
    local armies = import('/lua/ui/override/armiestable.lua')
    local clients = import('/lua/ui/override/sessionclients.lua')
    local chat = import('/lua/ui/game/chat/ChatController.lua')
    local ping = import('/lua/ui/game/ping.lua')
    local mfd = import('/lua/ui/game/multifunction.lua')
    local playerPattern = loc.Text('clarethardcore.player')
    local observerPattern = loc.Text('clarethardcore.observer')
    local armyAliases, clientAliases = {}, {}
    local previousArmiesSet, previousClientsSet = armies.Observable.Set, clients.Observable.Set
    local previousArmyNames, previousClientNames = armies.OptionShowPlayerNames, clients.OptionShowPlayerNames
    local armyRecords, clientRecords
    local updatePalette
    local active = true

    local function refreshRosters(armyOwned, clientOwned)
        if armyOwned ~= false then
            local ok, failure = pcall(previousArmiesSet, armies.Observable, GetArmiesTable())
            if not ok then WARN('[ClaretHardcore] Army roster refresh failed: ' .. tostring(failure)) end
        end
        if clientOwned ~= false then
            local ok, failure = pcall(previousClientsSet, clients.Observable, GetSessionClients())
            if not ok then WARN('[ClaretHardcore] Client roster refresh failed: ' .. tostring(failure)) end
        end
    end

    local function maskArmies(roster)
        armyAliases, armyRecords = {}, {}
        local focus = GetFocusArmy()
        local hasPerspective = focus > 0 and roster.armiesTable[focus] and not roster.armiesTable[focus].civilian
        local allyCount = 0
        for index, army in ipairs(roster.armiesTable) do
            if not army.civilian then
                local color = neutral
                if hasPerspective then
                    if index == focus then
                        color = ownColor
                    elseif IsAlly(focus, index) then
                        color = allyColors[math.mod(allyCount, allyColorCount) + 1]
                        allyCount = allyCount + 1
                    else
                        color = enemyColor
                    end
                end
                local alias = string.format(playerPattern, index)
                armyRecords[index] = { army = army, armyIndex = index, nickname = army.nickname, color = army.color,
                    maskedName = alias, maskedColor = color }
                if army.nickname then armyAliases[army.nickname] = armyRecords[index] end
                army.nickname = alias
                army.color = color
            end
        end
    end

    local function maskClients(roster)
        clientAliases, clientRecords = {}, {}
        local armyTable = GetArmiesTable().armiesTable
        for index, client in ipairs(roster) do
            local armyRecord = armyAliases[client.name]
            local armyIndex = armyRecord and armyRecord.armyIndex
            if not armyIndex then
                for _, source in pairs(client.authorizedCommandSources or {}) do
                    local army = armyTable[source]
                    if army and not army.civilian then
                        armyIndex = source
                        break
                    end
                end
            end
            local alias = string.format(armyIndex and playerPattern or observerPattern, armyIndex or index)
            clientRecords[index] = { client = client, name = client.name, armyIndex = armyIndex, maskedName = alias }
            if client.name then clientAliases[client.name] = clientRecords[index] end
            client.name = alias
        end
    end

    local function onArmies(self, roster)
        if active then
            maskArmies(roster)
            if updatePalette then updatePalette(roster) end
        end
        return previousArmiesSet(self, roster)
    end
    local function onClients(self, roster)
        if active then maskClients(roster) end
        return previousClientsSet(self, roster)
    end
    armies.OptionShowPlayerNames = 'on'
    clients.OptionShowPlayerNames = 'on'
    armies.Observable.Set, clients.Observable.Set = onArmies, onClients
    maskArmies(GetArmiesTable())
    maskClients(GetSessionClients())

    local receive = chat.OnReceive
    local function onReceive(sender, payload)
        if not active then return receive(sender, payload) end
        local record = armyAliases[sender] or clientAliases[sender]
        return receive(record and record.maskedName or sender, payload)
    end
    chat.OnReceive = onReceive

    -- Mask received marker colors locally, keeping the sender's original
    -- color in the existing outgoing callback.
    local displayPing = ping.DisplayPing
    local function onDisplayPing(data)
        if not active then return displayPing(data) end
        local display = {}
        for index, marker in pairs(data) do
            local record = type(marker.Owner) == 'number' and armyRecords[marker.Owner + 1]
            if marker.Color and record then
                local copy = {}
                for key, value in pairs(marker) do copy[key] = value end
                copy.Color = record.army.color
                display[index] = copy
            else
                display[index] = marker
            end
        end
        return displayPing(display)
    end
    local sendPing = ping.SimCallback or SimCallback
    local function onSendPing(request, add)
        if active and request.Func == 'SpawnPing' and request.Args.Color then
            local record = armyRecords[request.Args.Owner + 1]
            if record and record.color then request.Args.Color = record.color end
        end
        return sendPing(request, add)
    end
    local previousPingCallback = rawget(ping, 'SimCallback')
    ping.DisplayPing, ping.SimCallback = onDisplayPing, onSendPing

    local previousHandler, previousStartup = mfd.TeamColorHandler, mfd.TeamColorSettingStartup
    local function keepPalette() end
    mfd.TeamColorHandler, mfd.TeamColorSettingStartup = keepPalette, keepPalette

    -- The native UI palette also controls world and strategic-map rendering.
    local nativeTeamColors = TeamColorMode
    local lastPalette
    local function applyWorldColors(roster)
        local colors = {}
        for index, army in ipairs(roster.armiesTable) do
            colors[index] = army.color or neutral
        end
        if table.getn(colors) == 0 then return end
        local palette = table.concat(colors, ',')
        if lastPalette == palette then return end
        nativeTeamColors(palette)
        nativeTeamColors(true)
        lastPalette = palette
        _G.TeamColorMode = keepPalette
    end

    -- Stock updates its army and client caches separately. Translate in
    -- place only where the current object, publisher and last alias are ours;
    -- sending the rosters through Set again would treat aliases as raw names.
    local languageOwner = {}
    local function onLanguage()
        if not active then return end
        local player, observer = loc.Text('clarethardcore.player'), loc.Text('clarethardcore.observer')
        if type(player) ~= 'string' or type(observer) ~= 'string' then return end
        playerPattern, observerPattern = player, observer
        if armies.Observable.Set == onArmies then
            local ok, current = pcall(GetArmiesTable)
            local rows = ok and current and current.armiesTable
            for index, record in pairs(armyRecords) do
                if rows and rows[index] == record.army and record.army.nickname == record.maskedName then
                    record.maskedName = string.format(player, index)
                    record.army.nickname = record.maskedName
                end
            end
        end
        if clients.Observable.Set == onClients then
            local ok, current = pcall(GetSessionClients)
            for index, record in pairs(clientRecords) do
                if ok and current and current[index] == record.client and record.client.name == record.maskedName then
                    record.maskedName = string.format(record.armyIndex and player or observer, record.armyIndex or index)
                    record.client.name = record.maskedName
                end
            end
        end
    end
    if loc.Subscribe and loc.Unsubscribe then
        local ok, added = pcall(loc.Subscribe, languageOwner, onLanguage)
        if not ok or not added then WARN('[ClaretHardcore] Language listener not confirmed') end
    end

    local function cleanup(refresh)
        if not active then return end
        active = false
        if loc.Subscribe and loc.Unsubscribe then
            local ok = pcall(loc.Unsubscribe, languageOwner)
            if not ok then WARN('[ClaretHardcore] Language listener cleanup not confirmed') end
        end
        if chat.OnReceive == onReceive then chat.OnReceive = receive end
        if ping.DisplayPing == onDisplayPing then ping.DisplayPing = displayPing end
        if ping.SimCallback == onSendPing then ping.SimCallback = previousPingCallback end
        if mfd.TeamColorHandler == keepPalette then mfd.TeamColorHandler = previousHandler end
        if mfd.TeamColorSettingStartup == keepPalette then mfd.TeamColorSettingStartup = previousStartup end
        local armyOwned = armies.Observable.Set == onArmies
        local clientOwned = clients.Observable.Set == onClients
        if armyOwned then armies.Observable.Set = previousArmiesSet end
        if clientOwned then clients.Observable.Set = previousClientsSet end
        if armies.OptionShowPlayerNames == 'on' then armies.OptionShowPlayerNames = previousArmyNames end
        if clients.OptionShowPlayerNames == 'on' then clients.OptionShowPlayerNames = previousClientNames end
        local focus
        if refresh then
            local ok, value = pcall(GetFocusArmy)
            if ok then focus = value end
        end
        for index, record in pairs(armyRecords) do
            if record.army.nickname == record.maskedName then
                local hide = refresh and HideName(armies.OptionShowPlayerNames, index, focus)
                if hide then record.army.nickname = string.format('Player %d', index)
                else record.army.nickname = record.nickname end
            end
            if record.army.color == record.maskedColor then record.army.color = record.color end
        end
        for index, record in pairs(clientRecords) do
            if record.client.name == record.maskedName then
                local hide = refresh and index ~= focus and HideName(clients.OptionShowPlayerNames, index, focus)
                if hide then record.client.name = string.format('Player %d', index)
                else record.client.name = record.name end
            end
        end
        if _G.TeamColorMode == keepPalette then
            _G.TeamColorMode = nativeTeamColors
            if lastPalette then nativeTeamColors(false) end
        end
        if refresh then refreshRosters(armyOwned, clientOwned) end
    end
    return cleanup, function()
        if not active then return end
        updatePalette = applyWorldColors
        updatePalette(GetArmiesTable())
        refreshRosters()
    end
end
