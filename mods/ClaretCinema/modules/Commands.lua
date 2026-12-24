Choices = {
    {id = 'mode', label = 'cinema.toggle'},
    {id = 'hud', label = 'cinema.hud'},
    {id = 'icons', label = 'cinema.icons'},
    {id = 'force_reset', label = 'cinema.force_reset'},
    {id = 'free', label = 'cinema.free'},
    {id = 'reset', label = 'cinema.reset'},
    {id = 'ease', label = 'cinema.ease'},
    {id = 'decals', label = 'cinema.decals'},
    {id = 'boxes', label = 'cinema.boxes'},
    {id = 'move_origin', label = 'cinema.bind_move_origin', group = 'move'},
    {id = 'move_target', label = 'cinema.bind_move_target', group = 'move'},
    {id = 'move_append', label = 'cinema.bind_move_append', group = 'move'},
    {id = 'move_remove_last', label = 'cinema.bind_move_remove_last', group = 'move'},
    {id = 'move_clear', label = 'cinema.bind_move_clear', group = 'move'},
    {id = 'move_jump_origin', label = 'cinema.bind_move_jump_origin', group = 'move'},
    {id = 'move_jump_target', label = 'cinema.bind_move_jump_target', group = 'move'},
    {id = 'move_play', label = 'cinema.bind_move_play', group = 'move'},
    {id = 'move_next', label = 'cinema.bind_move_next', group = 'move'},
    {id = 'move_cursor', label = 'cinema.bind_move_cursor', group = 'move'},
    {id = 'pan_origin', label = 'cinema.bind_pan_origin', group = 'pan'},
    {id = 'pan_play', label = 'cinema.bind_pan_play', group = 'pan'},
    {id = 'spin_origin', label = 'cinema.bind_spin_origin', group = 'spin'},
    {id = 'spin_play', label = 'cinema.bind_spin_play', group = 'spin'},
    {id = 'motion_stop', label = 'cinema.bind_motion_stop', group = 'motion'},
}

local console = {free = 'cam_Free', decals = 'ren_IgnoreDecalLOD', boxes = 'ren_SelectBoxes'}
local zoomRates = {vanilla = {'5', '0.5'}, standard = {'4', '0.4'}, smooth = {'2.5', '0.25'}}

function IsZoomMode(mode) return zoomRates[mode] ~= nil end

function Create(cursor, visibilityChanged)
    local changed = {}
    local manual, flight, cursorHidden
    local panels, bars, strategic, icons
    local zoomMode, zoomDirty = 'vanilla', false
    local flightGeneration = 0
    local controls = {}

    -- HideGameUI('on') toggles an already hidden HUD back on. Only undo our own hide.
    local function ApplyView(target)
        local onlyIcons, blank = target == 'icons', target == 'hud'
        if onlyIcons or panels then
            local game = import('/lua/ui/game/gamemain.lua')
            if onlyIcons and not game.gameUIHidden then
                panels = true
                game.HideGameUI('on')
            elseif not onlyIcons and panels then
                if game.gameUIHidden then game.HideGameUI('off') end
                panels = false
            end
        end
        if onlyIcons and strategic == nil then
            local option = import('/lua/user/prefs.lua').GetOption('strat_icons_always_on')
            strategic = (option == 1 or option == true) and 1 or 0
            ConExecute('ui_AlwaysRenderStrategicIcons 1')
        elseif not onlyIcons and strategic ~= nil then
            ConExecute('ui_AlwaysRenderStrategicIcons ' .. strategic)
            strategic = nil
        end
        if onlyIcons ~= (bars == true) then
            ConExecute(onlyIcons and 'UI_RenderUnitBars false' or 'UI_RenderUnitBars true')
            bars = onlyIcons
        end
        if blank ~= (icons == true) then
            ConExecute(blank and 'ui_RenderIcons false' or 'ui_RenderIcons true')
            icons = blank
        end
        if blank ~= (changed.hud == true) then
            ConExecute(blank and 'ren_UI false' or 'ren_UI true')
            changed.hud = blank
        end
        changed.icons = onlyIcons
        if visibilityChanged then visibilityChanged(target ~= nil) end
    end

    local function SetView(target)
        local ok, message = pcall(ApplyView, target)
        if not ok then WARN('[ClaretCinema] HUD: ' .. tostring(message)) end
        if cursor then
            if target and not cursorHidden then
                cursorHidden = true
                local success, hidden = pcall(cursor.Hide)
                if success then cursorHidden = hidden == true else ok = false end
            elseif not target and cursorHidden then
                if pcall(cursor.Show) then cursorHidden = false else ok = false end
            end
        end
        return ok, not ok and 'cinema.hud_restore_failed' or nil
    end

    local function Run(id)
        if id == 'reset' then
            local camera = GetCamera('WorldCamera')
            camera:Reset()
            camera:RevertRotation()
            return
        elseif id == 'ease' then
            local camera = GetCamera('WorldCamera')
            if changed.ease then camera:EnableEaseInOut() else camera:DisableEaseInOut() end
        elseif console[id] then
            ConExecute(console[id])
        else
            return
        end
        changed[id] = not changed[id]
    end

    function controls.Run(id)
        if id == 'hud' or id == 'icons' then
            local target
            if (flight or manual) ~= id then target = id end
            local ok, message = SetView(target)
            if ok then manual, flight = target, nil
            else SetView(flight or manual) end
            return ok, message
        end
        local ok, message = pcall(Run, id)
        if not ok then WARN('[ClaretCinema] Command ' .. id .. ' failed: ' .. tostring(message)) end
        return ok, not ok and 'cinema.camera_unavailable' or nil
    end

    function controls.GetChanged(id)
        return changed[id] == true
    end
    local function ApplyZoomRate(mode)
        local rates = zoomRates[mode]
        ConExecute('cam_ZoomSpeedLarge ' .. rates[1])
        ConExecute('cam_ZoomSpeedSmall ' .. rates[2])
    end

    function controls.GetZoomMode() return zoomMode end

    function controls.SetZoomMode(mode)
        if not IsZoomMode(mode) then return false, 'cinema.camera_unavailable' end
        if mode == zoomMode and not zoomDirty then return true end
        local ok, problem = pcall(ApplyZoomRate, mode)
        if ok then
            zoomMode, zoomDirty = mode, false
            return true
        end
        zoomDirty = not pcall(ApplyZoomRate, zoomMode)
        WARN('[ClaretCinema] Zoom rate: ' .. tostring(problem))
        return false, 'cinema.camera_unavailable'
    end
    function controls.GetFlightGeneration() return flightGeneration end
    function controls.InvalidateRetries() flightGeneration = flightGeneration + 1 end

    function controls.BeginFlight(view)
        if flight then
            local ok, message = controls.EndFlight()
            if not ok then return false, message end
        end
        flightGeneration = flightGeneration + 1
        flight = view == 'icons' and 'icons' or 'hud'
        local ok, message = SetView(flight)
        if not ok then controls.EndFlight() end
        return ok, message
    end

    function controls.EndFlight()
        local ok, message = SetView(manual)
        if ok then flight = nil end
        return ok, message
    end

    function controls.Restore()
        manual = nil
        local ok = controls.EndFlight()
        for _, choice in ipairs(Choices) do
            if changed[choice.id] and choice.id ~= 'hud' and choice.id ~= 'icons' then
                local success = controls.Run(choice.id)
                if not success then ok = false end
            end
        end
        return ok
    end

    return controls
end
