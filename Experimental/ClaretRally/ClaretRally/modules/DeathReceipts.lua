-- Source-shaped candidate helper only. A view commits only its successfully
-- rendered route receipts; an exact still-resolving own dead handle may
-- retire that one snapshot. No death inference from ReleaseIds or lookup loss.
local len=table.getn
local MAX_EFFECTS,MAX_ANCHORS,DURATION=4,96,.32
local function finite(n) return type(n)=='number' and n-n==0 end
local function position(p)
    if type(p)~='table' then return end
    local x,y,z=p[1],p[2],p[3]
    if finite(x) and finite(y) and finite(z) then return {x,y,z} end
end
local function anchors(record)
    local origin=position(record.origin)
    local queue=record.queue
    if not origin or type(queue)~='table' or len(queue)<1 or len(queue)>64 then return end
    local result={origin}
    for i=1,len(queue) do
        local p=queue[i] and position(queue[i].position)
        if not p then return end
        result[i+1]=p
    end
    return result
end
function New(lease)
    return {lease=lease,receipts={},effects={},closed=false,epoch=nil}
end
function Retire(state)
    state.closed=true
    state.receipts,state.effects={},{}
    state.epoch=nil
end
local function current(state,ledger,lease,safe)
    if state.closed or state.lease~=lease then return false end
    local ok,result=pcall(safe)
    return ok and result==true and not state.closed and state.lease==lease
end
-- `visible` is the current completed-frame map [record]=exact geometry,
-- not merely a sampled plan or a route admitted by the marker budget.
function Commit(state,ledger,lease,safe,visible)
    if state.lease~=lease then return false end
    if not current(state,ledger,lease,safe) then Retire(state);return false end
    if state.epoch~=ledger.epoch then state.effects={} end
    local receipts={}
    for record,geometry in pairs(visible or {}) do
        -- Ledger already copied and validated each vector. Do not copy route
        -- points on every frame merely to prepare an optional receipt.
        if record.geometry==geometry and ledger.records[record.id]==record
            and type(record.origin)=='table' and type(record.queue)=='table' and record.queue[1] then
            receipts[record]=geometry
        end
    end
    state.epoch=ledger.epoch
    state.receipts=receipts
    return true
end
local function exactIdentity(unit,id,army)
    -- Optional native getter IsDead can return true for absent underlying
    -- userdata. Prove the handle still resolves before AND after the query.
    return IsDestroyed(unit)==false and GetUnitById(id)==unit
        and unit:GetEntityId()==id and unit:GetArmy()==army
end
function Capture(state,ledger,lease,safe,record)
    local geometry=state.receipts[record]
    local epoch=ledger.epoch
    local function stillCurrent()
        return current(state,ledger,lease,safe) and ledger.epoch==epoch and state.epoch==epoch
            and ledger.records[record.id]==record and state.receipts[record]==geometry and record.geometry==geometry
    end
    if not geometry or not stillCurrent() then return false end
    local unit,id,army=record.unit,record.id,ledger.army
    local ok,dead=pcall(function()
        return unit~=nil and exactIdentity(unit,id,army) and stillCurrent()
            and unit:IsDead()==true and stillCurrent() and exactIdentity(unit,id,army) and stillCurrent()
    end)
    if not ok or dead~=true or not stillCurrent() then return false end
    local points=anchors(record)
    if not points or type(geometry.links)~='table' or record.unit~=unit or not stillCurrent() then return false end
    -- Copy the completed geometry's actual links, not a separately
    -- reconstructed linear chain (patrol may close to a non-adjacent node).
    -- At most one extra edge per route, no extra anchor or retained handles.
    local edges={}
    for _,edge in ipairs(geometry.links) do
        local from,to=edge.fromIndex,edge.toIndex
        if not points[from] or not points[to] or from==to or len(edges)>=len(points) then return false end
        table.insert(edges,{fromIndex=from,toIndex=to})
    end
    if not edges[1] then return false end
    -- Once only even if native delivers both a beat and the ReleaseIds field.
    state.receipts[record]=nil
    local count=0
    for _,effect in ipairs(state.effects) do count=count+len(effect.points) end
    if len(state.effects)>=MAX_EFFECTS or count+len(points)>MAX_ANCHORS then return false end
    -- Only immutable plain coordinates, internal scalar ID, and age. No
    -- unit, record, owner, view or geometry reference survives in the effect.
    table.insert(state.effects,{id=id,points=points,edges=edges,age=0,duration=DURATION})
    return true
end
-- Caller releases the dead record before this stage. Existing driver passes
-- remaining live marker budget, so whole effects never increase total cap.
function Advance(state,ledger,lease,safe,delta,remaining)
    if state.lease~=lease then return {} end
    if not current(state,ledger,lease,safe) or state.epoch~=ledger.epoch then Retire(state);return {} end
    if not finite(delta) or delta<=0 or not finite(remaining) or remaining<0 then state.effects={};return state.effects end
    local nextEffects={}
    local limit=math.min(MAX_ANCHORS,remaining)
    for _,effect in ipairs(state.effects) do
        effect.age=effect.age+delta
        if effect.age<effect.duration and ledger.records[effect.id]==nil and len(effect.points)<=limit then
            table.insert(nextEffects,effect)
            limit=limit-len(effect.points)
        end
    end
    state.effects=nextEffects
    return nextEffects
end
