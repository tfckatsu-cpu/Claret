local function IsBuilding(id)
    local bp = type(id) == 'string' and __blueprints[id]
    return bp and bp.CategoriesHash and bp.CategoriesHash.STRUCTURE
end

local function IsUpgrade(id)
    local general = __blueprints[id].General or {}
    local upgradesFrom = general.UpgradesFrom
    local upgradesFromBase = general.UpgradesFromBase
    if upgradesFrom == 'none' then return false end
    for _, unit in ipairs(GetSelectedUnits() or {}) do
        local bp = unit:GetBlueprint()
        local current = bp.General or {}
        -- Stock also presents the next tier of a two-stage upgrade chain.
        -- Require a real predecessor; absent metadata must never match.
        if (type(upgradesFrom) == 'string' and upgradesFrom ~= ''
            and (upgradesFrom == bp.BlueprintId or upgradesFrom == current.UpgradesTo))
            or (type(upgradesFromBase) == 'string' and upgradesFromBase ~= '' and upgradesFromBase ~= 'none'
            and (upgradesFromBase == bp.BlueprintId or upgradesFromBase == current.UpgradesFromBase)) then
            return true
        end
    end
    return false
end

local function InstallStock(enabled)
    local panel = import('/lua/ui/game/construction.lua')
    local originalClick = panel.OnClickHandler
    local originalKey = panel.BuildTemplate
    local usingKey, retired = false, false

    local function onClick(button, modifiers)
        if retired then return originalClick(button, modifiers) end
        local item = button.Data
        if enabled() and not usingKey and item then
            if item.type == 'item' and IsBuilding(item.id) and not IsUpgrade(item.id) then return true end
            if item.type == 'templates' and not modifiers.Right and type(item.template.templateData[1]) == 'number' then
                -- Stock uses Right for the editor; every other click enters placement.
                -- Building templates start with dimensions; factory templates contain queue entries.
                return true
            end
        end
        return originalClick(button, modifiers)
    end

    local function onKey(key, modifiers)
        if retired or not enabled() then return originalKey(key, modifiers) end
        local previous = usingKey
        usingKey = true
        local ok, result = pcall(originalKey, key, modifiers)
        usingKey = previous
        if not ok then error(result) end
        return result
    end

    panel.OnClickHandler = onClick
    panel.BuildTemplate = onKey
    return function()
        retired = true -- retained button/foreign callbacks now only forward
        if panel.OnClickHandler == onClick then panel.OnClickHandler = originalClick end
        if panel.BuildTemplate == onKey then panel.BuildTemplate = originalKey end
    end
end

local function InstallReUI(panel, enabled)
    local replacements = {}
    local retired = false
    local function GuardHandler(definition)
        local name = definition.name
        if name ~= 'BuildOptions' and name ~= 'BuildTemplates' then return end
        local component = definition.handler.ComponentClass
        if replacements[component] then return end
        local previous = component.HandleEvent
        local function handle(self, item, event)
            if not retired and (event.Type == 'ButtonPress' or event.Type == 'ButtonDClick') and enabled() then
                if name == 'BuildOptions' and IsBuilding(self.data.id) then return true end
                if name == 'BuildTemplates' and event.Modifiers.Left then return true end
            end
            return previous(self, item, event)
        end
        replacements[component] = { previous = previous, current = handle }
        component.HandleEvent = handle
    end
    for _, definition in ipairs(panel.PrimaryHandlers) do GuardHandler(definition) end
    for _, definition in ipairs(panel.SecondaryHandlers) do GuardHandler(definition) end
    return function()
        retired = true
        for component, saved in pairs(replacements) do
            if component.HandleEvent == saved.current then component.HandleEvent = saved.previous end
        end
    end
end

function Install(enabled)
    if ReUI.Exists('ReUI.Construction >= 1.3.0') then
        local cleanup = InstallReUI(ReUI.Construction.Panel, enabled)
        LOG('[ClaretHardcore] Building mouse guard installed: ReUI Construction')
        return cleanup
    end
    local cleanup = InstallStock(enabled)
    LOG('[ClaretHardcore] Building mouse guard installed: stock construction')
    return cleanup
end

local function BlueprintTags(id)
    local bp = type(id) == 'string' and __blueprints[id]
    return bp and bp.CategoriesHash
end

local function PointDefenseTierFromTags(tags)
    if tags and tags.STRUCTURE and tags.DEFENSE and tags.DIRECTFIRE and not tags.ANTINAVY then
        return tags.TECH1 and 1 or tags.TECH2 and 2 or 3
    end
end

function PointDefenseTier(id)
    return PointDefenseTierFromTags(BlueprintTags(id))
end

local function PlacementReason(id, fullBan, quota)
    local function BlueprintReason(blueprint)
        local tags = BlueprintTags(blueprint)
        local tier = PointDefenseTierFromTags(tags)
        if quota and (tier == 1 or tier == 2) then
            if quota.IsFull(tier) then return 'quotaBlocked' end
        elseif fullBan and (tier or (tags and tags.STRUCTURE and tags.TECH1 and tags.ANTIAIR)) then
            return 'defenseBlocked'
        end
    end

    local template = GetActiveBuildTemplate()
    if type(template) == 'table' and type(template[3]) == 'table' and template[3][1] == id then
        for i = 3, table.getn(template) do
            local entry = template[i]
            local reason = type(entry) == 'table' and BlueprintReason(entry[1])
            if reason then return reason end
        end
    else
        return BlueprintReason(id)
    end
end

function InstallDefense(scope, enabled, localization, quota, quotaEnabled)
    local world = import('/lua/ui/game/worldview.lua')
    local commands = import('/lua/ui/game/commandmode.lua')
    local color = import('/mods/ClaretCore/modules/Theme.lua').Colors.warning
    local handlers = setmetatable({}, { __mode = 'k' })
    local swallowedPress = false
    local quotaPress

    local function ShouldBlock(event)
        local kind = event.Type
        local release = kind == 'ButtonRelease'
        if not release and kind ~= 'ButtonPress' and kind ~= 'ButtonDClick' then return false end
        local modifiers = event.Modifiers
        if modifiers and modifiers.Middle then return false end
        if modifiers and modifiers.Right then
            if not release then
                swallowedPress, quotaPress = false, nil
            end
            return false
        end
        local swallowRelease = release and swallowedPress
        local quotaRelease = release and quotaPress
        swallowedPress = false
        quotaPress = nil
        if swallowRelease then return true end
        if not (quotaRelease or (modifiers and modifiers.Left)) then return false end
        local fullBan, limited = enabled(), quotaEnabled and quotaEnabled()
        if not (fullBan or limited) then return false end

        local mode = commands.GetCommandMode()
        local data = mode[2]
        if mode[1] ~= 'build' or not data or data.cheat or data.callback then return false end
        local reason = PlacementReason(data.name, fullBan, limited and quota)
        if not reason then
            quotaPress = limited and not release
            return false
        end
        swallowedPress = not release
        if quotaRelease then commands.EndCommandMode(true) end
        import('/lua/ui/game/textdisplay.lua').PrintToScreen {
            text = localization.Text('clarethardcore.' .. reason),
            size = 16, color = color, duration = 2, location = 'centerbottom',
        }
        return true
    end

    local function GuardView(view)
        local previous = view.HandleEvent
        local saved = handlers[view]
        if saved and saved.current == previous then return end
        local function HandleEvent(self, event)
            if handlers[self] and handlers[self].current == HandleEvent and ShouldBlock(event) then return true end
            return previous(self, event)
        end
        handlers[view] = { previous = previous, current = HandleEvent }
        view.HandleEvent = HandleEvent
    end

    local function GuardViews()
        for _, view in pairs(world.GetWorldViews()) do GuardView(view) end
    end

    local register = world.RegisterWorldView
    local function Register(view)
        local result = register(view)
        if not scope.closed then GuardView(view) end
        return result
    end
    local mark = world.MarkStartPositions
    local function Mark(positions)
        local result = mark(positions)
        -- Stock start markers add handlers that don't forward the previous return value.
        if not scope.closed then GuardViews() end
        return result
    end
    scope:Defer(function()
        if world.RegisterWorldView == Register then world.RegisterWorldView = register end
        if world.MarkStartPositions == Mark then world.MarkStartPositions = mark end
        for view, saved in pairs(handlers) do
            if not IsDestroyed(view) and view.HandleEvent == saved.current then view.HandleEvent = saved.previous end
        end
        handlers = {}
    end)
    world.RegisterWorldView = Register
    world.MarkStartPositions = Mark
    GuardViews()
end
