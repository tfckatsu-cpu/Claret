-- Run the real hook in unmodified PUC Lua 5.0.3 to exercise implicit vararg
-- packing and preserve the predecessor's nil/arity/error behavior.
local count=0
local calls=0
local observed={}
function WARN() end
function OnCommandGraphShow(show)
    calls=calls+1
    assert(ClaretRallyGraphBusy(),'stock predecessor remains protected in flight')
    if show then return 'stock',nil,17,nil end
    return
end
function OnCommandDragBegin()
    assert(ClaretRallyGraphBusy())
    return nil
end
function OnCommandDragEnd(event,id)
    assert(ClaretRallyGraphBusy() and event.token==42)
    if id==2 then error('stock failure') end
    return id,nil
end
local base=arg and arg[1] or 'ClaretRally'
dofile(base..'/hook/lua/ui/game/commandgraph.lua')
local function pack(...) return arg end
local off=ClaretRallyWatchGraph(function(busy)
    count=count+1
    table.insert(observed,busy)
end)
local result=pack(OnCommandGraphShow(true))
assert(result.n==4 and result[1]=='stock' and result[2]==nil and result[3]==17 and result[4]==nil)
assert(ClaretRallyGraphBusy() and calls==1)
result=pack(OnCommandGraphShow(false))
assert(result.n==0 and not ClaretRallyGraphBusy() and calls==2)
assert(count==4 and observed[1] and observed[2] and observed[3] and observed[4]==false)
result=pack(OnCommandDragBegin())
assert(result.n==1 and result[1]==nil and ClaretRallyGraphBusy())
result=pack(OnCommandDragEnd({token=42},1))
assert(result.n==2 and result[1]==1 and result[2]==nil and not ClaretRallyGraphBusy())
OnCommandDragBegin()
local ok,err=pcall(OnCommandDragEnd,{token=42},2)
assert(not ok and string.find(err,'stock failure',1,true) and ClaretRallyGraphBusy())
OnCommandGraphShow(false);assert(not ClaretRallyGraphBusy())
local before=count;off();OnCommandGraphShow(true);assert(count==before)
print('PASS PUC Lua 5.0.3 real graph hook: exact return arity, in-flight visibility, error and observer removal')
