-- Frame time, not simulation time: match the engineer indicator's 150 ms fade.
function Step(previous, target, delta)
    local step = math.max(0, delta or 0) / 0.15
    return math.min(previous + step, math.max(previous - step, target))
end

function Apply(marker, control, target, delta)
    local alpha = Step(marker.alpha or 0, target, delta)
    if marker.alpha ~= alpha then
        marker.alpha = alpha
        control:SetAlpha(alpha, false)
    end
    return alpha
end
