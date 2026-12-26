-- Only faf-re calls this optional stock callback. Never load the timeline or
-- seek on the user's behalf; other engines retain the actual-tick fallback.
local previous=rawget(getfenv(1),'OnSimReplaced')
if type(previous)=='function' and import('/mods/ClaretReclaim/modules/Settings.lua').Eligible() then
    local function onReplacement()
        local state=import('/mods/ClaretReclaim/modules/State.lua')
        if state.CanReceive() then state.ResetEpoch('replacement') end
    end
    function OnSimReplaced()
        -- A display failure must never suppress stock avatar/watcher cleanup.
        local ok,err=pcall(onReplacement)
        if not ok then WARN('Claret Exact Reclaim: replay reset: '..tostring(err)) end
        return previous()
    end
end
