local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local C = Theme.Colors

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
