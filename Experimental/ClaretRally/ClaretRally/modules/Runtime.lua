local Ledger=import('/mods/ClaretRally/modules/Ledger.lua')
local Geometry=import('/mods/ClaretRally/modules/Geometry.lua')
local View=import('/mods/ClaretRally/modules/View.lua')
local Settings=import('/mods/ClaretRally/modules/Settings.lua')
local Group=import('/lua/maui/group.lua').Group
local Layout=import('/lua/maui/layouthelpers.lua')
local NAME='ClaretRally.Routes'
local serial=0
local MAX_MARKERS=384
local len=table.getn

function Start(scope,opts,theme,language,finishRetirement)
    local Game=import('/lua/ui/game/gamemain.lua')
    local World=import('/lua/ui/game/worldview.lua')
    local Graph=import('/lua/ui/game/commandgraph.lua')
    local army=Game.OriginalFocusArmy
    if SessionIsReplay() or type(army)~='number' or army<1 then return end
    local parent=Game.GetGameParent()
    if not parent or IsDestroyed(parent) then return end
    local o={ledger=Ledger.New(army),theme=theme,plan={},slots={},failed={},omitted=0,
        config=Settings.Read(opts),active=true,needSeed=true,alpha=0,wanted=true,ready=false}
    o.localize=function(key) return language.Text(key) end
    serial=serial+1
    local callbackName=NAME..'.'..tostring(serial)
    local cleanups={}
    local expected
    local graphEpoch=0
    local driver,driverDestroying
    local function NativeBusy()
        -- The physical Shift predicate covers startup with the graph already
        -- shown, as well as a callback that was replaced by another UI mod.
        local ok,shift=pcall(IsKeyDown,'Shift')
        if not ok or type(shift)~='boolean' or shift then return true end
        if type(Graph.ClaretRallyWatchGraph)~='function' then return true end
        local graphOK,busy=pcall(Graph.ClaretRallyGraphBusy)
        return not graphOK or busy~=false
    end
    local function Pause()
        o.paused=true
        o.alpha=0
        o.ready=false
        for i=1,2 do
            if o.slots[i] then View.Hide(o.slots[i]) end
        end
    end
    local function Own()
        local actual=GetFocusArmy()
        return o.active and Game.GetGameParent()==parent and not SessionIsReplay() and not IsObserver() and Game.OriginalFocusArmy==army
            and actual==army and (expected==nil or expected==actual)
    end
    o.canDraw=function(view)
        return Own() and not NativeBusy() and not o.paused and (not Game.gameUIHidden or o.alpha>0) and not IsDestroyed(parent)
            and not IsDestroyed(view) and not view:IsHidden()
            and (World.viewLeft==view or World.viewRight==view)
    end
    local function Detach()
        for i=1,2 do
            local slot=o.slots[i]
            o.slots[i]=nil
            if slot then
                local ok,err=pcall(View.Destroy,slot)
                if not ok then WARN('[Claret Rally] View cleanup: '..tostring(err)) end
            end
        end
        o.failed={}
    end
    local function Clear()
        Ledger.Reset(o.ledger)
        o.plan,o.omitted={},0
        o.alpha,o.ready=0,false
        o.needSeed=true
        Detach()
    end
    local function Retire()
        if not o.active then return end
        o.active=false
        if driver and not driverDestroying and not IsDestroyed(driver) then driver:SetNeedsFrameUpdate(false) end
        local pending=cleanups
        cleanups={}
        for i=len(pending),1,-1 do
            local ok,err=pcall(pending[i])
            if not ok then WARN('[Claret Rally] Callback cleanup: '..tostring(err)) end
        end
        Clear()
    end
    local function FinishOff()
        if o.active and not o.wanted then
            Retire()
            if finishRetirement then finishRetirement() end
        end
    end
    scope:Defer(Retire)
    driver=Group(parent)
    scope:Defer(function()
        if not driverDestroying and not IsDestroyed(driver) then driver:Destroy() end
    end)
    local previous=driver.OnDestroy
    driver.OnDestroy=function(self)
        if driverDestroying then return end
        driverDestroying=true
        local finishing=o.active and not o.wanted
        Retire()
        local ok,err=true,nil
        if previous then ok,err=pcall(previous,self) end
        local finished,finishError=true,nil
        if finishing and finishRetirement then finished,finishError=pcall(finishRetirement) end
        if not ok then error(err,0) end
        if not finished then error(finishError,0) end
    end
    driver:DisableHitTest()
    Layout.SetDimensions(driver,1,1)
    Layout.AtLeftTopIn(driver,parent)

    -- UnitData only provides delivered UI IDs, not a complete army census.
    local function Seed(data)
        if type(data)~='table' then return end
        for id,record in pairs(data) do
            if type(record)=='table' and (record.army==army or record.army==nil) then Ledger.Enqueue(o.ledger,id) end
        end
    end
    local function Selected(event)
        if Own() and event then
            for _,unit in ipairs(event.newSelection or {}) do Ledger.Observe(o.ledger,unit) end
        end
    end
    local function Sync(data)
        if not o.active or type(data)~='table' then return end
        if data.FocusArmyChanged then
            local new=type(data.FocusArmyChanged)=='table' and data.FocusArmyChanged.new
            -- Do not assume getter settlement yet. Clear before the stock
            -- UnitData merge, including a fast A→B→A transition.
            expected=type(new)=='number' and new or false
            Clear()
            FinishOff()
        end
        if not Own() then return end
        if data.UnitData then Seed(data.UnitData) end
        if type(data.ReleaseIds)=='table' then for id in pairs(data.ReleaseIds) do Ledger.Release(o.ledger,id) end end
        if data.ArmyTransfer then o.needSeed=true end
    end

    local function Beat()
        if not Own() then
            if not o.needSeed then Clear() end
            FinishOff()
            return
        end
        if Game.gameUIHidden and o.alpha<=0 then
            o.plan,o.omitted={},0
            o.ready=false
            Detach()
            driver:SetNeedsFrameUpdate(false)
            FinishOff()
            return
        end
        local startedBusy=NativeBusy()
        if startedBusy then Pause();FinishOff() end
        if not o.active then return end
        local epoch=o.ledger.epoch
        local sampledGraph=graphEpoch
        local function ObserveList(query)
            local ok,units=pcall(query)
            if ok and type(units)=='table' then
                for _,unit in ipairs(units) do
                    if epoch~=o.ledger.epoch or not Own() then return end
                    Ledger.Observe(o.ledger,unit)
                end
            end
        end
        if o.needSeed then
            Seed(UnitData)
            ObserveList(GetSelectedUnits)
            if epoch~=o.ledger.epoch or not Own() then return end
            o.needSeed=false
        end
        ObserveList(GetIdleFactories)
        if epoch~=o.ledger.epoch or not Own() then return end
        Ledger.Discover(o.ledger,128)
        if epoch~=o.ledger.epoch or not Own() then return end
        Ledger.Sample(o.ledger)
        if epoch~=o.ledger.epoch or not Own() then return end
        local plan,remaining,omitted={},MAX_MARKERS,0
        -- Admit whole observed routes, never present a truncated chain as a
        -- final rally point. Deterministic discovery order bounds native work.
        for _,record in ipairs(o.ledger.routes) do
            local size=len(record.queue)+1
            if size<=remaining then
                if not record.geometry then record.geometry=Geometry.Build(record.origin,record.queue) end
                table.insert(plan,record);remaining=remaining-size
            else omitted=omitted+1 end
        end
        o.plan,o.omitted=plan,omitted
        -- Never reveal a possibly provisional snapshot captured during a drag.
        if not startedBusy and sampledGraph==graphEpoch and not NativeBusy() then
            o.paused=false
            if not Game.gameUIHidden and o.wanted then o.ready=true end
        end
        o.config=Settings.Read(opts)
        if not IsDestroyed(driver) then driver:SetNeedsFrameUpdate(true) end
    end

    local function Frame(_,delta)
        if not o.active then return end
        if not Own() then
            if not o.needSeed then Clear() end
            driver:SetNeedsFrameUpdate(false)
            FinishOff()
            return
        end
        if NativeBusy() then Pause();FinishOff() end
        if not o.active then return end
        if o.paused then
            -- Keep the pooled layer hidden. It is refreshed from a fresh
            -- stock beat before revealing again; no per-frame recreation.
            -- Retire a replaced/hidden native view even while paused.
            for i=1,2 do
                local slot=o.slots[i]
                local view=slot and slot.view
                if slot and (IsDestroyed(view) or view:IsHidden() or
                    (World.viewLeft~=view and World.viewRight~=view) or not View.Owns(slot)) then
                    View.Destroy(slot)
                    o.slots[i]=nil
                end
            end
            return
        end
        -- Same 150 ms reversible frame-delta fade as Core MarkerFade.
        -- No usable frame delta means snap to target, never retain an
        -- indefinite retirement lease. The native graph always snaps off.
        if Game.gameUIHidden then o.ready=false end
        local shown=o.wanted and not Game.gameUIHidden and o.ready
        local target=shown and 1 or 0
        local step=type(delta)=='number' and delta-delta==0 and delta>0 and delta/.15 or 1
        o.alpha=math.min(o.alpha+step,math.max(o.alpha-step,target))
        if o.alpha<=0 and target==0 then
            if Game.gameUIHidden then o.plan,o.omitted={},0;o.ready=false end
            Detach()
            driver:SetNeedsFrameUpdate(false)
            FinishOff()
            return
        end
        o.config=Settings.Read(opts)
        local any=o.plan[1] or o.ledger.unknown>0 or o.omitted>0 or o.ledger.limited>0 or o.ledger.discoveryLimited
        for i=1,2 do
            local view=i==1 and World.viewLeft or World.viewRight
            -- Lua and/or fallback when viewLeft is nil must not duplicate
            -- the right view under both indices.
            if i==1 then view=World.viewLeft end
            if i==2 and view==World.viewLeft then view=nil end
            local slot=o.slots[i]
            if slot and (slot.view~=view or not any or not o.canDraw(view)) then
                View.Destroy(slot);o.slots[i]=nil;slot=nil
            end
            if slot and not View.Owns(slot) then
                o.failed[i]=slot.view
                View.Destroy(slot);o.slots[i]=nil;slot=nil
            end
            if o.failed[i]~=view then o.failed[i]=nil end
            if any and view and o.canDraw(view) and not o.failed[i] then
                if not slot and shown then
                    slot=View.Attach(o,view);o.slots[i]=slot
                    if not slot then o.failed[i]=view end
                end
                if slot and not View.Frame(slot) then
                    View.Destroy(slot);o.slots[i]=nil
                end
            end
        end
        if not any or (not o.wanted and not o.slots[1] and not o.slots[2]) then
            o.alpha=0
            driver:SetNeedsFrameUpdate(false)
            FinishOff()
        end
    end
    driver.OnFrame=scope:Guard(Frame)

    -- Register cleanups before native registration. The stock UI beat (not a
    -- throttled or user-lowered cadence) samples the authoritative queues.
    local beat=scope:Guard(Beat)
    table.insert(cleanups,function() Game.RemoveBeatFunction(beat) end)
    Game.AddBeatFunction(beat)
    table.insert(cleanups,function() RemoveOnSyncCallback(callbackName) end)
    AddOnSyncCallback(scope:Guard(Sync),callbackName)
    table.insert(cleanups,function() Game.ObserveSelection:AddObserver(nil,callbackName) end)
    Game.ObserveSelection:AddObserver(scope:Guard(Selected),callbackName)
    if Graph.ClaretRallyWatchGraph then
        table.insert(cleanups,Graph.ClaretRallyWatchGraph(function()
            if o.active then
                graphEpoch=graphEpoch+1
                Pause()
                FinishOff()
            end
        end))
    end
    Beat()
    return function(wanted)
        if not o.active then return false end
        o.wanted=wanted==true
        if o.wanted then
            -- Reverse from current alpha; an unseen/recreated view still
            -- waits for an authoritative stock sample.
            if not o.ready then Beat() end
            if o.active and not IsDestroyed(driver) then driver:SetNeedsFrameUpdate(true) end
            return false
        end
        local safe=Own() and not NativeBusy() and not o.paused and not Game.gameUIHidden
        if safe and o.alpha>0 and (o.slots[1] or o.slots[2]) and not IsDestroyed(driver) then
            driver:SetNeedsFrameUpdate(true)
            return true
        end
        return false
    end
end
