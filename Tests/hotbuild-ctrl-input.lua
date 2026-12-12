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
local heldShift, heldEscape = false, false
local active = true
local scheduled = {}
local startedModes = {}
local waitCount = 0
local observers = {}
local observable = {AddObserver=function(self,callback,key) observers[key]=callback end}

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
        if path == '/lua/ui/game/gamemain.lua' then return {ObserveSelection=observable} end
        assert(path == '/lua/ui/game/commandmode.lua', 'unexpected import ' .. tostring(path))
        return commandModule
    end,
    IsKeyDown = function(key)
        if key == 'Shift' then return heldShift end
        if key == 'Escape' then return heldEscape end
        return key == 'Control' and heldControl
    end,
    GetSelectedUnits = function() return selected end,
    ForkThread = function(callback) table.insert(scheduled, callback) end,
    WaitFrames = function(frames)
        assert(frames == 1)
        waitCount = waitCount + 1
    end,
}, {__index=_G})

local module = setmetatable({}, {__index=environment})
assert(loadfile('../mods/ClaretQoL/modules/CtrlInput.lua', 't', module))()

local invalidate, activate = module.Install(reui, function() return active end, true)
activate()
assert(not hooks['/lua/ui/controls/worldview.lua:WorldView'], 'Ctrl input does not intercept world view clicks')

local issuedHook = assert(hooks['/lua/ui/game/commandmode.lua:OnCommandIssued'])
local function issue(command)
    local originalCalls = 0
    local original = function(value)
        originalCalls = originalCalls + 1
        if value.CommandType ~= 'None' then
            if issuedModeData then issuedModeData.isCancel = true end
            for _, behavior in ipairs(behaviors) do
                behavior('order', issuedModeData)
            end
            commandMode = false
            commandData = nil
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
assert(#startedModes == before+1, 'changing selection before rearm retains Move for the current selection')
before = #startedModes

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
activate()
commandMode='order'
commandData={name='RULEUCC_Move'}
selected={first}
issuedHook(function() end)({CommandType='Move',Units=selected})
invalidate()
for _, behavior in ipairs(behaviors) do behavior('order', commandData) end
commandMode=false
flushScheduled()
assert(#startedModes == before, 'disable between issue and end clears the armed move')
activate()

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
assert(result and message == 'keyboard test' and selectorCalls == 1)
flushScheduled()
assert(commandData.name == 'RULEUCC_Move', 'selection change rearms the existing Move synchronously')
endCurrent(false)
flushScheduled()
assert(not commandMode, 'explicit cancel after the selector is not undone')

prepareSelection()
runGunshipSelection = function() end
local old = commandData
selectGunships()
assert(commandData == old and #scheduled == 0, 'repeat selection leaves the cursor alone')

prepareSelection()
endCurrent(false)
selectGunships()
flushScheduled()
assert(not commandMode, 'explicit cancel outside the selector does not rearm')

prepareSelection()
heldControl = false
selectGunships()
assert(#scheduled == 0, 'selection without Ctrl does not rearm')
heldControl = true

prepareSelection()
executeSelector(gunships,{},'multifunction test')
flushScheduled()
assert(not commandMode and #scheduled == 0, 'the QoL hook leaves multifunction selection alone')

prepareSelection()
executeSelector({id='select_bombers'},keyboard,'different action')
flushScheduled()
assert(not commandMode and #scheduled == 0, 'the QoL hook leaves other selectors alone')

prepareSelection()
result, message = executeSelector(fighters,keyboard,'fighters test')
assert(result and message == 'fighters test' and commandMode,
    'the QoL hook also restores Move for the standalone fighter selector')
endCurrent(false)
flushScheduled()

for _, id in ipairs({'select_fighters_screen','select_gunships_screen','select_bombers_screen'}) do
    prepareSelection()
    result, message = executeSelector({id=id},keyboard,id)
    flushScheduled()
    assert(result and message==id and selected[1]==second
        and commandMode=='order' and commandData.name=='RULEUCC_Move' and #scheduled==0,
        id..' restores the active Move cursor synchronously for the new selection')
    endCurrent(false)
    flushScheduled()
end

prepareSelection()
runGunshipSelection = function()
    selected={}
    endCurrent(false)
end
executeSelector({id='select_bombers_screen'},keyboard,'no visible bombers')
flushScheduled()
assert(not commandMode and #scheduled==0, 'an empty screen selection does not rearm Move')

prepareSelection()
local native = runGunshipSelection
runGunshipSelection = function()
    native()
    commandModule.StartCommandMode('order', {name='RULEUCC_Attack'})
    endCurrent(false)
end
selectGunships()
flushScheduled()
assert(not commandMode and #scheduled == 0, 'a replacement started and ended inside the selector still wins')

prepareSelection()
selectGunships()
local attack = {name='RULEUCC_Attack'}
commandModule.StartCommandMode('order', attack)
flushScheduled()
assert(commandData == attack, 'a replacement immediately after selection wins')

local function notifySelection(added, removed)
    local observer=assert(observers['ClaretQoL.CtrlMove'], 'selection observer is active')
    observer({added=added or {},removed=removed or {}})
end
local function prepareNative()
    flushScheduled()
    selected={first}
    commandMode='order'
    commandData={name='RULEUCC_Move'}
end
prepareNative()
notifySelection({second},{first})
selected={second}
endCurrent(false)
flushScheduled()
assert(commandMode=='order' and commandData.name=='RULEUCC_Move',
    'selection notification before end restores Move')

prepareNative()
endCurrent(false)
notifySelection({}, {first})
selected={}
notifySelection({second}, {})
selected={second}
flushScheduled()
assert(commandMode=='order' and commandData.name=='RULEUCC_Move',
    'selection after end and rapid empty transition restore Move for latest selection')

prepareNative()
notifySelection({second},{first})
flushScheduled()
endCurrent(false)
flushScheduled()
assert(not commandMode, 'old selection evidence does not undo a later cancel')

prepareNative()
endCurrent(false)
notifySelection({}, {first})
selected={}
flushScheduled()
assert(not commandMode, 'empty final selection does not restore Move')

prepareNative()
endCurrent(false)
notifySelection({second},{first})
selected={second}
commandModule.StartCommandMode('order',{name='RULEUCC_Attack'})
endCurrent(false)
flushScheduled()
assert(not commandMode, 'newer command started and ended before commit wins')

prepareNative()
endCurrent(false)
notifySelection({second},{first})
selected={second}
invalidate()
flushScheduled()
assert(not commandMode and observers['ClaretQoL.CtrlMove']==nil,
    'disable removes observer and cancels pending restoration')

activate()
prepareNative()
runGunshipSelection=function() endCurrent(false) end
selectGunships()
notifySelection({second},{first})
selected={second}
flushScheduled()
assert(commandMode=='order' and commandData.name=='RULEUCC_Move',
    'late selection after an allowlisted selector restores Move once')

prepareNative()
endCurrent(false)
notifySelection({second},{first})
selected={second}
issuedHook(function() end)({CommandType='Attack'})
flushScheduled()
assert(not commandMode, 'new issued order invalidates pending Move without a mode transition')

prepareNative()
endCurrent(false)
notifySelection({second},{first})
selected={second}
for _,behavior in ipairs(behaviors) do behavior(false,false) end
flushScheduled()
assert(commandMode=='order' and commandData.name=='RULEUCC_Move',
    'mode-less ends during selection do not discard pending Move')

prepareNative()
issueMove({first})
notifySelection({}, {first})
selected={}
for _,behavior in ipairs(behaviors) do behavior(false,false) end
notifySelection({second}, {})
selected={second}
for _,behavior in ipairs(behaviors) do behavior(false,false) end
local issuedBefore=#startedModes
flushScheduled()
assert(commandMode=='order' and commandData.name=='RULEUCC_Move' and #startedModes==issuedBefore+1,
    'issued Move and rapid idle ends restore exactly once for latest selection')

prepareNative()
endCurrent(true)
notifySelection({}, {first})
selected={}
for _,behavior in ipairs(behaviors) do behavior(false,false) end
notifySelection({second}, {})
selected={second}
for _,behavior in ipairs(behaviors) do behavior(false,false) end
local countBefore=#startedModes
flushScheduled()
assert(commandMode=='order' and commandData.name=='RULEUCC_Move' and #startedModes==countBefore+1,
    'cancel-flagged selection end and rapid idle ends restore Move exactly once')

prepareNative()
runGunshipSelection=function() endCurrent(true) end
selectGunships()
notifySelection({second},{first})
selected={second}
countBefore=#startedModes
flushScheduled()
assert(commandMode=='order' and #startedModes==countBefore+1,
    'cancel-flagged end in a selector restores only after selection evidence')

prepareNative()
issuedHook(function()
    endCurrent(true)
    notifySelection({second},{first})
    selected={second}
end)({CommandType='Attack'})
flushScheduled()
assert(not commandMode, 'non-Move issuance ending Move cannot rearm after a selection change')

prepareNative()
local ok = pcall(issuedHook(function() error('test handler failure') end), {CommandType='Attack'})
assert(not ok, 'an order handler failure is propagated')
issueMove({first})
flushScheduled()
assert(commandMode=='order' and commandData.name=='RULEUCC_Move',
    'a failed non-Move handler does not permanently suppress Ctrl-Move')

prepareNative()
issuedHook(function() end)({CommandType='Move'})
endCurrent(true)
flushScheduled()
assert(not commandMode, 'a Move notification without an end cannot arm a later cancellation')

prepareNative()
heldShift = true
issuedHook(function() end)({CommandType='Move', Clear=false})
heldShift = false
endCurrent(true)
flushScheduled()
assert(commandMode == 'order' and commandData.name == 'RULEUCC_Move',
    'Shift-queued Move rearms when the engine ends it on a later beat')

prepareNative()
heldShift = true
issuedHook(function() end)({CommandType='Move', Clear=false})
heldShift, heldEscape = false, true
endCurrent(true)
heldEscape = false
flushScheduled()
assert(not commandMode, 'Escape after a queued Move does not rearm the cursor')

print('PASS: Ctrl-Move rearm guards, standalone Claret gunship selection and native world view clicks')
