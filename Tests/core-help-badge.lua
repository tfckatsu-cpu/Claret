-- Exercise the real component with deterministic MAUI controls and pixel metrics.
table.getn = table.getn or function(t) return #t end
local controls, imports, wraps = {}, {}, {}
local function variable(value)
    return setmetatable({ value = value, Set = function(self, v) self.value = v end }, {
        __call = function(self)
            if type(self.value) == 'function' then return self.value() end
            return self.value
        end,
    })
end
local function control(parent)
    local c = { parent = parent, children = {}, Left = variable(0), Top = variable(0),
        Width = variable(0), Height = variable(0), Depth = variable(0), hit = true }
    if parent then table.insert(parent.children, c) end
    table.insert(controls, c)
    function c:SetSolidColor(v) self.fill = v end
    function c:SetColor(v) self.color = v end
    function c:SetText(v) self.text = v end
    function c:DisableHitTest() self.hit = false end
    function c:GetStringAdvance(s) return string.len(s) * self.advance end
    function c:HandleEvent(event) self.oldEvent = event.Type; return 'old' end
    function c:OnHide(hidden) self.oldHide = hidden end
    function c:OnDestroy() self.oldDestroy = true end
    function c:Destroy()
        if self.destroyed then return end
        self.destroyed = true
        for _, child in ipairs(self.children) do child:Destroy() end
        self:OnDestroy()
    end
    return c
end
local scale = 0.75
local layout = setmetatable({ ScaleNumber = function(_, n) return math.floor(n * scale) end }, {
    __call = function(_, c)
        local l = {}
        function l:AtLeftTopIn(parent, x, y)
            c.Left:Set(function() return parent.Left() + math.floor(x * scale) end)
            c.Top:Set(function() return parent.Top() + math.floor(y * scale) end)
            return self
        end
        function l:Width(n) c.Width:Set(math.floor(n * scale)); return self end
        function l:Height(n) c.Height:Set(math.floor(n * scale)); return self end
        function l:AtCenterIn(parent)
            c.Left:Set(function() return parent.Left() + (parent.Width() - c.Width()) / 2 end)
            c.Top:Set(function() return parent.Top() + (parent.Height() - c.Height()) / 2 end)
            return self
        end
        return l
    end,
})
local theme = {
    Colors = { warningSurface = 'warnbg', warningBorder = 'warnedge', warning = 'amber', raised = 'raised',
        surface = 'surface', border = 'border', hover = 'hover', text = 'text', muted = 'muted' },
    Metrics = { helpBadgeSize = 24, helpPadding = 12, helpLineGap = 4, text = 16, secondaryText = 14 },
    Fonts = { body = 'body', heading = 'heading' },
}
function theme.Outline(owner, layouter, w, h, color)
    local edge = control(owner)
    edge:DisableHitTest()
    edge.Depth:Set(function() return owner.Depth() + 1 end)
    edge.outline = { w, h, color }
end
local modules = {
    ['/mods/ClaretCore/modules/Theme.lua'] = theme,
    ['/lua/maui/bitmap.lua'] = { Bitmap = control },
    ['/lua/ui/uiutil.lua'] = { CreateText = function(parent, text, size, font)
        local c = control(parent)
        c.text, c.font, c.size, c.advance = text, font, size, font == 'heading' and 6 or 5
        return c
    end },
    ['/lua/maui/text.lua'] = { WrapText = function(text, width, advance)
        table.insert(wraps, { text = text, width = width, measured = advance('abc') })
        local lines, line = {}, ''
        for word in string.gmatch(text, '%S+') do
            local nextLine = line == '' and word or line .. ' ' .. word
            if line ~= '' and advance(nextLine) > width then
                table.insert(lines, line)
                line = word
            else
                line = nextLine
            end
        end
        if line ~= '' then table.insert(lines, line) end
        return lines
    end },
}
local env = setmetatable({ import = function(path)
    imports[path] = (imports[path] or 0) + 1
    assert(modules[path], 'unexpected import: ' .. path)
    return modules[path]
end }, { __index = _G })
assert(loadfile('../mods/ClaretCore/modules/HelpBadge.lua', 't', env))()
assert(not next(imports), 'module load must not import Theme or MAUI')
local row = control()
row.Left:Set(100); row.Top:Set(200); row.Depth:Set(20)
local title, body = 'A lengthy translated heading', 'alpha beta gamma delta epsilon'
local handle = env.Create(row, layout, 0.5, {
    x = 256, y = 8, popupX = 8, popupY = 44, popupWidth = 80,
    text = function() return title, body end,
})
local badge = row.children[1]
assert(imports['/mods/ClaretCore/modules/Theme.lua'] == 1, 'Theme is imported lazily in Create')
assert(badge.Width() == 18 and badge.Left() == 292, 'badge uses logical scaled row geometry')
assert(badge.children[2].text == '!' and badge.children[2].color == 'amber', 'warning glyph is visible')
assert(badge:HandleEvent({ Type = 'ButtonPress' }) == true, 'press is consumed')
assert(badge:HandleEvent({ Type = 'ButtonRelease' }) == true, 'release is consumed')
assert(not badge.oldEvent, 'clicks do not reach the inherited handler')
assert(badge:HandleEvent({ Type = 'MouseEnter' }) == 'old', 'hover preserves inherited handler')
local card = badge.children[3]
assert(card and not card.hit and card.parent == badge, 'popup is a noninteractive badge child')
assert(card.Left() == 106 and card.Top() == 233 and card.Width() == 60, 'popup anchors to row within caller width')
assert(card.Depth() == 80, 'popup depth is row plus 60')
row.Depth:Set(120)
assert(card.Depth() == 180 and card.children[1].Depth() == 182, 'text depth follows live row depth')
assert(wraps[1].width == 42 and wraps[2].width == 42, 'both wraps use fractional-scale pixel width')
assert(wraps[1].measured == 18 and wraps[2].measured == 15, 'each wrap measures its own font')
assert(card.Height() > math.floor(24 * scale), 'card height grows with wrapped lines')
for _, child in ipairs(card.children) do
    assert(not child.hit, 'all popup visuals ignore hit testing')
    assert(child.Depth() > card.Depth(), 'popup text and border render above the card')
end
title, body = 'New language', 'replacement text'
handle.Refresh()
assert(card.destroyed and badge.children[4] ~= card, 'refresh destroys and rebuilds open popup')
local updated = badge.children[4]
assert(wraps[3].text == title and wraps[4].text == body, 'refresh obtains current localization')
badge:OnHide(false)
assert(not updated.destroyed and badge.oldHide == false, 'show propagates to the inherited handler')
badge:OnHide(true)
assert(updated.destroyed and badge.oldHide == true, 'hide closes popup and chains inherited handler')
handle.Refresh()
assert(#badge.children == 4, 'refresh while closed does not reopen')
badge:HandleEvent({ Type = 'MouseEnter' })
local reopened = badge.children[5]
handle.Close()
assert(reopened.destroyed, 'explicit close destroys popup')
badge:HandleEvent({ Type = 'MouseEnter' })
local last = badge.children[6]
badge:HandleEvent({ Type = 'MouseExit' })
assert(last.destroyed and badge.oldEvent == 'MouseExit', 'exit closes and chains handler')
badge:HandleEvent({ Type = 'MouseEnter' })
local owned = badge.children[7]
row:Destroy()
assert(owned.destroyed and badge.oldDestroy, 'owner destruction destroys popup and chains handler')
handle.Refresh(); handle.Close()
assert(#badge.children == 7, 'destroyed badge cannot reopen')
local infoRow = control()
local information = env.Create(infoRow, layout, 0.5, {
    x=384, y=8, popupX=8, popupY=60, popupBottom=116, popupWidth=80,
    text=function() return 'Information', 'alpha beta gamma delta epsilon' end,
}, true)
local info = infoRow.children[1]
assert(info.fill == 'raised' and info.children[1].outline[3] == 'border'
    and info.children[2].text == 'i' and info.children[2].color == 'muted',
    'information badge uses neutral visuals without changing the warning default')
info:HandleEvent({Type='MouseEnter'})
local infoCard = info.children[3]
assert(infoCard.Top() < math.floor(60 * scale) and infoCard.Top() + infoCard.Height() <= math.floor(116 * scale),
    'wrapped card moves up to stay within the caller-provided bottom edge')
for _, piece in ipairs(infoCard.children) do
    if piece.outline then assert(piece.outline[3] == 'border', 'information card keeps the neutral outline') end
end
information.Close()
assert(infoCard.destroyed and info.fill == 'raised', 'closing restores the neutral default state')
print('PASS: help badge hover, input isolation, layout, refresh and lifecycle')
