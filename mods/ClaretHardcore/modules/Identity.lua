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

    local function refreshRosters()
        local ok, failure = pcall(previousArmiesSet, armies.Observable, GetArmiesTable())
        if not ok then WARN('[ClaretHardcore] Army roster refresh failed: ' .. tostring(failure)) end
        ok, failure = pcall(previousClientsSet, clients.Observable, GetSessionClients())
        if not ok then WARN('[ClaretHardcore] Client roster refresh failed: ' .. tostring(failure)) end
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
                if army.nickname then armyAliases[army.nickname] = alias end
                armyRecords[index] = { army = army, nickname = army.nickname, color = army.color }
                army.nickname = alias
                army.color = color
            end
        end
    end

    local function maskClients(roster)
        clientAliases, clientRecords = {}, {}
        local armyTable = GetArmiesTable().armiesTable
        for index, client in ipairs(roster) do
            local alias = armyAliases[client.name]
            if not alias then
                for _, armyIndex in pairs(client.authorizedCommandSources or {}) do
                    local army = armyTable[armyIndex]
                    if army and not army.civilian then
                        alias = army.nickname
                        break
                    end
                end
            end
            alias = alias or string.format(observerPattern, index)
            if client.name then clientAliases[client.name] = alias end
            clientRecords[index] = { client = client, name = client.name }
            client.name = alias
        end
    end

    local function onArmies(self, roster)
        maskArmies(roster)
        if updatePalette then updatePalette(roster) end
        return previousArmiesSet(self, roster)
    end
    local function onClients(self, roster)
        maskClients(roster)
        return previousClientsSet(self, roster)
    end
    armies.OptionShowPlayerNames = 'on'
    clients.OptionShowPlayerNames = 'on'
    armies.Observable.Set, clients.Observable.Set = onArmies, onClients
    maskArmies(GetArmiesTable())
    maskClients(GetSessionClients())

    local receive = chat.OnReceive
    local function onReceive(sender, payload)
        return receive(armyAliases[sender] or clientAliases[sender] or sender, payload)
    end
    chat.OnReceive = onReceive

    -- Mask received marker colors locally, keeping the sender's original
    -- color in the existing outgoing callback.
    local displayPing = ping.DisplayPing
    local function onDisplayPing(data)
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
        if request.Func == 'SpawnPing' and request.Args.Color then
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

    local function cleanup(refresh)
        if chat.OnReceive == onReceive then chat.OnReceive = receive end
        if ping.DisplayPing == onDisplayPing then ping.DisplayPing = displayPing end
        if ping.SimCallback == onSendPing then ping.SimCallback = previousPingCallback end
        if mfd.TeamColorHandler == keepPalette then mfd.TeamColorHandler = previousHandler end
        if mfd.TeamColorSettingStartup == keepPalette then mfd.TeamColorSettingStartup = previousStartup end
        if armies.Observable.Set == onArmies then armies.Observable.Set = previousArmiesSet end
        if clients.Observable.Set == onClients then clients.Observable.Set = previousClientsSet end
        if armies.OptionShowPlayerNames == 'on' then armies.OptionShowPlayerNames = previousArmyNames end
        if clients.OptionShowPlayerNames == 'on' then clients.OptionShowPlayerNames = previousClientNames end
        local focus = refresh and GetFocusArmy()
        for index, record in pairs(armyRecords) do
            record.army.nickname, record.army.color = record.nickname, record.color
            if refresh and (previousArmyNames == 'off'
                or (previousArmyNames == 'allies-only' and focus > 0 and IsEnemy(index, focus))) then
                record.army.nickname = string.format('Player %d', index)
            end
        end
        for index, record in pairs(clientRecords) do
            record.client.name = record.name
            if refresh and index ~= focus and (previousClientNames == 'off'
                or (previousClientNames == 'allies-only' and focus > 0 and IsEnemy(index, focus))) then
                record.client.name = string.format('Player %d', index)
            end
        end
        if _G.TeamColorMode == keepPalette then _G.TeamColorMode = nativeTeamColors end
        if lastPalette then nativeTeamColors(false) end
        if refresh then refreshRosters() end
    end
    return cleanup, function()
        updatePalette = applyWorldColors
        updatePalette(GetArmiesTable())
        refreshRosters()
    end
end
