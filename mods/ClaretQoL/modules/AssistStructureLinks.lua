local colors = import('/mods/ClaretCore/modules/Theme.lua').Colors
local Display = import('/mods/ClaretQoL/modules/AssistDisplay.lua')
local nearTint = string.sub(colors.danger, 3)
local farTint = string.sub(colors.hudShield, 3)
local near = {normal='99' .. nearTint, dim='44' .. nearTint, hover='e6' .. nearTint, pulse='ff' .. nearTint}
local far = {normal='66' .. farTint, dim='30' .. farTint, hover='b3' .. farTint, pulse='ee' .. farTint}
local abs, min, sqrt = math.abs, math.min, math.sqrt

function Footprint(unit)
    local bp = unit:GetBlueprint()
    local size, physics = bp.Footprint or {}, bp.Physics or {}
    return {
        x=math.max(0.5, (size.SizeX or physics.SkirtSizeX or bp.SizeX or 1) * 0.5),
        z=math.max(0.5, (size.SizeZ or physics.SkirtSizeZ or bp.SizeZ or 1) * 0.5),
    }
end

-- Reuse at most one record per base line in the existing per-view budget.
function Queue(state, group, footprint, target, helper, focused, highlighted)
    local dx, dz = helper[1] - target[1], helper[3] - target[3]
    if dx == 0 and dz == 0 then return end
    local index = state.count + 1
    local line = state.lines[index]
    if not line then line = {}; state.lines[index] = line end
    state.count = index
    local a = group.footprint
    if line.group ~= group.target or line.tx ~= target[1] or line.ty ~= target[2] or line.tz ~= target[3]
        or line.hx ~= helper[1] or line.hy ~= helper[2] or line.hz ~= helper[3]
        or line.ax ~= a.x or line.az ~= a.z or line.bx ~= footprint.x or line.bz ~= footprint.z then
        local length = sqrt(dx * dx + dz * dz)
        line.group = group.target
        line.tx, line.ty, line.tz = target[1], target[2], target[3]
        line.hx, line.hy, line.hz = helper[1], helper[2], helper[3]
        line.ax, line.az, line.bx, line.bz = a.x, a.z, footprint.x, footprint.z
        line.length, line.x, line.z = length, dx / length, dz / length
        line.close = length <= 20
        state.dirty = true
    end
    line.focused, line.highlighted = focused, highlighted
end

local function Offset(line, state)
    if line.close then return 0 end
    for i = 1, state.count do
        local other = state.lines[i]
        if other.close and other.group == line.group
            and line.x * other.x + line.z * other.z > 0 then
            local side = line.x * other.z - line.z * other.x
            if abs(side) * other.length < 0.65 then
                local offset = min(0.85, line.ax * 0.8, line.az * 0.8, line.bx * 0.8, line.bz * 0.8)
                return side > 0 and -offset or offset
            end
        end
    end
    return 0
end

local function Edge(halfX, halfZ, x, z, offsetX, offsetZ)
    local tx = x == 0 and math.huge or (halfX - (x > 0 and offsetX or -offsetX)) / abs(x)
    local tz = z == 0 and math.huge or (halfZ - (z > 0 and offsetZ or -offsetZ)) / abs(z)
    return min(tx, tz)
end

local function Point(line, distance, offset)
    return Vector(line.tx + line.x * distance - line.z * offset,
        line.ty + (line.hy - line.ty) * distance / line.length,
        line.tz + line.z * distance + line.x * offset)
end

local function UpdateGeometry(line, state)
    local offset = Offset(line, state)
    local ox, oz = -line.z * offset, line.x * offset
    local start = Edge(line.ax, line.az, line.x, line.z, ox, oz)
    local finish = line.length - Edge(line.bx, line.bz, -line.x, -line.z, ox, oz)
    if finish <= start then
        -- Adjacent footprints still get a short contact stroke at the seam.
        local seam = (start + finish) * 0.5
        start, finish = math.max(0, seam - 0.5), min(line.length, seam + 0.5)
    end
    line.start, line.finish, line.offset = start, finish, offset
    line.from, line.to = Point(line, start, offset), Point(line, finish, offset)
end

local function Draw(line, hasFocus, thickness, opacity, animate, phase)
    local start, finish = line.start, line.finish
    local length = finish - start
    if length <= 0 then return end
    local palette = line.close and near or far
    local dim = hasFocus and not line.focused
    local color = line.highlighted and palette.hover or dim and palette.dim or palette.normal
    UI_DrawLine(line.from, line.to, Display.Color(color, opacity), thickness)
    if not animate then return end

    -- One short pulse per link, traveling from the assisted building to its helper.
    local pulseLength = min(3, length * 0.24)
    local head = start + phase * (length + pulseLength)
    local tail = math.max(start, head - pulseLength)
    head = min(finish, head)
    if head > tail then
        UI_DrawLine(Point(line, tail, line.offset), Point(line, head, line.offset),
            Display.Color(dim and palette.normal or palette.pulse, opacity), thickness)
    end
end

function Render(state, hasFocus, thickness, opacity, economy)
    local previous = state.previous or 0
    if state.dirty or state.count ~= previous then
        for i = 1, state.count do UpdateGeometry(state.lines[i], state) end
        for i = state.count + 1, previous do state.lines[i].group = nil end
        state.previous, state.dirty = state.count, false
    end
    if state.count == 0 then return end
    local animate = not economy or hasFocus
    local phase = animate and math.mod(GetGameTimeSeconds(), 2.2) / 2.2
    -- Draw every blue line and its accents before any red ones.
    for i = 1, state.count do
        local line = state.lines[i]
        if not line.close then Draw(line, hasFocus, thickness, opacity, animate and (not economy or line.focused), phase) end
    end
    for i = 1, state.count do
        local line = state.lines[i]
        if line.close then Draw(line, hasFocus, thickness, opacity, animate and (not economy or line.focused), phase) end
    end
    state.count = 0
end
