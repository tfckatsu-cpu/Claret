-- The simulation reports cumulative XP, not progress within a single level.
local MAX_LEVEL = 5
local ICON_SIZE = 12
local ICON_STEP = 15
local TEXTURES = {
    aeon = '/mods/ClaretUI/textures/acu/vet-aeon.png',
    cybran = '/mods/ClaretUI/textures/acu/vet-cybran.png',
    seraphim = '/mods/ClaretUI/textures/acu/vet-seraphim.png',
    uef = '/mods/ClaretUI/textures/acu/vet-uef.png',
}

StripHeight = 14
CompactHeight = 3
local function IsFinite(value)
    -- LuaPlus has no math.huge. Non-finite values do not subtract to zero.
    return type(value) == 'number' and value - value == 0
end

function CreateCompact(panel, track, Layout, Theme, above, gap)
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local Group = import('/lua/maui/group.lua').Group
    local bar, segments
    local lastLevel, lastProgress, lastScale

    local function PositionSegment(segment, left, width, height)
        segment.Left:Set(function() return bar.Left() + left end)
        segment.Top:Set(function() return bar.Top() end)
        segment.Width:Set(width)
        segment.Height:Set(height)
    end

    return function(level, progress, scale)
        if level == nil then
            if bar then
                bar:Hide()
                bar:Destroy()
                bar, segments = nil, nil
                lastLevel, lastProgress, lastScale = nil, nil, nil
            end
            return
        end
        if not bar then
            bar = Group(panel)
            bar:DisableHitTest()
            bar.Depth:Set(function() return above.Depth() + 1 end)
            segments = {}
            for index = 1, MAX_LEVEL do
                local segment = Bitmap(bar)
                segment:SetSolidColor(Theme.Colors.raised)
                segment:DisableHitTest()
                segment.Depth:Set(function() return bar.Depth() + 1 end)

                local fill = Bitmap(segment)
                fill:SetSolidColor(Theme.Colors.warning)
                fill:DisableHitTest()
                fill.Depth:Set(function() return bar.Depth() + 2 end)
                segments[index] = { track = segment, fill = fill }
            end
        end
        local resized = scale ~= lastScale
        if resized then
            local width = track.Width()
            local height = math.max(1, Layout:ScaleNumber(CompactHeight * scale))
            local segmentGap = math.max(1, Layout:ScaleNumber(gap * scale))
            local available = width - segmentGap * (MAX_LEVEL - 1)
            Layout(bar):AtLeftTopIn(track, 0, -(CompactHeight + gap) * scale)
            bar.Width:Set(width)
            bar.Height:Set(height)
            for index, item in ipairs(segments) do
                local start = math.floor(available * (index - 1) / MAX_LEVEL)
                local finish = math.floor(available * index / MAX_LEVEL)
                PositionSegment(item.track, start + (index - 1) * segmentGap, finish - start, height)
                Layout(item.fill):AtLeftTopIn(item.track, 0, 0)
                item.fill.Height:Set(height)
            end
        end
        if resized or level ~= lastLevel or progress ~= lastProgress then
            for index, item in ipairs(segments) do
                local segment, fill = item.track, item.fill
                local fraction = index <= level and 1 or (index == level + 1 and progress or 0)
                if fraction > 0 then
                    fill.Width:Set(math.max(1, math.floor(segment.Width() * fraction)))
                    fill:Show()
                else
                    fill.Width:Set(0)
                    fill:Hide()
                end
            end
        end
        lastLevel, lastProgress, lastScale = level, progress, scale
    end
end

local function ReadStats(unit)
    local bp = unit:GetBlueprint()
    if not bp or not bp.VetEnabled or type(bp.VetThresholds) ~= 'table' then return end
    local level = unit:GetStat('VetLevel', 0).Value
    if not IsFinite(level) or level < 0 then return end
    level = math.floor(level)
    local faction = bp.General and bp.General.FactionName
    local texture = type(faction) == 'string' and TEXTURES[string.lower(faction)] or nil
    if level >= MAX_LEVEL then return MAX_LEVEL, 1, texture end

    local thresholds = bp.VetThresholds
    local startXp = level == 0 and 0 or thresholds[level]
    local endXp = thresholds[level + 1]
    local xp = unit:GetStat('VetExperience', 0).Value
    if not IsFinite(startXp) or not IsFinite(endXp) or endXp <= startXp or not IsFinite(xp) then return end
    return level, math.max(0, math.min(1, (xp - startXp) / (endXp - startXp))), texture
end

function Read(unit)
    -- Missing vet data must not interrupt the health panel's refresh.
    local ok, level, progress, texture = pcall(ReadStats, unit)
    if ok then return level, progress, texture end
end

function Create(panel, track, Layout, Theme, above)
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local bar, fill, badge
    local icons = {}
    local lastLevel, lastProgress, lastScale, lastTexture
    return function(level, progress, scale, texture)
        if level == nil then
            if bar ~= nil then
                fill:Hide()
                badge:Hide()
                for _, icon in ipairs(icons) do icon:Hide() end
                bar:Hide()
                bar:Destroy()
                bar, fill, badge = nil, nil, nil
                icons = {}
                lastLevel, lastProgress, lastScale, lastTexture = nil, nil, nil, nil
            end
            return
        end
        if bar == nil then
            local UI = import('/lua/ui/uiutil.lua')
            bar = Bitmap(panel)
            bar:SetSolidColor(Theme.Colors.scrim)
            bar:DisableHitTest()
            bar.Depth:Set(function() return above.Depth() + 1 end)
            -- Bitmap.Width normally comes from the texture, not its anchors.
            -- The track's edges are already in screen pixels.
            bar.Width:Set(function() return track.Width() end)
            fill = Bitmap(bar)
            fill:SetSolidColor(Theme.Colors.warning)
            fill:DisableHitTest()
            fill.Depth:Set(function() return bar.Depth() + 1 end)
            badge = UI.CreateText(bar, '', Theme.Metrics.caption, Theme.Fonts.body)
            badge:SetColor(Theme.Colors.text)
            badge:SetDropShadow(true)
            badge:DisableHitTest()
            badge.Depth:Set(function() return fill.Depth() + 1 end)
        end
        if scale ~= lastScale then
            Layout(bar):AtLeftTopIn(track, 0, -StripHeight * scale):Height(StripHeight * scale)
            Layout(fill):AtLeftTopIn(bar, 0, 0):Height(StripHeight * scale)
            Layout(badge):AtCenterIn(bar)
            badge:SetFont(Theme.Fonts.body, Theme.Metrics.label * scale)
        end
        if progress ~= lastProgress then
            if progress > 0 then
                fill.Width:Set(function() return math.max(1, math.floor(bar.Width() * progress)) end)
                fill:Show()
            else
                fill:Hide()
            end
        end
        if level ~= lastLevel or scale ~= lastScale or texture ~= lastTexture then
            if texture then
                badge:Hide()
                for index = 1, level do
                    local icon = icons[index]
                    if icon == nil then
                        icon = Bitmap(bar)
                        icon:DisableHitTest()
                        icon.Depth:Set(function() return fill.Depth() + 1 end)
                        icons[index] = icon
                    end
                    if icon.vetTexture ~= texture then
                        icon:SetTexture(texture)
                        icon.vetTexture = texture
                    end
                    local offset = (index - (level + 1) / 2) * ICON_STEP * scale
                    Layout(icon):Width(ICON_SIZE * scale):Height(ICON_SIZE * scale):AtCenterIn(bar, 0, offset)
                    icon:Show()
                end
            else
                badge:SetText(tostring(level))
                badge:Show()
            end
            for index = (texture and level or 0) + 1, table.getn(icons) do
                icons[index]:Hide()
            end
        end
        if lastLevel == nil then bar:Show() end
        lastLevel, lastProgress, lastScale, lastTexture = level, progress, scale, texture
    end
end
