local Group = import('/lua/maui/group.lua').Group
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local Dragger = import('/lua/maui/dragger.lua').Dragger
local UI = import('/lua/ui/uiutil.lua')
local Helpers = import('/lua/maui/layouthelpers.lua')
local Borders = import('/lua/ui/game/borders.lua')
local World = import('/lua/ui/game/worldview.lua')
local Construction = import('/lua/ui/game/construction.lua')
local Theme = import('/mods/ClaretCore/modules/Theme.lua')

local C, M = Theme.Colors, Theme.Metrics
local Style = import('/mods/ClaretUI/modules/InfoShareStyle.lua')
local VISIBLE = 5
local outlineOffsets = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }

local function Fade(opacity, visible, delta)
    if visible then return math.min(1, opacity + delta / 0.18) end
    return math.max(0, opacity - delta / 0.22)
end

local function Setting(option, default, minimum, maximum)
    local value = option:Get()
    if type(value) ~= 'number' or value ~= value then return default end
    return math.max(minimum, math.min(maximum, value))
end

local function PhaseColor(phase, classic)
    if phase == 'done' then return C.success end
    if phase == 'cancelled' or phase == 'interrupted' then return C.warning end
    return classic and C.accentText or C.hudValue
end

-- Keep room for both the player and the project, even in a result row
-- whose localized status is much wider than a percentage.
local function Shorten(text, value, limit)
    if text:GetStringAdvance(value) <= limit then return value end
    local low, high, best = 1, string.len(value), '…'
    while low <= high do
        local mid = math.floor((low + high) / 2)
        local pos = mid
        while pos > 1 and string.byte(value, pos) >= 128 and string.byte(value, pos) < 192 do
            pos = pos - 1
        end
        local candidate = string.sub(value, 1, pos - 1) .. '…'
        if text:GetStringAdvance(candidate) <= limit then
            best, low = candidate, mid + 1
        else
            high = pos - 1
        end
    end
    return best
end

local function FitCaption(text, row, names, title, available)
    if text:GetStringAdvance(title) <= available then return title end
    if not names or not row.name or not row.player then return Shorten(text, title, available) end
    local space = available - text:GetStringAdvance(' · ')
    local work = math.min(space * 0.6, text:GetStringAdvance(row.name))
    local player = Shorten(text, row.player, space - work)
    return player .. ' · ' .. Shorten(text, row.name, space - text:GetStringAdvance(player))
end

local function PositionValues(position)
    if type(position) ~= 'table' then return nil end
    local x, y, z = position[1], position[2], position[3]
    if type(x) ~= 'number' or type(y) ~= 'number' or type(z) ~= 'number' then return nil end
    return x, y, z
end

function Create(scope, options, validate)
    local parent = Borders.GetMapGroup()
    local frame = GetFrame(0)
    local pixel = Helpers.GetPixelScaleFactor()
    local scale = pixel
    local labelScale = pixel
    local layout = ReUI.UI.FloorLayouter(scale)
    local root = scope:Own(Group(parent))
    layout(root):Fill(parent)
    root:DisableHitTest()
    root.Depth:Set(function() return parent.Depth() + 80 end)

    local style = Style.Layout(options)
    local panel = Group(root)
    panel.Left:Set(frame.Left)
    panel.Top:Set(frame.Top)
    layout(panel):Width(style.width):Height(style.header + VISIBLE * style.row)
    panel:DisableHitTest()
    panel:Hide()
    panel.Depth:Set(function() return root.Depth() + 1 end)
    local function PanelScale() return panel.Width() / style.width end
    local background = Bitmap(panel)
    background:SetSolidColor(C.canvas)
    background:DisableHitTest()
    background.Depth:Set(function() return panel.Depth() + 1 end)
    layout(background):Fill(panel)
    local localization = ReUI.ClaretCore.Localization
    local title = UI.CreateText(panel, localization.Text('claretui.infoshare.title'), M.heading, Theme.Fonts.heading)
    title:SetColor(C.text)
    title:DisableHitTest()
    title.Depth:Set(function() return panel.Depth() + 3 end)
    title.Left:Set(function() return panel.Left() + math.floor(10 * PanelScale()) end)
    title.Top:Set(function() return panel.Top() + math.floor(7 * PanelScale()) end)
    localization.Subscribe(title, function()
        title:SetText(localization.Text('claretui.infoshare.title'))
    end)
    scope:Defer(function() localization.Unsubscribe(title) end)

    -- The classic top rule becomes the drag handle in compact mode.
    local rule = Bitmap(panel)
    rule:DisableHitTest()
    rule.Depth:Set(function() return panel.Depth() + 2 end)
    rule.Left:Set(function() return panel.Left() + math.floor((panel.Width() - rule.Width()) / 2) end)
    rule.Height:Set(function() return math.max(1, math.floor(2 * PanelScale())) end)
    local function LayoutHeader()
        if style == Style.Classic then
            title:SetFont(Theme.Fonts.heading, M.heading * scale / pixel)
            title:Show()
            rule:SetSolidColor(C.accent)
            rule.Width:Set(panel.Width)
            rule.Top:Set(panel.Top)
        else
            title:Hide()
            rule:SetSolidColor(C.muted)
            rule.Width:Set(math.floor(36 * scale))
            rule.Top:Set(function() return panel.Top() + math.floor(6 * PanelScale()) end)
        end
    end
    LayoutHeader()

    local rowControls = {}
    local function TrimRows(count)
        for i = table.getn(rowControls), count + 1, -1 do
            rowControls[i].group:Destroy()
            rowControls[i] = nil
        end
    end
    local function CreateRow(index)
        local group = Group(panel)
        layout(group):Fill(panel)
        group:DisableHitTest()
        local classic = style == Style.Classic
        local y = style.header + (index - 1) * style.row
        local function Layer(item, depth)
            item:DisableHitTest()
            item.Depth:Set(function() return panel.Depth() + depth end)
            return item
        end
        local function Caption(color, offset)
            local font = classic and Theme.Fonts.body or Theme.Fonts.heading
            local text = Layer(UI.CreateText(group, '', M.secondaryText * scale / pixel, font), 5)
            text:SetColor(color)
            if classic then
                text.Top:Set(function() return panel.Top() + math.floor((y + offset) * PanelScale()) end)
            else
                text:SetDropShadow(true)
                text.Top:Set(function()
                    return panel.Top() + math.floor((y + (style.row - style.line) / 2) * PanelScale() - text.Height() / 2)
                end)
            end
            return text
        end

        local track = Layer(Bitmap(group), 2)
        track:SetSolidColor(classic and C.surface or C.raised)
        track.Left:Set(function() return panel.Left() + math.floor(style.inset * PanelScale()) end)
        track.Width:Set(function() return panel.Width() - 2 * math.floor(style.inset * PanelScale()) end)
        local top = classic and y or y + style.row - style.line
        local height = classic and style.row - 2 or style.line
        track.Top:Set(function() return panel.Top() + math.floor(top * PanelScale()) end)
        track.Height:Set(function() return math.max(1, math.floor(height * PanelScale())) end)
        local fill = Layer(Bitmap(group), 3)
        fill.Left:Set(track.Left)
        fill.Top:Set(track.Top)
        fill.Height:Set(track.Height)
        fill.Width:Set(0)

        local icon = Layer(Bitmap(group), 5)
        local ix = classic and 8 or style.inset
        local iy = classic and 4 or (style.row - style.icon - style.line) / 2
        icon.Left:Set(function() return panel.Left() + math.floor(ix * PanelScale()) end)
        icon.Top:Set(function() return panel.Top() + math.floor((y + iy) * PanelScale()) end)
        icon.Width:Set(function() return math.floor(style.icon * PanelScale()) end)
        icon.Height:Set(icon.Width)

        local caption = Caption(classic and C.muted or C.hudValue, 3)
        local status = Caption(C.hudValue, 12)
        caption:SetClipToWidth(true)
        caption.Left:Set(track.Left)
        local right = classic and 10 or style.inset
        status.Left:Set(function() return panel.Right() - math.floor(right * PanelScale()) - status.Width() end)
        local row = { group = group, track = track, fill = fill, icon = icon, caption = caption, status = status }
        if classic then
            row.iconBack = Layer(Bitmap(group), 4)
            row.iconBack:SetSolidColor(C.raised)
            layout(row.iconBack):Fill(icon)
            row.work = Caption(C.text, 19)
            row.work:SetClipToWidth(true)
            row.work.Left:Set(caption.Left)
            row.playerTop = function() return panel.Top() + math.floor((y + 3) * PanelScale()) end
        end
        return row
    end

    local positionOption = options.infoSharePosition
    local function Place(left, top)
        local maxLeft = math.max(frame.Left(), frame.Right() - panel.Width())
        local maxTop = math.max(frame.Top(), frame.Bottom() - panel.Height())
        panel.Left:Set(math.max(frame.Left(), math.min(maxLeft, left)))
        panel.Top:Set(math.max(frame.Top(), math.min(maxTop, top)))
    end
    local function Restore()
        local saved = positionOption and positionOption:Get()
        if type(saved) == 'table' and type(saved.x) == 'number' and type(saved.y) == 'number' then
            Place(frame.Left() + saved.x * pixel, frame.Top() + saved.y * pixel)
        else
            layout(panel):AtLeftTopIn(frame, 18, 190)
        end
    end
    Restore()

    local locked = options.infoShareLocked
    local active, drag = true, nil
    local function CanInteract(row)
        if not active or IsDestroyed(panel) or locked:Get() or not root.rows or type(validate) ~= 'function' then return false end
        if row then
            local present = false
            for _, current in ipairs(root.rows) do if current == row then present = true; break end end
            if not present then return false end
        end
        local ok, allowed = pcall(validate, row, root.rows)
        return ok and allowed == true
    end
    local function RestorePosition()
        if active and not drag and not IsDestroyed(panel) then
            local ok, err = pcall(Restore)
            if not ok then WARN('[ClaretUI] InfoShare position restore: ' .. tostring(err)) end
        end
    end
    local function StopDrag(current, restore)
        if not current or drag ~= current then return false end
        drag = nil -- retire before native cleanup or any late callbacks
        local ok, err = pcall(current.Destroy, current)
        if not ok then WARN('[ClaretUI] InfoShare drag cleanup: ' .. tostring(err)) end
        if restore or not ok then RestorePosition() end
        return ok
    end
    local function Coordinate(value)
        return type(value) == 'number' and value - value == 0
    end
    local prior = panel.HandleEvent
    panel.HandleEvent = function(control, event)
        if not CanInteract() then return false end
        if event.Type == 'ButtonPress' and event.Modifiers and event.Modifiers.Left
            and Coordinate(event.MouseY) and not drag then
            local rowY = event.MouseY - panel.Top()
            if rowY >= math.floor(style.header * PanelScale()) and event.MouseY < panel.Bottom() then
                local slot = 1
                while slot < VISIBLE and rowY >= math.floor((style.header + slot * style.row) * PanelScale()) do
                    slot = slot + 1
                end
                local index = (root.rowOffset or 0) + slot
                local row = root.rows and root.rows[index]
                local x, y, z = PositionValues(row and row.position)
                if x and CanInteract(row) then
                    local camera = GetCamera('WorldCamera')
                    if camera then
                        local settings = camera:SaveSettings()
                        if not CanInteract(row) then return false end
                        settings.Focus = Vector(x, y, z)
                        camera:RestoreSettings(settings)
                        return true
                    end
                end
                return false
            end
        end
        if event.Type == 'WheelRotation' and type(event.WheelRotation) == 'number' then
            local delta = event.WheelRotation > 0 and -1 or 1
            local count = table.getn(root.rows or {})
            root.rowOffset = math.max(0, math.min(math.max(0, count - VISIBLE), (root.rowOffset or 0) + delta))
            root:RenderRows()
            return true
        end
        if event.Type == 'ButtonPress' and event.Modifiers and event.Modifiers.Left
            and Coordinate(event.MouseY) and event.MouseY < panel.Top() + math.floor(style.header * PanelScale()) and not drag then
            local startX, startY = event.MouseX, event.MouseY
            local left, top = panel.Left(), panel.Top()
            if not Coordinate(startX) or not Coordinate(startY) then return false end
            drag = Dragger()
            drag.OnMove = function(self, x, y)
                if drag ~= self then return end
                if not CanInteract() then StopDrag(self, true); return end
                if Coordinate(x) and Coordinate(y) then Place(left + x - startX, top + y - startY) end
            end
            drag.OnRelease = function(self, x, y)
                if drag ~= self then return end
                if not CanInteract() then StopDrag(self, true); return end
                if Coordinate(x) and Coordinate(y) then Place(left + x - startX, top + y - startY) end
                if drag ~= self then return end
                if not CanInteract() then StopDrag(self, true); return end
                if not StopDrag(self, false) or drag then return end
                if not CanInteract() then RestorePosition(); return end
                if positionOption and (panel.Left() ~= left or panel.Top() ~= top) then
                    positionOption:Set({ x = (panel.Left() - frame.Left()) / pixel,
                        y = (panel.Top() - frame.Top()) / pixel })
                    positionOption:Save()
                    SavePreferences()
                end
            end
            drag.OnCancel = function(self) StopDrag(self, true) end
            local current = drag
            local ok, err = pcall(PostDragger, frame, event.KeyCode, current)
            if not ok then
                StopDrag(current, true)
                WARN('[ClaretUI] InfoShare drag capture: ' .. tostring(err))
                return false
            end
            return true
        end
        return prior and prior(control, event) or false
    end

    local iconSize = math.floor(M.fieldHeight * 0.65 * labelScale)
    local iconGap = math.floor(5 * labelScale)
    local outlineWidth = math.max(1, math.floor(labelScale + 0.5))
    local iconPaths = {}

    local function IconPath(row)
        local blueprint = row.blueprint
        local key = blueprint and (row.enhancement and blueprint .. ':' .. row.enhancement or blueprint)
            or row.kind == 'experimental' and 'experimental'
        if not key then return nil end
        if iconPaths[key] == nil then
            local path
            if row.kind == 'acu' then
                local bp = __blueprints[blueprint]
                local upgrade = bp and bp.Enhancements and bp.Enhancements[row.enhancement]
                if upgrade and upgrade.Icon then path = Construction.GetEnhancementTextures(blueprint, upgrade.Icon) end
            elseif blueprint then
                path = UI.UIFile('/icons/units/' .. blueprint .. '_icon.dds', true)
            end
            if row.kind == 'experimental' and (not path or not DiskGetFileInfo(path)) then
                path = UI.UIFile('/game/strategicicons/icon_experimental_generic_rest.dds', true)
            end
            iconPaths[key] = path and DiskGetFileInfo(path) and path or false
        end
        return iconPaths[key]
    end

    local function NewWorldLabel(view, compact)
        local group = Group(view)
        group.Left:Set(view.Left)
        group.Top:Set(view.Top)
        group.Width:Set(1)
        group.Height:Set(1)
        group:DisableHitTest()
        group.Depth:Set(function() return view.Depth() + 80 end)
        group:Hide()

        local textSize = compact and M.caption or M.secondaryText
        local size = textSize * labelScale / pixel
        local text = UI.CreateText(group, '', size, Theme.Fonts.body)
        text:SetColor(C.hudValue)
        text:DisableHitTest()
        text.Depth:Set(function() return group.Depth() + 2 end)
        text.Top:Set(function() return group.Top() + math.floor((group.Height() - text.Height()) / 2) end)

        local outline = {}
        for _, offset in ipairs(outlineOffsets) do
            local dx, dy = offset[1] * outlineWidth, offset[2] * outlineWidth
            local edge = UI.CreateText(group, '', size, Theme.Fonts.body)
            edge:SetColor(C.canvas)
            edge:DisableHitTest()
            edge.Depth:Set(function() return group.Depth() + 1 end)
            edge.Left:Set(function() return text.Left() + dx end)
            edge.Top:Set(function() return text.Top() + dy end)
            table.insert(outline, edge)
        end
        return { group = group, text = text, outline = outline, opacity = 0, textSize = textSize }
    end

    local function SetWorldIcon(item, path, kind)
        if path == item.iconPath and labelScale == item.iconScale then return end
        local pathChanged = item.iconPath ~= path
        item.iconPath, item.iconScale = path, labelScale
        if path then
            local size = kind == 'experimental' and iconSize or math.floor(M.fieldHeight * labelScale / 2)
            item.iconSize = size
            if not item.icon then
                local icon = Bitmap(item.group)
                icon:DisableHitTest()
                icon.Depth:Set(function() return item.group.Depth() + 2 end)
                icon.Left:Set(item.group.Left)
                icon.Top:Set(function() return item.group.Top() + math.floor((item.group.Height() - icon.Height()) / 2) end)
                item.icon = icon
            end
            item.icon.Width:Set(size)
            item.icon.Height:Set(size)
            if pathChanged then item.icon:SetTexture(path) end
            item.icon:Show()
        elseif item.icon then
            item.icon:Hide()
        end
        local inset = path and item.iconSize + iconGap or 0
        item.text.Left:Set(function() return item.group.Left() + inset end)
        item.group.Width:Set(function() return item.text.Width() + inset end)
        item.group.Height:Set(function() return math.max(item.text.Height(), path and item.iconSize or 0) end)
    end

    local worldLabels = {}
    local worldView
    local function ClearWorld()
        if worldView and not IsDestroyed(worldView) then
            for _, item in pairs(worldLabels) do item.group:Destroy() end
        end
        worldLabels = {}
    end

    local function RenderWorld(rows, silos)
        local view = World.viewLeft
        if view ~= worldView then
            ClearWorld()
            worldView = view
        end
        if not view or IsDestroyed(view) then
            return
        end
        local active = {}
        local experimentalIcon = options.infoShareExperimentalIcon:Get()
        local smdIcon = options.infoShareSmdIcon:Get()
        local function Add(row)
            local x, y, z = PositionValues(row.position)
            if x or row.preview then
                local item = worldLabels[row.key]
                local compact = row.kind == 'experimental' or row.kind == 'smd' or row.kind == 'silo'
                if not item then
                    item = NewWorldLabel(view, compact)
                    worldLabels[row.key] = item
                end
                local useIcon = row.kind == 'acu' or row.kind == 'hq'
                    or row.kind == 'experimental' and experimentalIcon or row.kind == 'smd' and smdIcon
                SetWorldIcon(item, useIcon and IconPath(row) or false, row.kind)
                active[row.key] = true
                item.preview = row.preview
                item.position = x and Vector(x, y, z)
                local caption = Style.MapCaption(row)
                if caption ~= item.caption then
                    item.text:SetText(caption)
                    for _, edge in ipairs(item.outline) do edge:SetText(caption) end
                    item.caption = caption
                end
            end
        end
        for _, row in ipairs(rows) do Add(row) end
        for _, row in ipairs(silos) do Add(row) end
        for key, item in pairs(worldLabels) do item.visible = active[key] == true end
    end

    local panelAlpha = 1
    local panelOpacity, panelWanted = 0, false
    local function PaintPanel()
        local opacity = panelAlpha * panelOpacity
        background:SetAlpha(opacity)
        if style == Style.Classic then
            title:SetAlpha(panelOpacity)
            rule:SetAlpha(opacity)
        else
            rule:SetAlpha(locked:Get() and 0 or panelOpacity * 0.8)
        end
        for _, row in ipairs(rowControls) do
            row.track:SetAlpha(row.work and opacity or panelOpacity)
            if row.work then
                row.work:SetAlpha(panelOpacity)
                row.iconBack:SetAlpha(panelOpacity)
            end
            row.fill:SetAlpha(panelOpacity)
            row.caption:SetAlpha(panelOpacity)
            row.status:SetAlpha(panelOpacity)
            row.icon:SetAlpha(panelOpacity)
        end
    end

    local function ClassicCaptions(controls, row, names, path)
        local caption, work, status = controls.caption, controls.work, controls.status
        if path then controls.iconBack:Show() else controls.iconBack:Hide() end
        local inset = path and 46 or 10
        local width = math.floor((style.width - inset - 112) * scale)
        local size = M.secondaryText * scale / pixel
        if controls.scale ~= scale then
            caption:SetFont(Theme.Fonts.body, size)
            work:SetFont(Theme.Fonts.body, size)
            status:SetFont(Theme.Fonts.body, size)
        end
        caption.Left:Set(function() return panel.Left() + math.floor(inset * PanelScale()) end)
        caption.Top:Set(names and controls.playerTop or status.Top)
        caption:SetText(row.player or '')
        caption.Width:Set(width)
        if names then
            work:SetText(row.name or '')
            work.Width:Set(width)
            work:Show()
        else
            work:Hide()
        end
        status:SetText(row.status or '')
    end

    local function CompactCaptions(controls, row, names, path)
        local status, caption = controls.status, controls.caption
        local value, title = row.status or '', Style.ListCaption(row, names)
        if controls.value ~= value or controls.title ~= title or controls.scale ~= scale or controls.iconPath ~= path then
            controls.value, controls.title = value, title
            local size = M.secondaryText * scale / pixel
            status:SetFont(Theme.Fonts.heading, size)
            status:SetText(value)
            local gap = math.floor(style.inset * scale)
            local inset = path and (controls.icon.Width() + gap) or 0
            local available = math.max(1, controls.track.Width() - inset - gap - status.Width())
            caption:SetFont(Theme.Fonts.heading, size)
            local advance = caption:GetStringAdvance(title)
            if advance > available then
                caption:SetFont(Theme.Fonts.heading, math.max(M.caption * scale / pixel, size * available / advance))
                title = FitCaption(caption, row, names, title, available)
                advance = caption:GetStringAdvance(title)
            end
            caption:SetText(title)
            local width = math.min(available, math.ceil(advance) + 1)
            local left = inset + math.floor((available - width) / 2)
            caption.Width:Set(width)
            caption.Left:Set(function() return controls.track.Left() + left end)
        end
    end

    local function RenderRow(controls, row, names)
        local path = IconPath(row)
        if path and path ~= controls.iconPath then controls.icon:SetTexture(path) end
        if path then controls.icon:Show() else controls.icon:Hide() end
        local color = PhaseColor(row.phase, style == Style.Classic)
        local fillColor
        if style == Style.Classic then
            ClassicCaptions(controls, row, names, path)
            fillColor = row.phase == 'done' and C.selected or C.accent
        else
            CompactCaptions(controls, row, names, path)
            fillColor = row.phase == 'active' and C.health or color
        end
        controls.scale, controls.iconPath = scale, path
        controls.status:SetColor(color)
        local progress = row.phase == 'done' and 100 or row.progress
        if type(progress) == 'number' and progress > 0 then
            controls.fill:SetSolidColor(fillColor)
            controls.fill.Width:Set(math.max(1, math.floor(controls.track.Width() * math.min(progress, 100) / 100)))
            controls.fill:Show()
        else
            controls.fill:Hide()
        end
    end

    root.RenderRows = function()
        local offset = root.rowOffset or 0
        local names = options.infoShareWorkNames:Get()
        for index, controls in ipairs(rowControls) do
            local row = root.rows[offset + index]
            if row then RenderRow(controls, row, names) end
        end
    end
    root.OnFrame = function(self, delta)
        local nextOpacity = Fade(panelOpacity, panelWanted, delta)
        if nextOpacity ~= panelOpacity then
            panelOpacity = nextOpacity
            PaintPanel()
            if panelOpacity == 0 then panel:Hide() end
        end

        local view = worldView
        if view and (IsDestroyed(view) or World.viewLeft ~= view) then
            ClearWorld()
            worldView = nil
        elseif view and next(worldLabels) then
            self:UpdateWorldLabels(view, delta)
        end
        self:SetNeedsFrameUpdate(next(worldLabels) ~= nil or (panelWanted and panelOpacity < 1)
            or (not panelWanted and panelOpacity > 0))
    end

    root.UpdateWorldLabels = function(self, view, delta)
        local left, top, right, bottom = view.Left(), view.Top(), view.Right(), view.Bottom()
        for key, item in pairs(worldLabels) do
            local label = item.group
            local point
            if item.preview then
                point = { x = (right - left) * 0.88,
                    y = (bottom - top) * 0.46 + (item.preview - 1) * M.rowHeight * labelScale }
            else
                point = view:Project(item.position)
            end
            local x, y
            local onScreen = point and point.x >= 0 and point.x < right - left
                and point.y >= 0 and point.y < bottom - top
            if onScreen then
                local width, height = label.Width(), label.Height()
                x = math.max(left, math.min(right - width, math.floor(left + point.x - width / 2)))
                y = math.max(top, math.floor(top + point.y - height - 12 * pixel))
            end
            item.opacity = Fade(item.opacity, item.visible and onScreen, delta)
            if item.opacity == 0 then
                label:Hide()
                if not item.visible then
                    label:Destroy()
                    worldLabels[key] = nil
                end
            else
                if x then label.Left:Set(x); label.Top:Set(y) end
                item.text:SetAlpha(item.opacity)
                for _, edge in ipairs(item.outline) do edge:SetAlpha(item.opacity) end
                if item.iconPath then item.icon:SetAlpha(item.opacity) end
                label:Show()
            end
        end
    end

    local restoreAfterResize = false
    local function ApplyAppearance()
        local nextStyle = Style.Layout(options)
        local changed = style ~= nextStyle
        if changed then
            if drag then StopDrag(drag, true) end
            TrimRows(0)
            style = nextStyle
            restoreAfterResize = true
        end
        local nextScale = pixel * Setting(options.infoShareScale, 100, 50, 200) / 100
        if changed or scale ~= nextScale then
            scale = nextScale
            layout = ReUI.UI.FloorLayouter(scale)
            layout(panel):Width(style.width)
            LayoutHeader()
        end
        panelAlpha = 1 - Setting(options.infoShareTransparency, 0, 0, 100) / 100
        local nextLabelScale = pixel * Setting(options.infoShareLabelScale, 100, 50, 200) / 100
        if labelScale ~= nextLabelScale then
            labelScale = nextLabelScale
            iconSize = math.floor(M.fieldHeight * 0.65 * labelScale)
            iconGap = math.floor(5 * labelScale)
            outlineWidth = math.max(1, math.floor(labelScale + 0.5))
            for _, item in pairs(worldLabels) do
                local fontSize = item.textSize * labelScale / pixel
                local text = item.text
                text:SetFont(Theme.Fonts.body, fontSize)
                for index, edge in ipairs(item.outline) do
                    local offset = outlineOffsets[index]
                    local dx, dy = offset[1] * outlineWidth, offset[2] * outlineWidth
                    edge:SetFont(Theme.Fonts.body, fontSize)
                    edge.Left:Set(function() return text.Left() + dx end)
                    edge.Top:Set(function() return text.Top() + dy end)
                end
            end
        end
    end

    local display = {}
    local listVisible, worldVisible, latestSilos, latestListRows
    function display:Render(rows, showList, showWorld, silos, listRows)
        listVisible, worldVisible, latestSilos, latestListRows = showList, showWorld, silos, listRows
        ApplyAppearance()
        local count = table.getn(listRows or {})
        panelWanted = showList and count > 0
        if panelWanted then
            root.rows = listRows
            root.rowOffset = math.min(root.rowOffset or 0, math.max(0, count - VISIBLE))
            local visibleCount = math.min(VISIBLE, count)
            TrimRows(visibleCount)
            for index = table.getn(rowControls) + 1, visibleCount do
                rowControls[index] = CreateRow(index)
            end
            layout(panel):Height(style.header + visibleCount * style.row)
            if restoreAfterResize then
                Restore()
                restoreAfterResize = false
            end
            if panel.Right() > frame.Right() or panel.Bottom() > frame.Bottom() then
                Place(panel.Left(), panel.Top())
            end
            if not CanInteract() then
                if drag then StopDrag(drag, true) end
                panel:DisableHitTest()
            else
                panel:EnableHitTest()
            end
            panel:Show()
            root:RenderRows()
            PaintPanel()
        else
            root.rows = nil
            if drag then StopDrag(drag, true) end
            panel:DisableHitTest()
            if panelOpacity == 0 then panel:Hide() end
        end
        root.latestRows = rows
        RenderWorld(showWorld and rows or {}, showWorld and silos or {})
        root:SetNeedsFrameUpdate(next(worldLabels) ~= nil or (panelWanted and panelOpacity < 1)
            or (not panelWanted and panelOpacity > 0))
    end
    local function RefreshAppearance()
        display:Render(root.latestRows, listVisible, worldVisible, latestSilos, latestListRows)
    end
    for _, key in ipairs({ 'Compact', 'Scale', 'Transparency', 'LabelScale', 'ExperimentalIcon', 'SmdIcon', 'Locked', 'WorkNames' }) do
        scope:Bind(options['infoShare' .. key].OnChanged, RefreshAppearance)
    end

    scope:Defer(function()
        active = false
        root.rows = nil
        if drag then StopDrag(drag, false) end
        ClearWorld()
    end)
    return display
end
