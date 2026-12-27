-- FAF stacks F10 buttons without scrolling. Keep the Claret entry within
-- short game windows and preserve the order of the other entries.
function AddClaretSettingsToMenu(item)
    for _, entries in pairs(menus.main) do
        for index = table.getn(entries), 1, -1 do
            if entries[index].action == item.action then
                table.remove(entries, index)
            end
        end
        table.insert(entries, 1, item)
    end
    actions[item.action] = item.func
end
