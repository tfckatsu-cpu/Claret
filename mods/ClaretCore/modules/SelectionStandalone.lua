-- Only the verified no-Hotbuild branch can receive a standalone policy.
-- Register during Main, then attach input after the interface exists.
local selection = import('/mods/ClaretCore/modules/SelectionService.lua')
local path = '/lua/ui/game/gamemain.lua'

function Install(core, validRoster)
    local policy, active, target, ignored, focusId
    local sealed, closed, filterBound, selectionBound = false, false, false, false
    local removeFocus

    local function Destroy()
        closed = true
        local previous = active
        active, policy = nil, nil
        if focusId then
            pcall(removeFocus, 'FocusArmyChanged', focusId)
            focusId = nil
        end
        if previous then
            local ok, err = pcall(previous.Destroy, previous)
            if not ok then WARN('[ClaretCore] Selection teardown: ' .. tostring(err)) end
        end
    end

    local function Fail(err)
        Destroy()
        WARN('[ClaretCore] Smart selection unavailable: ' .. tostring(err))
    end

    local function Register(builder)
        if closed or sealed or policy or not validRoster() or type(builder) ~= 'table'
            or type(builder.Capture) ~= 'function' or type(builder.Apply) ~= 'function'
            or type(builder.IsCurrent) ~= 'function' then return false end
        policy = builder
        core.Hook(path, 'DeselectSelens', function(original, module)
            sealed = true
            if filterBound or type(original) ~= 'function' or (target and target ~= module) then
                Destroy()
                return original
            end
            target, filterBound = module, true
            return function(units)
                if active then return active:ObserveFilter(original, units) end
                return original(units)
            end
        end)
        core.Hook(path, 'OnSelectionChanged', function(original, module)
            sealed = true
            if selectionBound or type(original) ~= 'function' or (target and target ~= module) then
                Destroy()
                return original
            end
            target, selectionBound = module, true
            return function(old, new, added, removed)
                if active then return active:ObserveSelection(original, ignored(), old, new, added, removed) end
                return original(old, new, added, removed)
            end
        end)
        return true
    end

    local function Start(owner, api)
        sealed = true
        if closed or not policy or active then return end
        if not filterBound or not selectionBound or not validRoster() or target ~= import(path)
            or type(rawget(target, 'IsIgnoredSelection')) ~= 'function' then
            Fail('selection hooks or roster changed')
            return
        end
        if GetFocusArmy() < 1 then return end
        ignored = target.IsIgnoredSelection
        local commands = import('/lua/ui/game/commandmode.lua')
        local config = selection.Configure(api, target, commands, {
            Owner = owner, Builder = policy, Notify = function() end, Fail = Fail,
        })
        active = selection.Create(config)
        local addFocus = rawget(_G, 'AddOnSyncHashedCallback')
        removeFocus = rawget(_G, 'RemoveOnSyncHashedCallback')
        if type(addFocus) == 'function' and type(removeFocus) == 'function' then
            focusId = 'ClaretCore.Selection.' .. tostring(active)
            addFocus(function(data)
                if active then
                    local army = type(data) == 'table' and type(data.new) == 'number' and data.new or nil
                    active:FocusChanged(army)
                end
            end, 'FocusArmyChanged', focusId)
        end
        LOG('[ClaretCore] Smart selection active without Hotbuild')
    end

    return {
        RegisterPolicy = Register,
        Start = function(owner, api)
            local ok, err = pcall(Start, owner, api)
            if not ok then Fail(err) end
        end,
        SelectExplicit = function(army, roster)
            if not active then return nil end
            return active:SelectExplicitRoster(army, roster)
        end,
        Destroy = Destroy,
    }
end
