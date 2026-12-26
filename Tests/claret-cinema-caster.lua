local path = '../mods/ClaretCinema/modules/'
local function Load(name, env)
    env = setmetatable(env or {}, {__index = _G})
    env.table = dofile('Tests/lua50-sizes-helper.lua')()
    assert(loadfile(path .. name .. '.lua', 't', env))()
    return env
end

local now, frame, snaps, cleared, finished = 0, nil, 0, 0, false
local camera = {pose = {Focus = {x = 256, y = 0, z = 256}, Heading = 0, Pitch = 1.5, Zoom = 305}}
function camera:GetMinZoom() return 20 end
function camera:GetMaxZoom() return 420 end
function camera:SaveSettings() return self.pose end
function camera:HoldRotation() end
function camera:SnapTo(focus, rotation, zoom)
    snaps = snaps + 1
    self.pose = {Focus = {x = focus[1], y = focus[2], z = focus[3]},
        Heading = rotation[1], Pitch = rotation[2], Zoom = zoom}
end
local function Clock() return now end
local function Tick(dt) now = now + dt; return frame() end
local function Close(a, b) return math.abs(a - b) < 0.00001 end
-- Build consumes sourced coordinates from ResolveStarts; direct geometry fixtures
-- represent authoritative reveals, not inferred or current unit positions.
local function Confirmed(positions)
    local result = {}
    for name, pos in pairs(positions) do
        result[name] = {pos[1], pos[2], pos[3], source = 'revealed'}
    end
    return result
end
local positions = {ARMY_1 = {112, 0, 128}, ARMY_2 = {400, 0, 384}, ARMY_3 = {124, 0, 272}}
local armies = {
    {name = 'ARMY_1', human = true, nickname = 'Alpha', faction = 0},
    {name = 'ARMY_2', human = true, nickname = 'Beta', faction = 1},
    {name = 'ARMY_3', human = true, nickname = 'Gamma', faction = 2},
}
local visits, final, listed, finalSpawnCards = {}, nil, nil, nil
local playedCardPosition, playedTeamPosition, playedRoster
local function Card()
    return {defaultLeft = 100, Fade = function() return function(t) return t >= 0.25 end end,
        Destroy = function() cleared = cleared + 1 end}
end
local mockCards = {
    Team = function(_, _, roster, anchor, _, position)
        assert(not listed)
        assert(anchor == 100)
        playedTeamPosition, playedRoster = position, roster
        return {
            Add = function(player) listed = listed and listed .. ',' .. player.nick or player.nick end,
            Align = function() end, Depart = function(t) return t >= 0.8 end, Destroy = function() listed = nil end,
        }
    end,
    Create = function(_, player, _, _, _, position)
        table.insert(visits, player.nick)
        playedCardPosition = position
        return Card()
    end,
    Matchup = function(_, teams, scale, classic, spawnCards)
        final, finalSpawnCards = teams, spawnCards
        return Card()
    end,
}
local caster = Load('Caster', {
    math = setmetatable({atan2 = math.atan}, {__index = math}),
    SessionGetScenarioInfo = function()
        return {size = {512, 512}, Options = {TeamSpawn = 'random_reveal', Ratings = {Alpha = 1842, Beta = 1620}}}
    end,
    GetArmiesTable = function() return {armiesTable = armies} end,
    IsAlly = function(a,b) return a % 2 == b % 2 end,
    GetSystemTimeSeconds = Clock,
    GetFrame = function() return {} end,
    import = function(name) assert(name:find('CasterCard.lua', 1, true)); return mockCards end,
})
local director = Load('Director', {WARN = function(message) error(message) end}).Create(
    function() return camera end, nil, nil, function(callback) frame = callback end, Clock,
    function(starting, _, show, completed)
        if starting then return true end
        show.Clear()
        finished = completed
    end)

local layout = {player = {x = 0.6, y = 0.7}, team = {x = 0.75, y = 0.4}}
local show = assert(caster.Build(Confirmed(positions), camera, nil, nil, layout))
assert(math.abs(show.points[1].Pitch - show.points[2].Pitch) > 0.01
    and math.min(show.points[1].Pitch, show.points[2].Pitch, show.points[3].Pitch) < math.rad(59),
    'missing height APIs must still allow distinct, oblique player shots')
now = 1.8
local another = caster.Build(Confirmed(positions), camera)
assert(show.points[1].Heading ~= another.points[1].Heading, 'choose new framing on each presentation')
caster.GetTerrainHeight = function() return 90 end
assert(caster.Build(Confirmed(positions), camera).points[1].Pitch < math.rad(80), 'a high but level plateau is not a cliff')
caster.GetTerrainHeight = function(x, z) return x == 112 and z == 128 and 0 or 90 end
assert(caster.Build(Confirmed(positions), camera).points[1].Pitch >= math.rad(82), 'use a steeper shot behind a ridge')
caster.GetTerrainHeight = nil
assert(director.Play('move', false, show) and director.IsWaiting() and not frame, 'arming does not move the camera')
assert(director.Next() and Tick(5) and director.IsWaiting() and visits[1] == 'Alpha')
assert(playedCardPosition == layout.player)
local arrival = camera.pose
assert(Tick(0) and Close(camera.pose.Heading, arrival.Heading) and Close(camera.pose.Zoom, arrival.Zoom))
assert(Tick(4) and math.abs(camera.pose.Heading - arrival.Heading) > 0.03 and camera.pose.Zoom < arrival.Zoom,
    'ease into a slow orbit and a small push-in')
for _, dt in ipairs({1, 10, 25, 600, 0.125}) do
    assert(Tick(dt) and director.IsWaiting() and #visits == 1)
    local p = camera.pose
    assert(p.Focus.x == 112 and p.Focus.z == 128 and math.abs(p.Heading - arrival.Heading) < 0.27
        and math.abs(p.Zoom - arrival.Zoom) <= 5 and p.Pitch <= math.pi / 2, 'never drift off the spawn')
end
local drift, stale = camera.pose, frame
assert(director.Next() and not stale() and not director.Next(), 'advance once and stop the old hold callback')
assert(Tick(0.1) and camera.pose == drift and not listed and Tick(0.3) and cleared == 1 and listed == 'Alpha')
assert(playedTeamPosition == layout.team)
assert(#playedRoster == 2 and playedRoster[1].nick == 'Alpha' and playedRoster[2].nick == 'Gamma',
    'size the team card from all its players before revealing the list')
assert(Close(camera.pose.Heading, drift.Heading) and Close(camera.pose.Pitch, drift.Pitch)
    and Close(camera.pose.Zoom, drift.Zoom), 'depart without snapping back to the original angle')
assert(Tick(5) and visits[2] == 'Gamma' and Tick(3) and listed == 'Alpha')
local outgoing = camera.pose
assert(director.Next() and Tick(0.3) and listed == 'Alpha,Gamma')
local transfer, widest = {}, nil
for sample = 1, 190 do
    assert(Tick(0.05))
    if director.IsWaiting() then break end
    assert(#visits == 2 and not final, 'the overview does not create another player stop or show the final panel')
    transfer[sample] = camera.pose
    if not widest or camera.pose.Zoom > transfer[widest].Zoom then
        widest = sample
    end
end
assert(#transfer > 80 and director.IsWaiting() and visits[3] == 'Beta' and not listed,
    'one Next crosses teams in a longer flight and waits only at the destination')
local middle = transfer[widest]
local halfOverview = (camera:GetMinZoom() + camera:GetMaxZoom()) * 0.5
assert(middle.Zoom > halfOverview - 1 and middle.Zoom <= halfOverview and not listed,
    'the team transfer pulls back to halfway between close and full map zoom')
assert(transfer[1].Zoom >= outgoing.Zoom and transfer[1].Zoom < outgoing.Zoom + 1
    and math.abs(transfer[#transfer].Zoom - show.points[3].Zoom) < 1,
    'the arc leaves and reaches the close shots without a zoom jump')
assert(math.abs(middle.Focus.x - transfer[widest - 1].Focus.x) > 0.1
    and math.abs(transfer[widest + 1].Focus.x - middle.Focus.x) > 0.1,
    'the camera keeps moving on both sides of the arc peak')
assert(director.Next() and Tick(0.3) and listed == 'Beta')
assert(Tick(5) and not listed and not final and not director.IsWaiting())
local map = camera.pose
assert(map.Zoom == camera:GetMaxZoom() and Close(map.Pitch, math.rad(82)) and map.Focus.x == 256,
    'leave the map in a nearly overhead view')
assert(not director.Next(), 'do not queue a dismissal while the map view settles')
assert(not Tick(0.02) and director.IsWaiting() and final and #final[1] == 2 and #final[2] == 1,
    'project after the map view settles and park the frame loop')
now = now + 60
assert(camera.pose == map and director.IsWaiting() and director.IsActive() and cleared == 3)
assert(director.Next() and not director.Next() and Tick(0) and not Tick(0.3) and finished and cleared == 4
    and camera.pose == map, 'Next dismisses the board once and leaves the overview in place')
assert(director.Play('move', false, another) and director.Next() and Tick(5) and Tick(1))
local before = snaps
assert(director.Stop() and not Tick(2) and before == snaps and cleared == 5,
    'stop during a hold cancels both the camera loop and the player card')

do
    local originalArmies, originalFinal = armies, final
    armies = {
        {name = 'ARMY_1', human = true, nickname = 'RedRight'},
        {name = 'ARMY_2', human = true, nickname = 'BlueLeft'},
        {name = 'ARMY_3', human = true, nickname = 'RedLeft'},
        {name = 'ARMY_4', human = true, nickname = 'BlueRight'},
    }
    local starts = {ARMY_1 = {400, 0, 100}, ARMY_2 = {100, 0, 400},
        ARMY_3 = {100, 0, 100}, ARMY_4 = {400, 0, 400}}
    local function Matchup(mirrorSecondTeam)
        local presentation = assert(caster.Build(Confirmed(starts), camera, nil, nil, nil, nil, mirrorSecondTeam))
        presentation.Matchup()
        presentation.Clear()
        return presentation.points
    end
    local points = Matchup()
    assert(points[1].Focus.x == 400 and points[2].Focus.x == 100 and points[3].Focus.x == 100,
        'keep the nearest-player camera route independent of the board order')
    assert(final[1][1].nick == 'RedLeft' and final[2][1].nick == 'BlueLeft'
        and final[1][2].nick == 'RedRight' and final[2][2].nick == 'BlueRight',
        'line up lanes even when the camera traverses the teams in opposite directions')

    starts.ARMY_4[1] = 480
    Matchup()
    assert(final[1][1].nick == 'RedLeft' and final[2][1].nick == 'BlueRight',
        'mirror the fallback roster by default when no complete start symmetry fits')
    Matchup(false)
    assert(final[1][1].nick == 'RedLeft' and final[2][1].nick == 'BlueLeft',
        'keep lane order when no complete start symmetry fits')
    starts.ARMY_4[1] = 400
    for _, pos in pairs(starts) do pos[1], pos[3] = pos[3], pos[1] end
    Matchup()
    assert(final[1][1].nick == 'RedLeft' and final[2][1].nick == 'BlueLeft',
        'align by the same lane when the front is rotated')

    starts.ARMY_4 = nil
    Matchup(false)
    assert(final[1][1].nick == 'RedRight' and final[2][2].nick == 'BlueRight' and not final[2][2].x,
        'keep flight order and list the unlocated player when positions are missing')

    armies[5] = {name = 'ARMY_5', human = true, nickname = 'RedOtherLane'}
    armies[6] = {name = 'ARMY_6', human = true, nickname = 'BlueOtherLane'}
    starts = {ARMY_1 = {150, 0, 100}, ARMY_2 = {432, 0, 100},
        ARMY_3 = {80, 0, 100}, ARMY_4 = {362, 0, 100},
        ARMY_5 = {140, 0, 310}, ARMY_6 = {372, 0, 310}}
    Matchup()
    assert(final[1][1].id == 1 and final[2][1].id == 4
        and final[1][2].id == 3 and final[2][2].id == 2
        and final[1][3].id == 5 and final[2][3].id == 6,
        'reflect the front and rear starts in the same lane despite reversed army IDs')
    armies, final = originalArmies, originalFinal
end

do
    local originalArmies, originalFinal, scenario = armies, final, caster.SessionGetScenarioInfo
    caster.SessionGetScenarioInfo = function() return {size = {1024, 1024}} end
    -- X/Z marker positions from Seton's Clutch FAF version v0004.
    local slots = {{672.5, 0, 346.5}, {351.5, 0, 677.5}, {851.5, 0, 423.5}, {172.5, 0, 600.5},
        {661.5, 0, 167.5}, {362.5, 0, 856.5}, {925.5, 0, 101.5}, {98.5, 0, 922.5}}
    armies = {}
    local starts = {}
    for id, slot in ipairs(slots) do
        local army = 'ARMY_' .. id
        armies[id] = {name = army, human = true, nickname = 'Player ' .. id}
        starts[army] = slot
    end
    local presentation = assert(caster.Build(Confirmed(starts), camera, nil, false, nil, false))
    assert(presentation.points[1].Focus.x == slots[1][1], 'rotational pairs do not change the first camera shot')
    presentation.Matchup()
    assert(#final[1] == 4 and #final[2] == 4 and finalSpawnCards == false)
    for row, left in ipairs(final[1]) do
        assert(final[2][row].id == left.id + 1, 'match rotational counterparts on all four Seton lanes')
    end
    presentation.Clear()

    local clock, visible, worker = 0, false, nil
    caster.SessionGetScenarioInfo = function()
        return {size = {1024, 1024}, Options = {TeamSpawn = 'balanced'}, save = '/maps/seton-test/save.lua'}
    end
    caster.doscript = function(path, data)
        if path ~= '/lua/dataInit.lua' then
            local markers = {}
            for name, pos in pairs(starts) do markers[name] = {position = pos} end
            data.Scenario = {MasterChain = {_MASTERCHAIN_ = {Markers = markers}}}
        end
    end
    caster.GetGameTimeSeconds = function() return clock end
    caster.GetUnitById = function(entity)
        local id = entity / 1048576 + 1
        if not visible or not slots[id] then return end
        return {
            GetArmy = function() return id end, IsDead = function() return false end,
            IsInCategory = function(_, category) return category == 'COMMAND' end,
            GetPosition = function()
                local pos = slots[id]
                return clock < 2 and {pos[1] + id % 4, pos[2], pos[3] - 3} or {512, 0, 512}
            end,
        }
    end
    caster.ForkThread = function(callback) worker = coroutine.create(callback); assert(coroutine.resume(worker)) end
    caster.WaitFrames = coroutine.yield
    caster.LOG = function() end
    local opening = assert(caster.CaptureOpeningStarts())
    assert(coroutine.resume(worker) and coroutine.resume(worker) and not next(opening))
    visible, clock = true, 0.3
    assert(coroutine.resume(worker) and coroutine.status(worker) == 'dead', 'retry serial zero after the first UI frames')
    clock = 300
    assert(not caster.CaptureOpeningStarts(), 'a late commander survey cannot become the start snapshot')
    local recorded, missing = caster.ResolveStarts(nil, opening)
    assert(#missing == 0 and recorded.ARMY_3[1] == slots[3][1] and recorded.ARMY_3[3] == slots[3][3]
        and recorded.ARMY_3.source == 'opening-marker', 'snap observed opening ACUs to their unique nearby markers')
    assert(caster.ResolveStarts().ARMY_3 == nil, 'the hidden lobby mode supplies no slot assignment by itself')
    presentation = assert(caster.Build(recorded, camera))
    presentation.Matchup()
    assert(presentation.matchupOrder == 'unpaired' and #final[1] == 4 and #final[2] == 4)
    local seen = {}
    for _, team in ipairs(final) do
        for _, player in ipairs(team) do
            assert(not seen[player.id] and not player.knownStart and player.positionSource == 'opening-marker')
            assert(player.x == slots[player.id][1] and player.z == slots[player.id][3],
                'opening observations retain stable camera targets after commanders leave')
            seen[player.id] = true
        end
    end
    for id = 1, 8 do assert(seen[id], 'unconfirmed pairing must keep everybody in the roster') end
    presentation.Clear()

    -- Original SCMP_009 used in replay 28301175. Its opposing starts are slightly offset.
    local originalSlots = {{672.5, 0, 346.5}, {357.5, 0, 673.5}, {856.5, 0, 433.5}, {172.5, 0, 600.5},
        {661.5, 0, 167.5}, {366.5, 0, 863.5}, {925.5, 0, 101.5}, {99.5, 0, 913.5}}
    for id, slot in ipairs(originalSlots) do starts['ARMY_' .. id] = slot end
    presentation = assert(caster.Build(Confirmed(starts), camera))
    assert(presentation.matchupOrder == 'half-turn')
    presentation.Matchup()
    for row, left in ipairs(final[1]) do
        assert(final[2][row].id == left.id + 1, 'match slightly offset opponents on the original Seton map')
    end
    presentation.Clear()
    caster.doscript, caster.GetGameTimeSeconds = nil, nil
    armies, final, caster.SessionGetScenarioInfo = originalArmies, originalFinal, scenario
end

-- Exercise the real card timeline at a high UI scale with a late first frame.
local function Control(parent)
    local c = {parent = parent, children = {}, Depth = {Set = function() end}}
    if parent then table.insert(parent.children, c) end
    function c:DisableHitTest() self.passive = true end
    function c:SetSolidColor(value) self.fill = value end
    function c:SetColor(value) self.color = value end
    function c:SetFont(_, size) self.font = size end
    function c:SetTexture(value) self.texture = value end
    function c:SetText(value) self.text = value end
    function c:GetStringAdvance(value) return utf8.len(value) * self.font * 1.12 end
    function c:SetNeedsFrameUpdate(on) self.updating = on end
    function c:SetAlpha(alpha, recurse)
        self.alpha = alpha
        if recurse then for _, child in ipairs(self.children) do child:SetAlpha(alpha, true) end end
    end
    function c:Destroy() self.destroyed = true end
    return c
end
local function Layout(control)
    return {
        AtLeftTopIn = function(self, owner, x, y)
            assert(owner == control.parent)
            control.x, control.y = x, y
            return self
        end,
        Width = function(self, w) control.w = w; return self end,
        Height = function(self, h) control.h = h; return self end,
    }
end
local modules = {
    ['/lua/maui/group.lua'] = {Group = Control}, ['/lua/maui/bitmap.lua'] = {Bitmap = Control},
    ['/lua/maui/layouthelpers.lua'] = {GetPixelScaleFactor = function() return 2 end},
    ['/lua/ui/game/worldview.lua'] = {GetWorldViews = function() return {} end},
    ['/lua/ui/uiutil.lua'] = {
        GetAnimationPrefs = function() return true end,
        CreateText = function(owner, _, size)
            local label = Control(owner)
            label.font = size
            return label
        end,
    },
}
local strings = Load('Localization').Strings.ru
local language = 'ru'
local layoutScale
local cards = Load('CasterCard', {
    ReUI = {UI = {FloorLayouter = function(scale) layoutScale = scale; return Layout end},
        ClaretCore = {Localization = {Text = function(key) return assert(strings[key]) end,
            GetLanguage = function() return language end}}},
    import = function(name) return assert(modules[name], name) end,
})
local parent = Control()
parent.Width, parent.Height = function() return 1920 end, function() return 1080 end
local function Find(root, value)
    if root.text == value or root.fill == value or root.texture and root.texture:find(value, 1, true) then return root end
    for _, child in ipairs(root.children) do
        local found = Find(child, value)
        if found then return found end
    end
end
do
    local world = modules['/lua/ui/game/worldview.lua']
    local calls = 0
    world.GetWorldViews = function() calls = calls + 1; return {} end
    local owner = Control()
    owner.Width, owner.Height = parent.Width, parent.Height
    local function Draw(teams, style, showSpawnCards)
        local card = cards.Matchup(owner, teams, 100, style, showSpawnCards)
        assert(Find(owner.children[#owner.children], 'Alpha'), 'the final roster keeps player names')
        card.Destroy()
    end
    Draw(final, false)
    assert(calls == 1, 'show projected spawn labels for existing profiles')
    Draw(final, false, false)
    Draw(final, true, false)
    Draw({{final[1][1]}, {final[1][2]}, {final[2][1]}}, false, false)
    assert(calls == 1, 'skip spawn labels in both VS styles and the multi-team roster')
    world.GetWorldViews = function() return {} end
end
local full = cards.Matchup(parent, final)
local root = parent.children[1]
local emblem = assert(Find(root, 'caster-vs.png'))
local logo = assert(Find(root, 'caster-header.png'))
assert(logo.alpha == 0 and Find(root, 'caster-titles-ru.png'))
local left, right = Find(root, 'Alpha').parent, Find(root, 'Beta').parent
local x1, x2 = left.x, right.x
assert(not Find(root, 'VS') and emblem.alpha == 0 and left.alpha == 0 and root.updating)
root:OnFrame(1)
assert(left.alpha > 0 and left.alpha < 1 and emblem.alpha == 0, 'a long first frame cannot skip the entrance')
for i = 1, 4 do root:OnFrame(0.08) end
assert(emblem.alpha > 0 and emblem.alpha < 1 and left.x > x1 and right.x < x2)
local initialSize = emblem.w
for i = 1, 7 do root:OnFrame(0.08) end
assert(not root.updating and emblem.alpha == 1 and emblem.w > initialSize and Find(root, '1842')
    and Close(emblem.x + emblem.w / 2, root.w / 2) and Close(left.x + right.x + left.w, root.w),
    'settle the crest and mirrored rosters at the center')
assert(logo.alpha == 1 and logo.y > 0 and logo.y + logo.h < emblem.y and Close(logo.x + logo.w / 2, root.w / 2))
assert(Find(root, '1842').x < Find(root, 'Alpha').x and Find(root, '1620').x > Find(root, 'Beta').x,
    'ratings on the outside, names facing the other team')
local fade = full.Fade()
assert(not fade(0.2) and emblem.alpha < 1 and fade(0.5) and emblem.alpha == 0 and left.alpha == 0)
full.Destroy()
assert(root.destroyed)
local ffa = cards.Matchup(parent, {{final[1][1]}, {final[1][2]}, {final[2][1]}})
assert(not Find(parent.children[2], 'caster-vs.png'), 'keep the plain roster for more than two teams')
ffa.Destroy()
modules['/lua/maui/layouthelpers.lua'].GetPixelScaleFactor = function() return 1 end
local player = {nick = 'Alpha', team = 1, rating = 1842, faction = 1, clan = 'TAG'}
local normal = cards.Create(parent, player, 1, 2, 100)
local large = cards.Create(parent, player, 1, 2, 400)
assert(Find(parent.children[4], 'Alpha').font == 4 * Find(parent.children[3], 'Alpha').font)
normal.Destroy()
large.Destroy()
parent.Width = function() return 1280 end
player.nick = string.rep('W', 48)
local bounded = cards.Create(parent, player, 1, 2, 400)
local box = parent.children[5]
assert(box.x >= 0, 'keep the entrance on screen')
for i = 1, 4 do box:OnFrame(0.08) end
assert((box.x + box.w + 23) * layoutScale <= 1280, 'fit the card and shadow')
assert(Find(box, player.nick), 'keep the whole name even at the largest player card scale')
bounded.Destroy()
parent.Left, parent.Top = function() return 0 end, function() return 0 end
local pane = {Left = parent.Left, Right = function() return 432 end, Top = parent.Top, Bottom = function() return 420 end}
local sample = cards.Preview(parent, 175, pane, 125, 225, 'team')
local preview = parent.children[6]
assert(preview.alpha == 1 and not preview.updating and Close(Find(preview, '[FAF]').font, 14 * 1.75))
local groupPreview = table.remove(parent.children)
assert(not groupPreview.updating and Close(Find(groupPreview, 'Orion').font, 24 * 1.25))
sample.Destroy()
assert(groupPreview.destroyed)
language = 'en'
local boardSample = cards.Preview(parent, 175, pane, 125, 125, 'matchup')
local board = table.remove(parent.children)
assert(not board.updating and Close(Find(board, 'Helix').font, 23 * 1.25))
assert(Find(board, 'caster-titles-en.png') and Find(board, 'caster-header.png').w > Find(board, 'caster-vs.png').w)
assert(Find(board, 'eb101416'), 'show example spawn labels with the final VS preview')
boardSample.Destroy()
assert(board.destroyed)
local withoutSpawnLabels = cards.Preview(parent, 175, pane, 125, 125, 'matchup', false, nil, nil, false)
local rosterOnly = table.remove(parent.children)
assert(Find(rosterOnly, 'Helix') and not Find(rosterOnly, 'eb101416'), 'preview the VS roster with map labels switched off')
withoutSpawnLabels.Destroy()
local fitted = cards.Preview(parent, 100, pane, 100, 400, 'matchup')
assert(fitted.fitted and fitted.fitted < 400 and fitted.fitted > 100)
fitted.Destroy()
assert(table.remove(parent.children).destroyed)
parent.Width, parent.Height = function() return 2560 end, function() return 1440 end
local teamMembers = {final[1][1], final[1][2], final[1][2], final[1][2], final[1][2], final[1][2]}
local team = cards.Team(parent, 1, teamMembers, 1380)
local panel = parent.children[7]
team.Add(final[1][1])
local first = Find(panel, 'Alpha')
assert(first and not Find(panel, 'Gamma') and panel.updating and panel.alpha == 0)
local startX = panel.x
panel:OnFrame(1)
assert(panel.alpha > 0 and panel.alpha < 1 and panel.x > startX)
for i = 1, 4 do panel:OnFrame(0.08) end
assert(not panel.updating and panel.alpha == 1 and Find(panel, '01/06'))
assert(Find(panel, 'caster-scrim.png') and not Find(panel, 'caster-wing.png'))
assert(panel.x == 1380 and panel.y + panel.h + 18 < 720)
local firstHeight, firstY = panel.h, panel.y
team.Add(final[1][2])
local second = Find(panel, 'Gamma')
assert(second.alpha == 0 and first.alpha == 1 and firstHeight == panel.h)
panel:OnFrame(0.08)
panel:OnFrame(0.08)
assert(panel.h > firstHeight and second.alpha > 0 and second.alpha < 1 and first.alpha == 1)
for i = 1, 3 do panel:OnFrame(0.08) end
assert(not panel.updating and Find(panel, '02/06') and second.alpha == 1)
assert(panel.y < firstY and Close(panel.y + panel.h, firstY + firstHeight))
team.Align({defaultLeft = 1100})
assert(panel.x == 1380 and panel.updating)
panel:OnFrame(0.08)
assert(panel.x < 1380 and panel.x > 1100)
for i = 1, 2 do panel:OnFrame(0.08) end
assert(panel.x == 1100 and panel.y + panel.h + 18 < 720, 'leave room for a large personal badge')
local settledX = panel.x
assert(not panel.updating and not team.Depart(0.6) and panel.x < settledX)
assert(panel.alpha > 0 and panel.alpha < 1 and team.Depart(0.85))
team.Destroy()
assert(panel.destroyed and preview.destroyed)
modules['/lua/ui/uiutil.lua'].GetAnimationPrefs = function() return false end
local instant = cards.Team(parent, 1, final[1], 1380)
instant.Add(final[1][1])
instant.Add(final[1][2])
local still = parent.children[8]
assert(not still.updating and Find(still, 'Gamma').alpha == 1 and Find(still, '02/02') and instant.Depart(0.5))
instant.Destroy()
local scaled = cards.Matchup(parent, final, 175)
local enlarged = parent.children[9]
assert(Close(enlarged.w * 1.75, 2560) and Close(Find(enlarged, 'Alpha').font, 23 * 1.75))
scaled.Destroy()
parent.Width, parent.Height = function() return 1280 end, function() return 720 end
local capped = cards.Matchup(parent, final, 400)
local small = parent.children[10]
assert(Find(small, 'Alpha').parent.x > 0 and Find(small, 'caster-header.png').y > 0)
capped.Destroy()
local crowdedMembers = {}
for i = 1, 16 do crowdedMembers[i] = final[1][1] end
local crowded = cards.Team(parent, 1, crowdedMembers, 1100)
for i = 1, 16 do crowded.Add(final[1][1]) end
local tall = parent.children[11]
assert(tall.y >= 0 and (tall.y + tall.h + 18) * layoutScale < 360 and (tall.x + tall.w + 23) * layoutScale <= 1280)
crowded.Destroy()
local classic = cards.Matchup(parent, final, 400, true)
local dark = parent.children[12]
assert(Find(dark, 'caster-faf.png').y > 0 and Find(dark, 'caster-vs.png') and not Find(dark, 'caster-header.png'))
assert(Find(dark, 'Alpha').x < Find(dark, '1842').x and Find(dark, 'Beta').x > Find(dark, '1620').x)
classic.Destroy()
local oldSample = cards.Preview(parent, 125, pane, 125, 125, 'matchup', true)
assert(Find(parent.children[13], 'caster-wing.png') and Find(parent.children[13], 'caster-vs.png'))
oldSample.Destroy()

-- A miniature uses live card geometry and profile coordinates, not its own UI scale.
local mini = Control()
mini.Width, mini.Height = function() return 320 end, function() return 180 end
local liveSample = {nick = 'Vega', team = 1, faction = 3, rating = 1260, clan = 'FAF'}
local sampleMembers = {liveSample}
for _, name in ipairs({'Orion', 'NorthWind', 'Echo'}) do
    table.insert(sampleMembers, {nick = name, faction = 1, rating = 1500})
end
local playerAt, teamAt = {x = 0.62, y = 0.73}, {x = 0.35, y = 0.50}
local card = cards.Create(parent, liveSample, 4, 8, 200, playerAt)
local liveCard = parent.children[#parent.children]
local roster = cards.Team(parent, 1, sampleMembers, card.defaultLeft, 200, teamAt)
local liveTeam = parent.children[#parent.children]
for i = 2, 4 do roster.Add(sampleMembers[i]) end
local smallCard, smallTeam, destroyMini = cards.Miniature(mini, parent, 200, 200, playerAt, teamAt)
local function SameBounds(small, live, scale)
    local x, y, w, h = small.Bounds()
    assert(Close(x, live.x * scale / parent.Width()) and Close(y, live.y * scale / parent.Height()))
    assert(Close(w, (live.w + 23) * scale / parent.Width()) and Close(h, (live.h + 18) * scale / parent.Height()))
end
SameBounds(smallCard, liveCard, card.scale)
SameBounds(smallTeam, liveTeam, roster.scale)
assert(Close(Find(mini.children[1], 'Vega').font, Find(liveCard, 'Vega').font / 4))
local tx, ty = smallTeam.Position()
smallCard.SetPosition({x = 2, y = 2})
local x, y, w, h = smallCard.Bounds()
assert(Close(x + w, 1) and Close(y + h, 1) and Close(smallTeam.Position(), tx))
smallTeam.SetPosition({x = 0.44, y = 0.7})
local nx, ny = smallTeam.Position()
assert(nx > tx and ny > ty and Close(smallCard.Position(), x))
roster.Align({defaultLeft = 10})
assert(Close(liveTeam.x * roster.scale / parent.Width(), tx), 'custom team position never follows the personal card')
smallCard.SetPosition(nil)
assert(Close(smallCard.Position(), card.defaultLeft / parent.Width()))
smallTeam.SetPosition(nil)
assert(not Close(smallTeam.Position(), nx))
destroyMini()
card.Destroy()
roster.Destroy()

do
    local owner = Control()
    owner.Width, owner.Height = parent.Width, parent.Height
    local short = {nick = 'Han', faction = 1, rating = 1800}
    local long = {nick = 'HANNAH_MONTANA_ДлинныйНик', faction = 1, rating = 1800}
    local compact = cards.Team(owner, 1, {short, short}, 300)
    local teamCard = cards.Team(owner, 1, {short, long}, 300)
    local compactRoot, teamRoot = owner.children[1], owner.children[2]
    local fullWidth = teamRoot.w
    assert(compactRoot.w < fullWidth and not Find(teamRoot, long.nick))
    teamCard.Add(short)
    teamCard.Add(long)
    assert(teamRoot.w == fullWidth and Find(teamRoot, long.nick), 'keep a stable width based on the longest teammate name')
    compact.Destroy()
    teamCard.Destroy()
    local versus = cards.Matchup(owner, {{long}, {short}}, 100, false, false)
    local classicVS = cards.Matchup(owner, {{long}, {short}}, 100, true, false)
    assert(Find(owner.children[3], long.nick) and Find(owner.children[4], long.nick),
        'preserve the full long name in both VS styles')
    versus.Destroy()
    classicVS.Destroy()
end

do
    -- Drive the real drawer's drag callbacks with a fractional board scale.
    local function Var(value)
        return setmetatable({value = value, Set = function(self, nextValue) self.value = nextValue end}, {
            __call = function(self) return type(self.value) == 'function' and self.value() or self.value end,
        })
    end
    local function DrawerControl(owner, text)
        local c = Control(owner)
        c.text, c.font = text, 12
        c.Left, c.Top, c.Width, c.Height, c.Depth = Var(0), Var(0), Var(1280), Var(720), Var(0)
        function c:Right() return self.Left() + self.Width() end
        function c:Bottom() return self.Top() + self.Height() end
        function c:OnDestroy() end
        function c:Hide() self.hidden = true end
        function c:Show() self.hidden = false end
        function c:SetHidden(value) self.hidden = value end
        function c:GetRootFrame() return self end
        return c
    end
    local function Layouter(scale)
        return function(c)
            return {
                AtLeftTopIn = function(self, owner, x, y)
                    c.Left:Set(function() return owner.Left() + math.floor(x * scale) end)
                    c.Top:Set(function() return owner.Top() + math.floor(y * scale) end)
                    return self
                end,
                AtCenterIn = function(self) return self end,
                Width = function(self, w) c.Width:Set(math.floor(w * scale)); return self end,
                Height = function(self, h) c.Height:Set(math.floor(h * scale)); return self end,
            }
        end
    end
    local board, dragger, painted, playerSize, teamSize, sampleBuilds, previews = nil, nil, nil, nil, nil, 0, 0
    local previewKind, previewLabels
    local sliders, scales = {}, {player = 125, team = 150, matchup = 175}
    local function Panel(defaultX, defaultY)
        local panel = {}
        local x, y = defaultX, defaultY
        function panel.Position() return x, y end
        function panel.Bounds() return x, y, 0.1, 0.1 end
        function panel.SetPosition(value)
            x, y = defaultX, defaultY
            if value then x, y = value.x, value.y end
        end
        return panel
    end
    local function Ignore() end
    local theme = setmetatable({}, {__index = _G})
    assert(loadfile('../mods/ClaretCore/modules/Theme.lua', 't', theme))()
    theme.RoundedPanel = function() return Ignore end
    theme.SettingsSwitch = function() return Ignore end
    theme.Outline = function() return Ignore, Ignore end
    local drawerModules = {
        ['/lua/maui/group.lua'] = {Group = DrawerControl},
        ['/lua/maui/bitmap.lua'] = {Bitmap = DrawerControl},
        ['/lua/maui/dragger.lua'] = {Dragger = function() return Control() end},
        ['/lua/maui/layouthelpers.lua'] = {GetPixelScaleFactor = function() return 1.25 end},
        ['/lua/ui/uiutil.lua'] = {CreateText = DrawerControl, GetAnimationPrefs = function() return false end},
        ['/lua/ui/game/tooltip.lua'] = {CreateMouseoverDisplay = Ignore, DestroyMouseoverDisplay = Ignore},
        ['/mods/ClaretCore/modules/Theme.lua'] = theme,
        ['/mods/ClaretCinema/modules/Director.lua'] = {Visual = {}},
        ['/mods/ClaretCinema/modules/Slider.lua'] = {Create = function(_, _, _, _, _, min, max, step)
            local slider = {value = min, step = step, OnEndChange = Ignore}
            function slider:GetValue() return self.value end
            function slider:SetValue(value)
                self.value = value
                if self.OnValueChanged then self:OnValueChanged(value) end
            end
            table.insert(sliders, slider)
            return slider
        end},
        ['/mods/ClaretCinema/modules/CasterCard.lua'] = {
            Miniature = function(surface, _, player, team, playerPosition, teamPosition)
                board, playerSize, teamSize, sampleBuilds = surface, player, team, sampleBuilds + 1
                painted = Panel(0.35, 0.55)
                local list = Panel(0.6, 0.3)
                painted.SetPosition(playerPosition)
                list.SetPosition(teamPosition)
                return painted, list, Ignore
            end,
            Preview = function(parent, percent, pane, team, matchup, kind, classic, playerPos, teamPos, showLabels)
                previews, previewKind, previewLabels = previews + 1, kind, showLabels
                return {Destroy = Ignore}
            end,
        },
    }
    local drawer = Load('Drawer', {
        import = function(key) return assert(drawerModules[key], key) end,
        ReUI = {UI = {FloorLayouter = Layouter}, ClaretCore = {Localization = {
            Text = function(key) return key end, Subscribe = Ignore, Unsubscribe = Ignore,
        }}},
        PostDragger = function(_, _, control) dragger = control end,
        WARN = function(message) error(message) end,
    })
    local saved, saves, showSpawnCards, mirrorSecondTeam = {}, 0, true, true
    local runtime = {
        CanCast = function() return true end, GetState = function() return false end, GetChord = Ignore,
        GetCommandChanged = Ignore, GetAutoHideHud = Ignore, Subscribe = Ignore, SubscribeDock = Ignore,
        GetDockSettings = function() return {side = 'left', locked = true, scale = 100} end,
        CardSize = {min = 100, max = 400, step = 5}, GetCardScale = function(kind) return scales[kind] end,
        SetCardScale = function(value, kind) scales[kind] = value; return true end,
        GetClassicVS = Ignore, GetZoomMode = function() return 'standard' end, IsCasterPresenting = Ignore,
        GetMirrorSecondTeam = function() return mirrorSecondTeam end,
        SetMirrorSecondTeam = function(value) mirrorSecondTeam = value; return true end,
        GetShowSpawnCards = function() return showSpawnCards end,
        SetShowSpawnCards = function(value) showSpawnCards = value; return true end,
        GetCardPosition = function(kind) return saved[kind] end,
        SetCardPosition = function(kind, position) saves = saves + 1; saved[kind] = position; return true end,
    }
    local owner = drawer.Create(DrawerControl(), {Listen = Ignore}, runtime)
    local dock = owner.children[1]
    local function Click(control)
        control:HandleEvent({Type = 'ButtonPress'})
    end
    Click(dock)
    Click(assert(Find(owner, 'cinema.drawer_casters')).parent)
    assert(not Find(owner, 'cinema.card_scale') and #sliders == 0, 'size controls are not on the Casters landing page')
    Click(assert(Find(owner, 'cinema.mirror_team')).parent)
    assert(not mirrorSecondTeam, 'offer control over ambiguous second-team ordering')
    Click(assert(Find(owner, 'cinema.caster_layout')).parent)
    assert(Find(owner, 'cinema.card_scale') and Find(owner, 'cinema.team_scale') and Find(owner, 'cinema.matchup_scale')
        and playerSize == 125 and teamSize == 150 and sampleBuilds == 1 and #sliders == 3)
    assert(sliders[1].step == 5 and sliders[2].step == 5 and sliders[3].step == 5,
        'all three Caster size controls use the 5-point scale step')
    assert(Find(owner, 'cinema.spawn_cards_hint'))
    local spawnSwitch = assert(Find(owner, 'cinema.spawn_cards')).parent
    Click(spawnSwitch)
    assert(not showSpawnCards and previewKind == 'matchup' and previewLabels == false,
        'open the VS preview with map labels hidden')
    Click(spawnSwitch)
    assert(showSpawnCards and previewKind == 'matchup' and previewLabels == true,
        'refresh the same preview when the map labels are enabled')
    local hit
    for _, c in ipairs(board.children) do if c.HandleEvent then hit = c end end
    local function Grab()
        local x, y = painted.Position()
        x, y = board.Left() + (x + 0.01) * board.Width(), board.Top() + (y + 0.01) * board.Height()
        hit:HandleEvent({Type = 'ButtonPress', MouseX = x, MouseY = y, KeyCode = 1})
        return x, y
    end
    local x, y = Grab()
    dragger:OnMove(x + 4, y)
    assert(saves == 0)
    dragger:OnRelease(x + 30, y + 20)
    assert(saves == 1 and dragger.destroyed and Close(saved.player.x, 0.35 + 30 / board.Width())
        and Close(saved.player.y, 0.55 + 20 / board.Height()) and not saved.team, 'save the actual drop, not the last move')
    local last = saved.player.x
    x, y = Grab()
    dragger:OnRelease(x + 10, y)
    assert(saves == 2 and Close(saved.player.x, last + 10 / board.Width()), 'release can be the only sample')
    x, y = Grab()
    dragger:OnMove(x + 10, y)
    Click(dock)
    assert(saves == 2 and dragger.destroyed and Close(painted.Position(), saved.player.x), 'folding cancels and reverts')
    Click(dock)
    local playerSlider = sliders[1]
    playerSlider:OnBeginChange()
    playerSlider:SetValue(200)
    assert(playerSize == 200 and teamSize == 150 and scales.player == 125 and Close(painted.Position(), saved.player.x),
        'preview a new size in the miniature before saving without moving the card')
    playerSlider:OnValueSet(200)
    playerSlider:OnEndChange()
    assert(scales.player == 200 and playerSize == 200 and sampleBuilds == 2)
    playerSlider:OnBeginChange()
    playerSlider:SetValue(225)
    Click(dock)
    playerSlider:OnValueSet(225)
    playerSlider:OnEndChange()
    assert(scales.player == 200 and playerSize == 200, 'folding reverts a slider drag without saving a late release')
    Click(dock)
    local buildsBeforeVS = sampleBuilds
    sliders[3]:OnBeginChange()
    sliders[3]:SetValue(250)
    sliders[3]:OnValueSet(250)
    sliders[3]:OnEndChange()
    assert(scales.matchup == 250 and sampleBuilds == buildsBeforeVS and previews > 0,
        'VS uses its full preview without rebuilding the miniature')
    Click(assert(Find(owner, 'cinema.caster_layout_reset')).parent)
    assert(saves == 3 and not saved.player and Close(painted.Position(), 0.35), 'reset restores the automatic position')
end

local function Unit(army, getPosition, category)
    return {
        GetArmy = function() return army end,
        GetPosition = getPosition,
        IsDead = function() return false end,
        IsInCategory = function(_, value) return value == category end,
    }
end
local units = {
    [0] = Unit(1, function() return {90, 0, 120} end, 'COMMAND'),
    [7340032] = Unit(2, function() return {380, 0, 360} end, 'COMMAND'),
    [30] = Unit(3, function() return {240, 0, 300} end, 'ENGINEER'),
}
caster.SessionGetScenarioInfo = function()
    return {size = {512, 512}, Options = {TeamSpawn = 'balanced'}}
end
local probes, searchLog = 0, nil
caster.GetUnitById = function(id)
    probes = probes + 1
    return units[id]
end
caster.WARN = function(message) error(message) end
caster.LOG = function(message) searchLog = message end
caster.UnitData = {[0] = {army = 1}, [30] = {army = 3}}
local targets, missing = caster.ResolveStarts(positions)
assert(targets.ARMY_1[1] == 90 and #missing == 2 and missing[1].id == 2 and missing[2].id == 3,
    'ignore the unshuffled map markers and enumerate all players without a known commander')
local worker
caster.ForkThread = function(callback) worker = coroutine.create(callback); assert(coroutine.resume(worker)) end
caster.WaitFrames = coroutine.yield
local function ResumeSearch()
    assert(coroutine.resume(worker))
end
local completed, fast = nil, {}
probes = 0
caster.SearchCommanders(fast, {missing[1]}, function(success) completed = success end)
ResumeSearch()
assert(completed and fast.ARMY_2[1] == 380 and probes == 8,
    'accept serial zero and stop immediately when all missing armies are found, regardless of ID source')
completed, probes = nil, 0
caster.SearchCommanders(targets, missing, function(success) completed = success end)
ResumeSearch()
assert(not completed and targets.ARMY_2[1] == 380 and probes == 256,
    'scan one serial across all sources per frame')
for _ = 2, 32 do ResumeSearch() end
assert(completed and not targets.ARMY_3 and probes == 8192 and searchLog:find('1/2', 1, true),
    'exhaustion preserves known commanders and does not invent a location for a player')
local shuffled = assert(caster.Build(targets, camera))
assert(#shuffled.points == 3 and shuffled.points[1].Focus.x == 90 and shuffled.points[2].Focus.x == 380,
    'fly to each available ACU and reserve the map overview for the finale')
shuffled.Matchup()
assert(final[1][2].nick == 'Gamma' and not final[1][2].x, 'keep players without positions in the final roster')
shuffled.Clear()
local noCommanders, failure = caster.Build({}, camera)
assert(not noCommanders and failure == 'cinema.caster_no_commanders')
completed, probes = nil, 0
local cancel = caster.SearchCommanders({}, missing, function(success) completed = success end)
ResumeSearch()
cancel()
ResumeSearch()
assert(completed == false and probes == 256, 'cancelling prevents any further lookups')

print('PASS: Caster framing, bounded drift, continuous departure, animated team reveal and cleanup')
