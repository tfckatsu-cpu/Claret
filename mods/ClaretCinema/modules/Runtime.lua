local current
local controls, director
local replay
local pendingOwner, pendingRecover
local path = '/mods/ClaretCinema/modules/Runtime.lua'
local listeners = {}
local dockListeners = {}
local dockPreferences
local preference = 'ClaretCinemaBindings'
local settings = {actions = {hud = 'H'}}
local autoHideHud = false
local stagingDefaults = {
    {'faf:track_unit', 'R', 'T'},
    {'faf:debug_create_unit', 'Alt-F2', 'Ctrl-Shift-U'},
    {'faf:debug_copy_units', 'Ctrl-C'},
    {'faf:debug_paste_units', 'Ctrl-V'},
    {'motion_stop', 'Ctrl-X'},
}
local defaults = {
    move_origin = 'Ctrl-Q',
    move_jump_origin = 'Ctrl-A', move_jump_target = 'Ctrl-S', move_play = 'Ctrl-Z',
    move_append = 'Ctrl-W', pan_play = 'Ctrl-P', spin_play = 'Ctrl-R',
    free = 'Ctrl-F', reset = 'Ctrl-Backspace',
    ['faf:pause'] = 'Pause', ['faf:decrease_game_speed'] = 'NumMinus', ['faf:increase_game_speed'] = 'NumPlus',
}
local addedDefaults = {
    move_next = 'V', force_reset = 'Ctrl-CapsLock', icons = 'Shift-H',
    ['faf:speed_down'] = 'Minus', ['faf:speed_up'] = 'Equals', ['faf:speed_plus'] = 'Shift-Equals',
    ['faf:reset_game_speed'] = 'Backspace',
}
local commands = import('/mods/ClaretCinema/modules/Commands.lua')
local nativeActions = import('/mods/ClaretCinema/modules/NativeActions.lua')
local choices = commands.Choices
local choicesById = {}
local menuAction = 'UI_Lua import("/mods/ClaretCore/modules/MenuKey.lua").Open()'

local function IsMenuAction(definition)
    return type(definition) == 'table' and definition.action == menuAction
end

local function Binding(action)
    return {action = 'UI_Lua import("' .. path .. '").' .. action .. '()', category = 'camera'}
end

local function ActionLayout(actions)
    local result = {}
    for id, key in pairs(actions) do
        local choice = choicesById[id]
        if key ~= '' and choice and not choice.reason then
            result[key] = not nativeActions.GuardedCommand(id) and choice.definition
                or {action = string.format('UI_Lua import("%s").Perform(%q)', path, id), category = 'camera'}
        end
    end
    return result
end

local function CopyPreferences(saved)
    local result = {actions = {}}
    if type(saved) == 'table' then
        for field, value in pairs(saved) do if field ~= 'actions' then result[field] = value end end
        if type(saved.actions) == 'table' then
            for id, key in pairs(saved.actions) do result.actions[id] = key end
        end
    end
    return result
end

local function SaveInitial(prefs, initial, previous)
    local ok, message = pcall(function()
        prefs.SetToCurrentProfile(preference, initial)
        SavePreferences()
    end)
    if not ok then
        WARN('[ClaretCinema] Default binding save failed: ' .. tostring(message))
        local restored, reason = pcall(prefs.SetToCurrentProfile, preference, previous)
        if not restored then WARN('[ClaretCinema] Default binding rollback failed: ' .. tostring(reason)) end
    end
    return ok
end

local function SetDefaults(profile, mapper, legacy, complete)
    local reserved = {}
    local function Key(chord) return string.lower(mapper.NormalizeKeyBinding(chord)) end
    local function Reserve(chord)
        if type(chord) == 'string' and chord ~= '' then
            local key = Key(chord)
            reserved[key] = (reserved[key] or 0) + 1
        end
    end
    Reserve(profile.toggle)
    if current then Reserve(current.Key()) end
    if profile.actions.hud == nil then Reserve(legacy or 'H') end
    for _, chord in pairs(profile.actions) do Reserve(chord) end
    for _, map in ipairs({mapper.GetCurrentKeyMap(), mapper.GetUserDebugKeyMap()}) do
        for chord, id in pairs(map) do
            if id == 'ClaretCore_OpenMenu' then Reserve(chord) end
        end
    end
    local function Fill(map)
        for id, desired in pairs(map) do
            if choicesById[id] and profile.actions[id] == nil and not reserved[Key(desired)] and not IsMenuChord(desired) then
                profile.actions[id] = desired
                Reserve(desired)
            end
        end
    end
    Fill(addedDefaults)
    profile.routeDefaults = 1
    if complete then Fill(defaults) end
    if profile.stagingDefaults and not complete then return end
    for _, info in ipairs(stagingDefaults) do
        local id, desired, former = info[1], info[2], info[3]
        local old, choice = profile.actions[id], choicesById[id]
        local known = choice and (id == 'motion_stop'
            or choice.definition and choice.definition.action == nativeActions.GuardedCommand(id))
        local migrate = not profile.stagingDefaults and former and old == former and reserved[Key(old)] == 1
        if known and (old == nil or migrate) and not reserved[Key(desired)] and not IsMenuChord(desired) then
            profile.actions[id] = desired
            Reserve(desired)
        end
    end
    profile.stagingDefaults = 1
end

local function Changed(kind, ok, message)
    for _, callback in pairs(listeners) do
        local success, failure = pcall(callback, kind, ok, message)
        if not success then WARN('[ClaretCinema] Keyboard refresh failed: ' .. tostring(failure)) end
    end
end

function Subscribe(owner, callback) listeners[owner] = callback end
function Unsubscribe(owner) listeners[owner] = nil end
function GetChoices() return choices end
function GetDirector() return director end
function GetAutoHideHud() return autoHideHud end
function SubscribeDock(owner, callback) dockListeners[owner] = callback end
function UnsubscribeDock(owner) dockListeners[owner] = nil end
function GetDockSettings()
    if dockPreferences then return dockPreferences.Get() end
    return {side = 'left', locked = true, scale = 100}
end
function SetDockSettings(candidate)
    if not dockPreferences then return false, 'cinema.save_failed' end
    local ok, reason = dockPreferences.Set(candidate)
    if not ok and reason == 'rollback' then WARN('[ClaretCinema] Dock preference rollback failed') end
    return ok, not ok and (reason == 'read' and 'cinema.dock_read_failed'
        or reason == 'quarantine' and 'cinema.dock_quarantine'
        or reason == 'rollback' and 'cinema.dock_rollback' or 'cinema.dock_save_failed') or nil
end
function GetCommandChanged(id) return controls and controls.GetChanged(id) or false end

function SetAutoHideHud(value)
    local prefs = import('/lua/user/prefs.lua')
    local previous = prefs.GetFromCurrentProfile('ClaretCinemaAutoHideHud')
    if value ~= true and value ~= false and value ~= 'icons' then return false, 'cinema.save_failed' end
    local ok, message = pcall(function()
        prefs.SetToCurrentProfile('ClaretCinemaAutoHideHud', value)
        SavePreferences()
    end)
    if not ok then
        pcall(prefs.SetToCurrentProfile, 'ClaretCinemaAutoHideHud', previous)
        WARN('[ClaretCinema] Auto-hide save failed: ' .. tostring(message))
        return false, 'cinema.save_failed'
    end
    autoHideHud = value
    Changed()
    return true
end
function GetChord(id)
    if id == 'mode' then return current and current.Key() end
    local chord = settings.actions[id]
    if not chord or chord == '' then return nil end
    return chord, IsMenuChord(chord)
end

function GetState()
    return current and current.IsActive() or false, current and current.Key()
end

function IsMenuChord(chord)
    return current and current.KeepsKey(chord) or false
end

function GetAssignment(chord)
    if not current then return nil end
    if current.SameKey(chord, current.Key()) then return 'mode' end
    for id, key in pairs(settings.actions) do
        if key ~= '' and current.SameKey(chord, key) then return id end
    end
end

function GetNormalAction(chord)
    if not current or not current.NormalHasKey(chord) then return nil, false end
    local mapper = import('/lua/keymap/keymapper.lua')
    local normalized = mapper.NormalizeKeyBinding(chord)
    for key, action in pairs(mapper.GetCurrentKeyMap()) do
        if mapper.NormalizeKeyBinding(key) == normalized then
            return mapper.GetActionName(action), true
        end
    end
    return nil, true
end

local function RecoverBindings()
    local ok, detail = current.Disable(false)
    if not current.IsActive() then
        director.Stop()
        controls.Restore()
        local configured, reason = current.Configure(ActionLayout(settings.actions), settings.toggle)
        if not configured then ok, detail = false, reason end
    end
    if not ok then WARN('[ClaretCinema] Binding recovery failed: ' .. tostring(detail)) end
    Changed('bindings')
    return false, 'cinema.binding_recovery'
end

local function Commit(candidate, persisted, prefs, saved)
    local attemptedSave
    local function Persist()
        attemptedSave = true
        return pcall(function()
            prefs.SetToCurrentProfile(preference, persisted)
            SavePreferences()
        end)
    end
    local function RevertPreference()
        local reverted, rollbackError = pcall(prefs.SetToCurrentProfile, preference, saved)
        if not reverted then WARN('[ClaretCinema] Preference rollback failed: ' .. tostring(rollbackError)) end
        return reverted
    end
    local wasActive = current.IsActive()
    local configured, detail, rollbackFailed = current.Configure(
        ActionLayout(candidate.actions), candidate.toggle, wasActive and Persist or nil)
    if not configured then
        local reverted = not attemptedSave or RevertPreference()
        WARN('[ClaretCinema] Binding update failed: ' .. tostring(detail))
        if rollbackFailed then return RecoverBindings() end
        if not reverted then return false, 'cinema.binding_recovery' end
        if attemptedSave then return false, 'cinema.save_failed' end
        return false, 'cinema.switch_failed'
    end
    if not wasActive then
        local ok, message = Persist()
        if not ok then
            local restored, restoreError = current.Configure(ActionLayout(settings.actions), settings.toggle)
            local reverted = RevertPreference()
            WARN('[ClaretCinema] Binding save failed: ' .. tostring(message))
            if not restored then
                WARN('[ClaretCinema] Map rollback failed: ' .. tostring(restoreError))
                return RecoverBindings()
            end
            return false, reverted and 'cinema.save_failed' or 'cinema.binding_recovery'
        end
    end
    settings = candidate
    Changed()
    return true
end

local function SaveBindings(candidate, id, key)
    local prefs = import('/lua/user/prefs.lua')
    local read, saved = pcall(prefs.GetFromCurrentProfile, preference)
    if not read then return false, 'cinema.save_failed' end
    if saved ~= nil and (type(saved) ~= 'table' or saved.actions ~= nil and type(saved.actions) ~= 'table') then
        return false, 'cinema.bindings_quarantine'
    end
    local persisted = CopyPreferences(saved)
    if id then
        if id == 'mode' then persisted.toggle = candidate.toggle else persisted.actions[id] = key end
    else
        -- Explicit upgrade only: old W meant "replace B", never reinterpret it at startup.
        local actions = persisted.actions
        local function Free(chord)
            if IsMenuChord(chord) or current.SameKey(current.Key(), chord) or current.SameKey(settings.toggle, chord) then return false end
            for _, value in pairs(actions) do
                if type(value) == 'string' and value ~= '' and current.SameKey(value, chord) then return false end
            end
            return true
        end
        if actions.move_target == 'Ctrl-W' and (actions.move_append == 'Ctrl-E' or actions.move_append == nil)
            and not IsMenuChord('Ctrl-W') then
            actions.move_target, actions.move_append = nil, 'Ctrl-W'
            candidate.actions.move_target = nil
        end
        for _, suffix in ipairs({'C', 'V'}) do
            local action = suffix == 'C' and 'faf:debug_copy_units' or 'faf:debug_paste_units'
            if actions[action] == 'Ctrl-Shift-' .. suffix and Free('Ctrl-' .. suffix) then
                actions[action] = 'Ctrl-' .. suffix
            end
        end
        SetDefaults(persisted, import('/lua/keymap/keymapper.lua'), prefs.GetFromCurrentProfile('ClaretCinemaHudKey'), true)
        for action, value in pairs(actions) do
            if choicesById[action] and (not saved or not saved.actions or value ~= saved.actions[action]) then
                candidate.actions[action] = value
            end
        end
    end
    return Commit(candidate, persisted, prefs, saved)
end

function ApplyDefaults()
    if not current then return false, 'cinema.map_wait' end
    return SaveBindings(CopyPreferences(settings))
end

function Assign(id, key)
    if not current then return false, 'cinema.map_wait' end
    if id == 'mode' and current.IsActive() then return false, 'cinema.turn_off_to_edit' end
    local layout = import('/mods/ClaretCinema/modules/KeyboardLayout.lua')
    if key ~= '' and not layout.IsAssignable(key) then return false, 'cinema.reserved' end
    local choice = choicesById[id]
    if not choice then return false, 'cinema.reserved' end
    if key ~= '' and choice.reason then return false, choice.reason end
    local candidate = {toggle = settings.toggle, actions = {}}
    for action, chord in pairs(settings.actions) do candidate.actions[action] = chord end
    if id == 'mode' then
        if key ~= '' and current.NormalHasKey(key) then return false, 'cinema.toggle_busy' end
        local assigned = GetAssignment(key)
        if assigned and assigned ~= 'mode' then return false, 'cinema.chord_busy' end
        candidate.toggle = key ~= '' and key or nil
        if candidate.toggle == settings.toggle then return true end
    else
        if key ~= '' and IsMenuChord(key) then return false, 'cinema.menu_reserved' end
        if key ~= '' and (current.SameKey(key, current.Key()) or current.SameKey(key, settings.toggle)) then
            return false, 'cinema.reserved'
        end
        local assigned = GetAssignment(key)
        if assigned and assigned ~= id then return false, 'cinema.chord_busy' end
        if key == candidate.actions[id] then return true end
        candidate.actions[id] = key
    end

    return SaveBindings(candidate, id, key)
end

function Clear(chord)
    local id = GetAssignment(chord)
    if not id then return true end
    return Assign(id, '')
end

local function RunNative(id, command, debugOnly)
    local choice = choicesById[id]
    if not choice then return false, 'cinema.native_missing' end
    if debugOnly
        and (replay ~= false or SessionIsMultiplayer() ~= false or DebugFacilitiesEnabled() ~= true) then
        return false, 'cinema.needs_offline_debug'
    end
    if choice.reason then return false, choice.reason end
    if not choice.definition or choice.definition.action ~= command then return false, 'cinema.native_missing' end
    if id == 'faf:track_unit' or id == 'faf:debug_create_unit' then
        local stopped, problem = director.Stop()
        if not stopped then return false, problem end
    end
    local ok, message = pcall(ConExecute, command)
    if not ok then WARN('[ClaretCinema] Native command failed: ' .. tostring(message)) end
    return ok, not ok and 'cinema.camera_unavailable' or nil
end

function RunDrawer(id)
    if not current then return false, 'cinema.camera_unavailable' end
    if id == 'move_append' then
        local ok, message = director.SavePoint()
        if ok then Changed('pose', true, director.LastPoint()) end
        return ok, message
    end
    local tab = id == 'move_origin' and 'move' or id == 'move_target' and 'move'
        or id == 'pan_origin' and 'pan' or id == 'spin_origin' and 'spin'
    if tab then
        local ok, message = director.Capture(tab, id == 'move_target' and 'target' or 'origin')
        if ok then
            if tab == 'move' then Changed('pose', true, id == 'move_target' and 2 or 1)
            else Changed() end
        end
        return ok, message
    elseif id == 'move_play' or id == 'pan_play' or id == 'spin_play' then
        return director.Play(id == 'move_play' and 'move' or id == 'pan_play' and 'pan' or 'spin', false)
    elseif id == 'move_next' then
        return director.Next()
    elseif id == 'force_reset' then
        local stopped = director.Stop(true)
        controls.InvalidateRetries()
        local restored = controls.Restore()
        local visual = director.ResetVisual()
        local reset = controls.Run('reset')
        if not restored then return false, 'cinema.hud_restore_failed' end
        if not stopped or not visual or not reset then return false, 'cinema.camera_unavailable' end
        return true
    elseif id == 'motion_stop' then
        local ok, message = director.Stop()
        if not ok then return false, message end
        return controls.EndFlight()
    elseif id == 'move_jump_origin' or id == 'move_jump_target' then
        return director.Jump('move', id == 'move_jump_origin' and 'origin' or 'target')
    end
    if (id == 'hud' or id == 'icons') and not current.IsActive() then return false, 'cinema.enable_for_hud' end
    if id == 'reset' or id == 'free' then
        local ok, message = director.Stop()
        if not ok then return false, message end
    end
    return controls.Run(id)
end

function Perform(id)
    if current and current.IsActive() then
        local command, debugOnly = nativeActions.GuardedCommand(id)
        local ok, message
        if command then ok, message = RunNative(id, command, debugOnly)
        else ok, message = RunDrawer(id) end
        Changed('action', ok, message)
        return ok, message
    end
end

function Toggle()
    if not current or not current.Key() then return false, 'cinema.map_wait' end
    local ok, message
    if current.IsActive() then
        director.Stop()
        controls.Restore()
        ok, message = current.Disable(false)
        if not current.IsActive() then
            local configured, reason = current.Configure(ActionLayout(settings.actions), settings.toggle)
            if not configured then ok, message = false, reason end
        end
    elseif current.OwnsHooks() then
        ok, message = current.Enable()
    else
        ok, message = false, 'Another mod replaced the key map hooks'
    end
    if ok then
        LOG('[ClaretCinema] Input mode ' .. (current.IsActive() and 'ON' or 'OFF'))
    else
        WARN('[ClaretCinema] ' .. tostring(message))
    end
    Changed()
    return ok, not ok and 'cinema.switch_failed' or nil
end

function Start(isReplay)
    if current then return end
    if pendingOwner then
        if not pendingOwner.EndFlight() and not pendingRecover(pendingOwner) then
            WARN('[ClaretCinema] Previous cursor or HUD cleanup is still pending; Cinema was not started.')
            return
        end
        pendingOwner, pendingRecover = nil, nil
    end
    local mapper = import('/lua/keymap/keymapper.lua')
    replay = isReplay
    choices = nativeActions.Build(
        commands.Choices, mapper, isReplay, SessionIsMultiplayer(), DebugFacilitiesEnabled()
    )
    choicesById = {}
    for _, choice in ipairs(choices) do choicesById[choice.id] = choice end
    local layout = import('/mods/ClaretCinema/modules/KeyboardLayout.lua')
    local prefs = import('/lua/user/prefs.lua')
    local view = prefs.GetFromCurrentProfile('ClaretCinemaAutoHideHud')
    autoHideHud = view == 'icons' and 'icons' or view == true
    dockPreferences = import('/mods/ClaretCinema/modules/DockPreferences.lua').Create(prefs, SavePreferences, function()
        for _, callback in pairs(dockListeners) do
            local ok, message = pcall(callback)
            if not ok then WARN('[ClaretCinema] Dock refresh failed: ' .. tostring(message)) end
        end
    end)
    local saved = prefs.GetFromCurrentProfile(preference)
    local legacy = prefs.GetFromCurrentProfile('ClaretCinemaHudKey')
    if saved == nil and (legacy == '' or layout.IsAssignable(legacy))
        or type(saved) == 'table' and (saved.actions == nil or type(saved.actions) == 'table')
            and (saved.stagingDefaults == nil or saved.routeDefaults == nil) then
        local updated = CopyPreferences(saved)
        SetDefaults(updated, mapper, legacy, false)
        if SaveInitial(prefs, updated, saved) then saved = updated end
    end
    settings = {actions = {}}
    local occupied = {}
    if type(saved) == 'table' and layout.IsAssignable(saved.toggle) then
        settings.toggle = saved.toggle
        occupied[saved.toggle] = true
    end
    local stored = type(saved) == 'table' and type(saved.actions) == 'table' and saved.actions or {}
    for _, choice in ipairs(choices) do
        local id = choice.id
        local key = stored[id]
        if id == 'hud' and key == nil then key = (legacy == '' or layout.IsAssignable(legacy)) and legacy or 'H' end
        if id ~= 'mode' and (key == '' or layout.IsAssignable(key) and not occupied[key]) then
            settings.actions[id] = key
            if key ~= '' then occupied[key] = true end
        end
    end
    -- Initialize general defaults only for a fresh profile.
    if saved == nil and legacy == nil then
        local initial = {actions = {}}
        for id, key in pairs(settings.actions) do initial.actions[id] = key end
        SetDefaults(initial, mapper, legacy, true)
        if SaveInitial(prefs, initial, saved) then
            settings.actions = initial.actions
        end
    end
    local ownedCursor
    controls = commands.Create({
        Hide = function()
            local world = import('/lua/ui/game/worldview.lua')
            if world.IsInputLocked() then return false end
            ownedCursor = GetCursor()
            ownedCursor:Hide()
            return true
        end,
        Show = function()
            local world = import('/lua/ui/game/worldview.lua')
            if not world.IsInputLocked() and GetCursor() == ownedCursor then ownedCursor:Show() end
        end,
    }, function(hidden) Changed('visibility', not hidden) end)
    local function RestoreFlight(owner)
        local ok = owner.EndFlight()
        if not ok then
            local generation = owner.GetFlightGeneration()
            Changed('action', false, 'cinema.hud_restore_failed')
            ForkThread(function()
                for attempt = 1, 2 do
                    WaitFrames(1)
                    if controls ~= owner or owner.GetFlightGeneration() ~= generation then return end
                    if owner.EndFlight() then return end
                end
            end)
        end
        return ok
    end
    director = import('/mods/ClaretCinema/modules/Director.lua').Create(
        function() return GetCamera('WorldCamera') end,
        function(seconds, callback)
            ForkThread(function() WaitSeconds(seconds); callback() end)
        end,
        function(command) return ConExecute(command) end,
        function(step)
            ForkThread(function()
                while true do
                    WaitFrames(1)
                    if not step() then return end
                end
            end)
        end,
        function() return GetSystemTimeSeconds() end,
        function(starting, waiting)
            if starting then
                if autoHideHud then
                    if waiting then
                        local nextKey, blocked = GetChord('move_next')
                        if not GetState() or not nextKey or blocked then return false end
                    end
                    local ok, message = controls.BeginFlight(autoHideHud)
                    if not ok then RestoreFlight(controls) end
                    return ok, message
                end
                return false
            end
            RestoreFlight(controls)
        end
    )
    local original = {Clear = IN_ClearKeyMap, Add = IN_AddKeyMapTable, Remove = IN_RemoveKeyMapTable}
    local mode = import('/mods/ClaretCinema/modules/InputMode.lua').Create(
        original,
        function(key) return string.lower(mapper.NormalizeKeyBinding(key)) end,
        {'F9', 'Alt-9', 'Ctrl-Alt-F9', 'Ctrl-Alt-F8', 'Ctrl-Alt-F7'},
        Binding('Toggle'),
        ActionLayout(settings.actions),
        IsMenuAction
    )
    mode.Configure(ActionLayout(settings.actions), settings.toggle)
    local closed = false
    local function Clear()
        if closed then return original.Clear() end
        local before = mode.Key()
        local ok, message = mode.Clear()
        if ok == false then WARN('[ClaretCinema] ' .. tostring(message)) end
        Changed('bindings')
    end
    local function Add(batch)
        if closed then return original.Add(batch) end
        local before = mode.Key()
        local ok, message = mode.Add(batch)
        if ok == false then WARN('[ClaretCinema] ' .. tostring(message)) end
        if not mode.IsActive() and mode.Key() and before ~= mode.Key() then
            LOG('[ClaretCinema] Toggle: ' .. mode.Key())
        end
        Changed('bindings')
    end
    local function Remove(batch)
        if closed then return original.Remove(batch) end
        local before = mode.Key()
        local ok, message = mode.Remove(batch)
        if ok == false then WARN('[ClaretCinema] ' .. tostring(message)) end
        Changed('bindings')
    end
    function mode.OwnsHooks()
        return IN_ClearKeyMap == Clear and IN_AddKeyMapTable == Add and IN_RemoveKeyMapTable == Remove
    end

    -- The engine does not expose the installed binding table through its Lua
    -- key-map API. Observe the same writes FAF and UI mods use from the next clear.
    rawset(_G, 'IN_ClearKeyMap', Clear)
    rawset(_G, 'IN_AddKeyMapTable', Add)
    rawset(_G, 'IN_RemoveKeyMapTable', Remove)
    current = mode

    return function()
        if closed then return end
        director.Destroy()
        controls.InvalidateRetries()
        controls.Restore()
        if not RestoreFlight(controls) then
            pendingOwner, pendingRecover = controls, RestoreFlight
        end
        local ok, message = mode.Disable(true)
        if not ok then
            WARN('[ClaretCinema] Could not restore the keyboard on teardown: ' .. tostring(message))
            return
        end
        closed = true
        if IN_ClearKeyMap == Clear then rawset(_G, 'IN_ClearKeyMap', original.Clear) end
        if IN_AddKeyMapTable == Add then rawset(_G, 'IN_AddKeyMapTable', original.Add) end
        if IN_RemoveKeyMapTable == Remove then rawset(_G, 'IN_RemoveKeyMapTable', original.Remove) end
        current, director = nil, nil
    end
end
