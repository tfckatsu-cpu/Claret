-- Mounted only in the disposable UI mod. The runner supplies config.lua.
local config = import('/mods/FafQaProbe/config.lua')
local smoke = 'FAF-SMOKE/1 ' .. config.run .. ' faf-qa-probe '
local prefix = 'FAF-QA/1 ' .. config.run .. ' '
local previousCreateUI = CreateUI

local function PrepareFixture(qa, record)
    if not config.fixture then return true end
    local name = config.fixture
    if SessionIsReplay() or SessionIsMultiplayer() or GetFocusArmy() ~= 1
        or SessionGetScenarioInfo().map ~= '/maps/' .. name .. '/' .. name .. '.scmap' then
        return false
    end
    qa.completed = 0
    function qa.awaitEvent(index, seconds)
        assert(index >= 1 and index <= config.events, 'Invalid QA event index')
        if qa.completed >= index then return true end
        local packet
        local deadline = GetSystemTimeSeconds() + (seconds or 10)
        AddOnSyncHashedCallback(function(data)
            if type(data) == 'table' and data.run == config.run and type(data.completed) == 'number'
                and data.completed >= index then
                packet = data
            end
        end, 'FafQaFixture', config.run)
        repeat
            WaitFrames(2)
        until packet or GetSystemTimeSeconds() >= deadline
        RemoveOnSyncHashedCallback('FafQaFixture', config.run)
        if not packet or packet.completed > config.events or type(packet.ids) ~= 'table' then
            qa.fixtureTimedOut = true
            record('fixture_timeout', tostring(index))
            return false
        end
        qa.ids = packet.ids
        qa.enemyArmy = packet.enemyArmy
        qa.completed = packet.completed
        local entries = {}
        for key, id in pairs(qa.ids) do
            table.insert(entries, key .. ':' .. id)
        end
        record('fixture', name .. ' ' .. qa.completed .. ' ' .. qa.enemyArmy .. ' ' .. table.concat(entries, ' '))
        return true
    end
    return qa.awaitEvent(config.initial)
end

local function Sample()
    local frame = GetFrame(0)
    local geometry = import('/mods/FafQaProbe/visual_layout.lua')
    local qa = { layout = geometry, frame = frame }
    local function record(kind, value)
        LOG(prefix .. kind .. ' ' .. value)
    end
    function qa.check(name, ok)
        LOG(smoke .. (ok and 'pass ' or 'fail ') .. name)
        return ok
    end
    function qa.rect(name, control)
        local rect, reason = geometry.ReadRect(control)
        assert(rect, name .. ': ' .. tostring(reason))
        record('rect', string.format('%s %d %d %d %d %.3f %d', name,
            rect.left, rect.top, rect.right, rect.bottom, control:GetAlpha(), control:IsHidden() and 1 or 0))
        return rect
    end
    local nextFrame = 0
    function qa.capture(name, rect, seconds)
        if not config.capture then return end
        nextFrame = nextFrame + 1
        local colors = config.tags[nextFrame]
        assert(colors, 'Undeclared frame')
        -- Two rows of 4px cells encode the run and state, independent of fine color shifts.
        local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
        local marks = {}
        local depth = frame:GetTopmostDepth() + 10
        for i, value in ipairs(colors) do
            local mark = Bitmap(frame)
            mark:DisableHitTest()
            mark.Left:Set(math.mod(i - 1, 4) * 4)
            mark.Top:Set(math.floor((i - 1) / 4) * 4)
            mark.Width:Set(4)
            mark.Height:Set(4)
            mark.Depth:Set(depth + i)
            mark:SetSolidColor(value)
            marks[i] = mark
        end
        WaitFrames(5)
        local bounds = rect or geometry.ReadRect(frame)
        record('capture', string.format('%s %d %d %d %d %d %.3f', name, nextFrame,
            bounds.left, bounds.top, bounds.right, bounds.bottom, GetSystemTimeSeconds()))
        WaitSeconds(seconds or 2)
        for _, mark in ipairs(marks) do mark:Destroy() end
    end
    -- CreateGameInterface hides the HUD immediately after CreateUI. Wait for
    -- StopLoadingDialog's animations to reveal it before measuring or capturing.
    repeat
        WaitFrames(2)
    until SessionIsActive() and not gameUIHidden and GetGameParent() and not GetGameParent():IsHidden()
    WaitFrames(3)
    local profile = import('/lua/user/prefs.lua').GetCurrentProfile()
    local scale = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local mode = SessionIsReplay() and 'replay' or 'skirmish'
    local focus = GetFocusArmy()
    record('ready', string.format('%d %d %.4f %s %d', frame.Width(), frame.Height(), scale, mode, focus))
    qa.locale = string.upper(__language)
    record('locale', qa.locale)
    if (config.skirmish and (mode ~= 'skirmish' or focus <= 0)) or (not config.skirmish and mode ~= 'replay') then
        return
    end
    qa.check('profile', profile and profile.Name == config.profile)
    qa.check('scale', math.abs(scale - config.scale) < 0.0001)
    qa.check('window', frame.Width() == config.width and frame.Height() == config.height)
    -- Each file has its own module scope. The session, UI and simulation persist.
    if PrepareFixture(qa, record) then
        for index, script in ipairs(config.scripts) do
            import('/mods/FafQaProbe/' .. script).Run(qa)
            if table.getn(config.scripts) > 1 then
                record('step', tostring(index))
            end
            if qa.fixtureTimedOut then break end
        end
        if config.fixture and not qa.fixtureTimedOut and qa.completed < config.events then
            qa.awaitEvent(config.events)
        end
    else
        WARN('FAF QA fixture unavailable')
    end
    LOG(smoke .. 'end')
    WaitFrames(2)
    import('/lua/ui/dialogs/eschandler.lua').SafeQuit()
end

LOG(smoke .. 'probe')
function CreateUI(isReplay)
    previousCreateUI(isReplay)
    if isReplay or (config.skirmish and not SessionIsMultiplayer()) then
        LOG(smoke .. 'hook')
        -- LuaPlus cannot yield across a protected call. Exceptions stay in the log.
        ForkThread(Sample)
    end
end
