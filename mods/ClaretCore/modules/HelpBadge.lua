-- A row-owned help target. The card is created only while the target is hovered.
function Create(row, layout, textScale, spec, info)
    local Theme = import('/mods/ClaretCore/modules/Theme.lua')
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local UI = import('/lua/ui/uiutil.lua')
    local WrapText = import('/lua/maui/text.lua').WrapText
    local C, M = Theme.Colors, Theme.Metrics
    local size, padding, gap = M.helpBadgeSize, M.helpPadding, M.helpLineGap
    local fill = info and C.raised or C.warningSurface
    local edge = info and C.border or C.warningBorder
    local badge = Bitmap(row)
    badge:SetSolidColor(fill)
    badge.Depth:Set(function() return row.Depth() + 1 end)
    layout(badge):AtLeftTopIn(row, spec.x, spec.y):Width(size):Height(size)
    Theme.Outline(badge, layout, size, size, edge, 2)

    local glyph = UI.CreateText(badge, info and 'i' or '!', M.text * textScale, Theme.Fonts.heading)
    glyph:SetColor(info and C.muted or C.warning)
    glyph:DisableHitTest()
    glyph.Depth:Set(function() return badge.Depth() + 2 end)
    layout(glyph):AtCenterIn(badge)

    local popup, hovered, dead = nil, false, false
    local function Close()
        hovered = false
        if popup then
            local old = popup
            popup = nil
            old:Destroy()
        end
        if not dead then badge:SetSolidColor(fill) end
    end

    local function Open()
        local title, body = spec.text()
        local card = Bitmap(badge)
        popup = card
        card:SetSolidColor(C.surface)
        card:DisableHitTest()
        card.Depth:Set(function() return row.Depth() + 60 end)
        local titleText = UI.CreateText(card, '', M.secondaryText * textScale, Theme.Fonts.heading)
        local bodyText = UI.CreateText(card, '', M.secondaryText * textScale, Theme.Fonts.body)
        local width = math.max(1, layout:ScaleNumber(spec.popupWidth - padding * 2))
        local titles = WrapText(title or '', width, function(s) return titleText:GetStringAdvance(s) end)
        local bodies = WrapText(body or '', width, function(s) return bodyText:GetStringAdvance(s) end)
        local titleCount, bodyCount = table.getn(titles), table.getn(bodies)
        local step = M.secondaryText + gap
        local height = padding * 2 + titleCount * step + bodyCount * step
        if titleCount > 0 and bodyCount > 0 then height = height + gap end
        local y = spec.popupY
        if spec.popupBottom then y = math.min(y, spec.popupBottom - height) end
        layout(card):AtLeftTopIn(row, spec.popupX, y):Width(spec.popupWidth):Height(height)
        Theme.Outline(card, layout, spec.popupWidth, height, edge, 2)

        local function Lines(lines, first, font, color, y)
            for i, line in ipairs(lines) do
                local label = i == 1 and first or UI.CreateText(card, '', M.secondaryText * textScale, font)
                label:SetText(line)
                label:SetColor(color)
                label:DisableHitTest()
                label.Depth:Set(function() return card.Depth() + 2 end)
                layout(label):AtLeftTopIn(card, padding, y)
                y = y + step
            end
            if table.getn(lines) == 0 then first:Destroy() end
            return y
        end
        local y = Lines(titles, titleText, Theme.Fonts.heading, C.text, padding)
        if titleCount > 0 and bodyCount > 0 then y = y + gap end
        Lines(bodies, bodyText, Theme.Fonts.body, C.muted, y)
    end

    local function Refresh()
        if hovered and not dead then
            if popup then popup:Destroy(); popup = nil end
            Open()
        end
    end

    local previousEvent = badge.HandleEvent
    badge.HandleEvent = function(self, event)
        if event.Type == 'MouseEnter' then
            if not hovered and not dead then
                hovered = true
                self:SetSolidColor(C.hover)
                Open()
            end
        elseif event.Type == 'MouseExit' then
            Close()
        elseif event.Type == 'ButtonPress' or event.Type == 'ButtonRelease' then
            return true
        end
        if previousEvent then return previousEvent(self, event) end
    end
    local previousHide = badge.OnHide
    badge.OnHide = function(self, hidden)
        if hidden then Close() end
        if previousHide then return previousHide(self, hidden) end
    end
    local previousDestroy = badge.OnDestroy
    badge.OnDestroy = function(self)
        dead, hovered, popup = true, false, nil
        if previousDestroy then previousDestroy(self) end
    end
    return { Close = Close, Refresh = Refresh }
end
