-- Minimap presentation; user visibility remains owned by FAF.
function Create(autoOption, borderOption)
    local controller = {}
    local minimap = import('/lua/ui/game/minimap.lua')
    local prefs = import('/lua/user/prefs.lua')
    local hiddenByZoom = false
    local decorationApplied = false
    local desiredVisible = false
    local active = false
    local currentRun
    local mapSize = SessionGetScenarioInfo().size
    local threshold = 600 * (math.max(mapSize[1], mapSize[2]) / 512)

    local function Report(message, err)
        local warn = rawget(_G, 'WARN')
        if type(warn) == 'function' then
            pcall(function() warn('[Claret] minimap: ' .. message .. ': ' .. tostring(err)) end)
        end
    end

    local function IsGone(control)
        local isDestroyed = rawget(_G, 'IsDestroyed')
        if type(isDestroyed) ~= 'function' then return false end
        local gone
        local ok = pcall(function() gone = isDestroyed(control) end)
        return ok and gone == true
    end

    local function ApplyDecoration(run)
        local controls = minimap.controls
        if not controls.displayGroup or not controls.miniMap then return end
        local function Hide(control)
            if not run.decorations[control] then
                run.decorations[control] = true
                table.insert(run.decorationOrder, control)
            end
            control:SetAlpha(0, true)
        end
        decorationApplied = true
        Hide(controls.displayGroup._windowGroup)
        for _, key in ipairs({'GlowTL', 'GlowTR', 'GlowBL', 'GlowBR', 'GlowL', 'GlowR', 'GlowT', 'GlowB',
                'DragTL', 'DragTR', 'DragBL', 'DragBR'}) do
            Hide(controls.miniMap[key])
        end
    end

    local function RestoreDecorations(run)
        local remaining = {}
        for _, control in ipairs(run.decorationOrder) do
            local ok, err = pcall(function()
                if not IsGone(control) then control:SetAlpha(1, true) end
            end)
            if ok then
                run.decorations[control] = nil
            else
                table.insert(remaining, control)
                Report('decoration restore failed', err)
            end
        end
        run.decorationOrder = remaining
        decorationApplied = table.getn(remaining) > 0
    end

    function controller:LayoutChanged()
        if active and currentRun and currentRun.live and borderOption:Get() then
            ApplyDecoration(currentRun)
        end
    end

    function controller:ManualToggle()
        if not active then
            if currentRun then currentRun.hiddenDisplay = nil end
            hiddenByZoom = false
            return
        end
        desiredVisible = prefs.GetFromCurrentProfile('stratview') == true
        hiddenByZoom = false
        if currentRun then currentRun.hiddenDisplay = nil end
        self:Update()
    end

    function controller:Update()
        local run = currentRun
        if not active or not run or not run.live then return end
        local display = minimap.controls.displayGroup
        local game = import('/lua/ui/game/gamemain.lua')
        if not display or game.gameUIHidden then return end
        local camera = GetCamera('WorldCamera')
        if not camera then return end
        local shouldHide = autoOption:Get() and desiredVisible and camera:GetZoom() > threshold
        if hiddenByZoom and run.hiddenDisplay ~= display then
            local previousDisplay = run.hiddenDisplay
            local ok, err = pcall(function()
                if desiredVisible and previousDisplay and not IsGone(previousDisplay) then previousDisplay:Show() end
            end)
            if not ok then Report('replaced display restore failed', err); return end
            run.hiddenDisplay = nil
            hiddenByZoom = false
        end
        if shouldHide and not hiddenByZoom then
            if not display:IsHidden() then
                run.hiddenDisplay = display
                hiddenByZoom = true
                display:Hide()
            end
        elseif not shouldHide and hiddenByZoom then
            if desiredVisible and run.hiddenDisplay then run.hiddenDisplay:Show() end
            run.hiddenDisplay = nil
            hiddenByZoom = false
        end
    end

    function controller:Start(owner)
        if currentRun then
            if currentRun.live or currentRun.cleaning then error('minimap is already active') end
            currentRun.stop()
            if currentRun then error('minimap cleanup is incomplete') end
        end
        local run = {live = true, cleaning = false, decorations = {}, decorationOrder = {}}
        currentRun = run
        active = true
        local ticker
        local autoChanged
        local borderChanged
        local function Stop()
            if run.done then return true end
            if run.cleaning then return false end
            run.cleaning = true
            run.live = false
            active = false
            if run.autoPending then
                local ok, err = pcall(function() autoOption.OnChanged:Remove(autoChanged) end)
                if ok then run.autoPending = false else Report('auto unbind failed', err) end
            end
            if run.borderPending then
                local ok, err = pcall(function() borderOption.OnChanged:Remove(borderChanged) end)
                if ok then run.borderPending = false else Report('border unbind failed', err) end
            end
            if run.hiddenDisplay then
                local display = run.hiddenDisplay
                local ok, err = pcall(function()
                    if desiredVisible and not IsGone(display) then display:Show() end
                end)
                if ok then run.hiddenDisplay = nil; hiddenByZoom = false
                else Report('visibility restore failed', err) end
            end
            RestoreDecorations(run)
            if run.stopTicker then
                local ok, err = pcall(function() ticker:SetNeedsFrameUpdate(false) end)
                if ok then run.stopTicker = false else Report('ticker stop failed', err) end
            end
            if run.destroyTicker then
                local ok, err = pcall(function() ticker:Destroy() end)
                if ok then run.destroyTicker = false; run.stopTicker = false
                else Report('ticker destroy failed', err) end
            end
            run.cleaning = false
            if not run.autoPending and not run.borderPending and not run.hiddenDisplay
                and table.getn(run.decorationOrder) == 0 and not run.stopTicker and not run.destroyTicker then
                run.done = true
                if currentRun == run then currentRun = nil end
                return true
            end
            return false
        end
        run.stop = Stop
        local ok, startError = pcall(function()
            desiredVisible = prefs.GetFromCurrentProfile('stratview') == true
            local Group = import('/lua/maui/group.lua').Group
            ticker = Group(owner)
            run.stopTicker = true
            run.destroyTicker = true
            ticker:DisableHitTest()
            local elapsed = 0
            ticker.OnFrame = function(self, delta)
                if not run.live or currentRun ~= run then return end
                elapsed = elapsed + delta
                if elapsed >= 0.15 then
                    elapsed = 0
                    controller:Update()
                    self:SetNeedsFrameUpdate(autoOption:Get() or hiddenByZoom)
                end
            end
            autoChanged = function()
                if not run.live or currentRun ~= run then return end
                controller:Update()
                ticker:SetNeedsFrameUpdate(autoOption:Get() or hiddenByZoom)
            end
            borderChanged = function()
                if not run.live or currentRun ~= run then return end
                if borderOption:Get() then
                    ApplyDecoration(run)
                elseif decorationApplied then
                    RestoreDecorations(run)
                end
            end
            run.autoPending = true
            autoOption.OnChanged:Add(autoChanged)
            run.borderPending = true
            borderOption.OnChanged:Add(borderChanged)
            borderChanged()
            autoChanged()
        end)
        if not ok then
            Stop()
            error(startError)
        end
        return Stop
    end
    return controller
end
