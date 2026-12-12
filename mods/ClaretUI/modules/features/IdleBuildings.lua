local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local Group = import('/lua/maui/group.lua').Group
local Layout = import('/lua/maui/layouthelpers.lua')
local Game = import('/lua/ui/game/gamemain.lua')
local World = import('/lua/ui/game/worldview.lua')
local Prefs = import('/lua/user/prefs.lua')
local Metrics = import('/mods/ClaretCore/modules/Theme.lua').Metrics
local Fade = import('/mods/ClaretCore/modules/MarkerFade.lua')

-- Match restarts do not necessarily clear the engine's texture cache.
local TEXTURE = '/mods/ClaretUI/textures/idle-zz-black-outline.png'
local SAMPLE_INTERVAL = 0.2
local REST_POOL_LIMIT = 24
local STRATEGIC_HALF_EXTENT = 10 -- Selected stock badges are up to 20 px tall at 100%.
local FACTORY_SYNC_KEY = 'ClaretUI.IdleFactoryRoster'
local floor = math.floor
local empty = {}

local function ReadScale(value)
    if type(value) ~= 'number' or value ~= value or value < 50 or value > 200 then return 1 end
    return value * 0.01
end

local function CompleteOwned(unit, army)
    return not unit:IsDead() and unit:GetArmy() == army and unit:GetFractionComplete() >= 1
end

local function HasEmptyQueue(unit)
    local queue = unit:GetCommandQueue()
    return not queue or table.getn(queue) == 0
end

local function IsFactory(unit)
    return unit:IsInCategory('FACTORY') and unit:IsInCategory('STRUCTURE')
end

local function TrackFactories(owner, data, army)
    for id, record in pairs(data) do
        local entityId = tonumber(id)
        if entityId and type(record) == 'table' and record.army == army and not owner.factoryRoster[entityId] then
            local unit = GetUnitById(entityId)
            if unit and not unit:IsDead() and unit:GetArmy() == army and IsFactory(unit) then
                owner.factoryRoster[unit:GetEntityId()] = unit
            end
        end
    end
end

local function SyncFactories(owner, sync)
    if not owner.showFactories or owner.army <= 0 then return end
    if sync.UnitData then TrackFactories(owner, sync.UnitData, owner.army) end
    if sync.ReleaseIds then
        for id in pairs(sync.ReleaseIds) do
            local entityId = tonumber(id)
            if entityId then owner.factoryRoster[entityId] = nil end
        end
    end
    if sync.ArmyTransfer then
        owner.seedFactories = true
        owner.nextSample = 0
    end
end

local function ClearView(owner)
    if owner.layer and not IsDestroyed(owner.layer) then owner.layer:Destroy() end
    owner.view, owner.layer = nil, nil
    owner.markers, owner.pool = {}, {}
end

local function Release(owner, id)
    local icon = owner.markers[id].icon
    owner.markers[id] = nil
    icon:Hide()
    if table.getn(owner.pool) < REST_POOL_LIMIT then
        table.insert(owner.pool, icon)
    else
        icon:Destroy()
    end
end

local function AddIdleFactory(owner, unit, idle)
    local single = owner.single
    single[1] = unit
    if not GetIsPaused(single) then idle[unit:GetEntityId()] = unit end
    single[1] = nil
end

local function Sample(owner)
    if not owner.enabled then return end
    local army = GetFocusArmy()
    local now = GetSystemTimeSeconds()
    if army == owner.army and now < owner.nextSample then return end
    if army ~= owner.army then
        ClearView(owner)
        owner.factoryRoster = {}
        owner.seedFactories = true
    end
    owner.army, owner.nextSample = army, now + SAMPLE_INTERVAL
    local old = owner.idle
    local idle = owner.spare
    for id in pairs(idle) do idle[id] = nil end

    if army > 0 then
        if owner.showAcu then
            for _, unit in pairs(GetArmyAvatars() or empty) do
                if unit:IsInCategory('COMMAND') and CompleteOwned(unit, army)
                    and unit:IsIdle() and HasEmptyQueue(unit) then
                    local focus = unit:GetFocus()
                    if not focus or focus == unit then idle[unit:GetEntityId()] = unit end
                end
            end
        end
        if owner.showFactories then
            if owner.seedFactories then
                owner.seedFactories = false
                TrackFactories(owner, UnitData or empty, army)
            end
            for _, unit in pairs(GetIdleFactories() or empty) do
                if IsFactory(unit) and CompleteOwned(unit, army) then
                    -- FAF already considers these idle. They can still have a focus.
                    AddIdleFactory(owner, unit, idle)
                end
            end
            for id, unit in pairs(owner.factoryRoster) do
                if unit:IsDead() or unit:GetArmy() ~= army then
                    owner.factoryRoster[id] = nil
                elseif not idle[id] and unit:GetFractionComplete() >= 1
                    and unit:IsIdle() and HasEmptyQueue(unit) then
                    local focus = unit:GetFocus()
                    if not focus or focus == unit or focus:IsDead() or focus:GetFractionComplete() >= 1 then
                        AddIdleFactory(owner, unit, idle)
                    end
                end
            end
        end
        local options = Prefs.GetFromCurrentProfile('options') or empty
        local scale = options.strat_icon_scale
        owner.strategicScale = (scale == 1.5 or scale == 2) and scale or 1
    end
    owner.idle, owner.spare = idle, old
    owner.driver:SetNeedsFrameUpdate(next(idle) ~= nil or next(owner.markers) ~= nil)
end

local function Paint(owner, id, unit, marker, target, delta)
    local g = owner.geometry
    local point = not unit:IsDead() and unit:GetArmy() == owner.army and owner.view:GetScreenPos(unit)
    local x = point and floor(point.x + g.offsetX)
    local y = point and floor(point.y - g.offsetY - g.height)
    -- Skip rather than clamp at the edge; clamping can cover the stock badge.
    if not x or point.x < 0 or point.x >= g.viewWidth or point.y < 0 or point.y >= g.viewHeight
        or x < 0 or y < 0 or x + g.width > g.viewWidth or y + g.height > g.viewHeight then
        if marker then Release(owner, id) end
        return
    end
    local acquired = not marker
    if acquired then
        local icon = table.remove(owner.pool)
        if not icon then
            icon = Bitmap(owner.layer)
            icon:Hide()
            icon:DisableHitTest()
            icon.Depth:Set(owner.layer.Depth)
        end
        marker = { icon = icon }
        owner.markers[id] = marker
    end
    local icon = marker.icon
    marker.unit = unit
    if marker.height ~= g.height then
        marker.height = g.height
        icon.Width:SetValue(g.width)
        icon.Height:SetValue(g.height)
    end
    x, y = g.left + x, g.top + y
    if marker.x ~= x then icon.Left:SetValue(x); marker.x = x end
    if marker.y ~= y then icon.Top:SetValue(y); marker.y = y end
    if acquired then
        icon:SetTexture(TEXTURE, 0)
        if not owner.reportedTexture then
            owner.reportedTexture = true
            LOG('[ClaretUI][idle] texture=' .. TEXTURE .. ' bitmap='
                .. tostring(icon.BitmapWidth()) .. 'x' .. tostring(icon.BitmapHeight()))
        end
    end
    if Fade.Apply(marker, icon, target, delta) == 0 and target == 0 then
        Release(owner, id)
    elseif icon:IsHidden() then icon:Show() end
end

local function Draw(owner, delta)
    local view = World.viewLeft
    if view and IsDestroyed(view) then view = nil end
    if owner.layer and (owner.view ~= view or IsDestroyed(owner.layer)) then ClearView(owner) end
    if not view or view:IsHidden() or Game.gameUIHidden or GetFocusArmy() ~= owner.army then
        if owner.layer and not owner.layer:IsHidden() then owner.layer:Hide() end
        if not next(owner.idle) then
            ClearView(owner)
            owner.driver:SetNeedsFrameUpdate(false)
        end
        return
    end
    if not next(owner.idle) and not next(owner.markers) then
        owner.driver:SetNeedsFrameUpdate(false)
        return
    end
    if not owner.layer then
        owner.view = view
        owner.layer = Group(view)
        Layout.FillParent(owner.layer, view)
        owner.layer:DisableHitTest()
        owner.layer.Depth:Set(function() return view.Depth() + 2 end)
    end

    local pixel = Layout.GetPixelScaleFactor()
    local height = math.max(1, floor(Metrics.text * owner.markerScale * pixel + 0.5))
    local width = math.max(1, floor(height * 90 / 79 + 0.5))
    local half = STRATEGIC_HALF_EXTENT * owner.strategicScale * math.max(1, pixel)
    local offsetX = math.ceil(half * 0.25)
    local offsetY = math.ceil(half + pixel)
    if owner.markerLayout then
        local x, y = owner.markerLayout.Get('ui.idle')
        if x then
            offsetX = x * pixel - width / 2
            offsetY = -y * pixel - height / 2
        end
    end
    local g = owner.geometry
    g.left, g.top, g.viewWidth, g.viewHeight = view.Left(), view.Top(), view.Width(), view.Height()
    g.width, g.height, g.offsetX, g.offsetY = width, height, offsetX, offsetY
    for id, marker in pairs(owner.markers) do
        if not owner.idle[id] then Paint(owner, id, marker.unit, marker, 0, delta) end
    end
    for id, unit in pairs(owner.idle) do Paint(owner, id, unit, owner.markers[id], 1, delta) end
    if owner.layer:IsHidden() then owner.layer:Show() end
    if not next(owner.idle) and not next(owner.markers) then
        ClearView(owner)
        owner.driver:SetNeedsFrameUpdate(false)
    end
end

local function SetGroups(owner, acu, factories)
    if owner.showFactories ~= factories then
        owner.showFactories = factories
        if factories then
            owner.seedFactories = true
            AddOnSyncCallback(owner.sync, FACTORY_SYNC_KEY)
        else
            RemoveOnSyncCallback(FACTORY_SYNC_KEY)
            owner.factoryRoster = {}
        end
    end
    owner.showAcu = acu
    local enabled = acu or factories
    local wasEnabled = owner.enabled
    owner.enabled = enabled
    if enabled then
        if not wasEnabled then Game.AddBeatFunction(owner.beat, true) end
        owner.nextSample = 0
        Sample(owner)
    elseif wasEnabled then
        Game.RemoveBeatFunction(owner.beat)
        owner.idle, owner.spare = {}, {}
        if not IsDestroyed(owner.driver) then owner.driver:SetNeedsFrameUpdate(next(owner.markers) ~= nil) end
    end
end

function Start(self, scope, isReplay, options, markerLayout)
    if isReplay then return end
    local root = GetFrame(0)
    if not root then return end
    local driver = scope:Own(Group(root))
    driver:DisableHitTest()
    driver:SetNeedsFrameUpdate(false)
    local scale = options.idleMarkerScale
    local owner = {
        driver = driver, enabled = false, army = 0, idle = {}, spare = {},
        single = {}, pool = {}, markers = {}, factoryRoster = {}, showFactories = false,
        markerScale = ReadScale(scale:Get()), markerLayout = markerLayout, geometry = {},
    }
    owner.beat = scope:Guard(function() Sample(owner) end)
    owner.sync = scope:Guard(function(sync) SyncFactories(owner, sync) end)
    driver.OnFrame = function(_, delta)
        Draw(owner, delta)
    end
    scope:Defer(function()
        SetGroups(owner, false, false)
        ClearView(owner)
        if not IsDestroyed(driver) then driver:SetNeedsFrameUpdate(false) end
    end)
    -- Keep the first build's preference path for the ACU switch.
    local acu, factories = options.idleBuildings, options.idleFactories
    local function Apply()
        SetGroups(owner, acu:Get() == true, factories:Get() == true)
    end
    scope:Bind(acu.OnChanged, Apply)
    scope:Bind(factories.OnChanged, Apply)
    scope:Bind(scale.OnChanged, function(_, value) owner.markerScale = ReadScale(value) end)
    Apply()
end
