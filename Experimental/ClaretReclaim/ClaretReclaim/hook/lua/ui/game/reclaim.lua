-- When another reclaim presentation is active, do not install ANY hooks.
if import('/mods/ClaretReclaim/modules/Settings.lua').OwnsDisplay() then
    local state=import('/mods/ClaretReclaim/modules/State.lua')
    local previousUpdate,previousArea=UpdateReclaim,SetPlayableArea
    function UpdateReclaim(points)
        previousUpdate(points)
        state.Receive(points)
    end
    function SetPlayableArea(rect)
        previousArea(rect)
        state.Area(rect)
    end
    -- Only take ownership of presentation. Stock receives its unaltered packet
    -- exactly once, including additions before gamemain.CreateUI.
    function ToggleReclaim() state.Toggle() end
    function ShowReclaim(show) state.Show(show) end
    function OnCommandGraphShow(show) state.Graph(show) end
end
