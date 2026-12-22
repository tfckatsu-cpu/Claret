-- checks: chat_open history newest scroll_up oldest scroll_back auto_hide history_kept
-- frames: newest oldest hidden
-- evidence: newest chat_open history newest
-- evidence: oldest scroll_up oldest
-- evidence: hidden auto_hide history_kept
-- Stock FAF 3841 chat. Local system entries never enter the send path.
local function message(index)
    return string.format('Local message %02d / 30', index)
end

local function complete(history, start)
    if table.getn(history) ~= start + 30 then return false end
    for i = 1, 30 do
        if history[start + i].Text ~= message(i) then return false end
    end
    return true
end

local function showing(lines, index)
    for _, row in ipairs(lines.ChatLineInterfaces) do
        if not row:IsHidden() and row.Entry and row.Entry.Text == message(index)
            -- Maui WrapText pads chunks with a trailing space. History stays exact.
            and string.gsub(row.Text:GetText(), ' +$', '') == message(index) then
            return true
        end
    end
    return false
end

function Run(qa)
    local controller = import('/lua/ui/game/chat/ChatController.lua')
    local model = import('/lua/ui/game/chat/ChatModel.lua').GetSingleton()
    local view = import('/lua/ui/game/chat/ChatInterface.lua')
    local edit = import('/lua/ui/game/chat/ChatEditInterface.lua').ChatEditInterface
    local config = import('/lua/ui/game/chat/config/ChatConfigModel.lua')
    import('/lua/ui/dialogs/eschandler.lua').HandleEsc(false)
    WaitFrames(4)
    -- Observe the real private window when the native hotkey handler focuses the edit box.
    local window
    local acquire = edit.AcquireFocus
    edit.AcquireFocus = function(self)
        window = self:GetParent()
        return acquire(self)
    end
    local ok, err = pcall(controller.ActivateChat)
    edit.AcquireFocus = acquire
    assert(ok, tostring(err))
    WaitFrames(4)
    if not qa.check('chat_open', model.WindowVisible() and window and not window:IsHidden()) then return end
    local bounds = qa.rect('chat', window)
    local lines = window.ChatLinesInterface
    local start = table.getn(model.History())
    for i = 1, 30 do controller.AppendLocalSystemMessage(message(i)) end
    WaitFrames(5)
    qa.check('history', complete(model.History(), start))
    local bottom = lines.ScrollTop
    LOG('Chat QA history=' .. start .. '->' .. table.getn(model.History()) .. ' top=' .. bottom)
    qa.check('newest', lines:IsAtBottom() and showing(lines, 30) and not showing(lines, 1))
    qa.capture('newest', bounds)
    view.ScrollPages(-1)
    WaitFrames(3)
    local page = math.max(1, bottom - table.getn(lines.ChatLineInterfaces))
    LOG('Chat QA page=' .. lines.ScrollTop)
    qa.check('scroll_up', lines.ScrollTop == page and page < bottom and not lines:IsAtBottom()
        and not showing(lines, 30))
    view.ScrollToTop()
    WaitFrames(3)
    LOG('Chat QA oldest=' .. lines.ScrollTop)
    qa.check('oldest', lines.ScrollTop == 1 and showing(lines, 1) and not showing(lines, 30))
    qa.capture('oldest', bounds)
    view.ScrollToBottomOrClose()
    WaitFrames(3)
    LOG('Chat QA returned=' .. lines.ScrollTop)
    qa.check('scroll_back', model.WindowVisible() and lines.ScrollTop == bottom
        and lines:IsAtBottom() and showing(lines, 30))

    -- Let the window's idle handler close it. Do not write LastActivity or force a close.
    local timeout = config.GetOptions().fade_time or 15
    window.ChatEditInterface:AbandonFocus()
    local started = model.LastActivity()
    local deadline = GetSystemTimeSeconds() + timeout + 4
    while model.WindowVisible() and GetSystemTimeSeconds() < deadline do
        WaitFrames(1)
    end
    local elapsed = GetSystemTimeSeconds() - started
    LOG(string.format('Chat QA wait=%.2f timeout=%d hover=%s pinned=%s focus=%s',
        elapsed, timeout, tostring(window.MouseIsInWindow), tostring(model.Pinned()),
        tostring(window.ChatEditInterface.HasKeyboardFocus)))
    qa.check('auto_hide', not model.WindowVisible() and window:IsHidden()
        and elapsed >= timeout and elapsed < timeout + 4)
    qa.check('history_kept', complete(model.History(), start))
    WaitFrames(3)
    qa.capture('hidden', bounds)
end
