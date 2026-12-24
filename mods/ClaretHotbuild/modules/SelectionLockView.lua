local Group = import('/lua/maui/group.lua').Group
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local Helpers = import('/lua/maui/layouthelpers.lua')
local World = import('/lua/ui/game/worldview.lua')
local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local Fade = import('/mods/ClaretCore/modules/MarkerFade.lua')

local function Padlock(parent)
    local icon = Bitmap(parent)
    icon:DisableHitTest()
    icon.Depth:Set(function() return parent.Depth() + 1 end)
    return icon
end

function Create(owner, gameMain, controller, fail, revoke, markerLayout, lockScale)
    local root = Group(owner)
    root:DisableHitTest()
    root.Left:Set(owner.Left)
    root.Top:Set(owner.Top)
    root.Right:Set(owner.Right)
    root.Bottom:Set(owner.Bottom)
    root.Depth:Set(function() return owner.Depth() + 80 end)

    local alive = true
    local hookedView, wrapper, previous
    local markers = {}
    local frameView, frameLeft, frameTop, frameWidth, frameHeight
    local markerWidth, markerHeight, offsetX, offsetY
    local frameArmy, focusToken, expectedFocus, focusFrames
    local addFocus = rawget(_G, 'AddOnSyncHashedCallback')
    local removeFocus = rawget(_G, 'RemoveOnSyncHashedCallback')
    local function FocusId() return 'ClaretHotbuild.LockView.' .. tostring(focusToken) end
    local function UnsubscribeFocus()
        if focusToken then
            local id = FocusId()
            focusToken = nil
            removeFocus('FocusArmyChanged', id)
        end
    end
    local visible = false
    local frameDelta

    local function Unhook()
        local view, installed, old = hookedView, wrapper, previous
        hookedView, wrapper, previous = nil, nil, nil
        if view and not IsDestroyed(view) and view.HandleEvent == installed then
            view.HandleEvent = old
        end
    end

    local function Hook(view)
        if hookedView == view then return end
        Unhook()
        if not view or IsDestroyed(view) then return end
        local old = view.HandleEvent
        if type(old) ~= 'function' then return end
        local function HandleEvent(self, event)
            local result = old(self, event)
            if result then return result end
            if alive and visible and hookedView == view and wrapper == HandleEvent
                and World.viewLeft == view and not IsDestroyed(view)
                and controller:HasLocks() and event and event.Type == 'ButtonDClick' then
                local ok, handled = pcall(controller.DoubleClick, controller, view, event)
                if not ok then fail(handled)
                elseif handled then return true end
            end
            return result
        end
        hookedView, wrapper, previous = view, HandleEvent, old
        view.HandleEvent = HandleEvent
    end

    local function ClearMarkers()
        for id, marker in pairs(markers) do
            if not IsDestroyed(marker.icon) then marker.icon:Destroy() end
            markers[id] = nil
        end
    end

    local function Point(unit)
        local position = unit:GetInterpolatedPosition()
        local point = position and frameView:Project(position)
        if point and point.x >= 0 and point.x < frameWidth
            and point.y >= 0 and point.y < frameHeight
        then return point end
    end

    local function Paint(marker, point, target)
        local icon = marker.icon
        local created = not marker.size
        if marker.size ~= markerWidth then
            icon.Width:Set(markerWidth)
            icon.Height:Set(markerHeight)
            marker.size = markerWidth
        end
        icon.Left:Set(math.max(frameLeft, math.min(frameLeft + frameWidth - markerWidth,
            math.floor(frameLeft + point.x + offsetX))))
        icon.Top:Set(math.max(frameTop, math.min(frameTop + frameHeight - markerHeight,
            math.floor(frameTop + point.y + offsetY))))
        if created then icon:SetTexture('/mods/ClaretHotbuild/textures/selection-lock.png', 0) end
        local alpha = Fade.Apply(marker, icon, target, frameDelta)
        icon:Show()
        return alpha
    end

    local function Visit(id, unit)
        local marker = markers[id]
        if marker then marker.seen = true end
        local point = Point(unit)
        if not point then
            if marker then marker.icon:Hide(); marker.alpha = nil end
            return
        end
        if not marker then
            marker = { icon = Padlock(root), seen = true }
            markers[id] = marker
        end
        marker.unit = unit
        Paint(marker, point, 1)
    end

    local function Update(delta)
        if not alive or IsDestroyed(root) then return end
        local army = GetFocusArmy()
        if expectedFocus ~= nil and expectedFocus ~= army then
            -- A native change can be announced before the getter settles.
            -- Do not scan units, project old positions or poll indefinitely.
            focusFrames = math.max(0, focusFrames - 1)
            if focusFrames == 0 then root:SetNeedsFrameUpdate(false) end
            return
        end
        expectedFocus = nil
        if frameArmy ~= army then
            ClearMarkers()
            frameArmy = army
        end
        local view = World.viewLeft
        if view and IsDestroyed(view) then view = nil end
        if not view or gameMain.gameUIHidden or view:IsHidden() then
            if visible then
                for _, marker in pairs(markers) do marker.icon:Hide() end
            end
            visible = false
            frameView = nil
            if not controller:HasLocks() then
                ClearMarkers()
                root:SetNeedsFrameUpdate(false)
            end
            return
        end
        if frameView and frameView ~= view then ClearMarkers() end
        Hook(view)
        visible = true
        frameView = view
        frameDelta = delta
        frameLeft, frameTop = view.Left(), view.Top()
        frameWidth, frameHeight = view.Right() - frameLeft, view.Bottom() - frameTop
        local pixel = Helpers.GetPixelScaleFactor()
        local percent = lockScale and lockScale:Get()
        if type(percent) ~= 'number' or not (percent >= 50 and percent <= 200) then percent = 100 end
        markerWidth = math.max(1, math.floor(Theme.Metrics.secondaryText * pixel * percent / 100))
        markerHeight = markerWidth
        offsetX, offsetY = -markerWidth / 2, math.floor(4 * pixel)
        if markerLayout then
            local x, y = markerLayout.Get('hotbuild:lock')
            if x then offsetX, offsetY = x * pixel - markerWidth / 2, y * pixel - markerHeight / 2 end
        end
        for _, marker in pairs(markers) do
            marker.seen = false
        end
        controller:Visit(Visit)
        for id, marker in pairs(markers) do
            if not marker.seen then
                local point = marker.unit and controller:CanFade(id, marker.unit) and Point(marker.unit)
                if not point or Paint(marker, point, 0) == 0 then
                    if not IsDestroyed(marker.icon) then marker.icon:Destroy() end
                    markers[id] = nil
                end
            end
        end
        if not controller:HasLocks() and not next(markers) then
            visible = false
            root:SetNeedsFrameUpdate(false)
        end
    end

    local function GuardedUpdate(_, delta)
        local ok, err = pcall(Update, delta)
        if not ok then fail(err); return false end
        return true
    end
    root.OnFrame = GuardedUpdate
    local oldDestroy = root.OnDestroy
    root.OnDestroy = function(self)
        if revoke then revoke() end
        alive = false
        local unsubscribed, subscriptionError = pcall(UnsubscribeFocus)
        local detached, detachError = pcall(Unhook)
        local cleared, clearError = pcall(ClearMarkers)
        if oldDestroy then oldDestroy(self) end
        if not unsubscribed then fail(subscriptionError)
        elseif not detached then fail(detachError)
        elseif not cleared then fail(clearError) end
    end
    root:SetNeedsFrameUpdate(false)

    local result = {}
    function result:IsReady()
        return alive and not IsDestroyed(root) and not IsDestroyed(owner)
    end
    local function Wake()
        if not alive or IsDestroyed(root) then return end
        if expectedFocus ~= nil and expectedFocus ~= GetFocusArmy() then return end
        if controller:HasLocks() or next(markers) then
            Update()
            if controller:HasLocks() or next(markers) then root:SetNeedsFrameUpdate(true) end
        else
            visible = false
            ClearMarkers()
            root:SetNeedsFrameUpdate(false)
        end
    end
    function result:Wake()
        local ok, err = pcall(Wake)
        if not ok then fail(err) end
    end
    function result:Destroy()
        if not alive then return end
        alive = false
        if not IsDestroyed(root) then
            root:Destroy()
        else
            UnsubscribeFocus()
            Unhook()
            ClearMarkers()
        end
    end
    -- A parked army has no frame driver. Wake it on stock focus notification;
    -- key actions still wake normally when an optional host lacks this event.
    if type(addFocus) == 'function' and type(removeFocus) == 'function' then
        focusToken = {}
        local function FocusChanged(data)
            if not alive or IsDestroyed(root) then return end
            expectedFocus = type(data) == 'table' and type(data.new) == 'number' and data.new or nil
            controller:FocusChanged(expectedFocus)
            if expectedFocus ~= nil and expectedFocus ~= GetFocusArmy() then
                -- Drop old markers immediately. Later real focus/key events
                -- can wake again if publication takes longer than this budget.
                focusFrames = 8
                ClearMarkers()
                visible = false
                root:SetNeedsFrameUpdate(true)
            else
                result:Wake()
            end
        end
        local ok, reason = pcall(addFocus, function(data)
            local success, problem = pcall(FocusChanged, data)
            if not success then fail(problem) end
        end, 'FocusArmyChanged', FocusId())
        if not ok then result:Destroy(); error(reason, 0) end
    end
    return result
end
