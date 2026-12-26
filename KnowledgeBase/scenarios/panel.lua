-- checks: visible contained focused content closed release_called
-- frames: open closed
-- evidence: open visible contained focused content
-- evidence: closed closed release_called
function Run(qa)
    local ui = import('/mods/ExampleUI/panel.lua')
    local edit = import('/lua/maui/edit.lua').Edit
    local previous, acquire = rawget(edit, 'AcquireFocus'), edit.AcquireFocus
    local requested
    local function observe(self)
        requested = self
        return acquire(self)
    end
    edit.AcquireFocus = observe
    local ok, panel = pcall(ui.Open) -- the sample's Open is synchronous
    if edit.AcquireFocus == observe then edit.AcquireFocus = previous end
    assert(ok, tostring(panel))
    WaitFrames(4)
    qa.check('visible', not panel:IsHidden() and panel:GetAlpha() > 0)
    local bounds = qa.rect('panel', panel)
    qa.check('contained', qa.layout.CheckInside(bounds, qa.layout.ReadRect(qa.frame)))

    local input = panel.input
    -- Calling a Lua method directly bypasses native key routing. Verify its
    -- intended receiver actually owns focus before exercising that handler.
    local focused = qa.check('focused', requested == input and qa.frame:GetCurrentFocusControl() == input)
    if focused then input:OnNonTextKeyPressed(0x0416, {}) end
    local labels = {US = 'Ready', RU = 'Готов'}
    local expected = labels[qa.locale] or LOC('<LOC lobui_0218>Ready')
    qa.check('content', focused and input:GetText() == expected .. ': Ж')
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
    qa.check('release_called', released and IsDestroyed(input) and qa.frame:GetCurrentFocusControl() ~= input)
    qa.capture('closed', bounds)
end
