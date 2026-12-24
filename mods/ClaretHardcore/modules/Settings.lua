Strings = {
    en = {
        title = 'Hardcore',
        anonymous = 'Hide player names and colors',
        construction = 'Block building orders by mouse',
        defense = 'Block PD and T1 AA structures',
        defenseBlocked = 'Hardcore: PD and T1 AA structures are blocked.',
        defenseQuota = 'Match quota: 2 T1 PD and 2 T2 PD',
        quotaBlocked = 'Hardcore: the PD quota for this tier is full.',
        quotaTitle = 'Point defense quota',
        quotaRow = 'T%d PD: %d / %d built',
        screamer = 'Foxy jump scare (1 in 1,000,000 per tick)',
        live = 'Changes apply immediately.',
        saved = 'Applied and saved.',
        locked = 'Settings are available in a match with no other players.',
        saveFailed = 'Could not save. Try again.',
        applyFailed = 'Could not apply the setting.',
        player = 'Player %d',
        observer = 'Observer %d',
    },
    ru = {
        title = 'Хардкор',
        anonymous = 'Скрыть имена и цвета игроков',
        construction = 'Запретить заказ зданий мышью',
        defense = 'Запретить ПД и стационарные зенитки T1',
        defenseBlocked = 'Hardcore: ПД и стационарные зенитки T1 запрещены.',
        defenseQuota = 'Квота за матч: 2 ПД T1 и 2 ПД T2',
        quotaBlocked = 'Hardcore: квота ПД для этого уровня исчерпана.',
        quotaTitle = 'Квота ПД',
        quotaRow = 'ПД T%d: %d / %d готово',
        screamer = 'Скример Фокси (1 на 1 000 000 за тик)',
        live = 'Изменения действуют сразу.',
        saved = 'Применено и сохранено.',
        locked = 'Настройки доступны в матче без других игроков.',
        saveFailed = 'Не удалось сохранить. Попробуйте ещё раз.',
        applyFailed = 'Не удалось применить настройку.',
        player = 'Игрок %d',
        observer = 'Наблюдатель %d',
    },
}

function Create(parent, layout, api, session)
    local Group = import('/lua/maui/group.lua').Group
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local UI = import('/lua/ui/uiutil.lua')
    local Theme = import('/mods/ClaretCore/modules/Theme.lua')
    local pixel = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local scale = layout.scale / pixel
    local place = ReUI.UI.FloorLayouter(layout.scale)
    local loc = api.Localization
    local C, metrics = Theme.Colors, Theme.Metrics
    local width, rowHeight, step = metrics.coreCardWidth, metrics.coreRowHeight, metrics.coreRowStep
    local group = Group(parent)
    place(group):Fill(parent):Over(parent, 1)
    group:DisableHitTest()
    local rows = {}
    local function text(key)
        return loc.Text('clarethardcore.' .. key)
    end

    local function Toggle(key)
        local saved, reason = session.Toggle(key)
        group:Refresh(saved and 'saved' or reason)
    end

    local function AddCard(key, y, w, h)
        local control = Bitmap(group)
        control:SetSolidColor(C.transparent)
        place(control):AtLeftTopIn(group, 0, y):Width(w):Height(h):Over(group, 1)
        local horizontal, vertical = Bitmap(control), Bitmap(control)
        place(horizontal):AtLeftTopIn(control, 2, 0):Width(w - 4):Height(h):Over(control, 1):DisableHitTest()
        place(vertical):AtLeftTopIn(control, 0, 2):Width(w):Height(h - 4):Over(control, 1):DisableHitTest()
        Theme.Outline(control, place, w, h, C.border, 2)

        local label = UI.CreateText(control, text(key), metrics.text * scale, Theme.Fonts.body)
        place(label):AtLeftTopIn(control, 16, 10):Over(control, 2):DisableHitTest()

        local card = { enabled = false, control = control, key = key }
        local function paint()
            local fill = not card.enabled and C.surface or card.pressed and C.pressed
                or card.hover and C.hover or C.surface
            horizontal:SetSolidColor(fill)
            vertical:SetSolidColor(fill)
            label:SetColor(card.enabled and C.text or C.disabledText)
        end
        function card:SetEnabled(enabled)
            self.enabled = enabled
            if not enabled then self.pressed = false end
            label:SetText(text(key))
            paint()
        end
        control.HandleEvent = function(self, event)
            if event.Type == 'MouseEnter' then
                card.hover = true
            elseif event.Type == 'MouseExit' then
                card.hover, card.pressed = false, false
            elseif event.Type == 'ButtonRelease' then
                card.pressed = false
            elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                group:Refresh()
                if card.enabled then
                    card.pressed = true
                    Toggle(key)
                end
            else
                return false
            end
            paint()
            return true
        end
        control:EnableHitTest()
        return card
    end

    for i, key in ipairs(session.keys) do
        local card = AddCard(key, (i - 1) * step, width, rowHeight)
        card.paintSwitch = Theme.SettingsSwitch(card.control, place, width, rowHeight, scale, true)
        rows[i] = card
    end

    local status = UI.CreateText(group, '', metrics.secondaryText * scale, Theme.Fonts.body)
    local statusY = (table.getn(rows) - 1) * step + rowHeight + 12
    place(status):AtLeftTopIn(group, 0, statusY):Over(group, 1):DisableHitTest()
    function group:Refresh(reason)
        local enabled = session.CanEdit()
        for _, row in ipairs(rows) do
            row:SetEnabled(enabled)
            row.paintSwitch(session.Get(row.key), not enabled)
        end
        status:SetText(text(reason or (enabled and 'live' or 'locked')))
        status:SetColor(enabled and (not reason or reason == 'saved') and C.muted or C.warning)
    end
    function group:AfterParentShow()
        layout.setSize(width, statusY + 28)
        self:Refresh()
    end
    loc.Subscribe(group, function() group:Refresh() end)
    local destroy = group.OnDestroy
    group.OnDestroy = function(self)
        loc.Unsubscribe(self)
        destroy(self)
    end
    group:Refresh()
    return group
end
