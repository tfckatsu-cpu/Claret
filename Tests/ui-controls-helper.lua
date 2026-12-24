-- Keep creation order for history assertions and index each mock's direct children.
-- These fixtures never reparent controls. Each test loads a fresh registry.
local controls, live = {}, {}
local dirty = false

function controls:Add(c)
    if c.parent then
        local children = c.parent.children or {}
        c.parent.children = children
        children[#children+1] = c
    end
    self[#self+1] = c
    live[#live+1] = c
end

function controls:MarkDestroyed(c)
    c.destroyed = true
    dirty = true
end

-- Compact only after changes. Leave the history and any active iterator intact.
function controls:Live()
    if dirty then
        local remaining = {}
        for _,c in ipairs(live) do
            if not c.destroyed then remaining[#remaining+1] = c end
        end
        live, dirty = remaining, false
    end
    return ipairs(live)
end

return controls
