-- Local, explicit diagnostic only; not imported by the mod. Do not ship.
-- UI_Lua import('/mods/ClaretQoL/modules/SelectionGestureProbe.lua').Arm()
local used = false
local key = 'ClaretQoLBuilderGestureProbe'
local limit = 12
local deadline = 20

function Arm()
    if used then return false end
    used = true
    local world, view, owner, observable, original, wrapper
    local active, observed = true, false
    local phase, button = 'idle', nil
    local handlerDepth = 0
    local rows = {}

    local function Close(reason, ownerDying)
        if not active then return end
        active = false
        if observable then
            pcall(function() observable:AddObserver(nil, key) end)
        end
        if wrapper then
            pcall(function()
                if not IsDestroyed(view) and view.HandleEvent == wrapper then view.HandleEvent = original end
            end)
        end
        if owner and not ownerDying then
            pcall(function() if not IsDestroyed(owner) then owner:Destroy() end end)
        end
        local status = reason == 'complete' and 'observed' or 'inconclusive'
        LOG('[Claret][builder-gesture] ' .. status .. ' ' .. reason .. ' ' .. table.concat(rows, '; '))
    end

    local function Safe(fn, value)
        if not active then return end
        local ok, marker = pcall(fn, value)
        if ok then return marker end
        pcall(Close, 'probe-failure')
    end

    local function Current()
        if IsDestroyed(view) then Close('view-destroyed')
        elseif not rawequal(world.viewLeft, view) then Close('view-replaced')
        elseif view.HandleEvent ~= wrapper then Close('handler-replaced') end
        return active
    end

    local function Record(message)
        local count = table.getn(rows)
        if count >= limit then Close('record-cap'); return end
        rows[count + 1] = tostring(count + 1) .. ':' .. message
    end

    local function Count(info, name)
        local roster = type(info) == 'table' and rawget(info, name)
        return type(roster) == 'table' and tostring(table.getn(roster)) or '?'
    end

    local function Observe(info)
        if not Current() then return end
        if phase ~= 'idle' then observed = true end
        local boundary = handlerDepth > 0 and '/lua' or '/outside'
        Record('selection@' .. phase .. boundary .. ' +' .. Count(info, 'added') .. ' -' .. Count(info, 'removed'))
    end

    local function Flag(modifiers, name)
        local value = modifiers and modifiers[name]
        if value == true then return '1' end
        if value == false then return '0' end
        return value == nil and '-' or '?'
    end

    local function Before(event)
        if not Current() or not event then return end
        local modifiers = event.Modifiers
        if phase == 'idle' and event.Type == 'ButtonPress' and modifiers
            and modifiers.Left and modifiers.Shift and not (modifiers.Right or modifiers.Middle) then
            phase, button = 'press', event.KeyCode
            Record('press-in')
            return 'press'
        elseif phase == 'held' and event.Type == 'ButtonRelease'
            and ((button ~= nil and button == event.KeyCode) or (modifiers and modifiers.Left)) then
            phase = 'release'
            Record('release-in')
            return 'release'
        elseif event.Type == 'ButtonPress' or event.Type == 'ButtonRelease' then
            Record('unmatched-' .. event.Type .. '@' .. phase
                .. ' L=' .. Flag(modifiers, 'Left') .. ' S=' .. Flag(modifiers, 'Shift'))
        end
    end

    local function Complete()
        if Current() then Close(observed and 'complete' or 'no-visible-notification') end
    end

    local function After(marker)
        if not Current() then return end
        Record(marker .. '-return')
        if not active then return end
        if marker == 'press' then
            phase = 'held'
        else
            phase = 'post-release'
            ForkThread(function()
                WaitFrames(2)
                Safe(Complete)
            end)
        end
    end

    local ok = pcall(function()
        world = import('/lua/ui/game/worldview.lua')
        view = world.viewLeft
        if not view or IsDestroyed(view) then Close('no-live-left-view'); return end
        original = view.HandleEvent
        if type(original) ~= 'function' then Close('no-handler'); return end
        observable = import('/lua/ui/game/gamemain.lua').ObserveSelection
        local Group = import('/lua/maui/group.lua').Group
        owner = Group(GetFrame(0))
        owner:DisableHitTest()
        local onDestroy = owner.OnDestroy
        owner.OnDestroy = function(self)
            pcall(Close, 'frame-destroyed', true)
            if onDestroy then return onDestroy(self) end
        end
        wrapper = function(self, event)
            if not active then return original(self, event) end
            local marker = Safe(Before, event)
            if not active then return original(self, event) end
            -- The FAF WorldView.HandleEvent ABI has one handled result.
            handlerDepth = handlerDepth + 1
            local forwarded, handled = pcall(original, self, event)
            handlerDepth = handlerDepth - 1
            if not forwarded then
                pcall(Close, 'handler-failure')
                error(handled, 0)
            end
            if marker then Safe(After, marker) end
            return handled
        end
        view.HandleEvent = wrapper
        observable:AddObserver(function(info) Safe(Observe, info) end, key)
        ForkThread(function()
            WaitSeconds(deadline)
            if active then Safe(function() if Current() then Close('timeout') end end) end
        end)
        LOG('[Claret][builder-gesture] armed for one left Shift drag')
    end)
    if not ok then pcall(Close, 'arm-failure') end
    return active
end
