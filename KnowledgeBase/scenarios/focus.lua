-- checks: next_focus next_text next_closed
-- frames: next_input
-- evidence: next_input next_focus next_text
-- Run immediately after closing any UI. No message is sent. No OS keys are injected.
function Run(qa)
    local chat = import('/lua/ui/game/chat/ChatController.lua')
    local model = import('/lua/ui/game/chat/ChatModel.lua').GetSingleton()
    local edit = import('/lua/ui/game/chat/ChatEditInterface.lua').ChatEditInterface
    local receiver
    local acquire = edit.AcquireFocus
    edit.AcquireFocus = function(self)
        receiver = self
        return acquire(self)
    end
    local ok, err = pcall(chat.ActivateChat)
    edit.AcquireFocus = acquire
    assert(ok, tostring(err))
    WaitFrames(4)
    if not qa.check('next_focus', model.WindowVisible() and receiver and receiver.HasKeyboardFocus
        and not receiver:GetParent():IsHidden()) then return end
    local input = receiver.EditBox
    local empty = input:GetText() == ''
    input:OnNonTextKeyPressed(0x0416, {})
    qa.check('next_text', empty and input:GetText() == 'Ж')
    qa.capture('next_input', qa.rect('next_receiver', receiver:GetParent()))
    -- With a draft the first Escape asks the engine to clear text. We only
    -- invoke Lua handlers, so clear the test draft before asking it to close.
    input:SetText('')
    input:OnEscPressed('')
    WaitFrames(4)
    qa.check('next_closed', not model.WindowVisible() and not receiver.HasKeyboardFocus)
end
