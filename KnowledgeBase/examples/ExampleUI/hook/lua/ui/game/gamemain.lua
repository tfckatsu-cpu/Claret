local previousCreateUI = CreateUI
function CreateUI(isReplay)
    previousCreateUI(isReplay)
    import('/mods/ExampleUI/panel.lua').Create(GetGameParent())
end
