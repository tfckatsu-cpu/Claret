local Fade = import('/mods/ClaretCore/modules/MarkerFade.lua')
local min, max = math.min, math.max
local colors = {}

-- Return whether this frame admits new projections. Between cached frames
-- existing markers can still fade, resize and follow layout changes.
function UpdateView(state, view, hideFar, economy, now, delta)
    if not hideFar and not economy then
        state.opacity, state.projections = 1, nil
        return true
    end
    local camera = state.camera
    if not camera or IsDestroyed(camera) then
        camera = view:GetCamera()
        state.camera = camera
        state.projections, state.nextProjection = nil, nil
    end
    local zoom = camera and camera:GetZoom()
    local target = 1
    if hideFar and zoom then
        local low, high = camera:GetMinZoom(), camera:GetMaxZoom()
        if high > low then
            local fraction = (zoom - low) / (high - low)
            local t = min(1, max(0, (0.65 - fraction) / 0.10))
            target = t * t * (3 - 2 * t)
        end
    end
    state.opacity = state.opacity and Fade.Step(state.opacity, target, delta) or target
    if not economy or not camera or state.opacity == 0 then
        state.projections = nil
        return true
    end
    local focus = camera:GetFocusPosition()
    if not focus then state.projections = nil; return true end
    local x, y, z = focus[1], focus[2], focus[3]
    local width, height = view.Width(), view.Height()
    if not state.projections or now >= state.nextProjection or state.zoom ~= zoom
        or state.cameraX ~= x or state.cameraY ~= y or state.cameraZ ~= z
        or state.width ~= width or state.height ~= height then
        local cache = state.projections or {}
        for unit in pairs(cache) do cache[unit] = nil end
        state.projections, state.nextProjection = cache, now + 1 / 30
        state.zoom, state.cameraX, state.cameraY, state.cameraZ = zoom, x, y, z
        state.width, state.height = width, height
        return true
    end
    return false
end

function Color(color, opacity)
    if opacity == 1 then return color end
    local step = math.floor(opacity * 32 + 0.5)
    local steps = colors[color]
    if not steps then steps = {}; colors[color] = steps end
    if not steps[step] then
        local alpha = tonumber(string.sub(color, 1, 2), 16)
        steps[step] = string.format('%02x', math.floor(alpha * step / 32 + 0.5)) .. string.sub(color, 3)
    end
    return steps[step]
end
