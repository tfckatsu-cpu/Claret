local Ledger=import('/mods/ClaretUI/modules/rally/Ledger.lua')
local Geometry=import('/mods/ClaretUI/modules/rally/Geometry.lua')
local View=import('/mods/ClaretUI/modules/rally/View.lua')
local Settings=import('/mods/ClaretUI/modules/rally/Settings.lua')
local Group=import('/lua/maui/group.lua').Group
local Layout=import('/lua/maui/layouthelpers.lua')
local NAME='ClaretUI.Rally.Routes'
local serial=0
local MAX_MARKERS=384
local len=table.getn

function Start(scope,opts,theme,language,finishRetirement,minimapOption)
    local Game=import('/lua/ui/game/gamemain.lua')
    local World=import('/lua/ui/game/worldview.lua')
    local Minimap=import('/lua/ui/game/minimap.lua')
    local Graph=import('/lua/ui/game/commandgraph.lua')
    local watchGraph=rawget(Graph,'ClaretUIRallyWatchGraph')
    local army=Game.OriginalFocusArmy
    if SessionIsReplay() or type(army)~='number' or army<1 then
        pcall(LOG,'[Claret Rally] start skipped: replay or original focus unavailable')
        return
    end
    local parent=Game.GetGameParent()
    if not parent or IsDestroyed(parent) then
        pcall(LOG,'[Claret Rally] start skipped: game parent unavailable')
        return
    end
    local o={ledger=Ledger.New(army),theme=theme,plan={},slots={},failed={},omitted=0,
        config=Settings.Read(opts,minimapOption),active=true,needSeed=true,alpha=0,wanted=true,ready=false}
    o.localize=function(key) return language.Text(key) end
    serial=serial+1
    local callbackName=NAME..'.'..tostring(serial)
    local cleanups={}
    local expected
    local graphEpoch=0
    local driver,driverDestroying
    local forceSample,lastBusy=false,false
    local function ViewAt(index)
        if index==1 then return World.viewLeft end
        if index==2 then
            if World.viewRight~=World.viewLeft then return World.viewRight end
            return
        end
        if not o.config.minimap or not o.wanted or Game.gameUIHidden then return end
        local controls=Minimap.controls
        local display=controls and controls.displayGroup
        if display and not IsDestroyed(display) and not display:IsHidden() then
            local view=controls.miniMap
            if view~=World.viewLeft and view~=World.viewRight then return view end
        end
    end
    local function NativeBusy()
        -- The physical Shift predicate covers startup with the graph already
        -- shown, as well as a callback that was replaced by another UI mod.
        local ok,shift=pcall(IsKeyDown,'Shift')
        if not ok then return true,'key-error' end
        if type(shift)~='boolean' then return true,'key-'..type(shift) end
        if shift then return true,'shift-held' end
        if type(watchGraph)~='function' then return true,'graph-watch-missing' end
        local graphOK,busy=pcall(Graph.ClaretUIRallyGraphBusy)
        if not graphOK then return true,'graph-error' end
        if busy~=false then
            local reasonOK,reason=pcall(Graph.ClaretUIRallyGraphReason)
            if busy==true and reasonOK and (reason=='shown' or reason=='dragging' or reason=='dispatch' or reason=='fault') then
                return true,'graph-'..reason
            end
            return true,busy==true and 'graph-busy' or 'graph-'..type(busy)
        end
        return false,'clear'
    end
    local reports,lastReport,beatIndex,nextReport=0,nil,0,1
    local seenTracked,seenPlan,seenAttach,seenDraw,seenProjected,seenStroke=false,false,false,false,false,false
    local selectedCount,idleCount=0,0
    local function ReportInner(reason,force)
        if not force then beatIndex=beatIndex+1 end
        -- At most 16 meaningful state changes. Reserve milestones for the
        -- first accepted factory, admitted route and actual marker/render
        -- receipt so routine discovery cannot exhaust visibility evidence.
        if reports>=16 then return end
        local _,keyGraph=NativeBusy()
        local slots,markers,rendered,strokes,screenStrokes,views,capable=0,0,0,0,0,0,0
        for i=1,3 do
            local view=ViewAt(i)
            if view and not IsDestroyed(view) then
                views=views+1
                if View.HasNativeDraw(view) then capable=capable+1 end
            end
            local slot=o.slots[i]
            if slot and View.Owns(slot) then
                slots=slots+1;markers=markers+(slot.visibleCount or 0)
                if slot.hasRendered then rendered=rendered+1 end
                strokes=strokes+(slot.drawCount or 0)
                screenStrokes=screenStrokes+(slot.screenCount or 0)
            end
        end
        local tracked=o.ledger.count>0
        local admitted=len(o.plan)>0
        local attempted=o.lastAttach~=nil
        local drawn=rendered>0
        local projected=markers>0
        local stroked=strokes>0 or screenStrokes>0
        local milestone=(tracked and not seenTracked) or (admitted and not seenPlan) or (attempted and not seenAttach)
            or (drawn and not seenDraw) or (projected and not seenProjected) or (stroked and not seenStroke)
        if not milestone and (reports>=10 or beatIndex<nextReport) then return end
        local rejection,queueFault,rejectionKinds,queueKinds={},{},{},{}
        for _,k in ipairs({'nil','dead','army','id','lookup','category','api'}) do
            if o.ledger.rejects[k] then table.insert(rejection,k..'='..math.min(o.ledger.rejects[k],99999));table.insert(rejectionKinds,k) end
        end
        for _,k in ipairs({'api','origin','queue-type','queue-key','queue-gap','entry-type','command-type','position','command-id','valid-terminal','command-Guard','command-Capture','command-Nuke','command-Tactical','command-TransportLoadUnits','command-TransportReverseLoadUnits','command-TransportUnloadUnits','command-OverCharge','command-Reclaim','command-Repair','command-Sacrifice','command-Teleport','command-BuildFactory','command-Upgrade','command-Stop','unknown'}) do
            if o.ledger.queueFaults[k] then table.insert(queueFault,k..'='..o.ledger.queueFaults[k]);table.insert(queueKinds,k) end
        end
        local msg=string.format('state=%s gate=%s frame=%s attach=%s selected=%d idle=%d tracked=%d pending=%d routes=%d empty=%d unknown=%d limited=%d patrol-limited=%d plan=%d views=%d shapes-capable=%d slots=%d projected=%d render-callbacks=%d draw-calls=%d screen-strokes=%d reject=[%s] queue=[%s]',
            reason,keyGraph,o.lastFrame or 'not-called',o.lastAttach or 'not-attempted',selectedCount,idleCount,o.ledger.count,math.max(0,o.ledger.tail-o.ledger.head+1),len(o.ledger.routes),o.ledger.empty,o.ledger.unknown,o.ledger.limited,o.ledger.patrolLimited,len(o.plan),views,capable,slots,markers,rendered,strokes,screenStrokes,table.concat(rejection,','),table.concat(queueFault,','))
        -- Signature records stages, not cumulative counters or changing
        -- factory counts. The log still gives actual counts for diagnosis.
        local signature=table.concat({reason,keyGraph,o.lastFrame or 'not-called',o.lastAttach or 'not-attempted',
            tostring(selectedCount>0),tostring(idleCount>0),tostring(tracked),tostring(admitted),
            tostring(o.ledger.empty>0),tostring(o.ledger.unknown>0),tostring(o.ledger.limited>0),tostring(o.ledger.patrolLimited>0),
            tostring(views),tostring(capable),tostring(slots),tostring(projected),tostring(rendered),tostring(stroked),
            table.concat(rejectionKinds,','),table.concat(queueKinds,',')},'|')
        if milestone or signature~=lastReport then
            pcall(LOG,'[Claret Rally] '..msg)
            reports=reports+1;lastReport=signature;nextReport=beatIndex+10
            seenTracked=seenTracked or tracked;seenPlan=seenPlan or admitted;seenAttach=seenAttach or attempted
            seenDraw=seenDraw or drawn;seenProjected=seenProjected or projected;seenStroke=seenStroke or stroked
        end
    end
    local diagnosticFailed=false
    local function Report(reason,force)
        if diagnosticFailed then return end
        local ok=pcall(ReportInner,reason,force)
        if not ok then
            diagnosticFailed=true
            pcall(LOG,'[Claret Rally] diagnostic unavailable; feature remains unchanged')
        end
    end
    local ferryReport,ferryReports=nil,0
    local function ReportFerry()
        local stats=o.ledger.ferry
        if ferryReports>=6 or not stats.loadOrders or (stats.loadOrders==0 and stats.pickups==0) then return end
        local msg=string.format('ferry: transports=%d pickup-queues=%d load-orders=%d pickup-matches=%d',
            o.ledger.transportCount,stats.pickups,stats.loadOrders,stats.joined)
        if msg~=ferryReport then
            ferryReport=msg;ferryReports=ferryReports+1
            pcall(LOG,'[Claret Rally] '..msg)
        end
    end
    local Detach
    local function Pause()
        o.paused=true
        o.alpha=0
        o.ready=false
        -- Native Show recurses into children and can resurrect cached hides.
        -- Retire our entire display immediately; keep only the live ledger.
        Detach(true)
    end
    local function Own()
        if not o.active then return false,'inactive' end
        if Game.GetGameParent()~=parent then return false,'parent' end
        if SessionIsReplay() or IsObserver() then return false,'observer-replay' end
        if Game.OriginalFocusArmy~=army then return false,'original-focus' end
        local actual=GetFocusArmy()
        if actual~=army or (expected~=nil and expected~=actual) then return false,'focus' end
        return true,'own'
    end
    o.canDraw=function(view)
        return Own() and not NativeBusy() and not o.paused and (not Game.gameUIHidden or o.alpha>0) and not IsDestroyed(parent)
            and not IsDestroyed(view) and not view:IsHidden()
            and (World.viewLeft==view or World.viewRight==view or ViewAt(3)==view)
    end
    o.canDeathDraw=function(view)
        return o.wanted and o.ready and not Game.gameUIHidden and o.alpha>0 and o.canDraw(view)
    end
    o.captureDeath=function(record,release)
        local epoch=o.ledger.epoch
        if o.ledger.records[record.id]~=record or not Own() or not o.wanted or not o.ready or Game.gameUIHidden or NativeBusy() then return false end
        local captured=false
        for i=1,2 do
            local slot=o.slots[i]
            if slot and o.canDeathDraw(slot.view) and View.CaptureDeath(slot,record) then captured=true end
        end
        if captured and release and epoch==o.ledger.epoch and o.ledger.records[record.id]==record and Own() then
            Ledger.Release(o.ledger,record.id)
        end
        return captured
    end
    local function DetachView(i)
        local slot=o.slots[i]
        o.slots[i]=nil
        if slot then
            local ok,err=pcall(View.Destroy,slot)
            if not ok then WARN('[Claret Rally] View cleanup: '..tostring(err)) end
        end
    end
    Detach=function(preserveFailures)
        for i=1,3 do DetachView(i) end
        if not preserveFailures then o.failed={} end
    end
    local function RefreshConfig()
        local config=Settings.Read(opts,minimapOption)
        local changed=o.config.style~=config.style
        local hideMinimap=o.config.minimap and not config.minimap
        o.config=config
        -- A material/backend switch owns a fresh layer. Retire the entire
        -- previous display once, including glints and any death receipts.
        -- Never toggle Hide or reuse old native shapes across style changes.
        if changed then Detach()
        elseif hideMinimap then DetachView(3);o.failed[3]=nil end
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
            selectedCount=len(event.newSelection or {})
            for _,unit in ipairs(event.newSelection or {}) do Ledger.Observe(o.ledger,unit) end
            -- Native selection can change while the simulation is paused.
            -- Wake one fresh UI-frame sample, not a per-frame census.
            forceSample=true
            if driver and not IsDestroyed(driver) then driver:SetNeedsFrameUpdate(true) end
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
        if type(data.ReleaseIds)=='table' then
            local epoch=o.ledger.epoch
            for id in pairs(data.ReleaseIds) do
                local record=o.ledger.records[id]
                if record then o.captureDeath(record,false) end
                if epoch~=o.ledger.epoch or not Own() then return end
                if o.ledger.records[id]==record then Ledger.Release(o.ledger,id) end
            end
        end
        if data.ArmyTransfer then o.needSeed=true end
    end

    local function Beat()
        local own,reason=Own()
        if not own then
            if not o.needSeed then Clear() end
            Report(reason)
            FinishOff()
            return
        end
        if Game.gameUIHidden and o.alpha<=0 then
            o.plan,o.omitted={},0
            o.ready=false
            Detach()
            driver:SetNeedsFrameUpdate(false)
            Report('hud-hidden')
            FinishOff()
            return
        end
        local startedBusy=NativeBusy()
        if startedBusy then lastBusy=true;Pause();FinishOff() end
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
                return len(units)
            end
            return 0
        end
        if o.needSeed then
            Seed(UnitData)
            selectedCount=ObserveList(GetSelectedUnits) or 0
            if epoch~=o.ledger.epoch or not Own() then return end
            o.needSeed=false
        end
        idleCount=ObserveList(GetIdleFactories) or 0
        if epoch~=o.ledger.epoch or not Own() then return end
        Ledger.Discover(o.ledger,128)
        if epoch~=o.ledger.epoch or not Own() then return end
        Ledger.Sample(o.ledger,function(record) o.captureDeath(record,false) end)
        if epoch~=o.ledger.epoch or not Own() then return end
        ReportFerry()
        local plan,remaining,omitted={},MAX_MARKERS,0
        -- Admit whole observed routes, never present a truncated chain as a
        -- final rally point. Deterministic discovery order bounds native work.
        for _,record in ipairs(o.ledger.routes) do
            local size=len(record.queue)+1
            if size<=remaining then
                if not record.geometry then
                    local unit,origin,queue=record.unit,record.origin,record.queue
                    local ok,blueprint=pcall(function() return unit:GetBlueprint() end)
                    local valid=Ledger.RenderValid(unit,record.id,army)
                    if epoch~=o.ledger.epoch or not Own() or o.ledger.records[record.id]~=record
                        or record.unit~=unit or record.origin~=origin or record.queue~=queue then return end
                    if valid then record.geometry=Geometry.Build(origin,queue,ok and blueprint or nil) end
                end
                if record.geometry then
                    table.insert(plan,record);remaining=remaining-size
                end
            else omitted=omitted+1 end
        end
        o.plan,o.omitted=plan,omitted
        -- Never reveal a possibly provisional snapshot captured during a drag.
        if not startedBusy and sampledGraph==graphEpoch and not NativeBusy() then
            o.paused=false
            forceSample=false
            lastBusy=false
            if not Game.gameUIHidden and o.wanted then o.ready=true end
        end
        RefreshConfig()
        if not IsDestroyed(driver) then driver:SetNeedsFrameUpdate(true) end
        Report(o.paused and 'native-priority' or 'sampled')
    end

    local function Frame(_,delta)
        if not o.active then return end
        o.lastFrame='called'
        if not Own() then
            o.lastFrame='not-own'
            if not o.needSeed then Clear() end
            driver:SetNeedsFrameUpdate(false)
            FinishOff()
            return
        end
        local busy=NativeBusy()
        if busy then
            lastBusy=true
            Pause();FinishOff()
        elseif lastBusy then
            lastBusy=false
            forceSample=true
        end
        if not o.active then return end
        local frameSample=false
        if forceSample and not busy and not Game.gameUIHidden then
            -- Sim beats need not arrive while paused. Read the actual queue
            -- once on the next safe UI frame after graph/drag release or
            -- delivered selection, with the same snapshot/focus/epoch fences.
            forceSample=false
            Beat()
            -- A foreign reentrant callback during the read invalidates its
            -- snapshot; do not spin a new sample every frame on that fault.
            forceSample=false
            frameSample=true
            if not o.active then return end
        end
        if o.paused then
            o.lastFrame='native-priority'
            -- Pause retired the display synchronously. A fresh safe native
            -- read attaches a new layer only after graph/drag release.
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
            o.lastFrame='not-visible'
            if Game.gameUIHidden then o.plan,o.omitted={},0;o.ready=false end
            Detach()
            driver:SetNeedsFrameUpdate(false)
            FinishOff()
            return
        end
        RefreshConfig()
        local any=o.ledger.unknown>0 or o.omitted>0 or o.ledger.limited>0 or o.ledger.discoveryLimited
        local remaining=MAX_MARKERS
        for _,record in ipairs(o.plan) do
            if o.ledger.records[record.id]==record and record.geometry then
                remaining=remaining-len(record.geometry.markers)
            end
        end
        local hasRoute=remaining<MAX_MARKERS
        any=any or hasRoute
        for i=1,3 do
            local isMinimap=i==3
            local view=ViewAt(i)
            local content=hasRoute or (not isMinimap and any)
            local slot=o.slots[i]
            local effect=shown and View.HasDeath(slot)
            if slot and (slot.view~=view or (not content and not effect) or not o.canDraw(view)) then
                View.Destroy(slot);o.slots[i]=nil;slot=nil
            end
            if slot and not View.Owns(slot) then
                o.failed[i]=slot.view
                View.Destroy(slot);o.slots[i]=nil;slot=nil
            end
            if o.failed[i]~=view then o.failed[i]=nil end
            if (content or (slot and effect)) and view and o.canDraw(view) and not o.failed[i] then
                if not slot and shown then
                    local attachReason
                    slot,attachReason=View.Attach(o,view,isMinimap);o.slots[i]=slot
                    o.lastAttach=slot and slot.backend or attachReason or 'failed'
                    if not slot then o.failed[i]=view end
                end
                if slot then
                    local ok,shown=pcall(View.Frame,slot,delta,math.max(0,remaining))
                    if not ok or not shown then
                        o.lastFrame=ok and 'view-failed' or 'view-error'
                        local fault=not ok and not slot.dead and o.slots[i]==slot
                        if fault then View.ReportFailure(slot,shown,false) end
                        -- Destroy is the authority for obsolete pixels; a
                        -- separate Hide must not prevent final retirement.
                        View.Destroy(slot)
                        if o.slots[i]==slot then o.slots[i]=nil end
                        if fault then o.failed[i]=view end
                    end
                end
            end
        end
        local firstVisual=not seenAttach and o.lastAttach~=nil
        if not seenDraw or not seenProjected or not seenStroke then
            for i=1,3 do
                local slot=o.slots[i]
                if slot and ((not seenDraw and slot.hasRendered) or (not seenProjected and (slot.visibleCount or 0)>0) or (not seenStroke and ((slot.drawCount or 0)>0 or (slot.screenCount or 0)>0))) then firstVisual=true end
            end
        end
        if frameSample or firstVisual then Report(frameSample and 'frame-sampled' or 'frame-outcome',true) end
        local effect=shown and (View.HasDeath(o.slots[1]) or View.HasDeath(o.slots[2]))
        if (not any and not effect) or (not o.wanted and not next(o.slots)) then
            if not any and not effect then Detach() end
            o.alpha=0
            driver:SetNeedsFrameUpdate(false)
            FinishOff()
        end
    end
    driver.OnFrame=scope:Guard(Frame)
    -- Retire on the setting's change event, even before the next game
    -- beat/frame and while paused. Core owns persistence/rollback.
    local function WatchDisplayOption(option)
        if not option or not option.OnChanged then return end
        local changed=scope:Guard(function()
            if not o.active then return end
            RefreshConfig()
            if o.wanted and not IsDestroyed(driver) then driver:SetNeedsFrameUpdate(true) end
        end)
        table.insert(cleanups,function() option.OnChanged:Remove(changed) end)
        option.OnChanged:Add(changed)
    end
    WatchDisplayOption(opts.style)
    WatchDisplayOption(minimapOption)


    -- Register cleanups before native registration. The stock UI beat (not a
    -- throttled or user-lowered cadence) samples the authoritative queues.
    local beat=scope:Guard(Beat)
    table.insert(cleanups,function() Game.RemoveBeatFunction(beat) end)
    Game.AddBeatFunction(beat)
    table.insert(cleanups,function() RemoveOnSyncCallback(callbackName) end)
    AddOnSyncCallback(scope:Guard(Sync),callbackName)
    table.insert(cleanups,function() Game.ObserveSelection:AddObserver(nil,callbackName) end)
    Game.ObserveSelection:AddObserver(scope:Guard(Selected),callbackName)
    if watchGraph then
        table.insert(cleanups,watchGraph(function()
            if o.active then
                graphEpoch=graphEpoch+1
                forceSample=true
                Pause()
                FinishOff()
                if o.active and not IsDestroyed(driver) then driver:SetNeedsFrameUpdate(true) end
            end
        end))
    end
    pcall(LOG,'[Claret Rally] feature started; sampling known own factories')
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
        DetachView(3)
        local safe=Own() and not NativeBusy() and not o.paused and not Game.gameUIHidden
        if safe and o.alpha>0 and next(o.slots) and not IsDestroyed(driver) then
            driver:SetNeedsFrameUpdate(true)
            return true
        end
        return false
    end
end
