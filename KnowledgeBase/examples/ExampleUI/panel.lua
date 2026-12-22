-- Test mod only. The scenario invokes the same entry points as a menu would.
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local Edit = import('/lua/maui/edit.lua').Edit
local UIUtil = import('/lua/ui/uiutil.lua')
local panel

function Close()
    if panel.input then
        panel.input:AbandonFocus()
        panel.input:Destroy()
        panel.input = nil
    end
    panel:Hide()
end

function Create(parent)
    panel = Bitmap(parent)
    panel.Width:Set(280)
    panel.Height:Set(54)
    panel.Left:Set(function() return math.floor(parent.Left() + (parent.Width() - 280) / 2) end)
    panel.Top:Set(function() return math.floor(parent.Top() + (parent.Height() - 54) / 2) end)
    panel:SetSolidColor('ff223344')
    panel:Hide()
end

function Open()
    if panel.input then return panel end
    panel.Depth:Set(GetFrame(0):GetTopmostDepth() + 10)
    panel:Show()
    local input = Edit(panel)
    panel.input = input
    input.Left:Set(function() return panel.Left() + 12 end)
    input.Top:Set(function() return panel.Top() + 12 end)
    input.Width:Set(256)
    input.Height:Set(30)
    UIUtil.SetupEditStd(input, 'ffffffff', 'ff112233', 'ff112233', 'ffffffff', UIUtil.bodyFont, 18, 32)
    input.OnEscPressed = function()
        Close()
        return true
    end
    local label = LOC('<LOC lobui_0218>Ready') .. ': '
    input:SetText(label)
    input:SetCaretPosition(STR_Utf8Len(label))
    input:AcquireFocus()
    return panel
end
