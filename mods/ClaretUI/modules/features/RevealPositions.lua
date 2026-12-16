local Group = import('/lua/maui/group.lua').Group
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local UI = import('/lua/ui/uiutil.lua')
local Helpers = import('/lua/maui/layouthelpers.lua')
local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local World = import('/lua/ui/game/worldview.lua')
local session
local hidden = { random = true, balanced = true, balanced_flex = true }
local factions = { [0] = 'UEF', [1] = 'AEON', [2] = 'CYBRAN', [3] = 'SERAPHIM' }
local revealed = { random_reveal = true, balanced_reveal = true, balanced_flex_reveal = true }
local ringTexture = '/textures/ui/common/game/marker/ring_nuke04.dds'
local plateTexture = '/mods/ClaretUI/textures/spawn-plate.png'

local function LoadPoints(path)
    local data = {}
    doscript('/lua/dataInit.lua', data)
    doscript(path, data)
    local chain = data.Scenario and data.Scenario.MasterChain
    local master = chain and chain['_MASTERCHAIN_']
    return master and master.Markers or {}
end

local function Position(marker)
    local pos = marker and marker.position
    if type(pos) == 'table' and type(pos[1]) == 'number' and type(pos[2]) == 'number'
        and type(pos[3]) == 'number' then return pos end
end

local function Slot(name)
    return type(name) == 'string' and tonumber(string.match(name, '^ARMY_(%d+)$'))
end

local function CollectPublic(options, focus, armies)
    if type(options.ScenarioFile) ~= 'string' then return {} end
    local maps = import('/lua/ui/maputil.lua')
    local map = maps.LoadScenarioInfoFile(options.ScenarioFile)
    if not map or map.hidePreviewMarkers or type(map.save) ~= 'string' then return {} end
    local slots = maps.GetArmiesFromScenario(map)
    if type(slots) ~= 'table' then return {} end
    local points = LoadPoints(map.save)
    local allied, skip, ownSlot = {}, {}, nil
    for index, army in pairs(armies) do
        local slot = not army.civilian and Slot(army.name)
        if slot and (index == focus or IsAlly(focus, index)) then
            allied[slot], skip[slot] = true, true
            if index == focus then ownSlot = slot end
        end
    end
    local ownPosition
    if ownSlot and GetGameTimeSeconds() <= 6 then
        for _, unit in ipairs(GetArmyAvatars() or {}) do
            if unit:GetArmy() == focus and unit:IsInCategory('COMMAND') then
                ownPosition = unit:GetPosition()
                break
            end
        end
    end
    local groups, withheld = options.RandomPositionGroups, {}
    -- Lobby pool IDs are not necessarily contiguous (team IDs may be sparse).
    for _, group in pairs(type(groups) == 'table' and groups or {}) do
        local friendly, otherAlly, resolved
        if type(group) == 'table' then
            for _, slot in ipairs(group) do
                if allied[slot] then friendly = true; if slot ~= ownSlot then otherAlly = true end end
                if ownPosition then
                    for _, name in ipairs(slots) do
                        local pos = Slot(name) == slot and Position(points[name])
                        if pos and math.abs(pos[1] - ownPosition[1]) < 2 and math.abs(pos[3] - ownPosition[3]) < 2 then
                            if resolved and resolved ~= slot then otherAlly = true end
                            resolved = slot
                        end
                    end
                end
            end
            if friendly then
                if otherAlly or not resolved then
                    for _, slot in ipairs(group) do withheld[slot] = true end
                else
                    skip[ownSlot] = nil
                    withheld[resolved] = true
                end
            end
        end
    end
    local rows, seen = {}, {}
    for _, name in ipairs(slots) do
        local pos = Position(points[name])
        local slot = Slot(name)
        if pos and not seen[name] and not skip[slot] and not withheld[slot] then
            seen[name] = true
            table.insert(rows, { id = name, pos = pos, anonymous = true })
        end
    end
    return rows
end

local function Collect()
    local scenario = SessionGetScenarioInfo()
    if not scenario then return {} end
    local options = scenario.Options or {}
    local mode = options.TeamSpawn
    if mode and revealed[mode] then return {} end
    local focus = GetFocusArmy()
    if not focus or focus <= 0 then return {} end
    local roster = GetArmiesTable()
    local armies = roster and roster.armiesTable or {}
    if hidden[mode] then return CollectPublic(options, focus, armies) end
    if not scenario.save then return {} end
    local points = LoadPoints(scenario.save)
    local rows = {}
    local ratings = type(options.Ratings) == 'table' and options.Ratings or {}
    for index, army in pairs(armies) do
        local pos = Position(points[army.name])
        if index ~= focus and not army.civilian and not IsAlly(focus, index) and pos then
            local rating = army.human and ratings[army.nickname]
            if type(rating) ~= 'number' or rating ~= rating or math.abs(rating) == math.huge then rating = nil end
            table.insert(rows, { id = army.name, pos = pos, name = army.nickname,
                color = army.color, faction = army.faction, rating = rating })
        end
    end
    return rows
end

local function Clear(owner)
    for _, entry in pairs(owner.controls) do entry.control:Destroy() end
    owner.controls = {}
    owner.updater:SetNeedsFrameUpdate(false)
end

local function FillAlpha(option)
    local value = option:Get()
    if type(value) ~= 'number' or value ~= value or value < 0 or value > 100 then value = 20 end
    return 1 - value / 100
end

local function CreateMarker(owner, row, view)
    local pixel = Helpers.GetPixelScaleFactor()
    local size = owner.options.revealPositionsScale:Get()
    if type(size) ~= 'number' or size ~= size or size < 50 or size > 200 then size = 100 end
    local scale = pixel * size / 100
    local L = ReUI.UI.FloorLayouter(scale)
    local function Pixels(value) return math.floor(value * scale + 0.5) end
    local padding, gap = Pixels(6), Pixels(4)
    local iconSize = Pixels(row.anonymous and 32 or 26)
    local hasAccent = row.color ~= nil and not row.anonymous
    local faction = factions[row.faction]
    local hasIcon = row.anonymous or faction ~= nil
    local bkgLeft = row.anonymous and iconSize + gap or 0
    local iconLeft = row.anonymous and 0 or padding + (hasAccent and Pixels(2) + gap or 0)
    local textLeft = hasIcon and iconLeft + iconSize + gap or iconLeft
    if row.anonymous then textLeft = textLeft + padding end
    local box = Group(view)
    L(box):AtLeftTopIn(view, 0, 0):Width(0):Height(32)
    box:Hide()
    if row.pos then box:EnableHitTest() else box:DisableHitTest() end
    box.Depth:Set(function() return view.Depth() + 2 end)
    local name = row.anonymous and ReUI.ClaretCore.Localization.Text('claretui.positions.unknown') or (row.name or '')
    local function Label(value, fontSize, color)
        local label = UI.CreateText(box, value, fontSize * scale / pixel, Theme.Fonts.body)
        label.Depth:Set(function() return box.Depth() + 4 end)
        label:SetColor(color)
        label:SetDropShadow(true)
        label:DisableHitTest()
        label.Left:Set(function() return box.Left() + textLeft end)
        return label
    end
    local text = Label(name, row.anonymous and 13 or 14, Theme.Colors.hudValue)
    local rating
    if row.rating then rating = Label(tostring(math.floor(row.rating + 0.5)), 12, Theme.Colors.muted) end
    local lineGap = rating and math.max(1, Pixels(1)) or 0
    local textHeight = text.Height() + (rating and rating.Height() or 0) + lineGap
    local height = math.max(Pixels(32), textHeight + padding * 2)
    local width = textLeft + math.max(text.Width(), rating and rating.Width() or 0) + padding
    box.Width:Set(width)
    box.Height:Set(height)
    text.Top:Set(function()
        return math.floor(box.Top() + (height - textHeight) / 2) + (rating and rating.Height() + lineGap or 0)
    end)
    if rating then rating.Top:Set(function() return text.Top() - lineGap - rating.Height() end) end
    local background = Bitmap(box)
    background:DisableHitTest()
    background.Depth:Set(function() return box.Depth() + 1 end)
    background.Left:Set(function() return box.Left() + bkgLeft end)
    background.Right:Set(box.Right)
    background.Top:Set(box.Top); background.Bottom:Set(box.Bottom)
    background:SetTexture(plateTexture)
    background:SetAlpha(FillAlpha(owner.options.revealPositionsFillTransparency))
    if hasAccent then
        local line = Bitmap(box)
        line.Depth:Set(function() return box.Depth() + 4 end)
        line:SetSolidColor(row.color)
        line:DisableHitTest()
        local accentHeight = Pixels(12)
        line.Left:Set(function() return box.Left() + padding end)
        line.Top:Set(function() return box.Top() + math.floor((height - accentHeight) / 2) end)
        line.Width:Set(Pixels(2))
        line.Height:Set(accentHeight)
    end
    if hasIcon then
        local icon = Bitmap(box)
        icon.Depth:Set(function() return box.Depth() + 4 end)
        icon:SetAlpha(1)
        icon:DisableHitTest()
        icon.Width:Set(iconSize); icon.Height:Set(iconSize)
        icon.Left:Set(function() return box.Left() + iconLeft end)
        icon.Top:Set(function() return math.floor(box.Top() + (height - iconSize) / 2) end)
        icon:SetTexture(row.anonymous and ringTexture
            or '/mods/ClaretUI/textures/factionmarks/' .. string.lower(faction) .. '.dds')
    end
    if not row.pos then return { control = box, background = background } end
    box.HandleEvent = function(control, event)
        if event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
            owner.dismissed[row.id] = true
            owner.controls[row.id] = nil
            control:Destroy()
            if not next(owner.controls) then owner.updater:SetNeedsFrameUpdate(false) end
            return true
        end
        return false
    end
    return {
        control = box, background = background, position = Vector(row.pos[1], row.pos[2], row.pos[3]),
        anchorX = hasIcon and iconLeft + iconSize / 2 or width / 2, anchorY = math.floor(height / 2),
    }
end

-- Menu samples have no map coordinates, slot IDs or dismissal handlers.
function CreatePreview(scope, box, options)
    local owner = { options = options }
    local samples = {}
    local function Refresh()
        for _, entry in ipairs(samples) do entry.control:Destroy() end
        local name = ReUI.ClaretCore.Localization.Text('claretui.preview.name')
        samples = {
            CreateMarker(owner, { name = name, faction = 1, rating = 1500, color = Theme.Colors.hudShield }, box),
            CreateMarker(owner, { anonymous = true }, box),
        }
        local first, second = samples[1].control, samples[2].control
        local gap = math.floor(8 * Helpers.GetPixelScaleFactor())
        box.Width:Set(math.max(first.Width(), second.Width()))
        box.Height:Set(first.Height() + gap + second.Height())
        second.Top:Set(function() return first.Bottom() + gap end)
        first:Show()
        second:Show()
    end
    scope:Bind(options.revealPositionsScale.OnChanged, Refresh)
    scope:Bind(options.revealPositionsFillTransparency.OnChanged, function()
        local alpha = FillAlpha(options.revealPositionsFillTransparency)
        for _, entry in ipairs(samples) do entry.background:SetAlpha(alpha) end
    end)
    Refresh()
    return Refresh
end

local function Expired(owner)
    local duration = owner.options.revealPositionsDuration:Get()
    return (duration == 60 or duration == 300 or duration == 600) and GetGameTimeSeconds() >= duration
end

local function Show(owner)
    Clear(owner)
    local view = World.viewLeft
    if not owner.enabled or not owner.ready or not view or Expired(owner) then return end
    for _, row in ipairs(owner.rows) do
        if not owner.dismissed[row.id] then owner.controls[row.id] = CreateMarker(owner, row, view) end
    end
    owner.view = view
    owner.updater:SetNeedsFrameUpdate(next(owner.controls) ~= nil)
end

function Start(self, scope, isReplay, options)
    if isReplay then return end
    local root = GetFrame(0)
    if not root then return end
    local owner = { rows = {}, controls = {}, dismissed = {}, enabled = false, ready = false, options = options }
    owner.updater = scope:Own(Group(root))
    ReUI.UI.FloorLayouter(1)(owner.updater):AtLeftTopIn(root, 0, 0):Width(0):Height(0)
    owner.updater:DisableHitTest()
    owner.updater.OnFrame = function()
        if Expired(owner) then Clear(owner); return end
        if World.viewLeft ~= owner.view then Show(owner); return end
        for _, entry in pairs(owner.controls) do
            local point = owner.view:Project(entry.position)
            if point then
                entry.control.Left:Set(math.floor(owner.view.Left() + point.x - entry.anchorX))
                entry.control.Top:Set(math.floor(owner.view.Top() + point.y - entry.anchorY))
                if not entry.positioned then
                    entry.positioned = true
                    entry.control:Show()
                end
            end
        end
    end
    local thread
    local localization = ReUI.ClaretCore.Localization
    scope:Defer(function()
        session = nil
        localization.Unsubscribe(owner)
        if thread then KillThread(thread) end
        Clear(owner)
    end)
    session = owner
    scope:Bind(options.revealPositionsDuration.OnChanged, function() Show(owner) end)
    scope:Bind(options.revealPositionsScale.OnChanged, function() Show(owner) end)
    scope:Bind(options.revealPositionsFillTransparency.OnChanged, function()
        local alpha = FillAlpha(options.revealPositionsFillTransparency)
        for _, entry in pairs(owner.controls) do
            entry.background:SetAlpha(alpha)
        end
    end)
    localization.Subscribe(owner, function() Show(owner) end)
    thread = ForkThread(function()
        WaitSeconds(5)
        while GetGameTimeSeconds() < 5 do WaitSeconds(0.1) end
        local ok, rows = pcall(Collect)
        if ok then owner.rows = rows else WARN('[ClaretUI] start positions unavailable: ' .. tostring(rows)) end
        owner.ready = true
        thread = nil
        Show(owner)
    end)
end

function SetVisible(self, visible)
    if not session then return end
    session.enabled = visible
    Show(session)
end
