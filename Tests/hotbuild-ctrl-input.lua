-- QoL Ctrl input behavior, isolated from the rest of the UI.
table.getn = function(value) return #value end

local hooks = {}
local behaviors = {}
local startBehaviors = {}
local runGunshipSelection
local selectorCalls = 0
local selected = {}
local commandMode = false
local commandData
local issuedModeData
local heldControl = true
local active = true
local scheduled = {}
local startedModes = {}
local waitCount = 0

local commandModule = {
    AddEndBehavior = function(callback) table.insert(behaviors, callback) end,
    AddStartBehavior = function(callback) table.insert(startBehaviors, callback) end,
    GetCommandMode = function() return {commandMode, commandData} end,
    StartCommandMode = function(mode, data)
        table.insert(startedModes, {mode, data})
        commandMode = mode
        commandData = data
        for _, behavior in ipairs(startBehaviors) do behavior(mode, data) end
    end,
}

local reui = {
    Core = {
        Hook = function(path, name, decorator)
            hooks[path .. ':' .. name] = decorator
        end,
    },
}

local environment = setmetatable({
    ReUI = reui,
    import = function(path)
        assert(path == '/lua/ui/game/commandmode.lua', 'unexpected import ' .. tostring(path))
        return commandModule
    end,
    IsKeyDown = function(key) return key == 'Control' and heldControl end,
    GetSelectedUnits = function() return selected end,
    ForkThread = function(callback) table.insert(scheduled, callback) end,
    WaitFrames = function(frames)
        assert(frames == 1)
        waitCount = waitCount + 1
    end,
}, {__index=_G})

local module = setmetatable({}, {__index=environment})
assert(loadfile('../mods/ClaretQoL/modules/CtrlInput.lua', 't', module))()

local invalidate = module.Install(reui, function() return active end, true)
assert(not hooks['/lua/ui/controls/worldview.lua:WorldView'], 'Ctrl input does not intercept world view clicks')

local issuedHook = assert(hooks['/lua/ui/game/commandmode.lua:OnCommandIssued'])
local function issue(command)
    local originalCalls = 0
    local original = function(value)
        originalCalls = originalCalls + 1
        if value.CommandType ~= 'None' then
            commandMode = false
            commandData = nil
            for _, behavior in ipairs(behaviors) do
                behavior('order', issuedModeData)
            end
        end
        return 'original-result'
    end
    local wrapper = issuedHook(original)
    local result = wrapper(command)
    assert(originalCalls == 1 and result == 'original-result',
        'the original command handler still runs exactly once')
end

local function issueMove(units, data)
    selected = units
    commandMode = 'order'
    commandData = data or {name='RULEUCC_Move'}
    issuedModeData = commandData
    issue({CommandType='Move',Units=units})
end

local function flushScheduled()
    local pending = scheduled
    scheduled = {}
    for _, callback in ipairs(pending) do callback() end
end

local first = {GetEntityId=function() return 101 end}
local second = {GetEntityId=function() return 102 end}
issueMove({first})
assert(#scheduled == 1, 'an issued Ctrl-Move schedules a deferred rearm')
flushScheduled()
assert(waitCount == 1 and #startedModes == 1
    and startedModes[1][1] == 'order'
    and startedModes[1][2].name == 'RULEUCC_Move',
    'ordinary Ctrl-Move reopens its cursor after the command ends')

commandMode = false
local before = #startedModes
issueMove({first}, {name='RULEUCC_Move',claretHotbuildReplacingMove=true})
flushScheduled()
assert(#startedModes == before, 'Hotbuild replacement marker suppresses Ctrl-Move rearm')

commandMode = false
issueMove({first})
heldControl = false
flushScheduled()
assert(#startedModes == before, 'releasing Ctrl before the deferred rearm prevents it')
heldControl = true

commandMode = false
issueMove({first})
selected = {second}
flushScheduled()
assert(#startedModes == before, 'changing selection before rearm prevents stale Move')

commandMode = false
issueMove({first})
commandMode = 'order'
commandData = {name='RULEUCC_Attack'}
flushScheduled()
assert(#startedModes == before, 'an active replacement order prevents Move from taking over')

commandMode = false
issueMove({first})
active = false
flushScheduled()
assert(#startedModes == before, 'deactivating Hotbuild before rearm prevents Move')

commandMode = false
active = true
issueMove({first})
for _, behavior in ipairs(behaviors) do behavior('order', {name='RULEUCC_Attack'}) end
flushScheduled()
assert(#startedModes == before, 'a newer command end invalidates a stale deferred rearm')

commandMode = false
issue({CommandType='Attack',Units={first}})
flushScheduled()
assert(#startedModes == before, 'non-Move commands do not arm Ctrl-Move')

commandMode=false
issueMove({first})
invalidate()
flushScheduled()
assert(#startedModes == before, 'disable and re-enable invalidates pending rearm')
commandMode='order'
commandData={name='RULEUCC_Move'}
selected={first}
issuedHook(function() end)({CommandType='Move',Units=selected})
invalidate()
for _, behavior in ipairs(behaviors) do behavior('order', commandData) end
assert(#scheduled == 0, 'invalidated issued move does not schedule a rearm')
commandMode=false
flushScheduled()
assert(#startedModes == before, 'disable between issue and end clears the armed move')

assert(not hooks['/lua/keymap/keymapper.lua:GetKeyActions'], 'the stock FAF keymap is untouched')
local hook = assert(hooks['/mods/ClaretHotbuild/modules/ContextActions.lua:Execute'])
local gunships = {id='select_gunships'}
local fighters = {id='select_fighters'}
local keyboard = {keyboardAction=true}
local executeSelector = hook(function(action,context,id)
    selectorCalls = selectorCalls + 1
    runGunshipSelection()
    return true,id
end)
local function selectGunships()
    return executeSelector(gunships,keyboard,'keyboard test')
end

local function endCurrent(cancel)
    local mode, data = commandMode, commandData
    if data then data.isCancel = cancel end
    for _, behavior in ipairs(behaviors) do behavior(mode, data) end
    commandMode, commandData = false, nil
end
local function prepareSelection()
    selected = {first}
    commandMode, commandData = 'order', {name='RULEUCC_Move'}
    runGunshipSelection = function()
        selected = {second}
        endCurrent(false)
    end
end
prepareSelection()
local result, message = selectGunships()
assert(result and message == 'keyboard test' and selectorCalls == 1 and #scheduled == 0)
assert(commandData.name == 'RULEUCC_Move', 'selection change rearms the existing Move synchronously')
endCurrent(false)
assert(not commandMode and #scheduled == 0, 'explicit cancel after the selector is not undone')

prepareSelection()
runGunshipSelection = function() end
local old = commandData
selectGunships()
assert(commandData == old and #scheduled == 0, 'repeat selection leaves the cursor alone')

prepareSelection()
endCurrent(false)
selectGunships()
assert(#scheduled == 0, 'explicit cancel outside the selector does not rearm')

prepareSelection()
heldControl = false
selectGunships()
assert(#scheduled == 0, 'selection without Ctrl does not rearm')
heldControl = true

prepareSelection()
executeSelector(gunships,{},'multifunction test')
assert(not commandMode and #scheduled == 0, 'the QoL hook leaves multifunction selection alone')

prepareSelection()
executeSelector({id='select_bombers'},keyboard,'different action')
assert(not commandMode and #scheduled == 0, 'the QoL hook leaves other selectors alone')

prepareSelection()
result, message = executeSelector(fighters,keyboard,'fighters test')
assert(result and message == 'fighters test' and commandMode,
    'the QoL hook also restores Move for the standalone fighter selector')
endCurrent(false)

for _, id in ipairs({'select_fighters_screen','select_gunships_screen','select_bombers_screen'}) do
    prepareSelection()
    result, message = executeSelector({id=id},keyboard,id)
    assert(result and message==id and selected[1]==second
        and commandMode=='order' and commandData.name=='RULEUCC_Move' and #scheduled==0,
        id..' restores the active Move cursor synchronously for the new selection')
    endCurrent(false)
end

prepareSelection()
runGunshipSelection = function()
    selected={}
    endCurrent(false)
end
executeSelector({id='select_bombers_screen'},keyboard,'no visible bombers')
assert(not commandMode and #scheduled==0, 'an empty screen selection does not rearm Move')

prepareSelection()
local native = runGunshipSelection
runGunshipSelection = function()
    native()
    commandModule.StartCommandMode('order', {name='RULEUCC_Attack'})
    endCurrent(false)
end
selectGunships()
assert(not commandMode and #scheduled == 0, 'a replacement started and ended inside the selector still wins')

prepareSelection()
selectGunships()
local attack = {name='RULEUCC_Attack'}
commandModule.StartCommandMode('order', attack)
flushScheduled()
assert(commandData == attack, 'a replacement immediately after selection wins')

print('PASS: Ctrl-Move rearm guards, standalone Claret gunship selection and native world view clicks')
