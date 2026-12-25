-- Imported by the reclaim hook before UserSync caches the stock handlers.
-- No sim callback, army lookup, orders, selection changes or source mutation.
local Index = import('/mods/ClaretReclaim/modules/Index.lua')
local Settings = import('/mods/ClaretReclaim/modules/Settings.lua')
-- Pre-CreateUI packets must survive UserSync's early local callback cache.
-- No display replacement is authorized until Core starts the feature scope.
local index=Index.New()
local owner,pinned,graph,lastTick=nil,false,false,nil
local bound,prepared,collecting,feedFailed=false,false,true,false
function BindFeed() bound=true end
function Prepared()
    if feedFailed then return end
    if not collecting then
        -- A retained UI Lua environment may have forwarded packets between
        -- sessions; don't present the next index as a complete snapshot.
        index=Index.New(); index.rewound=true; index.partialReason='restart'
        collecting=true
    end
    prepared=true
end
function Active() return not feedFailed and owner~=nil and owner.ready==true end
function CanReceive() return not feedFailed and collecting end
function Decline()
    if not owner then index=nil; lastTick=nil; collecting=false; prepared=false end
end
-- A secondary feed must not abort the remainder of FAF's UserSync packet.
-- Fail closed for this native hook lifetime even if another cleanup fails.
function FailFeed(reason)
    if feedFailed then return end
    feedFailed,collecting=true,false
    local current=owner
    if current and current.fail then current.fail(nil,reason) end
    if current and owner==current then current.close() end
    Decline()
end
function AfterCreate()
    -- Either native hook order works: ReUI loads Main before invoking native
    -- CreateUI, and starts the registered Core feature in its post-create pass.
    if owner and owner.parent~=owner.game.GetGameParent() then owner.close() end
    if not prepared and not owner then Decline() end
end

-- A new simulator can resume at the same or a later UI-observed tick. This
-- invalidates our records and both renderer pools, not the current user's
-- pin, settings, command handlers, or anyone else's controls.
function ResetEpoch(reason)
    if not collecting then return end
    index=Index.New()
    index.rewound=true
    index.partialReason=reason
    lastTick=nil
    if owner then
        for i=1,2 do
            local slot=owner.views[i]
            if slot then
                owner.views[i]=nil
                owner.paint.Destroy(slot)
            end
        end
    end
end

local function epoch()
    local tick=GameTick()
    if lastTick and tick<lastTick then ResetEpoch('rewind') end
    lastTick=tick
end
function Receive(points)
    if not collecting then return end
    epoch()
    Index.Apply(index,points)
end
function Area(rect)
    if not collecting then return end
    epoch()
    Index.SetArea(index,rect)
end

local function wake()
    if owner and owner.ready and not IsDestroyed(owner.driver) then owner.driver:SetNeedsFrameUpdate(true) end
end
function Show(show) pinned=show==true; wake() end
function Toggle() pinned=not pinned; wake() end
function Graph(show) graph=show==true; wake() end

local function releaseView(o,i)
    local v=o.flags[i]
    if v and not IsDestroyed(v) and not v.ReclaimThread and v.ShowingReclaim==o.published[i] then v.ShowingReclaim=o.before[i] end
    o.flags[i],o.before[i],o.published[i]=nil,nil,nil
end

local function frame(o,dt)
    local mode=o.command.GetCommandMode()
    local reclaim=o.opts.claret_exact_command==1 and mode[1]=='order' and mode[2] and mode[2].name=='RULEUCC_Reclaim'
    local manual=pinned or (graph and IsKeyDown('Control')) or reclaim
    local auto=o.opts.claret_exact_auto
    local automatic=auto=='icons' or auto=='full'
    local active=manual or automatic
    -- Keep manual pin/graph/order independent from the persistent auto mode.
    -- An automatic icon-only display temporarily upgrades on manual input.
    local details=manual or auto=='full'
    epoch()
    for i=1,2 do
        local view
        if i==1 then view=o.world.viewLeft else view=o.world.viewRight end
        local old=o.flags[i]
        if old~=view then
            releaseView(o,i)
            if view and not IsDestroyed(view) then
                if view.ReclaimThread or view.ShowingReclaim then error('New view has a reclaim owner') end
                o.flags[i],o.before[i],o.published[i]=view,view.ShowingReclaim,view.ShowingReclaim
            end
        end
        local slot=o.views[i]
        if slot and (slot.view~=view or IsDestroyed(slot.layer)) then
            o.paint.Destroy(slot); o.views[i]=nil; slot=nil
        end
        if view and not IsDestroyed(view) then
            -- A foreign writer has claimed this live flag/thread; do not fight
            -- it or restore a value we no longer own on the way out.
            if view.ReclaimThread or view.ShowingReclaim~=o.published[i] then error('Reclaim owner changed') end
            if o.published[i]~=(active==true) then view.ShowingReclaim=active==true; o.published[i]=view.ShowingReclaim end
            if active and not o.game.gameUIHidden and not view:IsHidden() then
                if not slot then slot=o.paint.Create(view,o.opts);o.views[i]=slot end
                o.paint.Frame(slot,index,o.opts,dt,details)
            elseif slot then o.paint.Hide(slot) end
        end
    end
    -- While Shift is down, Ctrl can change even in a paused replay.
    if not pinned and not graph and not reclaim and not automatic then o.driver:SetNeedsFrameUpdate(false) end
end

function Start(scope,config)
    local game=import('/lua/ui/game/gamemain.lua')
    local world=import('/lua/ui/game/worldview.lua')
    -- This import also installs the native feed hook when it was not needed
    -- earlier. A missing hook, stale Core or existing stock renderer wins.
    import('/lua/ui/game/reclaim.lua')
    local parent=game.GetGameParent()
    if owner then
        if owner.parent==parent then error('Duplicate reclaim session') end
        owner.close()
    end
    local left=world.viewLeft
    if feedFailed or not Settings.Eligible() or not bound or not parent or IsDestroyed(parent) or not left
        or left.ReclaimThread or left.ShowingReclaim then Decline(); error('Reclaim display unavailable or already owned') end
    local o={game=game,world=world,parent=parent,views={},flags={},before={},published={},opts=config,token={}}
    owner=o
    local live=true
    local function retire()
        if not live then return end
        live=false
        -- Revoke cached presentation handlers before removing any controls.
        local current=owner==o
        if current then
            owner,pinned,graph,lastTick=nil,false,false,nil
            collecting,prepared,index=false,false,nil
        end
        if o.release then o.release() end
        for i=1,2 do
            if current then releaseView(o,i) end
            if o.paint then o.paint.Destroy(o.views[i]) end
        end
    end
    o.close=function()
        retire()
        if o.driver and not IsDestroyed(o.driver) then o.driver:Destroy() end
    end
    scope:Defer(retire)
    o.fail=scope:Guard(function(_,reason) error(reason) end)
    collecting=true
    if not index then index=Index.New(); index.rewound=true; index.partialReason='restart' end
    o.command=import('/lua/ui/game/commandmode.lua')
    o.paint=import('/mods/ClaretReclaim/modules/View.lua')
    local driver=scope:Own(import('/lua/maui/group.lua').Group(parent))
    o.driver=driver
    local previous=driver.OnDestroy
    driver.OnDestroy=function(self)
        retire()
        if previous then previous(self) end
    end
    local layout=import('/lua/maui/layouthelpers.lua')
    layout.SetDimensions(driver,1,1); layout.AtLeftTopIn(driver,parent)
    driver:DisableHitTest()
    -- FAF 3841 stores command behaviors by key, without a public remove/get
    -- pair. Retired callbacks capture only a token and cannot wake a later run.
    local token=o.token
    local function onCommand() if owner and owner.token==token then wake() end end
    o.release=config.bind(scope,onCommand)
    o.command.AddStartBehavior(onCommand,'ClaretExactReclaim')
    o.command.AddEndBehavior(onCommand,'ClaretExactReclaim')
    driver.OnFrame=scope:Guard(function(_,dt) if owner==o and o.ready then frame(o,dt) end end)
    o.ready=true
    wake()
end
