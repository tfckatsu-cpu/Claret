local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local Group = import('/lua/maui/group.lua').Group
local Layout = import('/lua/maui/layouthelpers.lua')
local Game = import('/lua/ui/game/gamemain.lua')
local World = import('/lua/ui/game/worldview.lua')
local Commands = import('/lua/ui/game/commandmode.lua')
local Discovery = import('/mods/ClaretUI/modules/SelectionDiscovery.lua')
local Fade = import('/mods/ClaretCore/modules/MarkerFade.lua')

local TEXTURE = '/mods/ClaretUI/textures/mexes/upgrade-arrow.png'
local MARKER_ID = 'ui.mex_upgrade' -- Keep the saved anchor for the shared arrow.
local SELECTION_OBSERVER = 'ClaretUI.UpgradeIndicators'
local SAMPLE_INTERVAL, DISCOVERY_INTERVAL, SAMPLE_BUDGET = 0.2, 2, 128
local optionKeys = { 'mexNumbers', 'upgradeFactories', 'upgradeShields', 'upgradeRadar', 'upgradeSonar' }
local empty = {}
local floor = math.floor
local trackCursorUpgrade

function Install()
    ReUI.Core.Hook('/lua/ui/game/hotkeys/upgrade-structure.lua', 'UpgradeStructure', function(original)
        return function(pause)
            local track = trackCursorUpgrade
            if not track then return original(pause) end
            -- The stock hotkey issues directly to the hovered unit, without
            -- publishing it in the selection. Sampling still verifies GetFocus.
            local info = GetRolloverInfo()
            local unit = info and info.userUnit
            local result = original(pause)
            if unit and trackCursorUpgrade == track then
                local ok, err = pcall(track, unit)
                if not ok then WARN('[ClaretUI] Upgrade target tracking failed: ' .. tostring(err)) end
            end
            return result
        end
    end)
end

local function Owned(unit, army)
    return unit and not unit:IsDead() and unit:GetArmy() == army
end

local function IsFactory(unit)
    return unit:IsInCategory('FACTORY') or unit:IsInCategory('EXTERNALFACTORY')
end

local function Enabled(categories, groups)
    for _, key in ipairs(optionKeys) do
        if groups[key] and categories[key] then return true end
    end
    return false
end

local function UpgradeTarget(entry, army)
    local target = entry.unit:GetFocus()
    if not Owned(target, army) or target == entry.unit or target:GetFractionComplete() >= 1 then return end
    local source, dest = entry.bp, target:GetBlueprint()
    local id = dest.BlueprintId
    if not id or not source.BlueprintId or source.BlueprintId == id then return end
    local from, to = source.General or empty, dest.General or empty
    if from.UpgradesTo == id or to.UpgradesFrom == source.BlueprintId then return target end
    -- Alternate HQ/support branches can share a base without being each
    -- other's default upgrade. Ordinary factory products do not share it.
    local base = to.UpgradesFromBase
    if base and base ~= '' and base ~= 'none' and entry.categories.upgradeFactories and IsFactory(target)
        and (base == source.BlueprintId or base == from.UpgradesFromBase) then
        return target
    end
end

local function Track(owner, unit)
    if not Owned(unit, owner.army) then return end
    local id = tonumber(unit:GetEntityId())
    if not id or owner.known[id] or not unit:IsInCategory('STRUCTURE') then return end
    -- Match the native category queries used by the mex panel; UI
    -- blueprint handles need not supply the simulation's category hash.
    local categories = {
        mexNumbers = unit:IsInCategory('MASSEXTRACTION'),
        upgradeFactories = IsFactory(unit),
        upgradeShields = unit:IsInCategory('SHIELD'),
        upgradeRadar = unit:IsInCategory('RADAR'),
        upgradeSonar = unit:IsInCategory('SONAR'),
    }
    if not Enabled(categories, owner.groups) then return end
    local bp = unit:GetBlueprint()
    local entry = { id = id, unit = unit, bp = bp, categories = categories }
    owner.known[id] = entry
    owner.rosterCount = owner.rosterCount + 1
    owner.roster[owner.rosterCount] = id
end

local function Discover(owner)
    -- Not all stock buildings publish UnitData. Use the existing guarded
    -- discovery path, and never acquire selection while a command is active.
    local units = Discovery.Run(function()
        UISelectionByCategory('STRUCTURE', false, false, false, false)
        return GetSelectedUnits() or empty
    end, GetSelectedUnits, Game.SetIgnoreSelection, SelectUnits, function(message)
        WARN('[ClaretUI] Upgrade indicators ' .. message)
    end, Commands)
    for _, unit in ipairs(units or empty) do Track(owner, unit) end
end

local function ClearMarkers(owner)
    for _, marker in pairs(owner.markers) do
        if not IsDestroyed(marker.icon) then marker.icon:Destroy() end
    end
    owner.markers, owner.view = {}, nil
end

local function Reset(owner, army)
    owner.army, owner.cursor, owner.nextSample, owner.nextDiscovery = army, 1, 0, 0
    owner.roster, owner.known, owner.active = {}, {}, {}
    owner.rosterCount = 0
end

local function TrackSelection(owner, units)
    if owner.army <= 0 or owner.army ~= GetFocusArmy() then return end
    for _, unit in ipairs(units or empty) do Track(owner, unit) end
end

local function UpdateDriver(owner)
    local drawing = next(owner.active) ~= nil or next(owner.markers) ~= nil
    if owner.drawing ~= drawing then
        owner.drawing = drawing
        owner.driver:SetNeedsFrameUpdate(drawing)
    end
end

local function Sample(owner, now)
    local army = GetFocusArmy()
    if army ~= owner.army then
        ClearMarkers(owner)
        Reset(owner, army)
        owner.refreshSelection = true
    end
    if army <= 0 then UpdateDriver(owner); return end
    owner.nextSample = now + SAMPLE_INTERVAL
    if owner.refreshSelection then
        owner.refreshSelection = false
        TrackSelection(owner, GetSelectedUnits())
    end
    if now >= owner.nextDiscovery and GetGameTimeSeconds() >= 15 and not Game.gameUIHidden
        and not Commands.GetCommandMode()[1] and not GetInputCapture() then
        owner.nextDiscovery = now + DISCOVERY_INTERVAL
        Discover(owner)
    end
    local roster, cursor = owner.roster, owner.cursor
    -- Keep the count in sync with swap-removal rather than mixing the
    -- LuaPlus table library's recorded length with direct nil assignments.
    for _ = 1, math.min(SAMPLE_BUDGET, owner.rosterCount) do
        local count = owner.rosterCount
        if count == 0 then break end
        if cursor > count then cursor = 1 end
        local id = roster[cursor]
        local entry = owner.known[id]
        if not entry or not Owned(entry.unit, army) or not Enabled(entry.categories, owner.groups) then
            owner.known[id] = nil
            owner.active[id] = nil
            roster[cursor] = roster[count]
            roster[count] = nil
            owner.rosterCount = count - 1
        else
            local target = UpgradeTarget(entry, army)
            owner.active[id] = target and entry or nil
            if target then Track(owner, target) end
            cursor = cursor + 1
        end
    end
    owner.cursor = cursor
    UpdateDriver(owner)
end

local function RemoveMarker(owner, id)
    local marker = owner.markers[id]
    if marker then
        marker.icon:Destroy()
        owner.markers[id] = nil
    end
end

local function Paint(owner, entry, alpha, delta)
    local id, view, g = entry.id, owner.view, owner.geometry
    local point = Owned(entry.unit, owner.army) and view:GetScreenPos(entry.unit)
    if not point or point.x < 0 or point.y < 0 or point.x >= g.width or point.y >= g.height then
        RemoveMarker(owner, id)
        return
    end
    local x = floor(g.left + point.x + g.dx - g.w / 2)
    local y = floor(g.top + point.y + g.dy - g.h / 2)
    local marker = owner.markers[id]
    local new = not marker
    if new then
        local icon = Bitmap(view)
        icon:Hide()
        icon:DisableHitTest()
        icon.Depth:Set(function() return view.Depth() + 4 end)
        marker = { icon = icon, entry = entry }
        owner.markers[id] = marker
    end
    local icon = marker.icon
    if marker.w ~= g.w then marker.w = g.w; icon.Width:SetValue(g.w) end
    if marker.h ~= g.h then marker.h = g.h; icon.Height:SetValue(g.h) end
    if marker.x ~= x then marker.x = x; icon.Left:SetValue(x) end
    if marker.y ~= y then marker.y = y; icon.Top:SetValue(y) end
    if new then icon:SetTexture(TEXTURE, 0) end
    local opacity = Fade.Apply(marker, icon, alpha, delta)
    if opacity == 0 and alpha == 0 then RemoveMarker(owner, id)
    elseif icon:IsHidden() then icon:Show() end
end

local function Draw(owner, delta)
    local view = World.viewLeft
    if view and IsDestroyed(view) then view = nil end
    if owner.view and view ~= owner.view then ClearMarkers(owner) end
    if not view or view:IsHidden() or Game.gameUIHidden or GetFocusArmy() ~= owner.army then
        if next(owner.markers) then ClearMarkers(owner) end
        UpdateDriver(owner)
        return
    end
    owner.view = view
    local pixel, g = Layout.GetPixelScaleFactor(), owner.geometry
    local x, y
    if owner.markerLayout then x, y = owner.markerLayout.Get(MARKER_ID) end
    g.left, g.top, g.width, g.height = view.Left(), view.Top(), view.Width(), view.Height()
    local size = pixel * owner.markerScale
    g.w, g.h = math.max(1, floor(14 * size)), math.max(1, floor(15 * size))
    g.dx, g.dy = (x or 9) * pixel, (y or -5) * pixel
    for id, marker in pairs(owner.markers) do
        if not owner.active[id] then Paint(owner, marker.entry, 0, delta) end
    end
    for _, entry in pairs(owner.active) do Paint(owner, entry, 1, delta) end
    UpdateDriver(owner)
end

function Start(self, scope, isReplay, options, markerLayout)
    if isReplay then return end
    local root = GetFrame(0)
    if not root then return end
    local driver = scope:Own(Group(root))
    driver:DisableHitTest()
    driver:SetNeedsFrameUpdate(false)
    local owner = { driver = driver, markerLayout = markerLayout, drawing = false,
        groups = {}, markers = {}, geometry = {} }
    Reset(owner, 0)
    local function Beat()
        if owner.sampleFailed then return end
        local now = GetSystemTimeSeconds()
        if now < owner.nextSample and GetFocusArmy() == owner.army then return end
        local ok, err = pcall(Sample, owner, now)
        if not ok then
            -- FAF dispatches every beat reader in one loop. Keep the error
            -- local so other HUD elements still receive updates.
            owner.sampleFailed = true
            ClearMarkers(owner)
            Reset(owner, owner.army)
            UpdateDriver(owner)
            WARN('[ClaretUI] Upgrade indicators sampling failed: ' .. tostring(err))
        end
    end
    local function OnSelection(info)
        -- The category scan can miss a newly upgrading structure. Keep the
        -- handle from the real selection even if it is gone by the next beat.
        TrackSelection(owner, info.newSelection)
    end
    local function OnCursorUpgrade(unit)
        if owner.army > 0 and owner.army == GetFocusArmy() then Track(owner, unit) end
    end
    local function Unsubscribe()
        if trackCursorUpgrade == OnCursorUpgrade then trackCursorUpgrade = nil end
        Game.ObserveSelection:AddObserver(nil, SELECTION_OBSERVER)
        Game.RemoveBeatFunction(Beat)
    end
    local function Apply()
        local enabled = false
        for _, key in ipairs(optionKeys) do
            local value = options[key]:Get() == true
            owner.groups[key] = value
            enabled = enabled or value
        end
        local previous = owner.enabled
        owner.enabled = enabled
        if enabled then
            if not previous then
                Game.AddBeatFunction(Beat, true)
                Game.ObserveSelection:AddObserver(OnSelection, SELECTION_OBSERVER)
                trackCursorUpgrade = OnCursorUpgrade
            end
            owner.refreshSelection = true
            for id, entry in pairs(owner.active) do
                if not Enabled(entry.categories, owner.groups) then owner.active[id] = nil end
            end
            owner.nextSample, owner.nextDiscovery = 0, 0
            owner.sampleFailed = false
            Beat()
        elseif previous then
            Unsubscribe()
            Reset(owner, owner.army)
            UpdateDriver(owner)
        end
    end
    scope:Defer(function()
        if owner.enabled then Unsubscribe() end
        ClearMarkers(owner)
        if not IsDestroyed(driver) then driver:SetNeedsFrameUpdate(false) end
    end)
    driver.OnFrame = function(_, delta) Draw(owner, delta) end
    local function Resize()
        local value = options.upgradeMarkerScale:Get()
        owner.markerScale = type(value) == 'number' and value >= 50 and value <= 200 and value / 100 or 1
    end
    scope:Bind(options.upgradeMarkerScale.OnChanged, Resize)
    Resize()
    for _, key in ipairs(optionKeys) do scope:Bind(options[key].OnChanged, Apply) end
    Apply()
end
