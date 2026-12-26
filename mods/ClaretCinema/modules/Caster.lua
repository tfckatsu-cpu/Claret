-- A session-local presentation separate from the user's editable A-P route.
local namedMarkers = {fixed = true, penguin_autobalance = true, balanced_reveal_mirrored = true}
local revealed = {random_reveal = true, balanced_reveal = true, balanced_flex_reveal = true}
local hidden = {random = true, balanced = true, balanced_flex = true}
local openingSeconds = 2
local function Number(value)
    return type(value) == 'number' and value == value and math.abs(value) < 1e20
end

local function IsPosition(pos)
    return type(pos) == 'table' and Number(pos[1]) and Number(pos[2]) and Number(pos[3])
end

local function LocatedAt(pos, source)
    return {pos[1], pos[2], pos[3], source = source}
end

local function Text(value)
    if type(value) == 'string' then
        local clean = string.gsub(value, '%c', ' ')
        return string.match(clean, '^%s*(%S.-)%s*$')
    end
end

local function ReadCommanders(positions, data)
    local missing = {}
    for id, army in pairs(GetArmiesTable().armiesTable) do
        if army.human and not army.civilian and army.name and not positions[army.name] then
            missing[id] = army.name
        end
    end
    if not next(missing) then return true end
    for id, record in pairs(data or {}) do
        local entityId = tonumber(id)
        if entityId and type(record) == 'table' and (not record.army or missing[record.army]) then
            local unit = GetUnitById(entityId)
            if unit and not unit:IsDead() and unit:IsInCategory('COMMAND') then
                local army = unit:GetArmy()
                local name = missing[army]
                local pos = name and unit:GetPosition()
                if IsPosition(pos) then
                    positions[name] = LocatedAt(pos, 'current-acu')
                    missing[army] = nil
                    if not next(missing) then return true end
                end
            end
        end
    end
    return false
end

local function MapMarkers(scenario)
    if type(scenario.save) ~= 'string' then return nil end
    local data = {}
    doscript('/lua/dataInit.lua', data)
    doscript(scenario.save, data)
    local result = {}
    for name, marker in pairs(data.Scenario.MasterChain['_MASTERCHAIN_'].Markers) do
        if type(name) == 'string' and string.match(name, '^ARMY_%d+$') then result[name] = marker.position end
    end
    return result
end

local function Positions(scenario, mode, starts)
    if revealed[mode] then return starts end
    -- FAF's default is fixed and simInit only shuffles a non-nil mode.
    if mode == nil and scenario.Options and not scenario.Options.RandomPositionGroups and not starts then
        mode = 'fixed'
    end
    if namedMarkers[mode] then return MapMarkers(scenario) end
end

local function InMap(pos, width, height)
    return IsPosition(pos) and pos[1] >= 0 and pos[1] <= width and pos[3] >= 0 and pos[3] <= height
end

-- The reveal notification may be partial, late or repeated. Keep known
-- assignments on a defensive snapshot, but never accept a hidden mode's
-- marker table as an authoritative player assignment.
function MergeRevealedStarts(previous, update)
    local scenario = SessionGetScenarioInfo() or {}
    local options, size = scenario.Options or {}, scenario.size or {}
    if not revealed[options.TeamSpawn] then return previous end
    local current = previous
    local bounded = Number(size[1]) and Number(size[2]) and size[1] > 0 and size[2] > 0
    for name, pos in pairs(update) do
        if type(name) == 'string' and (type(pos) == 'table' or type(pos) == 'userdata') then
            local ok, copy = pcall(function() return {pos[1], pos[2], pos[3]} end)
            if ok and IsPosition(copy) and (not bounded or InMap(copy, size[1], size[2])) then
                local old = current and current[name]
                if not old or old[1] ~= copy[1] or old[2] ~= copy[2] or old[3] ~= copy[3] then
                    if not current or current == previous then
                        current = {}
                        for k, v in pairs(previous or {}) do current[k] = v end
                    end
                    current[name] = copy
                end
            end
        end
    end
    return current
end

function ResolveStarts(starts, opening, sourcesOnly)
    local scenario = SessionGetScenarioInfo()
    local options, size = scenario.Options or {}, scenario.size or {}
    local width, height = size[1], size[2]
    if not Number(width) or not Number(height) or width <= 0 or height <= 0 then return {}, {} end
    local positions = {}
    if not hidden[options.TeamSpawn] then
        local ok, named = pcall(Positions, scenario, options.TeamSpawn, starts)
        if ok and named then
            for name, pos in pairs(named) do
                if InMap(pos, width, height) then
                    positions[name] = LocatedAt(pos, revealed[options.TeamSpawn] and 'revealed' or 'named-marker')
                end
            end
        elseif not ok then
            WARN('[ClaretCinema] Start markers: ' .. tostring(named))
        end
    end
    for name, pos in pairs(opening or {}) do
        if not positions[name] and InMap(pos, width, height) then
            positions[name] = LocatedAt(pos, pos.source or 'opening-observation')
        end
    end
    if not sourcesOnly then
        local ok, message = pcall(ReadCommanders, positions, UnitData)
        if not ok then WARN('[ClaretCinema] Commander positions: ' .. tostring(message)) end
    end
    local missing = {}
    for id, army in pairs(GetArmiesTable().armiesTable) do
        if army.human and not army.civilian and army.name and not InMap(positions[army.name], width, height) then
            table.insert(missing, {id = id, name = army.name})
        end
    end
    table.sort(missing, function(a, b) return a.id < b.id end)
    return positions, missing
end

-- FAF 3841 unit IDs use an eight-bit source above the 20-bit serial. Each
-- source starts issuing serials at zero. Try the early serials across sources;
-- the source is not an army ID, so always read the owner from the unit.
function SearchCommanders(positions, missing, done, opening, refresh)
    local size = SessionGetScenarioInfo().size
    local width, height = size[1], size[2]
    local pending = {}
    for _, player in ipairs(missing) do pending[player.id] = player.name end
    local found, wanted, probes = 0, table.getn(missing), 0
    local cancelled = false
    local function ProbeSerial(serial)
        if refresh then
            refresh(pending)
            if not next(pending) then return end
        end
        for source = 0, 255 do
            probes = probes + 1
            local unit = GetUnitById(source * 1048576 + serial)
            if unit then
                local army = unit:GetArmy()
                local name = pending[army]
                if name and not unit:IsDead() and unit:IsInCategory('COMMAND') then
                    local pos = unit:GetPosition()
                    if InMap(pos, width, height) then
                        positions[name] = LocatedAt(pos, opening and 'opening-observation' or 'current-acu')
                        pending[army] = nil
                        found = found + 1
                        if not next(pending) then return end
                    end
                end
            end
        end
    end
    ForkThread(function()
        for probe = 0, 31 do
            WaitFrames(1)
            if cancelled or opening and GetGameTimeSeconds() > openingSeconds then break end
            local serial = probe
            if opening then
                -- On the first UI frames the usual serial-zero ACUs may not be visible yet.
                serial = math.mod(probe, 2) == 0 and 0 or (probe + 1) / 2
            end
            local ok, message = pcall(ProbeSerial, serial)
            if not ok then
                WARN('[ClaretCinema] Commander search: ' .. tostring(message))
                break
            end
            if not next(pending) then break end
        end
        if not cancelled then
            LOG(string.format('[ClaretCinema] %s: %d/%d via commander lookup (%d probes)',
                opening and 'Opening starts' or 'Commander search', found, wanted, probes))
        end
        done(not cancelled)
    end)
    return function() cancelled = true end
end

function CaptureOpeningStarts(starts)
    if GetGameTimeSeconds() > openingSeconds then return end
    local positions, missing = ResolveStarts(starts, nil, true)
    if not missing[1] then return positions end

    local ok, markers = pcall(MapMarkers, SessionGetScenarioInfo())
    local function SnapToMarkers(complete)
        if not complete or not ok or not markers then return end
        for _, player in ipairs(missing) do
            local pos = positions[player.name]
            if pos then
                local nearby
                for _, marker in pairs(markers) do
                    if IsPosition(marker) then
                        local x, z = marker[1] - pos[1], marker[3] - pos[3]
                        if x * x + z * z <= 36 then
                            if nearby then nearby = nil; break end
                            nearby = marker
                        end
                    end
                end
                if nearby then positions[player.name] = LocatedAt(nearby, 'opening-marker') end
            end
        end
    end
    return positions, SearchCommanders(positions, missing, SnapToMarkers, true)
end

local function Teams(positions, options, width, height)
    local ids, teams = {}, {}
    local armies = GetArmiesTable().armiesTable
    for id, army in pairs(armies) do
        if army.human and not army.civilian then table.insert(ids, id) end
    end
    table.sort(ids)
    if not ids[1] then return nil end
    for _, id in ipairs(ids) do
        local army = armies[id]
        local pos = positions[army.name]
        local nick = Text(army.nickname)
        if not InMap(pos, width, height) then pos = nil end
        if not nick then return nil end
        local group
        for _, team in ipairs(teams) do
            if IsAlly(team[1].id, id) then group = team; break end
        end
        if not group then group = {}; table.insert(teams, group) end
        local rating = type(options.Ratings) == 'table' and options.Ratings[army.nickname]
        local clan = type(options.ClanTags) == 'table' and Text(options.ClanTags[army.nickname])
        table.insert(group, {
            id = id, nick = nick, clan = clan or nil, color = army.color, faction = army.faction,
            rating = Number(rating) and math.floor(rating + 0.5) or nil,
            x = pos and pos[1], y = pos and pos[2], z = pos and pos[3],
            positionSource = pos and (pos.source or 'current-acu'),
            knownStart = pos and (pos.source == 'revealed' or pos.source == 'named-marker') or false,
        })
    end
    return teams
end

local function Nearest(team, last)
    if not last then return 1 end
    local closest, distance = 1, 1e20
    for index, player in ipairs(team) do
        local dx, dz = player.x - last.x, player.z - last.z
        local squared = dx * dx + dz * dz
        if squared < distance then closest, distance = index, squared end
    end
    return closest
end

local exactToleranceSquared = 4

local function SymmetryTolerance(rosters, count)
    local closest = 1e40
    for _, team in ipairs(rosters) do
        for i = 1, count - 1 do
            for j = i + 1, count do
                local x, z = team[i].x - team[j].x, team[i].z - team[j].z
                closest = math.min(closest, x * x + z * z)
            end
        end
    end
    -- Allow small marker offsets, within one tenth of the closest allied start spacing.
    return math.max(exactToleranceSquared, closest * 0.01)
end

local function MatchOpponents(left, right, counterpart, tolerance)
    local matched, ordered = {}, {}
    local errorSquared = 0
    for _, player in ipairs(left) do
        local expectedX, expectedZ = counterpart(player)
        local opponent
        for _, candidate in ipairs(right) do
            local x = candidate.x - expectedX
            local z = candidate.z - expectedZ
            local distance = x * x + z * z
            if distance <= tolerance then
                if opponent or matched[candidate.id] then return nil end
                opponent = candidate
                errorSquared = math.max(errorSquared, distance)
            end
        end
        if not opponent then return nil end
        matched[opponent.id] = true
        table.insert(ordered, opponent)
    end
    return ordered, errorSquared
end

local function OrderMatchup(rosters)
    local count = table.getn(rosters[1])
    if count < 2 or count ~= table.getn(rosters[2]) then return end

    local dx, dz, sumX, sumZ = 0, 0, 0, 0
    for row = 1, count do
        local left, right = rosters[1][row], rosters[2][row]
        if not left.knownStart or not right.knownStart then return end
        dx = dx + (right.x - left.x)
        dz = dz + (right.z - left.z)
        sumX, sumZ = sumX + left.x + right.x, sumZ + left.z + right.z
    end
    if dx == 0 and dz == 0 then return end

    -- Sort both teams along the front, perpendicular to the line between their centers.
    local laneX, laneZ = -dz, dx
    local dominant = math.abs(laneX) >= math.abs(laneZ) and laneX or laneZ
    if dominant < 0 then laneX, laneZ = -laneX, -laneZ end
    local lanes = {}
    for _, roster in ipairs(rosters) do
        for _, player in ipairs(roster) do
            lanes[player.id] = player.x * laneX + player.z * laneZ
        end
    end
    local function AlongFront(a, b)
        if lanes[a.id] == lanes[b.id] then return a.id < b.id end
        return lanes[a.id] < lanes[b.id]
    end
    for _, roster in ipairs(rosters) do table.sort(roster, AlongFront) end

    -- Check full-position matches independently of row order, including starts on the same lane.
    local centerX2, centerZ2 = sumX / count, sumZ / count
    local separationSquared = dx * dx + dz * dz
    local function Reflect(player)
        local across = ((2 * player.x - centerX2) * dx + (2 * player.z - centerZ2) * dz) / separationSquared
        return player.x - across * dx, player.z - across * dz
    end
    local function Rotate(player)
        return centerX2 - player.x, centerZ2 - player.z
    end
    local tolerance = SymmetryTolerance(rosters, count)
    local reflected, reflectionError = MatchOpponents(rosters[1], rosters[2], Reflect, tolerance)
    local rotated, rotationError = MatchOpponents(rosters[1], rosters[2], Rotate, tolerance)
    if rotated and (not reflected or rotationError + exactToleranceSquared < reflectionError) then
        rosters[2] = rotated
        return 'half-turn'
    end
    if reflected then
        rosters[2] = reflected
        return 'reflection'
    end
end

local function ReadHeight(fn, x, z)
    if type(fn) ~= 'function' then return nil end
    local ok, height = pcall(fn, x, z)
    return ok and Number(height) and height or nil
end

local function HeightSampler(width, height)
    local _, terrain = pcall(function() return GetTerrainHeight end)
    local _, surface = pcall(function() return GetSurfaceHeight end)
    return function(x, z)
        if x < 0 or x > width or z < 0 or z > height then return nil end
        local ground, water = ReadHeight(terrain, x, z), ReadHeight(surface, x, z)
        return ground and water and math.max(ground, water) or ground or water
    end
end

local function SampleClearance(sample, start, target, angle)
    local a, b = start.Focus, target.Focus
    local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
    local distance = math.sqrt(dx * dx + dz * dz)
    local count = math.min(32, math.max(12, math.ceil(distance / 16)))
    local riser, high, unknown, heights = 0, 0, false, {}
    for i = 0, count do
        local t = i / count
        local x, y, z = a.x + dx * t, a.y + dy * t, a.z + dz * t
        local h = sample(x, z)
        if h then
            local rise = h - y
            heights[i + 1] = math.max(-24, math.min(24, rise))
            high = math.max(high, rise)
        else heights[i + 1], unknown = 0, true end

        local heading = start.Heading + angle * t
        local pitch = start.Pitch + (target.Pitch - start.Pitch) * t
        -- Approximate the foreground footprint using the engine eye formula
        -- at stock FOV, capped to nearby terrain. This is a risk probe, not
        -- a replacement for the engine's full terrain/water intersection.
        local eye = math.max(12, math.min(56,
            (start.Zoom + (target.Zoom - start.Zoom) * t) * 0.60 * math.abs(math.cos(pitch))))
        local sin, cos = math.sin(heading), math.cos(heading)
        for _, offset in ipairs({-0.8, -0.4, 0.4, 0.8}) do
            local ray = eye * offset
            local foreground = sample(x + sin * ray, z + cos * ray)
            if foreground then
                riser = math.max(riser, foreground - (h or y) - math.abs(ray) * 0.40)
            else unknown = true end
        end
    end
    local risk = math.max(high, riser)
    if risk <= 2 and not unknown then return nil end
    return {
        pitch = (risk > 2 and 89 or 72) * math.pi / 180,
        zoom = math.max(unknown and 18 or 0, math.min(70, 18 + risk)),
        ground = function(t)
            local pos = t * count
            local floor = math.floor(pos)
            local frac = pos - floor
            local low, high = heights[floor + 1], heights[floor + 2] or heights[floor + 1]
            local smooth = frac * frac * (3 - 2 * frac)
            return low + (high - low) * smooth
        end,
    }
end

-- Alternate close, high and three-quarter views. Roll the framing once per
-- subject, never per frame. The final map view is not a player shot.
local shots = {{-0.38, 45, 80}, {0.28, 68, 94}, {-0.06, 55, 86}}
local function Compose(player, ordinal, width, height, minimum, maximum, terrain, jitter)
    local x, y, z = player.x, player.y, player.z
    local dx, dz = width / 2 - x, height / 2 - z
    local shot = shots[math.mod(ordinal - 1, table.getn(shots)) + 1]
    local edge = math.min(x, width - x, z, height - z)
    local inward = (dx == 0 and dz == 0) and math.pi or math.atan2(dx, dz)
    local heading = inward + (shot[1] + jitter(0.4)) * math.min(1, edge / 36)
    local pitch = shot[2] + jitter(5)
    local zoom = shot[3] + jitter(4)
    local unknown, steep = false, false
    local ground = terrain(x, z) or y
    -- Sample the whole arc used during the hold, not just its initial angle.
    for _, turn in ipairs({-0.26, 0, 0.26}) do
        local sin, cos = math.sin(heading + turn), math.cos(heading + turn)
        for _, distance in ipairs({8, 16, 28, 40}) do
            local h = terrain(x - sin * distance, z - cos * distance)
            if not h then unknown = true
            elseif h - ground > distance * 0.55 then steep = true end
        end
    end
    -- Missing UI height queries are not evidence of a cliff at every spawn.
    if unknown then pitch = pitch + 7 end
    pitch = math.max(pitch, 88 - edge, steep and 84 or 0)
    return {Focus = {x = x, y = y, z = z}, Heading = heading, Pitch = pitch * math.pi / 180,
        Zoom = math.max(minimum, math.min(zoom, maximum))}
end

local function Hold(shot, minimum, maximum, jitter)
    local direction = jitter(1) < 0 and -1 or 1
    local arc = direction * (0.21 + jitter(0.045))
    local speed = 0.14 + jitter(0.025)
    local tilt = math.min(0.038, math.pi / 2 - shot.Pitch)
    local zoom = math.min(shot.Zoom * 0.05, shot.Zoom - minimum, maximum - shot.Zoom)
    local pose = {Focus = shot.Focus}
    return function(elapsed)
        -- Ease in from rest. Keep the spawn centred and use absolute time so
        -- the camera never walks away, even on an indefinitely long pause.
        local t = speed * (elapsed - 1 + math.exp(-elapsed))
        pose.Heading = shot.Heading + arc * math.sin(t)
        pose.Pitch = shot.Pitch + tilt * (1 - math.cos(t * 0.81)) * 0.5
        pose.Zoom = shot.Zoom - zoom * math.sin(t * 0.69)
        return pose
    end
end

function Build(positions, camera, getCardScale, classicVS, layout, showSpawnCards, mirrorSecondTeam)
    local scenario = SessionGetScenarioInfo()
    local options = scenario.Options or {}
    local size = scenario.size or {}
    local width, height = size[1], size[2]
    if not Number(width) or not Number(height) or width <= 0 or height <= 0 then return nil end
    local teams = Teams(positions, options, width, height)
    if not teams then return nil end
    local minimum, maximum = camera:GetMinZoom(), camera:GetMaxZoom()
    if not Number(minimum) or not Number(maximum) or maximum <= minimum then return nil, 'cinema.camera_unavailable' end
    local terrain = HeightSampler(width, height)
    -- A local seed per presentation; no global RNG writes or in-flight noise.
    local seed = math.mod(math.floor(GetSystemTimeSeconds() * 1000), 65521)
    local function Jitter(limit)
        seed = math.mod(seed * 25173 + 13849, 65521)
        return limit * (seed / 32760 - 1)
    end
    local overview = {Focus = {x = width / 2, y = 0, z = height / 2},
        Heading = math.pi, Pitch = math.rad(82), Zoom = maximum}
    local route, players, rosters, visitedByTeam, last = {}, {}, {}, {}, nil
    local first = math.floor((Jitter(1) + 1) * 0.5 * table.getn(shots))
    for number, team in ipairs(teams) do
        local targets, unvisited = {}, {}
        for _, player in ipairs(team) do
            if player.x then table.insert(targets, player)
            else table.insert(unvisited, player) end
        end
        local visited = {}
        visitedByTeam[number] = visited
        local roster = {}
        rosters[number] = roster
        while targets[1] do
            local player = table.remove(targets, Nearest(targets, last))
            player.team = number
            table.insert(roster, player)
            table.insert(visited, player)
            table.insert(players, player)
            table.insert(route, Compose(player, first + table.getn(players), width, height, minimum, maximum, terrain, Jitter))
            last = player
        end
        for _, player in ipairs(unvisited) do table.insert(roster, player) end
    end
    if not route[1] then return nil, 'cinema.caster_no_commanders' end
    local matchupOrder
    if table.getn(rosters) == 2 then
        local allKnown = true
        for _, team in ipairs(rosters) do
            for _, player in ipairs(team) do
                if not player.knownStart then allKnown = false end
            end
        end
        if allKnown then matchupOrder = OrderMatchup(rosters) end
        if not allKnown then
            -- Every participant stays in the roster. A moved ACU or an early
            -- observation is a camera target, not evidence of lane pairing.
            matchupOrder = 'unpaired'
        elseif not matchupOrder then
            matchupOrder = 'fallback'
            if mirrorSecondTeam ~= false then
                matchupOrder = 'mirrored fallback'
                local right = rosters[2]
                local count = table.getn(right)
                for i = 1, math.floor(count / 2) do
                    local j = count + 1 - i
                    right[i], right[j] = right[j], right[i]
                end
            end
        end
    end
    -- Leave the terrain in perspective when the caster dismisses the VS panel.
    table.insert(route, overview)
    local show = {points = route, maximum = maximum, transferZoom = minimum + (maximum - minimum) * 0.5,
        matchupOrder = matchupOrder, finalOverview = true}
    function show.IsTeamTransfer(nextIndex)
        local previous, upcoming = players[nextIndex - 1], players[nextIndex]
        return previous and upcoming and previous.team ~= upcoming.team
    end
    function show.Clearance(start, target, angle)
        return SampleClearance(terrain, start, target, angle)
    end
    local card, teamCard
    local function Size(kind) return getCardScale and getCardScale(kind) or 100 end
    local function HideTeam()
        if teamCard then teamCard.Destroy(); teamCard = nil end
    end
    -- Called only after the outgoing player's personal card has finished fading.
    function show.Depart(nextIndex)
        local player = players[nextIndex - 1]
        if not player then return end
        local anchor = card.defaultLeft
        card.Destroy()
        card = nil
        if not teamCard then
            teamCard = import('/mods/ClaretCinema/modules/CasterCard.lua').Team(GetFrame(0), player.team,
                visitedByTeam[player.team], anchor, Size('team'), layout and layout.team)
        end
        teamCard.Add(player)
        local upcoming = players[nextIndex]
        if not upcoming or upcoming.team ~= player.team then
            return function(progress)
                if teamCard.Depart(progress) then HideTeam(); return true end
            end
        end
    end
    function show.Arrive(index)
        card = import('/mods/ClaretCinema/modules/CasterCard.lua').Create(GetFrame(0), players[index], index,
            table.getn(players), Size('player'), layout and layout.player)
        if teamCard then teamCard.Align(card) end
        return Hold(route[index], minimum, maximum, Jitter)
    end
    function show.Matchup()
        card = import('/mods/ClaretCinema/modules/CasterCard.lua').Matchup(
            GetFrame(0), rosters, Size('matchup'), classicVS, showSpawnCards)
    end
    function show.Leave()
        if card then return card.Fade() end
    end
    function show.Clear()
        HideTeam()
        if card then card.Destroy(); card = nil end
    end
    return show
end
