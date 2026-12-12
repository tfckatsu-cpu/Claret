-- Opt-in only. Call Start with the game main module; call Stop to detach.
-- These wrappers support the stock four-argument and one-argument signatures.
local current = nil
local sequence = 0
local transitioning = false

local function describe(list)
    if list == nil then
        return 'nil'
    end
    if type(list) ~= 'table' then
        return 'unavailable'
    end
    local ids = {}
    for _, unit in ipairs(list) do
        local ok, id = pcall(function() return unit:GetEntityId() end)
        if ok and (type(id) == 'number' or type(id) == 'string') then
            table.insert(ids, tostring(id))
        else
            table.insert(ids, '?')
        end
    end
    return '[' .. table.concat(ids, ',') .. ']'
end

local function timestamp()
    local clock = rawget(_G, 'GetSystemTimeSeconds')
    if type(clock) == 'function' then
        local ok, value = pcall(clock)
        if ok and type(value) == 'number' then
            return tostring(value)
        end
    end
    return 'unavailable'
end

local function emit(state, phase, name, depth, old, new, added, removed, changed)
    pcall(function()
        sequence = sequence + 1
        local text = '[ClaretQoL][selection-trace] seq=' .. tostring(sequence)
            .. ' depth=' .. tostring(depth) .. ' ' .. phase .. ' ' .. name
            .. ' time=' .. timestamp()
        if phase == 'enter' then
            text = text .. ' old=' .. describe(old) .. ' new=' .. describe(new)
                .. ' added=' .. describe(added) .. ' removed=' .. describe(removed)
        elseif phase == 'exit' and name == 'DeselectSelens' then
            text = text .. ' result=' .. describe(new) .. ' changed=' .. tostring(changed)
        end
        LOG(text)
    end)
end

local function restore(state)
    state.active = false
    local restoredSelection = pcall(function()
        if state.main.OnSelectionChanged == state.selectionWrapper then
            state.main.OnSelectionChanged = state.selection
            if state.main.OnSelectionChanged == state.selectionWrapper then error('selection trace restore failed') end
        end
    end)
    local restoredFilter = pcall(function()
        if state.main.DeselectSelens == state.deselectWrapper then
            state.main.DeselectSelens = state.deselect
            if state.main.DeselectSelens == state.deselectWrapper then error('filter trace restore failed') end
        end
    end)
    local checked, detached = pcall(function()
        return state.main.OnSelectionChanged ~= state.selectionWrapper
            and state.main.DeselectSelens ~= state.deselectWrapper
    end)
    if restoredSelection and restoredFilter and checked and detached then
        current = nil
        return true
    end
    return false
end

function Start(gameMain)
    if current or transitioning then
        return false
    end
    if type(gameMain) ~= 'table' then
        return false
    end
    transitioning = true
    local read, selection, deselect = pcall(function()
        return gameMain.OnSelectionChanged, gameMain.DeselectSelens
    end)
    if not read or type(selection) ~= 'function' or type(deselect) ~= 'function' then
        transitioning = false
        return false
    end
    local state = {
        main = gameMain,
        selection = selection,
        deselect = deselect,
        depth = 0,
        active = false,
    }
    state.selectionWrapper = function(old, new, added, removed)
        if not state.active then
            return state.selection(old, new, added, removed)
        end
        state.depth = state.depth + 1
        local depth = state.depth
        emit(state, 'enter', 'OnSelectionChanged', depth, old, new, added, removed)
        local ok, result = pcall(state.selection, old, new, added, removed)
        if state.active then
            emit(state, ok and 'exit' or 'error', 'OnSelectionChanged', depth)
        end
        state.depth = state.depth - 1
        if not ok then
            error(result, 0)
        end
        return result
    end
    state.deselectWrapper = function(selection)
        if not state.active then
            return state.deselect(selection)
        end
        state.depth = state.depth + 1
        local depth = state.depth
        emit(state, 'enter', 'DeselectSelens', depth, nil, selection)
        local ok, first, second = pcall(state.deselect, selection)
        if state.active then
            emit(state, ok and 'exit' or 'error', 'DeselectSelens', depth, nil, first, nil, nil, second)
        end
        state.depth = state.depth - 1
        if not ok then
            error(first, 0)
        end
        return first, second
    end
    current = state
    local installed = pcall(function()
        gameMain.OnSelectionChanged = state.selectionWrapper
        if gameMain.OnSelectionChanged ~= state.selectionWrapper then error('selection trace install failed') end
        gameMain.DeselectSelens = state.deselectWrapper
        if gameMain.DeselectSelens ~= state.deselectWrapper then error('filter trace install failed') end
        if gameMain.OnSelectionChanged ~= state.selectionWrapper
            or gameMain.DeselectSelens ~= state.deselectWrapper then error('selection trace ownership changed') end
    end)
    if not installed then
        restore(state)
        transitioning = false
        return false
    end
    state.active = true
    transitioning = false
    return true
end

function Stop()
    local state = current
    if not state or transitioning or state.depth ~= 0 then
        return false
    end
    transitioning = true
    local restored = restore(state)
    transitioning = false
    return restored
end

function Marker(label)
    local state = current
    if not state or not state.active or transitioning then
        return false
    end
    pcall(function()
        sequence = sequence + 1
        local value = type(label) == 'string' and label or '<non-string>'
        LOG('[ClaretQoL][selection-trace] seq=' .. tostring(sequence)
            .. ' depth=' .. tostring(state.depth) .. ' marker ' .. value
            .. ' time=' .. timestamp())
    end)
    return true
end
