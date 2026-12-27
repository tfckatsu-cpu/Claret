table.getn = table.getn or function(t) return #t end

local function Load(path, env)
    assert(loadfile('..' .. path, 't', env), 'load ' .. path)()
    return env
end

local function Noop() end
local function Property(fallback)
    return setmetatable({Set = function(self, value) self.value = value end}, {
        __call = function(self) return self.value and self.value() or fallback() end,
    })
end
local function Control(parent)
    local c = { parent=parent, children={}, Depth={Set=Noop},
        Height={Set=function(self, value) self.value=value end} }
    c.Left = Property(function() return c.x end)
    c.Top = Property(function() return c.y end)
    c.Width = Property(function() return c.width or string.len(c.text) * 5 end)
    c.Right = function() return c.Left() + c.Width() end
    if parent then table.insert(parent.children, c) end
    c.EnableHitTest, c.SetFont, c.SetColor, c.SetColorMask = Noop, Noop, Noop, Noop
    c.SetUV, c.SetNeedsFrameUpdate = Noop, Noop
    function c:Show() self.hidden=false end
    function c:Hide() self.hidden=true end
    function c:GetStringAdvance(value) return string.len(value) * 5 end
    function c:DisableHitTest() self.passive=true end
    function c:SetAlpha(alpha) self.alpha=alpha end
    function c:SetSolidColor(value) self.fill=value end
    function c:SetTexture(path) self.texture=path end
    function c:SetText(value) self.text=value end
    function c:Destroy()
        self.destroyed=true
        if self.OnDestroy then self:OnDestroy() end
        for _, child in ipairs(self.children) do child:Destroy() end
    end
    return c
end

local function Layouter(c)
    local chain = {}
    function chain:AtLeftTopIn(_, x, y) c.x, c.y=x, y; return self end
    function chain:Width(w) c.width=w; return self end
    function chain:Height(h) c.height=h; return self end
    function chain:AtRightIn(owner)
        c.rightOwner=owner
        c.Width:Set(function() return owner.Right() - c.Left() end)
        return self
    end
    for _, method in ipairs({'Fill', 'AtCenterIn', 'AtBottomIn'}) do
        chain[method]=function(self) return self end
    end
    return chain
end

local writes = 0
local function Option(value)
    local listeners = {}
    local saved = value
    return {
        listeners=listeners,
        OnChanged={Add=function(_, fn) listeners[fn]=true end, Remove=function(_, fn) listeners[fn]=nil end},
        Get=function() return value end,
        Set=function(self, n)
            writes=writes+1
            value=n
            for fn in pairs(listeners) do fn(self, n) end
        end,
        Save=function(self) writes=writes+1; saved=value; self.saved=value end,
        Restore=function() value=saved end,
    }
end

local theme = Load('/mods/ClaretCore/modules/Theme.lua', {})
theme.RoundedPanel = Noop
theme.Outline, theme.SettingsSwitch = function() return Noop, Noop end, function() return Noop end
local strings = Load('/mods/ClaretUI/modules/LocalizationStrings.lua', {}).Strings
local language = 'en'
local env = setmetatable({}, {__index=_G})
env.SavePreferences = Noop
env.WARN = error
env.GetFrame = function() return {Width=function() return 3200 end, Height=function() return 1800 end} end
env.ReUI = {
    UI={FloorLayouter=function(scale)
        return setmetatable({ScaleNumber=function(_, n) return math.floor(n * scale) end},
            {__call=function(_, c) return Layouter(c) end})
    end},
    Options={Mods={}, OptionValue=Option},
    ClaretCore={Localization={Text=function(key) return assert(strings[language][key], 'translation for ' .. key) end}},
}
local stubs = {
    ['/lua/maui/text.lua']={WrapText=function(text) return {text} end},
    ['/lua/maui/dragger.lua']={},
    ['/mods/ClaretCore/modules/Theme.lua']=theme,
    ['/lua/maui/group.lua']={Group=Control},
    ['/lua/maui/bitmap.lua']={Bitmap=Control},
    ['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return 1 end},
    ['/lua/ui/uiutil.lua']={UIFile=function(path) return path end,
        CreateText=function(parent, text) local c=Control(parent); c:SetText(text); return c end},
    ['/lua/maui/slider.lua']={IntegerSlider=function(parent)
        local c=Control(parent)
        c._background, c._thumb=Control(c), Control(c)
        c._thumb.HandleEvent = Noop
        function c:SetValue(value)
            self.value=value
            if self.OnValueChanged then self:OnValueChanged(value) end
        end
        function c:GetValue() return self.value end
        return c
    end},
}
env.import = function(path) return stubs[path] or Load(path, setmetatable({}, {__index=env})) end
theme.import = env.import
Load('/mods/ClaretUI/Options.lua', env)
Load('/mods/ClaretUI/modules/UiSection.lua', env)

local function Label(control, text)
    if control.destroyed or control.hidden then return end
    if control.text == text then return control end
    for _, child in ipairs(control.children) do
        local found=Label(child, text)
        if found then return found end
    end
end

local function Click(control)
    assert(control and not control.destroyed and control.HandleEvent, 'click targets live navigation')
    control:HandleEvent({Type='ButtonPress', Modifiers={Left=true}})
    control:HandleEvent({Type='ButtonRelease', Modifiers={Left=true}})
end

local host, size = Control()
local options = env.ReUI.Options.Mods.ClaretUI
local editor = env.Create(host, {scale=0.75, setSize=function(w, h, columns) size={w, h, columns} end}, options, {})
editor.AfterParentShow()
local collapsedWidth, collapsedHeight = size[1], size[2]
local orderedTitles = {
    'ACU Health', 'Selection Info', 'Spending',
    'Reveal Positions', 'Better Minimap', 'All Rings',
    'Markers', 'Mex', 'Upgrades', 'Engineers', 'Idle units',
    'InfoShare', 'Notifications',
}
if options.rally then table.insert(orderedTitles, 7, 'Rally routes') end
local rows, byTitle = {}, {}
for i, title in ipairs(orderedTitles) do
    local row = assert(Label(host, title), 'direct navigation row: ' .. title).parent
    assert(row.HandleEvent and row.width == collapsedWidth, 'full-width button: ' .. title)
    if i > 1 then
        assert(row.parent == rows[1].parent and row.y > rows[i - 1].y, 'all feature buttons share one ordered column')
    end
    rows[i] = row
    byTitle[title] = row
end
local list = rows[1].parent
local icons = {}
local dividers = {}
for _, item in ipairs(list.children) do
    if item.texture then table.insert(icons, item) end
    if item.fill == theme.Colors.border then table.insert(dividers, item) end
end
assert(#icons == 4 and #dividers == 8 and #list.children == #rows + 16,
    'one button per page and four headings with icons and dividers')
local headings = {}
local iconNames = {'panels', 'map', 'indicators', 'communication'}
local function Centered(icon, heading)
    return heading.Left() > icon.Right()
        and math.abs((icon.Left() + heading.Right()) - (list.Left() + list.Right())) <= 1
end
local function Flanked(index, icon, heading)
    local left, right = dividers[index * 2 - 1], dividers[index * 2]
    return left.passive and right.passive and left.Height.value == 1 and right.Height.value == 1
        and left.y == right.y and left.y == icon.y + icon.height / 2
        and left.Left() == list.Left() and right.Right() == list.Right()
        and icon.Left() - left.Right() == 6 and right.Left() - heading.Right() == 6
        and math.abs(left.Width() - right.Width()) <= 1
end
for i, title in ipairs({'Panels', 'Map', 'Indicators', 'Communication'}) do
    local heading = assert(Label(host, title), 'visible group heading: ' .. title)
    local first = ({1, 4, 7, 12})[i]
    if options.rally and i > 2 then first = first + 1 end
    local icon = icons[i]
    assert(heading.parent == list and heading.passive and not heading.HandleEvent and heading.y < rows[first].y,
        'heading is a noninteractive label above its group')
    assert(icon.texture == '/mods/ClaretUI/textures/navigation/' .. iconNames[i] .. '.png'
        and icon.passive and icon.width == 16 and icon.height == 16
        and icon.y == heading.y and Centered(icon, heading), 'icon and heading are centered as a unit')
    assert(Flanked(i, icon, heading), 'pixel-safe dividers flank the centered heading')
    if first > 1 then
        assert(icon.y - (rows[first - 1].y + rows[first - 1].height)
            > rows[first].y - (icon.y + icon.height), 'extra space separates navigation groups')
    end
    headings[i] = heading
end
assert(rows[#rows].y + rows[#rows].height == collapsedHeight, 'navigation height includes every row and group gap')

local health, scales, mex = byTitle['ACU Health'], byTitle.Markers, byTitle.Mex
local upgrades, engineers, acu = byTitle.Upgrades, byTitle.Engineers, byTitle['Idle units']
for _, title in ipairs({'Spending', 'Reveal Positions', 'Notifications', 'InfoShare'}) do
    Click(byTitle[title])
    assert(Label(host, 'Preview') and not Label(host, 'Show preview') and not Label(host, 'Hide preview'),
        title .. ' shows a thumbnail without an extra button')
end
Click(scales)
assert(not Label(host, 'Preview'), 'marker sizes already have inline samples')
assert(Label(host, 'Idle ACU / factories') and Label(host, 'Engineer tier') and Label(host, 'Mex tier')
    and Label(host, 'Upgrade arrow') and not Label(host, 'Assist stars') and not Label(host, 'Selection lock'),
    'UI alone offers all four marker sizes without loading either optional mod')
Click(mex)
assert(not Label(host, 'Map marker size') and Label(host, 'Panel size'), 'mex panel keeps its separate size')
assert(next(options.mexOverlay.listeners) and not next(options.mexNumbers.listeners),
    'the Mex page mounts the tier overlay, but no longer owns the arrow')
local detailWidth, mexHeight = size[1], size[3].right
Click(upgrades)
for _, spec in ipairs({{'Factories', 'upgradeFactories'}, {'Mass extractors', 'mexNumbers'},
    {'Shields', 'upgradeShields'}, {'Radars', 'upgradeRadar'}, {'Sonars', 'upgradeSonar'}}) do
    local option = options[spec[2]]
    assert(Label(host, spec[1]) and next(option.listeners) and option:Get() == false,
        spec[1] .. ' has its own default-off switch on the Upgrades page')
end
assert(not next(options.mexOverlay.listeners), 'Upgrades does not own the tier overlay')
Click(engineers)
assert(not next(options.mexNumbers.listeners) and next(options.engineerIndicators.listeners),
    'switching pages destroys outgoing settings and subscribes the active settings')
assert(not list.destroyed and Label(host, 'Idle engineers only') and not Label(host, 'Indicator size'),
    'switching keeps the navigation visible without a duplicate engineer slider')
Click(acu)
local idle = assert(Label(host, 'Factories'), 'idle factory switch')
local idleDescription = assert(Label(host, assert(strings.en['claretui.idle_buildings.description'])), 'idle description in English')
assert(not Label(host, 'Indicator scale'), 'no duplicate idle marker size')
assert(options.idleMarkerScale:Get() == 100, 'idle markers default to their original size')
assert(Label(host, 'ACU') and next(options.idleBuildings.listeners) and not options.idleBuildings:Get()
    and next(options.idleFactories.listeners) and not options.idleFactories:Get()
    and not options.idleEngineers and not next(options.engineerIndicators.listeners),
    'only ACU and factory idle switches are offered; existing engineer settings remain separate')
assert(size[1] == detailWidth and size[3].left == collapsedHeight and size[3].right < mexHeight,
    'idle settings keep the same width and fit their own content')

language='ru'
editor.OnLanguageChanged()
for i, title in ipairs({'Панели', 'Карта', 'Индикаторы', 'Связь'}) do
    assert(Label(host, title) == headings[i] and Centered(icons[i], headings[i])
        and Flanked(i, icons[i], headings[i]), 'heading and dividers stay centered after translation: ' .. title)
end
assert(Label(host, 'Мексы').parent == mex and Label(host, 'Улучшение').parent == upgrades
    and Label(host, 'Инженеры').parent == engineers
    and Label(host, 'Бездействие').parent == acu and Label(host, 'Панель БМК').parent == health
    and Label(host, 'Заводы') == idle and Label(host, assert(strings.ru['claretui.idle_buildings.description'])) == idleDescription
    and Label(host, 'Значки').parent == scales,
    'open navigation and detail relocalize in place')
Click(health)
assert(idle.destroyed and not next(options.idleBuildings.listeners) and not next(options.idleFactories.listeners)
    and next(options.acuHealth.listeners),
    'ACU Health opens the existing panel settings and unmounts all idle switches')
Click(health)
assert(size[1] == collapsedWidth and size[2] == collapsedHeight and not next(options.acuHealth.listeners)
    and Label(host, 'Бездействие').parent == acu, 'clicking the active row collapses only the details')

Click(byTitle.InfoShare)
local function InfoShareRow(title)
    return assert(Label(host, title), 'InfoShare row: ' .. title).parent
end
local function CheckInfoShareGroups(groupRows)
    local lastY = -1
    for _, title in ipairs(groupRows) do
        local row = InfoShareRow(title)
        assert(row.y > lastY, 'InfoShare row follows its group heading: ' .. title)
        lastY = row.y
    end
end
local closedHeight = size[3].right
local filters = InfoShareRow('Какие работы показывать')
assert(not next(options.infoShareHq.listeners) and next(options.infoShareExperimentalIcon.listeners),
    'Shared filters are collapsed while map icons remain available')
Click(filters)
CheckInfoShareGroups({
    'Общее для списка и карты', 'Какие работы показывать', 'Показывать мои работы',
    'Показывать улучшения своих HQ', 'Панель списка', 'Показывать список работ', 'Компактный стиль', 'Прозрачность фона окна',
    'Подписи и значки на карте', 'Подписи над объектами', 'Значки эксперименталок', 'Показывать зарядку ракет',
})
local mapHeading = InfoShareRow('Подписи и значки на карте')
local divider = mapHeading.children[2]
assert(mapHeading.passive and divider.passive and divider.fill == theme.Colors.border and divider.Height.value == 1,
    'Detail groups retain their passive, pixel-safe divider')
assert(size[3].right > closedHeight and next(options.infoShareHq.listeners), 'Expanding filters grows the detail pane')
assert(size[3].right + 124 <= theme.Metrics.panelHeight, 'expanded InfoShare fits in the shell')
language = 'en'
editor.OnLanguageChanged()
assert(InfoShareRow('Map labels and icons') == mapHeading, 'InfoShare detail headings relocalize in place')
assert(InfoShareRow('Compact style') and not options.infoShareCompact:Get())
Click(InfoShareRow('Which work to show'))
assert(size[3].right == closedHeight and not next(options.infoShareHq.listeners), 'Collapsing filters restores the compact pane')
assert(writes == 0, 'mounting, navigating and relocalizing never write settings')
local stars, lock = Option(135), Option(85)
env.ReUI.ClaretQoL = {AssistStarScaleV1=stars}
env.ReUI.ClaretHotbuild = {SelectionLockScaleV1=lock}
local together = Control()
local nextSize
local markerLayout = {Limit=56, Has=function() return true end, Get=Noop}
local combined = env.Create(together, {scale=1.5, setSize=function(w,h,columns) nextSize={w,h,columns} end},
    options, {}, markerLayout)
Click(Label(together, 'Markers').parent)
assert(not Label(together, 'Preview'), 'the draggable marker layout replaces the separate thumbnail')
local function Slider(label)
    local function Find(control)
        if control.destroyed then return end
        if control.OnValueSet then
            for _, sibling in ipairs(control.parent.children) do
                if sibling.text == label then return control end
            end
        end
        for _, child in ipairs(control.children) do
            local found = Find(child)
            if found then return found end
        end
    end
    return assert(Find(together), 'no slider for ' .. label)
end
local position = assert(Label(together, 'Reset position')).parent.parent
local idleRow = Slider('Idle ACU / factories').parent
assert(idleRow.parent == position.parent and idleRow.x > position.x + position.width and idleRow.y == position.y
    and nextSize[1] == idleRow.parent.x + idleRow.x + idleRow.width
    and nextSize[3].right == position.y + position.height
    and Slider('Selection lock').parent.y + idleRow.height == nextSize[3].right
    and nextSize[3].right <= 410 and nextSize[1] - idleRow.parent.x <= 700
    and not Label(together, 'Marker layout') and not Label(together, 'Marker size'),
    'the compact board and six slider rows share the same top and bottom')
Click(Slider('Mex tier').parent)
assert(Label(position, 'Mex tier') and not Label(position, 'Engineer tier') and writes == 0,
    'a row selects a covered marker without writing settings or duplicating the list')
assert(Slider('Assist stars'):GetValue() == 135 and Slider('Selection lock'):GetValue() == 85 and writes == 0,
    'opening the combined page uses the owners’ saved values without migration')
language='ru'
combined.OnLanguageChanged()
for i, spec in ipairs({{'Тир инженера', options.engineerIndicatorsScale}, {'Тир мекса', options.mexOverlayScale},
    {'Стрелка улучшения', options.upgradeMarkerScale}, {'Звёзды ассиста', stars}, {'Замок выделения', lock}}) do
    local s, opt = Slider(spec[1]), spec[2]
    s:SetValue(50)
    assert(opt:Get() == 50 and not opt.saved, 'live resize before release: ' .. spec[1])
    s:SetValue(100 + i * 5)
    s:OnValueSet(100 + i * 5)
    assert(opt.saved == 100 + i * 5, 'save to the original option: ' .. spec[1])
end
assert(options.mexPanelScale:Get() == 100 and not options.engineerIndicators:Get() and not options.mexNumbers:Get(),
    'resizing does not enable overlays or resize panels')
local starSlider = Slider('Звёзды ассиста')
local previews = {}
for _, sibling in ipairs(starSlider.parent.children) do
    for _, child in ipairs(sibling.children) do
        if child.texture then table.insert(previews, child) end
    end
end
assert(#previews == 2 and previews[1].texture:find('assist-gold.png', 1, true)
    and previews[2].texture:find('assist-silver.png', 1, true))
local previewWidth = previews[1].width
local left, right = previews[1].parent, previews[2].parent
assert(left.x + left.width <= right.x and right.x + right.width <= starSlider.x)
Click(left)
assert(Label(position, 'Цель ассиста'))
Click(right)
assert(Label(position, 'Помощник') and stars.saved == 120, 'the two stars select distinct positions')
local helper
for _, handle in ipairs(position.children[1].children) do
    for _, child in ipairs(handle.children) do
        if child.texture == previews[2].texture then helper = child end
    end
end
local boardWidth = assert(helper).width
starSlider._thumb:HandleEvent({Type='ButtonPress', MouseX=48})
starSlider:SetValue(175)
assert(stars:Get() == 175 and stars.saved == 120 and previews[1].width > previewWidth
    and previews[2].width == previews[1].width and helper.width > boardWidth
    and helper.alpha == 1 and Label(position, 'Помощник'),
    'shared resize previews both stars while keeping the helper selected')
combined.BeforeParentHide()
starSlider:OnValueSet(175)
starSlider:OnEndChange()
assert(stars:Get() == 120 and stars.saved == 120 and starSlider:GetValue() == 120
    and previews[1].width == previewWidth and helper.width == boardWidth,
    'closing the shared menu cancels an uncommitted resize')
local failures = 0
env.WARN = function() failures=failures+1 end
env.SavePreferences = function() env.SavePreferences=Noop; error('flush failed') end
starSlider:SetValue(180)
starSlider:OnValueSet(180)
assert(failures == 1 and stars.saved == 120 and stars:Get() == 120 and starSlider:GetValue() == 120
    and Label(together, 'Размер не сохранён'), 'the shared page rolls back and reports a failed save')
together:Destroy()
lock:Set(155)
lock:Save()
together = Control()
env.Create(together, {scale=1, setSize=Noop}, options, {})
Click(Label(together, 'Значки').parent)
assert(Slider('Замок выделения'):GetValue() == 155 and Slider('Звёзды ассиста'):GetValue() == 120,
    'reopening UI picks up changes made by the option owners')
Click(assert(Label(together, 'Расходы')).parent)
local hoverHints = assert(Label(together, 'Подсказки при наведении')).parent
local pauseHint = 'ЛКМ — пауза'
local spendingRate = assert(Label(together, '42.8'))
assert(options.economyTooltips:Get() == true)
assert(Label(together, pauseHint) and Label(together, 'ПКМ — выделить'), 'the default sample shows the popup')
Click(hoverHints)
assert(options.economyTooltips:Get() == false and options.economyTooltips.saved == false,
    'Spending saves the hover hints preference')
assert(not Label(together, pauseHint) and Label(together, '42.8') == spendingRate,
    'the same preview removes its popup immediately')
Click(hoverHints)
assert(options.economyTooltips:Get() == true and options.economyTooltips.saved == true)
assert(Label(together, pauseHint), 're-enabling the option restores the sample popup')
local passive = assert(Label(together, 'Пропускать клики на карту')).parent
Click(passive)
assert(not Label(together, pauseHint), 'passive mode also suppresses the example hover')
Click(passive)
assert(Label(together, pauseHint))
local spendingScene = env.import('/mods/ClaretUI/modules/ThumbnailScenes.lua').Pages['claretui.economy.title']
for _, compact in ipairs({false, true}) do
    for _, scale in ipairs({50, 100, 200}) do
        local sceneOptions = setmetatable({economyCompact=Option(compact), economyScale=Option(scale)}, {__index=options})
        local panelBottom, hintBottom
        local canvas = {T=env.ReUI.ClaretCore.Localization.Text, image=Noop, label=Noop}
        function canvas.rect(x, y, width, height, color, _, layer)
            panelBottom = panelBottom or y + height
            if layer == 7 and color == theme.Colors.border then
                assert(y >= panelBottom + theme.Metrics.helpLineGap, 'the hint must clear both sample rows')
                assert(x >= 0 and x + width <= theme.Metrics.corePanelWidth, 'the hint fits the preview width')
                hintBottom = y + height
            end
        end
        spendingScene(canvas, sceneOptions)
        assert(hintBottom and hintBottom <= 4 * theme.Metrics.coreRowStep - theme.Metrics.panelRadius,
            'the hint fits inside the preview border')
    end
end
print('PASS: direct navigation, grouped InfoShare settings, localized headings, and cleanup')

if strings.en['claretui.rally.title'] then
    local legacy = {
        enabled = Option(true), opacity = Option(45), width = Option(3), flow = Option(false), style = Option(2),
    }
    env.ReUI.Options.Mods.ClaretRally = legacy
    Load('/mods/ClaretUI/Options.lua', env)
    options = env.ReUI.Options.Mods.ClaretUI
    assert(options.rally == legacy, 'UI must use the existing ClaretRally profile options')

    together = Control()
    local page = env.Create(together, {scale=1.25, setSize=Noop}, options, {})
    local before = writes
    Click(assert(Label(together, 'Точки сбора')).parent)
    assert(Label(together, 'Очереди точек сбора ваших заводов.') and Label(together, 'Лента'))
    assert(legacy.style:Get() == 2 and legacy.opacity:Get() == 45 and options.rallyMinimap:Get() and writes == before)

    Click(assert(Label(together, 'Минимализм')).parent)
    Click(assert(Label(together, '1,5×')).parent)
    Click(assert(Label(together, '100%')).parent)
    Click(assert(Label(together, 'Бегущая подсветка')).parent)
    Click(assert(Label(together, 'Показывать на миникарте')).parent)
    assert(options.rallyMinimap.saved==false and legacy.enabled:Get(), 'minimap visibility saves independently')
    Click(assert(Label(together, 'Показывать маршруты')).parent)
    assert(legacy.style.saved == 1 and legacy.width.saved == 2 and legacy.opacity.saved == 100
        and legacy.flow.saved == true and legacy.enabled.saved == false)
    env.SavePreferences = function() env.SavePreferences=Noop; error('flush failed') end
    Click(assert(Label(together, '70%')).parent)
    assert(legacy.opacity:Get() == 100 and legacy.opacity.saved == 100, 'failed Rally saves roll back')

    language = 'en'
    page.OnLanguageChanged()
    assert(Label(together, 'Ribbon') and Label(together, 'Moving highlight')
        and Label(together, 'Show on minimap') and not Label(together, 'Лента'))
    Click(assert(Label(together, 'Rally routes')).parent)
    for _, option in pairs(legacy) do
        assert(not next(option.listeners), 'closing Rally removes its settings subscriptions')
    end
    assert(not next(options.rallyMinimap.listeners))
    together:Destroy()
    print('PASS: localized Rally controls read and save the original profile options')
end
