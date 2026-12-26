local Lifecycle = import('/mods/ClaretCore/modules/Lifecycle.lua')
local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local Game = import('/lua/ui/game/gamemain.lua')
local GetEnhancements = import('/lua/enhancementcommon.lua').GetEnhancements
local GetPixelScaleFactor = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local Dragger = import('/lua/maui/dragger.lua').Dragger
local CreateText = import('/lua/ui/uiutil.lua').CreateText
local fields = import('/mods/ClaretUI/modules/SelectionHudFields.lua').Fields

local C, M, F = Theme.Colors, Theme.Metrics, Theme.Fonts
local TOP, PAD, ROW, SUMMARY = 76, 12, 22, M.buttonHeight
local COLUMN_GAP, VALUE_GAP = 22, 10
local PREFIX = 'claretui.selection.'

local function FormatValue(value, rate)
    local text = string.format(rate and '%+.1f' or '%.0f', value)
    while string.len(text) > 3 do
        local grouped = string.gsub(text, '^([+-]?%d+)(%d%d%d)', '%1 %2')
        if grouped == text then break end
        text = grouped
    end
    return text
end

local function Stat(unit, key)
    local stat = unit:GetStat(key, 0)
    return stat and stat.Value or 0
end

-- FAF Unit.GetTotalResourceCosts includes the prerequisite chain. The
-- blueprint generator has already priced explicit preset enhancements into
-- SACU hull costs (including override cases where category hashes are absent).
local function EnhancementCosts(bp, installed, categories)
    local counted, builtIn = {}, {}
    local preset = bp.EnhancementPresetAssigned
    local assigned = type(preset) == 'table' and preset.Enhancements
    if type(assigned) == 'table' then
        for _, name in pairs(assigned) do
            if type(name) == 'string' then builtIn[name] = true end
        end
    end
    local mass, energy = 0, 0
    for _, name in pairs(installed) do
        while type(name) == 'string' and not counted[name] do
            counted[name] = true
            local enhancement = bp.Enhancements[name]
            if type(enhancement) ~= 'table' then break end
            if not categories[name] and not builtIn[name] then
                local m, e = enhancement.BuildCostMass, enhancement.BuildCostEnergy
                mass = mass + (type(m) == 'number' and m or 0)
                energy = energy + (type(e) == 'number' and e or 0)
            end
            name = enhancement.Prerequisite
        end
    end
    return mass, energy
end

local function ReadSelection(units)
    local available = {}
    local totals = { count = 0, massRate = 0, energyRate = 0, buildPower = 0,
        massCost = 0, energyCost = 0, massKilled = 0, massReclaimed = 0, health = 0, shield = 0,
        available = available }
    for _, unit in ipairs(units) do
        if not unit:IsDead() then
            totals.count = totals.count + 1
            local health = unit:GetHealth()
            if type(health) == 'number' then
                available.health = true
                totals.health = totals.health + health
            end
            totals.massKilled = totals.massKilled + Stat(unit, 'VetMassKillCredit')
            totals.massReclaimed = totals.massReclaimed + Stat(unit, 'ReclaimedMass')
            local rates = unit:GetEconData() or {}
            totals.massRate = totals.massRate + (rates.massProduced or 0) - (rates.massRequested or 0)
            totals.energyRate = totals.energyRate + (rates.energyProduced or 0) - (rates.energyRequested or 0)
            available.massRate = available.massRate or (rates.massProduced or 0) ~= 0 or (rates.massRequested or 0) ~= 0
            available.energyRate = available.energyRate or (rates.energyProduced or 0) ~= 0 or (rates.energyRequested or 0) ~= 0

            local bp = unit:GetBlueprint()
            if bp then
                local economy = bp.Economy or {}
                local categories = bp.CategoriesHash or {}
                available.massRate = available.massRate or (economy.ProductionPerSecondMass or 0) ~= 0
                    or (economy.MaintenanceConsumptionPerSecondMass or 0) ~= 0
                available.energyRate = available.energyRate or (economy.ProductionPerSecondEnergy or 0) ~= 0
                    or (economy.MaintenanceConsumptionPerSecondEnergy or 0) ~= 0
                if not categories.COMMAND then
                    totals.massCost = totals.massCost + (economy.BuildCostMass or 0)
                    totals.energyCost = totals.energyCost + (economy.BuildCostEnergy or 0)
                end
                if categories.COMMAND or categories.SUBCOMMANDER then
                    available.buildPower = available.buildPower or (economy.BuildRate or 0) > 0
                    totals.buildPower = totals.buildPower + (unit:GetBuildRate() or 0)
                elseif categories.ENGINEER or categories.FACTORY or categories.SILO then
                    totals.buildPower = totals.buildPower + (economy.BuildRate or 0)
                end

                local shield = bp.Defense and bp.Defense.Shield
                local capacity = shield and shield.ShieldMaxHealth or 0
                if type(bp.Enhancements) == 'table' then
                    local installed = GetEnhancements(unit:GetEntityId())
                    if type(installed) == 'table' then
                        for _, name in pairs(installed) do
                            local enhancement = type(name) == 'string' and bp.Enhancements[name]
                            if type(enhancement) == 'table' then
                                capacity = math.max(capacity, enhancement.ShieldMaxHealth or 0)
                            end
                        end
                        if categories.COMMAND or categories.SUBCOMMANDER then
                            local mass, energy = EnhancementCosts(bp, installed, categories)
                            totals.massCost = totals.massCost + mass
                            totals.energyCost = totals.energyCost + energy
                        end
                    end
                end
                if capacity > 0 then
                    available.shield = true
                    local charge = unit:GetShieldRatio() or 0
                    totals.shield = totals.shield + math.max(0, math.min(1, charge)) * capacity
                end
            end
        end
    end
    return totals
end

local function BindPlacement(scope, panel, frame, layout, positionScale, options)
    local position, locked = options.selectionPosition, options.selectionLocked
    local pendingDrag

    local function Place(left, top)
        local minX, minY = frame.Left(), frame.Top()
        panel.Left:Set(math.max(minX, math.min(left, frame.Right() - panel.Width())))
        panel.Top:Set(math.max(minY, math.min(top, frame.Bottom() - panel.Height())))
    end

    local function Restore()
        if pendingDrag then return end
        local saved = position:Get()
        if type(saved) == 'table' and type(saved.x) == 'number' and type(saved.y) == 'number'
            and saved.x - saved.x == 0 and saved.y - saved.y == 0 then
            Place(frame.Left() + saved.x * positionScale, frame.Top() + saved.y * positionScale)
        else
            layout(panel):AtHorizontalCenterIn(frame)
            panel.Top:Set(function() return frame.Top() + math.floor(TOP * positionScale) end)
        end
    end

    local function CancelDrag()
        if pendingDrag then
            local drag = pendingDrag
            pendingDrag = nil
            drag:Destroy()
            Restore()
        end
    end

    local previous = panel.HandleEvent
    panel.HandleEvent = function(self, event)
        if event.Type ~= 'ButtonPress' or not (event.Modifiers and event.Modifiers.Left)
            or locked:Get() or pendingDrag then
            return previous and previous(self, event) or false
        end
        local x, y = event.MouseX, event.MouseY
        if type(x) ~= 'number' or type(y) ~= 'number' then return false end
        local left, top = panel.Left(), panel.Top()
        local drag = Dragger()
        pendingDrag = drag
        function drag:OnMove(newX, newY)
            if pendingDrag == self then Place(left + newX - x, top + newY - y) end
        end
        function drag:OnRelease(newX, newY)
            if pendingDrag ~= self then return end
            if type(newX) == 'number' and type(newY) == 'number' then self:OnMove(newX, newY) end
            local newLeft, newTop = panel.Left(), panel.Top()
            pendingDrag = nil
            self:Destroy()
            if newLeft ~= left or newTop ~= top then
                position:Set({ x = (newLeft - frame.Left()) / positionScale,
                    y = (newTop - frame.Top()) / positionScale })
                position:Save()
                SavePreferences()
            end
        end
        drag.OnCancel = CancelDrag
        PostDragger(frame, event.KeyCode, drag)
        return true
    end

    local function ApplyLock()
        if locked:Get() then
            CancelDrag()
            panel:DisableHitTest()
        else
            panel:EnableHitTest()
        end
    end
    scope:Defer(CancelDrag)
    scope:Bind(locked.OnChanged, ApplyLock)
    ApplyLock()
    return Restore, CancelDrag
end

local function CreateHud(scope, options)
    local parent = Game.GetStatusCluster()
    local frame = GetFrame(0)
    local pixel = GetPixelScaleFactor()
    local maxHeight = SUMMARY + 2 * ROW + 8
    local maxScale = math.min(frame.Width() / 480, frame.Height() / (TOP + maxHeight + PAD))
    local positionScale = math.min(pixel, maxScale)
    local function ReadScale()
        local value = options.selectionScale:Get()
        if type(value) ~= 'number' or value ~= value or value < 50 or value > 200 then value = 100 end
        return math.min(pixel * value / 100, maxScale)
    end
    local scale = ReadScale()
    local layout = ReUI.UI.FloorLayouter(scale)
    local localization = ReUI.ClaretCore.Localization
    local panel = scope:Own(Bitmap(parent))
    panel:SetSolidColor(C.transparent)
    panel.Depth:Set(function() return parent.Depth() + 80 end)
    layout(panel):AtTopCenterIn(frame, TOP):Width(PAD * 2):Height(ROW)
    local backdrop = Bitmap(panel)
    backdrop:SetSolidColor(C.surface)
    backdrop.Depth:Set(function() return panel.Depth() + 1 end)
    backdrop:DisableHitTest()
    layout(backdrop):Fill(panel)
    local divider = Bitmap(panel)
    divider:SetSolidColor(C.border)
    divider.Depth:Set(function() return panel.Depth() + 2 end)
    divider:DisableHitTest()
    layout(divider):AtLeftTopIn(panel, PAD, SUMMARY - 1):Width(0)
    divider.Height:Set(1)
    divider:Hide()
    local RestorePosition, CancelDrag = BindPlacement(scope, panel, frame, layout, positionScale, options)
    panel:Hide()

    local fonts = {}
    local function Text(size, font, color)
        local text = CreateText(panel, '', size * scale / pixel, font)
        -- MAUI can evaluate hidden children before the first selection.
        layout(text):AtLeftTopIn(panel, PAD, 0)
        text:Hide()
        table.insert(fonts, { control = text, size = size, font = font })
        text:SetColor(color)
        text:DisableHitTest()
        text.Depth:Set(function() return panel.Depth() + 2 end)
        return text
    end

    local rows = {}
    for _, field in ipairs(fields) do
        local size = field.group == 'summary' and M.heading or M.text
        local row = { field = field, option = options['selection_' .. field.key],
            label = Text(M.secondaryText, F.body, C.muted), value = Text(size, F.heading, C[field.color]) }
        table.insert(rows, row)
    end

    local function ApplyTransparency()
        local value = options.selectionTransparency:Get()
        if type(value) ~= 'number' or value ~= value then value = 0 end
        local alpha = 1 - math.max(0, math.min(100, value)) / 100
        backdrop:SetAlpha(alpha)
        divider:SetAlpha(alpha)
        for _, row in ipairs(rows) do
            row.label:SetColor(value >= 35 and C.text or C.muted)
            row.label:SetDropShadow(value >= 35)
            row.value:SetDropShadow(value >= 35)
        end
    end
    scope:Bind(options.selectionTransparency.OnChanged, ApplyTransparency)
    ApplyTransparency()

    local function Measure(columns)
        local width, depth = 0, 0
        for index, column in ipairs(columns) do
            column.width = 0
            for _, row in ipairs(column) do
                column.width = math.max(column.width, row.width)
            end
            width = width + column.width + (index > 1 and COLUMN_GAP or 0)
            depth = math.max(depth, table.getn(column))
        end
        return width, depth
    end

    local function PlaceColumns(columns, width, used, y, height, labels)
        local count = table.getn(columns)
        local gap = count > 1 and COLUMN_GAP + (width - used) / (count - 1) or 0
        local x = PAD + (count == 1 and (width - used) / 2 or 0)
        for _, column in ipairs(columns) do
            for index, row in ipairs(column) do
                local center = y + (index - 0.5) * height
                if labels then
                    layout(row.label):AtLeftTopIn(panel, x, center - row.label.Height() / (2 * scale))
                    row.label:Show()
                end
                layout(row.value):AtLeftTopIn(panel, x + column.width - row.valueWidth,
                    center - row.value.Height() / (2 * scale))
                row.value:Show()
            end
            x = x + column.width + gap
        end
    end

    local function ClearText(text)
        text:SetText('')
        text:Hide()
    end

    local totals
    local function Paint()
        if not totals or totals.count == 0 then
            CancelDrag()
            panel:Hide()
            return
        end
        -- Apply per-field visibility after showing the parent. A previous
        -- selection may have used the same coordinates for a different stat.
        panel:Show()
        local labels = options.selectionLabels:Get()
        local dynamic = options.selectionDynamic:Get()
        local summary, details, groups = {}, {}, {}
        for _, row in ipairs(rows) do
            local field = row.field
            local value = totals[field.key]
            if row.option:Get() and (not dynamic or totals.available[field.key] or value ~= 0) then
                local text = FormatValue(value, field.rate)
                row.value:SetText(text)
                row.valueWidth = math.ceil(row.value:GetStringAdvance(text) / scale)
                row.width = row.valueWidth
                if labels then
                    local label = localization.Text(PREFIX .. (field.caption or field.key))
                    row.label:SetText(label)
                    row.width = row.width + VALUE_GAP + math.ceil(row.label:GetStringAdvance(label) / scale)
                else
                    ClearText(row.label)
                end
                if field.group == 'summary' then
                    table.insert(summary, { row })
                else
                    if not groups[field.group] then
                        groups[field.group] = {}
                        table.insert(details, groups[field.group])
                    end
                    table.insert(groups[field.group], row)
                end
            else
                ClearText(row.label)
                ClearText(row.value)
            end
        end
        -- A single pair of costs or rates fits on one line.
        if table.getn(details) == 1 and details[1][2] then
            details = { { details[1][1] }, { details[1][2] } }
        end
        local topWidth = Measure(summary)
        local bottomWidth, lines = Measure(details)
        local width = math.max(topWidth, bottomWidth)
        if width == 0 then
            CancelDrag()
            panel:Hide()
            return
        end
        local y = topWidth > 0 and SUMMARY + 2 or 6
        local height = lines > 0 and y + lines * ROW + 6 or SUMMARY
        layout(panel):Width(width + PAD * 2):Height(height)
        if topWidth > 0 and lines > 0 then
            layout(divider):Width(width)
            divider.Height:Set(math.max(1, math.floor(scale)))
            divider:Show()
        else
            layout(divider):Width(0)
            divider:Hide()
        end
        PlaceColumns(summary, width, topWidth, 0, SUMMARY, labels)
        PlaceColumns(details, width, bottomWidth, y, ROW, labels)
        RestorePosition()
    end

    localization.Subscribe(panel, Paint)
    scope:Defer(function() localization.Unsubscribe(panel) end)
    scope:Bind(options.selectionLabels.OnChanged, Paint)
    scope:Bind(options.selectionDynamic.OnChanged, Paint)
    scope:Bind(options.selectionScale.OnChanged, function()
        local nextScale = ReadScale()
        if nextScale == scale then return end
        CancelDrag()
        scale = nextScale
        layout.Scale = scale
        for _, text in ipairs(fonts) do
            text.control:SetFont(text.font, text.size * scale / pixel)
        end
        Paint()
    end)
    for _, row in ipairs(rows) do scope:Bind(row.option.OnChanged, Paint) end
    ReUI.ClaretCore.UseSelectionHud(scope, function(units)
        totals = ReadSelection(units)
        Paint()
    end)
end

function Start(_, scope, _isReplay, options)
    local hud = Lifecycle.Create(function(hudScope) CreateHud(hudScope, options) end, function(message)
        WARN('[ClaretUI] selection HUD: ' .. tostring(message))
    end)
    local option = options.selectionHud
    scope:Defer(function() hud:Destroy() end)
    scope:Bind(option.OnChanged, function(_, value) hud:SetEnabled(value) end)
    hud:SetEnabled(option:Get())
end
