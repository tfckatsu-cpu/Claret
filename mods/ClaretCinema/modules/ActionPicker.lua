local function GroupOf(choice)
    if choice.group == 'debug' then return 'debug' end
    if string.sub(choice.id, 1, 4) == 'faf:' then return 'stock' end
    local group = choice.group
    if group == 'move' or group == 'pan' or group == 'spin' or group == 'motion' then return 'motion' end
    return 'custom'
end

function Filter(choices, group, query, localization, label)
    local result = {}
    local folded = localization.Fold(query)
    for _, choice in ipairs(choices) do
        if folded == '' and GroupOf(choice) == group or folded ~= ''
            and (choice.label and localization.Matches(choice.label, query)
                or string.find(localization.Fold(label(choice)), folded, 1, true)) then
            table.insert(result, choice)
        end
    end
    return result, folded ~= ''
end
