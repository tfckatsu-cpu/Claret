local width, tabTop, listTop, rows, step = 1014, 52, 124, 8, 40
local gridHeight, listLeft = 372, 244
local listWidth = width - listLeft
local footer = listTop + rows * step + 4

local function Build(root, layout, memory)
    local base = '/mods/ClaretCinema/modules/'
    local runtime = import(base .. 'Runtime.lua')
    local keys = import(base .. 'KeyboardLayout.lua')
    local picker = import(base .. 'ActionPicker.lua')
    local theme = import('/mods/ClaretCore/modules/Theme.lua')
    local Group = import('/lua/maui/group.lua').Group
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local Edit = import('/lua/maui/edit.lua').Edit
    local UI = import('/lua/ui/uiutil.lua')
    local Escape = import('/lua/ui/dialogs/eschandler.lua')
    local lookup = import('/lua/keymap/keymapper.lua').GetKeyCodeLookup()
    local loc = ReUI.ClaretCore.Localization
    local T, C, M = loc.Text, theme.Colors, theme.Metrics
    local L = ReUI.UI.FloorLayouter(layout.scale)
    local ratio = layout.scale / import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local state = {page = 1, group = 'custom', entries = {}, query = '', mods = {}, held = {}}
    local groups = {
        {'custom', 'cinema.command_group'}, {'motion', 'cinema.group_motion'},
        {'stock', 'cinema.stock_group'}, {'debug', 'cinema.group_debug'},
    }

    local function Position(control, parent, x, y, w, h)
        L(control):AtLeftTopIn(parent, x, y):Width(w):Height(h)
        control.Depth:Set(function() return parent.Depth() + 1 end)
    end

    local function Text(parent, text, x, y, size)
        local label = UI.CreateText(parent, text, size * ratio, theme.Fonts.body)
        L(label):AtLeftTopIn(parent, x, y)
        label.Depth:Set(function() return parent.Depth() + 2 end)
        label:DisableHitTest()
        return label
    end

    local function Fit(label, text, logicalWidth)
        local available = logicalWidth * layout.scale
        if label:GetStringAdvance(text) > available then
            local length = string.len(text)
            repeat
                length = length - 1
                while length > 0 and string.byte(text, length + 1) >= 128
                    and string.byte(text, length + 1) < 192 do
                    length = length - 1
                end
            until length <= 0 or label:GetStringAdvance(string.sub(text, 1, length) .. '…') <= available
            text = string.sub(text, 1, math.max(0, length)) .. '…'
        end
        label:SetText(text)
    end

    local function Button(parent, x, y, w, value, click, height)
        local surface = Bitmap(parent)
        height = height or M.buttonHeight
        Position(surface, parent, x, y, w, height)
        local edge = theme.Outline(surface, L, w, height, C.border)
        local label = Text(surface, '', 0, 0, height > M.buttonHeight and M.secondaryText or M.buttonText)
        L(label):AtCenterIn(surface)
        local item = {control = surface, label = label, enabled = true}
        local function Paint()
            surface:SetSolidColor(not item.enabled and C.surface or item.pressed and C.pressed
                or item.hover and C.hover or item.selected and C.selected or C.raised)
            edge(item.focused and C.accentText or item.blocked and C.danger or item.selected and C.selectedBorder or C.border)
            label:SetColor(item.enabled and C.text or C.disabledText)
        end
        function item.Set(text, enabled, selected)
            item.enabled, item.selected = enabled ~= false, selected
            Fit(label, text, w - 12)
            Paint()
        end
        surface.HandleEvent = function(_, event)
            if event.Type == 'MouseEnter' then
                item.hover = true
                if item.describe then item.describe(true) end
            elseif event.Type == 'MouseExit' then
                item.hover, item.pressed = false, false
                if item.describe then item.describe(false) end
            elseif event.Type == 'ButtonRelease' then item.pressed = false
            elseif event.Type == 'ButtonPress' and item.enabled and event.Modifiers and event.Modifiers.Right and item.clear then
                item.clear(event.Modifiers)
                return true
            elseif event.Type == 'ButtonPress' and item.enabled and not (event.Modifiers and event.Modifiers.Right) then
                item.pressed = true
                Paint()
                click(event.Modifiers or {})
                return true
            elseif event.Type == 'WheelRotation' then return false end
            Paint()
            return true
        end
        item.Set(value)
        return item
    end

    local refresh, render, show
    local function Report(reason)
        state.reason = reason
        if not state.status then return end
        state.status:SetColor(reason and C.warning or C.muted)
        local message = reason or state.receiver and 'cinema.press_keys'
        local text = message and T(message) or state.pick and T('cinema.pick_hint', state.pick) or T('cinema.legend')
        Fit(state.status, text, listWidth)
    end

    local function Cancel(tearingDown)
        if not state.receiver then return false end
        local receiver = state.receiver
        state.receiver, state.capture, state.reason = nil, nil, nil
        receiver:AbandonKeyboardFocus()
        receiver:Destroy()
        if state.mouse then state.mouse:Destroy(); state.mouse = nil end
        if refresh and not tearingDown then refresh() end
        return true
    end

    local function Capture(choice)
        Cancel()
        state.pick = nil
        local receiver = Group(state.body)
        Position(receiver, state.body, listLeft, gridHeight + footer, 1, 1)
        receiver:DisableHitTest()
        state.receiver, state.capture = receiver, choice.id
        local function Save(chord)
            local ok, reason = runtime.Assign(choice.id, chord)
            if ok then Cancel() end
            Report(reason)
        end
        receiver.HandleEvent = function(_, event)
            if event.Type ~= 'KeyDown' or state.receiver ~= receiver then return true end
            local key = lookup[event.RawKeyCode]
            if key == 'Esc' or event.RawKeyCode == 27 then Escape.HandleEsc(false); return true end
            if key and key ~= 'Ctrl' and key ~= 'Alt' and key ~= 'Shift' then
                local m = event.Modifiers or {}
                Save(keys.Chord(key, m.Ctrl, m.Shift, m.Alt))
            end
            return true
        end
        local previous = receiver.OnLoseKeyboardFocus
        receiver.OnLoseKeyboardFocus = function(self)
            if previous then previous(self) end
            if state.receiver == self then Cancel() end
        end
        state.mouse = Group(state.body)
        state.mouse:DisableHitTest()
        Position(state.mouse, state.body, listLeft, gridHeight + footer, 232, M.buttonHeight)
        for index = 1, 2 do
            local key = 'XButton' .. index
            Button(state.mouse, (index - 1) * 112, 0, 104, T(index == 1 and 'cinema.mouse4' or 'cinema.mouse5'), function()
                Save(keys.Chord(key, IsKeyDown(17), IsKeyDown(16), IsKeyDown(18)))
            end)
        end
        receiver:AcquireKeyboardFocus(true)
        Report()
        refresh()
    end

    local tabWidth = (width - 8) / 2
    local shortcuts = Button(root, 0, 0, tabWidth, '', function() show('keys') end)
    local dock = Button(root, tabWidth + 8, 0, tabWidth, '', function() show('dock') end)

    local function Label(choice) return choice.label and T(choice.label) or choice.name or choice.id end
    local function Chord(key, held)
        local mods = state.mods
        held = held or state.held
        return keys.Chord(key, mods.Ctrl or held.Ctrl, mods.Shift or held.Shift, mods.Alt or held.Alt)
    end
    local function Describe(chord)
        local id = chord and runtime.GetAssignment(chord)
        local name = id and state.names[id]
        if chord and runtime.IsMenuChord(chord) then name = T('cinema.menu_reserved') end
        local text = chord and chord .. '   ·   ' .. (name or T('cinema.unassigned')) or T('cinema.grid_hint')
        if chord and state.capture == 'mode' then
            local normal, busy = runtime.GetNormalAction(chord)
            if busy then text = text .. '   ·   ' .. T('cinema.normal', normal or T('cinema.normal_runtime')) end
        end
        Fit(state.info, text, width)
    end
    local function Bind(id, chord)
        local ok, reason = runtime.Assign(id, chord)
        if ok then
            state.pick = nil
            Cancel()
        end
        Report(reason)
        refresh()
    end
    local function Grid()
        state.caps, state.names = {}, {}
        for _, choice in ipairs(runtime.GetChoices()) do state.names[choice.id] = Label(choice) end
        state.info = Text(state.body, '', 0, 348, M.secondaryText)
        state.info:SetColor(C.accentText)
        local captions = {PageUp = 'PgUp', PageDown = 'PgDn', Delete = 'Del', Insert = 'Ins',
            PrintScreen = 'PrtSc', NumLock = 'Num', ScrollLock = 'ScrLk', Equals = '= +'}
        local function Key(x, y, spec)
            local key, field = spec[2], spec[5] and spec[1]
            local caption = captions[key] or spec[1]
            local button = Button(state.body, x, y, (spec[3] or 1) * 56 - 4, caption, function(held)
                state.confirm = false
                if field then
                    state.mods[field] = not state.mods[field]
                    state.pick = nil
                else
                    local chord = Chord(key, held)
                    if state.capture then Bind(state.capture, chord); return end
                    if runtime.IsMenuChord(chord) then Report('cinema.menu_reserved'); return end
                    if state.pick == chord then state.pick = nil else state.pick = chord end
                end
                state.reason = nil
                refresh()
            end, spec[6] or 50)
            if key then
                button.clear = function(held)
                    Cancel()
                    state.pick = nil
                    local ok, message = runtime.Clear(Chord(key, held))
                    Report(not ok and message or nil)
                    refresh()
                end
                button.describe = function(hover)
                    state.hover = hover and key or nil
                    Describe(state.hover and Chord(state.hover) or state.pick)
                end
            end
            table.insert(state.caps, {key = key, field = field, button = button, caption = caption})
        end
        for _, row in ipairs(keys.Rows) do
            local x, y = row[1], row[2]
            if y < 370 or memory.cinemaPad then
                for _, spec in ipairs(row[3]) do
                    x = x + (spec[4] or 0) * 56
                    Key(x, y < 370 and y or y + 48, spec)
                    x = x + (spec[3] or 1) * 56
                end
            end
        end
        Button(state.body, 0, gridHeight, 220, T(memory.cinemaPad and 'cinema.numpad_open' or 'cinema.numpad_closed'),
            function() memory.cinemaPad = not memory.cinemaPad; show('keys') end)
        local y = gridHeight + (memory.cinemaPad and 324 or 48)
        state.defaults = Button(state.body, 0, y, 220, '', function()
            Cancel()
            state.pick = nil
            if not state.confirm then
                state.confirm = true
                state.reason = 'cinema.defaults_hint'
            else
                state.confirm = false
                local ok, message = runtime.ApplyDefaults()
                state.reason = ok and 'cinema.defaults_done' or message
            end
            refresh()
        end)
        -- Like Hotbuild, reflect held modifiers only while this page is visible.
        local watcher = Group(state.body)
        watcher:DisableHitTest()
        watcher.OnFrame = function()
            local ctrl, shift, alt = IsKeyDown(17), IsKeyDown(16), IsKeyDown(18)
            local held = state.held
            if held.Ctrl ~= ctrl or held.Shift ~= shift or held.Alt ~= alt then
                held.Ctrl, held.Shift, held.Alt = ctrl, shift, alt
                refresh()
            end
        end
        local oldHide = state.body.OnHide
        state.body.OnHide = function(self, hidden)
            watcher:SetNeedsFrameUpdate(not hidden)
            if oldHide then return oldHide(self, hidden) end
        end
        watcher:SetNeedsFrameUpdate(true)
    end
    local function PaintGrid()
        local bindings, blocked = {}, {}
        for _, choice in ipairs(runtime.GetChoices()) do
            local chord, reserved = runtime.GetChord(choice.id)
            if chord then
                bindings[chord] = true
                blocked[chord] = reserved or choice.reason
            end
        end
        for _, cap in ipairs(state.caps) do
            local chord = cap.key and Chord(cap.key)
            local item = cap.button
            item.focused = chord and state.pick == chord
            item.blocked = blocked[chord] or chord and runtime.IsMenuChord(chord)
            item.Set(cap.caption, cap.key ~= 'Esc', cap.field and (state.mods[cap.field] or state.held[cap.field]) or bindings[chord])
        end
        state.defaults.Set(T(state.confirm and 'cinema.confirm_defaults' or 'cinema.apply_defaults'), true, state.confirm)
        Describe(state.hover and Chord(state.hover) or state.pick)
    end
    refresh = function()
        if not state.status then return end
        PaintGrid()
        local active, switch = runtime.GetState()
        state.mode.Set(T(active and 'cinema.mode_on' or 'cinema.mode_off')
            .. (switch and ' · ' .. switch or ''), switch ~= nil, active)
        for _, entry in ipairs(state.entries) do
            local choice = entry.choice
            local chord, blocked = runtime.GetChord(choice.id)
            local reason = choice.reason or choice.id == 'mode' and active and 'cinema.turn_off_to_edit'
                or blocked and 'cinema.bind_blocked'
            Fit(entry.reason, reason and T(reason) or '', 434)
            entry.reason:SetColor(C.muted)
            Fit(entry.label, Label(choice), 434)
            local capturing = state.capture == choice.id
            local modeLocked = choice.id == 'mode' and active
            local editable = not choice.reason and not modeLocked
            entry.edit.Set(capturing and T('cinema.listening') or chord or T('cinema.unassigned'), editable,
                capturing or chord and chord == state.pick)
            entry.clear.Set(T(choice.id == 'mode' and 'cinema.auto' or 'cinema.clear'), not modeLocked and chord ~= nil)
        end
        Report(state.reason)
    end

    render = function()
        Cancel()
        if state.confirm then state.reason, state.confirm = nil, false end
        if state.list then state.list:Destroy() end
        state.list = Group(state.body)
        state.list:DisableHitTest()
        Position(state.list, state.body, listLeft, gridHeight + listTop, listWidth, rows * step)
        state.entries = {}
        local filtered, searching = picker.Filter(runtime.GetChoices(), state.group, state.query, loc, Label)
        local pages = math.max(1, math.ceil(table.getn(filtered) / rows))
        state.page = math.max(1, math.min(state.page, pages))
        for index = 1, rows do
            local choice = filtered[(state.page - 1) * rows + index]
            if not choice then break end
            local y = (index - 1) * step
            local label = Text(state.list, '', 0, y, M.text)
            local reason = Text(state.list, '', 0, y + 20, M.caption)
            local edit = Button(state.list, 444, y, 186, '', function()
                state.confirm = false
                if state.pick then Bind(choice.id, state.pick) else Capture(choice) end
            end)
            local clear = Button(state.list, 638, y, listWidth - 638, '', function()
                Cancel()
                state.pick, state.confirm = nil, false
                local ok, message = runtime.Assign(choice.id, '')
                Report(not ok and message or nil)
            end)
            table.insert(state.entries, {choice = choice, label = label, reason = reason, edit = edit, clear = clear})
        end
        if table.getn(filtered) == 0 then Text(state.list, T('cinema.no_commands'), 0, 8, M.text) end
        for index, group in ipairs(groups) do
            local selected = group[1] == state.group and not searching
            local label = (selected and '● ' or '') .. T(group[2])
            state.groups[index].Set(label, true, selected)
        end
        state.count:SetText(string.format('%d / %d', state.page, pages))
        state.previous.Set('‹', state.page > 1)
        state.next.Set('›', state.page < pages)
        refresh()
    end

    show = function(name)
        Cancel()
        if state.body then state.body:Destroy() end
        state.status, state.list, state.pick, state.reason, state.hover, state.confirm = nil, nil, nil, nil, nil, false
        local selected = name == 'keys'
        memory.cinemaPage = name
        shortcuts.Set((selected and '● ' or '') .. T('cinema.shortcuts'), true, selected)
        dock.Set((not selected and '● ' or '') .. T('cinema.dock_settings'), true, not selected)
        local height
        if not selected then
            state.body, height = import(base .. 'DockSettings.lua').Create(root, layout, runtime, width)
            Position(state.body, root, 0, tabTop, width, height)
        else
            height = gridHeight + footer + 66
            state.body = Group(root)
            state.body:DisableHitTest()
            Position(state.body, root, 0, tabTop, width, height)
            Grid()
            state.status = Text(state.body, '', listLeft, gridHeight + footer + 42, M.secondaryText)
            state.mode = Button(state.body, listLeft, gridHeight, 280, '', function()
                Cancel()
                local ok, message = runtime.Toggle()
                Report(not ok and message or nil)
            end)
            local search = Edit(state.body)
            Position(search, state.body, listLeft + 300, gridHeight, listWidth - 300, M.buttonHeight)
            UI.SetupEditStd(search, C.text, nil, C.text, C.selected, theme.Fonts.body, M.text * ratio, 100)
            Text(state.body, T('cinema.search'), listLeft + 300, gridHeight + 40, M.caption):SetColor(C.muted)
            state.query = ''
            search.OnTextChanged = function(_, text)
                state.query, state.page = text or '', 1
                Report()
                render()
            end
            state.groups = {}
            for index, spec in ipairs(groups) do
                local group = spec[1]
                local w = (listWidth - 24) / 4
                state.groups[index] = Button(state.body, listLeft + (index - 1) * (w + 8), gridHeight + 68, w, '', function()
                    state.group, state.page, state.query = group, 1, ''
                    search:SetText('')
                    Report()
                    render()
                end)
            end
            state.previous = Button(state.body, width - 136, gridHeight + footer, 40, '', function()
                state.page = state.page - 1; render()
            end)
            state.next = Button(state.body, width - 40, gridHeight + footer, 40, '', function()
                state.page = state.page + 1; render()
            end)
            state.count = Text(state.body, '', width - 88, gridHeight + footer + 8, M.secondaryText)
            render()
        end
        L(root):Width(width):Height(tabTop + height)
        layout.setSize(width, tabTop + height)
    end

    root.CanLeave = function()
        if Cancel() then return false end
        if state.pick or state.confirm then
            state.pick, state.confirm, state.reason = nil, false, nil
            refresh()
            return false
        end
        return true
    end
    root.BeforeParentHide = function() Cancel() end
    root.OnLanguageChanged = function() show(memory.cinemaPage or 'keys') end
    local oldDestroy = root.OnDestroy
    root.OnDestroy = function(self)
        runtime.Unsubscribe(root)
        Cancel(true)
        if oldDestroy then oldDestroy(self) end
    end
    show(memory.cinemaPage or 'keys')
    runtime.Subscribe(root, refresh)
end

function Create(parent, layout, memory)
    local root = import('/lua/maui/group.lua').Group(parent)
    root:DisableHitTest()
    root.Depth:Set(function() return parent.Depth() + 1 end)
    ReUI.UI.FloorLayouter(layout.scale)(root):AtLeftTopIn(parent, 0, 0):Width(width):Height(tabTop + gridHeight + footer + 66)
    local opened = false
    root.AfterParentShow = function(self)
        if opened then return end
        opened = true
        local ok, message = pcall(Build, self, layout, memory)
        if not ok then
            self:Destroy()
            error(message)
        end
    end
    return root
end
