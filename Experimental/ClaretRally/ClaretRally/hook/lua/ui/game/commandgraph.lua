-- Observe native command-graph visibility and drag lifetime. Custom world
-- shapes and MAUI controls have no proven native command-node underlay.
local previousShow=OnCommandGraphShow
local previousBegin=OnCommandDragBegin
local previousEnd=OnCommandDragEnd
local shown,dragging=false,false
local depth,faulted=0,false
local pack=table.pack or function(...) return arg end
local listener

function ClaretRallyGraphBusy()
    return shown or dragging or depth>0 or faulted
end

-- Bounded reason enum for visibility diagnostics; no command data.
function ClaretRallyGraphReason()
    if depth>0 then return 'dispatch' end
    if faulted then return 'fault' end
    if dragging then return 'dragging' end
    if shown then return 'shown' end
    return 'clear'
end

function ClaretRallyWatchGraph(fn)
    listener=fn
    return function()
        if listener==fn then listener=nil end
    end
end

local function Publish()
    if listener then
        local ok,err=pcall(listener,ClaretRallyGraphBusy())
        if not ok then WARN('[Claret Rally] Command graph observer: '..tostring(err)) end
    end
end

-- Lua 5.0 unpack ignores range arguments: preserve the predecessor's
-- complete return tuple, including intermediate and trailing nil values.
local function ReturnTail(values,index)
    if index<=values.n then return values[index],ReturnTail(values,index+1) end
end

local function Finish(values)
    depth=depth-1
    faulted=not values[1]
    Publish()
    if not values[1] then error(values[2],0) end
    return ReturnTail(values,2)
end

function OnCommandGraphShow(show)
    depth=depth+1
    shown=show==true
    Publish()
    return Finish(pack(pcall(previousShow,show)))
end

function OnCommandDragBegin()
    depth=depth+1
    dragging=true
    Publish()
    return Finish(pack(pcall(previousBegin)))
end

function OnCommandDragEnd(event,cmdId)
    depth=depth+1
    dragging=false
    Publish()
    return Finish(pack(pcall(previousEnd,event,cmdId)))
end
