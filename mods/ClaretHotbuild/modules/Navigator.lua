-- Small in-menu page switcher for Hotbuild settings.
-- `pages` is an ordered array of { id, title, description?, open(parent, layout) }.
-- Restores the page ID from optional session memory; each page opener returns its
-- embedded editor control and may expose CanLeave(intent, continueFn).
function Create(parent, layout, pages, memory)
    if type(parent) ~= 'userdata' and type(parent) ~= 'table' then return nil end
    if type(layout) ~= 'table' or type(layout.scale) ~= 'number' then return nil end
    if type(pages) ~= 'table' or table.getn(pages) < 1 then return nil end

    local Theme = import('/mods/ClaretCore/modules/Theme.lua')
    local Localization = ReUI.ClaretCore and ReUI.ClaretCore.Localization or {
        Text = function(key) return key end,
        Subscribe = function() end,
        Unsubscribe = function() end,
    }
    local C = Theme.Colors
    local Group = import('/lua/maui/group.lua').Group
    local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
    local UI = import('/lua/ui/uiutil.lua')
    local Helpers = import('/lua/maui/layouthelpers.lua')
    local scale = layout.scale
    local L = ReUI.UI.FloorLayouter(scale)
    local pixel = Helpers.GetPixelScaleFactor()
    local ratio = scale / pixel
    local width, height = 1080, 984
    local navHeight, navGap = 48, 8
    local tabsWidth = width - 192
    local childHeight = height - navHeight - navGap - 8
    local childScale = scale * childHeight / 920
    local childWidth = width * childScale / scale
    local childLeft = (width - childWidth) / 2
    local root = Group(parent)
    root:DisableHitTest()
    memory = type(memory) == 'table' and memory or {}
    local state = { index = 1, serial = 0, child = nil, disposed = false }

    local function Surface(owner, x, y, w, h, color)
        local control = Bitmap(owner)
        control:SetSolidColor(color or C.surface)
        L(control):AtLeftTopIn(owner, x, y):Width(w):Height(h)
        return control
    end
    local function Text(owner, value, x, y, size, color)
        if type(value)=='string' and string.sub(value,1,9)=='hotbuild.' then value=Localization.Text(value) end
        local control = UI.CreateText(owner, value or '', size * ratio, Theme.Fonts.body)
        control:SetColor(color or C.text)
        control:DisableHitTest()
        L(control):AtLeftTopIn(owner, x, y)
        return control
    end

    local ok, err = pcall(function()
        L(root):AtLeftTopIn(parent, 0, 0):Width(width):Height(height)
        local nav = {}
        local content = Group(root)
        content:DisableHitTest()
        L(content):AtLeftTopIn(root, childLeft, navHeight + navGap):Width(childWidth):Height(childHeight)

        local function SetSelected(index)
            for i, item in ipairs(nav) do
                local active = i == index
                item.control:SetSolidColor(active and C.selected or C.raised)
                item.outline(active and C.selectedBorder or C.border)
                item.label:SetColor(active and C.accentText or C.text)
            end
        end

        local function Open(index)
            if state.disposed or not pages[index] then return end
            state.index = index
            memory.pageId = pages[index].id
            state.height = nil
            if layout.setHeight then layout.setHeight(nil) end
            SetSelected(index)
            if state.child then state.child:Destroy(); state.child = nil end
            if pages[index].open then
                local child = pages[index].open(content, { scale = childScale, setHeight = function(childHeightValue)
                    if not state.disposed and state.index == index and layout.setHeight then
                        state.height = childHeightValue and (navHeight+navGap+childHeightValue*childScale/scale) or nil
                        if not state.tour then layout.setHeight(state.height) end
                    end
                end })
                state.child = child
            end
        end

        -- Keep the actual page, including its draft and dialogs, mounted while
        -- the tutorial uses a separate viewport and its own sample data.
        local toggle = Surface(root, tabsWidth, 0, width-tabsWidth-6, navHeight, C.surface)
        local edge = Theme.Outline(toggle, L, width-tabsWidth-6, navHeight, C.selectedBorder)
        local caption = Text(toggle, 'hotbuild.tour.open', 0, 0, Theme.Metrics.buttonText, C.accentText)
        L(caption):AtCenterIn(toggle)
        local function UpdateToggle()
            caption:SetText(Localization.Text(state.tour and 'hotbuild.tour.exit' or 'hotbuild.tour.open'))
            toggle:SetSolidColor(state.tour and C.selected or C.surface)
            edge(C.selectedBorder)
        end
        local function SelectPage(id)
            for i,page in ipairs(pages) do
                if page.id==id then SetSelected(i); return end
            end
            SetSelected(0)
        end
        local function CloseTour()
            if not state.tour then return end
            local tour = state.tour
            state.tour = nil
            if state.escape then state.escape.PopEscapeHandler(); state.escape=nil end
            tour:Destroy()
            if state.disposed then return end
            content:Show()
            SetSelected(state.index)
            UpdateToggle()
            if layout.setHeight then layout.setHeight(state.height) end
            if state.child and state.child.AfterParentShow then state.child:AfterParentShow() end
        end
        state.CloseTour = CloseTour
        local function StartTour()
            local tour = Group(root)
            state.tour = tour
            tour:DisableHitTest()
            L(tour):AtLeftTopIn(root,childLeft,navHeight+navGap):Width(childWidth):Height(childHeight)
            tour.Depth:Set(function() return content.Depth()+160 end)
            content:Hide()
            if layout.setHeight then layout.setHeight(nil) end
            UpdateToggle()
            local success, failure = pcall(function()
                local guide = import('/mods/ClaretHotbuild/modules/Tutorial.lua')
                guide.Open(tour,childScale,SelectPage,CloseTour,pages[state.index].id)
                local escape = import('/lua/ui/dialogs/eschandler.lua')
                escape.PushEscapeHandler(function() CloseTour(); return true end)
                state.escape = escape
            end)
            if not success then
                CloseTour()
                WARN('[Claret Hotbuild] Tutorial could not open: '..tostring(failure))
            end
        end
        toggle.HandleEvent=function(self,event)
            if state.disposed then return true end
            if event.Type=='MouseEnter' then self:SetSolidColor(C.hover); edge(C.accentText)
            elseif event.Type=='MouseExit' or event.Type=='ButtonRelease' then UpdateToggle()
            elseif event.Type=='ButtonPress' and event.Modifiers and event.Modifiers.Left then
                self:SetSolidColor(C.pressed)
                if state.tour then CloseTour() else StartTour() end
            end
            return true
        end

        local function AttemptLeave(intent, action, continuation)
            CloseTour()
            local child = state.child
            if not (child and child.CanLeave) then action(); if continuation then continuation(true) end; return end
            state.serial = state.serial + 1
            local serial = state.serial
            local completed = false
            local function Continue(allowed)
                if completed then return end
                completed = true
                if serial ~= state.serial or state.disposed or state.child ~= child then return end
                if allowed then action() end
                if continuation then continuation(allowed) end
            end
            local allowed
            local success, leaveError = pcall(function() allowed = child.CanLeave(intent, Continue) end)
            if not success then
                state.serial = state.serial + 1
                WARN('[Claret Hotbuild] Navigation leave check failed: ' .. tostring(leaveError))
                if continuation then continuation(false) end
            elseif allowed then
                Continue(true)
            end
        end

        for i, page in ipairs(pages) do
            local pageIndex, pageId = i, page.id
            local w = tabsWidth / table.getn(pages)
            local x = (i - 1) * w
            local control = Surface(root, x, 0, w - 6, navHeight, C.raised)
            local outline = Theme.Outline(control, L, w - 6, navHeight)
            local label = Text(control, page.titleKey and Localization.Text(page.titleKey) or page.title or page.id, 8, 0, 15, C.text)
            L(label):AtCenterIn(control)
            local item = { control = control, outline = outline, label = label }
            control.HandleEvent = function(self, event)
                if state.tour then
                    if event.Type=='ButtonPress' and event.Modifiers and event.Modifiers.Left then
                        state.tour.GoPage(pageId)
                    end
                    return true
                end
                if event.Type == 'MouseEnter' and pageIndex ~= state.index then self:SetSolidColor(C.hover)
                elseif event.Type == 'MouseExit' and pageIndex ~= state.index then self:SetSolidColor(C.raised)
                elseif event.Type == 'ButtonPress' and not (event.Modifiers and event.Modifiers.Right) and pageIndex ~= state.index then
                    AttemptLeave('page:' .. tostring(pageId), function() Open(pageIndex) end)
                end
                return true
            end
            nav[i] = item
        end

        Localization.Subscribe(root,function()
            if state.disposed then return end
            for index,page in ipairs(pages) do
                if nav[index] then nav[index].label:SetText(page.titleKey and Localization.Text(page.titleKey) or page.title or page.id) end
            end
            UpdateToggle()
            if state.tour then state.tour.OnLanguageChanged() end
            if state.child and state.child.OnLanguageChanged then state.child.OnLanguageChanged() end
        end)

        state.child = nil
        state.AttemptLeave = AttemptLeave
        local initialIndex = 1
        if type(memory.pageId) == 'string' then
            for index, page in ipairs(pages) do
                if page.id == memory.pageId then initialIndex = index; break end
            end
        end
        -- The host is still hidden while the section is constructed. Building an
        -- embedded editor there leaves size-only Maui controls with a circular
        -- Left/Top chain, so the remembered page is built once it is on screen.
        state.OpenInitial = function()
            if state.opened or state.disposed then return end
            state.opened = true
            Open(initialIndex)
        end
    end)
    if not ok then root:Destroy(); error(err) end

    local oldDestroy = root.OnDestroy
    root.OnDestroy = function(self)
        state.disposed = true
        Localization.Unsubscribe(root)
        state.CloseTour()
        state.serial = state.serial + 1
        local child = state.child
        state.child = nil
        if child then child:Destroy() end
        oldDestroy(self)
    end
    root.CanLeave = function(intent, continueFn)
        local answered = false
        local allowed
        state.AttemptLeave(intent, function() allowed = true end, function(result)
            answered = true
            if continueFn then continueFn(result) end
        end)
        if answered then return allowed end
        return false
    end
    root.OnKeyboardEvent = function(event)
        if not state.tour and state.child and state.child.OnKeyboardEvent then state.child.OnKeyboardEvent(event) end
    end
    root.AfterParentShow = function()
        if state.OpenInitial then state.OpenInitial() end
        if state.child and state.child.AfterParentShow then
            state.child:AfterParentShow()
        end
    end
    root.RequestClose = function()
        if state.tour then state.CloseTour()
        elseif state.child and state.child.RequestClose then state.child.RequestClose() end
    end
    return root
end
