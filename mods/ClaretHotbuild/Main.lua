Version = '0.10.88'
-- Bump for every Hotbuild code change so the loaded build is identifiable.
local BuildStamp = '20261202-30'
LOG('[Claret][build] hotbuild='..Version..' stamp='..BuildStamp)

ReUI.Require {
    'ClaretCore >= 0.10.43',
    'ReUI.Core >= 1.7.0',
    'ReUI.UI >= 1.0.0',
    'ReUI.Options >= 1.2.0',
    enabled = true,
    version = 3816,
}

function Main(isReplay)
    local selectionLockEnabled = not isReplay
    local Localization = ReUI.ClaretCore.Localization
    local localizationTables = import('/mods/ClaretHotbuild/modules/LocalizationStrings.lua').Strings
    local localizationOk, localizationError = Localization.Register('hotbuild', localizationTables)
    if not localizationOk then error(localizationError) end
    local Runtime = import('/mods/ClaretHotbuild/modules/Runtime.lua')
    local BuildKeyLabels = import('/mods/ClaretHotbuild/modules/BuildKeyLabels.lua')
    -- Hotbuild is always active: a private constant-true option keeps Core's
    -- feature binding API while ignoring any saved disable value.
    local alwaysOn = {
        Get = function() return true end,
        OnChanged = { Add = function() end, Remove = function() end },
    }
    local service
    local selectionLock, lockView
    local function StopLock(runtime)
        local lock, view = selectionLock, lockView
        selectionLock, lockView = nil, nil
        if runtime then
            runtime.selectionLock, runtime.selectionLockView, runtime.selectionLockFail = nil, nil, nil
        end
        if lock then
            local ok, err = pcall(lock.Destroy, lock)
            if not ok then WARN('[ClaretHotbuild] Selection lock teardown: ' .. tostring(err)) end
        end
        if view then
            local ok, err = pcall(view.Destroy, view)
            if not ok then WARN('[ClaretHotbuild] Selection lock view teardown: ' .. tostring(err)) end
        end
    end
    local navigatorMemory = { pageId = 'keyboard', hotbuild = {}, contexts = {} }
    local function Ensure()
        if not service then service = Runtime.Create(isReplay) end
        return service
    end

    ReUI.Core.Hook('/lua/keymap/hotkeylabels.lua', 'getKeyTables', function(original)
        return function()
            -- Keep the stock source of truth and its ReUI setIdRelations wrapper.
            -- This hook only decorates the BPID map returned by the original once.
            local idRelations, upgradeKey, orderKeys = original()
            if not service or not service.active or type(service.model) ~= 'table'
                or type(service.model.Get) ~= 'function'
                or type(service.KeyboardAssignments) ~= 'function' then
                return idRelations, upgradeKey, orderKeys
            end

            local okAssignments, assignments = pcall(service.KeyboardAssignments, service)
            if not okAssignments or type(assignments) ~= 'table' then
                return idRelations, upgradeKey, orderKeys
            end
            local catalog, catalogTried
            local function ResolveTemplate(id)
                if not catalogTried then
                    catalogTried=true
                    if type(service.Catalog)=='function' then
                        local ok, result=pcall(service.Catalog,service)
                        if ok and result and type(result.RefreshTemplates)=='function' then
                            local refreshed=pcall(result.RefreshTemplates,result)
                            if refreshed then catalog=result end
                        end
                    end
                end
                return catalog and catalog:Get(id) or nil
            end
            local okLabels, claretRelations = pcall(BuildKeyLabels.Build, service.model, assignments, ResolveTemplate)
            if not okLabels or type(claretRelations) ~= 'table' then
                WARN('[ClaretHotbuild] build key labels failed: ' .. tostring(claretRelations))
                return idRelations, upgradeKey, orderKeys
            end
            local okMerge, merged = pcall(BuildKeyLabels.Merge, idRelations, claretRelations)
            if okMerge and type(merged) == 'table' then idRelations = merged end
            return idRelations, upgradeKey, orderKeys
        end
    end)

    local function HookFactoryTemplateChange(name)
        ReUI.Core.Hook('/lua/ui/templates_factory.lua',name,function(original)
            return function(value)
                local result=original(value)
                if service and service.active then
                    local ok,err=pcall(function()
                        import('/lua/keymap/hotkeylabels.lua').init()
                        import('/lua/ui/game/construction.lua').RefreshUI()
                    end)
                    if not ok then WARN('[ClaretHotbuild] Template key labels refresh failed: '..tostring(err)) end
                end
                return result
            end
        end)
    end
    HookFactoryTemplateChange('CreateBuildTemplate')
    HookFactoryTemplateChange('RemoveTemplate')

    if selectionLockEnabled then
        ReUI.Core.Hook('/lua/ui/game/gamemain.lua', 'DeselectSelens', function(original)
            return function(selection)
                if selectionLock then return selectionLock:ObserveFilter(original, selection) end
                return original(selection)
            end
        end)
    end
    ReUI.Core.Hook('/lua/ui/game/gamemain.lua', 'OnSelectionChanged', function(original,module)
        local isIgnored=rawget(module,'IsIgnoredSelection')
        return function(oldSelection, newSelection, added, removed)
            local ignored=isIgnored and isIgnored()
            if selectionLock then
                return selectionLock:ObserveSelection(original, ignored, oldSelection, newSelection, added, removed)
            end
            local result=original(oldSelection,newSelection,added,removed)
            if service and not ignored then service:QuickSelectionChanged(newSelection or {}) end
            return result
        end
    end)
    ReUI.Core.Hook('/mods/ClaretCore/modules/MenuKey.lua', 'Open', function(original)
        return function()
            if service then service:BreakQuick() end
            return original()
        end
    end)

    local core = ReUI.ClaretCore
    local capability = rawget(core, 'HasCapability')
    local modern = type(capability)=='function' and capability('module_registry_v1')
    local official = modern and import('/mods/ClaretCore/modules/OfficialModules.lua') or nil
    local function StartFeature(scope)
        Ensure():Start(scope)
    end
    local ok, message
    if modern then ok,message=official.RegisterHotbuildFeature(StartFeature,alwaysOn)
    else ok,message=core.RegisterFeature('hotbuild',StartFeature,alwaysOn) end
    if not ok then error(message) end

    local settings = {
        id = 'hotbuild', title = 'Hotbuild', titleKey = 'hotbuild.section.title', descriptionKey = 'hotbuild.section.description',
        onMenuClosed = function()
            ForkThread(function()
                WaitFrames(2)
                if service and service.active and not ReUI.ClaretCore.IsMenuOpen() then
                    local success, err = pcall(service.RefreshKeys, service)
                    if not success then WARN('[ClaretHotbuild] Final key refresh failed: '..tostring(err)) end
                end
            end)
        end,
        inline = function(parent, layout)
            local service = Ensure()
            local Navigator = import('/mods/ClaretHotbuild/modules/Navigator.lua')
            return Navigator.Create(parent, layout, {
                { id = 'keyboard', titleKey = 'hotbuild.page.keyboard.title', descriptionKey = 'hotbuild.page.keyboard.description',
                    open = function(host, embedded)
                        local perf = import('/mods/ClaretHotbuild/modules/OpenPerf.lua').Start(ReUI)
                        local window = service:OpenKeyboardEditor(host, embedded, perf)
                        if perf and window then
                            perf:Add('entry_total', perf.entry); perf:Emit('entry_total')
                            if perf:Enabled() then LOG('[Claret][perf] stage=entry_path_navigator_keyboard ms=0') end
                            local previous = window.OnFrame
                            window.OnFrame = function(control, delta)
                                control.OnFrame = previous
                                if previous then previous(control, delta) else control:SetNeedsFrameUpdate(false) end
                                if perf:Enabled() then perf:Add('entry_to_next_frame', perf.entry); perf:Emit('entry_to_next_frame') end
                            end
                            window:SetNeedsFrameUpdate(true)
                        end
                        return window
                    end },
                { id = 'hotbuild', titleKey = 'hotbuild.page.hotbuild.title', descriptionKey = 'hotbuild.page.hotbuild.description',
                    open = function(host, embedded) return service:OpenEditor(host, embedded, navigatorMemory.hotbuild) end },
                { id = 'contexts', titleKey = 'hotbuild.page.contexts.title', descriptionKey = 'hotbuild.page.contexts.description',
                    open = function(host, embedded) return service:OpenContextEditor(host, embedded, navigatorMemory.contexts) end },
            }, navigatorMemory)
        end,
    }
    local settingsOk, settingsError
    if modern then
        settingsOk,settingsError=official.RegisterHotbuild(settings)
    else
        settingsOk,settingsError=core.RegisterSettingsSection(settings)
    end
    if not settingsOk then error(settingsError) end

    ReUI.Core.Hook('/lua/ui/dialogs/keybindings.lua', 'CloseUI', function(original)
        if type(original) ~= 'function' then return original end
        return function()
            local result = original()
            if service then
                local success, err = pcall(service.RefreshKeys, service)
                if not success then WARN('[ClaretHotbuild] Key refresh failed: ' .. tostring(err)) end
            end
            return result
        end
    end)

    ReUI.Core.OnPostCreateUI(function()
        Ensure()
        local Group = import('/lua/maui/group.lua').Group
        local owner = Group(GetFrame(0))
        owner:DisableHitTest()
        local onDestroy = owner.OnDestroy
        owner.OnDestroy = function(self)
            StopLock(service)
            if service then service:Destroy(); service = nil end
            onDestroy(self)
        end
        if selectionLockEnabled then
            local runtime = service
            local failed = false
            local function Fail(err)
                if failed then return end
                failed = true
                WARN('[ClaretHotbuild] Selection lock disabled for this match: ' .. tostring(err))
                StopLock(runtime)
            end
            local ok, err = pcall(function()
                local Lock = import('/mods/ClaretHotbuild/modules/SelectionLock.lua')
                if Lock.DelisActive(rawget(_G, '__active_mods')) then
                    runtime.selectionLockReason = 'hotbuild.selection_lock.delis'
                    return
                end
                local gameMain = import('/lua/ui/game/gamemain.lua')
                local ignored = rawget(gameMain, 'IsIgnoredSelection')
                if type(ignored) ~= 'function' or GetFocusArmy() < 1 then return end
                local world = import('/lua/ui/game/worldview.lua')
                local commands = import('/lua/ui/game/commandmode.lua')
                selectionLock = Lock.Create({
                    Notify = function(selection) runtime:QuickSelectionChanged(selection) end,
                    IsIgnored = ignored,
                    Schedule = function(callback) ForkThread(callback) end,
                    Fail = Fail,
                    CanHover = function()
                        if gameMain.gameUIHidden then return false end
                        local function Over(view)
                            return view and not IsDestroyed(view) and not view:IsHidden() and view.CursorOverWorld
                        end
                        return Over(world.viewLeft)
                    end,
                    CanDoubleClick = function(view, event)
                        local m = event.Modifiers
                        return event.Type == 'ButtonDClick' and m and m.Left
                            and not (m.Shift or m.Ctrl or m.Alt or m.Right or m.Middle)
                            and world.viewLeft == view and not world.viewRight and view.CursorOverWorld
                            and type(event.MouseX) == 'number' and type(event.MouseY) == 'number'
                            and view:HitTest(event.MouseX, event.MouseY) and not view:IsInputLocked()
                            and not gameMain.gameUIHidden and not GetInputCapture() and not commands.GetCommandMode()[1]
                    end,
                })
                local view = import('/mods/ClaretHotbuild/modules/SelectionLockView.lua')
                lockView = view.Create(owner, gameMain, selectionLock, Fail)
                runtime.selectionLock, runtime.selectionLockView, runtime.selectionLockFail = selectionLock, lockView, Fail
            end)
            if not ok then Fail(err) end
        end
        LOG('[ClaretHotbuild ' .. Version .. '] ready')
    end)

    return {
        RegisterAction = function(definition)
            if not service then return false, 'Claret Hotbuild session is not ready' end
            return service:RegisterAction(definition)
        end,
    }
end

