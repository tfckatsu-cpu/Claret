-- checks: menu ui notifications show cards layout labels hide close
-- frames: menu preview hidden
-- Direct calls into the installed menu and row handlers. No simulated pointer.
function Run(qa)
    local core = ReUI.ClaretCore
    local menu = import('/mods/ClaretCore/modules/MenuKey.lua')
    local ui = import('/lua/ui/uiutil.lua')
    local text = core.Localization.Text
    local labels = {}
    -- Observe labels created synchronously by each action. Never yield in pcall.
    local function observe(action)
        local create = ui.CreateText
        labels = {}
        ui.CreateText = function(parent, value, size, font, shadow)
            local label = create(parent, value, size, font, shadow)
            table.insert(labels, label)
            return label
        end
        local ok, err = pcall(action)
        ui.CreateText = create
        assert(ok, tostring(err))
        WaitFrames(4)
    end
    local function find(key)
        local expected = text(key)
        for _, label in ipairs(labels) do
            if not IsDestroyed(label) and label:GetText() == expected then return label end
        end
        error('Missing label: ' .. key)
    end
    local function press(label)
        local row = label:GetParent()
        observe(function()
            row:HandleEvent({ Type = 'ButtonPress', Modifiers = { Left = true } })
            if not IsDestroyed(row) then
                row:HandleEvent({ Type = 'ButtonRelease', Modifiers = { Left = true } })
            end
        end)
    end

    -- Dismiss the first-run welcome in the fresh profile.
    import('/lua/ui/dialogs/eschandler.lua').HandleEsc(false)
    WaitFrames(3)
    observe(menu.Open)
    WaitSeconds(0.5)
    qa.check('menu', core.IsMenuOpen())
    press(find('claretui.section.title'))
    local notifications = find('claretui.notifications.title')
    qa.check('ui', not notifications:IsHidden())
    press(notifications)
    local toggle = find('claretui.preview.show')
    qa.check('notifications', not toggle:IsHidden())
    qa.rect('toggle', toggle:GetParent())
    qa.capture('menu')
    press(toggle)
    qa.check('show', toggle:GetText() == text('claretui.preview.hide'))
    qa.check('cards', table.getn(labels) == 3)
    local frame = qa.layout.ReadRect(qa.frame)
    local box = labels[1]:GetParent():GetParent()
    local stack = qa.rect('stack', box)
    local arranged = qa.layout.CheckInside(stack, frame) and not box:IsHidden()
    local readable = true
    local previous
    for i, label in ipairs(labels) do
        local card = label:GetParent()
        local bounds = qa.rect('card' .. i, card)
        local glyphs = qa.rect('label' .. i, label)
        arranged = arranged and not card:IsHidden() and card:GetAlpha() > 0
            and qa.layout.CheckInside(bounds, stack)
            and math.abs(bounds.left + bounds.right - stack.left - stack.right) <= 2
            and (not previous or (previous.bottom < bounds.top and qa.layout.CheckSeparate(previous, bounds)))
        readable = readable and not label:IsHidden() and label:GetAlpha() > 0
            and label:GetText() ~= '' and qa.layout.CheckInside(glyphs, bounds)
            and label:GetStringAdvance(label:GetText()) <= bounds.right - glyphs.left + 1
        previous = bounds
    end
    qa.check('layout', arranged)
    qa.check('labels', readable)
    qa.capture('preview', stack)
    press(toggle)
    qa.check('hide', IsDestroyed(box) and toggle:GetText() == text('claretui.preview.show'))
    qa.capture('hidden', stack)
    menu.Open()
    WaitSeconds(0.6)
    qa.check('close', not core.IsMenuOpen())
end
