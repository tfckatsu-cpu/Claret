table.getn = table.getn or function(t) return #t end
local selected, rollover
local unitsById, jobs, notifications, writes = {}, {}, {}, {}
local focus, suppressed, mode = 1, false, false
local shiftHeld = false
local writeMode, delayed, reentryAdded
local lock

local function Unit(id, x, blueprint)
    local u = { id = id, army = 1, x = x, bp = blueprint or 'tank' }
    function u:GetEntityId() return self.id end
    function u:GetArmy() return self.army end
    function u:GetPosition() return {self.x, 0, 7} end
    function u:GetUnitId() return self.bp end
    function u:IsDead() return self.dead end
    unitsById[id] = u
    return u
end

local function StockFilter(candidate) return candidate, false end
local function Stock(_, candidate)
    if candidate and table.getn(candidate) > 0 then lock:ObserveFilter(StockFilter, candidate) end
    return 'stock result'
end
local function Choose(units, stock, added, removed)
    local old = selected
    selected = units
    return lock:ObserveSelection(stock or Stock, suppressed, old, units, added or {}, removed or {})
end
local function RunJob()
    local job = table.remove(jobs, 1)
    assert(job, 'correction is queued for controlled scheduling')
    job()
end

local mod = setmetatable({
    IsDestroyed = function(u) return u.destroyed end,
    GetUnitById = function(id) return unitsById[id] end,
    GetFocusArmy = function() return focus end,
    GetSelectedUnits = function() return selected end,
    GetRolloverInfo = function() return rollover end,
    SelectUnits = function(units)
        table.insert(writes, units)
        if writeMode == 'defer' then delayed = units
        elseif writeMode == 'silent' then selected = units
        elseif writeMode == 'unavailable' then selected = nil
        else Choose(units, nil, reentryAdded) end
    end,
}, {__index = _G})
mod.import = function(path)
    assert(path == '/mods/ClaretCore/modules/SelectionService.lua')
    local core = setmetatable({}, {__index=mod})
    assert(loadfile('..' .. path, 't', core))()
    return core
end
local loaded, loadError = loadfile('../mods/ClaretHotbuild/modules/SelectionLock.lua', 't', mod)
assert(loaded, loadError or 'selection lock loads')
loaded()
local cfg = {
    IsShiftHeld = function() return shiftHeld end,
    IsIgnored = function() return suppressed end,
    Schedule = function(job) table.insert(jobs, job) end,
    Notify = function(units) table.insert(notifications, units) end,
    Fail = function(err) error(err) end,
    CanDoubleClick = function() return not mode end,
    CanHover = function() return not mode end,
}
local function Last() return notifications[table.getn(notifications)] end
local function Reset()
    cfg.Builder, cfg.CanBuildSelection = nil, nil
    lock = mod.Create(cfg)
    selected, rollover = nil, nil
    writeMode, delayed, reentryAdded = nil, nil, nil
    jobs, notifications, writes = {}, {}, {}
    focus, suppressed, mode = 1, false, false
    shiftHeld = false
end

local a, b, c, off, different = Unit(1, 25), Unit(2, 35), Unit(3, 45), Unit(4, 150), Unit(5, 65, 'air')

Reset()
selected = {b}
rollover = {userUnit=a, entityId=1, blueprintId='tank'}
assert(lock:ToggleHovered() and lock:HasLocks() and selected[1]==b, 'hover locks without changing selection')
assert(lock:ToggleHovered() and not lock:HasLocks(), 'hover toggles the same lock off')
mode = true
assert(not lock:ToggleHovered(), 'hover outside gameplay world is ignored')
mode = false
rollover.entityId = 2
assert(not lock:ToggleHovered(), 'mismatched entity is ignored')
rollover.entityId, rollover.blueprintId = 1, 'other'
assert(not lock:ToggleHovered(), 'mismatched blueprint is ignored')
rollover.blueprintId = 'tank'
a.army = 2
assert(not lock:ToggleHovered(), 'foreign unit is ignored')
a.army = 1
a.dead = true
assert(not lock:ToggleHovered(), 'dead unit is ignored')
a.dead = false
unitsById[1] = b
assert(not lock:ToggleHovered(), 'recycled entity identity is ignored')
unitsById[1] = a

Reset()
cfg.CanBuildSelection=function() return not mode end
assert(not lock:SelectLocked() and not next(writes))
selected={a,b,c}
assert(lock:Toggle())
selected={off}
mode=true
assert(not lock:SelectLocked() and not next(writes))
mode=false
focus=2
assert(not lock:SelectLocked() and not next(writes))
focus=1
c.dead=true
assert(lock:SelectLocked() and table.getn(selected)==2)
assert((selected[1]==a and selected[2]==b) or (selected[1]==b and selected[2]==a))
assert(lock:HasLocks() and not next(jobs))
c.dead=false

Reset()
assert(not lock:Toggle(), 'key is inert for an empty selection')
selected = {a, c}
assert(lock:Toggle() and lock:HasLocks(), 'key locks multiple owned units without changing selection')
assert(table.getn(writes) == 0, 'lock key does not write selection')
local mixed = {a,b,c}
assert(Choose(mixed) == 'stock result' and table.getn(notifications) == 0,
    'hooks preserve the stock result and withhold the transient selection from quick repeat')
RunJob()
assert(table.getn(selected) == 1 and selected[1] == b and table.getn(notifications) == 1 and Last() == selected,
    'correction keeps only unlocked units and notifies once from reentry')
Choose({a, c})
assert(not next(jobs) and Last() == selected and lock:Toggle() and not lock:HasLocks(),
    'all-locked group stays selectable, and the same key unlocks all its units')

Reset()
selected = {a}
lock:Toggle()
shiftHeld = true
Choose(mixed)
assert(selected == mixed and Last() == mixed and not next(jobs) and not next(writes) and lock:HasLocks(),
    'Shift keeps the entire mixed selection without clearing locks or scheduling correction')
shiftHeld = false
Choose(mixed)
shiftHeld = true
RunJob()
assert(selected[1] == b and table.getn(selected) == 2 and selected[2] == c and lock:HasLocks(),
    'pressing Shift after a normal selection does not cancel its queued lock correction')

Reset()
selected = {a}
lock:Toggle()
Choose(mixed)
Choose({c})
RunJob()
assert(selected[1] == c and not next(writes) and table.getn(notifications) == 1 and Last() == selected,
    'a newer choice cancels the queued correction without forwarding the transient candidate')
Choose(mixed)
Choose(mixed)
RunJob()
assert(not next(writes), 'a same-set callback also invalidates the older job')
RunJob()
assert(table.getn(writes) == 1, 'only the latest same-set callback applies the correction')
Choose(mixed)
lock:Restore(mixed)
RunJob()
assert(selected == mixed and table.getn(writes) == 2 and Last() == mixed and not next(jobs),
    'explicit failed-selector restore invalidates pending work and bypasses the Claret filter')
Choose(mixed)
selected = {a}
RunJob()
assert(table.getn(writes) == 2 and Last() == selected, 'live comparison catches a newer selection even without a callback')

Reset()
selected = {a}
lock:Toggle()
Choose(mixed)
local stockResult = {c}
Choose(mixed, function(_, candidate)
    local result, changed = lock:ObserveFilter(function() return stockResult, true end, candidate)
    assert(result == stockResult and changed == true, 'Claret does not change stock filter returns')
end)
RunJob()
assert(not next(writes) and not next(notifications), 'stock-owned correction supersedes Claret’s pending job')
Choose(stockResult)
assert(Last() == stockResult, 're-entry after stock correction notifies the settled set')
Choose(mixed, function() end)
assert(not next(jobs) and Last() == stockResult, 'cannot schedule a correction without observing the stock contract')
Choose(mixed, function(_, candidate)
    Choose({b})
    lock:ObserveFilter(StockFilter, candidate)
end)
assert(not next(jobs) and Last() == selected and selected[1] == b,
    'outer callback cannot create a stale job after stock re-entry')
suppressed = true
Choose(mixed)
assert(not next(jobs) and Last()[1] == b and not lock:Toggle(), 'ignored selection is not used for correction, repeat or toggle')
suppressed = false
Choose(mixed)
suppressed = true
RunJob()
assert(not next(writes) and Last()[1] == b, 'suppression at execution cancels without forwarding a temporary set')
suppressed = false
Choose(mixed)
selected = nil
RunJob()
assert(not next(writes) and Last()[1] == b, 'unknown pre-write selection cannot write or invalidate repeat')

Reset()
selected = {a}
lock:Toggle()
writeMode = 'defer'
Choose(mixed)
RunJob()
assert(not next(notifications) and selected == mixed and delayed[1] == b,
    'deferred correction does not forward the earlier mixed set')
Choose(delayed)
RunJob()
assert(table.getn(notifications) == 1 and Last() == delayed, 'late reentry notifies once and cancels fallback')
writeMode = 'unavailable'
Choose(mixed)
RunJob()
RunJob()
assert(table.getn(notifications) == 1, 'isolation does not publish an unavailable read as an empty selection')
writeMode = 'silent'
Choose(mixed)
RunJob()
assert(table.getn(notifications) == 2 and Last() == selected and selected[1] == b,
    'no-callback fallback forwards only an exact corrected set')

Reset()
selected = {a, c, off, different}
lock:Toggle()
selected = {b, a}
local view = {Width = function() return 100 end, Height = function() return 100 end}
function view:Project(p) return { x = p[1], y = p[3] } end
local event = {Type = 'ButtonDClick'}
rollover = {entityId = 1, blueprintId = 'tank', userUnit = a}
assert(lock:DoubleClick(view, event) and table.getn(selected) == 2 and selected[1] == a and selected[2] == c,
    'explicit group selection keeps target first and excludes off-view, other types and unlocked units')
assert(lock:DoubleClick(view, event) and table.getn(writes) == 1, 'handled no-change click does not write')
mode = true
assert(not lock:DoubleClick(view, event), 'command-mode gesture passes through')
mode = false
rollover.userUnit = b
assert(not lock:DoubleClick(view, event), 'mismatched target handle cannot consume a gesture')
Choose({a,b})
RunJob()
assert(selected[1] == b and table.getn(selected) == 1, 'a previous double-click has no effect on a later mixed selection')

Reset()
selected = {a,b,c}
lock:Toggle()
a.dead = true
b.army = 2
local replacement = Unit(3, 45)
local visited = 0
lock:Visit(function() visited = visited + 1 end)
assert(visited == 0 and not lock:HasLocks(), 'dead, transferred, and reused entity IDs are pruned')
selected = {replacement}
lock:Toggle()
Choose({replacement, off})
lock:Destroy()
RunJob()
assert(not next(writes) and not lock:HasLocks() and not lock:Toggle(), 'match teardown invalidates queued work and lock state')
assert(not mod.Create(cfg):HasLocks(), 'next match has an empty registry')
Reset()
selected = {replacement}
lock:Toggle()
replacement.army, focus = 2, 2
visited = 0
lock:Visit(function() visited = visited + 1 end)
assert(visited == 0 and not lock:HasLocks(), 'transfer and focus change cannot reassign an old lock to its new owner')
assert(mod.DelisActive({{uid='delis-better-selection-control-v6'}})
    and not mod.DelisActive({{uid='another-mod'}}) and not mod.DelisActive(nil),
    'only the verified UID in the active set disables lock behavior')

-- Union can temporarily change the active focus without destroying original
-- army ownership. No roster or positional data from a parked lock is exposed.
do
    Reset()
    local x=Unit(801,7); local y=Unit(802,8);y.army=2
    local oldOther=Unit(803,9); oldOther.army=2
    selected={x};assert(lock:Toggle())
    local function listed()
        local ids={};lock:Visit(function(id) table.insert(ids,id) end);table.sort(ids);return table.concat(ids,',')
    end
    assert(listed()=='801')
    lock:FocusChanged(2)
    assert(not lock:HasLocks() and listed()=='' and not lock:Toggle(),'a contradictory focus notification fails closed before getter settlement')
    focus=2;unitsById[801]=nil
    assert(listed()=='' and not lock:HasLocks(),'foreign focus cannot expose or apply the parked lock')
    selected={y};assert(lock:Toggle() and listed()=='802','other focus has its own deliberate locks')
    focus=-1;assert(listed()=='' and not lock:HasLocks(),'observer cannot render or toggle parked locks')
    focus=1;assert(listed()=='' and lock:HasLocks(),'temporary missing own handle is inert until resolved')
    unitsById[801]=x
    assert(listed()=='801','return to original army recovers same live exact entity')
    focus=2;assert(listed()=='802');selected={y};assert(lock:Toggle() and not lock:HasLocks())
    local before=#notifications
    lock:ObserveSelection(function(_,new)
        return lock:ObserveFilter(function(value) return value,true end,new)
    end,false,{}, {oldOther}, {oldOther},{})
    assert(#notifications==before+1 and #jobs==0,'parked lock cannot withhold the foreign native notification')
    focus=1;selected={x};assert(lock:Toggle() and not lock:HasLocks(),'unlock after return affects this army only')
    for i,reason in ipairs({'transfer','dead','reuse'}) do
        local id=810+i;local u=Unit(id,8);selected={u};assert(lock:Toggle());focus=2;listed()
        if reason=='transfer' then u.army=2 elseif reason=='dead' then u.dead=true else Unit(id,11) end
        focus=1;assert(listed()=='' and not lock:HasLocks(),'prune confirmed '..reason)
        u.dead=false;u.army=1;unitsById[id]=u
        assert(listed()=='' and not lock:HasLocks(),'confirmed '..reason..' cannot resurrect')
    end
    selected={x};assert(lock:Toggle());focus=2;lock:Destroy();focus=1
    assert(not lock:HasLocks() and listed()=='','all parked armies retire on Destroy')
end

-- Builder selection correction shares the stock and lock transaction.
a.dead, b.army, unitsById[3] = false, 1, c
local context = {}
local captures, applies, currentChecks, stockDone
local function Builder()
    captures, applies, currentChecks, stockDone = 0, 0, 0, false
    cfg.CanBuildSelection = function() return true end
    cfg.Builder = {
        Capture = function()
            captures = captures + 1
            return context
        end,
        IsCurrent = function(ctx)
            assert(ctx == context, 'captured context reaches validation')
            currentChecks = currentChecks + 1
            return true
        end,
        Apply = function(units, old, added, ctx)
            assert(ctx == context, 'captured context reaches builder')
            assert(stockDone, 'builder apply runs after stock')
            applies = applies + 1
            return {b, c}
        end,
    }
    lock = mod.Create(cfg)
end
local function ObservedStock(_, candidate)
    stockDone = true
    return Stock(nil, candidate)
end
local function Sequence(actual, expected, message)
    assert(actual and table.getn(actual) == table.getn(expected), message)
    for i, unit in ipairs(expected) do assert(actual[i] == unit, message) end
end

Reset()
Builder()
selected = {b}
assert(Choose({b, c, off}, ObservedStock, {c, off}) == 'stock result', 'stock return survives builder')
assert(captures == 1 and not next(writes), 'builder captures once and defers correction')
RunJob()
Sequence(selected, {b, c}, 'builder preserves old unit and strips only unwanted added unit')
assert(applies == 1 and currentChecks > 0 and table.getn(writes) == 1, 'builder applies once')

Reset()
Builder()
selected = {b}
Choose({b, c, off}, function(_, candidate)
    stockDone = true
    lock:ObserveFilter(function() return {b}, true end, candidate)
end, {c, off})
assert(applies == 0 and not next(jobs), 'stock-changed selection is exclusively stock-owned')
Choose({b, c, off}, function() stockDone = true end, {c, off})
assert(applies == 0 and not next(jobs), 'unknown stock filter contract does not invoke builder')

Reset()
Builder()
selected = {b}
context.skipAssisting = true
cfg.Builder.ApplyAssist = function(units, old, added)
    Sequence(units, {b, c}, 'assist filter runs on the stock survivors')
    Sequence(old, {b}, 'assist filter sees the original selection')
    Sequence(added, {c, off}, 'assist filter sees additions before stock pruning')
    return {b}
end
Choose({b, c, off}, function(_, candidate)
    local filtered, changed = lock:ObserveFilter(function() return {b, c}, true end, candidate)
    Sequence(filtered, {b}, 'the stock write omits the newly added assistant')
    assert(changed, 'the engine still owns the stock selection write')
end, {c, off})
assert(not next(jobs) and not next(writes), 'the assist filter does not schedule another selection write')
context.skipAssisting = nil

Reset()
Builder()
selected = {a}
lock:Toggle()
selected = {b}
cfg.Builder.Apply = function(units, old, added, ctx)
    applies = applies + 1
    assert(ctx == context and old[1] == b and added[1] == c, 'builder receives selection delta')
    Sequence(units, {b, c, off}, 'builder receives post-lock ordering')
    return {b, c}
end
Choose({a, b, c, off}, ObservedStock, {c, off, a})
RunJob()
Sequence(selected, {b, c}, 'combined correction applies builder after lock')
assert(applies == 1 and table.getn(writes) == 1, 'combined correction uses one write')

Reset()
Builder()
selected = {c}
lock:Toggle()
selected = {b}
shiftHeld = true
Choose({b, c, off}, ObservedStock, {c, off})
shiftHeld = false
RunJob()
Sequence(selected, {b, c}, 'the assigned category filter still applies and preserves the Shift lock bypass through reentry')
assert(applies == 1 and table.getn(writes) == 1 and not next(jobs) and lock:HasLocks(),
    'releasing Shift before category correction does not schedule another lock pass')

Reset()
Builder()
selected = {a}
lock:Toggle()
selected = {b}
Choose({a, b, c, off}, ObservedStock, {c, off, a})
suppressed = true
Choose({a, b, c, off}, ObservedStock, {c, off, a})
suppressed = false
RunJob()
Sequence(selected, {b, c, off}, 'ignored newer callback cancels builder but keeps pending lock correction')
assert(applies == 0 and table.getn(writes) == 1, 'lock survives independent builder cancellation')

Reset()
Builder()
selected = {b}
Choose({b, c, off}, ObservedStock, {c, off})
selected = {b}
lock:Toggle()
selected = {b, c, off}
RunJob()
Sequence(selected, {b, c, off}, 'a new mixed lock cancels the builder-only job')
assert(not next(writes) and not next(jobs), 'builder-only job cannot create a follow-up lock correction')

Reset()
Builder()
selected = {b}
local beforeIgnored = {b, c, off}
Choose(beforeIgnored, ObservedStock, {c, off})
suppressed = true
Choose({a})
suppressed = false
RunJob()
assert(not next(writes) and table.getn(notifications) == 1 and Last() == beforeIgnored,
    'a stale builder-only job cannot notify quick repeat about an ignored roster')

for _, failure in ipairs({'Capture', 'IsCurrent', 'Apply', 'guard'}) do
    Reset()
    Builder()
    if failure == 'guard' then cfg.CanBuildSelection = function() error('guard') end
    else cfg.Builder[failure] = function() error(failure) end end
    selected = {b}
    Choose({b, c, off}, ObservedStock, {c, off})
    if next(jobs) then RunJob() end
    Sequence(selected, {b, c, off}, 'provider failures leave selection unchanged: ' .. failure)
    assert(not next(writes), 'provider failures do not write: ' .. failure)
end

for _, invalid in ipairs({{c}, {c, b}, {b, a}, {b, c, c}, {b, c}}) do
    Reset()
    Builder()
    cfg.Builder.Apply = function() return invalid end
    selected = {b}
    Choose({b, c, off, different}, ObservedStock, {c, off})
    RunJob()
    Sequence(selected, {b, c, off, different}, 'invalid builder output cannot remove old or nonadded, add or reorder units')
    assert(not next(writes), 'invalid output is rejected')
end

Reset()
Builder()
selected = {b}
reentryAdded = {c, off}
Choose({b, c, off}, ObservedStock, {c, off})
RunJob()
assert(captures == 1 and applies == 1 and table.getn(writes) == 1,
    'synchronous correction reentry cannot capture builder even with spurious added units')

Reset()
Builder()
selected = {b}
writeMode = 'defer'
Choose({b, c, off}, ObservedStock, {c, off})
RunJob()
Choose(delayed, ObservedStock, {}, {off})
assert(captures == 1 and applies == 1 and table.getn(writes) == 1,
    'late removal-only callback cannot reapply builder')

-- A real QoL gesture passes through the same asynchronous host as locks.
Reset()
local x, y, down, busy, listener = 100, 100, false, false
local option = {value='off', OnChanged={
    Add=function(_, fn) listener=fn end,
    Remove=function(_, fn) assert(fn==listener); listener=nil end,
}}
function option:Get() return self.value end
local leftListener
local left = {value='air', Get=option.Get, OnChanged={
    Add=function(_, fn) leftListener=fn end,
    Remove=function(_, fn) assert(fn==leftListener); leftListener=nil end,
}}
local priorityListener
local priority = {value='legacy', Get=option.Get, OnChanged={
    Add=function(_, fn) priorityListener=fn end,
    Remove=function(_, fn) assert(fn==priorityListener); priorityListener=nil end,
}}
local options = {selectionBoxMethod=option,selectionBoxLeft=left,selectionBoxLandFirst=priority}
local function metric()
    return setmetatable({Set=function(self, v) self.v=v end}, {__call=function(self) return self.v end})
end
local driver = {sensors={}, DisableHitTest=function() end, SetNeedsFrameUpdate=function(self,v) self.awake=v end}
function driver:Destroy() self.destroyed=true; self:OnDestroy() end
local icon = {Width=metric(),Height=metric(),Left=metric(),Top=metric(),Depth=metric(),
    DisableHitTest=function(self) self.passive=true end,
    SetTexture=function(self,t,border)
        assert(self.Width() and self.Height() and self.Left() and self.Top() and border==0)
        self.texture=t
    end,
    SetUV=function(self,x,y,r,bottom)
        assert(y==0 and bottom==1 and r==x+0.25)
        self.badge=assert(({[0]='naval',[0.25]='land',[0.5]='air',[0.75]='all'})[x])
    end,
    Show=function(self) self.visible=true end, Hide=function(self) self.visible=false end}
local function previous() return false end
local view = {HandleEvent=previous,IsHidden=function() return false end,IsInputLocked=function() return false end,
    Depth=function() return 0 end,
    Left=function() return 0 end,Top=function() return 0 end,Right=function() return 800 end,Bottom=function() return 600 end}
local modules = {
    ['/lua/ui/game/worldview.lua']={viewLeft=view}, ['/lua/ui/game/gamemain.lua']={},
    ['/lua/ui/game/commandmode.lua']={GetCommandMode=function() return {mode} end},
    ['/lua/maui/group.lua']={Group=function(parent)
        if parent~=view then return driver end
        local sensor = {Left=metric(),Right=metric(),Top=metric(),Bottom=metric(),Depth=metric(),
            DisableHitTest=function(self) self.passive=true end,
            EnableHitTest=function(self) self.passive=false end,
            Destroy=function(self) self.destroyed=true end}
        table.insert(driver.sensors, sensor)
        return sensor
    end},
    ['/lua/maui/bitmap.lua']={Bitmap=function() return icon end},
    ['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return 1.25 end},
}
local box = setmetatable({
    import=function(path) return assert(modules[path], path) end,
    LOG=function() end, UnitData={}, GetIdleEngineers=function() return {} end,
    GetMouseScreenPos=function() return {x,y} end, GetInputCapture=function() return false end,
    IsKeyDown=function(key) return key==1 and down or key==16 and shiftHeld end,
    WARN=function(err) error(err) end,
}, {__index=mod})
assert(loadfile('../mods/ClaretQoL/modules/SelectionBox.lua', 't', box))()
cfg.Owner, cfg.CanBuildSelection = {}, function() return true end
cfg.Builder = {Capture=function() end, IsCurrent=function() return true end, Apply=function() end,
    AttachBox=function(owner) return box.Create(owner, options, function() return busy end) end}
lock = mod.Create(cfg)
for _, u in ipairs({a,b,c,off}) do
    function u:IsInCategory(key) return key=='MOBILE' or key==self.domain end
    function u:GetInterpolatedPosition() return self:GetPosition() end
end
function view:Project(position) return {x=position[1],y=position[3]} end
a.domain,b.domain,c.domain,off.domain = 'LAND','AIR','NAVAL','AIR'
local function Begin(method, start, finish)
    option.value=method
    x, down = start, true
    view:HandleEvent({Type='ButtonPress',MouseX=x,MouseY=y,Modifiers={Left=true,Shift=shiftHeld}})
    x = finish
end
local function Wheel(amount)
    return view:HandleEvent({Type='WheelRotation',WheelRotation=amount,WheelDelta=120,
        MouseX=x,MouseY=y,Modifiers={Left=down,Shift=shiftHeld}})
end
local function EndBox(roster, expected)
    down=false -- native drag, no WorldView ButtonRelease
    local count = #writes
    Choose(roster)
    RunJob()
    Sequence(selected, expected, 'a box may replace overlapping selection members')
    assert(#writes==count+1 and not next(jobs) and not driver.awake)
    for _, sensor in ipairs(driver.sensors) do
        assert(sensor.passive and not sensor.destroyed, 'completed drag leaves reusable sensors passive')
    end
end
local all={a,b,c,off}
local function KeepBox(roster)
    down=false
    local count=#writes
    Choose(roster)
    if next(jobs) then RunJob() end
    assert(selected==roster and #writes==count and not next(jobs) and not driver.awake,
        'preserve the complete selection without issuing a correction')
    for _, sensor in ipairs(driver.sensors) do
        assert(sensor.passive and not sensor.destroyed, 'unmodified selection releases sensor hit testing')
    end
end
Begin('off',100,300)
assert(not Wheel(120) and not driver.awake)
Begin('wheel',100,103)
assert(not Wheel(120), 'stationary press leaves zoom alone')
x=350
assert(Wheel(120) and icon.passive and icon.visible and icon.Width()==40 and icon.Height()==40)
assert(icon.texture=='/mods/ClaretQoL/textures/box-wheel.png' and icon.badge=='air')
local lastX=icon.Left()
x=100
driver:OnFrame()
assert(icon.Left()==lastX, 'a stale screen position must not pull the badge back to the press')
x,y=795,598
driver:OnFrame()
assert(icon.Left()+icon.Width()<x and icon.Top()+icon.Height()<y, 'badge clears the cursor at the far corner')
x,y=350,100
assert(Wheel(120) and Wheel(480) and icon.badge=='air', 'extra upward ticks neither wrap nor reach zoom')
down=false
driver:OnFrame()
assert(not icon.visible, 'release hides cursor even if the notification arrives later that frame')
EndBox(all,{b,off})
assert(not icon.visible and not Wheel(120))
Begin('wheel',100,300)
assert(Wheel(-120) and icon.badge=='naval', 'one step down from land selects ships')
assert(Wheel(-120) and Wheel(-480) and icon.badge=='naval', 'the lower stop also consumes excess input')
local rightEdge, overlay = driver.sensors[4], driver.sensors[5]
assert(not rightEdge.passive and overlay.passive)
assert(rightEdge:HandleEvent({Type='MouseEnter', MouseX=x, MouseY=y, Modifiers={Left=true}}))
assert(not overlay.passive, 'the real hover handler activates the top overlay')
EndBox(all,{c})
Begin('wheel',100,300)
assert(Wheel(360) and Wheel(120) and Wheel(-120) and icon.badge=='land', 'one step back from the upper stop')
EndBox(all,{a})
Begin('wheel',100,300)
assert(Wheel(-360) and Wheel(-120) and Wheel(120) and icon.badge=='land', 'one step back from the lower stop')
EndBox(all,{a})
Begin('wheel',100,300)
assert(Wheel(60) and icon.badge=='land' and Wheel(60) and icon.badge=='air')
assert(Wheel(-60) and icon.badge=='air' and Wheel(-60) and icon.badge=='land',
    'high-resolution reverse input must complete a full step')
assert(Wheel(-120) and icon.badge=='naval' and Wheel(240) and icon.badge=='air')
EndBox(all,{b,off})
Begin('wheel',100,300)
EndBox(all,{a})
Begin('direction',350,100)
assert(not Wheel(120), 'direction mode keeps wheel zoom')
EndBox(all,{b,off})
Begin('direction',100,350)
EndBox({b,c},{c})
Begin('priority',350,100)
EndBox(all,{a})
priority.value=false
priorityListener()
Begin('priority',100,350)
KeepBox(all)
Begin('off',100,350)
KeepBox(all)
Begin('wheel',100,350)
KeepBox(all)
Begin('wheel',100,350)
assert(Wheel(120) and icon.badge=='air' and Wheel(-120) and icon.badge=='all')
KeepBox(all)
Begin('wheel',100,350)
assert(Wheel(-120) and icon.badge=='naval')
EndBox(all,{c})
Begin('wheel',100,350)
assert(Wheel(120))
KeepBox({a,c})
Begin('direction',100,350)
KeepBox(all)
Begin('direction',350,100)
EndBox(all,{b,off})
left.value='naval'
Begin('direction',350,100)
EndBox(all,{c})
Begin('direction',350,100)
KeepBox({a,b})
left.value='air'
Begin('wheel',100,350)
assert(Wheel(120))
priority.value=true
priorityListener()
assert(not driver.awake and not icon.visible, 'changing priority cancels a drag')
KeepBox(all)
Begin('off',100,350)
assert(not Wheel(120), 'standard with priority leaves zoom alone')
EndBox(all,{a})
Begin('off',100,350)
EndBox({b,c},{c})
Begin('wheel',100,350)
assert(Wheel(120))
EndBox({a,c},{a})
Begin('direction',100,350)
down=false
Choose(all)
priority.value=false
priorityListener()
RunJob()
assert(selected==all, 'a pending correction cannot use stale land priority')
priority.value=true
priorityListener()
-- FAF 3841 can keep GetMouseScreenPos at the press for the entire drag.
-- Intermediate events must not consume the gesture or modify the preview.
for _, example in ipairs({{'wheel',350,{a}}, {'direction',350,{b,off}}, {'direction',0,{a}}}) do
    Begin(example[1],example[2],example[2])
    Choose({a,b})
    Choose(all)
    assert(driver.awake and not next(jobs), 'preview selection survives until release')
    EndBox(all,example[3])
end
-- The same frozen cursor can also produce just the final callback. Replay
-- alternating press positions from the failing match, without previews.
local originalProject = view.Project
function view:Project(position) return {x=1180 + position[1]*2,y=100} end
for _, start in ipairs({982,1770,983,1763,1759,1063,1687}) do
    Begin('direction',start,start)
    EndBox(all,start < 1180 and {a} or {b,off})
end
left.value='naval'
leftListener()
Begin('direction',1770,1770)
EndBox(all,{c})
Begin('direction',350,100)
EndBox({b,c,off},{c})
Begin('direction',100,350)
EndBox(all,{a})
Begin('direction',350,100)
EndBox({a,b,off},{a})
Begin('wheel',100,350)
assert(Wheel(120))
EndBox(all,{b,off})
Begin('direction',350,100)
down=false
Choose(all)
left.value='air'
leftListener()
RunJob()
assert(selected==all, 'a pending drag cannot apply a changed left priority')
Begin('wheel',1770,1770)
EndBox(all,{a})
function view:Project() return {x=351,y=102} end
Begin('direction',350,350)
down=false
Choose(all)
RunJob()
assert(selected==all, 'a stationary click on nearby icons does not establish a box')
view.Project = originalProject
Begin('wheel',100,300)
assert(Wheel(120))
listener()
down=false
Choose(all)
assert(not next(jobs) and not icon.visible, 'changed method cancels pending input')
shiftHeld=true
Begin('wheel',100,300)
assert(not Wheel(120) and not driver.awake)
shiftHeld=false
busy=true
Begin('wheel',100,300)
assert(not Wheel(120) and not driver.awake)
busy=false
Begin('direction',350,100)
down=false
Choose(all,function(_, roster)
    local result = lock:ObserveFilter(function() return {a,b,c},true end,roster)
    Sequence(result,{b},'stock survivors are narrowed without another write')
end)
assert(not next(jobs))
selected={a}
lock:Toggle()
Begin('wheel',100,300)
EndBox(all,{c})
lock:Destroy()
assert(view.HandleEvent==previous and not listener and not leftListener and not priorityListener and driver.destroyed)
assert(#driver.sensors==5, 'drags reuse four edge sensors and one overlay')
local removed = {}
for _, sensor in ipairs(driver.sensors) do
    assert(sensor ~= driver and not removed[sensor] and sensor.destroyed,
        'teardown removes each distinct drag sensor from the world view')
    removed[sensor] = true
end
print('PASS: selection locks, mixed boxes, stock coexistence, and explicit double-click')


-- Host-owned selection lease: this test runs even on Hotbuild's own
-- branch without the Spending UI consumer. Match exact native handles.
do
    Reset();Builder()
    selected={b};reentryAdded={c,off}
    assert(lock:SelectExplicitRoster(1,{b,c,off}))
    Sequence(selected,{b,c,off},'exact explicit selection bypasses builder policy')
    assert(captures==0 and not next(jobs) and Last()==selected,'explicit selection still forwards native notification')
    selected={b}
    Choose({b,c,off},ObservedStock,{c,off})
    RunJob();Sequence(selected,{b,c},'next manual selection still filters')
    local before=table.getn(writes); off.army=2
    assert(not lock:SelectExplicitRoster(1,{b,off}) and table.getn(writes)==before)
    off.army=1
    writeMode='silent'
    assert(lock:SelectExplicitRoster(1,{b,c,off}));writeMode=nil
    selected={b}
    Choose({b,c,off},ObservedStock,{c,off});RunJob()
    Sequence(selected,{b,c},'silent native selection retires explicit lease')
end
print('PASS: explicit owned roster API is one synchronous receipt, manual filtering unchanged')
