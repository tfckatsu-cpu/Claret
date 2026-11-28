function Normalize(value)
    if value == 90 or value == 120 or value == 144 then return value end
    return 144
end

function Command(value)
    local rate = Normalize(value)
    if rate == 90 then return 'sc_FrameTimeClamp 11.111111' end
    if rate == 120 then return 'sc_FrameTimeClamp 8.333333' end
    return 'sc_FrameTimeClamp 6.944444'
end
