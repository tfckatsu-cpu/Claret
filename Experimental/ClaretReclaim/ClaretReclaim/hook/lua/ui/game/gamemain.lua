if import('/mods/ClaretReclaim/modules/Settings.lua').OwnsDisplay() then
    local previousCreate=CreateUI
    function CreateUI(isReplay)
        previousCreate(isReplay)
        import('/mods/ClaretReclaim/modules/State.lua').Start()
    end
end
