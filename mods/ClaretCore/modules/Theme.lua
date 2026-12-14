Fonts = { body = 'Nunito', heading = 'Nunito SemiBold' }
-- Claret visual tokens. ARGB colours; shared by every Claret UI module.
Colors = {
    canvas = 'ff080c0a',
    surface = 'ff141416',
    raised = 'ff1b1b20',
    hover = 'ff27232a',
    pressed = 'ff3b3039',
    scrim = '78000000',
    transparent = '00000000',
    border = 'ff343638',
    text = 'ffe8e8e6',
    muted = 'ff929394',
    accent = 'ff7a1f30',
    accentHover = 'ff962a43',
    accentPressed = 'ff57131f',
    selected = 'ff32171f',
    selectedBorder = 'ff743043',
    accentText = 'ffe5a1b0',
    danger = 'fff06b7a',
    success = 'ff99bd69',
    health = 'ff28b84a',
    warning = 'fff0b64d',
    hudValue = 'ffffffff',
    hudMass = 'ffcdff65',
    hudEnergy = 'ffffd426',
    hudHealth = 'ff35ef70',
    hudShield = 'ff55d6ff',
    hudDamage = 'ffff676d',
    warningSurface = 'ff342817',
    warningBorder = 'ff80602e',
    lock = 'ffb6b1bc',
    lockSurface = 'ff1b1b20',
    lockBorder = 'ff55515b',
    disabled = 'ff605d65',
    disabledText = 'ff8a8792',
    keyCombo0 = 'ff7f8794', -- no modifier
    keyCombo1 = 'ff64b5f6', -- Ctrl
    keyCombo2 = 'ffc792ea', -- Shift
    keyCombo3 = 'ff4db6ac', -- Ctrl + Shift
    keyCombo4 = 'ffffba66', -- Alt
    keyCombo5 = 'ffff7785', -- Ctrl + Alt
    keyCombo6 = 'ff9ccc65', -- Shift + Alt
    keyCombo7 = 'ff7986cb', -- Ctrl + Shift + Alt
    keyBuilding = 'ff244b70',
    keyAction = 'ff285a3c',
    keyComposite = 'ff563a70',
    keyExclusive = 'ff145b60',
    keyMixed = 'ff705024',
    keyGroups = 'ff373e83',
    keyCamera = 'ff784133',
    keyInterface = 'ff364c5a',
    keyCommunication = 'ff753958',
    keyGame = 'ff4b5c24',
    keySystem = 'ff4b4649',
    keyBuildingHover = 'ff315f87',
    keyActionHover = 'ff37734e',
    keyCompositeHover = 'ff6a4b86',
    keyExclusiveHover = 'ff1d6e73',
    keyMixedHover = 'ff805a29',
    keyGroupsHover = 'ff4a55a0',
    keyCameraHover = 'ff92513f',
    keyInterfaceHover = 'ff486070',
    keyCommunicationHover = 'ff91486e',
    keyGameHover = 'ff5d6d2d',
    keySystemHover = 'ff625d60',
}
-- Logical units, before the shared FloorLayouter scale.
Metrics = { launcherWidth=248, launcherHeight=400, panelWidth=1128, panelHeight=1110,
    corePanelWidth=432, corePanelHeight=368, coreCardWidth=400, coreRowHeight=40,
    coreRowStep=48, coreControlHeight=44, coreControlButtonHeight=32,
    panelGap=16, padding=24, text=16, secondaryText=14, buttonText=15, launcherText=18,
    title=22, heading=18, label=13, caption=12, glyph=20, panelRadius=8,
    rowHeight=40, buttonHeight=36, fieldHeight=36,
    helpBadgeSize=24, helpPadding=12, helpLineGap=4,
    markerLayoutBoard=320, markerLayoutHandle=28 }
-- Flat faction marks, rasterized from the SVG masters in textures/factions.
FactionIcons = {
    UEF = '/mods/ClaretCore/textures/factions/uef-32.dds',
    AEON = '/mods/ClaretCore/textures/factions/aeon-32.dds',
    CYBRAN = '/mods/ClaretCore/textures/factions/cybran-32.dds',
    SERAPHIM = '/mods/ClaretCore/textures/factions/seraphim-32.dds',
}
Logos = {
    mark = '/mods/ClaretCore/textures/branding/claret-mark.dds',
    wordmark = '/mods/ClaretCore/textures/branding/claret-wordmark.dds',
}
-- Choose a native raster size; the caller places it at that many screen pixels.
function FactionIcon(faction, preferredSize)
    local size=24
    for _,candidate in ipairs({32,48}) do
        if math.abs(candidate-preferredSize)<math.abs(size-preferredSize) then size=candidate end
    end
    return '/mods/ClaretCore/textures/factions/'..string.lower(faction)..'-'..size..'.dds',size
end
-- Short, bounded opening motion; reposition only, preserving per-control alpha.
function AnimateOpening(control, position)
    local elapsed=0
    position(-8)
    control.OnFrame=function(self,delta)
        elapsed=math.min(0.16,elapsed+delta)
        local remaining=1-elapsed/0.16
        position(-8*remaining*remaining)
        if elapsed>=0.16 then self:SetNeedsFrameUpdate(false) end
    end
    control:SetNeedsFrameUpdate(true)
end
function AnimateCentered(control, parent, layout)
    AnimateOpening(control,function(offset) layout(control):AtCenterIn(parent,offset,0) end)
end
function AnimateAnchored(control, parent, layout, x, y)
    AnimateOpening(control,function(offset) layout(control):AtLeftTopIn(parent,x,y+offset) end)
end
local PanelFillCorners = {
    tl = '/mods/ClaretCore/textures/ui/panel-corner-tl.png',
    tr = '/mods/ClaretCore/textures/ui/panel-corner-tr.png',
    bl = '/mods/ClaretCore/textures/ui/panel-corner-bl.png',
    br = '/mods/ClaretCore/textures/ui/panel-corner-br.png',
}
local PanelRingCorners = {
    tl = '/mods/ClaretCore/textures/ui/panel-ring-tl.png',
    tr = '/mods/ClaretCore/textures/ui/panel-ring-tr.png',
    bl = '/mods/ClaretCore/textures/ui/panel-ring-bl.png',
    br = '/mods/ClaretCore/textures/ui/panel-ring-br.png',
}

local PanelShadowCorners = {
    tl = '/mods/ClaretCore/textures/ui/panel-shadow-tl.png',
    tr = '/mods/ClaretCore/textures/ui/panel-shadow-tr.png',
    bl = '/mods/ClaretCore/textures/ui/panel-shadow-bl.png',
    br = '/mods/ClaretCore/textures/ui/panel-shadow-br.png',
}
local PanelShadowEdges = {
    top = '/mods/ClaretCore/textures/ui/panel-shadow-top.png',
    bottom = '/mods/ClaretCore/textures/ui/panel-shadow-bottom.png',
    left = '/mods/ClaretCore/textures/ui/panel-shadow-left.png',
    right = '/mods/ClaretCore/textures/ui/panel-shadow-right.png',
}
local PANEL_BLUR = 16

local function PlacePixels(part, owner, x, y, width, height)
    part.Left:Set(function() return owner.Left() + x end)
    part.Top:Set(function() return owner.Top() + y end)
    part.Width:Set(width)
    part.Height:Set(height)
end

local function BorderStrip(Bitmap, control, color, depthOffset)
    local line = Bitmap(control)
    line.Depth:Set(function() return control.Depth() + depthOffset end)
    line:SetSolidColor(color)
    line:DisableHitTest()
    return line
end

local function PlaceBorder(lines, control, layout, w, h, radius)
    -- Work in screen pixels so thickness never floors to zero and the far
    -- edges end at the same pixel as the scaled control dimensions.
    local width, height = layout:ScaleNumber(w), layout:ScaleNumber(h)
    local thickness = math.max(1, layout:ScaleNumber(1))
    local inset = layout:ScaleNumber(radius or 0)
    local sideInset = math.max(inset, thickness)
    local span = math.max(0, width - inset * 2)
    local sideSpan = math.max(0, height - sideInset * 2)
    PlacePixels(lines[1], control, inset, 0, span, thickness)
    PlacePixels(lines[2], control, inset, height - thickness, span, thickness)
    PlacePixels(lines[3], control, 0, sideInset, thickness, sideSpan)
    PlacePixels(lines[4], control, width - thickness, sideInset, thickness, sideSpan)
    if lines[5] then
        local corner = math.max(0, inset - thickness)
        -- With a one-pixel radius the edges already meet diagonally.
        local size = corner > 0 and thickness or 0
        PlacePixels(lines[5], control, corner, corner, size, size)
        PlacePixels(lines[6], control, width - inset, corner, size, size)
        PlacePixels(lines[7], control, corner, height - inset, size, size)
        PlacePixels(lines[8], control, width - inset, height - inset, size, size)
    end
end

-- Turns a solid panel into a rounded surface: the control keeps its size and hit
-- area, its own fill becomes transparent, and fills, corner masks and a soft
-- shadow draw the surface. Radius comes from Metrics.panelRadius so the whole
-- interface can be retuned in one place. Returns Resize(width, height).
function RoundedPanel(control, layout, width, height, color, borderColor, shadow)
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local radius = Metrics.panelRadius or 4
    control:SetSolidColor(Colors.transparent)
    local fills, rings, edges, shadows = {}, {}, {}, {}
    local function Part(container, x, y, w, h, tint, texture, depthOffset)
        local b = Bitmap(container)
        b.Depth:Set(function() return container.Depth() + depthOffset end)
        -- Textured masks carry their colour (baked at build time): Maui has no
        -- documented way to tint a texture, and SetSolidColor on a textured
        -- bitmap would replace the image with a flat rectangle.
        if texture then b:SetTexture(texture) else b:SetSolidColor(tint) end
        b:DisableHitTest()
        layout(b):AtLeftTopIn(container, x, y):Width(w):Height(h)
        return b
    end
    if shadow then
        local b = PANEL_BLUR
        shadows[1] = Part(control, 0, -b, width, b, nil, PanelShadowEdges.top, 0)
        shadows[2] = Part(control, 0, height, width, b, nil, PanelShadowEdges.bottom, 0)
        shadows[3] = Part(control, -b, 0, b, height, nil, PanelShadowEdges.left, 0)
        shadows[4] = Part(control, width, 0, b, height, nil, PanelShadowEdges.right, 0)
        shadows[5] = Part(control, -b, -b, b, b, nil, PanelShadowCorners.tl, 0)
        shadows[6] = Part(control, width, -b, b, b, nil, PanelShadowCorners.tr, 0)
        shadows[7] = Part(control, -b, height, b, b, nil, PanelShadowCorners.bl, 0)
        shadows[8] = Part(control, width, height, b, b, nil, PanelShadowCorners.br, 0)
    end
    fills[1] = Part(control, radius, 0, width - radius * 2, height, color, nil, 1)
    fills[2] = Part(control, 0, radius, width, height - radius * 2, color, nil, 1)
    fills[3] = Part(control, 0, 0, radius * 2, radius * 2, color, PanelFillCorners.tl, 1)
    fills[4] = Part(control, width - radius * 2, 0, radius * 2, radius * 2, color, PanelFillCorners.tr, 1)
    fills[5] = Part(control, 0, height - radius * 2, radius * 2, radius * 2, color, PanelFillCorners.bl, 1)
    fills[6] = Part(control, width - radius * 2, height - radius * 2, radius * 2, radius * 2, color, PanelFillCorners.br, 1)
    if borderColor then
        for i = 1, 4 do edges[i] = BorderStrip(Bitmap, control, borderColor, 2) end
        rings[1] = Part(control, 0, 0, radius * 2, radius * 2, borderColor, PanelRingCorners.tl, 2)
        rings[2] = Part(control, width - radius * 2, 0, radius * 2, radius * 2, borderColor, PanelRingCorners.tr, 2)
        rings[3] = Part(control, 0, height - radius * 2, radius * 2, radius * 2, borderColor, PanelRingCorners.bl, 2)
        rings[4] = Part(control, width - radius * 2, height - radius * 2, radius * 2, radius * 2, borderColor, PanelRingCorners.br, 2)
    end
    local function Place(w, h)
        if not (w and h and w > 0 and h > 0) then return end
        if shadow then
            local b = PANEL_BLUR
            layout(shadows[1]):AtLeftTopIn(control, 0, -b):Width(w):Height(b)
            layout(shadows[2]):AtLeftTopIn(control, 0, h):Width(w):Height(b)
            layout(shadows[3]):AtLeftTopIn(control, -b, 0):Width(b):Height(h)
            layout(shadows[4]):AtLeftTopIn(control, w, 0):Width(b):Height(h)
            layout(shadows[5]):AtLeftTopIn(control, -b, -b):Width(b):Height(b)
            layout(shadows[6]):AtLeftTopIn(control, w, -b):Width(b):Height(b)
            layout(shadows[7]):AtLeftTopIn(control, -b, h):Width(b):Height(b)
            layout(shadows[8]):AtLeftTopIn(control, w, h):Width(b):Height(b)
        end
        layout(fills[1]):AtLeftTopIn(control, radius, 0):Width(math.max(0, w - radius * 2)):Height(h)
        layout(fills[2]):AtLeftTopIn(control, 0, radius):Width(w):Height(math.max(0, h - radius * 2))
        layout(fills[3]):AtLeftTopIn(control, 0, 0):Width(radius * 2):Height(radius * 2)
        layout(fills[4]):AtLeftTopIn(control, w - radius * 2, 0):Width(radius * 2):Height(radius * 2)
        layout(fills[5]):AtLeftTopIn(control, 0, h - radius * 2):Width(radius * 2):Height(radius * 2)
        layout(fills[6]):AtLeftTopIn(control, w - radius * 2, h - radius * 2):Width(radius * 2):Height(radius * 2)
        if borderColor then
            PlaceBorder(edges, control, layout, w, h, radius)
            local size = layout:ScaleNumber(radius * 2)
            local right, bottom = layout:ScaleNumber(w) - size, layout:ScaleNumber(h) - size
            PlacePixels(rings[1], control, 0, 0, size, size)
            PlacePixels(rings[2], control, right, 0, size, size)
            PlacePixels(rings[3], control, 0, bottom, size, size)
            PlacePixels(rings[4], control, right, bottom, size, size)
        end
    end
    Place(width, height)
    return Place
end

-- Four strips; cornerRadius adds diagonal steps for small rounded controls.
function Outline(control, layout, width, height, color, cornerRadius)
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local lines = {}
    for i = 1, cornerRadius and 8 or 4 do
        lines[i] = BorderStrip(Bitmap, control, color or Colors.border, 1)
    end
    local function Resize(w,h)
        PlaceBorder(lines, control, layout, w, h, cornerRadius)
    end
    Resize(width, height)
    return function(value)
        for _, line in ipairs(lines) do line:SetSolidColor(value) end
    end, Resize
end

-- Visual part of a settings toggle. The host row owns input and persistence.
function SettingsSwitch(row, layout, rowWidth, rowHeight, textScale, compact)
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local UI = import('/lua/ui/uiutil.lua')
    local width, height = compact and 48 or 56, compact and 28 or 32
    local thumbWidth, thumbHeight = compact and 18 or 20, compact and 20 or 24
    local x = rowWidth - 16 - width
    local switch = Bitmap(row)
    switch:DisableHitTest()
    switch.Depth:Set(function() return row.Depth() + 1 end)
    layout(switch):AtLeftTopIn(row, x, math.floor((rowHeight - height) / 2)):Width(width):Height(height)
    local paintOutline = Outline(switch, layout, width, height)

    local thumb = Bitmap(switch)
    thumb:DisableHitTest()
    thumb.Depth:Set(function() return switch.Depth() + 1 end)
    layout(thumb):Width(thumbWidth):Height(thumbHeight)

    local state = UI.CreateText(row, '', Metrics.text * textScale, Fonts.body)
    state:DisableHitTest()
    state.Depth:Set(function() return row.Depth() + 2 end)
    layout(state):AtLeftTopIn(row, x - 32, math.floor((rowHeight - Metrics.text) / 2))

    return function(on, disabled)
        state:SetText(on and '●' or '○')
        state:SetColor(disabled and Colors.disabledText or on and Colors.accentText or Colors.muted)
        switch:SetSolidColor(not disabled and on and Colors.accent or Colors.surface)
        paintOutline(disabled and Colors.disabled or on and Colors.selectedBorder or Colors.muted)
        layout(thumb):AtLeftTopIn(switch, on and width - thumbWidth - 4 or 4, 4)
        thumb:SetSolidColor(disabled and Colors.disabled or on and Colors.text or Colors.muted)
    end
end

function HelpBadge(row, layout, textScale, spec)
    return import('/mods/ClaretCore/modules/HelpBadge.lua').Create(row, layout, textScale, spec)
end

function InfoBadge(row, layout, textScale, spec)
    return import('/mods/ClaretCore/modules/HelpBadge.lua').Create(row, layout, textScale, spec, true)
end

