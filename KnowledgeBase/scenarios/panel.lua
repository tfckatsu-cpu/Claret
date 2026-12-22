-- checks: visible contained content closed release_called
-- frames: open closed
-- evidence: open visible contained content
-- evidence: closed closed release_called
function Run(qa)
    local ui = import('/mods/ExampleUI/panel.lua')
    local panel = ui.Open()
    WaitFrames(4)
    qa.check('visible', not panel:IsHidden() and panel:GetAlpha() > 0)
    local bounds = qa.rect('panel', panel)
    qa.check('contained', qa.layout.CheckInside(bounds, qa.layout.ReadRect(qa.frame)))

    local input = panel.input
    input:OnNonTextKeyPressed(0x0416, {}) -- Cyrillic capital Zhe through Maui's Unicode handler
    local labels = {US = 'Ready', RU = 'Готов'}
    local expected = labels[qa.locale] or LOC('<LOC lobui_0218>Ready')
    qa.check('content', input:GetText() == expected .. ': Ж')
    qa.capture('open', bounds)

    local released = false
    -- OnLoseKeyboardFocus is a click-away callback, not proof of explicit release.
    local abandon = input.AbandonFocus
    input.AbandonFocus = function(self)
        self.AbandonFocus = abandon
        abandon(self)
        released = true
    end
    input:OnEscPressed(input:GetText())
    WaitFrames(4)
    qa.check('closed', panel:IsHidden())
    qa.check('release_called', released and IsDestroyed(input))
    qa.capture('closed', bounds)
end
