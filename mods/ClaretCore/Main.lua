Version = '0.10.50'
local BuildStamp = '20261230-8'
LOG('[Claret][build] core='..Version..' stamp='..BuildStamp)

ReUI.Require {
    'ReUI.Core >= 1.7.0',
    'ReUI.Core.Events >= 1.0.0',
    'ReUI.UI >= 1.0.0',
    'ReUI.Options >= 1.2.0',
    version = 3816,
    enabled = true,
}

---@param isReplay boolean
function Main(isReplay)
    local logPrefix = '[ClaretCore ' .. Version .. '] '
    local options = ReUI.Options.Mods['ClaretCore']
    local markerLayout = options.markerLayout
        and import('/mods/ClaretCore/modules/MarkerLayout.lua').Create(options.markerLayout, SavePreferences)
    local Localization = import('/mods/ClaretCore/modules/Localization.lua').Localization
    local currentLanguage = Localization.Initialize(options.language:Get())
    local transportCargo = import('/mods/ClaretCore/modules/TransportCargo.lua').Create(isReplay)
    local savedLanguage = options.language:Get()
    if savedLanguage ~= 'en' and savedLanguage ~= 'ru' then
        local languageSaved = pcall(function()
            options.language:Set(currentLanguage)
            options.language:Save()
            SavePreferences()
        end)
        if not languageSaved then
            pcall(function()
                options.language:Set(savedLanguage)
                options.language:Save()
                SavePreferences()
            end)
            WARN(logPrefix .. 'could not migrate interface language preference')
        end
    end
    local languageChanged = function()
        ForkThread(function()
            WaitFrames(1)
            Localization.SetLanguage(options.language:Get())
        end)
    end
    options.language.OnChanged:Add(languageChanged)
    local strategicRings = import('/mods/ClaretCore/modules/StrategicRings.lua').Create()
    local minimap = import('/mods/ClaretCore/modules/Minimap.lua').Create(options.minimapAutoHide, options.minimapBorderless)
    ReUI.Core.Hook('/lua/ui/game/minimap.lua', 'ToggleMinimap', function(original)
        return function()
            if import('/lua/ui/game/gamemain.lua').gameUIHidden then return original() end
            local result = original()
            minimap:ManualToggle()
            return result
        end
    end)
    ReUI.Core.Hook('/lua/ui/game/minimap.lua', 'SetLayout', function(original)
        return function(layout)
            local result = original(layout)
            minimap:LayoutChanged()
            return result
        end
    end)
    ReUI.Core.Hook('/lua/ui/game/painting/PaintingBrush.lua', 'PaintingBrush', function(previousBrush)
        return Class(previousBrush) {
            DeletePaintingAtBrush = function(self, coordinates, radius)
                local result = previousBrush.DeletePaintingAtBrush(self, coordinates, radius)
                if strategicRings then
                    local ok, err = pcall(strategicRings.DeleteAtBrush, strategicRings, coordinates, radius)
                    if not ok then WARN(logPrefix .. 'ring eraser failed: ' .. tostring(err)) end
                end
                return result
            end,
        }
    end)
    local menu
    local uiReady = false
    local publicLocalization = import('/mods/ClaretCore/modules/PublicLocalization.lua').Create(Localization, function()
        if menu then menu:RefreshModules() end
    end)
    local menuKey = import('/mods/ClaretCore/modules/MenuKey.lua').Create(function()
        if uiReady then menu:Toggle() end
    end)
    menu = import('/mods/ClaretCore/modules/Menu.lua').Create(menuKey, options.menuScale, publicLocalization)
    local officialModules = import('/mods/ClaretCore/modules/OfficialModules.lua')
    local coreToggles = {
        {labelKey = 'core.setting.welcome', option = options.welcomeDismissed},
    }
    if rawget(_G, 'REUI_DEV_MODE') then
        table.insert(coreToggles, 1, {
            labelKey = 'core.setting.diagnostics', descriptionKey = 'core.setting.diagnostics_description', option = options.probeEnabled,
        })
    end
    menu:Register {
        id = 'core', title = 'Core', titleKey = 'core.section.title', descriptionKey = 'core.section.description',
        toggles = coreToggles,
        selectors = {{
            labelKey = 'core.menu.language', option = options.language,
            values = {
                {id = 'en', labelKey = 'core.language.english', shortLabel = 'EN'},
                {id = 'ru', labelKey = 'core.language.russian', shortLabel = 'RU'},
            },
            segmented = true,
            getLabel = function()
                local language = options.language:Get()
                if language ~= 'en' and language ~= 'ru' then language = Localization.GetLanguage() end
                return Localization.Text(language == 'ru' and 'core.language.russian' or 'core.language.english')
            end,
        }, {
            labelKey = 'core.menu.scale', option = options.menuScale,
            values = {
                {id = 100, shortLabel = '100%'},
                {id = 125, shortLabel = '125%'},
                {id = 150, shortLabel = '150%'},
            },
            segmented = true,
            savedKey = 'core.menu.scale_saved',
        }},
    }
    ReUI.Core.OnPreCreateUI(function()
        menuKey:Initialize()
        local tabs = import('/lua/ui/game/tabs.lua')
        local add = rawget(tabs, 'AddClaretSettingsToMenu') or tabs.AddToMenu
        add {
            action = 'Claret.Settings', label = 'Claret', tooltip = Localization.Text('core.settings.tooltip'),
            func = function() menu:Open() end,
        }
    end)
    local Registry = import('/mods/ClaretCore/modules/Registry.lua')
    local selectionChanged = ReUI.Core.Events.Event('ClaretSelection')
    local registry
    local pending = {}
    local registered = { probe = true }
    local disposed = false
    local selectionGate
    local currentSelection
    local selectionHudActive = false

    local function GetSelection()
        return currentSelection or GetSelectedUnits() or {}
    end

    local function UseSelectionHud(scope, refresh)
        assert(registry and not disposed and not selectionHudActive, 'Selection HUD is unavailable')
        scope:Defer(function()
            selectionHudActive = false
        end)
        selectionHudActive = true
        scope:Bind(selectionChanged, function(_, selection) refresh(selection) end)
        refresh(GetSelection())
    end

    local function RegisterFeatureInternal(id, start, option)
        if disposed then return false, 'Claret session is disposed' end
        if type(id) ~= 'string' or id == '' or type(start) ~= 'function' or not option then
            return false, 'Feature ID, start function and enabled option required'
        end
        if registered[id] then return false, 'Feature already registered: ' .. id end
        local valid, validOption = pcall(function()
            return type(option.Get)=='function' and option.OnChanged
                and type(option.OnChanged.Add)=='function' and type(option.OnChanged.Remove)=='function'
        end)
        if not valid or not validOption then return false, 'Invalid feature option' end
        registered[id] = true
        if registry then
            local ok, err = pcall(function()
                registry:Register(id, start)
                registry:BindOption(id, option)
            end)
            if not ok then
                registry:Unregister(id)
                registered[id] = nil
                return false, tostring(err)
            end
        else
            table.insert(pending, { id = id, start = start, option = option })
        end
        return true
    end
    local function RegisterFeature(id, start, option)
        if type(id)=='string' and string.sub(string.lower(id),1,7)=='claret.' then
            return false, 'Reserved feature ID: '..id
        end
        return RegisterFeatureInternal(id,start,option)
    end
    local function RegisterPublicFeature(id, start, option)
        if id=='hotbuild' or id=='claretui' or id=='probe' then
            return false, 'Reserved feature ID: '..id
        end
        return RegisterFeature(id,start,option)
    end
    local function ResolveFeatureId(id)
        if registered[id] then return id end
        if id=='hotbuild' and registered['claret.hotbuild'] then return 'claret.hotbuild' end
        if id=='claretui' and registered['claret.ui'] then return 'claret.ui' end
        return id
    end
    local officialBinding, bindError = officialModules.Bind(function(definition)
        local ok, result, message = pcall(function() return menu:RegisterOfficial(definition) end)
        if not ok then return false, tostring(result) end
        return result, message
    end, RegisterFeatureInternal)
    if not officialBinding then error(logPrefix .. tostring(bindError)) end

    ReUI.Core.OnPostCreateUI(function()
        local owner
        local started, startError = pcall(function()
        local Group = import('/lua/maui/group.lua').Group
        local parent = GetFrame(0)
        owner = Group(parent)
        ReUI.UI.FloorLayoutFor(owner):Fill(parent)
        owner:DisableHitTest()

        registry = Registry.Create(function(message)
            WARN(logPrefix .. message)
        end, function(message)
            LOG(logPrefix .. message)
        end)

        -- FAF publishes this event only for visible selections. The accessor may
        -- still report the previous selection while the observer is running.
        local observeSelection = import('/lua/ui/game/gamemain.lua').ObserveSelection
        observeSelection:AddObserver(function(info)
            currentSelection = info.newSelection or {}
            transportCargo:Reset()
            selectionChanged:Invoke(nil, currentSelection)
        end, 'ClaretCore')
        local onDestroy = owner.OnDestroy
        local stopMinimap = minimap:Start(owner)
        owner.OnDestroy = function(self)
            if selectionGate then selectionGate.Destroy() end
            disposed = true
            uiReady = false
            officialModules.Unbind(officialBinding)
            publicLocalization.Destroy()
            observeSelection:AddObserver(nil, 'ClaretCore')
            currentSelection = nil
            menuKey:Destroy()
            menu:Destroy()
            transportCargo:Destroy()
            stopMinimap()
            if strategicRings then strategicRings:Destroy(); strategicRings = nil end
            if registry then
                registry:Destroy()
                registry = nil
            end
            selectionChanged:Clear()
            options.language.OnChanged:Remove(languageChanged)
            LOG(logPrefix .. 'session disposed')
            onDestroy(self)
        end

        for _, feature in ipairs(pending) do
            local ok, err = pcall(function()
                registry:Register(feature.id, feature.start)
                registry:BindOption(feature.id, feature.option)
            end)
            if not ok then
                registry:Unregister(feature.id)
                registered[feature.id] = nil
                WARN(logPrefix .. 'feature registration failed: ' .. tostring(err))
            end
        end
        pending = {}
        menuKey:Start()
        uiReady = true
        if selectionGate and selectionGate.Start then
            selectionGate.Start(owner, {IsKeyCaptureActive = function() return menu:IsKeyCaptureActive() end})
        end
        local welcomeOk, welcomeError = pcall(function()
            local Welcome = import('/mods/ClaretCore/modules/Welcome.lua')
            if Welcome.ShouldShowWelcome(options.welcomeDismissed:Get()) then
                Welcome.Create(owner, menuKey, options.welcomeDismissed, options.language)
            end
        end)
        if not welcomeOk then WARN(logPrefix .. 'welcome window failed: ' .. tostring(welcomeError)) end
        LOG(logPrefix .. 'ready; replay=' .. tostring(isReplay))
        end)
        if not started then
            if selectionGate then selectionGate.Destroy() end
            disposed = true
            uiReady = false
            officialModules.Unbind(officialBinding)
            publicLocalization.Destroy()
            if owner then pcall(function() owner:Destroy() end) end
            pcall(function() import('/lua/ui/game/gamemain.lua').ObserveSelection:AddObserver(nil, 'ClaretCore') end)
            pcall(function() menuKey:Destroy() end)
            pcall(function() menu:Destroy() end)
            pcall(function() transportCargo:Destroy() end)
            if registry then pcall(function() registry:Destroy() end); registry=nil end
            pcall(function() options.language.OnChanged:Remove(languageChanged) end)
            WARN(logPrefix .. 'UI initialization failed: ' .. tostring(startError))
        end
    end)

    local function RegisterModule(definition)
        local ok, result, message = pcall(function() return menu:RegisterModule(definition) end)
        if not ok then return false, tostring(result) end
        return result, message
    end
    local function RegisterSection(definition)
        local ok, result, message = pcall(function() return menu:Register(definition) end)
        if not ok then return false, tostring(result) end
        return result, message
    end
    local function CopyTokens(source)
        local result = {}
        for key, value in pairs(source) do
            if type(value) ~= 'table' then result[key] = value end
        end
        return result
    end
    local function GetTheme()
        local theme = import('/mods/ClaretCore/modules/Theme.lua')
        return {Colors=CopyTokens(theme.Colors),Metrics=CopyTokens(theme.Metrics),Fonts=CopyTokens(theme.Fonts)}
    end
    local capabilities = {
        module_registry_v1=true, settings_sections=true, features=true,
        localization_v1=true, theme_tokens=true, module_events=true,
    }
    local function HasCapability(name)
        return type(name)=='string' and capabilities[name]==true
    end
    local api = {
        Version=1,
        HasCapability=HasCapability,
        RegisterModule=RegisterModule,
        RegisterSettingsSection=RegisterSection,
        RegisterFeature=RegisterPublicFeature,
        GetFeatureState=function(id)
            if not registry then return 'unavailable' end
            local ok,state,message=pcall(function() return registry:GetState(ResolveFeatureId(id)) end)
            if not ok then return nil,tostring(state) end
            return state,message
        end,
        GetModuleState=function(id) return menu:GetModule(id) end,
        ListModules=function() return menu:ListModules() end,
        SubscribeModules=function(owner,callback) return menu:SubscribeModules(owner,callback) end,
        UnsubscribeModules=function(owner) menu:UnsubscribeModules(owner) end,
        Localization={
            Register=function(namespace,tables)
                local ok,result,message=pcall(function() return publicLocalization.Register(namespace,tables) end)
                if not ok then return false,tostring(result) end
                return result,message
            end,
            Text=publicLocalization.Text,
            GetLanguage=Localization.GetLanguage,
            Subscribe=Localization.Subscribe,
            Unsubscribe=Localization.Unsubscribe,
        },
        GetTheme=GetTheme,
        IsMenuOpen=function() return menu:IsOpen() end,
        IsKeyCaptureActive=function() return menu:IsKeyCaptureActive() end,
    }
    if isReplay == false and type(rawget(_G, '__active_mods')) == 'table' then
        local ok, gate = pcall(function()
            return import('/mods/ClaretCore/modules/SelectionHandoff.lua').Install(ReUI.Core, isReplay,
                function() return uiReady and not disposed end)
        end)
        if ok then selectionGate = gate
        else WARN(logPrefix .. 'selection gate unavailable: ' .. tostring(gate)) end
    end
    return {
        GetFeatureState = function(id)
            if not registry then return 'unavailable' end
            return registry:GetState(ResolveFeatureId(id))
        end,
        RegisterFeature = RegisterFeature,
        UseSelectionHud = UseSelectionHud,
        RegisterSettingsSection = RegisterSection,
        RegisterModule = RegisterModule,
        GetAPIVersion = function() return 1 end,
        HasCapability = HasCapability,
        APIv1 = api,
        ClaimSelectionGateV1 = selectionGate and selectionGate.Claim,
        RegisterSelectionPolicyV1 = selectionGate and selectionGate.RegisterPolicy,
        SelectExplicitRosterV1 = selectionGate and selectionGate.SelectExplicit,
        MarkerLayoutV1 = markerLayout,
        Localization = Localization,
        IsMenuOpen = function() return menu:IsOpen() end,
        IsKeyCaptureActive = function() return menu:IsKeyCaptureActive() end,
        AppendTransportCargo = function(selection)
            if isReplay or not uiReady or disposed then return false end
            local callOk, directOk, directMessage, directFallback = pcall(function()
                return import('/mods/ClaretCore/modules/ReUICargoIndicator.lua').AppendNext()
            end)
            if callOk and directOk and directMessage then
                if directFallback then WARN(logPrefix .. tostring(directFallback)) end
                return true
            end
            local reason, fallbackAllowed
            if not callOk then
                reason, fallbackAllowed = directOk, true
            else
                reason, fallbackAllowed = directMessage, directFallback
            end
            if not fallbackAllowed then
                WARN(logPrefix .. 'transport cargo append failed: ' .. tostring(reason))
                return false
            end

            local okFallback, unit, index, cargo = transportCargo:Append(selection)
            if not okFallback or not unit then return false end
            local markCallOk, marked, markError = pcall(function()
                return import('/mods/ClaretCore/modules/ReUICargoIndicator.lua').Mark(unit, cargo)
            end)
            if not markCallOk or not marked then
                WARN(logPrefix .. 'transport cargo HUD fallback failed: ' .. tostring(markCallOk and markError or marked))
            end
            return true, unit, index
        end,
        CreateStrategicRing = function(includeVision)
            if not uiReady or disposed or not strategicRings then return false, 'Strategic rings are unavailable' end
            return strategicRings:CreateHover(includeVision == true)
        end,
    }
end

