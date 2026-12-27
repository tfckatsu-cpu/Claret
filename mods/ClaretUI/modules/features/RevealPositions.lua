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
    for _, entry in ipairs(owner.controls) do entry.control:Destroy() end
    owner.controls = {}
    owner.layoutDirty = true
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
    local iconSize = Pixels(row.anonymous and 32 or 30)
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
        local label = UI.CreateText(box, value, fontSize * scale / pixel, 'Arial Bold')
        label.Depth:Set(function() return box.Depth() + 4 end)
        label:SetColor(color)
        label:SetDropShadow(true)
        label:DisableHitTest()
        label.Left:Set(function() return box.Left() + textLeft end)
        return label
    end
    local text = Label(name, row.anonymous and 13 or 14, Theme.Colors.hudValue)
    local rating
    if row.rating then
        rating = Label(tostring(math.floor(row.rating + 0.5)), 12, Theme.Colors.text)
        rating.Left:Set(text.Left)
    end
    local lineGap = rating and math.max(1, Pixels(1)) or 0
    local textHeight = text.Height() + (rating and rating.Height() or 0) + lineGap
    local height = math.max(Pixels(32), textHeight + padding * 2)
    local textWidth = math.max(text.Width(), rating and rating.Width() or 0)
    local width = textLeft + textWidth + padding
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
    local accentWidth, accentHeight = Pixels(2), Pixels(12)
    local line, icon
    if hasAccent then
        line = Bitmap(box)
        line.Depth:Set(function() return box.Depth() + 4 end)
        line:SetSolidColor(row.color)
        line:DisableHitTest()
        line.Left:Set(function() return box.Left() + padding end)
        line.Top:Set(function() return box.Top() + math.floor((height - accentHeight) / 2) end)
        line.Width:Set(accentWidth)
        line.Height:Set(accentHeight)
    end
    if hasIcon then
        icon = Bitmap(box)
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

    local halfIcon = math.floor(iconSize / 2)
    local anchorX = hasIcon and iconLeft + halfIcon or math.floor(width / 2)
    local anchorY = math.floor(height / 2)
    local captionWidth = textWidth + padding * 2
    local captionLeft = -math.floor(captionWidth / 2)
    local verticalGap = (hasIcon and halfIcon or 0) + gap
    local layouts = {
        { x = -anchorX, y = -anchorY, width = width, textLeft = textLeft, plateLeft = bkgLeft, plateRight = width },
    }
    if hasIcon then
        table.insert(layouts, { x = anchorX - width, y = -anchorY, width = width, textLeft = padding,
            plateLeft = 0, plateRight = width - bkgLeft, flipAccent = true })
    end
    table.insert(layouts, { x = captionLeft, y = verticalGap, width = captionWidth, textLeft = padding,
        plateLeft = 0, plateRight = captionWidth, vertical = true })
    table.insert(layouts, { x = captionLeft, y = -verticalGap - height, width = captionWidth, textLeft = padding,
        plateLeft = 0, plateRight = captionWidth, vertical = true })

    box.HandleEvent = function(_, event)
        if event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
            owner.dismissed[row.id] = true
            for index, entry in ipairs(owner.controls) do
                if entry.control == box then
                    table.remove(owner.controls, index)
                    break
                end
            end
            box:Destroy()
            owner.layoutDirty = true
            if not next(owner.controls) then owner.updater:SetNeedsFrameUpdate(false) end
            return true
        end
        return false
    end
    if icon then
        icon:EnableHitTest()
        icon.HandleEvent = box.HandleEvent
    end

    local function Place(layout, x, y, left, top)
        box.Width:Set(layout.width)
        box.Left:Set(left)
        box.Top:Set(top)
        text.Left:Set(left + layout.textLeft)
        background.Left:Set(left + layout.plateLeft)
        background.Right:Set(left + layout.plateRight)
        if icon then
            icon.Left:Set(x - halfIcon)
            icon.Top:Set(y - halfIcon)
        end
        if line then
            if icon then
                local offset = layout.flipAccent and (anchorX - padding - accentWidth) or (padding - anchorX)
                line.Left:Set(x + offset)
                line.Top:Set(y - math.floor(accentHeight / 2))
            else
                line.Left:Set(left + (layout.vertical and 0 or padding))
                line.Top:Set(top + math.floor((height - accentHeight) / 2))
            end
        end
    end
    return {
        control = box, background = background, position = Vector(row.pos[1], row.pos[2], row.pos[3]), Place = Place,
        layouts = layouts, height = height, textWidth = textWidth, clearance = math.max(1, math.floor(gap / 2)),
        pinX = hasIcon and (halfIcon + (hasAccent and accentWidth + gap or 0)) or nil, pinY = halfIcon,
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

local function Overlap(left, top, right, bottom, otherLeft, otherTop, otherRight, otherBottom)
    local width = math.min(right, otherRight) - math.max(left, otherLeft)
    local height = math.min(bottom, otherBottom) - math.max(top, otherTop)
    return math.max(0, width) * math.max(0, height)
end

local function PlaceLabels(controls, viewLeft, viewTop, viewRight, viewBottom)
    for index, entry in ipairs(controls) do
        if entry.x then
            local best, bestScore, bestLeft, bestTop, captionLeft, captionRight
            for _, layout in ipairs(entry.layouts) do
                local left = entry.x + layout.x
                if layout.vertical then left = math.max(viewLeft, math.min(left, viewRight - layout.width)) end
                local top = entry.y + layout.y
                local bottom = top + entry.height
                local textLeft = left + layout.textLeft - entry.clearance
                local textRight = textLeft + entry.textWidth + entry.clearance * 2
                local visibleArea = Overlap(textLeft, top, textRight, bottom, viewLeft, viewTop, viewRight, viewBottom)
                local score = 2 * ((textRight - textLeft) * entry.height - visibleArea)
                for otherIndex, other in ipairs(controls) do
                    if other.x and other ~= entry then
                        -- Check every emblem, including those whose captions have not been placed yet.
                        if other.pinX then
                            score = score + Overlap(textLeft, top, textRight, bottom, other.x - other.pinX,
                                other.y - other.pinY, other.x + other.pinX, other.y + other.pinY)
                        end
                        if otherIndex < index then
                            score = score + Overlap(textLeft, top, textRight, bottom,
                                other.captionLeft, other.captionTop, other.captionRight, other.captionTop + other.height)
                        end
                    end
                end
                if not bestScore or score < bestScore then
                    best, bestScore, bestLeft, bestTop = layout, score, left, top
                    captionLeft, captionRight = textLeft, textRight
                end
                if score == 0 then break end
            end
            entry.captionLeft, entry.captionRight, entry.captionTop = captionLeft, captionRight, bestTop
            entry.Place(best, entry.x, entry.y, bestLeft, bestTop)
            if not entry.positioned then
                entry.positioned = true
                entry.control:Show()
            end
        end
    end
end

local function UpdatePositions(owner)
    local view = owner.view
    local left, top, width, height = view.Left(), view.Top(), view.Width(), view.Height()
    local right, bottom = left + width, top + height
    local dirty = owner.layoutDirty or left ~= owner.left or top ~= owner.top
        or right ~= owner.right or bottom ~= owner.bottom
    owner.left, owner.top, owner.right, owner.bottom = left, top, right, bottom
    for _, entry in ipairs(owner.controls) do
        local point = view:Project(entry.position)
        local x, y
        if point and point.x >= 0 and point.x < width and point.y >= 0 and point.y < height then
            x, y = math.floor(left + point.x), math.floor(top + point.y)
        end
        if entry.x ~= x or entry.y ~= y then
            dirty = true
            entry.x, entry.y = x, y
            if not x then
                entry.positioned = false
                entry.control:Hide()
            end
        end
    end
    if dirty then
        PlaceLabels(owner.controls, math.ceil(left), math.ceil(top), math.floor(right), math.floor(bottom))
        owner.layoutDirty = false
    end
end

local function Show(owner)
    Clear(owner)
    local view = World.viewLeft
    if not owner.enabled or not owner.ready or not view or Expired(owner) then return end
    for _, row in ipairs(owner.rows) do
        if not owner.dismissed[row.id] then table.insert(owner.controls, CreateMarker(owner, row, view)) end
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
        UpdatePositions(owner)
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
        for _, entry in ipairs(owner.controls) do
            entry.background:SetAlpha(alpha)
        end
    end)
    localization.Subscribe(owner, function() Show(owner) end)
    thread = ForkThread(function()
        WaitSeconds(5)
        while GetGameTimeSeconds() < 5 do WaitSeconds(0.1) end
        local ok, rows = pcall(Collect)
        if ok then
            table.sort(rows, function(a, b) return a.id < b.id end)
            owner.rows = rows
        else
            WARN('[ClaretUI] start positions unavailable: ' .. tostring(rows))
        end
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
