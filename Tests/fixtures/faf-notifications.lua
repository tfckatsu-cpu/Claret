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
    local setting = find('claretui.notifications.hq_enabled')
    qa.check('notifications', not setting:IsHidden())
    local preview = find('claretui.preview.name')
    local box = preview:GetParent()
    qa.capture('menu')
    qa.check('show', not preview:IsHidden() and not box:IsHidden())
    local alerts = {}
    local off = find('claretui.preview.off')
    for _, label in ipairs(labels) do
        if label:GetParent() == box and label ~= preview and label ~= off then
            table.insert(alerts, label)
        end
    end
    qa.check('cards', table.getn(alerts) == 3)
    local frame = qa.layout.ReadRect(qa.frame)
    local stack = qa.rect('stack', box)
    local arranged = qa.layout.CheckInside(stack, frame)
        and qa.layout.CheckSeparate(stack, qa.rect('setting', setting:GetParent()))
    local readable = true
    local previous
    for i, label in ipairs(alerts) do
        local glyphs = qa.rect('label' .. i, label)
        arranged = arranged and qa.layout.CheckInside(glyphs, stack)
            and (not previous or (previous.bottom < glyphs.top and qa.layout.CheckSeparate(previous, glyphs)))
        readable = readable and not label:IsHidden() and label:GetAlpha() > 0
            and label:GetText() ~= '' and label:GetStringAdvance(label:GetText()) <= stack.right - glyphs.left + 1
        previous = glyphs
    end
    qa.check('layout', arranged)
    qa.check('labels', readable)
    qa.capture('preview', stack)
    press(notifications)
    qa.check('hide', IsDestroyed(box) and IsDestroyed(setting))
    qa.capture('hidden', stack)
    menu.Open()
    WaitSeconds(0.6)
    qa.check('close', not core.IsMenuOpen())
end
