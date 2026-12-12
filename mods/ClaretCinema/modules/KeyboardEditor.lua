local width, tabTop, listTop, rows, step = 608, 56, 144, 8, 40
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
    local state = {page = 1, group = 'custom', entries = {}, query = ''}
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

    local function Button(parent, x, y, w, value, click)
        local surface = Bitmap(parent)
        Position(surface, parent, x, y, w, M.buttonHeight)
        local edge = theme.Outline(surface, L, w, M.buttonHeight, C.border)
        local label = Text(surface, '', 0, 0, M.buttonText)
        L(label):AtCenterIn(surface)
        local item = {control = surface, label = label, enabled = true}
        local function Paint()
            surface:SetSolidColor(not item.enabled and C.surface or item.pressed and C.pressed
                or item.hover and C.hover or item.selected and C.selected or C.raised)
            edge(item.selected and C.selectedBorder or C.border)
            label:SetColor(item.enabled and C.text or C.disabledText)
        end
        function item.Set(text, enabled, selected)
            item.enabled, item.selected = enabled ~= false, selected
            Fit(label, text, w - 12)
            Paint()
        end
        surface.HandleEvent = function(_, event)
            if event.Type == 'MouseEnter' then item.hover = true
            elseif event.Type == 'MouseExit' then item.hover, item.pressed = false, false
            elseif event.Type == 'ButtonRelease' then item.pressed = false
            elseif event.Type == 'ButtonPress' and item.enabled and not (event.Modifiers and event.Modifiers.Right) then
                item.pressed = true
                Paint()
                click()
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
        Fit(state.status, message and T(message) or '', width)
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
        local receiver = Group(state.body)
        Position(receiver, state.body, 0, footer, 1, 1)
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
        Position(state.mouse, state.body, 0, footer, 232, M.buttonHeight)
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
    refresh = function()
        if not state.status then return end
        local active, switch = runtime.GetState()
        state.mode.Set(T(active and 'cinema.mode_on' or 'cinema.mode_off')
            .. (switch and ' · ' .. switch or ''), switch ~= nil, active)
        for _, entry in ipairs(state.entries) do
            local choice = entry.choice
            local chord, blocked = runtime.GetChord(choice.id)
            local reason = choice.reason or choice.id == 'mode' and active and 'cinema.turn_off_to_edit'
                or blocked and 'cinema.bind_blocked'
            Fit(entry.reason, reason and T(reason) or '', 300)
            entry.reason:SetColor(C.muted)
            Fit(entry.label, Label(choice), 300)
            local capturing = state.capture == choice.id
            local modeLocked = choice.id == 'mode' and active
            local editable = not choice.reason and not modeLocked
            entry.edit.Set(capturing and T('cinema.listening') or chord or T('cinema.unassigned'), editable, capturing)
            entry.clear.Set(T(choice.id == 'mode' and 'cinema.auto' or 'cinema.clear'), not modeLocked and chord ~= nil)
        end
        Report(state.reason)
    end

    render = function()
        Cancel()
        if state.list then state.list:Destroy() end
        state.list = Group(state.body)
        state.list:DisableHitTest()
        Position(state.list, state.body, 0, listTop, width, rows * step)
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
            local edit = Button(state.list, 312, y, 168, '', function() Capture(choice) end)
            local clear = Button(state.list, 488, y, 120, '', function()
                Cancel()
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
        state.status, state.list = nil, nil
        local selected = name == 'keys'
        memory.cinemaPage = name
        shortcuts.Set((selected and '● ' or '') .. T('cinema.shortcuts'), true, selected)
        dock.Set((not selected and '● ' or '') .. T('cinema.dock_settings'), true, not selected)
        local height
        if not selected then
            state.body, height = import(base .. 'DockSettings.lua').Create(root, layout, runtime, width)
            Position(state.body, root, 0, tabTop, width, height)
        else
            height = footer + 66
            state.body = Group(root)
            state.body:DisableHitTest()
            Position(state.body, root, 0, tabTop, width, height)
            state.status = Text(state.body, '', 0, footer + 42, M.secondaryText)
            state.mode = Button(state.body, 0, 0, 248, '', function()
                Cancel()
                local ok, message = runtime.Toggle()
                Report(not ok and message or nil)
            end)
            local search = Edit(state.body)
            Position(search, state.body, 320, 0, width - 320, M.buttonHeight)
            UI.SetupEditStd(search, C.text, nil, C.text, C.selected, theme.Fonts.body, M.text * ratio, 100)
            Text(state.body, T('cinema.search'), 320, 40, M.caption):SetColor(C.muted)
            state.query = ''
            search.OnTextChanged = function(_, text)
                state.query, state.page = text or '', 1
                Report()
                render()
            end
            state.groups = {}
            for index, spec in ipairs(groups) do
                local group = spec[1]
                state.groups[index] = Button(state.body, (index - 1) * 154, 64, 146, '', function()
                    state.group, state.page, state.query = group, 1, ''
                    search:SetText('')
                    Report()
                    render()
                end)
            end
            state.previous = Button(state.body, width - 136, footer, 40, '', function()
                state.page = state.page - 1; render()
            end)
            state.next = Button(state.body, width - 40, footer, 40, '', function()
                state.page = state.page + 1; render()
            end)
            state.count = Text(state.body, '', width - 88, footer + 8, M.secondaryText)
            render()
        end
        L(root):Width(width):Height(tabTop + height)
        layout.setSize(width, tabTop + height)
    end

    root.CanLeave = function() return not Cancel() end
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
    ReUI.UI.FloorLayouter(layout.scale)(root):AtLeftTopIn(parent, 0, 0):Width(width):Height(tabTop + footer + 66)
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
