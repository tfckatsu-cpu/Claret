table.getn = table.getn or function(value) return #value end
local function option(value)
    local listeners = {}
    local result = { value = value, OnChanged = {} }
    function result:Get() return self.value end
    function result:Set(nextValue)
        self.value = nextValue
        for _, callback in ipairs(listeners) do callback() end
    end
    function result.OnChanged:Add(callback) table.insert(listeners, callback) end
    function result.OnChanged:Remove(callback)
        for i, entry in ipairs(listeners) do if entry == callback then table.remove(listeners, i); return end end
    end
    result.listeners = listeners
    return result
end
local function decoration()
    return { SetAlpha = function(self, value) self.alpha = value end }
end
local display = decoration()
display._windowGroup = decoration()
function display:IsHidden() return self.hidden == true end
function display:Hide() self.hidden = true end
function display:Show() self.hidden = false end
local view = {}
for _, key in ipairs({'GlowTL','GlowTR','GlowBL','GlowBR','GlowL','GlowR','GlowT','GlowB',
        'DragTL','DragTR','DragBL','DragBR'}) do view[key] = decoration() end
local minimap = { controls = { displayGroup = display, miniMap = view } }
local saved = true
local zoom = 500
local game = { gameUIHidden = false }
local ticker
local env = setmetatable({
    SessionGetScenarioInfo = function() return {size = {512, 512}} end,
    GetCamera = function() return { GetZoom = function() return zoom end } end,
    import = function(path)
        if path == '/lua/ui/game/minimap.lua' then return minimap end
        if path == '/lua/user/prefs.lua' then return { GetFromCurrentProfile = function() return saved end } end
        if path == '/lua/ui/game/gamemain.lua' then return game end
        if path == '/lua/maui/group.lua' then return { Group = function()
            ticker = { DisableHitTest = function() end, Destroy = function(self) self.destroyed = true end,
                SetNeedsFrameUpdate = function(self, enabled) self.updates = enabled end }
            return ticker
        end } end
        error('unexpected import: ' .. path)
    end,
}, {__index = _G})
assert(loadfile('../mods/ClaretCore/modules/Minimap.lua', 't', env))()
local auto, border = option(false), option(false)
local controller = env.Create(auto, border)
local stop = controller:Start({})
assert(not ticker.updates and not display:IsHidden(), 'disabled auto-hide must not poll or change visibility')
assert(display._windowGroup.alpha == nil, 'disabled border option must not alter other minimap presentation')
auto:Set(true)
zoom = 700
controller:Update()
assert(display:IsHidden() and saved, 'zoom hides the map without changing the user preference')
saved = false
controller:ManualToggle()
zoom = 400
controller:Update()
assert(display:IsHidden(), 'a manually closed map stays closed after zooming in')
saved = true
display:Show()
controller:ManualToggle()
assert(not display:IsHidden(), 'the user can open the map again')
zoom = 700
controller:Update()
auto:Set(false)
assert(not display:IsHidden() and not ticker.updates, 'disabling auto-hide restores an automatically hidden map')
border:Set(true)
assert(display._windowGroup.alpha == 0 and view.DragTL.alpha == 0, 'border option hides window decorations')
controller:LayoutChanged()
border:Set(false)
assert(display._windowGroup.alpha == 1 and view.DragTL.alpha == 1, 'turning off border option restores decorations')
stop()
assert(ticker.destroyed, 'session cleanup destroys the update control')
local function faultOption(value)
    local result=option(value)
    local add,remove=result.OnChanged.Add,result.OnChanged.Remove
    result.OnChanged.Add=function(self,callback)
        add(self,callback)
        if result.failAdd then error('injected add failure') end
    end
    result.OnChanged.Remove=function(self,callback)
        if result.onRemove then result.onRemove() end
        if result.failRemove then error('injected remove failure') end
        remove(self,callback)
    end
    return result
end
local originalImport=env.import
local config={}
local created={}
env.import=function(path)
    if path~='/lua/maui/group.lua' then return originalImport(path) end
    return {Group=function()
        local item={sets=0,destroys=0,failDisable=config.failDisable}
        function item:DisableHitTest() if self.failDisable then error('disable failure') end end
        function item:SetNeedsFrameUpdate(enabled)
            self.sets=self.sets+1
            if not enabled and self.failStop then error('stop failure') end
            if enabled and self.failStart then error('start update failure') end
            self.updates=enabled
        end
        function item:Destroy()
            self.destroys=self.destroys+1
            if self.failDestroy then error('destroy failure') end
            self.destroyed=true
        end
        item.failStart=config.failStart
        created[#created+1]=item
        return item
    end}
end
local function reset()
    config={}
    saved=true; zoom=400; display.hidden=false
    display.Hide=function(self) self.hidden=true end
    display.Show=function(self) self.hidden=false end
    return faultOption(false),faultOption(false)
end
local a,b=reset()
local faulty=env.Create(a,b)
a.failAdd=true
local ok,err=pcall(function() faulty:Start({}) end)
assert(not ok and string.find(tostring(err),'injected add failure',1,true), 'first add failure preserves the original error')
assert(#a.listeners==0 and #b.listeners==0 and created[#created].destroyed,
    'first add failure rolls back its own subscription and ticker')
a.failAdd=false; b.failAdd=true
ok,err=pcall(function() faulty:Start({}) end)
assert(not ok and #a.listeners==0 and #b.listeners==0 and created[#created].destroyed,
    'second add failure removes both attempted subscriptions')
b.failAdd=false
local retryStop=faulty:Start({})
assert(retryStop() and retryStop(), 'successful cleanup is idempotent after failed startups')

a,b=reset()
faulty=env.Create(a,b)
b.failAdd=true; a.failRemove=true; b.failRemove=true
ok=pcall(function() faulty:Start({}) end)
assert(not ok and #a.listeners==1 and #b.listeners==1 and created[#created].destroyed, 'failed removals are retained for retry')
local staleAuto,staleBorder=a.listeners[1],b.listeners[1]
local oldTicker=created[#created]
local oldSets=oldTicker.sets
staleAuto(); staleBorder()
assert(oldTicker.sets==oldSets, 'stale listener is inert after failed cleanup')
b.failAdd=false
assert(not pcall(function() faulty:Start({}) end), 'restart is refused while cleanup still fails')
a.failRemove=false; b.failRemove=false
retryStop=faulty:Start({})
local newTicker=created[#created]
local newSets=newTicker.sets
local oldFrame=oldTicker.OnFrame
local alphaCalls=0
local priorAlpha=display._windowGroup.SetAlpha
display._windowGroup.SetAlpha=function(self,value) alphaCalls=alphaCalls+1; self.alpha=value end
b.value=true
staleAuto(); staleBorder()
oldFrame(oldTicker,1)
assert(oldTicker.sets==oldSets and newTicker.sets==newSets and alphaCalls==0,
    'old listeners and frame callback cannot affect the later run')
display._windowGroup.SetAlpha=priorAlpha
b.value=false
assert(retryStop(), 'cleanup succeeds after transient unbind failure')

a,b=reset(); a.value=true; zoom=700
faulty=env.Create(a,b)
local showCalls=0
display.Hide=function(self) self.hidden=true; error('hide after mutation') end
display.Show=function() showCalls=showCalls+1; error('show failure') end
ok,err=pcall(function() faulty:Start({}) end)
assert(not ok and string.find(tostring(err),'hide after mutation',1,true) and display.hidden and showCalls==1,
    'failed hide records ownership and attempts visibility rollback without masking the original error')
saved=false; display.hidden=true
faulty:ManualToggle()
display.Hide=function(self) self.hidden=true end
display.Show=function(self) showCalls=showCalls+1; self.hidden=false end
a.value=false
retryStop=faulty:Start({})
assert(display.hidden and showCalls==1, 'manual hide cancels a pending rollback visibility claim')
assert(retryStop(), 'manual-toggle recovery remains cleanly stoppable')

a,b=reset(); a.value=true; zoom=700
faulty=env.Create(a,b)
retryStop=faulty:Start({})
assert(display.hidden, 'the original display is hidden at high zoom')
local replacement=decoration()
replacement._windowGroup=decoration()
replacement.hidden=true
function replacement:IsHidden() return self.hidden end
function replacement:Hide() self.hidden=true end
function replacement:Show() self.hidden=false end
minimap.controls.displayGroup=replacement
zoom=400
faulty:Update()
assert(not display.hidden and replacement.hidden, 'replacement leaves an independently hidden display untouched')
zoom=700; replacement.hidden=false
faulty:Update()
assert(replacement.hidden, 'a visible replacement becomes owned when auto-hide applies')
zoom=400; faulty:Update()
assert(not replacement.hidden, 'the replacement display owned by auto-hide is restored')
assert(retryStop(), 'display replacement remains stoppable')
minimap.controls.displayGroup=display

a,b=reset(); a.value=true; zoom=700
faulty=env.Create(a,b)
local oldIsDestroyed=_G.IsDestroyed
_G.IsDestroyed=function(control) return control.destroyed==true end
display.Show=function(self)
    if self.destroyed then error('destroyed display must not be shown') end
    self.hidden=false
end
retryStop=faulty:Start({})
display.destroyed=true
local nextDisplay=decoration()
nextDisplay._windowGroup=decoration()
function nextDisplay:IsHidden() return self.hidden==true end
function nextDisplay:Hide() self.hidden=true end
function nextDisplay:Show() self.hidden=false end
minimap.controls.displayGroup=nextDisplay
faulty:Update()
assert(nextDisplay.hidden, 'a confirmed-destroyed old display releases ownership for the replacement')
zoom=400; faulty:Update()
assert(not nextDisplay.hidden and retryStop(), 'replacement remains functional after the old display is destroyed')
minimap.controls.displayGroup=display
display.destroyed=nil
_G.IsDestroyed=oldIsDestroyed

a,b=reset(); b.value=true
faulty=env.Create(a,b)
local oldTR,oldBL=view.GlowTR.SetAlpha,view.GlowBL.SetAlpha
local failRestore,failApply=true,true
view.GlowTR.SetAlpha=function(self,value)
    if value==1 and failRestore then error('restore failure') end
    self.alpha=value
end
view.GlowBL.SetAlpha=function(self,value)
    self.alpha=value
    if value==0 and failApply then error('apply failure') end
end
ok,err=pcall(function() faulty:Start({}) end)
assert(not ok and string.find(tostring(err),'apply failure',1,true), 'decoration startup failure is preserved')
assert(display._windowGroup.alpha==1 and view.GlowTL.alpha==1 and view.GlowBL.alpha==1 and view.GlowTR.alpha==0,
    'one failed alpha restore does not prevent other controls from being restored')
failRestore=false; failApply=false; b.value=false
retryStop=faulty:Start({})
assert(view.GlowTR.alpha==1, 'pending decoration restore is retried before restart')
assert(retryStop(), 'decoration rollback can be stopped')
view.GlowTR.SetAlpha=oldTR; view.GlowBL.SetAlpha=oldBL

a,b=reset()
faulty=env.Create(a,b)
config.failDisable=true
assert(not pcall(function() faulty:Start({}) end) and created[#created].destroyed,
    'ticker setup failure destroys the acquired ticker')
config.failDisable=false
retryStop=faulty:Start({})
assert(not pcall(function() faulty:Start({}) end), 'a second active start is rejected')
local stoppedTicker=created[#created]
stoppedTicker.failStop=true
assert(retryStop() and stoppedTicker.destroyed, 'successful ticker destruction satisfies a failed frame stop')
retryStop=faulty:Start({})
local reentryAccepted
a.onRemove=function() reentryAccepted=pcall(function() faulty:Start({}) end) end
assert(retryStop() and reentryAccepted==false, 'cleanup rejects reentrant startup')
assert(#a.listeners==0 and #b.listeners==0, 'normal and faulted runs leave no registered listeners')
a,b=reset(); a.value=true
faulty=env.Create(a,b)
config.failStart=true
assert(not pcall(function() faulty:Start({}) end) and created[#created].destroyed
    and #a.listeners==0 and #b.listeners==0, 'initial frame update failure rolls back subscriptions and ticker')
config.failStart=false
retryStop=faulty:Start({})
local retryTicker=created[#created]
retryTicker.failDestroy=true
assert(not retryStop() and not pcall(function() faulty:Start({}) end),
    'persistent ticker destruction failure blocks restart')
retryTicker.failDestroy=false
local finalStop=faulty:Start({})
assert(retryTicker.destroyed and finalStop(), 'ticker destruction is retried before restart')
a,b=reset()
faulty=env.Create(a,b)
local poison=setmetatable({}, {__tostring=function() error('formatting failed') end})
local originalRemove=a.OnChanged.Remove
a.OnChanged.Remove=function() error(poison) end
b.failAdd=true
local oldWarn=_G.WARN
_G.WARN=function() end
ok,err=pcall(function() faulty:Start({}) end)
_G.WARN=oldWarn
assert(not ok and type(err)=='string' and string.find(err,'injected add failure',1,true)
    and #b.listeners==0 and created[#created].destroyed,
    'a bad cleanup diagnostic cannot mask startup failure or skip other cleanup')
a.OnChanged.Remove=originalRemove; b.failAdd=false
finalStop=faulty:Start({})
assert(finalStop(), 'cleanup can be retried after a bad diagnostic')
print('PASS: minimap visibility, manual override, border and cleanup')
