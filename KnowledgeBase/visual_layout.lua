-- Test-only. Sample settled, expected-visible controls in the same game frame.
-- Coordinates are resolved pixel edges; no scaling, tree walk, rendering or input.
local function finite(value)
    -- Avoid assuming that the target Lua provides math.huge.
    return type(value) == 'number' and value == value and value - value == 0
end

local function rectError(rect)
    if type(rect) ~= 'table' then return 'missing-rect' end
    if not finite(rawget(rect, 'left')) then return 'invalid-left' end
    if not finite(rawget(rect, 'top')) then return 'invalid-top' end
    if not finite(rawget(rect, 'right')) then return 'invalid-right' end
    if not finite(rawget(rect, 'bottom')) then return 'invalid-bottom' end
    if rect.right < rect.left then return 'inverted-width' end
    if rect.bottom < rect.top then return 'inverted-height' end
    if rect.right == rect.left then return 'zero-width' end
    if rect.bottom == rect.top then return 'zero-height' end
end

-- Returns a fresh plain rectangle or nil, reason. MAUI coordinates are callable.
-- Caller decides when the control exists and should be visible; geometry does not.
function ReadRect(control)
    if not control then return nil, 'missing-control' end
    local ok, rect = pcall(function()
        return { left = control.Left(), top = control.Top(),
                 right = control.Right(), bottom = control.Bottom() }
    end)
    if not ok then return nil, 'unresolved-control' end
    local reason = rectError(rect)
    if reason then return nil, reason end
    return rect
end

-- Is the entire positive-area subject inside the explicit frame/clip rectangle?
-- Returns true, or false and the first failed condition; boundary equality is valid.
function CheckInside(subject, bounds)
    local reason = rectError(subject)
    if reason then return false, 'subject:' .. reason end
    reason = rectError(bounds)
    if reason then return false, 'bounds:' .. reason end
    if subject.left < bounds.left then return false, 'outside-left' end
    if subject.top < bounds.top then return false, 'outside-top' end
    if subject.right > bounds.right then return false, 'outside-right' end
    if subject.bottom > bounds.bottom then return false, 'outside-bottom' end
    return true
end

-- Check only pairs the scenario says must be disjoint; touching edges are fine.
function CheckSeparate(first, second)
    local reason = rectError(first)
    if reason then return false, 'first:' .. reason end
    reason = rectError(second)
    if reason then return false, 'second:' .. reason end
    if first.right <= second.left or second.right <= first.left
        or first.bottom <= second.top or second.bottom <= first.top then
        return true
    end
    return false, 'overlap'
end
