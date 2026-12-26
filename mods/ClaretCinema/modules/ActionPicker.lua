local visible, step = 12, 36
local headings = {
    move = 'cinema.drawer_move', pan = 'cinema.drawer_pan', spin = 'cinema.drawer_spin',
    camera = 'cinema.group_camera', presentation = 'cinema.group_presentation', replay = 'cinema.group_replay',
    caster = 'cinema.group_caster',
}

local function GroupOf(choice)
    if choice.group == 'debug' then return 'debug' end
    if choice.group == 'caster' then return 'caster' end
    if string.sub(choice.id, 1, 4) == 'faf:' then return 'stock' end
    if choice.group and choice.group ~= 'replay' then return 'motion' end
    return 'custom'
end

local function Filter(ui, group)
    local result, previous = {}, nil
    local query = ui.loc.Fold(group.query)
    for _, choice in ipairs(ui.runtime.GetChoices()) do
        if query ~= '' then
            local key = ui.runtime.GetChord(choice.id) or ''
            local text = ui.Label(choice) .. ' ' .. choice.id .. ' ' .. key .. ' ' .. string.gsub(key, '-', '+')
            if choice.label and ui.loc.Matches(choice.label, group.query)
                or string.find(ui.loc.Fold(text), query, 1, true) then
                table.insert(result, choice)
            end
        elseif GroupOf(choice) == group.id then
            local section = choice.group
            if headings[section] and section ~= previous then
                table.insert(result, {heading = section})
                previous = section
            end
            if not group.collapsed[section] then table.insert(result, choice) end
        end
    end
    return result
end

local function Title(box, ui, chord, caption)
    local C, L = ui.theme.Colors, ui.L
    local x = 24
    local function Cap(text, main)
        local w = main and 128 or 68
        local cap = ui.Panel(box, x, 12, w, 32, main and C.accent or C.raised)
        cap:DisableHitTest()
        ui.theme.Outline(cap, L, w, 32, main and C.selectedBorder or C.border)
        local label = ui.Text(cap, text, 0, 0, 15)
        L(label):AtCenterIn(cap)
        x = x + w + 8
    end
    for _, name in ipairs({'Ctrl', 'Shift', 'Alt'}) do
        if string.find(chord, name .. '-', 1, true) then Cap(name) end
    end
    Cap(caption, true)
end

local function Search(box, ui, back, changed)
    local C, M = ui.theme.Colors, ui.theme.Metrics
    local plate = ui.Panel(box, 24, 200, 712, 36, C.surface)
    local border = ui.theme.Outline(plate, ui.L, 712, 36, C.border)
    local edit = import('/lua/maui/edit.lua').Edit(plate)
    ui.Position(edit, plate, 12, 8, 688, 26)
    import('/lua/ui/uiutil.lua').SetupEditStd(edit, C.text, C.surface, C.text, C.selected,
        ui.theme.Fonts.body, M.text * ui.ratio, 96)
    local hint = ui.Text(plate, ui.loc.Text('cinema.search_all'), 12, 8, M.text)
    hint:SetColor(C.muted)
    plate.HandleEvent = function(_, event)
        if event.Type == 'ButtonPress' and event.Modifiers and event.Modifiers.Left then
            edit:AcquireFocus()
            border(C.accentText)
        end
        return true
    end
    local handle, lost, previous = edit.HandleEvent, edit.OnLoseKeyboardFocus, edit.OnTextChanged
    edit.HandleEvent = function(self, event)
        if event.Type == 'ButtonPress' and event.Modifiers and event.Modifiers.Left then border(C.accentText) end
        if handle then return handle(self, event) end
        return false
    end
    edit.OnLoseKeyboardFocus = function(self)
        if lost then lost(self) end
        border(C.border)
    end
    edit.OnEnterPressed = function(self) self:AbandonKeyboardFocus(); return true end
    edit.OnEscPressed = function() back(); return true end
    local restoring = false
    edit.OnTextChanged = function(self, value, old)
        if previous then previous(self, value, old) end
        if restoring then return end
        local text = value or self:GetText() or ''
        hint:SetHidden(text ~= '')
        changed(text)
    end
    return edit, function(query)
        restoring = true
        edit:SetText(query)
        restoring = false
        hint:SetHidden(query ~= '')
    end
end

local function Confirm(box, ui, chord, old, choice, cancel, replace)
    local C, T = ui.theme.Colors, ui.loc.Text
    local shield = ui.Panel(box, 0, 0, 760, 760, C.scrim)
    shield.Depth:Set(function() return box.Depth() + 25 end)
    shield.HandleEvent = function() return true end
    local panel = ui.Panel(shield, 70, 272, 620, 216, C.surface)
    ui.theme.Outline(panel, ui.L, 620, 216, C.border)
    ui.Text(panel, T('cinema.replace_title', chord), 20, 16, 18)
    ui.Fit(ui.Text(panel, '', 20, 56, 15), T('cinema.pick_current', ui.Label(old)), 580)
    ui.Fit(ui.Text(panel, '', 20, 84, 15), T('cinema.replace_with', ui.Label(choice)), 580)
    local prior = ui.runtime.GetChord(choice.id)
    if prior then ui.Text(panel, T('cinema.pick_rebind', prior), 20, 112, 14):SetColor(C.muted) end
    ui.Button(panel, 304, 160, 144, T('cinema.cancel'), cancel)
    ui.Button(panel, 456, 160, 144, T('cinema.replace'), replace)
    return shield
end

local function Navigation(box, ui, select)
    local T = ui.loc.Text
    local function Group(id, key)
        return {id = id, title = T(key), top = 1, query = '', collapsed = {}}
    end
    local tabs = {
        {title = T('cinema.tab_cinema'), Group('custom', 'cinema.command_group'), Group('motion', 'cinema.group_motion')},
        {title = T('cinema.tab_faf'), Group('stock', 'cinema.stock_group'), Group('debug', 'cinema.group_debug')},
    }
    if ui.runtime.CanCast() then
        table.insert(tabs, 2, {title = T('cinema.group_caster'), Group('caster', 'cinema.group_caster')})
    end
    local function Pick(tab, group)
        tab.current = group
        for _, source in ipairs(tabs) do
            source.button.Set(source.title, true, source == tab)
            for _, item in ipairs(source) do
                item.button.control:SetHidden(source ~= tab)
                item.button.Set(item.title, true, item == group)
            end
        end
        select(group)
    end
    local function Tab(item, index, count, y, height, click)
        local width = 720 / math.max(2, count)
        item.button = ui.Button(box, 24 + (index - 1) * width, y, width - 8, item.title, click, height)
    end
    for i, source in ipairs(tabs) do
        local tab = source
        Tab(tab, i, table.getn(tabs), 112, 40, function() Pick(tab, tab.current or tab[1]) end)
        for j, entry in ipairs(tab) do
            local group = entry
            Tab(group, j, table.getn(tab), 160, 32, function() Pick(tab, group) end)
        end
    end
    Pick(tabs[1], tabs[1][1])
end

function Create(overlay, ui, chord, caption, close)
    local runtime, T, C = ui.runtime, ui.loc.Text, ui.theme.Colors
    local box = ui.Panel(overlay, 0, 0, 760, 760, C.canvas)
    ui.theme.AnimateCentered(box, overlay, ui.L)
    ui.theme.Outline(box, ui.L, 760, 760, C.border)
    box.HandleEvent = function() return true end
    Title(box, ui, chord, caption)
    local dialog, byId = {}, {}
    for _, choice in ipairs(runtime.GetChoices()) do byId[choice.id] = choice end
    local group, render, search, restore, confirmation
    local assigned, busy, active, reserved
    local entries, rows = {}, {}
    local status = ui.Text(box, '', 24, 718, 14)
    local range = ui.Text(box, '', 24, 690, 13)
    range:SetColor(C.muted)
    local function Status(reason, success)
        status:SetColor(success and C.success or C.warning)
        ui.Fit(status, reason and T(reason) or '', 712)
    end
    local function Cancel()
        if not confirmation then return false end
        confirmation:Destroy()
        confirmation = nil
        return true
    end
    function dialog.Back()
        if not Cancel() then close() end
    end
    function dialog.Destroy()
        ui.Tip()
        search:AbandonKeyboardFocus()
        overlay:Destroy()
    end
    ui.Button(box, 638, 12, 98, T('cinema.pick_close'), dialog.Back, 32)
    local function Slot(y, width)
        local slot = ui.Panel(box, 24, y, 712, 28, C.surface)
        local label = ui.Text(slot, '', 10, 5, 14)
        local full
        slot.HandleEvent = function(_, event)
            if event.Type == 'MouseEnter' then ui.Tip(slot, full)
            elseif event.Type == 'MouseExit' then ui.Tip() end
            return true
        end
        return function(value)
            full = value
            ui.Fit(label, value, width)
        end
    end
    local current, normal = Slot(50, 506), Slot(80, 692)
    local clear = ui.Button(box, 548, 50, 188, '', function()
        if runtime.GetAssignment(chord) ~= assigned then dialog.Refresh(); return end
        local ok, reason = runtime.Clear(chord)
        if ok then dialog.Refresh() end
        Status(ok and 'cinema.cleared' or reason, ok)
    end, 28)
    clear.control.Depth:Set(function() return box.Depth() + 4 end)

    local function Save(choice, replaced)
        local ok, reason = runtime.Assign(choice.id, chord, replaced)
        if ok then close(true) else dialog.Refresh(); Status(reason) end
    end
    local function Choose(choice)
        if choice.heading then
            group.collapsed[choice.heading] = not group.collapsed[choice.heading]
            render()
            return
        end
        if assigned and assigned ~= choice.id and assigned ~= 'mode' and choice.id ~= 'mode' then
            local old = byId[assigned]
            local prior = runtime.GetChord(choice.id)
            ui.Tip()
            search:AbandonKeyboardFocus()
            confirmation = Confirm(box, ui, chord, old, choice, Cancel, function()
                Cancel()
                if runtime.GetChord(choice.id) ~= prior or runtime.GetAssignment(chord) ~= old.id then
                    dialog.Refresh()
                    Status('cinema.chord_busy')
                    return
                end
                Save(choice, old.id)
            end)
        else
            Save(choice)
        end
    end

    local list = ui.Panel(box, 24, 244, 688, visible * step + 8, C.surface)
    function list:GetScrollValues()
        local top = group and group.top or 1
        return 1, math.max(visible, table.getn(entries)), top, top + visible - 1
    end
    function list:IsScrollable() return table.getn(entries) > visible end
    function list:ScrollSetTop(axis, value)
        if not group then return end
        group.top = math.floor(value)
        render(true)
    end
    function list:ScrollLines(axis, delta) self:ScrollSetTop(axis, group.top + delta) end
    function list:ScrollPages(axis, delta) self:ScrollLines(axis, delta * visible) end
    list.HandleEvent = function(self, event)
        if event.Type == 'WheelRotation' then self:ScrollLines(nil, event.WheelRotation > 0 and -1 or 1) end
        return true
    end
    local scroll = import('/lua/ui/uiutil.lua').CreateVertScrollbarFor(list)
    for i = 1, visible do
        local row
        row = ui.Button(list, 6, 5 + (i - 1) * step, 676, '', function() Choose(row.choice) end, 34)
        row.wheel = function(event) return list:HandleEvent(event) end
        row.describe = function(hover)
            if hover and row.choice and not row.choice.heading then
                ui.Tip(row.control, ui.Label(row.choice), row.detail)
            else
                ui.Tip()
            end
        end
        rows[i] = row
    end
    local function Draw(row, choice)
        row.choice = choice
        row.control:SetHidden(not choice)
        row.pressed, row.hover, row.muted = false, false, false
        if not choice then return end
        if choice.heading then
            local open = not group.collapsed[choice.heading]
            row.Set((open and '▾ ' or '▸ ') .. T(headings[choice.heading]), true, open)
            return
        end
        local prior = runtime.GetChord(choice.id)
        local reason = choice.reason or reserved or choice.id == 'mode' and active and 'cinema.turn_off_to_edit'
            or choice.id == 'mode' and runtime.Reservation(chord, true)
            or choice.id == 'mode' and busy and 'cinema.toggle_busy'
        local selected = assigned == choice.id
        local detail = reason and T(reason) or prior and not selected and T('cinema.pick_rebind', prior) or ''
        row.detail, row.muted = detail, prior and not selected
        local title = ui.Label(choice)
        if selected then title = '● ' .. title end
        row.Set(title .. (detail ~= '' and '   ·   ' .. detail or ''), not reason, selected)
    end
    render = function(scrolling)
        ui.Tip()
        if not scrolling then entries = Filter(ui, group) end
        local count = table.getn(entries)
        group.top = math.max(1, math.min(group.top, count - visible + 1))
        scroll:SetHidden(not list:IsScrollable())
        for i, row in ipairs(rows) do Draw(row, entries[group.top + i - 1]) end
        local prefix = group.query ~= '' and T('cinema.search_results') .. '    ' or ''
        range:SetText(count == 0 and T('cinema.no_commands') or prefix .. group.top .. '–'
            .. math.min(count, group.top + visible - 1) .. ' / ' .. count)
    end
    function dialog.Refresh()
        active = runtime.GetState()
        assigned = runtime.GetAssignment(chord)
        reserved = runtime.Reservation(chord)
        local name, normalLabel
        name, busy, normalLabel = runtime.GetNormalAction(chord)
        current(T('cinema.assigned', assigned and ui.Label(byId[assigned]) or T('cinema.unassigned')))
        normal(T('cinema.normal', busy and (normalLabel and T(normalLabel) or name or T('cinema.normal_runtime')) or T('cinema.unassigned')))
        clear.control:SetHidden(not assigned or assigned == 'mode' and active)
        clear.Set(T(assigned == 'mode' and 'cinema.auto' or 'cinema.clear'))
        Status(reserved or assigned == 'mode' and active and 'cinema.turn_off_to_edit' or nil)
        render()
    end
    search, restore = Search(box, ui, dialog.Back, function(text)
        group.query, group.top = text, 1
        Status()
        render()
    end)
    Navigation(box, ui, function(selected)
        group = selected
        restore(group.query)
        dialog.Refresh()
    end)
    return dialog
end
