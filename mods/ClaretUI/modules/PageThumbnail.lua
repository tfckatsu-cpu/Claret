-- One passive, page-owned sample. The menu supplies change notifications.
local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local C, M = Theme.Colors, Theme.Metrics
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local UI = import('/lua/ui/uiutil.lua')
local Helpers = import('/lua/maui/layouthelpers.lua')
local Scenes = import('/mods/ClaretUI/modules/ThumbnailScenes.lua')

local WIDTH, HEIGHT = M.corePanelWidth, M.coreRowStep * 4
local MARGIN = M.panelGap
local INSET = M.panelRadius

-- Core places the inline host 24 units inside the shell and 100 below its top.
-- Keep the example outside the visible column even when the panel is dragged.
local function Frame(page, host, scale, detailHeight)
    local screen = GetFrame(0)
    local s = scale
    local panelHeight = detailHeight + 124
    if screen.Height() < (panelHeight + 2 * (HEIGHT + MARGIN)) * scale then
        -- On tall pages reserve a fit on at least the wider side.
        local free = (screen.Width() - host.Width()) / 2 - (M.padding + MARGIN) * scale
        s = math.min(scale, math.max(1, free - 2) / WIDTH)
    end
    local L = ReUI.UI.FloorLayouter(s)
    local gap = math.floor((M.padding + MARGIN) * scale)
    local top = math.floor(100 * scale)
    local bottom = math.floor((detailHeight + M.padding + MARGIN) * scale)
    local box = Bitmap(page)
    box:DisableHitTest()
    box.Depth:Set(function() return page.Depth() + 1 end)
    L(box):Width(WIDTH):Height(HEIGHT)
    local function Position()
        local x, y = host.Right() + gap, host.Top() - top
        local last = screen.Right() - box.Width()
        if x > last then
            local under = host.Top() + bottom
            local above = y - box.Height() - math.floor(MARGIN * scale)
            if under + box.Height() <= screen.Bottom() and page.Left() <= last then
                x, y = page.Left(), under
            elseif above >= screen.Top() then
                x, y = host.Right() + math.floor(M.padding * scale) - box.Width(), above
            else
                x = host.Left() - gap - box.Width()
            end
        end
        return math.max(screen.Left(), math.min(last, x)),
            math.max(screen.Top(), math.min(screen.Bottom() - box.Height(), y))
    end
    box.Left:Set(function() local x = Position(); return x end)
    box.Top:Set(function() local _, y = Position(); return y end)
    Theme.RoundedPanel(box, L, WIDTH, HEIGHT, C.canvas, C.border, true)
    local map = Bitmap(box)
    map:DisableHitTest()
    map.Depth:Set(function() return box.Depth() + 3 end)
    L(map):AtLeftTopIn(box, INSET, INSET):Width(WIDTH - 2 * INSET):Height(HEIGHT - 2 * INSET)
    map:SetTexture('/mods/ClaretUI/textures/preview/valley.png', 0)
    return box, L, s / Helpers.GetPixelScaleFactor()
end

-- Reuse controls during slider drags. Keep solid fills separate because
-- SetSolidColor overwrites a bitmap texture.
local function Canvas(box, L, ratio, T)
    local d = { T = T }
    local fills, images, labels = {}, {}, {}
    local nf, ni, nt
    local function Part(pool, index, z)
        local item = pool[index]
        if not item then
            local c = Bitmap(box)
            c:DisableHitTest()
            item = { control = c }
            pool[index] = item
        end
        local c = item.control
        if item.z ~= z then
            c.Depth:Set(function() return box.Depth() + z end)
            item.z = z
        end
        return c, item
    end

    function d.rect(x, y, w, h, color, alpha, z)
        nf = nf + 1
        local c = Part(fills, nf, z or 4)
        L(c):AtLeftTopIn(box, x, y)
        c.Width:Set(math.max(1, L:ScaleNumber(w)))
        c.Height:Set(math.max(1, L:ScaleNumber(h)))
        c:SetSolidColor(color)
        c:SetAlpha(alpha or 1)
        c:Show()
    end

    function d.image(path, x, y, w, h, tint, alpha, z, uv)
        ni = ni + 1
        local c, item = Part(images, ni, z or 6)
        L(c):AtLeftTopIn(box, x - w / 2, y - h / 2):Width(w):Height(h)
        if item.path ~= path then
            c:SetTexture(path, 0)
            item.path = path
            if item.tint then item.tint = false end
        end
        local color = tint or C.hudValue
        if (tint or item.tint ~= nil) and item.tint ~= color and c.SetColorMask then
            c:SetColorMask(color)
            item.tint = color
        end
        if uv then
            c:SetUV(uv.u0, uv.v0, uv.u1, uv.v1)
        elseif item.cropped then
            c:SetUV(0, 0, 1, 1)
        end
        item.cropped = uv ~= nil
        c:SetAlpha(alpha or 1)
        c:Show()
        return c
    end

    function d.label(value, x, y, width, size, color, leftAligned, fontFace)
        fontFace = fontFace or Theme.Fonts.heading
        nt = nt + 1
        local font = size * ratio
        local item = labels[nt]
        if not item then
            local c = UI.CreateText(box, '', font, fontFace, true)
            c:DisableHitTest()
            c.Depth:Set(function() return box.Depth() + 9 end)
            item = { control = c }
            labels[nt] = item
        end
        local c = item.control
        local limit = L:ScaleNumber(width)
        if value ~= item.text or item.font ~= font or item.fontFace ~= fontFace or item.width ~= limit then
            c:SetText(value)
            c:SetFont(fontFace, font)
            local length = c:GetStringAdvance(value)
            if length > limit then c:SetFont(fontFace, math.max(1, font * limit / length)) end
            item.text, item.font, item.fontFace, item.width = value, font, fontFace, limit
        end
        c:SetColor(color or C.text)
        local cx, cy = L:ScaleNumber(x), L:ScaleNumber(y)
        c.Left:Set(function() return box.Left() + cx - (leftAligned and 0 or math.floor(c.Width() / 2)) end)
        c.Top:Set(function() return box.Top() + cy - math.floor(c.Height() / 2) end)
        c:Show()
    end

    -- Only the moving highlight needs a frame callback. The underlying
    -- route and all other pages are static between option changes.
    local motion
    function d.flow(pulse, route)
        if not motion then
            local previous = box.OnFrame
            local phase = 0
            box.OnFrame = function(self, delta)
                if previous then previous(self, delta) end
                if not motion then return end
                phase = math.mod(phase + delta * 1.4, table.getn(motion.route) - 1)
                local leg = math.floor(phase)
                local a, b = motion.route[leg+1], motion.route[leg+2]
                local t = phase - leg
                L(motion.pulse):AtLeftTopIn(box, a[1] + t*(b[1]-a[1]) - 9, a[2] + t*(b[2]-a[2]) - 9)
            end
            motion = { previous = previous }
        end
        motion.pulse, motion.route = pulse, route
        box:SetNeedsFrameUpdate(true)
    end

    function d.stop()
        if motion then
            box:SetNeedsFrameUpdate(false)
            box.OnFrame = motion.previous
            motion = nil
        end
    end

    function d.begin()
        nf, ni, nt = 0, 0, 0
    end

    function d.finish()
        for i = nf + 1, table.getn(fills) do fills[i].control:Hide() end
        for i = ni + 1, table.getn(images) do images[i].control:Hide() end
        for i = nt + 1, table.getn(labels) do labels[i].control:Hide() end
    end
    return d
end

function Create(page, host, scale, detailHeight, group, options, core, T)
    local box, L, ratio = Frame(page, host, scale, detailHeight)
    local d = Canvas(box, L, ratio, T)
    local draw = Scenes.Pages[group.labelKey]
    local destroy = box.OnDestroy
    box.OnDestroy = function(self)
        d.stop()
        if destroy then destroy(self) end
    end
    return function(hidden, focus)
        d.stop()
        if hidden then box:Hide(); return end
        box:Show()
        d.begin()
        local enabled, note = draw(d, options, core, focus)
        d.rect(16, 16, 2, 14, C.accentText, 1, 8)
        d.label(T('claretui.preview.name'), 52, 23, 60, M.label)
        if enabled == false then
            d.label(T('claretui.preview.off'), 386, 23, 60, M.label, C.accentText)
        end
        if note then d.label(note, 216, 166, 364, M.label) end
        d.finish()
    end
end
