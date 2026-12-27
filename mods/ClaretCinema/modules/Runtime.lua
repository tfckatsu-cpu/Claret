local current
local controls, director
local replay, starts, caster, reservedReplayChord
local commanderSurvey
local openingStarts, cancelOpeningSurvey

local liveObserver = false
function CanCast()
    return replay == true and SessionIsReplay() == true or liveObserver and IsObserver() == true
end

function RememberStarts(positions)
    if not CanCast() or type(positions) ~= 'table' then return end
    starts = import('/mods/ClaretCinema/modules/Caster.lua').MergeRevealedStarts(starts, positions)
end
local pendingOwner, pendingRecover
local path = '/mods/ClaretCinema/modules/Runtime.lua'
local listeners = {}
local dockListeners = {}
local dockPreferences
local preference = 'ClaretCinemaBindings'
local settings = {actions = {hud = 'H'}}
local autoHideHud = false
local zoomModePreference = 'ClaretCinemaZoomMode'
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
local casterDefaults = {caster = 'Alt-V'}
local cursorFlightDefault = {move_cursor = 'MiddleMouse'}
local routeShortcuts = {move_remove_last = 'Ctrl-E', move_clear = 'Alt-E'}
local scaleKeys = {player = 'ClaretCinemaCardScale', team = 'ClaretCinemaTeamScale', matchup = 'ClaretCinemaMatchupScale'}
local scales = {player = 100, team = 100, matchup = 100}
CardSize = {min = 100, max = 400, step = 5}
local function ValidCardScale(value)
    return type(value) == 'number' and value >= CardSize.min and value <= CardSize.max
        and math.mod(value - CardSize.min, CardSize.step) == 0
end
local commands = import('/mods/ClaretCinema/modules/Commands.lua')
local nativeActions = import('/mods/ClaretCinema/modules/NativeActions.lua')
local keyboard = import('/mods/ClaretCinema/modules/KeyboardLayout.lua')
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
        if key ~= '' and choice and not choice.reason
            and not (id == 'move_cursor' and keyboard.IsMiddleMouse(key))
            and (not caster or id == 'caster' or choice.group == 'replay'
                or id == 'move_next' or id == 'motion_stop' or id == 'force_reset') then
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

local function ReservesStoredChord(id)
    -- Keep retired experimental entries on disk, but never let them claim keys.
    return type(id) ~= 'string' or string.sub(id, 1, 7) ~= 'caster_' or choicesById[id] ~= nil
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
    for id, chord in pairs(profile.actions) do
        if ReservesStoredChord(id) then Reserve(chord) end
    end
    for _, map in ipairs({mapper.GetCurrentKeyMap(), mapper.GetUserDebugKeyMap()}) do
        for chord, id in pairs(map) do
            if id == 'ClaretCore_OpenMenu' then Reserve(chord) end
        end
    end
    local function Fill(map)
        for id, desired in pairs(map) do
            if (choicesById[id] or id == 'caster') and profile.actions[id] == nil
                and not reserved[Key(desired)] and not IsMenuChord(desired) then
                profile.actions[id] = desired
                Reserve(desired)
            end
        end
    end
    -- Store the replay shortcut even if the profile is first opened in a match.
    Fill(casterDefaults)
    Fill(cursorFlightDefault)
    if not profile.routeDefaults or profile.routeDefaults == 1 or profile.routeDefaults == 2 or complete then
        Fill(routeShortcuts)
    end
    if profile.routeDefaults == 1 or profile.routeDefaults == 2 then profile.routeDefaults = 3 end
    if profile.routeDefaults and profile.stagingDefaults and not complete then return end
    Fill(addedDefaults)
    if not profile.routeDefaults then profile.routeDefaults = 3 end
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
    if kind == 'bindings' and current and director then
        local key, blocked = GetChord('move_next')
        if not key or blocked then director.ReleaseStepHud() end
    end
    for _, callback in pairs(listeners) do
        local success, failure = pcall(callback, kind, ok, message)
        if not success then WARN('[ClaretCinema] Keyboard refresh failed: ' .. tostring(failure)) end
    end
end

function Subscribe(owner, callback) listeners[owner] = callback end
function Unsubscribe(owner) listeners[owner] = nil end
function GetChoices() return choices end
function GetDirector() return director end
function PrimaryViewChanged()
    if director then return director.RetireCamera() end
    return true
end

function GetAutoHideHud() return autoHideHud end
function IsCasterPresenting() return caster ~= nil or commanderSurvey ~= nil end
function SubscribeDock(owner, callback) dockListeners[owner] = callback end
function UnsubscribeDock(owner) dockListeners[owner] = nil end
local function NotifyDock(kind)
    local handled = false
    for _, callback in pairs(dockListeners) do
        local ok, result = pcall(callback, kind)
        if not ok then WARN('[ClaretCinema] Dock refresh failed: ' .. tostring(result))
        elseif result == true then handled = true end
    end
    return handled
end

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

local function SaveProfileValue(prefs, key, value, previous)
    local ok = pcall(function()
        prefs.SetToCurrentProfile(key, value)
        SavePreferences()
    end)
    if not ok and not pcall(prefs.SetToCurrentProfile, key, previous) then
        WARN('[ClaretCinema] Profile preference rollback failed: ' .. key)
    end
    return ok
end

function HighlightDock(once)
    if not once then return NotifyDock('highlight') end
    local prefs = import('/lua/user/prefs.lua')
    local key = 'ClaretCinemaDockHintSeen'
    local read, seen = pcall(prefs.GetFromCurrentProfile, key)
    if not read or (seen ~= nil and seen ~= false) then return false end
    if not NotifyDock('highlight') then return false end
    if not SaveProfileValue(prefs, key, true, seen) then
        WARN('[ClaretCinema] Could not save drawer hint dismissal')
    end
    return true
end

function GetZoomMode() return controls and controls.GetZoomMode() or 'vanilla' end

function SetZoomMode(mode)
    if not current or not CanCast() then return false, 'cinema.caster_replay' end
    if not commands.IsZoomMode(mode) then return false, 'cinema.camera_unavailable' end
    local prefs = import('/lua/user/prefs.lua')
    local read, previous = pcall(prefs.GetFromCurrentProfile, zoomModePreference)
    if not read or previous ~= nil and not commands.IsZoomMode(previous) then return false, 'cinema.save_failed' end
    local previousMode = controls.GetZoomMode()
    local ok, reason = controls.SetZoomMode(mode)
    if not ok then return false, reason end
    if mode ~= previous and not SaveProfileValue(prefs, zoomModePreference, mode, previous) then
        controls.SetZoomMode(previousMode)
        Changed()
        return false, 'cinema.save_failed'
    end
    Changed()
    return true
end

local classicKey = 'ClaretCinemaClassicVS'
local classicVS = false
local spawnCardsKey = 'ClaretCinemaShowSpawnCards'
local showSpawnCards = true
local mirrorTeamKey = 'ClaretCinemaMirrorSecondTeam'
local mirrorSecondTeam = true
local positionKeys = {player = 'ClaretCinemaPlayerCardPosition', team = 'ClaretCinemaTeamListPosition'}
local cardPositions = {}
local function ValidPosition(value)
    if type(value) ~= 'table' then return false end
    local x, y = value.x, value.y
    return type(x) == 'number' and type(y) == 'number' and x >= 0 and x <= 1 and y >= 0 and y <= 1
end

local function LoadCardSettings(prefs)
    classicVS = prefs.GetFromCurrentProfile(classicKey) == true
    local spawnRead, savedSpawnCards = pcall(prefs.GetFromCurrentProfile, spawnCardsKey)
    showSpawnCards = not spawnRead or savedSpawnCards ~= false
    local mirrorRead, savedMirror = pcall(prefs.GetFromCurrentProfile, mirrorTeamKey)
    mirrorSecondTeam = not mirrorRead or savedMirror ~= false
    for _, kind in ipairs({'player', 'team', 'matchup'}) do
        local read, saved = pcall(prefs.GetFromCurrentProfile, scaleKeys[kind])
        scales[kind] = read and ValidCardScale(saved) and saved or (kind == 'matchup' and scales.player or 100)
    end
    cardPositions = {}
    for kind, key in pairs(positionKeys) do
        local read, saved = pcall(prefs.GetFromCurrentProfile, key)
        if read and ValidPosition(saved) then cardPositions[kind] = {x = saved.x, y = saved.y} end
    end
end

function GetCardPosition(kind) return cardPositions[kind] end
function SetCardPosition(kind, value)
    local key = positionKeys[kind]
    if not key or value ~= nil and not ValidPosition(value) then return false, 'cinema.save_failed' end
    local prefs = import('/lua/user/prefs.lua')
    local read, previous = pcall(prefs.GetFromCurrentProfile, key)
    if not read or previous ~= nil and not ValidPosition(previous) then return false, 'cinema.save_failed' end
    if value == nil and previous == nil or value and previous and value.x == previous.x and value.y == previous.y then
        return true
    end
    local candidate = value and {x = value.x, y = value.y}
    if not SaveProfileValue(prefs, key, candidate, previous) then return false, 'cinema.save_failed' end
    cardPositions[kind] = candidate
    return true
end

function GetClassicVS() return classicVS end
function SetClassicVS(value)
    local prefs = import('/lua/user/prefs.lua')
    local read, previous = pcall(prefs.GetFromCurrentProfile, classicKey)
    if not read or type(value) ~= 'boolean' or previous ~= nil and type(previous) ~= 'boolean' then
        return false, 'cinema.save_failed'
    end
    if value == classicVS then return true end
    local ok = pcall(function()
        prefs.SetToCurrentProfile(classicKey, value)
        SavePreferences()
    end)
    if not ok then
        pcall(prefs.SetToCurrentProfile, classicKey, previous)
        return false, 'cinema.save_failed'
    end
    classicVS = value
    Changed()
    return true
end

function GetShowSpawnCards() return showSpawnCards end
function SetShowSpawnCards(value)
    if type(value) ~= 'boolean' then return false, 'cinema.save_failed' end
    local prefs = import('/lua/user/prefs.lua')
    local read, previous = pcall(prefs.GetFromCurrentProfile, spawnCardsKey)
    if not read or previous ~= nil and type(previous) ~= 'boolean' then return false, 'cinema.save_failed' end
    if value == showSpawnCards then return true end
    if not SaveProfileValue(prefs, spawnCardsKey, value, previous) then return false, 'cinema.save_failed' end
    showSpawnCards = value
    Changed()
    return true
end

function GetMirrorSecondTeam() return mirrorSecondTeam end
function SetMirrorSecondTeam(value)
    if type(value) ~= 'boolean' then return false, 'cinema.save_failed' end
    local prefs = import('/lua/user/prefs.lua')
    local read, previous = pcall(prefs.GetFromCurrentProfile, mirrorTeamKey)
    if not read or previous ~= nil and type(previous) ~= 'boolean' then return false, 'cinema.save_failed' end
    if value == mirrorSecondTeam then return true end
    if not SaveProfileValue(prefs, mirrorTeamKey, value, previous) then return false, 'cinema.save_failed' end
    mirrorSecondTeam = value
    Changed()
    return true
end

function GetCardScale(kind) return scales[kind or 'player'] end
function SetCardScale(value, kind)
    kind = kind or 'player'
    local key = scaleKeys[kind]
    if not key or not ValidCardScale(value) then return false, 'cinema.save_failed' end
    local prefs = import('/lua/user/prefs.lua')
    local read, previous = pcall(prefs.GetFromCurrentProfile, key)
    if not read or previous ~= nil and not ValidCardScale(previous) then return false, 'cinema.save_failed' end
    if value == scales[kind] then return true end
    -- Older profiles used the player size for VS. Preserve that value on the first independent edit.
    local split = false
    if kind == 'player' then
        local ok, stored = pcall(prefs.GetFromCurrentProfile, scaleKeys.matchup)
        if not ok then return false, 'cinema.save_failed' end
        split = stored == nil
    end
    local ok = pcall(function()
        if split then prefs.SetToCurrentProfile(scaleKeys.matchup, scales.matchup) end
        prefs.SetToCurrentProfile(key, value)
        SavePreferences()
    end)
    if not ok then
        pcall(prefs.SetToCurrentProfile, key, previous)
        if split then pcall(prefs.SetToCurrentProfile, scaleKeys.matchup, nil) end
        return false, 'cinema.save_failed'
    end
    scales[kind] = value
    Changed()
    return true
end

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

function CameraWheel(event)
    if not director then return false end
    local rotation, delta = event.WheelRotation, event.WheelDelta
    if type(rotation) ~= 'number' or rotation ~= rotation or rotation == 0 then return false end
    local steps = type(delta) == 'number' and delta > 0 and rotation / delta
        or (rotation > 0 and 1 or -1)
    return director.ZoomFlight(steps, GetZoomMode())
end

local function CanPointFlight()
    if not current or not director or not current.IsActive() or commanderSurvey
        or director.IsActive() and not director.IsPointFlight() then return false end
    local template = GetActiveBuildTemplate()
    return not template or not next(template)
end

local function PointDestination(view, x, y, minimap)
    local ok, position = pcall(function()
        return UnProject(view, Vector2(x, y))
    end)
    if ok and position then return position end
    if not minimap then return GetMouseWorldPos() end
end

local function FlyToCursor()
    if not CanPointFlight() then return false end
    local world = import('/lua/ui/game/worldview.lua')
    if world.IsInputLocked() then return false end
    local mouse = GetMouseScreenPos()
    if not mouse then return false end
    local views = world.GetWorldViews()
    local x, y, minimap = mouse[1], mouse[2], views.MiniMap
    if minimap and not minimap:IsHidden() and minimap:HitTest(x, y) then
        return director.FlyTo(PointDestination(minimap, x, y, true))
    end
    local view = views.WorldCamera
    if not view or view:IsHidden() or not view:HitTest(x, y) then return false end
    return director.FlyTo(PointDestination(view, x, y, false))
end

function PrepareMiddleClick(view, event, minimap)
    local mods = event.Modifiers or {}
    local chord = keyboard.Chord('MiddleMouse', mods.Ctrl, mods.Shift, mods.Alt)
    if settings.actions.move_cursor ~= chord or IsMenuChord(chord) or not CanPointFlight() then return end
    local position = PointDestination(view, event.MouseX, event.MouseY, minimap)
    if not position then return end
    local owner = director
    return function()
        if director == owner and settings.actions.move_cursor == chord and not IsMenuChord(chord) and CanPointFlight() then
            return owner.FlyTo(position)
        end
        return false
    end
end

function CameraPointClick(view, event, minimap)
    if not current or not director then return false end
    if director.IsFlying() and not director.IsPointFlight() then return true end
    if not CanPointFlight() then return false end
    local position = PointDestination(view, event.MouseX, event.MouseY, minimap)
    if not position then return false end
    return director.FlyTo(position)
end

function IsMenuChord(chord)
    return current and current.KeepsKey(chord) or false
end

function Reservation(chord, forSwitch)
    -- FAF dispatches an unmodified Enter to chat outside its ordinary map.
    -- Do not silently commandeer it for a newly chosen global switch.
    if forSwitch and current and current.SameKey(chord, 'Enter') then return 'cinema.enter_switch_reserved' end
    if IsMenuChord(chord) then return 'cinema.menu_reserved' end
    if current and current.SameKey(chord, reservedReplayChord) then return 'cinema.caster_replay_reserved' end
    if not forSwitch and current and current.SameKey(chord, settings.toggle) and not current.SameKey(chord, current.Key()) then
        return 'cinema.reserved'
    end
end

function GetAssignment(chord)
    if not current then return nil end
    if current.SameKey(chord, current.Key()) then return 'mode' end
    for id, key in pairs(settings.actions) do
        if key ~= '' and current.SameKey(chord, key) then return id end
    end
end

function GetNormalAction(chord)
    if not current then return nil, false end
    if not current.NormalHasKey(chord) then
        if current.SameKey(chord, 'Enter') then return nil, true, 'cinema.native_chat' end
        return nil, false
    end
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
    if caster then
        local owner = caster
        caster = nil
        local ok, reason = pcall(owner.Clear)
        if not ok then WARN('[ClaretCinema] Card cleanup: ' .. tostring(reason)) end
    end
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

local function ReserveReplayShortcut(actions)
    local key = actions.caster
    reservedReplayChord = not choicesById.caster and key
        and keyboard.IsAssignable(key) and key or nil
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
    ReserveReplayShortcut(persisted.actions)
    Changed('bindings')
    return true
end

local function SaveBindings(candidate, id, key, replaced)
    if caster then return false, 'cinema.caster_busy' end
    local prefs = import('/lua/user/prefs.lua')
    local read, saved = pcall(prefs.GetFromCurrentProfile, preference)
    if not read then return false, 'cinema.save_failed' end
    if saved ~= nil and (type(saved) ~= 'table' or saved.actions ~= nil and type(saved.actions) ~= 'table') then
        return false, 'cinema.bindings_quarantine'
    end
    local persisted = CopyPreferences(saved)
    if id then
        if replaced then
            -- Commit both changes together; a failed write must leave the old key usable.
            if persisted.actions[replaced] ~= nil and persisted.actions[replaced] ~= settings.actions[replaced]
                or persisted.actions[id] ~= nil and persisted.actions[id] ~= settings.actions[id] then
                return false, 'cinema.chord_busy'
            end
            persisted.actions[replaced] = ''
        end
        if id == 'mode' then persisted.toggle = candidate.toggle else persisted.actions[id] = key end
    else
        -- Explicit upgrade only: old W meant "replace B", never reinterpret it at startup.
        local actions = persisted.actions
        local legacy = prefs.GetFromCurrentProfile('ClaretCinemaHudKey')
        local function Free(chord, except)
            if IsMenuChord(chord) or current.SameKey(current.Key(), chord) or current.SameKey(settings.toggle, chord) then return false end
            if current.SameKey(settings.actions.hud, chord) or actions.hud == nil
                and type(legacy) == 'string' and current.SameKey(legacy, chord) then return false end
            for id, value in pairs(actions) do
                if id ~= except and ReservesStoredChord(id) and type(value) == 'string' and value ~= ''
                    and current.SameKey(value, chord) then return false end
            end
            return true
        end
        if actions.move_target == 'Ctrl-W' and actions.move_append == 'Ctrl-E'
            and Free('Ctrl-W', 'move_target') then
            actions.move_target, actions.move_append = nil, 'Ctrl-W'
            candidate.actions.move_target = nil
        end
        if actions.move_clear == 'Ctrl-E' and actions.move_remove_last == nil
            and Free('Ctrl-E', 'move_clear') and Free('Alt-E') then
            actions.move_clear = 'Alt-E'
        end
        for _, suffix in ipairs({'C', 'V'}) do
            local action = suffix == 'C' and 'faf:debug_copy_units' or 'faf:debug_paste_units'
            if actions[action] == 'Ctrl-Shift-' .. suffix and Free('Ctrl-' .. suffix) then
                actions[action] = 'Ctrl-' .. suffix
            end
        end
        SetDefaults(persisted, import('/lua/keymap/keymapper.lua'), legacy, true)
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

function Assign(id, key, replaced)
    if not current then return false, 'cinema.map_wait' end
    if id == 'mode' and current.IsActive() then return false, 'cinema.turn_off_to_edit' end
    if key ~= '' and not keyboard.IsAssignable(key) then return false, 'cinema.reserved' end
    local reserved = key ~= '' and Reservation(key, id == 'mode')
    if reserved then return false, reserved end
    local choice = choicesById[id]
    if not choice then return false, 'cinema.reserved' end
    if key ~= '' and choice.reason then return false, choice.reason end
    local assigned = key ~= '' and GetAssignment(key)
    if replaced and (id == 'mode' or replaced == 'mode' or replaced == id or assigned ~= replaced) then
        return false, 'cinema.chord_busy'
    end
    local candidate = {toggle = settings.toggle, actions = {}}
    for action, chord in pairs(settings.actions) do candidate.actions[action] = chord end
    if id == 'mode' then
        if key ~= '' and current.NormalHasKey(key) then return false, 'cinema.toggle_busy' end
        if assigned and assigned ~= 'mode' then return false, 'cinema.chord_busy' end
        candidate.toggle = key ~= '' and key or nil
        if candidate.toggle == settings.toggle then return true end
    else
        if assigned == 'mode' then return false, 'cinema.reserved' end
        if assigned and assigned ~= id and assigned ~= replaced then return false, 'cinema.chord_busy' end
        if replaced then candidate.actions[replaced] = '' end
        if key == candidate.actions[id] then return true end
        candidate.actions[id] = key
    end

    return SaveBindings(candidate, id, key, replaced)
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

local function FinishCaster(completed)
    if not caster then return end
    local owner = caster
    caster = nil
    if completed then
        pcall(function()
            local expected = owner.points[table.getn(owner.points)].Pitch
            local pose = GetCamera('WorldCamera'):SaveSettings()
            if pose and type(pose.Pitch) == 'number' then
                LOG(string.format('[ClaretCinema] Presentation overview: pitch %.1f -> %.1f',
                    math.deg(expected), math.deg(pose.Pitch)))
            end
        end)
    end
    local ok, reason = pcall(owner.Clear)
    if not ok then WARN('[ClaretCinema] Card cleanup: ' .. tostring(reason)) end
    if not current.Configure(ActionLayout(settings.actions), settings.toggle) then
        RecoverBindings()
        Changed('action', false, 'cinema.binding_recovery')
        return
    end
    if owner.enabled and not current.Disable(false) then
        Changed('action', false, 'cinema.binding_recovery')
    end
    Changed('bindings')
end

local function CasterUnavailable()
    if not CanCast() then return 'cinema.caster_replay' end
    if director.IsActive() then return 'cinema.caster_busy' end
    local key, blocked = GetChord('move_next')
    if not key or blocked then return 'cinema.caster_key' end
    if not current.Key() or not current.OwnsHooks() then return 'cinema.map_wait' end
end

local function PlayCaster(presentation, positions)
    local unavailable = CasterUnavailable()
    if unavailable then return false, unavailable end
    local ok, show, reason = pcall(function()
        return presentation.Build(positions, GetCamera('WorldCamera'), GetCardScale, classicVS,
            {player = cardPositions.player, team = cardPositions.team}, showSpawnCards, mirrorSecondTeam)
    end)
    if not ok then WARN('[ClaretCinema] Caster setup: ' .. tostring(show)) end
    if not ok or not show then return false, reason or 'cinema.caster_starts' end
    if show.matchupOrder then LOG('[ClaretCinema] VS pairing: ' .. show.matchupOrder) end
    show.enabled = not current.IsActive()
    if show.enabled and not current.Enable() then return false, 'cinema.switch_failed' end
    caster = show
    if not current.Configure(ActionLayout(settings.actions), settings.toggle) then
        FinishCaster()
        return false, 'cinema.switch_failed'
    end
    local started, problem = director.Play('move', false, show)
    if not started then FinishCaster(); return false, problem end
    Changed('bindings')
    return true
end

local function CancelCommanderSurvey()
    local survey = commanderSurvey
    if not survey then return end
    commanderSurvey = nil
    survey.Cancel()
end

local function StartCaster()
    local unavailable = CasterUnavailable()
    if unavailable then return false, unavailable end
    local presentation = import('/mods/ClaretCinema/modules/Caster.lua')
    local ok, positions, missing = pcall(presentation.ResolveStarts, starts, openingStarts)
    if not ok then
        WARN('[ClaretCinema] Caster starts: ' .. tostring(positions))
        return false, 'cinema.caster_starts'
    end
    if not missing[1] then return PlayCaster(presentation, positions) end
    local survey, observed = {}, starts
    local function Refresh(pending)
        if observed == starts or not CanCast() then return end
        observed = starts
        local known = presentation.ResolveStarts(starts, openingStarts, true)
        for name, pos in pairs(known) do positions[name] = pos end
        for id, name in pairs(pending) do
            if known[name] then pending[id] = nil end
        end
    end
    survey.Cancel = presentation.SearchCommanders(positions, missing, function(complete)
        if commanderSurvey ~= survey then return end
        commanderSurvey = nil
        if complete then
            local started, problem = PlayCaster(presentation, positions)
            Changed('action', started, problem)
        else
            Changed('bindings')
        end
    end, false, Refresh)
    commanderSurvey = survey
    Changed('bindings')
    return true
end

function RunDrawer(id)
    if not current then return false, 'cinema.camera_unavailable' end
    if commanderSurvey then
        if id ~= 'caster' and id ~= 'motion_stop' and id ~= 'force_reset' then
            return false, 'cinema.caster_searching'
        end
        CancelCommanderSurvey()
        Changed('bindings')
        if id == 'caster' then return true end
        -- Stop and Reset still perform their own actions after cancelling the
        -- survey. A retired worker cannot complete a later presentation.
    end
    if id == 'caster' then
        if caster then return RunDrawer('motion_stop') end
        return StartCaster()
    end
    if caster then
        if id == 'move_next' and not director.IsWaiting() then return true end
        if id ~= 'move_next' and id ~= 'motion_stop' and id ~= 'force_reset' then return false, 'cinema.caster_busy' end
    end
    if id == 'move_cursor' then
        return FlyToCursor()
    end
    if id == 'move_append' then
        local ok, message = director.SavePoint()
        if ok then Changed('pose', true, director.LastPoint()) end
        return ok, message
    end
    if id == 'move_remove_last' then
        local ok, message = director.RemovePoint(director.LastPoint())
        if ok then Changed('pose', true, director.LastPoint()) end
        return ok, message
    end
    if id == 'move_clear' then
        local ok, message = director.ClearRoute()
        Changed('pose', true, 1)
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
    if current and current.IsActive() and choicesById[id] then
        local command, debugOnly = nativeActions.GuardedCommand(id)
        local ok, message
        if command and not caster then ok, message = RunNative(id, command, debugOnly)
        else ok, message = RunDrawer(id) end
        Changed('action', ok, message)
        return ok, message
    end
end

function Toggle()
    if not current or not current.Key() then return false, 'cinema.map_wait' end
    CancelCommanderSurvey()
    local ok, message
    if current.IsActive() then
        local temporary = caster and caster.enabled
        director.Stop()
        if temporary then return not current.IsActive(), current.IsActive() and 'cinema.binding_recovery' or nil end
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

-- FAF may register its key map before or after ReUI finishes creating the UI.
local function TryAutoEnable(mode)
    if not mode.autoPending or not mode.Key() then return end
    mode.autoPending = false
    if not mode.IsActive() then Toggle() end
end

function OnUIReady()
    if not current or current.uiReady then return end
    current.uiReady = true
    if current.OwnsHooks() and not current.Key() then
        local base = import('/mods/ClaretCore/modules/MenuKey.lua').KeyboardBase
        local ok, reason = pcall(current.Bootstrap, base)
        if not ok then WARN('[ClaretCinema] Keyboard bootstrap failed: ' .. tostring(reason)) end
        if current.Key() then LOG('[ClaretCinema] Toggle: ' .. current.Key() .. ' (FAF baseline)') end
    end
    current.autoPending = replay == true or liveObserver
    TryAutoEnable(current)
    if CanCast() then
        local presentation = import('/mods/ClaretCinema/modules/Caster.lua')
        local captured, positions, cancel = pcall(presentation.CaptureOpeningStarts, starts)
        if captured then openingStarts, cancelOpeningSurvey = positions, cancel
        else WARN('[ClaretCinema] Opening starts: ' .. tostring(positions)) end
        local prefs = import('/lua/user/prefs.lua')
        local read, saved = pcall(prefs.GetFromCurrentProfile, zoomModePreference)
        controls.SetZoomMode(read and commands.IsZoomMode(saved) and saved or 'standard')
    end
end

local function BuildChoices(mapper, isReplay)
    choices = nativeActions.Build(
        commands.Choices, mapper, isReplay, SessionIsMultiplayer(), DebugFacilitiesEnabled(), liveObserver
    )
    choicesById = {}
    for _, choice in ipairs(choices) do choicesById[choice.id] = choice end
end

function Start(isReplay, observer)
    if current then return end
    if pendingOwner then
        if not pendingOwner.EndFlight() and not pendingRecover(pendingOwner) then
            WARN('[ClaretCinema] Previous cursor or HUD cleanup is still pending; Cinema was not started.')
            return
        end
        pendingOwner, pendingRecover = nil, nil
    end
    local mapper = import('/lua/keymap/keymapper.lua')
    replay, starts = isReplay, nil
    liveObserver = not isReplay and observer == true
    BuildChoices(mapper, isReplay)
    local prefs = import('/lua/user/prefs.lua')
    local view = prefs.GetFromCurrentProfile('ClaretCinemaAutoHideHud')
    LoadCardSettings(prefs)
    autoHideHud = view == 'icons' and 'icons' or view == true
    dockPreferences = import('/mods/ClaretCinema/modules/DockPreferences.lua').Create(prefs, SavePreferences, NotifyDock)
    local saved = prefs.GetFromCurrentProfile(preference)
    local legacy = prefs.GetFromCurrentProfile('ClaretCinemaHudKey')
    local fresh = saved == nil and legacy == nil
    local valid = type(saved) == 'table' and (saved.actions == nil or type(saved.actions) == 'table')
    local upgrade = valid and (saved.stagingDefaults == nil or saved.routeDefaults == nil
        or saved.routeDefaults == 1 or saved.routeDefaults == 2)
    local stored = valid and saved.actions or {}
    local addCaster, addCursorFlight = stored.caster == nil, stored.move_cursor == nil
    if fresh or saved == nil and (legacy == '' or keyboard.IsAssignable(legacy))
        or upgrade or valid and (addCaster or addCursorFlight) then
        local updated = CopyPreferences(saved)
        if fresh then updated.actions.hud = 'H' end
        SetDefaults(updated, mapper, legacy, fresh)
        local added = addCaster and updated.actions.caster or addCursorFlight and updated.actions.move_cursor
        if (saved == nil or upgrade or added) and SaveInitial(prefs, updated, saved) then
            saved, stored = updated, updated.actions
        end
    end
    settings = {actions = {}}
    local occupied = {}
    if type(saved) == 'table' and keyboard.IsAssignable(saved.toggle) then
        settings.toggle = saved.toggle
        occupied[saved.toggle] = true
    end
    ReserveReplayShortcut(stored)
    for _, choice in ipairs(choices) do
        local id = choice.id
        local key = stored[id]
        if id == 'hud' and key == nil then key = (legacy == '' or keyboard.IsAssignable(legacy)) and legacy or 'H' end
        if id ~= 'mode' and (key == '' or keyboard.IsAssignable(key) and not occupied[key]) then
            settings.actions[id] = key
            if key ~= '' then occupied[key] = true end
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
        function(seconds, callback, owns)
            local deadline = GetSystemTimeSeconds() + seconds
            ForkThread(function()
                repeat
                    WaitFrames(1)
                until not owns() or GetSystemTimeSeconds() >= deadline
                if owns() then callback() end
            end)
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
        function(starting, waiting, presentation, completed)
            if starting then
                if presentation or autoHideHud then
                    if waiting then
                        local nextKey, blocked = GetChord('move_next')
                        if not GetState() or not nextKey or blocked then return false end
                    end
                    local ok, message = controls.BeginFlight(presentation and 'icons' or autoHideHud)
                    if not ok then RestoreFlight(controls) end
                    return ok, message
                end
                return false
            end
            local restored = RestoreFlight(controls)
            FinishCaster(completed)
            if presentation and completed then Changed('caster_complete', true) end
            return restored
        end,
        function()
            -- Remove only the stock primary-world Tracking indicator.
            import('/lua/ui/game/tracking.lua').OnTrackUnit('WorldCamera', false)
        end,
        function()
            local key, blocked = GetChord('move_next')
            return key and not blocked
        end,
        prefs.GetOption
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
        if ok then TryAutoEnable(mode) end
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

    -- Capture UI-time writes even when no mod rebuilds the native map.
    rawset(_G, 'IN_ClearKeyMap', Clear)
    rawset(_G, 'IN_AddKeyMapTable', Add)
    rawset(_G, 'IN_RemoveKeyMapTable', Remove)
    current = mode

    return function()
        if closed then return end
        CancelCommanderSurvey()
        if cancelOpeningSurvey then cancelOpeningSurvey() end
        openingStarts, cancelOpeningSurvey = nil, nil
        controls.SetZoomMode('vanilla')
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
        liveObserver = false
        current, director, starts, replay, reservedReplayChord = nil, nil, nil, nil, nil
    end
end
