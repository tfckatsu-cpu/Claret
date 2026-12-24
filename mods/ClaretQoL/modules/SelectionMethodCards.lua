local assets = '/mods/ClaretQoL/textures/'
local methods = {
    {id='off', tile=0, x=0, y=472, width=384, height=40},
    {id='wheel', tile=2, x=0, y=516, width=188, height=80},
    {id='direction', tile=3, x=196, y=516, width=188, height=80},
}
local delay = 0.22

local airGroup = {
    file=assets .. 'box-direction.png', columns=5, tileW=384, tileH=256, width=360, height=240,
}
local mixedGroup = {
    file=assets .. 'box-wheel-demo.png', columns=6, tileW=320, tileH=300, width=320, height=300,
}
local allTypes = {
    file=assets .. 'box-all-demo.png', columns=6, tileW=336, tileH=252, width=336, height=252, fps=8,
}
local dragRightAll = {first=24, result=31, caption='selection_demo_right_all'}
local previews = {
    off = {
        atlas=mixedGroup, seconds=3,
        passes={{first=0, result=11, caption='selection_demo_standard_land'}},
    },
    off_all = {
        atlas=allTypes, seconds=3,
        passes={{first=0, result=7, caption='selection_demo_standard_all'}},
    },
    direction = {
        atlas=airGroup, seconds=3,
        passes={
            {first=0, result=19, caption='selection_demo_land'},
            {first=20, result=39, caption='selection_demo_air'},
        },
    },
    direction_naval = {
        atlas=mixedGroup, seconds=3,
        passes={
            {first=0, result=11, caption='selection_demo_land'},
            -- The ship drag goes right to left. Hold it before the wheel badge appears.
            {first=24, hold=33, result=35, caption='selection_demo_naval'},
        },
    },
    direction_all = {
        atlas=allTypes, seconds=3,
        passes={dragRightAll, {first=32, result=39, caption='selection_demo_air'}},
    },
    direction_naval_all = {
        atlas=allTypes, seconds=3,
        passes={dragRightAll, {first=40, result=47, caption='selection_demo_naval'}},
    },
    wheel = {
        atlas=mixedGroup, seconds=2.5,
        passes={
            {first=0, result=11, caption='selection_demo_wheel_land', badge=1},
            {first=12, result=23, caption='selection_demo_wheel_air', badge=2},
            {first=24, result=35, caption='selection_demo_wheel_naval', badge=0},
        },
    },
    wheel_all = {
        atlas=allTypes, seconds=2.5,
        passes={
            {first=0, result=7, caption='selection_demo_wheel_all', badge=3},
            {first=8, result=15, caption='selection_demo_wheel_air', badge=2},
            {first=16, result=23, caption='selection_demo_wheel_naval', badge=0},
        },
    },
}

local function Preview(demo, image, caption, badge, localized)
    local atlas = demo.atlas
    image:SetTexture(atlas.file, 0)
    local passes, fps = table.getn(demo.passes), atlas.fps or 12
    local last, phase
    return function(elapsed)
        local pass = demo.passes[1 + math.mod(math.floor(elapsed / demo.seconds), passes)]
        local time = math.mod(elapsed, demo.seconds)
        local frame = time >= 1.6 and pass.result
            or math.min(pass.hold or pass.result - 1, pass.first + math.floor(time * fps))
        if frame == last then return end
        last = frame
        local x = math.mod(frame, atlas.columns) * atlas.tileW
        local y = math.floor(frame / atlas.columns) * atlas.tileH
        -- Inset the sample to avoid blending adjacent tiles at fractional scales.
        image:SetUV((x + 1) / 2048, (y + 1) / 2048, (x + atlas.tileW - 1) / 2048, (y + atlas.tileH - 1) / 2048)
        if phase ~= pass then
            phase = pass
            caption:SetText(localized(pass.caption))
            if badge then
                local u = pass.badge / 4
                badge:SetUV(u, 0, u + 0.25, 1)
            end
        end
    end
end

function Create(root, layout, textScale, localized, options, save)
    local option = options.selectionBoxMethod
    local box = import('/mods/ClaretQoL/modules/SelectionBox.lua')
    local landFirst = box.LandFirst(options)
    local useShips = options.selectionBoxLeft:Get() == 'naval'
    local Group = import('/lua/maui/group.lua').Group
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local UI = import('/lua/ui/uiutil.lua')
    local WrapText = import('/lua/maui/text.lua').WrapText
    local Theme = import('/mods/ClaretCore/modules/Theme.lua')
    local C, M, F = Theme.Colors, Theme.Metrics, Theme.Fonts
    local items = {}
    local hovered, popup, animate, elapsed

    local function label(owner, x, y, size, face, color)
        local value = UI.CreateText(owner, '', size * textScale, face)
        value:DisableHitTest()
        value.Depth:Set(function() return owner.Depth() + 3 end)
        value:SetColor(color)
        layout(value):AtLeftTopIn(owner, x, y)
        return value
    end

    local function picture(owner, x, y, w, h)
        local bitmap = Bitmap(owner)
        bitmap:DisableHitTest()
        bitmap.Depth:Set(function() return owner.Depth() + 3 end)
        layout(bitmap):AtLeftTopIn(owner, x, y):Width(w):Height(h)
        return bitmap
    end

    local function open(item)
        local ships = item.id == 'direction' and useShips
        local variant = item.id .. (ships and '_naval' or '') .. (landFirst and '' or '_all')
        local demo = previews[variant]
        local atlas = demo and demo.atlas
        if atlas and not DiskGetFileInfo(atlas.file) then atlas = nil end
        local panel = Bitmap(root)
        popup = panel
        panel:DisableHitTest()
        panel.Depth:Set(function() return root.Depth() + 60 end)
        local title = label(panel, 12, 10, M.text, F.heading, C.text)
        title:SetText(localized(item.key))
        local first = label(panel, 12, 36, M.secondaryText, F.body, C.text)
        local help = 'selection_method_' .. variant .. '_help'
        local lines = WrapText(localized(help), layout:ScaleNumber(360),
            function(s) return first:GetStringAdvance(s) end)
        local y = 36
        for i, line in ipairs(lines) do
            local body = i == 1 and first or label(panel, 12, y, M.secondaryText, F.body, C.text)
            body:SetText(line)
            y = y + M.secondaryText + M.helpLineGap
        end
        -- Anchor the entire popup above the section, clear of the controls.
        local h = y + 12 + (atlas and atlas.height + 36 or 0)
        layout(panel):AtLeftTopIn(root, 0, math.max(0, 440 - h)):Width(384):Height(h)
        Theme.RoundedPanel(panel, layout, 384, h, C.canvas, C.border, true)
        if atlas then
            local x = (384 - atlas.width) / 2
            local image = picture(panel, x, y + 8, atlas.width, atlas.height)
            local badge
            y = y + atlas.height + 16
            if demo.passes[1].badge then
                badge = picture(panel, x, y - 2, 24, 24)
                badge:SetTexture(assets .. 'box-wheel.png', 0)
                x = x + 32
            end
            local caption = label(panel, x, y, M.secondaryText, F.heading, C.accentText)
            animate = Preview(demo, image, caption, badge, localized)
        end
    end

    local function paint(item)
        local selected = box.Method(options) == item.id
        item.fill:SetSolidColor(item.pressed and C.pressed or selected and C.selected
            or item == hovered and C.hover or C.surface)
        item.outline(selected and C.selectedBorder or item == hovered and C.muted or C.border)
        item.marker:SetText(selected and '●' or '○')
        item.marker:SetColor(selected and C.accentText or C.muted)
        item.title:SetColor(selected and C.accentText or C.text)
        local color = (selected or item == hovered) and C.text or C.muted
        item.first:SetColor(color)
        if item.second then item.second:SetColor(color) end
    end

    local function close()
        if not hovered then return end
        local item = hovered
        hovered, animate, item.pressed = nil, nil, false
        item.group:SetNeedsFrameUpdate(false)
        if popup then popup:Destroy(); popup = nil end
        paint(item)
    end

    local function refresh()
        for _, item in ipairs(items) do
            item.title:SetText(localized(item.key))
            if item.id == 'off' then
                item.first:SetText(localized(landFirst and 'selection_method_priority_line1' or 'selection_method_off_line1'))
            else
                local all = item.id == 'direction' and not landFirst
                local ships = item.id == 'direction' and useShips
                item.first:SetText(localized(item.key .. (all and '_all' or '_line1')))
                item.second:SetText(localized(item.key .. (ships and '_naval' or '_line2')))
            end
        end
        if popup then
            popup:Destroy()
            animate = nil
            open(hovered)
            hovered.group:SetNeedsFrameUpdate(animate ~= nil)
            if animate then animate(elapsed - delay) end
        end
    end

    for _, spec in ipairs(methods) do
        local id, width, height = spec.id, spec.width, spec.height
        local group = Group(root)
        group.Depth:Set(function() return root.Depth() + 1 end)
        layout(group):AtLeftTopIn(root, spec.x, spec.y):Width(width):Height(height)
        local fill = Bitmap(group)
        fill:DisableHitTest()
        fill.Depth:Set(function() return group.Depth() end)
        layout(fill):Fill(group)
        local icon = picture(group, 12, 10, 20, 20)
        icon:SetTexture(assets .. 'box-methods.png', 0)
        icon:SetUV(spec.tile / 4, 0, (spec.tile + 1) / 4, 1)
        local item = {
            id=id, key='selection_method_' .. id, group=group, fill=fill,
            outline=Theme.Outline(fill, layout, width, height, C.border, 2),
            title=label(group, 40, 10, M.text, F.heading, C.text),
            marker=label(group, width - 24, 10, M.text, F.body, C.muted),
        }
        if id == 'off' then
            item.first = label(group, 148, 11, M.secondaryText, F.body, C.muted)
        else
            item.first = label(group, 12, 36, M.secondaryText, F.body, C.muted)
            item.second = label(group, 12, 54, M.secondaryText, F.body, C.muted)
        end
        table.insert(items, item)
        local previousFrame = group.OnFrame
        group.OnFrame = function(self, delta)
            if previousFrame then previousFrame(self, delta) end
            if hovered ~= item then return end
            elapsed = elapsed + delta
            if elapsed < delay then return end
            if not popup then open(item) end
            if animate then animate(elapsed - delay) else self:SetNeedsFrameUpdate(false) end
        end
        group.HandleEvent = function(self, event)
            if event.Type == 'MouseEnter' then
                close()
                hovered, elapsed = item, 0
                self:SetNeedsFrameUpdate(true)
            elseif event.Type == 'MouseExit' then
                if hovered == item then close() end
                item.pressed = false
            elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                item.pressed = true
                if box.Method(options) ~= item.id then save(option, item.id) end
            elseif event.Type == 'ButtonRelease' then
                item.pressed = false
            else
                return false
            end
            paint(item)
            return event.Type == 'ButtonPress' or event.Type == 'ButtonRelease'
        end
    end
    refresh()
    local function paintAll()
        local ships, priority = options.selectionBoxLeft:Get() == 'naval', box.LandFirst(options)
        if ships ~= useShips or priority ~= landFirst then
            useShips, landFirst = ships, priority
            refresh()
        end
        for _, item in ipairs(items) do paint(item) end
    end
    return {Paint=paintAll, Refresh=refresh, Close=close}
end
