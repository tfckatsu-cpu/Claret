-- The simulation reports cumulative XP, not progress within a single level.
local MAX_LEVEL = 5
local TEXTURES = {
    aeon = '/mods/ClaretUI/textures/acu/vet-aeon.png',
    cybran = '/mods/ClaretUI/textures/acu/vet-cybran.png',
    seraphim = '/mods/ClaretUI/textures/acu/vet-seraphim.png',
    uef = '/mods/ClaretUI/textures/acu/vet-uef.png',
}

-- Logical dimensions shared by the live HUD and the settings example.
StripHeight = 18
Strip = { icon = 14, step = 16, dim = 0.32, left = 86, right = 36, height = 3 }

function ProgressText(level, progress)
    if level >= MAX_LEVEL then return 'MAX' end
    return tostring(math.floor(progress * 100 + 0.00001)) .. '%'
end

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
    local UI = import('/lua/ui/uiutil.lua')
    local bar, trough, fill, badge, percent, icons
    local lastLevel, lastProgress, lastScale, lastTexture

    local function Layer(item, depth)
        item:DisableHitTest()
        item.Depth:Set(function() return bar.Depth() + depth end)
        return item
    end

    local function Caption()
        local text = Layer(UI.CreateText(bar, '', Theme.Metrics.caption, Theme.Fonts.body), 2)
        text:SetColor(Theme.Colors.text)
        text:SetDropShadow(true)
        text.Top:Set(function() return bar.Top() + math.floor((bar.Height() - text.Height()) / 2) end)
        return text
    end

    return function(level, progress, scale, texture)
        if level == nil then
            if bar then
                bar:Hide()
                bar:Destroy()
                bar, trough, fill, badge, percent, icons = nil, nil, nil, nil, nil, nil
                lastLevel, lastProgress, lastScale, lastTexture = nil, nil, nil, nil
            end
            return
        end
        if not bar then
            bar = import('/lua/maui/group.lua').Group(panel)
            bar:DisableHitTest()
            bar.Depth:Set(function() return above.Depth() + 1 end)
            bar.Width:Set(function() return track.Width() end)
            trough = Layer(Bitmap(bar), 1)
            trough:SetSolidColor(Theme.Colors.raised)
            fill = Layer(Bitmap(bar), 2)
            fill:SetSolidColor(Theme.Colors.hudShield)
            fill.Left:Set(trough.Left)
            fill.Top:Set(trough.Top)
            fill.Height:Set(trough.Height)
            badge, percent = Caption(), Caption()
            badge.Left:Set(bar.Left)
            percent.Left:Set(function() return bar.Left() + bar.Width() - percent.Width() end)
            icons = {}
            for i = 1, MAX_LEVEL do icons[i] = Layer(Bitmap(bar), 2) end
        end
        local resized = scale ~= lastScale
        if resized then
            Layout(bar):AtLeftTopIn(track, 0, -StripHeight * scale):Height(StripHeight * scale)
            Layout(trough):AtLeftTopIn(bar, Strip.left * scale, (StripHeight - Strip.height) * scale / 2)
            trough.Width:Set(math.max(1, bar.Width() - Layout:ScaleNumber((Strip.left + Strip.right) * scale)))
            trough.Height:Set(math.max(1, Layout:ScaleNumber(Strip.height * scale)))
            badge:SetFont(Theme.Fonts.body, Theme.Metrics.label * scale)
            percent:SetFont(Theme.Fonts.body, Theme.Metrics.label * scale)
        end
        if resized or level ~= lastLevel or texture ~= lastTexture then
            if texture then
                badge:Hide()
            else
                badge:SetText(tostring(level) .. '/' .. MAX_LEVEL)
                badge:Show()
            end
            for i, icon in ipairs(icons) do
                if texture and texture ~= lastTexture then icon:SetTexture(texture) end
                if resized or texture ~= lastTexture then
                    Layout(icon):AtLeftTopIn(bar, (i - 1) * Strip.step * scale, (StripHeight - Strip.icon) * scale / 2)
                        :Width(Strip.icon * scale):Height(Strip.icon * scale)
                end
                if texture then
                    icon:SetAlpha(i <= level and 1 or Strip.dim)
                    icon:Show()
                else
                    icon:Hide()
                end
            end
        end
        if resized or level ~= lastLevel or progress ~= lastProgress then
            percent:SetText(ProgressText(level, progress))
            if progress > 0 then
                fill.Width:Set(math.max(1, math.floor(trough.Width() * progress)))
                fill:Show()
            else
                fill.Width:Set(0)
                fill:Hide()
            end
        end
        lastLevel, lastProgress, lastScale, lastTexture = level, progress, scale, texture
    end
end
