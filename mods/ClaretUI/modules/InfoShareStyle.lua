-- Logical list dimensions and captions used by both the HUD and its example.
Classic = { width = 352, header = 34, row = 40, icon = 30, inset = 4 }
Compact = { width = 232, header = 14, row = 32, icon = 24, inset = 6, line = 2 }

function Layout(options)
    if options.infoShareCompact:Get() == true then return Compact end
    return Classic
end

function ListCaption(row, names)
    local player = row.player or ''
    if not names or not row.name or row.name == '' then return player end
    if player == '' then return row.name end
    return player .. ' · ' .. row.name
end

-- Map labels depend on the kind of work, independent of the list and icons.
function MapCaption(row)
    local caption = row.status or ''
    if row.kind == 'acu' or row.kind == 'hq' then
        return row.name .. ' · ' .. caption
    end
    local eta = row.eta
    if eta then
        local minutes = math.floor(eta / 60)
        local seconds = math.mod(eta, 60)
        local countdown = string.format('%02d:%02d', math.mod(minutes, 60), seconds)
        if minutes >= 60 then countdown = math.floor(minutes / 60) .. ':' .. countdown end
        caption = caption .. ' · ' .. countdown
    end
    if row.stock then caption = caption .. ' · ×' .. row.stock end
    return caption
end
