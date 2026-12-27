-- Claret UI section: feature navigation on the left and settings on the right.
local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local C = Theme.Colors
local M = Theme.Metrics
local Group = import('/lua/maui/group.lua').Group
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local UI = import('/lua/ui/uiutil.lua')
local Helpers = import('/lua/maui/layouthelpers.lua')
local IntegerSlider = import('/lua/maui/slider.lua').IntegerSlider
local selectionFields = import('/mods/ClaretUI/modules/SelectionHudFields.lua').Fields

local LIST_WIDTH = 224
local DETAIL_WIDTH = 384
local DETAIL_GAP = M.panelGap
local ROW_HEIGHT = M.rowHeight
local ROW_GAP = 8
local SECTION_HEADER_HEIGHT = M.panelGap + ROW_GAP
local NAV_SECTION_GAP = 12
local NAV_ICON_SIZE = M.text
local NAV_ICON_PATH = '/mods/ClaretUI/textures/navigation/'
local InfoBadge = rawget(Theme, 'InfoBadge')
local WarningBadge = InfoBadge and rawget(Theme, 'HelpBadge')
local DETAIL_HEADER_HEIGHT = 68
local DETAIL_ROW_GAP = 8
local MARKER_PREVIEW_WIDTH = M.buttonHeight * 2 + ROW_GAP
local PREVIEW_KEYS = {
    { value = 'SHIFT', labelKey = 'claretui.key.shift', width = 60 },
    { value = 'CONTROL', labelKey = 'claretui.key.control', width = 60 },
}

local function DetailGap(group)
    return group.advancedOpen and group.expandedGap or DETAIL_ROW_GAP
end

local function VisibleEntries(group)
    if not group.advancedOpen and InfoBadge then return group.entries end
    local entries = {}
    for _, entry in ipairs(group.entries) do
        table.insert(entries, entry)
        -- Earlier supported Core builds have no hover cards.
        if not InfoBadge and entry.hintKey then
            table.insert(entries, { labelKey = entry.hintKey, kind = 'hint', height = M.markerLayoutHandle })
        end
        if group.advancedOpen and entry.kind == 'disclosure' then
            for _, advanced in ipairs(group.advancedEntries) do table.insert(entries, advanced) end
        end
    end
    return entries
end

local function MarkerPage(options, markerLayout, markerEditor)
    local entries, available = {}, {}
    local function Add(key, option)
        if key == 'stars' then
            available.assist_target, available.assist_helper = true, true
        else
            available[key] = true
        end
        table.insert(entries, { labelKey = 'claretui.marker_layout.' .. key, option = option,
            kind = option and 'slider' or 'position', height = 54, marker = key, inset = MARKER_PREVIEW_WIDTH })
    end
    Add('idle', options.idleMarkerScale)
    Add('engineer', options.engineerIndicatorsScale)
    Add('mex_tier', options.mexOverlayScale)
    Add('mex_upgrade', options.upgradeMarkerScale)
    -- Resolve optional providers when the menu opens, after all Main calls.
    -- Looking up a missing mod via Options.Mods would load its Options.lua.
    local hasQoL, stars = pcall(function() return rawget(ReUI.ClaretQoL, 'AssistStarScaleV1') end)
    if hasQoL then
        if stars or (markerLayout and markerLayout.Has('qol.assist_target')) then Add('stars', stars) end
        -- The padlock requires QoL's selection filter.
        local loaded, lock = pcall(function() return rawget(ReUI.ClaretHotbuild, 'SelectionLockScaleV1') end)
        if loaded and (lock or (markerLayout and markerLayout.Has('hotbuild:lock'))) then Add('lock', lock) end
    end
    return {
        labelKey = 'claretui.marker_layout.title',
        descriptionKey = markerEditor and 'claretui.marker_layout.description' or 'claretui.marker_scale.description',
        markerLayoutHeight = markerEditor and markerEditor.Height(),
        markers = available,
        headerHeight = ROW_HEIGHT,
        rowsX = markerEditor and M.markerLayoutBoard + DETAIL_GAP or 0,
        rowWidth = markerEditor and DETAIL_WIDTH - M.panelGap * 2 or DETAIL_WIDTH,
        entries = entries,
    }
end

local function SaveProfileOption(option, previous, value, setting)
    local ok, err = pcall(function()
        option:Set(value)
        option:Save()
        SavePreferences()
    end)
    if not ok then
        WARN('[ClaretUI] Could not save ' .. setting .. ': ' .. tostring(err))
        local restored = pcall(function()
            option:Set(previous)
            option:Save()
            SavePreferences()
        end)
        if not restored then WARN('[ClaretUI] Could not restore ' .. setting) end
    end
    return ok
end

-- The section factory is a module global: FAF's import returns the module
-- environment, and a `local` name is never visible to the caller.
function Create(parent, layout, options, coreOptions, markerLayout)
    local scale = layout.scale
    local pixel = Helpers.GetPixelScaleFactor()
    local ratio = scale / pixel
    local L = ReUI.UI.FloorLayouter(scale)
    local Localization = ReUI.ClaretCore.Localization

    local function T(key)
        return Localization.Text(key) or key
    end

    local function Text(owner, key, x, y, size, color)
        local control = UI.CreateText(owner, key and T(key) or '', size * ratio, Theme.Fonts.body)
        control:SetColor(color)
        control:DisableHitTest()
        L(control):AtLeftTopIn(owner, x, y)
        control.Depth:Set(function() return owner.Depth() + 2 end)
        return control
    end

    local function Divider(owner, y)
        local divider = Bitmap(owner)
        divider:SetSolidColor(C.border)
        divider:DisableHitTest()
        divider.Depth:Set(function() return owner.Depth() + 1 end)
        L(divider):AtLeftTopIn(owner, 0, y)
        divider.Height:Set(math.max(1, L:ScaleNumber(1)))
        return divider
    end

    local function AddSectionHeading(owner, labelKey, y)
        local heading = Text(owner, labelKey, 0, y + 2, M.secondaryText, C.muted)
        heading:SetFont(Theme.Fonts.heading, M.secondaryText * ratio)
        local divider = Divider(owner, y + SECTION_HEADER_HEIGHT / 2)
        L(divider):AtRightIn(owner, 0)
        local gap = L:ScaleNumber(ROW_GAP)
        divider.Left:Set(function() return math.min(owner.Right(), heading.Right() + gap) end)
        return heading
    end

    local selectionEntries = {
        { labelKey = 'claretui.selection.enabled', option = options.selectionHud, height = M.coreRowHeight },
        { labelKey = 'claretui.selection.dynamic',
            option = options.selectionDynamic, height = ROW_HEIGHT },
        { labelKey = 'claretui.selection.labels', option = options.selectionLabels, height = ROW_HEIGHT },
        { labelKey = 'claretui.mex.panel_locked',
            option = options.selectionLocked, height = ROW_HEIGHT },
        { labelKey = 'claretui.mex.panel_scale', option = options.selectionScale, kind = 'slider', height = 62 },
        { labelKey = 'claretui.mex.panel_transparency', option = options.selectionTransparency,
            kind = 'slider', height = 62, min = 0, max = 100, defaultValue = 0 },
        { labelKey = 'claretui.selection.advanced', kind = 'disclosure', height = ROW_HEIGHT },
    }
    local selectionAdvanced = {}
    for _, field in ipairs(selectionFields) do
        table.insert(selectionAdvanced, { labelKey = 'claretui.selection.' .. field.key,
            option = options['selection_' .. field.key], height = ROW_HEIGHT })
    end

    local markerEditor = markerLayout and import('/mods/ClaretUI/modules/MarkerLayoutEditor.lua')
    local indicatorPages = {
        MarkerPage(options, markerLayout, markerEditor),
        {
            labelKey = 'claretui.mex.title',
            descriptionKey = 'claretui.mex.description',
            entries = {
                { labelKey = 'claretui.mex.panel', option = options.mexPanel, height = ROW_HEIGHT },
                { labelKey = 'claretui.mex.panel_mode', option = options.mexPanelMode, kind = 'choice', height = ROW_HEIGHT,
                    choices = {
                        { value = 'static', labelKey = 'claretui.mex.mode_static', width = 82 },
                        { value = 'dynamic', labelKey = 'claretui.mex.mode_dynamic', width = 106 },
                    },
                },
                { labelKey = 'claretui.mex.overlay', option = options.mexOverlay, height = ROW_HEIGHT },
                { labelKey = 'claretui.mex.panel_locked',
                    option = options.mexPanelLocked, height = ROW_HEIGHT },
                { labelKey = 'claretui.mex.panel_scale', option = options.mexPanelScale, kind = 'slider', height = 62 },
                { labelKey = 'claretui.mex.panel_transparency', option = options.mexPanelTransparency,
                    kind = 'slider', height = 62, min = 0, max = 100, defaultValue = 0 },
            },
        },
        {
            labelKey = 'claretui.upgrade.title',
            descriptionKey = 'claretui.upgrade.description',
            entries = {
                { labelKey = 'claretui.upgrade.factories', option = options.upgradeFactories, height = ROW_HEIGHT },
                { labelKey = 'claretui.upgrade.mexes', option = options.mexNumbers, height = ROW_HEIGHT },
                { labelKey = 'claretui.upgrade.shields', option = options.upgradeShields, height = ROW_HEIGHT },
                { labelKey = 'claretui.upgrade.radar', option = options.upgradeRadar, height = ROW_HEIGHT },
                { labelKey = 'claretui.upgrade.sonar', option = options.upgradeSonar, height = ROW_HEIGHT },
            },
        },
        {
            labelKey = 'claretui.engineers.title',
            descriptionKey = 'claretui.engineers.description',
            entries = {
                { labelKey = 'claretui.engineers.enabled', option = options.engineerIndicators, height = M.coreRowHeight },
                { labelKey = 'claretui.engineers.hide_far', option = options.engineerIndicatorsHideFar, height = ROW_HEIGHT },
                { labelKey = 'claretui.engineers.idle_only', option = options.engineerIndicatorsIdleOnly, height = ROW_HEIGHT },
                { labelKey = 'claretui.engineers.optimize', hintKey = 'claretui.engineers.optimize_hint',
                    option = options.engineerIndicatorsOptimize, height = M.coreRowHeight },
            },
        },
        {
            labelKey = 'claretui.idle_buildings.title',
            descriptionKey = 'claretui.idle_buildings.description',
            entries = {
                { labelKey = 'claretui.idle_buildings.acu', option = options.idleBuildings, height = ROW_HEIGHT },
                { labelKey = 'claretui.idle_buildings.factories', option = options.idleFactories, height = ROW_HEIGHT },
            },
        },
    }
    local panelPages = {
        {
            labelKey = 'claretui.tab.commander',
            descriptionKey = 'claretui.tab.commander_description',
            entries = {
                { labelKey = 'claretui.setting.acu', option = options.acuHealth, height = M.coreRowHeight },
                { labelKey = 'claretui.setting.acu_compact',
                    option = options.acuCompact, height = M.coreRowHeight },
                { labelKey = 'claretui.setting.acu_upgrades', option = options.acuUpgradeIcons, height = M.coreRowHeight },
                { labelKey = 'claretui.setting.acu_veterancy', option = options.acuVeterancy, height = M.coreRowHeight },
                { labelKey = 'claretui.setting.acu_locked',
                    option = options.acuLocked, height = M.coreRowHeight },
                { labelKey = 'claretui.setting.acu_scale', option = options.acuScale, kind = 'slider', height = 62 },
                { labelKey = 'claretui.setting.acu_reset_position', kind = 'action', height = M.buttonHeight, action = function()
                    import('/mods/ClaretUI/modules/features/AcuHealth.lua').ResetPosition()
                end },
            },
        },
        {
            labelKey = 'claretui.selection.title',
            descriptionKey = 'claretui.selection.description',
            entries = selectionEntries,
            advancedEntries = selectionAdvanced,
        },
    }

    local legacyEconomy = type(rawget(_G, '__active_mods')) == 'table'
        and import('/mods/ClaretUI/modules/EconomyData.lua').LegacyActive()
    local spending = {
        { labelKey = 'claretui.economy.enabled', hintKey = 'claretui.economy.not_all',
            option = options.economyEnabled, height = ROW_HEIGHT },
        { labelKey = 'claretui.economy.compact', option = options.economyCompact, height = ROW_HEIGHT },
        { labelKey = 'claretui.economy.locked',
            option = options.economyLocked, height = ROW_HEIGHT },
        { labelKey = 'claretui.economy.passive',
            option = options.economyPassive, height = ROW_HEIGHT },
        { labelKey = 'claretui.economy.tooltips', option = options.economyTooltips, height = ROW_HEIGHT },
        { labelKey = 'claretui.mex.panel_scale', option = options.economyScale, kind = 'slider', height = 62 },
        { labelKey = 'claretui.mex.panel_transparency', option = options.economyTransparency,
            kind = 'slider', height = 62, min = 0, max = 100, step = 1, defaultValue = 0 },
    }
    if legacyEconomy then
        spending = { { labelKey = WarningBadge and 'claretui.economy.unavailable' or 'claretui.economy.no_legacy',
                warningKey = 'claretui.economy.no_legacy', kind = 'hint', height = M.coreRowHeight } }
    end
    table.insert(panelPages, { labelKey = 'claretui.economy.title',
        descriptionKey = 'claretui.economy.description', entries = spending })

    local mapPages = {
        {
            labelKey = 'claretui.positions.title',
            descriptionKey = 'claretui.positions.description',
            entries = {
                { labelKey = 'claretui.positions.enabled', option = options.revealPositions, height = M.coreRowHeight },
                { labelKey = 'claretui.positions.duration', option = options.revealPositionsDuration, kind = 'choice', height = ROW_HEIGHT,
                    choices = {
                        { value = 0, labelKey = 'claretui.positions.never', width = 48 },
                        { value = 60, labelKey = 'claretui.positions.one_minute', width = 42 },
                        { value = 300, labelKey = 'claretui.positions.five_minutes', width = 42 },
                        { value = 600, labelKey = 'claretui.positions.ten_minutes', width = 42 },
                    },
                },
                { labelKey = 'claretui.positions.scale', option = options.revealPositionsScale, kind = 'slider', height = 62 },
                { labelKey = 'claretui.positions.fill_transparency', option = options.revealPositionsFillTransparency,
                    kind = 'slider', height = 62, min = 0, max = 100, defaultValue = 20 },
            },
        },
        {
            labelKey = 'claretui.tab.minimap',
            descriptionKey = 'claretui.tab.minimap_description',
            entries = {
                { labelKey = 'claretui.setting.minimap_auto',
                    option = coreOptions.minimapAutoHide, height = M.coreRowHeight },
                { labelKey = 'claretui.setting.minimap_border', option = coreOptions.minimapBorderless, height = M.coreRowHeight },
            },
        },
        {
            labelKey = 'claretui.tab.rings',
            descriptionKey = 'claretui.tab.rings_description',
            entries = {
                { labelKey = 'claretui.setting.rings_attack_key',
                    kind = 'keypair', option = options.ringSelectionKey, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_build_key',
                    kind = 'keypair', option = options.ringBuildKey, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_enabled', hintKey = 'claretui.setting.rings_reclaim_hint',
                    option = options.allRings, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_regen_aura', option = options.ringsRegenAura, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_regen_aura_always',
                    option = options.ringsRegenAuraAlways, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_advanced', kind = 'disclosure', height = ROW_HEIGHT },
            },
            advancedEntries = {
                { labelKey = 'claretui.setting.rings_minimap', option = options.ringsMinimap, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_actual_build', option = options.ringsActualBuild, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_transport_test', option = options.ringsTransportTest, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_direct_fire', option = options.ringsDirectFire, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_indirect_fire', option = options.ringsIndirectFire, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_anti_air', option = options.ringsAntiAir, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_anti_navy', option = options.ringsAntiNavy, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_countermeasure', option = options.ringsCountermeasure, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_omni', option = options.ringsOmni, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_radar', option = options.ringsRadar, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_sonar', option = options.ringsSonar, height = ROW_HEIGHT },
                { labelKey = 'claretui.setting.rings_counter_intel', option = options.ringsCounterIntel, height = ROW_HEIGHT },
            },
        },
    }

    local rally = options.rally
    if rally then
        table.insert(mapPages, {
            labelKey = 'claretui.rally.title',
            descriptionKey = 'claretui.rally.description',
            flushOptions = true,
            entries = {
                { labelKey = 'claretui.rally.enabled', option = rally.enabled, height = M.coreRowHeight },
                { labelKey = 'claretui.rally.minimap', option = options.rallyMinimap, height = M.coreRowHeight },
                { labelKey = 'claretui.rally.style', option = rally.style, kind = 'choice', height = ROW_HEIGHT,
                    choices = {
                        { value = 1, labelKey = 'claretui.rally.minimal', width = 112 },
                        { value = 2, labelKey = 'claretui.rally.ribbon', width = 88 },
                    },
                },
                { labelKey = 'claretui.rally.width', option = rally.width, kind = 'choice', height = ROW_HEIGHT,
                    choices = {
                        { value = 1, labelKey = 'claretui.rally.width_1', width = 48 },
                        { value = 2, labelKey = 'claretui.rally.width_2', width = 48 },
                        { value = 3, labelKey = 'claretui.rally.width_3', width = 56 },
                    },
                },
                { labelKey = 'claretui.rally.opacity', option = rally.opacity, kind = 'choice', height = ROW_HEIGHT,
                    choices = {
                        { value = 45, labelKey = 'claretui.rally.opacity_45', width = 48 },
                        { value = 70, labelKey = 'claretui.rally.opacity_70', width = 48 },
                        { value = 100, labelKey = 'claretui.rally.opacity_100', width = 56 },
                    },
                },
                { labelKey = 'claretui.rally.flow', option = rally.flow, height = ROW_HEIGHT },
            },
        })
    end

    local communicationPages = {
        {
            labelKey = 'claretui.infoshare.title',
            descriptionKey = 'claretui.infoshare.description',
            -- Fit all six filters within the Core shell when expanded.
            expandedGap = 4,
            entries = {
                { labelKey = 'claretui.infoshare.generalHeading', kind = 'heading', height = SECTION_HEADER_HEIGHT },
                { labelKey = 'claretui.infoshare.filters',
                    kind = 'disclosure', height = ROW_HEIGHT },
                { labelKey = 'claretui.infoshare.listHeading', kind = 'heading', height = SECTION_HEADER_HEIGHT },
                { labelKey = 'claretui.infoshare.List', option = options.infoShareList, height = ROW_HEIGHT },
                { labelKey = 'claretui.infoshare.Compact', option = options.infoShareCompact, height = ROW_HEIGHT },
                { labelKey = 'claretui.infoshare.WorkNames', option = options.infoShareWorkNames, height = ROW_HEIGHT },
                { labelKey = 'claretui.infoshare.Locked',
                    option = options.infoShareLocked, height = ROW_HEIGHT },
                { labelKey = 'claretui.infoshare.Scale', option = options.infoShareScale, kind = 'slider', height = 62 },
                { labelKey = 'claretui.infoshare.Transparency', option = options.infoShareTransparency,
                    kind = 'slider', height = 62, min = 0, max = 100, defaultValue = 0 },
                { labelKey = 'claretui.infoshare.mapHeading', kind = 'heading', height = SECTION_HEADER_HEIGHT },
                { labelKey = 'claretui.infoshare.World', option = options.infoShareWorld, height = ROW_HEIGHT },
                { labelKey = 'claretui.infoshare.LabelScale', option = options.infoShareLabelScale, kind = 'slider', height = 62 },
                { labelKey = 'claretui.infoshare.ExperimentalIcon', option = options.infoShareExperimentalIcon, height = ROW_HEIGHT },
                { labelKey = 'claretui.infoshare.SmdIcon', option = options.infoShareSmdIcon, height = ROW_HEIGHT },
                { labelKey = 'claretui.infoshare.Silo', option = options.infoShareSilo, height = ROW_HEIGHT },
            },
            advancedEntries = {
                { labelKey = 'claretui.infoshare.Own', option = options.infoShareOwn, height = M.buttonHeight },
                { labelKey = 'claretui.infoshare.Allies', option = options.infoShareAllies, height = M.buttonHeight },
                { labelKey = 'claretui.infoshare.Smd', option = options.infoShareSmd, height = M.buttonHeight },
                { labelKey = 'claretui.infoshare.Experimental', option = options.infoShareExperimental, height = M.buttonHeight },
                { labelKey = 'claretui.infoshare.Acu', option = options.infoShareAcu, height = M.buttonHeight },
                { labelKey = 'claretui.infoshare.Hq', option = options.infoShareHq, height = M.buttonHeight },
            },
        },
        {
            labelKey = 'claretui.notifications.title',
            descriptionKey = 'claretui.notifications.description',
            entries = {
                { labelKey = 'claretui.notifications.hq_enabled', option = options.notificationsHQ, height = M.coreRowHeight },
                { labelKey = 'claretui.notifications.acu_enabled', option = options.notificationsACU, height = ROW_HEIGHT },
                { labelKey = 'claretui.notifications.nuke_enabled', option = options.notificationsNuke, height = ROW_HEIGHT },
                { labelKey = 'claretui.notifications.experimental_enabled', option = options.notificationsExperimental, height = ROW_HEIGHT },
                { labelKey = 'claretui.notifications.smd_enabled', option = options.notificationsSmd, height = ROW_HEIGHT },
                { labelKey = 'claretui.notifications.mode', option = options.notificationsMode, kind = 'choice', height = ROW_HEIGHT,
                    choices = {
                        { value = 'compact', labelKey = 'claretui.notifications.mode_compact', width = 112 },
                        { value = 'center', labelKey = 'claretui.notifications.mode_center', width = 112 },
                    },
                },
                { labelKey = 'claretui.notifications.scale', option = options.notificationsScale, kind = 'slider', height = 62 },
            },
        },
    }

    local root = Group(parent)
    root:DisableHitTest()
    L(root):Fill(parent)
    root.Depth:Set(function() return parent.Depth() + 1 end)
    local list = Group(root); list:DisableHitTest()
    list.Depth:Set(function() return root.Depth() + 1 end)
    L(list):AtLeftTopIn(root, 0, 0):Width(LIST_WIDTH)
    local sections = {
        { labelKey = 'claretui.nav.panels', icon = 'panels.png', pages = panelPages },
        { labelKey = 'claretui.nav.map', icon = 'map.png', pages = mapPages },
        { labelKey = 'claretui.nav.indicators', icon = 'indicators.png', pages = indicatorPages },
        { labelKey = 'claretui.nav.communication', icon = 'communication.png', pages = communicationPages },
    }
    local listHeight

    local rows = {}
    local detail
    local refreshDetail
    local thumbnail, suspended
    local function RefreshThumbnail(focus)
        if suspended or not thumbnail then return end
        local ok, err = pcall(thumbnail, false, focus)
        if not ok then
            pcall(thumbnail, true)
            thumbnail = nil
            WARN('[ClaretUI] Thumbnail update: ' .. tostring(err))
        end
    end
    local detailHeight
    local helps = {}
    local function CloseHelp()
        for _, help in ipairs(helps) do help.Close() end
    end
    local cancelMarkerPosition, cancelMarkerSize
    local selected
    local detailLeft = LIST_WIDTH + DETAIL_GAP

    -- Match the shape and pixel-safe outline of Core's launcher rows.
    local function ButtonSurface(control, width, height)
        local function Part(x, y, w, h)
            local part = Bitmap(control)
            part:DisableHitTest()
            -- Keep the fill below the inline badge and switch at depth + 1.
            part.Depth:Set(function() return control.Depth() end)
            L(part):AtLeftTopIn(control, x, y):Width(w):Height(h)
            return part
        end
        local fills = { Part(2, 0, width - 4, height), Part(0, 2, width, height - 4) }
        local paintOutline = Theme.Outline(control, L, width, height, C.border, 2)
        return function(fill, edge)
            for _, part in ipairs(fills) do part:SetSolidColor(fill) end
            paintOutline(edge)
        end
    end

    local function PaintRows()
        for _, row in ipairs(rows) do
            local active = selected == row.group
            local fill = row.pressed and C.pressed or row.hover and C.hover or active and C.selected or C.canvas
            row.paint(fill, active and C.selectedBorder or C.border)
            row.mark:SetSolidColor(active and C.accentText or C.transparent)
        end
    end

    local function CancelMarkerEdits()
        if cancelMarkerSize then cancelMarkerSize() end
        if cancelMarkerPosition then cancelMarkerPosition() end
    end

    local function ClearDetail()
        if detail then
            thumbnail = nil
            CloseHelp()
            helps = {}
            CancelMarkerEdits()
            cancelMarkerPosition = nil
            detail:Destroy()
            detail = nil
            refreshDetail = nil
        end
    end

    local function ApplySize()
        if not selected then
            layout.setSize(LIST_WIDTH, listHeight)
            return
        end
        local rowsHeight = 0
        for index, entry in ipairs(VisibleEntries(selected)) do
            rowsHeight = rowsHeight + entry.height
            if index > 1 then rowsHeight = rowsHeight + DetailGap(selected) end
        end
        detailHeight = (selected.headerHeight or DETAIL_HEADER_HEIGHT) + math.max(rowsHeight, selected.markerLayoutHeight or 0)
        local detailWidth = (selected.rowsX or 0) + (selected.rowWidth or DETAIL_WIDTH)
        layout.setSize(detailLeft + detailWidth, math.max(listHeight, detailHeight), {
            split = LIST_WIDTH + DETAIL_GAP / 2,
            left = listHeight,
            right = detailHeight,
        })
    end

    local function BuildPage(group)
        local page = Group(root)
        page:DisableHitTest()
        page.Depth:Set(function() return root.Depth() + 1 end)
        L(page):AtLeftTopIn(root, detailLeft, 0):AtRightIn(root, 0):AtBottomIn(root, 0)
        detail = page
        local previousHide = page.OnHide
        page.OnHide = function(self, hidden)
            if hidden then CloseHelp() end
            if previousHide then previousHide(self, hidden) end
        end

        local title = Text(page, group.labelKey, 0, 0, M.heading, C.text)
        title:SetFont(Theme.Fonts.heading, M.heading * ratio)
        local refreshRows = { function() title:SetText(T(group.labelKey)) end }
        local rowsX, rowWidth = group.rowsX or 0, group.rowWidth or DETAIL_WIDTH
        local y = group.headerHeight or DETAIL_HEADER_HEIGHT
        local function AddHelp(row, entry, top)
            local factory = entry.hintKey and InfoBadge or WarningBadge
            local bodyKey = entry.hintKey or entry.warningKey
            if not factory or not bodyKey then return end
            -- Match QoL Smart Selection: leave 8 units before the switch state.
            local help = factory(row, L, ratio, {
                x = rowWidth - 128, y = ROW_GAP,
                popupX = 0, popupY = entry.height + M.helpLineGap,
                popupWidth = rowWidth, popupBottom = detailHeight - top,
                text = function() return T(entry.labelKey), T(bodyKey) end,
            })
            table.insert(helps, help)
            table.insert(refreshRows, help.Refresh)
        end
        local description = Text(page, group.descriptionKey, 0, 32, M.secondaryText, C.muted)
        if group.markers then
            L(description):AtLeftTopIn(page, 0, 3)
            local gap = L:ScaleNumber(M.panelGap)
            description.Left:Set(function() return title.Right() + gap end)
        end
        table.insert(refreshRows, function() description:SetText(T(group.descriptionKey)) end)
        return page, refreshRows, rowsX, rowWidth, y, AddHelp
    end

    local function MountThumbnail(page, group, refreshRows)
        local ok, update = pcall(function()
            return import('/mods/ClaretUI/modules/PageThumbnail.lua').Create(
                page, parent, scale, detailHeight, group, options, coreOptions, T)
        end)
        if not ok then
            WARN('[ClaretUI] Thumbnail setup: ' .. tostring(update))
            return
        end
        thumbnail, suspended = update, false
        table.insert(refreshRows, RefreshThumbnail)
        RefreshThumbnail()
    end

    local function BuildDetail(group)
        local page, refreshRows, rowsX, rowWidth, y, AddHelp = BuildPage(group)
        local function SaveOption(option, value)
            if group.flushOptions then
                SaveProfileOption(option, option:Get(), value, group.labelKey)
            else
                option:Set(value)
                option:Save()
            end
        end
        local positions
        if group.markerLayoutHeight then
            local position = Group(page)
            position:DisableHitTest()
            position.Depth:Set(function() return page.Depth() + 1 end)
            L(position):AtLeftTopIn(page, 0, y):Width(M.markerLayoutBoard):Height(group.markerLayoutHeight)
            local refresh
            refresh, cancelMarkerPosition, positions = markerEditor.Create(position, L, ratio, M.markerLayoutBoard,
                markerLayout, T, group.markers)
            table.insert(refreshRows, refresh)
        end
        for _, entry in ipairs(VisibleEntries(group)) do
            local option = entry.option
            local row = Group(page)
            row.Depth:Set(function() return page.Depth() + 1 end)
            L(row):AtLeftTopIn(page, rowsX, y):Width(rowWidth):Height(entry.height)
            local labelKey = entry.labelKey
            AddHelp(row, entry, y)
            local label = entry.kind == 'heading' and AddSectionHeading(row, labelKey, 0)
                or Text(row, labelKey, 16, 6, M.buttonText, C.text)
            local preview, focus
            if entry.marker then
                markerEditor = markerEditor or import('/mods/ClaretUI/modules/MarkerLayoutEditor.lua')
                preview, focus = markerEditor.CreateSizePreview(row, L, entry.marker, entry.inset, entry.height, positions)
            end
            if entry.kind == 'position' then
                -- Older providers register positions without exporting a size option.
                L(label):AtLeftTopIn(row, entry.inset, M.panelGap)
                preview(100)
                table.insert(refreshRows, function() label:SetText(T(labelKey)) end)
            elseif entry.kind == 'heading' then
                row:DisableHitTest()
                table.insert(refreshRows, function() label:SetText(T(labelKey)) end)
            elseif entry.kind == 'slider' then
                local inset = entry.inset or 16
                L(label):AtLeftTopIn(row, inset, 2)
                local min, max, step = entry.min or 50, entry.max or 200, entry.step or 5
                local sliderWidth = rowWidth - inset - (entry.marker and 0 or 16)
                local slider = IntegerSlider(
                    row, false, min, max, step,
                    '/mods/ClaretUI/textures/slider-thumb.png',
                    '/mods/ClaretUI/textures/slider-thumb-over.png',
                    '/mods/ClaretUI/textures/slider-thumb-down.png'
                )
                L(slider):AtLeftTopIn(row, inset, 22):Width(sliderWidth):Height(28)
                slider.Depth:Set(function() return row.Depth() + 1 end)
                local background, thumb = slider._background, slider._thumb
                background.Width:Set(slider.Width)
                background.Height:Set(slider.Height)
                background.Depth:Set(function() return slider.Depth() + 1 end)
                background:SetSolidColor(C.transparent)
                L(thumb):Width(16):Height(24)
                thumb.Depth:Set(function() return background.Depth() + 3 end)
                local track = Bitmap(background)
                track:SetSolidColor(C.border)
                track:DisableHitTest()
                L(track):AtLeftTopIn(background, 8, 12):Width(sliderWidth - 16):Height(4)
                track.Depth:Set(function() return background.Depth() + 1 end)
                local fill = Bitmap(track)
                fill:SetSolidColor(C.selectedBorder)
                fill:DisableHitTest()
                L(fill):AtLeftTopIn(track, 0, 0):Height(4)
                fill.Width:Set(function() return math.max(0, thumb.Left() + thumb.Width() / 2 - track.Left()) end)
                fill.Depth:Set(function() return track.Depth() + 1 end)
                local calculate = slider.CalculateValueFromMouse
                local pressX, pressValue, canceled, cancelSize
                local thumbEvent = thumb.HandleEvent
                if thumbEvent then
                    thumb.HandleEvent = function(self, event)
                        if event.Type == 'ButtonPress' then
                            pressX, pressValue, canceled = event.MouseX, slider:GetValue(), false
                            if focus then focus() end
                            if cancelSize then cancelMarkerSize = cancelSize end
                        end
                        return thumbEvent(self, event)
                    end
                end
                local endChange = slider.OnEndChange
                slider.OnEndChange = function(self)
                    pressX, pressValue, canceled = nil, nil, nil
                    if endChange then endChange(self) end
                end
                slider.CalculateValueFromMouse = function(self, x, y)
                    if canceled then return pressValue end
                    local raw
                    if pressX then
                        local travel = self.Width() - thumb.Width()
                        if travel <= 0 then return pressValue end
                        raw = pressValue + (x - pressX) * (max - min) / travel
                    else
                        raw = calculate(self, x - thumb.Width() / 2, y)
                    end
                    return min + math.floor((raw - min) / step + 0.5) * step
                end
                local value = Text(row, nil, 0, 2, M.secondaryText, C.accentText)
                value.Left:Set(function() return slider.Right() - value.Width() end)
                local saved = option:Get()
                local initial = saved
                if type(initial) ~= 'number' or initial ~= initial or initial < min or initial > max then initial = entry.defaultValue or 100 end
                slider:SetValue(initial)
                local function PaintSize(percent)
                    value:SetText(string.format('%d%%', percent))
                    if preview then
                        value:SetColor(percent == 100 and C.muted or C.accentText)
                        preview(percent)
                    end
                end
                PaintSize(slider:GetValue())
                slider.OnValueChanged = function(control, newValue)
                    if canceled then return end
                    if focus then focus() end
                    PaintSize(newValue)
                    option:Set(newValue)
                end
                slider.OnValueSet = function(control, newValue)
                    if canceled then return end
                    if not cancelSize then
                        option:Set(newValue)
                        option:Save()
                        return
                    end
                    cancelMarkerSize = nil
                    if SaveProfileOption(option, saved, newValue, 'marker size') then
                        saved, initial = newValue, newValue
                        PaintSize(newValue)
                    else
                        canceled = true
                        slider:SetValue(initial)
                        canceled = false
                        PaintSize(initial)
                        value:SetText(T('claretui.marker_scale.failed'))
                    end
                end
                if entry.marker then
                    cancelSize = function()
                        canceled, cancelMarkerSize = true, nil
                        option:Restore()
                        slider:SetValue(pressValue)
                        PaintSize(pressValue)
                    end
                    local destroy = row.OnDestroy
                    row.OnDestroy = function(self)
                        if cancelMarkerSize == cancelSize then
                            cancelMarkerSize = nil
                            option:Restore()
                        end
                        canceled = true
                        if destroy then destroy(self) end
                    end
                else
                    option.OnChanged:Add(RefreshThumbnail)
                    local oldDestroy = row.OnDestroy
                    row.OnDestroy = function(self)
                        option.OnChanged:Remove(RefreshThumbnail)
                        if oldDestroy then oldDestroy(self) end
                    end
                end
                local labelKey = entry.labelKey
                table.insert(refreshRows, function() label:SetText(T(labelKey)) end)
            elseif entry.kind == 'keypair' or entry.kind == 'choice' then
                local isRangeKey = group.labelKey == 'claretui.tab.rings'
                if isRangeKey then
                    row:EnableHitTest()
                    row.HandleEvent = function(self, event)
                        if event.Type == 'MouseEnter' then RefreshThumbnail(option) end
                        return false
                    end
                end
                label:SetFont(Theme.Fonts.body, M.secondaryText * ratio)
                L(label):AtLeftTopIn(row, 16, math.floor((entry.height - M.secondaryText) / 2) - 4)
                local choices = entry.choices or PREVIEW_KEYS
                local x = DETAIL_WIDTH - 12
                for _, choice in ipairs(choices) do x = x - choice.width - 4 end
                x = x + 4
                local paints = {}
                for _, choice in ipairs(choices) do
                    local valueKey, labelKey = choice.value, choice.labelKey
                    local button = Group(row)
                    button:EnableHitTest()
                    button.Depth:Set(function() return row.Depth() + 2 end)
                    L(button):AtLeftTopIn(row, x, 4):Width(choice.width):Height(entry.height - 8)
                    x = x + choice.width + 4
                    local paintButton = ButtonSurface(button, choice.width, entry.height - 8)
                    local value = Text(button, labelKey, 0, 0, M.label, C.text)
                    L(value):AtCenterIn(button)
                    local mark = Bitmap(button)
                    mark:DisableHitTest()
                    mark.Depth:Set(function() return button.Depth() + 2 end)
                    L(mark):AtLeftTopIn(button, (choice.width - 12) / 2, entry.height - 12):Width(12):Height(2)
                    local hover, pressed = false, false
                    local function Paint()
                        local active = option:Get() == valueKey
                        mark:SetSolidColor(active and C.accentText or C.transparent)
                        paintButton(pressed and C.pressed or hover and C.hover or active and C.selected or C.canvas,
                            active and C.selectedBorder or C.border)
                    end
                    button.HandleEvent = function(self, event)
                        if event.Type == 'MouseEnter' then
                            hover = true
                            if isRangeKey then RefreshThumbnail(option) end
                        elseif event.Type == 'MouseExit' then hover, pressed = false, false
                        elseif event.Type == 'ButtonRelease' then pressed = false
                        elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                            pressed = true
                            if option:Get() ~= valueKey then
                                SaveOption(option, valueKey)
                            end
                        end
                        Paint()
                        return true
                    end
                    table.insert(paints, Paint)
                    table.insert(refreshRows, function() value:SetText(T(labelKey)) end)
                end
                local function Sync()
                    for _, paint in ipairs(paints) do paint() end
                    RefreshThumbnail(option)
                end
                option.OnChanged:Add(Sync)
                local oldDestroy = row.OnDestroy
                row.OnDestroy = function(self)
                    option.OnChanged:Remove(Sync)
                    if oldDestroy then oldDestroy(self) end
                end
                Sync()
                local labelKey = entry.labelKey
                table.insert(refreshRows, function() label:SetText(T(labelKey)) end)
            elseif entry.kind == 'action' then
                local paintSurface = ButtonSurface(row, DETAIL_WIDTH, entry.height)
                L(label):AtCenterIn(row)
                row:EnableHitTest()
                local action = entry.action
                local hover, pressed = false, false
                local function Paint()
                    paintSurface(pressed and C.pressed or hover and C.hover or C.surface, C.border)
                end
                row.HandleEvent = function(self, event)
                    if event.Type == 'MouseEnter' then hover = true
                    elseif event.Type == 'MouseExit' then hover, pressed = false, false
                    elseif event.Type == 'ButtonRelease' then pressed = false
                    elseif event.Type == 'ButtonPress' and (not event.Modifiers or event.Modifiers.Left) then
                        pressed = true
                        action()
                    end
                    Paint()
                    return true
                end
                table.insert(refreshRows, function() label:SetText(T(labelKey)) end)
                Paint()
            elseif entry.kind == 'hint' then
                row:DisableHitTest()
                label:SetFont(Theme.Fonts.body, (entry.warningKey and M.secondaryText or M.caption) * ratio)
                label:SetColor(entry.warningKey and C.warning or C.muted)
                L(label):AtLeftTopIn(row, 16, entry.warningKey and 9 or 6)
                local labelKey = entry.labelKey
                table.insert(refreshRows, function() label:SetText(T(labelKey)) end)
            elseif entry.kind == 'disclosure' then
                local paintDisclosure = ButtonSurface(row, DETAIL_WIDTH, entry.height)
                local top = math.floor((entry.height - M.buttonText) / 2) - 4
                local mark = Text(row, nil, 16, top, M.buttonText, C.accentText)
                mark:SetText(group.advancedOpen and '−' or '+')
                L(label):AtLeftTopIn(row, 40, top)
                local hover = false
                local function Paint()
                    paintDisclosure(hover and C.hover or C.surface, C.border)
                end
                row.HandleEvent = function(self, event)
                    if event.Type == 'MouseEnter' then hover = true
                    elseif event.Type == 'MouseExit' then hover = false
                    elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                        group.advancedOpen = not group.advancedOpen
                        ClearDetail()
                        ApplySize()
                        BuildDetail(group)
                        return true
                    end
                    Paint()
                    return true
                end
                local labelKey = entry.labelKey
                table.insert(refreshRows, function() label:SetText(T(labelKey)) end)
                Paint()
            else
                label:SetFont(Theme.Fonts.body, M.text * ratio)
                L(label):AtLeftTopIn(row, 16, math.floor((entry.height - M.text) / 2) - 4)
                local paintSurface = ButtonSurface(row, DETAIL_WIDTH, entry.height)
                local paintSwitch = Theme.SettingsSwitch(row, L, DETAIL_WIDTH, entry.height, ratio, true)
                local hover, pressed = false, false
                local function Paint()
                    paintSwitch(option:Get())
                    paintSurface(pressed and C.pressed or hover and C.hover or C.surface, C.border)
                end
                row.HandleEvent = function(self, event)
                    if event.Type == 'MouseEnter' then
                        hover = true
                        if group.labelKey == 'claretui.tab.rings' then RefreshThumbnail(option) end
                    elseif event.Type == 'MouseExit' then
                        hover, pressed = false, false
                    elseif event.Type == 'ButtonRelease' then
                        pressed = false
                    elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                        pressed = true
                        SaveOption(option, not option:Get())
                    end
                    Paint()
                    return true
                end
                local function Sync()
                    Paint()
                    PaintRows()
                    RefreshThumbnail(option)
                end
                option.OnChanged:Add(Sync)
                local oldDestroy = row.OnDestroy
                row.OnDestroy = function(self)
                    option.OnChanged:Remove(Sync)
                    if oldDestroy then oldDestroy(self) end
                end
                Paint()
                local labelKey = entry.labelKey
                table.insert(refreshRows, function()
                    label:SetText(T(labelKey))
                    Paint()
                end)
            end
            y = y + entry.height + DetailGap(group)
        end
        if not group.markers then MountThumbnail(page, group, refreshRows) end
        refreshDetail = function()
            for _, refresh in ipairs(refreshRows) do refresh() end
        end
    end

    local function Navigate(group)
        ClearDetail()
        if selected == group then selected = nil else selected = group end
        ApplySize()
        if selected then BuildDetail(selected) end
    end

    local function AddNavigationRow(group, y)
        local control = Group(list)
        control.Depth:Set(function() return list.Depth() + 1 end)
        L(control):AtLeftTopIn(list, 0, y):Width(LIST_WIDTH):Height(ROW_HEIGHT)
        local paint = ButtonSurface(control, LIST_WIDTH, ROW_HEIGHT)
        local name = Text(control, group.labelKey, 0, 0, M.launcherText, C.text)
        L(name):AtCenterIn(control)
        local mark = Bitmap(control)
        mark:DisableHitTest()
        mark.Depth:Set(function() return control.Depth() + 2 end)
        L(mark):AtLeftTopIn(control, 4, 8):Width(4):Height(ROW_HEIGHT - 16)
        local row = { group = group, name = name, paint = paint, mark = mark }
        control.HandleEvent = function(self, event)
            if event.Type == 'MouseEnter' then
                row.hover = true
            elseif event.Type == 'MouseExit' then
                row.hover, row.pressed = false, false
            elseif event.Type == 'ButtonRelease' then
                row.pressed = false
            elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                row.pressed = true
                Navigate(group)
            end
            PaintRows()
            return true
        end
        table.insert(rows, row)
    end

    local headings = {}
    local iconGap = L:ScaleNumber(ROW_GAP)
    local y = 0
    for sectionIndex, section in ipairs(sections) do
        if sectionIndex > 1 then y = y + NAV_SECTION_GAP end
        local icon = Bitmap(list)
        icon:SetTexture(NAV_ICON_PATH .. section.icon)
        icon:DisableHitTest()
        icon.Depth:Set(function() return list.Depth() + 1 end)
        L(icon):AtLeftTopIn(list, 0, y + 2):Width(NAV_ICON_SIZE):Height(NAV_ICON_SIZE)

        local heading = Text(list, section.labelKey, 0, y + 2, M.text, C.text)
        heading:SetFont(Theme.Fonts.heading, M.text * ratio)
        icon.Left:Set(function()
            local headingWidth = icon.Width() + iconGap + heading.Width()
            return list.Left() + math.floor((list.Width() - headingWidth) / 2)
        end)
        heading.Left:Set(function() return icon.Right() + iconGap end)

        local dividerY = y + 2 + NAV_ICON_SIZE / 2
        local leftDivider = Divider(list, dividerY)
        leftDivider.Width:Set(function() return math.max(0, icon.Left() - iconGap - list.Left()) end)
        local rightDivider = Divider(list, dividerY)
        rightDivider.Left:Set(function() return math.min(list.Right(), heading.Right() + iconGap) end)
        L(rightDivider):AtRightIn(list, 0)

        headings[sectionIndex] = heading
        y = y + SECTION_HEADER_HEIGHT
        for index, group in ipairs(section.pages) do
            if index > 1 then y = y + ROW_GAP end
            AddNavigationRow(group, y)
            y = y + ROW_HEIGHT
        end
    end
    listHeight = y
    L(list):Height(listHeight)

    PaintRows()

    local function HidePage()
        suspended = true
        CloseHelp()
        CancelMarkerEdits()
        if thumbnail then thumbnail(true) end
        return true
    end

    return {
        AfterParentShow = function()
            suspended = false
            ApplySize()
            if refreshDetail then refreshDetail() end
        end,
        OnLanguageChanged = function()
            ApplySize()
            for index, heading in ipairs(headings) do heading:SetText(T(sections[index].labelKey)) end
            for _, row in ipairs(rows) do row.name:SetText(T(row.group.labelKey)) end
            PaintRows()
            if refreshDetail then refreshDetail() end
        end,
        BeforeParentHide = HidePage,
        CanLeave = HidePage,
    }
end
