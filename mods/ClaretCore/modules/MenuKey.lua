-- One native FAF action; update only its engine entries, preserving other mod maps.
local current
local actionId = 'ClaretCore_OpenMenu'
local initializedKey = 'ClaretCoreMenuKeyInitialized'

-- FAF installs these before CreateUI. Consumers can seed a restore journal
-- without clearing the live keyboard or requiring another mod to rebuild it.
function KeyboardBase()
    local mapper = import('/lua/keymap/keymapper.lua')
    local mappings = mapper.GetKeyMappings()
    if type(mappings) ~= 'table' or not next(mappings) then error('Empty FAF keyboard map') end
    local modifiers = rawget(import('/lua/ui/game/gamemain.lua'), 'modifiersKeys')
    return mappings, modifiers or mapper.GenerateHotbuildModifiers()
end

local function TraceMap(op, caller)
    local options=ReUI.Options and ReUI.Options.Mods and ReUI.Options.Mods['ClaretCore']
    local probe=options and options.probeEnabled
    if probe and probe:Get() then LOG('[Claret][keymap] op='..op..' by=MenuKey:'..caller) end
end

function Open()
    if not current then return false end
    current()
    return true
end

local function Copy(value)
    if type(value) ~= 'table' then return value end
    local result = {}
    for k,v in pairs(value) do result[k] = Copy(v) end
    return result
end

function Create(open)
    local Localization = import('/mods/ClaretCore/modules/Localization.lua').Localization
    local Mapper = import('/lua/keymap/keymapper.lua')
    local Prefs = import('/lua/user/prefs.lua')
    local descriptions = import('/lua/keymap/keydescriptions.lua').keyDescriptions
    local lookup = Mapper.GetKeyCodeLookup()
    local definition = {action='UI_Lua import("/mods/ClaretCore/modules/MenuKey.lua").Open()',category='Claret'}
    local installed, ready, disposed = {}, false, false
    local sessionKey
local function T(key)
    if Localization and type(Localization.Text)=='function' then return Localization.Text(key) end
    return key
end

    local service = {}
    local descriptionToken = {}
    current = open

    -- FAF's effective map overlays debug entries on normal entries. It is not
    -- a writable ownership map: clearing a chord there can erase its other layer.
    local function LayerMaps()
        local user = Prefs.GetFromCurrentProfile('UserKeyMap')
        local debug = Prefs.GetFromCurrentProfile('UserDebugKeyMap')
        if (user ~= nil and type(user) ~= 'table') or (debug ~= nil and type(debug) ~= 'table') then return nil end
        if user == nil or debug == nil then
            local ok, defaults = pcall(function() return import(Mapper.GetDefaultKeyMapName()) end)
            if not ok or type(defaults) ~= 'table' then return nil end
            user = user or defaults.defaultKeyMap
            debug = debug or defaults.debugKeyMap
        end
        if type(user) ~= 'table' or type(debug) ~= 'table' then return nil end
        return {user, debug}
    end

    local function Maps()
        local maps = LayerMaps()
        if not maps then return nil end
        local ok, effective, debug, modifiers = pcall(function()
            return Mapper.GetCurrentKeyMap(), Mapper.GetUserDebugKeyMap(), Mapper.GenerateHotbuildModifiers()
        end)
        if not ok or type(effective) ~= 'table' or type(debug) ~= 'table' or type(modifiers) ~= 'table' then return nil end
        maps[3], maps[4] = effective, debug
        return maps, modifiers
    end

    local function ForeignOwner(key, maps)
        local normal = Mapper.NormalizeKeyBinding(key)
        for _,map in ipairs(maps) do
            for other,id in pairs(map) do
                if type(other) == 'string' and Mapper.NormalizeKeyBinding(other)==normal and id~=actionId then return true,id end
            end
        end
    end

    local function Generated(key, modifiers)
        local normal = Mapper.NormalizeKeyBinding(key)
        for other in pairs(modifiers) do
            if type(other) == 'string' and Mapper.NormalizeKeyBinding(other)==normal then return true end
        end
        return false
    end

    local function OwnKeys(maps, modifiers)
        if not maps then maps, modifiers = Maps() end
        local keys, seen = {}, {}
        if not maps then return keys end
        for _,map in ipairs(maps) do
            for key,id in pairs(map) do
                if type(key)=='string' and id==actionId then
                    local normal = Mapper.NormalizeKeyBinding(key)
                    if normal and not seen[normal] and not ForeignOwner(normal,maps) and not Generated(normal,modifiers) then
                        table.insert(keys,normal); seen[normal]=true
                    end
                end
            end
        end
        if Prefs.GetCurrentProfile() then sessionKey=nil end
        if not Prefs.GetCurrentProfile() and sessionKey and not next(keys)
            and not ForeignOwner(sessionKey,maps) and not Generated(sessionKey,modifiers) then keys[1]=sessionKey end
        table.sort(keys)
        return keys
    end

    -- Remove exactly this action's entries from each separate layer. Preserve
    -- nil (default) layers unless an actual assignment in that layer changes.
    local function WriteAssignment(key, layers, journal)
        local present = false
        local changed = {}
        local fields = {'UserKeyMap','UserDebugKeyMap'}
        for index,map in ipairs(layers) do
            local nextMap = Copy(map)
            for old,id in pairs(map) do
                if id==actionId then
                    if old==key then present=true else nextMap[old]=nil; changed[index]=true end
                end
            end
            layers[index]=nextMap
        end
        if key~='' and not present then layers[1][key]=actionId; changed[1]=true end
        for index,field in ipairs(fields) do
            if changed[index] then
                if journal then journal[field]=true end
                Prefs.SetToCurrentProfile(field,layers[index])
            end
        end
    end

    function service:Get() return table.concat(OwnKeys(), ', ') end

    function service:FromEvent(event)
        if event.Type~='KeyDown' then return nil end
        local key = lookup[event.RawKeyCode]
        if not key or key=='Ctrl' or key=='Alt' or key=='Shift' then return nil end
        local modifiers = event.Modifiers or {}
        return Mapper.NormalizeKeyBinding((modifiers.Ctrl and 'Ctrl-' or '')
            ..(modifiers.Shift and 'Shift-' or '')..(modifiers.Alt and 'Alt-' or '')..key)
    end

    function service:Matches(event)
        local key=self:FromEvent(event)
        if not key then return false end
        for _,owned in ipairs(OwnKeys()) do if owned==key then return true end end
        return false
    end

    function service:Validate(key)
        local maps,modifiers = Maps()
        if not maps then return false,T('core.menu_key.s007') end
        if key=='' then return true end
        local parsed = Mapper.NormalizeKey(key)
        if not parsed.key or string.lower(parsed.key)=='escape' or string.lower(parsed.key)=='esc' then
            return false, T('core.menu_key.s001')
        end
        local known = false
        for _,name in pairs(lookup) do if name==parsed.key then known=true end end
        if not known then return false, T('core.menu_key.s002') end
        local occupied,foreign = ForeignOwner(key,maps)
        if occupied then
            if type(foreign)~='string' then return false,T('core.menu_key.s007') end
            return false,T('core.menu_key.s003')..Mapper.GetActionName(foreign)..T('core.menu_key.s004')
        end
        if Generated(key,modifiers) then return false,T('core.menu_key.s005') end
        return true
    end

    function service:Refresh(journal)
        if disposed then return false end
        if not ready then return true end
        local removal, wanted = {}, {}
        local maps,modifiers = Maps()
        if not maps then return false end
        for key in pairs(installed) do
            if not ForeignOwner(key,maps) and not Generated(key,modifiers) then removal[key]=true end
        end
        for _,key in ipairs(OwnKeys(maps,modifiers)) do wanted[key]=definition end
        if next(removal) then
            TraceMap('remove','Refresh')
            if journal then journal.engineRemoved=removal end
            IN_RemoveKeyMapTable(removal)
        end
        if next(wanted) then
            TraceMap('add','Refresh')
            if journal then journal.engineAdded=wanted end
            IN_AddKeyMapTable(wanted)
        end
        installed = wanted
        return true
    end

    local function RestoreEngine(journal, previous)
        if not ready or (not journal.engineRemoved and not journal.engineAdded) then return end
        local maps, modifiers = Maps()
        if not maps then WARN('[Claret] Key rollback skipped: unreadable key profile'); return end
        local removal, restored, tracked = {}, {}, {}
        local attemptedAdd = journal.engineAdded or {}
        local attemptedRemove = journal.engineRemoved or {}
        for key in pairs(attemptedAdd) do
            if not ForeignOwner(key,maps) and not Generated(key,modifiers) then removal[key]=true end
        end
        for _,old in ipairs(OwnKeys(maps,modifiers)) do
            if attemptedRemove[old] or attemptedAdd[old] then restored[old]=definition end
            if previous[old] or restored[old] then tracked[old]=definition end
        end
        local recovered,recoveryError = pcall(function()
            if next(removal) then TraceMap('remove','SetRollback'); IN_RemoveKeyMapTable(removal) end
            if next(restored) then TraceMap('restore','SetRollback'); IN_AddKeyMapTable(restored) end
        end)
        if not recovered then WARN('[Claret] Key rollback failed: '..tostring(recoveryError)) end
        installed=tracked
    end

    function service:Set(key)
        if disposed then return false, T('core.menu_key.s006') end
        local ok,message = self:Validate(key)
        if not ok then return false,message end
        if key~='' then key=Mapper.NormalizeKeyBinding(key) end
        if not Prefs.GetCurrentProfile() then
            local previous = sessionKey
            sessionKey = key ~= '' and key or nil
            local journal,previousInstalled = {},installed
            local changed, refreshed = pcall(self.Refresh, self,journal)
            if not changed or not refreshed then
                sessionKey = previous
                RestoreEngine(journal,previousInstalled)
                return false, T('core.menu_key.s007')
            end
            return true
        end
        local layers = LayerMaps()
        if not layers then return false,T('core.menu_key.s007') end
        local before = {
            user=Copy(Prefs.GetFromCurrentProfile('UserKeyMap')),
            debug=Copy(Prefs.GetFromCurrentProfile('UserDebugKeyMap')),
            actions=Copy(Prefs.GetFromCurrentProfile('UserKeyActions')),
        }
        if before.actions ~= nil and type(before.actions) ~= 'table' then return false,T('core.menu_key.s007') end
        local journal,previousInstalled = {},installed
        local success,err = pcall(function()
            if not Prefs.GetCurrentProfile() then error('No active FAF profile') end
            if key ~= '' and (not before.actions or before.actions[actionId] == nil) then
                journal.UserKeyActions=true; Mapper.SetUserKeyAction(actionId,definition)
            end
            WriteAssignment(key,layers,journal)
            if not Prefs.GetCurrentProfile() or not self:Refresh(journal) then error('Unreadable FAF key profile') end
            journal.saveAttempted=true
            SavePreferences()
        end)
        if not success then
            local function Restore(field,value)
                if journal[field] then
                    local recovered,recoveryError = pcall(Prefs.SetToCurrentProfile,field,value)
                    if not recovered then WARN('[Claret] Profile rollback failed: '..tostring(recoveryError)) end
                end
            end
            Restore('UserKeyMap',before.user)
            Restore('UserDebugKeyMap',before.debug)
            Restore('UserKeyActions',before.actions)
            if journal.saveAttempted then
                local recovered,recoveryError = pcall(SavePreferences)
                if not recovered then WARN('[Claret] Profile rollback save failed: '..tostring(recoveryError)) end
            end
            RestoreEngine(journal,previousInstalled)
            WARN('[Claret] Menu key save failed: '..tostring(err))
            return false, T('core.menu_key.s007')
        end
        return true
    end

    function service:Initialize()
        descriptions[actionId]=T('core.menu_key.s008')
        if type(Localization.Subscribe)=='function' then
            Localization.Subscribe(descriptionToken,function() descriptions[actionId]=T('core.menu_key.s008') end)
        end
        -- With no active profile FAF silently ignores SetToCurrentProfile.
        if not Prefs.GetCurrentProfile() then
            if self:Get()=='' and self:Validate('Ctrl-Alt-C') then sessionKey='Ctrl-Alt-C' end
            WARN('[ClaretCore] No active FAF profile; menu shortcut is session-only')
            return
        end
        local layers = LayerMaps()
        local actions = Prefs.GetFromCurrentProfile('UserKeyActions')
        if not layers or not Maps() or (actions ~= nil and type(actions) ~= 'table') then
            WARN('[ClaretCore] Unreadable FAF key profile; menu shortcut not changed')
            return
        end
        Mapper.SetUserKeyAction(actionId,definition)
        if not Prefs.GetFromCurrentProfile(initializedKey) then
            local hasAssignment = false
            for _,map in ipairs(layers) do
                for _,id in pairs(map) do if id==actionId then hasAssignment=true end end
            end
            if not hasAssignment and self:Get()=='' and self:Validate('Ctrl-Alt-C') then
                WriteAssignment('Ctrl-Alt-C',layers)
                if self:Get()=='' then
                    WARN('[ClaretCore] FAF did not retain the default menu shortcut')
                    if not Prefs.GetCurrentProfile() then sessionKey='Ctrl-Alt-C' end
                    return
                end
            end
            Prefs.SetToCurrentProfile(initializedKey,true)
            SavePreferences()
        end
    end

    function service:Start() ready=true; self:Refresh() end

    function service:Destroy()
        if disposed then return end
        -- Saved bindings belong to FAF and survive this UI session.
        disposed=true; ready=false
        if type(Localization.Unsubscribe)=='function' then Localization.Unsubscribe(descriptionToken) end
        if current==open then current=nil end
        installed={}
    end
    return service
end
