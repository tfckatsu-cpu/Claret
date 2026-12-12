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
    c.Width = Property(function() return c.width or string.len(c.text) * 5 end)
    c.Right = function() return c.Left() + c.Width() end
    if parent then table.insert(parent.children, c) end
    c.EnableHitTest, c.SetFont, c.SetColor = Noop, Noop, Noop
    function c:DisableHitTest() self.passive=true end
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
    return {
        listeners=listeners,
        OnChanged={Add=function(_, fn) listeners[fn]=true end, Remove=function(_, fn) listeners[fn]=nil end},
        Get=function() return value end,
        Set=function() writes=writes+1 end,
        Save=function() writes=writes+1 end,
    }
end

local theme = Load('/mods/ClaretCore/modules/Theme.lua', {})
theme.Outline, theme.SettingsSwitch = function() return Noop end, function() return Noop end
local strings = Load('/mods/ClaretUI/modules/LocalizationStrings.lua', {}).Strings
local language = 'en'
local env = setmetatable({}, {__index=_G})
env.ReUI = {
    UI={FloorLayouter=function(scale)
        return setmetatable({ScaleNumber=function(_, n) return math.floor(n * scale) end},
            {__call=function(_, c) return Layouter(c) end})
    end},
    Options={Mods={}, OptionValue=Option},
    ClaretCore={Localization={Text=function(key) return assert(strings[language][key], 'translation for ' .. key) end}},
}
local stubs = {
    ['/mods/ClaretCore/modules/Theme.lua']=theme,
    ['/lua/maui/group.lua']={Group=Control},
    ['/lua/maui/bitmap.lua']={Bitmap=Control},
    ['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return 1 end},
    ['/lua/ui/uiutil.lua']={CreateText=function(parent, text) local c=Control(parent); c:SetText(text); return c end},
    ['/lua/maui/slider.lua']={IntegerSlider=function(parent)
        local c=Control(parent)
        c._background, c._thumb=Control(c), Control(c)
        function c:SetValue(value) self.value=value end
        function c:GetValue() return self.value end
        return c
    end},
}
env.import = function(path) return stubs[path] or Load(path, setmetatable({}, {__index=env})) end
Load('/mods/ClaretUI/Options.lua', env)
Load('/mods/ClaretUI/modules/UiSection.lua', env)

local function Label(control, text)
    if control.destroyed then return end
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
    'ACU Health', 'Selection Info',
    'Reveal Positions', 'Better Minimap', 'All Rings',
    'Mex', 'Upgrades', 'Engineers', 'Idle units',
    'InfoShare', 'Notifications',
}
local rows = {}
for i, title in ipairs(orderedTitles) do
    local row = assert(Label(host, title), 'direct navigation row: ' .. title).parent
    assert(row.HandleEvent and row.width == collapsedWidth, 'full-width button: ' .. title)
    if i > 1 then
        assert(row.parent == rows[1].parent and row.y > rows[i - 1].y, 'all feature buttons share one ordered column')
    end
    rows[i] = row
end
local list = rows[1].parent
local icons = {}
local dividers = {}
for _, item in ipairs(list.children) do
    if item.texture then table.insert(icons, item) end
    if item.fill == theme.Colors.border then table.insert(dividers, item) end
end
assert(#icons == 4 and #dividers == 8 and #list.children == 27, 'eleven buttons and four headings with icons and dividers')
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
    local first = ({1, 3, 6, 10})[i]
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
assert(rows[11].y + rows[11].height == collapsedHeight, 'navigation height includes every row and group gap')

local health, mex, upgrades, engineers, acu = rows[1], rows[6], rows[7], rows[8], rows[9]
Click(mex)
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
assert(not list.destroyed and Label(host, 'Idle engineers only'), 'switching keeps the navigation visible')
Click(acu)
local idle = assert(Label(host, 'Factories'), 'idle factory switch')
local idleDescription = assert(Label(host, 'Shows the idle indicator.'), 'idle description in English')
local idleScale = assert(Label(host, 'Indicator scale'), 'idle scale label')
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
    and Label(host, 'Заводы') == idle and Label(host, 'Отображает индикатор бездействия.') == idleDescription
    and Label(host, 'Масштаб индикатора') == idleScale,
    'open navigation and detail relocalize in place')
Click(health)
assert(idle.destroyed and not next(options.idleBuildings.listeners) and not next(options.idleFactories.listeners)
    and next(options.acuHealth.listeners),
    'ACU Health opens the existing panel settings and unmounts all idle switches')
Click(health)
assert(size[1] == collapsedWidth and size[2] == collapsedHeight and not next(options.acuHealth.listeners)
    and Label(host, 'Бездействие').parent == acu, 'clicking the active row collapses only the details')

Click(rows[10])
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
    'Общее для списка и карты', 'Показать предпросмотр', 'Какие работы показывать', 'Показывать мои работы',
    'Показывать улучшения своих HQ', 'Панель списка', 'Показывать список работ', 'Прозрачность фона окна',
    'Подписи и значки на карте', 'Подписи над объектами', 'Значки эксперименталок', 'Показывать зарядку ракет',
})
local mapHeading = InfoShareRow('Подписи и значки на карте')
local divider = mapHeading.children[2]
assert(mapHeading.passive and divider.passive and divider.fill == theme.Colors.border and divider.Height.value == 1,
    'Detail groups retain their passive, pixel-safe divider')
assert(size[3].right > closedHeight and next(options.infoShareHq.listeners), 'Expanding filters grows the detail pane')
language = 'en'
editor.OnLanguageChanged()
assert(InfoShareRow('Map labels and icons') == mapHeading, 'InfoShare detail headings relocalize in place')
Click(InfoShareRow('Which work to show'))
assert(size[3].right == closedHeight and not next(options.infoShareHq.listeners), 'Collapsing filters restores the compact pane')
assert(writes == 0, 'mounting, navigating and relocalizing never write settings')
print('PASS: direct navigation, grouped InfoShare settings, localized headings, and cleanup')
