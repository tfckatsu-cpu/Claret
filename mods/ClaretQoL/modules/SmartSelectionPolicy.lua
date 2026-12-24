-- Builder policy. The host snapshots inputs at the selection event and
-- decides whether that event is eligible. Context and rosters must be fresh
-- snapshots of the same event; this module does not establish provenance.
local modifiers = import('/mods/ClaretQoL/modules/SelectionModifiers.lua')
local filters = import('/mods/ClaretQoL/modules/SmartSelectionFilters.lua')
local engine = import('/mods/ClaretQoL/modules/SmartSelectionEngine.lua')

function CaptureBuilder(enabled, engineer, factory, shift, ctrl, alt)
    if enabled ~= true then return nil end
    local mode = modifiers.Resolve(engineer, factory, shift, ctrl, alt)
    if not mode then return nil end
    return {builder = true, mode = mode}
end

function InstallAssistClick(reui, canUse)
    local world = import('/lua/ui/game/worldview.lua')
    local game = import('/lua/ui/game/gamemain.lua')
    local commands = import('/lua/ui/game/commandmode.lua')
    local pending
    reui.Core.Hook('/lua/ui/controls/worldview.lua', 'WorldView', function(base)
        local handle = base.HandleEvent
        return Class(base) {
            HandleEvent = function(view, event)
                local kind = event.Type
                if kind ~= 'ButtonPress' and kind ~= 'ButtonDClick' then return handle(view, event) end
                local primary = view == world.viewLeft or view == world.viewRight
                if primary then pending = nil end
                local handled = handle(view, event)
                if handled or not primary or kind ~= 'ButtonDClick' then return handled end
                local m = event.Modifiers
                if not m or not m.Left or m.Right or m.Middle or m.Shift or m.Ctrl or m.Alt
                    or not canUse() or not view.CursorOverWorld or view:IsInputLocked()
                    or game.gameUIHidden or GetInputCapture()
                    or commands.GetCommandMode()[1] then return handled end
                local info = GetRolloverInfo()
                local unit = info and info.userUnit
                local army = GetFocusArmy()
                if not unit or army < 1 or IsDestroyed(unit) or unit:IsDead() or unit:GetArmy() ~= army
                    or unit:GetEntityId() ~= info.entityId or unit:GetUnitId() ~= info.blueprintId
                    or not engine.Guarding(unit) then return handled end
                local click = {unit = unit, blueprint = info.blueprintId}
                pending = click
                -- FAF handles the native selection after the Lua handler returns.
                ForkThread(function()
                    WaitFrames(1)
                    if pending == click then pending = nil end
                end)
                return handled
            end,
        }
    end)
    return function()
        local click = pending
        pending = nil
        return click
    end
end

local function ApplyAssistClick(units, old, click)
    -- The first click selects the clicked unit. Accept only the same-type
    -- expansion of that selection, and leave the clicked unit selected.
    if table.getn(old) ~= 1 or old[1] ~= click.unit then return nil end
    local result, hasClicked = {}, false
    for _, unit in ipairs(units) do
        if unit:GetUnitId() ~= click.blueprint then return nil end
        if unit == click.unit then hasClicked = true end
        if unit == click.unit or engine.Guarding(unit) then table.insert(result, unit) end
    end
    if hasClicked then return result end
end

function CreateBuilder(getOptions, isKeyDown, takeAssistClick)
    local function Value(option)
        if option then return option:Get() end
    end
    local function ReadOptions()
        local options = getOptions()
        if not options then return nil end
        local legacy = Value(options.builderEnabled)
        local engineer, editedEngineer = modifiers.BuilderChoice(legacy, Value(options.builderEngineerModifier),
            Value(options.builderEngineerChoice))
        local factory, editedFactory = modifiers.BuilderChoice(legacy, Value(options.builderFactoryModifier),
            Value(options.builderFactoryChoice))
        if editedEngineer or editedFactory then
            -- After an edit, only a well-formed assignment can participate.
            -- The editor still reports invalid saved values without rewriting them.
            engineer = modifiers.Normalize(engineer) or 'none'
            factory = modifiers.Normalize(factory) or 'none'
        end
        local assists = Value(options.selectionSkipAssist) == true
        return {
            builder = engineer ~= 'none' or factory ~= 'none',
            engineer = engineer or false,
            factory = factory or false,
            assists = assists,
            assistEngineers = assists and Value(options.selectionSkipAssistEngineers) == true,
            assistFactories = assists and Value(options.selectionFilterAssistFactories) == true,
        }
    end
    local function ApplyAssist(units, old, added, context)
        if not context.skipAssisting then return units end
        local click = context.assistClick
        if click then
            local result = ApplyAssistClick(units, old, click)
            if result then return result end
        end
        return filters.ApplyAdded(units, old, added, {
            classify = engine.ClassifyForAssist,
            isAssisting = engine.Guarding,
            skipAssisting = context.skipAssisting,
            skipAssistingEngineers = context.settings.assistEngineers,
            skipAssistingFactories = context.settings.assistFactories,
        })
    end
    return {
        Capture = function()
            local click = takeAssistClick and takeAssistClick()
            local settings = ReadOptions()
            if not settings then return nil end
            local context
            -- Same native key codes as FAF WorldView.
            local shift = (settings.assists or settings.builder) and not not isKeyDown(16)
            if settings.builder and shift then
                local ctrl, alt = not not isKeyDown(17), not not isKeyDown(18)
                context = CaptureBuilder(settings.builder, settings.engineer, settings.factory, shift, ctrl, alt)
            end
            -- Shift bypasses assist filtering, not an assigned builder chord.
            local skipAssisting = settings.assists and not shift
            if context or skipAssisting then
                context = context or {}
                context.settings = settings
                context.skipAssisting = skipAssisting
                context.assistClick = skipAssisting and click or nil
                return context
            end
        end,
        -- A plain replacement box can add a native-omitted SACU. Snapshot
        -- the same assist settings even if they are off; don't consume a click.
        CaptureBoxPolicy = function()
            local settings = ReadOptions()
            if settings then return {settings = settings, skipAssisting = settings.assists} end
        end,
        IsCurrent = function(context)
            local settings = ReadOptions()
            if not settings then return false end
            for key, value in pairs(settings) do
                if context.settings[key] ~= value then return false end
            end
            return true
        end,
        Apply = function(units, old, added, context)
            local selected = ApplyBuilder(units, old, added, context)
            return ApplyAssist(selected, old, added, context)
        end,
        ApplyAssist = ApplyAssist,
    }
end

function ApplyBuilder(units, old, added, context)
    if type(context) ~= 'table' or rawget(context, 'builder') ~= true then
        return units
    end
    local mode = rawget(context, 'mode')
    if mode ~= 'engineer' and mode ~= 'factory' then return units end
    return filters.BuildersAdded(units, old, added, {
        mode = mode,
        classify = engine.Classify,
        blueprint = engine.Blueprint,
    })
end
