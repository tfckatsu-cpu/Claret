local Data = import('/mods/ClaretUI/modules/features/AllRingsData.lua')
local viewModule = '/lua/ui/game/worldview.lua'
local getCommandMode = import('/lua/ui/game/commandmode.lua').GetCommandMode
local shapeId = 'ClaretUI.AllRings'
local builders = categories.REPAIR + categories.RECLAIM + categories.xrl0403
local reclaimers = categories.ENGINEER + categories.FACTORY
local transportCargo = categories.ENGINEER + categories.COMMAND + categories.SUBCOMMANDER
local empty = {}
local filters = {
    AllMilitary = 'ringsDirectFire', IndirectFire = 'ringsIndirectFire',
    AntiAir = 'ringsAntiAir', AntiNavy = 'ringsAntiNavy', Defense = 'ringsCountermeasure',
    Radar = 'ringsRadar', Sonar = 'ringsSonar', Omni = 'ringsOmni', CounterIntel = 'ringsCounterIntel',
    RegenAura = 'ringsRegenAura',
}
local movement = { Move = true, AggressiveMove = true, Patrol = true, Teleport = true }
local buildOrders = { RULEUCC_Repair = true, RULEUCC_Reclaim = true, RULEUCC_Guard = true }
local session
local syncedEnhancements = empty

local function QueuePosition(unit, queuedOnly)
    if IsKeyDown('SHIFT') then
        local queue = unit:GetCommandQueue() or empty
        for index = table.getn(queue), 1, -1 do
            local order = queue[index]
            local pos = order.position
            if movement[order.type] and pos then
                return Vector(math.floor(pos[1]) + 0.5, pos[2], math.floor(pos[3]) + 0.5)
            end
        end
    end
    -- During placement, only preview a future position. FAF owns the current range.
    if not queuedOnly then return unit:GetInterpolatedPosition() end
end

local function TargetSize(mode, name)
    local target
    if mode == 'build' then
        target = __blueprints[name]
    elseif name == 'RULEUCC_Repair' or name == 'RULEUCC_Reclaim' then
        local info = GetRolloverInfo()
        if info and (name == 'RULEUCC_Reclaim'
            or (info.armyIndex and IsAlly(info.armyIndex + 1, GetFocusArmy()))) then
            target = __blueprints[info.blueprintId]
        end
    end
    if target then
        if name == 'RULEUCC_Reclaim' and target.Footprint then
            return math.max(target.Footprint.SizeX or 1, target.Footprint.SizeZ or 1)
        elseif target.Physics then
            return math.max(target.Physics.SkirtSizeX or 1, target.Physics.SkirtSizeZ or 1)
        end
    end
    return 1
end

local function BuildRing(selection, position, mode, name, actual)
    local largest, center = 0, nil
    local targetSize = actual and TargetSize(mode, name)
    for _, unit in ipairs(selection) do
        if EntityCategoryContains(builders, unit) then
            local bp = unit:GetBlueprint()
            if bp then
                local economy, footprint = bp.Economy or empty, bp.Footprint or empty
                local padding = actual and (math.max(footprint.SizeX or 1, footprint.SizeZ or 1) + targetSize) or 2
                local radius = (economy.MaxBuildDistance or 5) + padding
                if radius > largest then
                    -- A queued placement needs this builder's destination,
                    -- not another unit's position with the largest radius.
                    local origin = position or QueuePosition(unit, mode == 'build')
                    if origin then largest, center = radius, origin end
                end
            end
        end
    end
    if center then return center, largest end
end

local function HoverRings(cache)
    local rollover = GetRolloverInfo()
    if not rollover or not rollover.blueprintId or rollover.blueprintId == 'unknown' then return empty end
    local unit = rollover.userUnit
    local blueprint = unit and unit:GetBlueprint() or __blueprints[rollover.blueprintId]
    return cache:Get(blueprint, unit)
end

local function UpdateSelection(state, selection, cache)
    local descriptors = state.selectionDescriptors
    local count = table.getn(selection)
    local changed = count ~= table.getn(descriptors)
    for index, unit in ipairs(selection) do
        local rings = cache:Get(unit:GetBlueprint(), unit)
        if descriptors[index] ~= rings then
            descriptors[index] = rings
            changed = true
        end
    end
    if not changed then return end
    for index = table.getn(descriptors), count + 1, -1 do descriptors[index] = nil end

    local combined, seen = {}, {}
    for _, rings in ipairs(descriptors) do
        if not seen[rings] then
            seen[rings] = true
            for _, ring in ipairs(rings) do
                local radii = seen[ring.kind]
                if not radii then
                    radii = {}
                    seen[ring.kind] = radii
                end
                if not radii[ring.radius] then
                    radii[ring.radius] = true
                    table.insert(combined, ring)
                end
            end
        end
    end
    state.selectionRings = combined
end

local function PreviewKey(key)
    return key == 'CONTROL' and 'CONTROL' or 'SHIFT'
end

local function Update(state, settings, cache)
    local command = getCommandMode()
    local mode, name = command[1], command[2] and command[2].name
    local atCursor = not mode or (mode == 'order' and name == 'RULEUCC_Move')
    local attackKey = PreviewKey(settings.ringSelectionKey)
    local hover = not mode and IsKeyDown(attackKey)
    local selected = atCursor and IsKeyDown(attackKey)
    local reclaim = atCursor and IsKeyDown(18)
    local build = atCursor and IsKeyDown(PreviewKey(settings.ringBuildKey))
    local anchored = (mode == 'build' and IsKeyDown('SHIFT')) or (mode == 'order' and buildOrders[name])
    local selection = (selected or reclaim or build or anchored or settings.ringsTransportTest) and GetSelectedUnits() or empty
    local cursor = (hover or selected or reclaim or build) and GetMouseWorldPos()

    state.transport = nil
    if settings.ringsTransportTest then
        for _, unit in ipairs(selection) do
            if EntityCategoryContains(transportCargo, unit) then
                local info = GetRolloverInfo()
                local target = info and info.userUnit
                if target and EntityCategoryContains(categories.TRANSPORTATION, target) then
                    state.transport = target
                end
                break
            end
        end
    end

    state.cursor = cursor
    state.hover = hover and cursor and HoverRings(cache) or empty
    state.showSelection = selected and cursor
    if state.showSelection then UpdateSelection(state, selection, cache) end

    state.buildPosition, state.buildRadius = nil, nil
    state.buildStyle = Data.Style('Miscellaneous')
    if reclaim and cursor then
        for _, unit in ipairs(selection) do
            if EntityCategoryContains(reclaimers, unit) then
                state.buildPosition, state.buildRadius = cursor, 28
                state.buildStyle = Data.Style('AllMilitary')
                break
            end
        end
    elseif (build and cursor) or anchored then
        state.buildPosition, state.buildRadius = BuildRing(
            selection, atCursor and cursor, mode, name, settings.ringsActualBuild)
    end
end

local function Draw(rings, position, settings)
    for _, ring in ipairs(rings) do
        if settings[filters[ring.kind]] then
            UI_DrawCircle(position, ring.radius, ring.color, ring.thickness)
        end
    end
end

local function DrawPermanentAuras(auras)
    local style = Data.Style('RegenAura')
    local army = GetFocusArmy()
    for id, aura in pairs(auras) do
        local unit = aura.unit
        if not unit or IsDestroyed(unit) then
            unit = GetUnitById(id)
            aura.unit = unit
            aura.radius = unit and not IsDestroyed(unit) and Data.RegenAuraRadius(unit:GetBlueprint(), aura.enhancement)
        end
        if aura.radius and unit and not IsDestroyed(unit) and not unit:IsDead()
            and (army == -1 or (army > 0 and IsAlly(army, unit:GetArmy()))) then
            UI_DrawCircle(unit:GetInterpolatedPosition(), aura.radius, style.color, style.thickness)
        end
    end
end

function Install()
    ReUI.Core.Hook('/lua/enhancementcommon.lua', 'SetEnhancementTable', function(original)
        return function(enhancements)
            original(enhancements)
            syncedEnhancements = enhancements or empty
            if session then session:RefreshAuras() end
        end
    end)
    ReUI.Core.Hook(viewModule, 'RegisterWorldView', function(original)
        return function(view)
            original(view)
            if session then session:Attach(view) end
        end
    end)
    ReUI.Core.Hook(viewModule, 'UnregisterWorldView', function(original)
        return function(view)
            if session then session:Detach(view, true) end
            original(view)
        end
    end)
end

function Start(self, scope, isReplay, options)
    local owner = { views = {}, enabled = false }
    local cache = Data.CreateCache()
    local settings = {}
    local function Observe(key)
        local option = options[key]
        settings[key] = option:Get()
        scope:Bind(option.OnChanged, function() settings[key] = option:Get() end)
    end
    for _, key in pairs(filters) do Observe(key) end
    for _, key in ipairs({ 'ringSelectionKey', 'ringBuildKey', 'ringsActualBuild', 'ringsMinimap', 'ringsTransportTest' }) do
        Observe(key)
    end
    local alwaysAura = options.ringsRegenAuraAlways
    function owner:RefreshAuras()
        local previous = self.auras or empty
        self.auras = nil
        if not self.enabled or not alwaysAura:Get() then return end
        local auras = {}
        for id, slots in pairs(syncedEnhancements) do
            local enhancement = Data.RegenAuraEnhancement(slots)
            if enhancement then
                local entityId = tonumber(id)
                if entityId then
                    local aura = previous[entityId]
                    auras[entityId] = aura and aura.enhancement == enhancement and aura or { enhancement = enhancement }
                end
            end
        end
        if next(auras) then self.auras = auras end
    end
    scope:Bind(alwaysAura.OnChanged, function() owner:RefreshAuras() end)

    function owner:Attach(view)
        if not self.enabled or self.views[view] then return end
        local minimap = view._cameraName == 'MiniMap'
        local state = { selectionDescriptors = {}, selectionRings = {}, hover = empty }
        local originalCursor = view.OnUpdateCursor
        local onCursor = function(control)
            originalCursor(control)
            if self.enabled and control.CursorOverWorld and (not minimap or settings.ringsMinimap) then
                self.active = control
                Update(state, settings, cache)
            else
                state.buildPosition = nil
                if self.active == control then self.active = nil end
            end
        end
        local shape = { OnRender = true }
        function shape:Render()
            if not owner.enabled or view:IsHidden() or (minimap and not settings.ringsMinimap) then return end
            if owner.auras then DrawPermanentAuras(owner.auras) end
            local active = owner.active
            if not active or not active.CursorOverWorld or active:IsHidden() or (not minimap and active ~= view) then return end
            local frame = owner.views[active].state
            if frame.cursor then
                Draw(frame.hover, frame.cursor, settings)
                if frame.showSelection then Draw(frame.selectionRings, frame.cursor, settings) end
            end
            if frame.buildPosition then
                local style = frame.buildStyle
                UI_DrawCircle(frame.buildPosition, frame.buildRadius, style.color, style.thickness)
            end
            local target = frame.transport
            if settings.ringsTransportTest and target and not IsDestroyed(target) then
                local position = target:GetInterpolatedPosition()
                if position then
                    local style = Data.Style('Miscellaneous')
                    UI_DrawCircle(position, 11, 'ffaa55ff', style.thickness)
                end
            end
        end
        -- FAF's WorldView owns the registered shape in its trash bag.
        function shape:Destroy()
            self.OnRender = false
            self.Render = nil
        end
        self.views[view] = { state = state, original = originalCursor, cursor = onCursor, shape = shape }
        view.OnUpdateCursor = onCursor
        view:AddShape(shape, shapeId)
    end

    function owner:Detach(view, destroying)
        local entry = self.views[view]
        if not entry then return end
        self.views[view] = nil
        if self.active == view then self.active = nil end
        if not destroying and not IsDestroyed(view) then
            if view.OnUpdateCursor == entry.cursor then view.OnUpdateCursor = entry.original end
            view:RemoveShape(shapeId)
            entry.shape:Destroy()
        end
    end

    session = owner
    scope:Defer(function()
        session = nil
        owner.enabled = false
        for view in pairs(owner.views) do owner:Detach(view, false) end
    end)
end

function SetVisible(self, visible)
    if not session then return end
    session.enabled = visible
    session:RefreshAuras()
    if visible then
        for _, view in pairs(import(viewModule).GetWorldViews()) do session:Attach(view) end
    else
        session.active = nil
        for _, entry in pairs(session.views) do entry.state.buildPosition = nil end
    end
end
