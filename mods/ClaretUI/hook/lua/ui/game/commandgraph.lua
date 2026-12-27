-- Observe native command-graph visibility and drag lifetime. Custom world
-- shapes and MAUI controls have no proven native command-node underlay.
local previousShow=OnCommandGraphShow
local previousBegin=OnCommandDragBegin
local previousEnd=OnCommandDragEnd
local shown,dragging=false,false
local depth,faulted=0,false
local listener

function ClaretUIRallyGraphBusy()
    return shown or dragging or depth>0 or faulted
end

-- Bounded reason enum for visibility diagnostics; no command data.
function ClaretUIRallyGraphReason()
    if depth>0 then return 'dispatch' end
    if faulted then return 'fault' end
    if dragging then return 'dragging' end
    if shown then return 'shown' end
    return 'clear'
end

function ClaretUIRallyWatchGraph(fn)
    listener=fn
    return function()
        if listener==fn then listener=nil end
    end
end

local function Publish()
    if listener then
        local ok,err=pcall(listener,ClaretUIRallyGraphBusy())
        if not ok then WARN('[Claret Rally] Command graph observer: '..tostring(err)) end
    end
end

-- FAF's engine notifications have no return values. Keep the error path
-- visible and keep the overlay suppressed until the next successful event.
local function Finish(ok, err)
    depth=depth-1
    faulted=not ok
    Publish()
    if not ok then error(err,0) end
end

function OnCommandGraphShow(show)
    depth=depth+1
    shown=show==true
    Publish()
    Finish(pcall(previousShow,show))
end

function OnCommandDragBegin()
    depth=depth+1
    dragging=true
    Publish()
    Finish(pcall(previousBegin))
end

function OnCommandDragEnd(event,cmdId)
    depth=depth+1
    dragging=false
    Publish()
    Finish(pcall(previousEnd,event,cmdId))
end
