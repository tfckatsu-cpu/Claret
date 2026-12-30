-- Compatibility export for older Hotbuild builds.
-- Leave an intentionally all-locked selection alone. No engine reads or writes.
function FilterMixed(selection, isLocked, army)
    local unlocked, hasLocked = {}, false
    for _, unit in ipairs(selection) do
        if isLocked(unit, army) then hasLocked = true
        else table.insert(unlocked, unit) end
    end
    if hasLocked and table.getn(unlocked) > 0 then return unlocked end
end
