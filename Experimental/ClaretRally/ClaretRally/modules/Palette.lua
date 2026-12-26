-- Domain colours use existing Claret tones; explicit delivered command
-- kinds override the colour of the leg leading to that waypoint. No target
-- lookup, inferred path or extra geometry is needed for these distinctions.
local fixed={air='ff64b5f6',naval='ff4db6ac',attack='ffff1010',aggressive='ffdf1818',patrol='ffc792ea'}
local commands={Attack='attack',AggressiveMove='aggressive',Patrol='patrol'}
function Style(colors,domain,command)
    local role=commands[command]
    if not role then
        if domain=='LAND' then role='accent'
        elseif domain=='AIR' then role='air'
        elseif domain=='NAVAL' then role='naval'
        else role='muted' end
    end
    if role=='accent' then return role,colors.accentText end
    if role=='muted' then return role,colors.muted end
    return role,fixed[role]
end

-- Additional logical screen pixels in rail envelopes. Unknown tier is plain
-- rather than inferred from support/HQ flags. Native backend uses the same
-- extra factor in its existing world-line units (0.06 per logical pixel).
function Rails(tier)
    if tier=='TECH2' then return 2,2 end
    if tier=='TECH3' then return 3,4 end
    return 1,0
end


-- Art dimensions in logical pixels; callers apply UI scale exactly once.
local markerSizes={origin=15,step=17,terminal=27}
function MarkerSize(kind,scale)
    return math.max(4,math.floor(markerSizes[kind]*scale+.5))
end
function ScreenWidth(setting,scale,style)
    local base=(setting==1 and 6 or setting==3 and 13.5 or 9)
    if style==2 then base=base*16/9 end
    return base*math.min(2,scale)
end
