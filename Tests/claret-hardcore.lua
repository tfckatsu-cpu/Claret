local root = '../mods/ClaretHardcore/modules/'

local function Load(name, stubs)
    local env = setmetatable(stubs or {}, { __index = _G })
    env._G = env
    assert(loadfile(root .. name .. '.lua', 't', env))()
    return env
end

local replay, over, saves = nil, nil, 0
local roster = { armiesTable = { { human = true }, { human = false } } }
local scenario
local clientReads = 0
local state = Load('Session', {
    SessionIsReplay = function() return replay end,
    SessionIsGameOver = function() return over end,
    SessionGetScenarioInfo = function() return scenario end,
    GetArmiesTable = function() return roster end,
    GetSessionClients = function()
        clientReads = clientReads + 1
        return { { connected = true }, { connected = true } }
    end,
    SavePreferences = function() saves = saves + 1 end,
    LOG = function() end,
    WARN = function() end,
})
local function Option(value)
    return {
        Get = function() return value end,
        Set = function(_, nextValue) value = nextValue end,
        Save = function() end,
    }
end
local options = {
    anonymous = Option(true), construction = Option(false), defense = Option(true),
    defenseQuota = Option(true), screamer = Option(false),
}
local solo = state.Create(options, false)
assert(not solo.CanEdit())
local applied
solo.Activate(1, function(key, enabled)
    if key == 'anonymous' then error('apply failure') end
    applied = enabled
end)
assert(solo.CanEdit() and solo.Toggle('construction'))
assert(solo.Get('construction') and solo.active.construction and applied and saves == 1)
assert(table.concat(solo.keys, ',') == 'anonymous,construction,screamer')
for _, key in ipairs({'defense', 'defenseQuota'}) do
    assert(solo.Get(key) == nil and not solo.Toggle(key) and options[key]:Get() and saves == 1,
        key .. ' stays dormant without changing the saved preference')
end
roster.armiesTable[2].human = true
assert(solo.CanEdit() and solo.Get('construction') and saves == 1)
local changed, reason = solo.Toggle('anonymous')
assert(not changed and reason == 'applyFailed' and solo.Get('anonymous') and options.anonymous:Get())
local network = state.Create(options, false)
network.Activate(1)
roster.armiesTable[2] = nil
assert(network.active.construction and not network.active.defense and not network.active.defenseQuota
    and not network.Toggle('anonymous') and network.Get('anonymous'))
local observer = state.Create(options, false)
observer.Activate(-1)
assert(not observer.CanEdit())
scenario = { ArmySetup = { ARMY_1 = { ArmyIndex = 1, Human = true }, ARMY_2 = { ArmyIndex = 2, Human = false } } }
local hosted = state.Create(options, false)
hosted.Activate(1)
roster.armiesTable[2] = { human = true }
assert(hosted.CanEdit() and hosted.Toggle('screamer') and clientReads == 0)
scenario.ArmySetup.ARMY_2.Human = true
roster.armiesTable[2] = nil
local hostedWithOpponent = state.Create(options, false)
hostedWithOpponent.Activate(1)
scenario.ArmySetup.ARMY_2 = nil
assert(not hostedWithOpponent.CanEdit() and not hostedWithOpponent.Toggle('anonymous'))
replay = true
local playback = state.Create(options, true)
playback.Activate(1)
assert(not playback.active.anonymous and not playback.CanEdit())
replay, over = false, true
assert(hosted.CanEdit() and not hosted.CanPlay())
over = false
local localLaunch = state.Create(options, false)
scenario = nil
roster.armiesTable[1].human = nil
localLaunch.Activate(1)
assert(localLaunch.CanEdit() and localLaunch.Toggle('screamer'))
print('Hardcore: launch roster allows solo editing despite later client changes; opponents at launch keep settings locked')

local function CheckCards()
    local function Control(parent)
        local control = {
            children = {},
            OnDestroy = function() end,
            SetSolidColor = function(self, color) self.color = color end,
            SetText = function(self, text) self.text = text end,
            SetColor = function() end,
            EnableHitTest = function(self) self.hit = true end,
            DisableHitTest = function(self) self.hit = false end,
        }
        if parent then table.insert(parent.children, control) end
        return control
    end
    local place = setmetatable({}, { __index = function(self) return function() return self end end })
    local outlined, switches = 0, 0
    local toggled = {}
    local theme = {
        Colors = { transparent = 'transparent', surface = 'surface', pressed = 'pressed', hover = 'hover', raised = 'raised' },
        Fonts = {},
        Metrics = { coreCardWidth = 400, coreRowHeight = 40, coreRowStep = 48, buttonHeight = 36, text = 16, secondaryText = 14 },
        Outline = function(_, _, w, _, _, radius)
            assert(w == 400 and radius == 2)
            outlined = outlined + 1
        end,
        SettingsSwitch = function(_, _, w, h, _, compact)
            assert(w == 400 and h == 40 and compact)
            switches = switches + 1
            return function() end
        end,
    }
    local modules = {
        ['/lua/maui/group.lua'] = { Group = Control },
        ['/lua/maui/bitmap.lua'] = { Bitmap = Control },
        ['/lua/ui/uiutil.lua'] = { CreateText = Control },
        ['/mods/ClaretCore/modules/Theme.lua'] = theme,
        ['/lua/maui/layouthelpers.lua'] = { GetPixelScaleFactor = function() return 1 end },
    }
    local settings = Load('Settings', {
        import = function(path) return modules[path] end,
        ReUI = { UI = { FloorLayouter = function() return function() return place end end } },
        table = setmetatable({ getn = function(t) return #t end }, { __index = table }),
    })
    local editable = false
    local session = {
        CanEdit = function() return editable end,
        keys = solo.keys,
        Get = function() return false end,
        Toggle = function(key) table.insert(toggled, key); return true end,
    }
    local loc = { Text = function(key) return key end, Subscribe = function() end }
    local settingsGroup = settings.Create(Control(), { scale = 1 }, { Localization = loc }, session)
    local first, status = settingsGroup.children[1], settingsGroup.children[4]
    assert(outlined == 3 and switches == 3 and settingsGroup.hit == false)
    assert(first.hit and not status.hit and first.color == 'transparent' and #settingsGroup.children == 4)
    first:HandleEvent({ Type = 'ButtonPress' })
    assert(#toggled == 0)
    editable = true
    first:HandleEvent({ Type = 'ButtonPress' })
    assert(toggled[1] == 'anonymous' and first.children[1].color == 'pressed')
    assert(status.text == 'clarethardcore.saved')
    settingsGroup.children[2]:HandleEvent({ Type = 'ButtonPress' })
    settingsGroup.children[3]:HandleEvent({ Type = 'ButtonPress' })
    assert(table.concat(toggled, ',') == 'anonymous,construction,screamer')
    -- Use the real public namespace/fallback in two newly mounted panels. A
    -- Russian key silently falling back to English is not a translated card.
    local public = setmetatable({}, { __index = _G })
    assert(loadfile('../mods/ClaretCore/modules/PublicLocalization.lua', 't', public))()
    local language = 'en'
    local strings = public.Create({ GetLanguage = function() return language end })
    assert(strings.Register('clarethardcore', settings.Strings))
    local labels = {}
    modules['/lua/ui/uiutil.lua'].CreateText = function(parent, value)
        table.insert(labels, value)
        return Control(parent)
    end
    for _, pair in ipairs({ { 'en', 'Hide player names and colors' }, { 'ru', 'Скрыть имена и цвета игроков' } }) do
        language = pair[1]
        labels = {}
        settings.Create(Control(), { scale = 1 }, { Localization = {
            Text = strings.Text, Subscribe = function() end,
        } }, session)
        assert(labels[1] == pair[2], 'wrong visible anonymous label in ' .. language)
    end
    for _, languages in ipairs({ { 'en', 'ru' }, { 'ru', 'en' } }) do
        for key in pairs(settings.Strings[languages[1]]) do
            local translated = settings.Strings[languages[2]][key]
            assert(type(translated) == 'string' and translated ~= '', 'missing Hardcore translation: ' .. key)
        end
    end
    strings.Destroy()
end
CheckCards()
print('Hardcore: active switch cards and live save feedback passed')

local button, template = { Left = true }, { type = 'templates', template = { templateData = { 2, 2 } } }
local building, unit = { type = 'item', id = 'building' }, { type = 'item', id = 'unit' }
local clicks = 0
local function click()
    clicks = clicks + 1
end
local stock = { OnClickHandler = click }
stock.BuildTemplate = function(key, modifiers)
    stock.OnClickHandler({ Data = template }, modifiers)
    return true
end
local function handler(name)
    return { name = name, handler = { ComponentClass = { HandleEvent = click } } }
end
local builds, templates, factory = handler('BuildOptions'), handler('BuildTemplates'), handler('BuildOptionsFactory')
local reui = { PrimaryHandlers = { builds, factory }, SecondaryHandlers = { templates } }
local useReUI = false
local construction = Load('Construction', {
    ReUI = {
        Exists = function(tag)
            assert(tag == 'ReUI.Construction >= 1.3.0')
            return useReUI
        end,
        Construction = { Panel = reui },
    },
    LOG = function() end,
    import = function() return stock end,
    __blueprints = { building = { CategoriesHash = { STRUCTURE = true }, General = {} }, unit = { CategoriesHash = {} } },
    GetSelectedUnits = function() return {} end,
})
local blocked = true
local function enabled() return blocked end
local close = construction.Install(enabled)
assert(stock.OnClickHandler({ Data = building }, button))
assert(stock.OnClickHandler({ Data = template }, button))
assert(clicks == 0)
stock.OnClickHandler({ Data = unit }, button)
stock.OnClickHandler({ Data = { type = 'templates', template = { templateData = { { id = 'unit' } } } } }, button)
assert(stock.BuildTemplate('T', button) and clicks == 3)
local cachedClick = stock.OnClickHandler
blocked = false
cachedClick({ Data = building }, button)
assert(clicks == 4)
blocked = true
assert(cachedClick({ Data = building }, button) and clicks == 4)
close()
assert(stock.OnClickHandler == click)
useReUI = true
close = construction.Install(enabled)
local press = { Type = 'ButtonDClick', Modifiers = button }
local buildEvent = builds.handler.ComponentClass.HandleEvent
assert(buildEvent({ data = building }, nil, press))
assert(templates.handler.ComponentClass.HandleEvent({}, nil, press))
buildEvent({ data = unit }, nil, press)
assert(clicks == 5 and factory.handler.ComponentClass.HandleEvent == click)
blocked = false
buildEvent({ data = building }, nil, press)
assert(clicks == 6)
close()
assert(builds.handler.ComponentClass.HandleEvent == click)
print('Hardcore: stock and ReUI building clicks blocked; unit and keyboard paths passed')

-- Historical dormant helpers, not features of the currently registered UI.
-- Keep their original behavioral contracts for a deliberate future restoration.
local function CheckDefensePlacement()
    local function pass() return false end
    local view = { HandleEvent = pass }
    local views = { main = view }
    local function register(newView) views.split = newView end
    local function mark()
        local previous = view.HandleEvent
        view.HandleEvent = function(self, event) previous(self, event) end
    end
    local world = { GetWorldViews = function() return views end, RegisterWorldView = register, MarkStartPositions = mark }
    local mode, activeTemplate, enabled, notices = { 'build', { name = 'aa' } }, nil, true, 0
    local quotaOn, completed = false, 0
    local function Blueprint(...)
        local tags = {}
        for _, tag in ipairs({...}) do tags[tag] = true end
        return { CategoriesHash = tags }
    end
    local modules = {
        ['/lua/ui/game/worldview.lua'] = world,
        ['/lua/ui/game/commandmode.lua'] = { GetCommandMode = function() return mode end },
        ['/mods/ClaretCore/modules/Theme.lua'] = { Colors = { warning = 'warning' } },
        ['/lua/ui/game/textdisplay.lua'] = { PrintToScreen = function(data)
            assert(data.text == 'clarethardcore.defenseBlocked' or data.text == 'clarethardcore.quotaBlocked')
            notices = notices + 1
        end },
    }
    local module = Load('Construction', {
        import = function(path) return assert(modules[path], path) end,
        IsDestroyed = function() return false end,
        GetActiveBuildTemplate = function() return activeTemplate end,
        table = setmetatable({ getn = function(t) return #t end }, { __index = table }),
        __blueprints = {
            aa = Blueprint('STRUCTURE', 'DEFENSE', 'ANTIAIR', 'TECH1'),
            flak = Blueprint('STRUCTURE', 'DEFENSE', 'ANTIAIR', 'TECH2'),
            mobileAA = Blueprint('MOBILE', 'ANTIAIR', 'TECH1'),
            pd = Blueprint('STRUCTURE', 'DEFENSE', 'DIRECTFIRE', 'TECH2'),
            torpedo = Blueprint('STRUCTURE', 'DEFENSE', 'DIRECTFIRE', 'ANTINAVY', 'TECH1'),
            power = Blueprint('STRUCTURE', 'TECH1'),
        },
    })
    local cleanup
    local quota = { IsFull = function(tier) return tier == 2 and completed >= 2 end }
    module.InstallDefense({ Defer = function(_, callback) cleanup = callback end },
        function() return enabled end, { Text = function(key) return key end }, quota,
        function() return quotaOn end)
    local function clickAt(viewToClick, shouldBlock)
        local consumed = viewToClick:HandleEvent { Type = 'ButtonPress', Modifiers = { Left = true, Shift = true } }
        assert(not not consumed == shouldBlock)
        consumed = viewToClick:HandleEvent { Type = 'ButtonRelease', Modifiers = {} }
        assert(not not consumed == shouldBlock)
    end
    clickAt(view, true)
    for _, id in ipairs({ 'flak', 'mobileAA', 'torpedo', 'power' }) do
        mode[2].name = id
        clickAt(view, false)
    end
    activeTemplate = { 2, 2, { 'power' }, { 'aa' } }
    clickAt(view, true)
    activeTemplate[4][1] = 'flak'
    clickAt(view, false)
    activeTemplate[4][1] = 'pd'
    world.MarkStartPositions()
    clickAt(view, true)
    activeTemplate = nil
    mode[2].name = 'pd'
    assert(not view:HandleEvent { Type = 'ButtonPress', Modifiers = { Left = true, Right = true } })
    assert(not view:HandleEvent { Type = 'ButtonPress', Modifiers = { Left = true, Middle = true } })
    local split = { HandleEvent = pass }
    world.RegisterWorldView(split)
    clickAt(split, true)
    enabled = false
    clickAt(split, false)
    enabled = true
    quotaOn = true
    clickAt(split, false)
    completed = 1
    mode[2].name = 'power'
    activeTemplate = { 2, 2, { 'power' }, { 'pd' }, { 'pd' } }
    clickAt(view, false)
    clickAt(view, false)
    completed = 2
    clickAt(view, true)
    activeTemplate = nil
    mode[2].name = 'pd'
    clickAt(view, true)
    mode[2].name = 'aa'
    clickAt(view, true)
    cleanup()
    clickAt(view, false)
    assert(split.HandleEvent == pass and world.RegisterWorldView == register and world.MarkStartPositions == mark)
    assert(notices == 7)
end
CheckDefensePlacement()
print('Hardcore dormant helper: defense exclusion and quota guards cover individual and template placement')

local function CheckDefenseQuota()
    local now, beat, cleanup = 0, nil, nil
    local trace = {}
    local function pass() return 'stock' end
    local commands = { OnCommandIssued = pass }
    local game = {
        AddBeatFunction = function(callback) assert(not beat); beat = callback end,
        RemoveBeatFunction = function(callback) assert(beat == callback); beat = nil end,
    }
    local module = Load('DefenseQuota', {
        import = function(path) return path == '/lua/ui/game/gamemain.lua' and game or commands end,
        GetSystemTimeSeconds = function() return now end,
        GetGameTimeSeconds = function() return now end,
        LOG = function(message) trace[#trace + 1] = message end,
        table = dofile('Tests/lua50-sizes-helper.lua')(),
    })
    local function unit(id, blueprint, x)
        return {
            GetArmy = function() return 1 end,
            GetEntityId = function() return id end,
            GetPosition = function() return { x, 0, 0 } end,
            GetBlueprint = function() return { BlueprintId = blueprint } end,
            GetFractionComplete = function(self) return self.fraction end,
            IsDead = function(self) return self.dead end,
        }
    end
    local builder = unit(1, 'engineer', 0)
    builder.GetFocus = function(self) return self.focus end
    builder.GetCommandQueue = function(self) return self.queue end
    local quota = module.Create({
        Guard = function(_, callback) return callback end,
        Defer = function(_, callback) cleanup = callback end,
    }, 1, function() return true end, function(id) return id == 'pd1' and 1 or 2 end, function() return true end)
    local built, updates = nil, 0
    quota.Listen(function(completed, limit)
        assert(limit == 2)
        built = completed
        updates = updates + 1
    end)
    local function issued(blueprint, x)
        assert(commands.OnCommandIssued {
            CommandType = 'BuildMobile', Blueprint = blueprint,
            Units = { builder }, Target = { Position = { x, 0, 0 } },
        } == 'stock')
    end

    issued('pd1', 10)
    issued('pd1', 20)
    issued('pd1', 20)
    issued('pd1', 30)
    builder.queue = {
        { type = 'BuildMobile', position = { 20, 0, 0 } },
        { type = 'BuildMobile', position = { 30, 0, 0 } },
    }
    builder.focus = unit(11, 'pd1', 10)
    builder.focus.fraction = 0.999
    beat()
    assert(built[1] == 0 and not quota.IsFull(1) and updates == 1)
    builder.focus.fraction = 1
    beat()
    assert(built[1] == 1 and not quota.IsFull(1) and updates == 2)
    builder.focus.dead = true
    builder.focus = unit(12, 'pd1', 20)
    builder.focus.fraction = 1
    beat()
    assert(built[1] == 2 and quota.IsFull(1) and not quota.IsFull(2) and updates == 3)
    builder.focus = unit(13, 'pd1', 30)
    builder.focus.fraction = 1
    beat()
    assert(built[1] == 3 and quota.IsFull(1) and updates == 4 and not beat)

    builder.queue = {}
    issued('pd2', 40)
    issued('pd2', 50)
    builder.focus = unit(14, 'pd2', 40)
    builder.focus.fraction = 0.5
    beat()
    assert(built[2] == 0 and not quota.IsFull(2) and updates == 4)
    builder.focus.dead = true
    now = 4
    beat()
    assert(built[1] == 3 and built[2] == 0 and updates == 4 and not beat)
    local events = table.concat(trace, '\n')
    assert(events:find('completed at 0.0s: T1 pd1 (30.0, 0.0) entity=13 builtT1=3 builtT2=0', 1, true))
    assert(events:find('order no longer visible at 4.0s: T2 pd2 (50.0, 0.0)', 1, true))

    for count = 1, 2 do
        local x = 50 + count * 10
        issued('pd2', x)
        assert(beat, 'an order after the list empties restarts sampling')
        builder.focus = unit(14 + count, 'pd2', x)
        builder.focus.fraction = 0.5
        beat()
        assert(beat and built[2] == count - 1 and updates == 4 + count - 1,
            'an unfinished order keeps sampling without publishing a completion')
        builder.focus.fraction = 1
        beat()
        assert(built[1] == 3 and built[2] == count and updates == 4 + count
            and quota.IsFull(2) == (count == 2) and not beat,
            'separate T2 completion ' .. count .. ' updates the quota once and stops sampling')
    end
    cleanup()
    assert(not beat and commands.OnCommandIssued == pass)
end
CheckDefenseQuota()
print('Hardcore dormant helper: quota and display change only on observed completion, including previously queued orders')

local focusArmy = 1
local armies = { armiesTable = {
    { nickname = 'Alice', color = 'ffaa0000' },
    { nickname = 'Ally A', color = 'ff00aa00' },
    { nickname = 'Ally B', color = 'ff0000aa' },
    { nickname = 'Enemy A', color = 'ffaa00aa' },
    { nickname = 'Enemy B', color = 'ffaaaa00' },
    { civilian = true, color = 'ff757575' },
    { nickname = 'Ally C', color = 'ff005599' },
    { nickname = 'Ally D', color = 'ff555522' },
    { nickname = 'Ally E', color = 'ff444488' },
    { nickname = 'Ally F', color = 'ff665544' },
    { nickname = 'Ally G', color = 'ff996644' },
} }
local allySlots = { 2, 3, 7, 8, 9, 10, 11 }
local allied = {}
for _, index in ipairs(allySlots) do allied[index] = true end
local clients = { { name = 'Alice', authorizedCommandSources = { 1 } }, { name = 'Bob' } }
local armyRefreshes = 0
local armyModule = { OptionShowPlayerNames = 'on', Observable = { Set = function() armyRefreshes = armyRefreshes + 1 end } }
local clientModule = { OptionShowPlayerNames = 'off', Observable = { Set = function() end } }
local chat = { OnReceive = function(sender) return sender end }
local ping = {
    DisplayPing = function(data) return data[1].Color end,
    SimCallback = function(request) return request.Args.Color end,
}
local mfd = { TeamColorHandler = click, TeamColorSettingStartup = click }
local palette, paletteColors
local identity = Load('Identity', {
    GetArmiesTable = function() return armies end,
    GetSessionClients = function() return clients end,
    GetFocusArmy = function() return focusArmy end,
    IsAlly = function(focus, index) return focus == 1 and allied[index] end,
    TeamColorMode = function(value)
        if type(value) == 'string' then paletteColors = value else palette = value end
    end,
    table = setmetatable({ getn = function(t) return #t end }, { __index = table }),
    math = setmetatable({ mod = math.fmod }, { __index = math }),
    import = function(path)
        if path:find('armiestable') then return armyModule end
        if path:find('sessionclients') then return clientModule end
        if path:find('ChatController') then return chat end
        if path:find('ping.lua') then return ping end
        return mfd
    end,
})
local function text(key)
    if key == 'clarethardcore.player' then return 'Player %d' end
    return 'Observer %d'
end
local restore, colors = identity.Install({ Text = text })
assert(clients[1].name == 'Player 1' and clients[2].name == 'Observer 2')
assert(chat.OnReceive('Alice') == 'Player 1')
local masked = armies.armiesTable
assert(masked[1].color == 'ffe3e8ec' and masked[6].color == 'ff757575')
assert(masked[4].color == masked[5].color and masked[4].color ~= masked[1].color)
local usedColors = { [masked[1].color] = true, [masked[4].color] = true }
for _, index in ipairs(allySlots) do
    local color = masked[index].color
    assert(not usedColors[color], 'Repeated team color for army ' .. index)
    usedColors[color] = true
end
local marker = { Owner = 0, Color = 'ffaa0000' }
assert(ping.DisplayPing({ marker }) == masked[1].color and marker.Color == 'ffaa0000')
assert(ping.DisplayPing({ { Owner = 1, Color = 'ff00aa00' } }) == masked[2].color)
assert(ping.SimCallback({ Func = 'SpawnPing', Args = { Owner = 0, Color = 'ffb5b5b5' } }) == 'ffaa0000')
colors()
local expectedPalette = {}
for index, army in ipairs(masked) do expectedPalette[index] = army.color end
assert(paletteColors == table.concat(expectedPalette, ','))
focusArmy = -1
armies = { armiesTable = { { nickname = 'Carol', color = 'ff0044aa' } } }
armyModule.Observable:Set(armies)
assert(chat.OnReceive('Carol') == 'Player 1' and armies.armiesTable[1].color == 'ffb5b5b5')
assert(paletteColors == 'ffb5b5b5')
identity.TeamColorMode(false)
assert(palette == true)
focusArmy = 1
restore(true)
assert(palette == false and mfd.TeamColorHandler == click and armyModule.OptionShowPlayerNames == 'on')
assert(armies.armiesTable[1].nickname == 'Carol' and clients[1].name == 'Alice')
assert(armyRefreshes == 3)
print('Hardcore: aliases, eight distinct team colors, shared enemy color, spectator gray, pings and cleanup passed')

local function CheckRoll(bits, expected, enabled, withAssets, elapsed, cancelOverlay)
    local index, tick = 0, 100
    local beat, cleanup
    local game = {
        AddBeatFunction = function(fn) assert(not beat); beat = fn end,
        RemoveBeatFunction = function(fn) assert(beat == fn); beat = nil end,
    }
    local sources = {
        math = setmetatable({ random = function()
            index = index + 1
            return assert(tonumber(bits:sub(index, index)), 'unexpected extra random draw')
        end }, { __index = math }),
        GetGameTimeSeconds = function() return tick / 10 end,
        IsDestroyed = function(object) return object.destroyed end,
        DiskGetFileInfo = function() return withAssets and {} end,
    }
    local image, sound, passThrough, frameUpdates, filled
    local parent = {}
    local overlay = {
        DisableHitTest = function() passThrough = true end,
        Depth = { Set = function() end },
        Width = { Set = function() end },
        Height = { Set = function() end },
        SetTexture = function(_, texture) image = texture end,
        SetNeedsFrameUpdate = function(_, value) frameUpdates = value end,
        Destroy = function(self) self.destroyed = true end,
    }
    sources.import = function()
        return { Bitmap = function(parent, texture)
            image = texture
            overlay.destroyed = false
            return overlay
        end }
    end
    sources.ReUI = { UI = { FloorLayoutFor = function(control)
        assert(control == overlay)
        return { Fill = function(_, frame) filled = frame end }
    end } }
    sources.Sound = function(info) return info.Bank .. '/' .. info.Cue end
    sources.PlaySound = function(cue) sound = cue end
    local scope = { Defer = function(_, fn) cleanup = fn end }
    local setEnabled = Load('Screamer', sources).Create(scope, parent, function() return true end, game)
    setEnabled(enabled)
    assert((beat ~= nil) == enabled and index == 0)
    setEnabled(false)
    assert(not beat and not sound)
    tick = tick + 10
    setEnabled(enabled)
    if not enabled then assert(not beat and index == 0); cleanup(); return end
    setEnabled(true)
    beat()
    assert(index == 0, 'no replay of disabled ticks or duplicate beats')
    tick = tick + (elapsed or 1)
    beat()
    beat()
    assert(index == #bits and (sound ~= nil) == expected, 'one roll per elapsed game tick')
    if not expected then cleanup(); assert(not beat); return end
    assert(passThrough and frameUpdates and filled == parent)
    if cancelOverlay == 'disable' then
        setEnabled(false)
        assert(overlay.destroyed and not beat and index == #bits, 'disable immediately removes an active overlay')
        tick = tick + 10
        setEnabled(true)
        beat()
        assert(index == #bits, 'reenabling does not replay disabled ticks')
        cleanup()
        assert(not beat)
        return
    elseif cancelOverlay == 'cleanup' then
        cleanup()
        assert(overlay.destroyed and not beat and index == #bits, 'scope cleanup removes an active overlay and beat')
        return
    end
    if withAssets then
        local frames = '/mods/ClaretHardcore/textures/foxy-frames/frame-'
        assert(image == frames .. '01.png' and sound == 'ClaretHardcoreFoxy/Xscream2')
        overlay:OnFrame(0.05)
        assert(image == frames .. '02.png')
        overlay:OnFrame(0.60)
        assert(image == frames .. '14.png' and not overlay.destroyed)
        overlay:OnFrame(0.16)
    else
        assert(image == '/mods/ClaretHardcore/textures/fox.dds' and sound == 'Interface/UEF_Select_Radar')
        overlay:OnFrame(0.7)
    end
    assert(overlay.destroyed)
    cleanup()
    assert(not beat and index == #bits)
end
CheckRoll(string.rep('10', 20), true, true)
CheckRoll(string.rep('10', 19) .. '01', false, true)
CheckRoll(string.rep('10', 19) .. '01' .. string.rep('10', 20), true, true, false, 2)
CheckRoll(string.rep('01', 20) .. string.rep('10', 20), true, true)
CheckRoll('', false, false)
CheckRoll(string.rep('10', 20), true, true, true)
CheckRoll(string.rep('10', 20), true, true, true, 1, 'disable')
CheckRoll(string.rep('10', 20), true, true, false, 1, 'cleanup')
print('Hardcore: one roll per tick, live activation and cancellation, animation and fallback passed')

-- Inspect registration through Main, not just direct calls to dormant helpers.
-- Engine-facing services are spies; this is not a native hook or a real match.
local function CheckMain(isReplay)
    local function DormantOption()
        local option = Option(true)
        option.Set = function() error('dormant preference must not be written') end
        option.Save = function() error('dormant preference must not be saved') end
        return option
    end
    local prefs = {anonymous = Option(isReplay), construction = Option(true),
        defense = DormantOption(), defenseQuota = DormantOption(), screamer = Option(false)}
    local before = saves
    local preCreate, section, feature, lifetime, session, enabled, removed
    local deferred = {}
    local frame = {}
    local api = {
        Localization = {Register = function(id) assert(id == 'clarethardcore'); return true end},
        RegisterSettingsSection = function(definition)
            assert(not section and definition.id == 'claret-hardcore')
            section = definition
            return true
        end,
        RegisterFeature = function(id, start, option)
            assert(id == 'claret-hardcore.session' and not feature)
            feature, lifetime = start, option
            return true
        end,
    }
    local routes = {
        ['/mods/ClaretHardcore/modules/Session.lua'] = {Create = function(options, replayMode)
            assert(options == prefs and replayMode == isReplay)
            session = state.Create(options, replayMode)
            return session
        end},
        ['/mods/ClaretHardcore/modules/Settings.lua'] = {Strings = {}},
        ['/mods/ClaretCore/modules/OfficialModules.lua'] = {},
        ['/mods/ClaretHardcore/modules/Construction.lua'] = {Install = function(predicate)
            assert(not enabled and not isReplay and predicate())
            enabled = predicate
            return function() removed = true end
        end},
        ['/lua/ui/game/gamemain.lua'] = {OriginalFocusArmy = 1},
        ['/mods/ClaretHardcore/modules/Screamer.lua'] = {Create = function(scope, parent, canPlay)
            assert(parent == frame and enabled and not isReplay)
            return function(value) assert(value == false) end
        end},
    }
    local env = setmetatable({LOG = function() end, ReUI = {
        Require = function() end,
        Core = {OnPreCreateUI = function(callback) assert(not preCreate); preCreate = callback end},
        Options = {Mods = {ClaretHardcore = prefs}}, ClaretCore = {APIv1 = api},
    }, GetFrame = function() return frame end,
        import = function(path) return assert(routes[path], 'unexpected Hardcore registration import: ' .. path) end,
    }, {__index = _G})
    assert(loadfile('../mods/ClaretHardcore/Main.lua', 't', env))()
    replay, over, scenario = isReplay, false, nil
    roster = {armiesTable = {{human = true}, {human = false}}}
    env.Main(isReplay)
    assert(section and feature and lifetime.Get() == not isReplay)
    assert(table.concat(session.keys, ',') == 'anonymous,construction,screamer')
    assert(prefs.defense:Get() and prefs.defenseQuota:Get() and saves == before)
    if isReplay then
        assert(not preCreate and not enabled and not session.active.construction,
            'replay registers no active construction hook')
        assert(not session.active.anonymous, 'a saved identity challenge stays inactive in replay')
    else
        assert(preCreate)
        preCreate()
        feature({Defer = function(_, fn) table.insert(deferred, fn) end})
        assert(enabled and enabled() and session.CanEdit(), 'the active construction contract is still registered')
        for _, name in ipairs({'defense', 'defenseQuota'}) do
            assert(session.Get(name) == nil and not session.Toggle(name) and prefs[name]:Get())
        end
        assert(saves == before, 'dormant options cannot rewrite existing preferences')
        for i = #deferred, 1, -1 do deferred[i]() end
        assert(removed and not session.CanEdit(), 'active session cleanup removes construction and deactivates settings')
    end
end
CheckMain(false)
CheckMain(true)
print('Hardcore: actual Main registration excludes dormant defense routes and preserves saved options')
