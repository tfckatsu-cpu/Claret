-- Per-view marker work is separate from the complete Guard snapshot used by links and selection.
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local Layout = import('/lua/maui/layouthelpers.lua')
local Metrics = import('/mods/ClaretCore/modules/Theme.lua').Metrics
local Fade = import('/mods/ClaretCore/modules/MarkerFade.lua')
local GOLD = '/mods/ClaretQoL/textures/assist-gold.png'
local SILVER = '/mods/ClaretQoL/textures/assist-silver.png'
local SCAN_PER_ROLE = 48
local ADMIT_PER_ROLE = 12
local ECONOMY_PER_ROLE = 128
local POOL_LIMIT = 2 * ECONOMY_PER_ROLE
local floor, min, max = math.floor, math.min, math.max
local empty = {}

local function Release(state, markers, id)
    local marker = markers[id]
    markers[id] = nil
    if table.getn(state.pool) < POOL_LIMIT then
        marker.icon:Hide()
        marker.unit, marker.alpha = nil, 0
        table.insert(state.pool, marker)
    else
        marker.icon:Destroy()
    end
end

function Hide(state)
    for id in pairs(state.gold) do Release(state, state.gold, id) end
    for id in pairs(state.silver) do Release(state, state.silver, id) end
end

local function Project(state, unit, geometry)
    if unit:IsDead() or unit:GetArmy() ~= geometry.army then return end
    local cache = state.projections
    if cache and cache[unit] ~= nil then return cache[unit] end
    local position = unit:GetInterpolatedPosition()
    local point = position and state.view:Project(position)
    if point and (point.x < 0 or point.y < 0 or point.x >= geometry.width or point.y >= geometry.height) then
        point = nil
    end
    if cache then cache[unit] = point or false end
    return point
end

local function PaintOpacity(marker, target, delta, opacity)
    local roleAlpha = Fade.Step(marker.alpha, target, delta)
    local alpha = roleAlpha * opacity
    marker.alpha = roleAlpha
    if marker.appliedAlpha ~= alpha then
        marker.appliedAlpha = alpha
        marker.icon:SetAlpha(alpha, false)
    end
    return roleAlpha
end

local function Position(marker, geometry, point, paired, side)
    local size, gap = geometry.size, geometry.gap
    local customX, customY
    if side < 0 then customX, customY = geometry.goldX, geometry.goldY
    else customX, customY = geometry.silverX, geometry.silverY end
    local x, y
    if customX then
        x = max(0, min(geometry.width - size, floor(point.x + customX - size / 2)))
        y = max(0, min(geometry.height - size, floor(point.y + customY - size / 2)))
    else
        local stride = size + gap
        local both = paired and size + stride <= geometry.width
        local span = both and size + stride or size
        x = max(0, min(geometry.width - span, floor(point.x - span * 0.5)))
        y = max(0, min(geometry.height - size, floor(point.y - geometry.offset - size)))
        if both and side > 0 then x = x + stride end
    end
    marker.dx, marker.dy = x - point.x, y - point.y
    local icon = marker.icon
    if marker.size ~= size then
        icon.Width:SetValue(size)
        icon.Height:SetValue(size)
        marker.size = size
    end
    x, y = x + geometry.left, y + geometry.top
    if marker.x ~= x then icon.Left:SetValue(x); marker.x = x end
    if marker.y ~= y then icon.Top:SetValue(y); marker.y = y end
end

local function Acquire(state)
    local marker = table.remove(state.pool)
    if marker then return marker end
    local icon = Bitmap(state.layer)
    icon:Hide()
    icon:DisableHitTest()
    icon.Depth:Set(state.layer.Depth)
    return {icon=icon, alpha=0}
end

local function DrawRole(state, units, ids, markers, other, side, cursor, delta, scan, limit)
    local g, count = state.geometry, 0
    local candidates = table.getn(ids)
    local unseen = candidates
    -- Always follow admitted units, including a fading role. Return offscreen
    -- controls first so they can be reused during the very same pan.
    for id, marker in pairs(markers) do
        local unit = units[id]
        if unit then unseen = unseen - 1 end
        local point = (not limit or count < limit) and Project(state, unit or marker.unit, g)
        local alpha = point and PaintOpacity(marker, unit and 1 or 0, delta, state.opacity)
        if not point or (not unit and alpha == 0) then
            Release(state, markers, id)
        else
            count = count + 1
            if unit then
                marker.unit = unit
                Position(marker, g, point, other[id], side)
            else
                local x = g.left + max(0, min(g.width - marker.size, floor(point.x + marker.dx)))
                local y = g.top + max(0, min(g.height - marker.size, floor(point.y + marker.dy)))
                if marker.x ~= x then marker.icon.Left:SetValue(x); marker.x = x end
                if marker.y ~= y then marker.icon.Top:SetValue(y); marker.y = y end
            end
        end
    end
    if not scan or units == empty or unseen == 0 or (limit and count >= limit) then return cursor end
    local remaining = limit and min(ADMIT_PER_ROLE, limit - count) or ADMIT_PER_ROLE
    for _ = 1, min(SCAN_PER_ROLE, candidates) do
        if not ids[cursor] then cursor = 1 end
        local id = ids[cursor]
        cursor = cursor + 1
        local unit = units[id]
        local point = unit and not markers[id] and Project(state, unit, g)
        if point then
            local marker = Acquire(state)
            markers[id], marker.unit = marker, unit
            -- A new MAUI bitmap has circular default position bindings.
            -- Initialize both axes before assigning a texture or showing it.
            Position(marker, g, point, other[id], side)
            if marker.side ~= side then
                marker.icon:SetTexture(side < 0 and GOLD or SILVER, 0)
                marker.side = side
            end
            PaintOpacity(marker, 1, delta, state.opacity)
            marker.icon:Show()
            remaining = remaining - 1
            if remaining == 0 then break end
        end
    end
    return cursor
end

function Draw(owner, state, markerScale, delta, scan)
    local view, g = state.view, state.geometry
    local pixel = Layout.GetPixelScaleFactor()
    g.army = owner.army
    g.width, g.height = view.Width(), view.Height()
    g.left, g.top = view.Left(), view.Top()
    g.size = max(1, floor(Metrics.text * markerScale * pixel + 0.5))
    if g.size > g.width or g.size > g.height then Hide(state); return end
    g.gap = max(1, floor(2 * pixel + 0.5))
    g.offset = math.ceil(owner.strategicHalf * max(1, pixel) + pixel)
    if owner.markerLayout then
        local x, y = owner.markerLayout.Get('qol.assist_target')
        g.goldX, g.goldY = x and x * pixel, y and y * pixel
        x, y = owner.markerLayout.Get('qol.assist_helper')
        g.silverX, g.silverY = x and x * pixel, y and y * pixel
    end
    local gold = owner.enabled and owner.showGold and owner.gold or empty
    local silver = owner.enabled and owner.showSilver and owner.silver or empty
    local limit = owner.economy and ECONOMY_PER_ROLE
    state.goldCursor = DrawRole(state, gold, owner.goldIds, state.gold, silver, -1, state.goldCursor, delta, scan, limit)
    state.silverCursor = DrawRole(state, silver, owner.silverIds, state.silver, gold, 1, state.silverCursor, delta, scan, limit)
end
