-- Mixed SACU recovery through actual Hotbuild selection host and QoL box/policy.
-- Synthetic native event order and unit-center projection, not a physical FAF drag.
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
    WARN=function(err) error(err) end,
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
function view:Project(position) return {x=position[1],y=position[3]} end
local sensors
do
local function active(standalone)
    if lock then lock:Destroy() end
    driver={sensors={},DisableHitTest=function() end,SetNeedsFrameUpdate=function(self,v) self.awake=v end}
    function driver:Destroy() self.destroyed=true;self:OnDestroy() end
    view.HandleEvent=previous
    jobs,notifications,writes,sensors = {},{},{},driver.sensors
    selected,rollover,suppressed,mode,writeMode,reentryAdded,shiftHeld,busy = nil,nil,false,false,nil,nil,false,false
    x,y,down,focus=100,100,false,1
    options.selectionBoxMethod.value,options.selectionBoxLandFirst.value,options.selectionBoxLeft.value='off',true,'air'
    box.UnitData={}
    box.GetIdleEngineers=function() return {} end
    if standalone then lock=mod.import('/mods/ClaretCore/modules/SelectionService.lua').Create(cfg)
    else lock=mod.Create(cfg) end
end
local function model(id,px,py,classes)
    local u=Unit(id,px,classes.SACU_BEHAVIOR and 'alternate' or 'unit-'..id)
    u.y,u.classes,u.complete=py,classes,1
    function u:GetPosition() return {self.x,0,self.y} end
    function u:GetInterpolatedPosition() return self:GetPosition() end
    function u:IsInCategory(k) return self.classes[k]==true end
    function u:GetFractionComplete() return self.complete end
    function u:GetBlueprint() return {CategoriesHash=self.classes} end
    function u:GetGuardedEntity() return self.guarded end
    return u
end
local function pointer(px,py) x,y=px,py end
local function edge(px,py)
    assert(#sensors==5,'four borders and one top sensor')
    sensors[1]:HandleEvent({Type='MouseEnter',MouseX=px,MouseY=py})
end
local function drain() local n=0;while next(jobs) do n=n+1;assert(n<=6,'bounded callbacks');RunJob() end end
local function keys(roster)
    local ids={} for _,u in ipairs(roster or {}) do ids[#ids+1]=u.id end;table.sort(ids);return table.concat(ids,',')
end
local land={MOBILE=true,LAND=true};local sea={MOBILE=true,NAVAL=true};local air={MOBILE=true,AIR=true}
local canonical={MOBILE=true,LAND=true,ENGINEER=true,SUBCOMMANDER=true}
local alias={MOBILE=true,LAND=true,ENGINEER=true,SACU_BEHAVIOR=true}

local loaded={}
local function public(path)
    if not loaded[path] then
        local n=setmetatable({}, {__index=_G});n.import=public
        assert(loadfile(path:gsub('^/mods/','../mods/'),'t',n))();loaded[path]=n
    end
    return loaded[path]
end
local v=function(z) return {value=z,Get=function(self) return self.value end} end
local prefs={selectionSkipAssist=v(false),selectionSkipAssistEngineers=v(false),selectionFilterAssistFactories=v(false)}
local policy=public('/mods/ClaretQoL/modules/SmartSelectionPolicy.lua')
local provider=policy.CreateBuilder(function() return prefs end,function(id) return id==16 and shiftHeld end)
provider.AttachBox=cfg.Builder.AttachBox;cfg.Builder=provider
local n=0
local function press(opts)
    opts=opts or {};option.value=opts.method or 'off';priority.value=opts.priority~=false
    x,y,down=opts.x or 100,opts.y or 100,true
    local evt={Type='ButtonPress',MouseX=x,MouseY=y,Modifiers={Left=true},KeyCode=opts.code or 1}
    view:HandleEvent(evt)
end
local function receipt(px,py,channel,key,flags)
    x,y,down=px,py,false
    local evt={Type='ButtonRelease',MouseX=px,MouseY=py,KeyCode=key or 1,Modifiers=flags or {Left=true}}
    if channel=='sensor' then assert(sensors[1]:HandleEvent(evt)==false,'source sensor must not capture native release')
    else assert(view:HandleEvent(evt)==false,'view must return original handled value') end
end
local function native(roster,added,removed,stock)
    down=false;Choose(roster,stock,added or roster,removed or {})
end
local function expect(actual,expected,description)
    n=n+1
    assert(keys(actual)==expected,description..': expected ['..expected..'] got ['..keys(actual)..']')
end
-- Core and real QoL without a lock adapter, using the Standard + land priority profile.
do
    local tank, plane = model(101,120,128,land), model(102,132,126,air)
    for _, method in ipairs({'off','direction','wheel'}) do
        active(true)
        assert(not lock.Toggle and not lock:HasLocks())
        selected={}
        press({method=method})
        edge(150,150)
        if method=='wheel' then
            assert(view:HandleEvent({Type='WheelRotation',WheelRotation=1,MouseX=150,MouseY=150,Modifiers={Left=true}}))
        end
        receipt(150,150)
        native({tank,plane})
        drain()
        expect(selected,method=='wheel' and '102' or '101','standalone '..method)
        assert(#writes==1, 'one correction without Hotbuild')
    end
end
local mask=function(m,i) return math.floor(m/2^i)%2==1 end
local mismatches,first=0,''
for m=0,1023 do
    local visible,alt,gS,skipE,skip,gBase,prior,baseLand=mask(m,0),mask(m,1),mask(m,2),mask(m,3),mask(m,4),mask(m,5),mask(m,6),mask(m,7)
    local base=model(201,120,128,baseLand and land or air)
    local s=model(202,132,126,alt and alias or canonical)
    if gBase then base.guarded=s end;if gS then s.guarded=base end
    prefs.selectionSkipAssist.value,prefs.selectionSkipAssistEngineers.value=skip,skipE
    active();box.UnitData={[202]={}};selected=prior and {base} or {}
    press()
    if mask(m,8) then
        local function nativeHover(q,held) down=held;return sensors[1]:HandleEvent({Type='MouseEnter',MouseX=q,MouseY=q,Modifiers={Left=held}}) end
        nativeHover(145,true);nativeHover(150,false) -- active native dragger receives ButtonRelease, not this Lua view
    else edge(150,150);receipt(150,150,alt and 'sensor' or nil) end
    local roster=visible and {base,s} or {base}
    local added={}
    if not prior then added[#added+1]=base end
    if visible then added[#added+1]=s end
    if mask(m,9) then -- C++ SetSelection broadcasts while old GetSelectedUnits is still live.
        down=false
        lock:ObserveSelection(Stock,false,selected,roster,added,{})
        selected=roster
    else native(roster,added) end
    drain()
    -- Independent set oracle, not the mod's classifier/capture/geometry helpers.
    -- The base is either prior or a new regular combat unit; the SACU is a new engineer.
    local b=prior or not (skip and gBase)
    local e=not (skip and skipE and gS)
    if not b and not e then b,e=true,true end -- no prior survivor; don't empty a native group
    if e and not baseLand then b=false end -- plain land priority beats air
    local wanted=(b and '201' or '')..(b and e and ',' or '')..(e and '202' or '')
    if keys(selected)~=wanted then
        mismatches=mismatches+1;if first=='' then first='m='..m..' expected='..wanted..' got='..keys(selected) end
    end
    n=n+1
end
print('independent source/alias/guard/exempt/prior/domain oracle:',n,'mismatches:',mismatches,first)
assert(mismatches==0,first)
do
local startN=n
local function sensorEvent(px,py,left)
    down=left
    local e={Type='MouseEnter',MouseX=px,MouseY=py,Modifiers={Left=left}}
    sensors[1]:HandleEvent(e)
end
local function resetData()
    prefs.selectionSkipAssist.value,prefs.selectionSkipAssistEngineers.value=false,false
    active();selected={}
end
local function make(id,x,y,cat) return model(id,x,y,cat) end
local function check(want,name) drain();expect(selected,want,name) end
local u,s,friend,off,enemy,dead,partial,ordinary
local function init()
    resetData()
    u,s,friend=make(301,120,125,air),make(302,130,130,canonical),make(303,338,345,alias)
    off,enemy,dead=make(304,850,132,alias),make(305,127,129,canonical),make(306,125,132,alias)
    partial,ordinary=make(307,126,126,alias),make(308,129,128,land)
    enemy.army,dead.dead,partial.complete=2,true,.50
    box.UnitData={[302]={},['303']={},[304]={},[305]={},[306]={},[307]={},[308]={}}
end
local function pair() press();sensorEvent(135,135,true);sensorEvent(150,150,false) end
init();press();edge(150,150);receipt(150,150);native({u});pointer(400,400);check('302','direct release frozen; enemy, incomplete, dead, ordinary or outside are not acquired')
init();press();edge(150,150);receipt(150,150,'sensor');native({u});pointer(400,400);check('302','same through sensor direct channel')
init();pair();native({u});pointer(400,400);check('302','native model: matching up-state hover + synchronous selection, never late cursor')
init();press();sensorEvent(140,140,true);sensorEvent(150,150,false);sensorEvent(155,155,false);native({u});check('301','two different up-state points cannot qualify')
init();press();sensorEvent(140,140,true);sensorEvent(150,150,false);driver:OnFrame();native({u});check('301','up-state pair cannot cross a frame')
init();press();sensorEvent(150,150,false);native({u});check('301','lone up-state hover without observed held movement is not release')
init();pair();receipt(150,150,nil,2,{});native({u});check('301','contradictory direct right release retires earlier tentative hover')
init();pair();receipt(150,150,nil,1,{Shift=true});native({u});check('301','explicit shifted left release retires earlier tentative hover')
init();pair();receipt(150,150,nil,2,{});native({u,ordinary});check('301,308','a contradictory release also forbids narrowing an unrelated mixed selection')
init();pair();receipt(150,150,nil,1,{Shift=true});native({u,ordinary});check('301,308','explicit altered modifiers also forbid native-only narrowing')
init();pair();driver:OnFrame();down=true;driver:OnFrame();native({u});check('301','new physical press outside primary cannot inherit old up-state hover')
init();pair();down=true;sensors[1]:HandleEvent({Type='MouseExit',MouseX=151,MouseY=151,Modifiers={}});native({u});check('301','a held transition with unknown modifiers cannot preserve old release')
init();press();sensorEvent(150,150,true);native({u});pointer(400,400);check('301','last held corner alone is ambiguous')
init();press();pointer(100,100);native({u});pointer(400,400);check('301','next-frame pointer must not manufacture a rectangle')
init();press();edge(150,150);receipt(150,150,nil,2,{Right=true});native({u});check('301','different mouse button does not end a left box')
init();press();edge(150,150);receipt(150,150,nil,1,{Shift=true});native({u});check('301','modifier-altered release grants no expansion')
init();press();edge(150,150);receipt(100,100);native({u});check('301','returning to press is a click regardless of hover history')
init();s.y=100;u.y=100;press();edge(150,100);receipt(150,100);native({u});check('301','zero-height box has no area')
init();press();receipt(900,150);native({u});check('302','clip candidates to viewport when physical rectangle extends beyond its right edge')
init();s.x=130;u.x=300;press();receipt(150,150);native({u});check('301','foreign/native selection centered outside rectangle remains unchanged')
init();press();receipt(150,150);native({});check('','native empty result cannot summon a unit')
init();box.UnitData[302].LowPriority=true;press();receipt(150,150);native({u});check('301','explicit low-priority native marker honored even when absent from candidate')
init();box.UnitData[302]=nil;box.UnitData['302']={LowPriority=true};press();receipt(150,150);native({u});check('301','string-key low-priority marker honored')
init();selected={s};press();receipt(150,150);native({u},{u},{s});check('301','native explicitly removed extra cannot be re-added')
init();selected={s};lock:Toggle();selected={};press();receipt(150,150);native({u});check('301','locked missing SACU not restored')
init();local oldL,oldT=view.Left,view.Top;view.Left=function() return 20 end;view.Top=function() return 10 end
press({x=120,y=110});receipt(170,160);native({u});check('302','window offset consistently applied to press, receipt, projected centers');view.Left,view.Top=oldL,oldT
init();local oldRight=view.Right;press();receipt(150,150);native({u});view.Right=function() return 780 end;check('301','resize before correction rejects matching original receipt');view.Right=oldRight
init();press();receipt(150,150);native({u});local w=modules['/lua/ui/game/worldview.lua'];w.viewLeft={};check('301','source view replaced');w.viewLeft=view
init();press();receipt(150,150);native({u});focus=2;check('301','focus army changed before callback');focus=1
init();press();receipt(150,150);native({u});press({x=350,y=350});check('301','new arbitrary press supersedes an un-applied receipt')
init();press();receipt(150,150);native({u});Choose({friend},nil,{friend},{});check('303','a subsequent legitimate selection remains authoritative')
init();press();receipt(150,150);native({u});selected={friend};check('303','new selection without callback remains authoritative')
init();box.UnitData={};local idle=true;box.GetIdleEngineers=function() return idle and {s} or {} end
press();receipt(150,150);native({u});check('302','current idle owned SACU')
idle=false;selected={};press();receipt(150,150);native({u});check('302','same live handle when now working and no new UnitData')
model(302,130,130,canonical);selected={};press();receipt(150,150);native({u});check('301','recycled ID with no fresh observed handle is not the cached SACU')
init();box.UnitData={};press();receipt(150,150);native({u});check('301','unobserved working or unknown unit is not inferred')
init();press();receipt(150,150);selected={u};down=false;lock:ObserveSelection(Stock,false,nil,{u},{u},{});check('301','unknown previous selection disqualifies recovery')
init();press();receipt(150,150);selected={u};down=false;lock:ObserveSelection(Stock,false,{},{u},nil,{});check('301','unknown additions disqualify recovery')
init();press();receipt(150,150);selected={u};down=false;lock:ObserveSelection(Stock,false,{},{u},{u},nil);check('301','unknown removed disqualifies recovery')
init();press();receipt(150,150);local filtered
native({u,s},{u,s},{},function(_,actual)
  filtered=lock:ObserveFilter(function() return {u},true end,actual)
end);expect(filtered,'301','stock-owned explicitly removed original native SACU is not rediscovered');assert(not next(writes))
init();press();receipt(150,150);filtered=nil
native({u,ordinary},{u,ordinary},{},function(_,actual)
  filtered=lock:ObserveFilter(function() return {u},true end,actual)
end);expect(filtered,'302','stock-owned filtering can still return a verified omitted SACU without a second selection write');assert(not next(writes) and not next(jobs))
init();press();receipt(150,150);native({u},{},{}) ;check('301','native changed roster with inconsistent added set cannot grant recovery')
init();selected={u};press();receipt(150,150);native({u},{u},{});check('301','incorrectly adding an already-owned member disqualifies receipt')
init();press();receipt(150,150);native({u},{u},{friend});check('301','removing a unit absent from native previous set is not a trusted native delta')
init();rollover={userUnit=u,entityId=301};press();edge(145,145);receipt(150,150);native({u});check('302','actual large drag begun on a unit remains eligible')
init();rollover={userUnit=u,entityId=301};press();receipt(102,102);native({u});check('301','click on a unit remains a native click')
init();box.UnitData[302]={};box.UnitData['302']={LowPriority=true};press();receipt(150,150);native({u});check('301','competing key forms never override an affirmative native exclusion')
init();friend.x,friend.y=135,135;box.GetIdleEngineers=function() return {s} end;box.UnitData[302]=42
press();receipt(150,150);native({u});check('303','malformed marker quarantines only its handle; another verified inside SACU remains usable')
init();friend.x,friend.y=135,135;press();receipt(150,150);native({ordinary,u});check('302,303,308','multiple extras respect retained native roster')
assert(selected[1]==ordinary and selected[2]==s and selected[3]==friend,'preserve native order then deterministic extra IDs')
n=n+1
init();press({code='LBUTTON'})
down=false;x,y=150,150
view:HandleEvent({Type='ButtonRelease',MouseX=x,MouseY=y,KeyCode=1,RawKeyCode=1,Modifiers={}})
native({u});check('302','numeric and named native left codes identify the same release; held modifiers can already be false')
init();press();down=false;view:HandleEvent({Type='ButtonRelease',MouseX=150,MouseY=150,KeyCode='RBUTTON',RawKeyCode=1,Modifiers={}})
native({u});check('301','contradictory release codes do not authorize any recovered unit')
init();press();receipt(150,150);native({u});priority.value=false;priorityListener();priority.value=true;priorityListener();check('301','changed and restored option still retires the captured gesture')
init();press();receipt(150,150);local eventRoster={u};native(eventRoster);selected={u};eventRoster[1]=friend
check('302','recovery uses immutable native roster from the event, not producer-reused array')
print('boundary, caching, ownership, authoritative source:',n-startN)
end
do
local startN=n
local function prepare()
    prefs.selectionSkipAssist.value,prefs.selectionSkipAssistEngineers.value=true,true
    active(); selected={}
    local a=model(401,123,128,air);local s=model(402,129,130,canonical);local external=model(403,380,384,land)
    box.UnitData={[402]={}};press();edge(145,145);receipt(152,152)
    return a,s,external
end
local function once(u,action)
    local done=false
    function u:GetGuardedEntity()
        if not done then done=true;action() end
    end
    return function() assert(done,'optional policy callback actually ran') end
end
local function checked(desired,name) drain();expect(selected,desired,name) end
local a,s,external=prepare();local seen=once(s,function() selected={external} end)
native({a});checked('403','silent foreign selection during guard read stays authoritative');seen();assert(not next(writes))
a,s,external=prepare();seen=once(s,function() Choose({external},nil,{external},{}) end)
native({a});checked('403','synchronous foreign selection callback during assist read');seen();assert(not next(writes))
a,s,external=prepare();seen=once(s,function() s.army=2 end)
native({a});checked('401','expanded handle changed army during filtering');seen();assert(not next(writes))
a,s,external=prepare();seen=once(s,function() unitsById[402]=model(402,129,130,canonical) end)
native({a});checked('401','expanded handle ID was reused during a callback');seen();assert(not next(writes))
a,s,external=prepare();seen=once(s,function() prefs.selectionSkipAssistEngineers.value=false end)
native({a});checked('401','changing assist options during evaluation does not select with stale settings');seen();assert(not next(writes))
a,s,external=prepare();seen=once(s,function()
    lock:ObserveSelection(function() end,true,{a},{a},{},{})
end)
native({a});checked('401','even ignored/same-roster nested callback invalidates policy snapshot');seen();assert(not next(writes))
a,s,external=prepare();local other=model(404,124,122,air);local result
seen=once(s,function() Choose({external},nil,{external},{}) end)
native({a,other},{a,other},{},function(_,actual)
  result=lock:ObserveFilter(function() return {a},true end,actual)
end);seen();expect(result,'401','pending native-owned corrected return stays unchanged after synchronous foreign event');
checked('403','untouched external selection after native-owned path');assert(not next(writes))
a,s,external=prepare();seen=once(s,function()box.UnitData[402].LowPriority=true end)
native({a});checked('401','new stock low-priority exclusion retires the recovered unit');seen();assert(not next(writes))
a,s,external=prepare();seen=once(s,function()s.complete=.5 end)
native({a});checked('401','extra must still be a completed SACU after optional callbacks');seen();assert(not next(writes))
a,s,external=prepare();local reached=false
function s:GetGuardedEntity() reached=true;return a end
native({a});checked('401','with admitted evidence the option actually excludes a guarding engineer');assert(reached)
for _, cause in ipairs({'army','id','options'}) do
    a,s,external=prepare();local other=model(404,124,122,air);local filtered
    seen=once(s,function()
        if cause=='army' then s.army=2 elseif cause=='id' then model(402,129,130,canonical)
        else prefs.selectionSkipAssistEngineers.value=false end
    end)
    native({a,other},{a,other},{},function(_,actual)
        filtered=lock:ObserveFilter(function() return {a},true end,actual)
    end)
    seen();expect(filtered,'401','stock-owned return also rejects changed '..cause)
    assert(not next(writes))
end
a,s,external=prepare();local world=modules['/lua/ui/game/worldview.lua']
seen=once(s,function()world.viewLeft={} end)
native({a});checked('401','source view retired during guard read cannot publish');seen();assert(not next(writes));world.viewLeft=view
-- Optional recovery failure must not discard the independently applicable lock.
a,s,external=prepare();local locked=model(405,134,132,land)
selected={locked};assert(lock:Toggle());selected={}
seen=once(s,function()prefs.selectionSkipAssistEngineers.value=false end)
native({a,locked},{a,locked},{});checked('401','retiring optional expansion still corrects the real lock');seen()
assert(#writes==1)
print('freshness, lease and stock/coexistence assertions:',n-startN)
end
do
    local attach, capture=provider.AttachBox,provider.CaptureBoxPolicy
    local startN=n
    for _,missing in ipairs({'recovery','validation','cancel','policy'}) do
        provider.AttachBox=function(owner)
            local controller=attach(owner)
            if missing=='recovery' then controller.MissingSACUsV2=nil end
            if missing=='validation' then controller.IsCurrentGesture=nil end
            if missing=='cancel' then controller.CancelGesture=nil end
            return controller
        end
        provider.CaptureBoxPolicy=capture
        if missing=='policy' then provider.CaptureBoxPolicy=nil end
        prefs.selectionSkipAssist.value,prefs.selectionSkipAssistEngineers.value=false,false
        active();selected={}
        local base=model(501,120,125,air);local ground=model(502,132,125,land);local extra=model(503,126,126,canonical)
        box.UnitData={[503]={}};press();edge(150,150);receipt(150,150);native({base});drain()
        expect(selected,'501','incomplete '..missing..' peer cannot grant recovery')
        selected={};press();edge(150,150);receipt(150,150);native({base,ground});drain()
        expect(selected,'502','normal native-only land priority still works with incomplete '..missing..' peer')
    end
    provider.AttachBox,provider.CaptureBoxPolicy=attach,capture
    print('capability fallback assertions:',n-startN)
end
-- Real mouse packets have zero RawKeyCode; only keyboard mapping sets it.
do
    local startN=n
    local function prepare(method,priority)
        prefs.selectionSkipAssist.value,prefs.selectionSkipAssistEngineers.value=false,false
        active();selected={}
        local ground=model(701,130,128,land)
        local fly=model(702,132,126,air)
        local sacu=model(703,135,130,canonical)
        box.UnitData={}
        option.value,options.selectionBoxLandFirst.value=method,priority
        return ground,fly,sacu
    end
    local function mousePress(px,py,key,raw)
        down,x,y=true,px,py
        view:HandleEvent({Type='ButtonPress',MouseX=x,MouseY=y,KeyCode=key or 'LBUTTON',RawKeyCode=raw or 0,Modifiers={Left=true}})
    end
    local function mouseRelease(px,py,key,raw)
        down,x,y=false,px,py
        view:HandleEvent({Type='ButtonRelease',MouseX=x,MouseY=y,KeyCode=key or 'LBUTTON',RawKeyCode=raw or 0,Modifiers={}})
    end
    local function finish(roster,ids,name)
        native(roster);drain();expect(selected,ids,name)
    end
    local a,b,c=prepare('off',true)
    mousePress(100,100); mouseRelease(160,160)
    finish({a,b},'701','native mouse raw-zero land priority')
    a,b,c=prepare('wheel',false)
    mousePress(100,100)
    pointer(160,160)
    assert(view:HandleEvent({Type='WheelRotation',MouseX=x,MouseY=y,RawKeyCode=0,Modifiers={Left=true},WheelRotation=120,WheelDelta=120}), 'wheel is consumed for a native raw-zero gesture')
    mouseRelease(160,160)
    finish({a,b},'702','native raw-zero wheel chooses air without land priority')
    a,b,c=prepare('direction',true)
    mousePress(160,100);mouseRelease(100,160)
    finish({a,b},'702','native raw-zero leftward direction selects air')
    a,b,c=prepare('off',true)
    box.UnitData={[703]={}}
    mousePress(100,100);mouseRelease(160,160)
    finish({b},'703','native raw-zero press and release identify omitted completed SACU')
    a,b,c=prepare('off',true)
    box.UnitData={[703]={}}
    mousePress(100,100)
    down,x,y=true,145,145
    sensors[1]:HandleEvent({Type='MouseEnter',MouseX=x,MouseY=y,RawKeyCode=0,Modifiers={Left=true}})
    down,x,y=false,160,160
    sensors[1]:HandleEvent({Type='MouseExit',MouseX=x,MouseY=y,RawKeyCode=0,Modifiers={}})
    finish({b},'703','native raw-zero press and paired up-state hover authorize omitted SACU')
    a,b,c=prepare('off',true)
    down,x,y=true,100,100
    view:HandleEvent({Type='ButtonPress',MouseX=x,MouseY=y,RawKeyCode=0,Modifiers={Left=true}})
    mouseRelease(160,160)
    finish({a,b},'701','raw zero without named press still uses explicit left modifier')
    a,b,c=prepare('off',true)
    mousePress(100,100,'LBUTTON',2);mouseRelease(160,160)
    finish({a,b},'701,702','nonzero contradictory raw press is still rejected')
    a,b,c=prepare('off',true)
    mousePress(100,100);mouseRelease(160,160,'RBUTTON',0)
    finish({a,b},'701,702','named other-button release with raw zero still rejected')
    a,b,c=prepare('off',true)
    mousePress(100,100);mouseRelease(160,160,'LBUTTON',2)
    finish({a,b},'701,702','nonzero contradictory raw release still rejected')
    a,b,c=prepare('off',true)
    box.UnitData={[703]={}};mousePress(100,100);mouseRelease(160,160)
    lock:FocusChanged(2);native({b});assert(not next(jobs),'early focus notification does not consume old receipt')
    focus=2;assert(not lock:HasLocks());lock:FocusChanged(1);focus=1
    native({b},{},{});drain();expect(selected,'702','unconsumed gesture retired across notified A-B-A')
    selected={};mousePress(100,100);mouseRelease(160,160)
    finish({b},'703','fresh gesture after focus return retains recovery')
    print('native mouse payload and focus invalidation assertions:',n-startN)
end
lock:Destroy()
end