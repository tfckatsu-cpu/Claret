if import('/mods/ClaretReclaim/modules/Settings.lua').Eligible() then
    local previousCreate=CreateUI
    local state=import('/mods/ClaretReclaim/modules/State.lua')
    function CreateUI(isReplay)
        local ok,err=pcall(previousCreate,isReplay)
        if not ok then state.Decline(); error(err) end
        -- Release pre-start data if ReUI never admitted our Core dependency.
        -- No alternate startup path: only Core may start the presentation.
        state.AfterCreate()
    end
end
