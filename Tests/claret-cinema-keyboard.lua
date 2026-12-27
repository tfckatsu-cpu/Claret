table.getn = table.getn or function(value) return #value end
local root = '../mods/ClaretCinema/'
local function Load(name, env)
    return assert(loadfile(root .. name, 't', setmetatable(env or {}, {__index = _G})))
end

local layout = {}
Load('modules/KeyboardLayout.lua', layout)()
local strings = {}
Load('modules/Localization.lua', strings)()
local commands = {}
Load('modules/Commands.lua', commands)()
local section
local language = 'en'
local locale = {
    Register = function(namespace, value) return namespace == 'cinema' and value == strings.Strings end,
    Text = function(key, value)
        local text = assert(strings.Strings[language][key], 'missing Cinema label: ' .. key)
        return value and string.format(text, value) or text
    end,
    Fold = string.lower,
    Matches = function(key, query) return string.find(string.lower(strings.Strings.en[key]), string.lower(query), 1, true) ~= nil end,
    Subscribe = function() end,
    Unsubscribe = function() end,
}
local core = {
    RegisterSettingsSection = function(value) section = value; return true end,
    Localization = locale,
}

local controls, escape, fields, sliders, focus = {}, {}, {}, {}, nil
local function Lazy(read)
    return setmetatable({Set = function(self, anchor) self.anchor = anchor end}, {
        __call = function(self) return self.anchor and self.anchor() or read() end,
    })
end
local function Control(parent, label)
    local c = {parent = parent, label = label, children = {}}
    if parent then table.insert(parent.children, c) end
    table.insert(controls, c)
    function c:SetText(text) self.label = text end
    function c:GetText() return self.label or '' end
    function c:Show() self.hidden = false end
    function c:Hide() self.hidden = true end
    function c:SetHidden(hidden) self.hidden = hidden end
    function c:GetStringAdvance(text) return string.len(text) * 6 end
    function c:Destroy()
        if self.destroyed then return end
        self.destroyed = true
        for _, child in ipairs(self.children) do child:Destroy() end
        if self.OnDestroy then self:OnDestroy() end
    end
    function c:OnDestroy() end
    function c:SetColor() end
    function c:SetTexture(texture) self.texture = texture end
    function c:SetAlpha(value) self.alpha = value end
    function c:DisableHitTest() self.hitTestDisabled = true end
    function c:AcquireKeyboardFocus(block)
        assert(block, 'shortcut capture blocks engine KeyDown')
        local previous = focus
        focus = self
        if previous and previous.OnLoseKeyboardFocus then previous:OnLoseKeyboardFocus() end
    end
    function c:AcquireFocus() self:AcquireKeyboardFocus(true) end
    function c:AbandonKeyboardFocus()
        if focus == self then focus = nil end
    end
    function c:SetNeedsFrameUpdate(value) self.needsFrame = value end
    function c:GetRootFrame() return self end
    c.Width = Lazy(function() return c.layoutWidth and math.floor(c.layoutWidth * c.scale)
        or c.label and string.len(c.label) * 6 or 1920 end)
    c.Height = Lazy(function() return c.layoutHeight and math.floor(c.layoutHeight * c.scale) or 1080 end)
    function c:Right() return c.Left() + c.Width() end
    function c:Bottom() return c.Top() + c.Height() end
    c.Left = Lazy(function() return 0 end)
    c.Top = Lazy(function() return 0 end)
    c.Depth = Lazy(function() return 0 end)
    return c
end
local screen = Control()
local function Find(text)
    for index = table.getn(controls), 1, -1 do
        local c = controls[index]
        if c.label == text then
            local ancestor = c
            while ancestor and not ancestor.destroyed and not ancestor.hidden do ancestor = ancestor.parent end
            if not ancestor then return c end
        end
    end
end
local function Click(text, right)
    local label = assert(Find(text), 'expected visible label: ' .. text)
    assert(label.parent.HandleEvent, 'expected interactive control: ' .. text)
    label.parent:HandleEvent({Type = 'ButtonPress', Modifiers = {Right = right}})
end

local function layoutFor(control)
    return setmetatable({}, {__index = function(self, name)
        return function(_, owner, x, y)
            if name == 'AtLeftTopIn' then control.layoutX, control.layoutY = x, y end
            if name == 'AtLeftCenterIn' then control.layoutX, control.centerYIn = x, owner end
            if name == 'AtCenterIn' then control.centerYIn, control.centerXIn = owner, owner end
            if name == 'Width' then control.layoutWidth = owner end
            if name == 'Height' then control.layoutHeight = owner end
            return self
        end
    end})
end
local function FloorLayouter(scale)
    return setmetatable({ScaleNumber = function(_, value) return math.floor(value * scale) end}, {
        __call = function(_, control)
            control.scale = scale
            return layoutFor(control)
        end,
    })
end
local afterUI
local animations = false
local reui = {
    ClaretCore = core, Require = function() end, UI = {FloorLayouter = FloorLayouter},
    Core = {OnPostCreateUI = function(callback) afterUI = callback end},
}
local active, hud, changed, toggle, debugChord = false, 'H', nil, 'Ctrl-Alt-F9', 'Shift-D'
local dockSettings = {side = 'left', locked = true, scale = 100}
local dockListeners, dockWrites, rejectDock, highlights = {}, 0, false, 0
local function GetDock()
    return {side = dockSettings.side, locked = dockSettings.locked, scale = dockSettings.scale, y = dockSettings.y}
end
local function SetDock(value)
    dockWrites = dockWrites + 1
    if rejectDock then return false, 'cinema.dock_save_failed' end
    dockSettings = value
    for _, callback in pairs(dockListeners) do callback() end
    return true
end
local choices = {}
for _, choice in ipairs(commands.Choices) do table.insert(choices, choice) end
table.insert(choices, {id = 'faf:debug_bones', label = 'cinema.bone_names', reason = 'cinema.needs_local_view', group = 'debug'})
table.insert(choices, {id = 'faf:pause', name = 'Pause game', group = 'replay'})
-- Leave enough entries to scroll the first command off a twelve-row viewport.
for index = 1, 18 do
    table.insert(choices, {id = 'faf:camera' .. index, name = 'Camera test ' .. index, group = 'camera'})
end
local runtime = {
    GetState = function() return active, toggle end,
    GetChoices = function() return choices end,
    CanCast = function() return false end,
    Reservation = function(key, forSwitch)
        if key == 'Enter' and forSwitch then return 'cinema.enter_switch_reserved' end
        if key == 'Ctrl-M' then return 'cinema.menu_reserved' end
    end,
    GetAssignment = function(key)
        if key == toggle then return 'mode' end
        if key == hud then return 'hud' end
        if key == debugChord then return 'faf:debug_bones' end
    end,
    GetNormalAction = function(chord)
        if chord == 'Ctrl-G' then return 'stock order', true end
        if chord == 'Enter' then return nil, true, 'cinema.native_chat' end
    end,
    GetChord = function(id)
        if id == 'mode' then return toggle end
        if id == 'hud' and hud ~= '' then return hud end
        if id == 'faf:debug_bones' then return debugChord end
    end,
    Toggle = function() active = not active; changed(); return true end,
    Assign = function(id, key)
        if key == 'Ctrl-M' then return false, 'cinema.menu_reserved' end
        if id ~= 'mode' and key == toggle then return false, 'cinema.reserved' end
        if id == 'mode' then toggle = key
        elseif id == 'faf:debug_bones' then debugChord = key ~= '' and key or nil
        else hud = key end
        changed()
        return true
    end,
    Clear = function(key)
        if key == hud then hud = ''
        elseif key == debugChord then debugChord = nil
        else error('unexpected clear: ' .. key) end
        changed()
        return true
    end,
    Subscribe = function(owner, callback) changed = callback end,
    Unsubscribe = function() changed = nil end,
    GetDockSettings = GetDock, SetDockSettings = SetDock,
    HighlightDock = function(once)
        assert(not once, 'manual highlighting must work after the introduction')
        highlights = highlights + 1
        return true
    end,
    SubscribeDock = function(owner, callback) dockListeners[owner] = callback end,
    UnsubscribeDock = function(owner) dockListeners[owner] = nil end,
}
local directorSpecs = {}
Load('modules/Director.lua', directorSpecs)()
local captured = {}
local motionListener
local drawerChanged
local drawerAuto = false
local curveFirst, curveSecond, curvePreset = 0, 1, 'smooth'
local postedDrag
local drawerChord, drawerBlocked = 'Ctrl-G', false
local tooltip, waypoints
waypoints = 0
local demoCamera = {SaveSettings = function() return {Focus = {x = 1, y = 2, z = 3}, Zoom = 45} end}
local drawerRuntime = {
    CanCast = runtime.CanCast,
    GetState = runtime.GetState,
    GetAutoHideHud = function() return drawerAuto end,
    GetCommandChanged = function() return false end,
    SetAutoHideHud = function(value) drawerAuto = value; drawerChanged(); return true end,
    GetChord = function(id) if id == 'move_origin' then return drawerChord, drawerBlocked end end,
    Toggle = function() return true end,
    RunDrawer = function(id)
        if id == 'move_origin' then captured.moveorigin = true; waypoints = 1; drawerChanged('pose', true, 1) end
        if id == 'move_append' then waypoints = waypoints + 1; drawerChanged('pose', true, waypoints) end
        return true
    end,
    Subscribe = function(owner, callback) drawerChanged = callback end,
    Unsubscribe = function() drawerChanged = nil end,
    GetDockSettings = GetDock, SetDockSettings = SetDock,
    SubscribeDock = runtime.SubscribeDock, UnsubscribeDock = runtime.UnsubscribeDock,
}
local drawerDirector = {
    GetCurve = function() return curveFirst, curveSecond, curvePreset end,
    SetCurve = function(a, b) curveFirst, curveSecond, curvePreset = a, b, 'custom'; return true end,
    SetCurvePreset = function(id)
        local values = directorSpecs.CurvePresets[id]
        curveFirst, curveSecond, curvePreset = values[1], values[2], id
        return true
    end,
    GetVisual = function(id)
        for _, spec in ipairs(directorSpecs.Visual) do if spec.id == id then return spec.initial end end
    end,
    Get = function(tab, id)
        if captured[tab .. id] then return demoCamera:SaveSettings() end
        for _, spec in ipairs(directorSpecs.Motion[tab]) do if spec.id == id then return spec.initial end end
    end,
    Capture = function(tab, id) captured[tab .. id] = true; return true end,
    LastPoint = function() return waypoints end,
    Point = function(i) if i > 0 and i <= waypoints then return demoCamera:SaveSettings() end end,
    RemovePoint = function() waypoints = waypoints - 1; return true end,
    InsertAfter = function() waypoints = waypoints + 1; return true end,
    IsWaiting = function() return false end,
    Listen = function(callback) motionListener = callback end,
    Play = function() return true end,
}
local profile = {}
local stubs = {
    ['/lua/user/prefs.lua'] = {
        GetFromCurrentProfile = function(key) return profile[key] end,
        SetToCurrentProfile = function(key, value) profile[key] = value end,
    },
    ['/mods/ClaretCinema/modules/Runtime.lua'] = runtime,
    ['/mods/ClaretCinema/modules/KeyboardLayout.lua'] = layout,
    ['/mods/ClaretCinema/modules/Localization.lua'] = strings,
    ['/mods/ClaretCinema/modules/Commands.lua'] = commands,
    ['/mods/ClaretCinema/modules/Director.lua'] = directorSpecs,
    ['/mods/ClaretCore/modules/Theme.lua'] = {
        Colors = setmetatable({}, {__index = function(self, field) return field end}),
        Metrics = {buttonText = 15, title = 22, heading = 18, secondaryText = 14, text = 16, label = 13,
            buttonHeight = 36, rowHeight = 40, panelGap = 16, padding = 24, caption = 12,
            coreRowHeight = 40, coreRowStep = 48, coreControlButtonHeight = 32},
        Fonts = {body = 'b', heading = 'h'},
        AnimateCentered = function(box, overlay, layout) layout(box):AtCenterIn(overlay) end,
        Outline = function() return function() end, function() end end,
        RoundedPanel = function(control, layout, width, height, fill, border)
            assert(fill and border, 'supply the shared palette to RoundedPanel')
            control:SetSolidColor(fill)
            return function(w, h) control.panelHeight = h end
        end,
        SettingsSwitch = function(row, _, w, h)
            row.switchWidth, row.switchHeight = w, h
            return function(on) row.switchOn = on end
        end,
    },
    ['/lua/maui/group.lua'] = {Group = Control},
    ['/lua/maui/edit.lua'] = {Edit = function(parent)
        local edit = Control(parent)
        table.insert(fields, edit)
        return edit
    end},
    ['/lua/maui/bitmap.lua'] = {Bitmap = function(parent, texture)
        local bitmap = Control(parent)
        bitmap.texture = texture
        function bitmap:SetSolidColor(color) self.color = color end
        return bitmap
    end},
    ['/lua/maui/dragger.lua'] = {Dragger = function() return Control() end},
    ['/lua/maui/slider.lua'] = {IntegerSlider = function(parent, vertical, start, finish, indent, thumb, over, down)
        assert(thumb and over and down, 'supply drawer-specific slider artwork for all three states')
        local c = Control(parent)
        c.Width = Lazy(function() return c.layoutWidth end)
        c.Left = Lazy(function() return c.layoutX end)
        c.Right = Lazy(function() return c.Left() + c.Width() end)
        c._background = Control(c)
        c._thumb = Control(c)
        c._thumb.Width = Lazy(function() return c._thumb.layoutWidth end)
        function c._thumb:HandleEvent() return true end
        function c._background:SetSolidColor() end
        function c._background:HandleEvent(event)
            c:SetValue(c:CalculateValueFromMouse(event.MouseX, event.MouseY))
            c:OnValueSet(c:GetValue())
        end
        function c:CalculateValueFromMouse(x)
            return start + (x - self:Left()) * (finish - start) / (self:Width() - self._thumb:Width())
        end
        function c:SetValue(value)
            self.value = math.floor(math.max(start, math.min(finish, value)) / indent) * indent
            if self.OnValueChanged then self:OnValueChanged(self.value) end
        end
        function c:GetValue() return self.value end
        table.insert(sliders, c)
        return c
    end},
    ['/lua/ui/uiutil.lua'] = {
        CreateText = Control, SetupEditStd = function() end, SkinnableFile = function(path) return path end,
        CreateVertScrollbarFor = function(list) return Control(list) end,
        GetAnimationPrefs = function() return animations end,
    },
    ['/lua/ui/game/tooltip.lua'] = {
        CreateMouseoverDisplay = function(control, display) tooltip = display.text end,
        DestroyMouseoverDisplay = function() tooltip = nil end,
    },
    ['/lua/maui/layouthelpers.lua'] = {GetPixelScaleFactor = function() return 1 end},
    ['/lua/keymap/keymapper.lua'] = {
        GetKeyCodeLookup = function()
            return {[17] = 'Ctrl', [27] = 'Esc', [71] = 'G', [74] = 'J', [77] = 'M'}
        end,
    },
    ['/lua/ui/dialogs/eschandler.lua'] = {
        PushEscapeHandler = function(callback) table.insert(escape, callback) end,
        PopEscapeHandler = function() table.remove(escape) end,
        HandleEsc = function() escape[table.getn(escape)]() end,
    },
}
local function Import(path) return assert(stubs[path], 'unexpected import: ' .. path) end
local palette = setmetatable({import = Import, SavePreferences = function() end}, {__index = _G})
assert(loadfile(root .. 'modules/KeyboardPalette.lua', 't', palette))()
stubs['/mods/ClaretCinema/modules/KeyboardPalette.lua'] = palette
local editor = {ReUI = reui, import = Import, IsKeyDown = function() return false end,
    GetFrame = function() return screen end}
local styledSlider = {import = Import}
Load('modules/Slider.lua', styledSlider)()
stubs['/mods/ClaretCinema/modules/Slider.lua'] = styledSlider
local dockEditor = {ReUI = reui, import = Import}
Load('modules/DockSettings.lua', dockEditor)()
stubs['/mods/ClaretCinema/modules/DockSettings.lua'] = dockEditor
assert(loadfile(root .. 'modules/KeyboardEditor.lua', 't', setmetatable(editor, {
    __index = function(_, key)
        local value = _G[key]
        if value == nil then error('missing strict FAF global ' .. key) end
        return value
    end,
})))()
stubs['/mods/ClaretCinema/modules/KeyboardEditor.lua'] = editor
local picker = {import = Import}
Load('modules/ActionPicker.lua', picker)()
stubs['/mods/ClaretCinema/modules/ActionPicker.lua'] = picker
local main = {ReUI = reui, import = Import, LOG = function() end}
Load('Main.lua', main)()
main.Main(false)
assert(section and section.id == 'cinema', 'replace the Cinema placeholder through the public Core API')
assert(type(afterUI) == 'function', 'defer mounting the drawer until FAF has built its game UI')
local height, width
local page = section.inline(Control(), {scale = 1, setSize = function(w, h) width, height = w, h end})
assert(not changed, 'defer keyboard construction until Core shows its host')
page:AfterParentShow()
local function T(key, value) return locale.Text('cinema.' .. key, value) end
local function Row(id, prior)
    return T(id) .. (prior and '   ·   ' .. T('pick_rebind', prior) or '')
end
local settings = assert(Find('Drawer button')).parent
assert(width == 1014 and height <= 984 and Find('Show NumPad') and Find('Lock position')
    and not Find('● Shortcuts') and not Find('Cinema controls') and dockWrites == 0,
    'show both the keyboard and drawer settings immediately without writing the profile')
local function MoveKeyboard(x, y)
    page.Left:Set(function() return x + 24 end)
    page.Top:Set(function() return y + 100 end)
end
MoveKeyboard(440, 12)
assert(settings.Width() <= 376 and settings.Height() <= 236 and settings.Left() > page.Right() + 24
    and settings:Right() <= screen:Right() and settings.Top() == 12,
    'fit the compact window beside the top of the keyboard shell')
MoveKeyboard(840, 412)
assert(settings:Bottom() < 412 and settings.Top() >= 0 and settings:Right() <= screen:Right(),
    'move above the keyboard when dragged to the bottom right')
MoveKeyboard(840, 12)
assert(settings.Top() > page:Bottom() + 24 and settings:Bottom() <= screen:Bottom(),
    'use the space below the keyboard near the right screen edge')
Click('Color by command')
assert(profile.ClaretCinemaKeyboardColors and palette.Read(), 'save and re-read the color option')
Click('Show NumPad')
assert(Find('Num7') and Find('Hide NumPad') and Find('Drawer button').parent == settings
    and settings.Left() > page.Left() + 224 and settings:Right() <= page:Right()
    and settings.Top() >= page.Top() + Find('Num').parent.layoutY
    and settings:Bottom() <= page:Bottom() - 56,
    'use the empty area beside the number pad when no outside edge fits')
Click('Hide NumPad')
assert(not Find('Num7') and settings.Top() > page:Bottom() + 24, 'collapse the number pad')
MoveKeyboard(440, 12)
Click('Ctrl')
Click('J')
assert(Find(T('assigned', T('unassigned'))) and height == 920 and not Find('Drawer button'),
    'hide the side window while the chord picker is modal')
Click(Row('hud', 'H'))
assert(hud == 'Ctrl-J' and not focus and not Find('Cinema controls') and Find('Drawer button').parent == settings,
    'assign from the grid and restore the same settings window')
Click('J', true)
assert(hud == '', 'right click clears the Cinema assignment on a modified key')
Click('Ctrl')
Click('H')
Click(T('hud'))
assert(hud == 'H' and not focus, 'assign the cleared HUD command again')
language = 'ru'
page:OnLanguageChanged()
assert(Find('Показать NumPad') and Find('Кнопка шторки') and Find('Сторона'),
    'localize the keyboard and side window together')
Click('Подсветить')
assert(highlights == 1 and dockWrites == 0 and Find('Показать NumPad'),
    'manually locate the drawer without changing its settings or leaving the keyboard')
for _, label in ipairs(controls) do
    if label.label then assert(utf8.len(label.label), 'keep Russian labels valid UTF-8') end
end
language = 'en'
page:OnLanguageChanged()
assert(Find('Drawer button').parent == settings and dockWrites == 0, 'language changes reuse the dock settings')
local lock = assert(Find('Lock position'))
local value = assert(Find('100%'))
local right = assert(Find('Right')).parent
local scaleSlider = assert(sliders[1])
assert(lock.hitTestDisabled and not lock.parent.hitTestDisabled and lock.centerYIn == lock.parent
    and lock.parent.switchWidth == lock.parent.layoutWidth and lock.parent.switchHeight == lock.parent.layoutHeight
    and lock.parent.layoutX + lock.parent.layoutWidth < settings.Width(),
    'use the full centered lock row as the shared toggle hit area')
assert(scaleSlider.parent == value.parent and value.Left() + value.Width() == scaleSlider:Right()
    and scaleSlider:Right() == right.layoutX + right.layoutWidth
    and scaleSlider.layoutY + scaleSlider.layoutHeight <= scaleSlider.parent.layoutHeight
    and not Find('−') and not Find('+'),
    'place the slider and right-aligned percentage entirely inside the size row')
Click('Lock position', true)
assert(dockSettings.locked and dockWrites == 0, 'right-click does not change the lock')
Click('Lock position')
assert(not dockSettings.locked and not lock.parent.switchOn, 'click the row label to toggle the lock')
Click('Lock position')
assert(dockSettings.locked and lock.parent.switchOn, 'click again to restore the saved lock')
Click('Right')
assert(dockSettings.side == 'right' and Find('● Right'), 'show the selected dock side without relying on color')
local before = dockWrites
Click('● Right')
assert(dockWrites == before, 'do not write unchanged settings')
Click('Left')
local trackStart = scaleSlider:Left() + scaleSlider._thumb:Width() / 2
local travel = scaleSlider:Width() - scaleSlider._thumb:Width()
local function ClickTrack(percent)
    scaleSlider._background:HandleEvent({Type = 'ButtonPress', MouseX = trackStart + travel * (percent - 50) / 150})
end
local function Scrub(x, y)
    scaleSlider:SetValue(scaleSlider:CalculateValueFromMouse(x, y))
end
local function EndScrub()
    scaleSlider:OnValueSet(scaleSlider:GetValue())
    scaleSlider:OnEndChange()
end
local grab = trackStart + travel / 3
scaleSlider._thumb:HandleEvent({Type = 'ButtonPress', MouseX = grab})
Scrub(grab + travel * 11 / 150, 0)
assert(Find('110%') and dockSettings.scale == 100 and dockWrites == before + 1,
    'preview the rounded percentage without saving while dragging')
EndScrub()
assert(dockSettings.side == 'left' and dockSettings.scale == 110 and Find('110%'),
    'commit the dock scale independently on release')
ClickTrack(50)
ClickTrack(50)
assert(dockSettings.scale == 50 and dockWrites == before + 3, 'reach 50% without writing it twice')
ClickTrack(200)
assert(dockSettings.scale == 200 and dockWrites == before + 4, 'reach 200% at the other end')
rejectDock = true
ClickTrack(190)
assert(Find('200%') and scaleSlider:GetValue() == 200 and Find('Could not save button settings.'),
    'restore both the saved percentage and thumb position if saving fails')
rejectDock = false
ClickTrack(104)
assert(Find('100%') and not Find('Could not save button settings.'), 'round a track click and clear the error on success')
SetDock({side = 'left', locked = true, scale = 103})
local savedWrites = dockWrites
scaleSlider._thumb:HandleEvent({Type = 'ButtonPress', MouseX = grab})
Scrub(grab, 15)
EndScrub()
assert(Find('103%') and dockSettings.scale == 103 and dockWrites == savedWrites,
    'preserve an existing off-grid scale when the thumb is grabbed without horizontal motion')
ClickTrack(100)
language = 'ru'
page:OnLanguageChanged()
assert(Find('Кнопка шторки') and Find('Закрепить положение') and Find('● Слева') and Find('100%'),
    'localize dock controls without losing their current state')
language = 'en'
page:OnLanguageChanged()
local function Mode() return T(active and 'mode_on' or 'mode_off') .. ' · ' .. toggle end
assert(width == 1014 and height <= 984 and Find(Mode()), 'fit the inline keyboard')
escape[1] = function() assert(not page.CanLeave(), 'the shell consumes Escape while the picker is open') end
Click('Enter')
assert(Find(T('normal',T('native_chat'))), 'show implicit stock chat even without an explicit key-map action')
local blockedSwitch = T('toggle') .. '   ·   ' .. T('enter_switch_reserved')
Click(blockedSwitch)
assert(toggle=='Ctrl-Alt-F9' and Find(blockedSwitch), 'disable only the global switch row for main Enter')
assert(Find(Row('hud','H')), 'offer isolated Cinema-only actions on main Enter')
Click('Close')
Click('Ctrl')
assert(page.CanLeave() and hud == 'H' and toggle == 'Ctrl-Alt-F9', 'a bare modifier never saves a chord')
Click('M')
assert(Find(T('menu_reserved')) and not Find('Cinema controls'), 'preserve the Claret menu chord')
Click('G')
assert(Find(T('normal', 'stock order')), 'show a normal binding before changing the Cinema layout')
local field = fields[#fields]
field.parent:HandleEvent({Type='ButtonPress', Modifiers={Left=true}})
assert(focus == field)
field:OnEscPressed()
assert(not focus and escape[1] and page.CanLeave(), 'close search without changing the shell Escape handler')
Click('G')
Click(Row('hud', 'H'))
assert(hud == 'Ctrl-G' and not focus, 'save a Cinema chord in the alternate layout')
Click('Ctrl')
Click('Shift')
Click('D')
Click('FAF')
assert(Find('Pause game'), 'offer game controls without a replay-only warning')
local firstCamera = assert(Find('Camera test 1'))
firstCamera.parent.parent:ScrollPages('Vert', 1)
assert(Find('Camera test 18') and not Find('Camera test 1'), 'scroll native actions within the panel')
Click('Debug')
local unavailable = 'Show bone names   ·   ' .. T('needs_local_view')
Click('● ' .. unavailable)
assert(debugChord == 'Shift-D' and Find('● ' .. unavailable), 'block unavailable actions while showing the reason')
Click('Clear')
assert(not debugChord, 'allow clearing the saved chord of an unavailable action')
Click('Cinema')
Click('Motion')
field = fields[#fields]
field:OnTextChanged('bone')
assert(Find(unavailable) and not Find('Flight: play'), 'search across groups')
field:OnTextChanged('spin')
assert(Find('Spin: play') and not Find(unavailable), 'find motion actions')
Click('Close')
Click('Shift')
Click('Ctrl')
Click('J')
Click(Row('toggle', 'Ctrl-Alt-F9'))
assert(toggle == 'Ctrl-J' and Find(Mode()), 'rebind the switch itself')
Click(Mode())
assert(active and Find(Mode()), 'refresh the mode after toggling')
Click('J')
assert(Find(T('turn_off_to_edit')) and not Find(T('auto')), 'an active switch cannot be cleared')
Click(Row('hud', 'Ctrl-G'))
assert(Find(T('reserved')) and hud == 'Ctrl-G' and toggle == 'Ctrl-J' and active,
    'the active mode switch cannot be reassigned to a Cinema action')
Click('Close')
Click('Ctrl')
Click('Mouse 4')
Click(Row('hud', 'Ctrl-G'))
assert(hud == 'XButton1', 'bind a mouse side button while Cinema is on')
Click('Mouse 4')
Click('Clear')
assert(hud == '' and toggle == 'Ctrl-J', 'clear only the Cinema chord')
Click('Close')
Click(Mode())
Click('H')
field = fields[#fields]
field:AcquireFocus()
local nested = Control()
nested:AcquireKeyboardFocus(true)
escape[1]()
assert(focus == nested, 'closing the picker leaves a nested dialog in focus')
nested:AbandonKeyboardFocus()
Click('H')
fields[#fields]:AcquireFocus()
page:BeforeParentHide()
assert(not focus and page.CanLeave(), 'hiding the host releases picker focus')
Click('H')
fields[#fields]:AcquireFocus()
page:Destroy()
assert(not changed and not focus and escape[1] and settings.destroyed and not next(dockListeners),
    'destroying the editor releases focus and both keyboard and dock subscriptions')

for _, size in ipairs({{1920, 1080, 0.75}, {1920, 1080, 1056 / 1110}, {2560, 1440, 1.25}, {3840, 2160, 1.5}}) do
    local w, h, scale = size[1], size[2], size[3]
    screen.Width:Set(function() return w end)
    screen.Height:Set(function() return h end)
    local keyboard = section.inline(Control(), {scale = scale, setSize = function() end})
    local x = math.floor((w - 1392 * scale) / 2) + math.floor(264 * scale)
    local y = math.floor((h - 1110 * scale) / 2)
    keyboard.Left:Set(function() return x + math.floor(24 * scale) end)
    keyboard.Top:Set(function() return y + math.floor(100 * scale) end)
    keyboard:AfterParentShow()
    local panel = assert(Find('Drawer button')).parent
    assert(panel.Top() == y and panel.Left() > keyboard:Right() + math.floor(24 * scale)
        and panel:Right() <= w and panel:Bottom() <= h,
        'keep the drawer settings on the right at menu scale ' .. tostring(scale))
    keyboard:Destroy()
end

local drawer = {ReUI = reui, import = Import, WARN = function(message) error(message) end,
    PostDragger = function(root, key, drag) postedDrag = drag end}
Load('modules/Drawer.lua', drawer)()
for _, scale in ipairs({0.75, 1, 1.5}) do
    local top, height = drawer.PixelSpan(7, 12, 108, scale)
    assert(top + height - 1 == math.floor(7 + 108 * scale),
        'vertical axis reaches the horizontal baseline at fractional scale')
    local previousEnd
    for i = 0, 127 do
        local left, width = drawer.PixelSpan(7, 12 + 376 * i / 128, 12 + 376 * (i + 1) / 128, scale)
        assert(width >= 1 and (not previousEnd or left <= previousEnd + 1),
            'curve segment rectangles remain joined at fractional UI scales')
        previousEnd = left + width - 1
    end
end
local edge = drawer.Create(Control(), drawerDirector, drawerRuntime)
local function Dock(owner)
    for _, control in ipairs(controls) do
        if control.parent == owner and control.HandleEvent and control.layoutWidth == 8 then return control end
    end
end
local function CheckTabIndicator(selected)
    local indicator
    for _, name in ipairs({'Home', 'Flight', 'Pan', 'Spin'}) do
        local tab = assert(Find(name)).parent
        for _, item in ipairs(controls) do
            if item.parent == tab and item.color == 'accentText' and not item.destroyed then
                assert(name == selected and not indicator and not item.hidden,
                    'only the active Cinema tab may have a live underline')
                indicator = item
            end
        end
    end
    return assert(indicator, 'the active Cinema tab has an underline')
end

local dock = Dock(edge)
assert(dock and dock.alpha < 1 and not Find('Near field of view'), 'start with a translucent narrow edge strip')
dock:HandleEvent({Type = 'MouseEnter'})
assert(tooltip == 'Open Cinema drawer', 'explain the icon until it is clicked')
dock:HandleEvent({Type = 'ButtonPress'})
assert(not tooltip and Find('Home') and not Find('Preview') and Find('Near field of view'),
    'open directly on Home')
local homeIndicator = CheckTabIndicator('Home')
assert(not Find('Quick') and not Find('Follow unit') and not Find('Cheat menu') and not Find('Hide HUD') and not Find('Stop'),
    'the former Quick commands have no buttons in the drawer')
Click('Home')
assert(CheckTabIndicator('Home') == homeIndicator, 'pressing the active tab keeps its underline')
assert(not tooltip and Find('Near field of view') and Find('Shadow resolution'),
    'retain the general camera and picture controls on their own tab')
assert(not Find('FAF easing') and not Find('Free camera override (Cinema)'),
    'leave both engine switches out of the drawer')
local dense = sliders[table.getn(sliders)]
dense.Width = Lazy(function() return 384 end)
dense._thumb.Width = Lazy(function() return 16 end)
dense._thumb:HandleEvent({Type = 'ButtonPress', MouseX = 88, MouseY = 12})
assert(dense:CalculateValueFromMouse(88, 12) == 924,
    'pressing and releasing the dense shadow slider without moving preserves its exact value')
assert(dense:CalculateValueFromMouse(88, 30) == 924,
    'vertical thumb motion does not change the slider value')
assert(dense:CalculateValueFromMouse(89, 30) == 935,
    'dragging the thumb right changes its value relative to the exact starting value')
dense:OnEndChange()
Click('Icons only')
assert(drawerAuto == 'icons', 'choose icons during flight')
Click('Hide all')
assert(drawerAuto == true, 'choose a clean frame')
drawerChanged('visibility', false)
assert(edge.hidden and not Find('Home'), 'hide the dock and drawer during filming')
drawerChanged('visibility', true)
local pane = assert(Find('Claret Cinema')).parent
local generalHeight = assert(pane.panelHeight)
Click('Flight')
assert(homeIndicator.destroyed, 'switching tabs destroys the previous underline')
local flightIndicator = CheckTabIndicator('Flight')
Click('Home')
assert(flightIndicator.destroyed and CheckTabIndicator('Home') ~= homeIndicator,
    'returning to a tab creates a fresh underline')
Click('Flight')
assert(Find('Set point A · Ctrl-G') and not Find('B') and Find('Base time per leg, s'), 'show only existing points')
local captureButton = assert(Find('Set point A · Ctrl-G')).parent
captureButton:HandleEvent({Type = 'MouseEnter'})
assert(tooltip == 'Set point A · Ctrl-G', 'show the full chord in the tooltip')
drawerChord, drawerBlocked = 'Ctrl-Shift-Alt-PrintScreen', true
drawerChanged('bindings')
assert(Find('Set point A · … !') and tooltip:find('Blocked by Claret menu', 1, true),
    'retain the blocked indicator and update an open tooltip')
drawerChord = nil
drawerChanged('bindings')
assert(not tooltip and Find('Set point A'), 'clearing a hovered binding dismisses its tooltip')
Click('Set point A')
assert(captured.moveorigin and Find('A   ·   XYZ 1 / 2 / 3   ·   Zoom 45.00'), 'show a newly captured pose')
Click('+ Add point')
Click('A')
Click('Insert')
assert(Find('C') and waypoints == 3 and Find('B   ·   XYZ 1 / 2 / 3   ·   Zoom 45.00'), 'select the new middle point')
Click('Remove')
assert(Find('Confirm') and waypoints == 3, 'require confirmation before removing the point')
Click('Confirm')
assert(waypoints == 2 and not Find('C'), 'remove the selected waypoint after confirmation')
Click('Edit curve')
assert(Find('Time → flight progress') and Find('Smooth') and Find('Linear'), 'show the flight curve and presets')
Click('Linear')
assert(curvePreset == 'linear', 'select a curve preset')
local movePage = assert(Find('Time → flight progress')).parent
local plot, handle, otherHandle
for _, item in ipairs(controls) do
    if item.parent == movePage and item.color == 'surface' then plot = item end
end
for _, item in ipairs(controls) do
    if item.texture == '/mods/ClaretCinema/textures/ui/thumb.png'
        and item.parent and item.parent.parent == plot then
        local candidate = item.parent
        if not handle then handle = candidate
        elseif candidate.layoutX < handle.layoutX then otherHandle, handle = handle, candidate
        else otherHandle = candidate end
    end
end
assert(handle and otherHandle and handle.layoutX < otherHandle.layoutX, 'show two independently positioned curve control points')
plot.Height = Lazy(function() return 120 end)
handle:HandleEvent({Type = 'ButtonPress', MouseY = 50, MouseX = 20, KeyCode = 1})
assert(postedDrag, 'capture a graph handle drag')
local startFirst = curveFirst
local startSecond = curveSecond
postedDrag:OnMove(20, 50)
assert(curveFirst == startFirst and curvePreset == 'linear', 'grabbing a handle does not jump or change preset')
postedDrag:OnMove(20, 40)
assert(curveFirst > startFirst and curveSecond == startSecond and curvePreset == 'custom',
    'left handle edits only the first control point')
local beforeRelease = curveFirst
postedDrag:OnRelease(20, 30)
assert(curveFirst > beforeRelease, 'apply the final pointer position on release')
local firstAfter = curveFirst
local beforeSecond = curveSecond
otherHandle:HandleEvent({Type = 'ButtonPress', MouseY = 50, MouseX = 20, KeyCode = 1})
postedDrag:OnMove(20, 40)
assert(curveFirst == firstAfter and curveSecond > beforeSecond, 'right handle edits only the second control point')
postedDrag:OnRelease(20, 35)
assert(curveFirst == firstAfter and curveSecond > beforeSecond, 'right handle release preserves the first point')
otherHandle:HandleEvent({Type = 'ButtonPress', MouseY = 50, MouseX = 20, KeyCode = 1})
postedDrag:OnMove(20, 1000)
assert(curveSecond == curveFirst, 'right control point clamps at the left control point')
postedDrag:OnRelease(20, 1000)
Click('Linear')
handle:HandleEvent({Type = 'ButtonPress', MouseY = 50, MouseX = 20, KeyCode = 1})
postedDrag:OnMove(20, -1000)
assert(curveFirst == curveSecond, 'left control point clamps at the right control point')
postedDrag:OnRelease(20, -1000)
handle:HandleEvent({Type = 'ButtonPress', MouseY = 50, MouseX = 20, KeyCode = 1})
local staleDrag = postedDrag
Click('Pan')
assert(pane.panelHeight < generalHeight, 'remove empty space below a shorter tab')
local savedCurve = curveFirst
assert(staleDrag.destroyed, 'switching tabs cancels the active curve drag')
staleDrag:OnMove(20, 10)
staleDrag:OnRelease(20, 10)
assert(curveFirst == savedCurve, 'stale drag callbacks cannot edit the curve after a tab switch')
assert(Find('Pan speed on X') and Find('Pan speed on Z') and Find('Duration, s'), 'show adjustable pan controls')
Click('Spin')
assert(Find('Rotation speed') and Find('Zoom speed') and not Find('Stop'), 'show spin settings without a Stop button')
local rate = assert(Find('0.1'), 'display the current rotation speed')
assert(rate.Left.anchor and rate.Left.anchor() > 300, 'anchor slider values on the right, independently from the caption')
dock:HandleEvent({Type = 'MouseExit'})
dock:HandleEvent({Type = 'MouseEnter'})
assert(tooltip == 'Close Cinema drawer', 'indicate that the camera button now folds the drawer')
dock:HandleEvent({Type = 'ButtonPress'})
assert(not Find('Rotation speed'), 'hide the full drawer when the camera button is clicked again')
dock:HandleEvent({Type = 'ButtonPress'})
assert(Find('Rotation speed'), 'reopen on the active tab')
CheckTabIndicator('Spin')
edge:Destroy()
assert(not motionListener, 'release the camera status callback on UI teardown')
animations = true
local animatedOwner = drawer.Create(Control(), drawerDirector, drawerRuntime)
local animatedDock = Dock(animatedOwner)
assert(animatedDock, 'create an animated Cinema dock')
animatedDock:HandleEvent({Type = 'ButtonPress'})
local animatedPane = assert(Find('Claret Cinema')).parent
assert(animatedPane.Left.anchor and animatedPane.Top.anchor and animatedPane.needsFrame,
    'anchor the animated drawer to the dock')
animatedPane:OnFrame(0.08)
assert(animatedPane.needsFrame, 'opening continues its transition')
animatedPane:OnFrame(0.08)
assert(not animatedPane.needsFrame, 'finish opening without frame updates')
animatedDock:HandleEvent({Type = 'ButtonPress'})
animatedPane:OnFrame(0.08)
assert(animatedPane.alpha == 0.5, 'closing fades like the shared menu')
animatedDock:HandleEvent({Type = 'ButtonPress'})
animatedPane:OnFrame(0.08)
assert(animatedPane.alpha == 1 and not animatedPane.hidden,
    'reopening during close restores opacity and the final position')
animatedDock:HandleEvent({Type = 'ButtonPress'})
animatedPane:OnFrame(0.16)
assert(animatedPane.hidden and animatedPane.alpha == 1 and not animatedPane.needsFrame,
    'completed closing hides the drawer and restores opacity for reopening')
animatedOwner:Destroy()
animations = false
dockSettings = {side = 'left', locked = false, scale = 100}
local dragFrame = Control()
dragFrame.Height:Set(function() return 1440 end)
local dragOwner = drawer.Create(dragFrame, drawerDirector, drawerRuntime)
local dragDock = Dock(dragOwner)
dragDock.Height:Set(function() return 40 end)
dragDock.Width:Set(function() return 8 end)
dragDock:HandleEvent({Type = 'ButtonPress', MouseX = 0, MouseY = 160, KeyCode = 1})
local drag = postedDrag
drag:OnMove(0, 360)
drag:OnRelease(0, 360)
assert(dockSettings.y and dockSettings.y > 0 and not Find('Near field of view'),
    'dragging saves the vertical position without opening the drawer')
dragDock:HandleEvent({Type = 'ButtonPress', MouseX = 0, MouseY = 360, KeyCode = 1})
drag = postedDrag
drag:OnRelease(0, 360)
assert(Find('Home'), 'an unlocked click opens the drawer on release')
dragDock:HandleEvent({Type = 'ButtonPress', MouseX = 0, MouseY = 360, KeyCode = 1})
drag = postedDrag
local beforeReturn = dockSettings.y
drag:OnMove(0, 400)
drag:OnRelease(0, 360)
assert(Find('Home') and dockSettings.y == beforeReturn,
    'a drag back to the origin never becomes a click or rewrites position')
SetDock({side = 'left', locked = false, scale = 100, y = 177 / 1400})
local beforePixelReturn = dockSettings
assert(dragDock.Top() == 177, 'restore the 177 pixel position over 1400 pixels of travel')
dragDock:HandleEvent({Type = 'ButtonPress', MouseX = 0, MouseY = 177, KeyCode = 1})
drag = postedDrag
drag:OnMove(0, 220)
drag:OnRelease(0, 177)
assert(dockSettings == beforePixelReturn and dragDock.Top() == 177,
    'round-trip drag does not write or shift the saved pixel')
SetDock({side = 'right', locked = true, scale = 100, y = dockSettings.y})
dragDock:HandleEvent({Type = 'ButtonPress'})
assert(not Find('Home'), 'locking position does not block clicking')
dragOwner:Destroy()
print('PASS: Cinema mounts the keyboard and operates the separate edge drawer')
