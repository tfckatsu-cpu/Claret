-- Install early: UserSync caches UpdateReclaim/SetPlayableArea at import.
-- Do not install even a forwarding wrapper alongside ReUI.Reclaim.
if import('/mods/ClaretReclaim/modules/Settings.lua').Eligible() then
    local state=import('/mods/ClaretReclaim/modules/State.lua')
    local update,area=UpdateReclaim,SetPlayableArea
    local toggle,show,graph=ToggleReclaim,ShowReclaim,OnCommandGraphShow
    local function observe(reader,packet)
        if not state.CanReceive() then return end
        local ok,err=pcall(reader,packet)
        if not ok then
            pcall(state.FailFeed,err)
            pcall(function() WARN('[Claret Reclaim] Extra feed retired: '..tostring(err)) end)
        end
    end
    function UpdateReclaim(points)
        update(points)
        observe(state.Receive,points)
    end
    function SetPlayableArea(rect)
        area(rect)
        observe(state.Area,rect)
    end
    function ToggleReclaim()
        if not state.Active() then return toggle() end
        state.Toggle()
    end
    function ShowReclaim(on)
        if not state.Active() then return show(on) end
        state.Show(on)
    end
    function OnCommandGraphShow(on)
        if not state.Active() then return graph(on) end
        state.Graph(on)
    end
    state.BindFeed()
end
