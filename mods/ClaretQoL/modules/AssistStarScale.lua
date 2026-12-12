local preview

function Read(value)
    if type(value) ~= 'number' or not (value >= 50 and value <= 200) then return 100 end
    return math.floor(value / 5 + 0.5) * 5
end

function SetPreview(value)
    preview = value and Read(value) or nil
end

function Display(saved)
    return preview or saved
end
