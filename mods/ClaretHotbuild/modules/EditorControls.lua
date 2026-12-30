local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local C = Theme.Colors

-- Blend the shared hues into the dark surfaces once, not on every hover.
local function Tint(base, hue, weight)
    local result = 'ff'
    for i = 3, 7, 2 do
        local a = tonumber(string.sub(base,i,i+1),16)
        local b = tonumber(string.sub(hue,i,i+1),16)
        result = result .. string.format('%02x',math.floor(a+(b-a)*weight+0.5))
    end
    return result
end

function FactionStyles()
    local styles = {}
    for faction,hue in pairs({UEF=C.keyCombo1, AEON=C.health, CYBRAN=C.danger, SERAPHIM=C.hudEnergy}) do
        styles[faction] = {
            empty=Tint(C.surface,hue,0.08), filled=Tint(C.raised,hue,0.18),
            hover=Tint(C.hover,hue,0.28), pressed=Tint(C.pressed,hue,0.35),
            border=Tint(C.border,hue,0.26), edge=hue, label=Tint(C.text,hue,0.65),
        }
    end
    return styles
end

-- These two dialogs temporarily replace the keyboard. Cover the full visible
-- page, including the NumPad if expanded, without stretching a compact backup.
function KeyboardDialog(env,title,height,expand)
    local state,frame,L=env.uiState,env.frame,env.L
    local pageHeight=expand and 920 or state.keyboardHeight or 920
    if env.embedded and env.embedded.setHeight then env.embedded.setHeight(pageHeight) end
    local overlay=env.Panel(frame,0,0,1080,pageHeight,C.canvas)
    state.overlay=overlay
    overlay.Depth:Set(function() return frame.Depth()+80 end)
    overlay.HandleEvent=function() return true end
    local box=env.Group(overlay)
    state.dialog=box
    L(box):Width(1032):Height(height):AtCenterIn(overlay)
    Theme.AnimateCentered(box,overlay,L)
    box.Depth:Set(function() return overlay.Depth()+1 end)
    local back=env.Panel(box,0,0,1032,height,C.canvas)
    back.Depth:Set(function() return box.Depth()+1 end)
    back:DisableHitTest()
    Theme.Outline(box,L,1032,height,C.border)
    env.Panel(box,24,16,4,24,C.accent):DisableHitTest()
    env.Text(box,title,36,16,21)
    return box
end

function Field(parent, layout, textScale, x, y, width, maxChars, searchHint)
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local Edit = import('/lua/maui/edit.lua').Edit
    local UI = import('/lua/ui/uiutil.lua')
    local height = Theme.Metrics.fieldHeight
    local fill = searchHint and C.surface or C.raised
    local plate = Bitmap(parent)
    plate:SetSolidColor(fill)
    plate.Depth:Set(function() return parent.Depth()+2 end)
    layout(plate):AtLeftTopIn(parent,x,y):Width(width):Height(height)
    local normalBorder = searchHint and C.border or C.muted
    local outline = Theme.Outline(plate,layout,width,height,normalBorder)

    local input = Edit(parent)
    local inset = searchHint and 28 or 12
    input.Depth:Set(function() return plate.Depth()+2 end)
    layout(input):AtLeftTopIn(parent,x+inset,y+8):Width(width-inset-12):Height(height-10)
    UI.SetupEditStd(input,C.text,fill,C.text,C.selected,Theme.Fonts.body,Theme.Metrics.text*textScale,maxChars)
    input.OnEnterPressed = function() return true end
    input.OnEscPressed = function(self)
        self:AbandonKeyboardFocus()
        return true
    end

    local hovered, focused, invalid = false, false, false
    local function Paint()
        outline(invalid and C.danger or focused and C.accentText or hovered and C.selectedBorder or normalBorder)
    end
    function input:SetInvalid(value)
        invalid = value
        Paint()
    end
    local function Hover(event)
        if event.Type=='MouseEnter' or event.Type=='MouseExit' then
            hovered = event.Type=='MouseEnter'
            Paint()
        end
    end
    local previousEvent = input.HandleEvent
    input.HandleEvent = function(self,event)
        Hover(event)
        if event.Type=='ButtonPress' and event.Modifiers and event.Modifiers.Left then
            focused = true
            Paint()
        end
        if previousEvent then return previousEvent(self,event) end
        return false
    end
    local previousFocusLost = input.OnLoseKeyboardFocus
    input.OnLoseKeyboardFocus = function(self)
        if previousFocusLost then previousFocusLost(self) end
        focused = false
        Paint()
    end
    plate.HandleEvent = function(self,event)
        Hover(event)
        if event.Type=='ButtonPress' and event.Modifiers and event.Modifiers.Left then
            input:AcquireFocus()
            focused = true
            Paint()
            return true
        end
        return false
    end
    if searchHint then
        local mark = Bitmap(plate)
        mark:SetTexture('/mods/ClaretHotbuild/textures/search-icon.dds')
        mark.Depth:Set(function() return plate.Depth()+2 end)
        mark:DisableHitTest()
        layout(mark):AtLeftTopIn(plate,8,10):Width(16):Height(16)
        local hint = UI.CreateText(plate,searchHint,Theme.Metrics.text*textScale,Theme.Fonts.body)
        hint.Depth:Set(function() return input.Depth()+1 end)
        hint:SetColor(C.muted)
        hint:DisableHitTest()
        layout(hint):AtLeftTopIn(plate,inset,8)
        function input:ShowSearchHint(show)
            hint:SetText(show and searchHint or '')
        end
    end
    return input,plate
end

-- Use Maui's thumb sizing, track clicks and dragging with a flat Claret skin.
function Scrollbar(target, layout, offset)
    local Scrollbar = import('/lua/maui/scrollbar.lua').Scrollbar
    local texture = '/mods/ClaretHotbuild/textures/'
    local scroll = Scrollbar(target,'Vert')
    local left, padding = layout:ScaleNumber(offset), layout:ScaleNumber(8)
    layout(scroll):Width(20)
    scroll.Left:Set(function() return target.Left()+target.Width()+left end)
    scroll.Top:Set(function() return target.Top()+padding end)
    scroll.Height:Set(function() return math.max(1,target.Height()-2*padding) end)
    scroll.Depth:Set(function() return target.Depth()+4 end)
    scroll:SetTextures(texture..'scroll-track.png',texture..'scroll-thumb.png',
        texture..'scroll-thumb-top.png',texture..'scroll-thumb-bottom.png')
    scroll:SetScrollable(target)
    return scroll
end
