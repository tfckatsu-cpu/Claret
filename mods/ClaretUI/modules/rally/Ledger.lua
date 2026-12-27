-- Only delivered own factory and transport handles, no selection changes.
local len=table.getn
local MAX_TRACKED,MAX_TRANSPORTS,MAX_QUEUE,MAX_PATROL,MAX_PENDING=256,64,64,8,4096
local MOVE={Move=true,Patrol=true,AggressiveMove=true,Attack=true,Ferry=true}
local KNOWN_OTHER={Guard=true,Capture=true,Nuke=true,Tactical=true,
    TransportLoadUnits=true,TransportReverseLoadUnits=true,TransportUnloadUnits=true,
    OverCharge=true,Reclaim=true,Repair=true,Sacrifice=true,Teleport=true,BuildFactory=true,Upgrade=true,Stop=true}

local function finite(n) return type(n)=='number' and n-n==0 end
local function readVector(v)
    local x,y,z=v[1],v[2],v[3]
    if x==nil then x=v.x end
    if y==nil then y=v.y end
    if z==nil then z=v.z end
    if finite(x) and finite(y) and finite(z) and math.abs(x)<10000000
        and math.abs(y)<10000000 and math.abs(z)<10000000 then return {x,y,z} end
end
function CopyPosition(v)
    if type(v)~='table' and type(v)~='userdata' then return end
    local ok,p=pcall(readVector,v)
    if ok then return p end
end
local function same(a,b) return a and b and a[1]==b[1] and a[2]==b[2] and a[3]==b[3] end

-- Native factory queue, confirmed by stock rallypoint.lua and UserUnit.lua.
-- Never use raw pointer positions, guessed rows, or manufacture a path
-- across an unsupported entry. Copy mutable engine vectors by value.
local FERRY_TARGET={Guard=true,TransportLoadUnits=true}
local function copyEntry(c,allowTarget)
    if type(c)~='table' then return nil,'entry-type' end
    if type(c.type)~='string' or not (MOVE[c.type] or (allowTarget and FERRY_TARGET[c.type])) then
        return nil,type(c.type)=='string' and KNOWN_OTHER[c.type] and 'command-'..c.type or 'command-type'
    end
    local position=CopyPosition(c.position)
    if not position then return nil,'position' end
    local commandId=rawget(c,'ID')
    if commandId~=nil and type(commandId)~='string' and not finite(commandId) then return nil,'command-id' end
    return {kind=c.type,position=position,id=commandId}
end
local function queueCount(queue)
    if type(queue)~='table' then return nil,'unknown','queue-type' end
    local count,maximum=0,0
    for k in pairs(queue) do
        if not finite(k) or k<1 or k~=math.floor(k) then return nil,'unknown','queue-key' end
        if k>MAX_QUEUE then return nil,'limit' end
        count,maximum=count+1,math.max(maximum,k)
    end
    if count~=maximum then return nil,'unknown','queue-gap' end
    return count
end
function CopyQueue(queue,ferryAt)
    local count,reason,detail=queueCount(queue)
    if not count then return nil,reason,detail end
    local patrol=0
    for i=1,count do
        local command=queue[i]
        if type(command)=='table' and command.type=='Patrol' then
            patrol=patrol+1
            if patrol>MAX_PATROL then return nil,'patrol-limit' end
        end
    end
    local result={}
    local canJoin=patrol==0 and ferryAt~=nil
    for i=1,count do
        local command,detail=copyEntry(queue[i],canJoin and i==count)
        if not command then
            -- Keep the whole chain hidden, but report whether the native
            -- terminal could be valid and an earlier entry caused rejection.
            local terminal=i<count and copyEntry(queue[count])~=nil
            return nil,'unknown',detail,terminal
        end
        result[i]=command
        -- An Attack can also start a native loop. Don't extend an
        -- ambiguous queue or an already described multi-waypoint ferry.
        if command.kind=='Attack' or (command.kind=='Ferry' and i<count) then canJoin=false end
    end
    local last=result[count]
    -- Right-clicking a FERRYBEACON with factories selected issues
    -- CallTransport, which the native factory queue stores as TransportLoadUnits.
    -- UICommandInfo exposes position but not the target entity; don't turn an
    -- ordinary load order into a ferry without a known pickup at that point.
    if canJoin and last and (last.kind=='Move' or last.kind=='Ferry' or FERRY_TARGET[last.kind]) then
        local ferry=ferryAt(last.position,last.kind)
        if ferry then
            if count+len(ferry)-1>MAX_QUEUE then return nil,'limit' end
            last.kind='Ferry'
            -- The factory already has the pickup as its last waypoint.
            for i=2,len(ferry) do result[count+i-1]=ferry[i] end
        elseif FERRY_TARGET[last.kind] then
            return nil,'unknown','command-'..last.kind
        end
    end
    return result
end

local function identityValid(unit,id,army)
    if not unit then return false,'nil' end
    if IsDestroyed(unit) or unit:IsDead() then return false,'dead' end
    if unit:GetArmy()~=army then return false,'army' end
    if unit:GetEntityId()~=id then return false,'id' end
    if GetUnitById(id)~=unit then return false,'lookup' end
    return true
end
function RenderValid(unit,id,army)
    local ok,result=pcall(identityValid,unit,id,army)
    return ok and result==true
end
local function valid(unit,id,army)
    local ok,reason=identityValid(unit,id,army)
    if not ok then return false,reason end
    if not unit:IsInCategory('FACTORY') or not unit:IsInCategory('STRUCTURE') then return false,'category' end
    return true
end
function Valid(unit,id,army)
    local ok,result,reason=pcall(valid,unit,id,army)
    return ok and result==true,ok and reason or 'api'
end
-- Only queried for an already admitted exact own structure factory.
-- Ambiguous category combinations, unavailable category reads and no match
-- remain neutral rather than guessing from production or current terrain.
local function classify(unit,first,second,third)
    local a,b,c=unit:IsInCategory(first),unit:IsInCategory(second),unit:IsInCategory(third)
    if type(a)~='boolean' or type(b)~='boolean' or type(c)~='boolean' then return 'UNKNOWN' end
    local count=(a and 1 or 0)+(b and 1 or 0)+(c and 1 or 0)
    if count~=1 then return 'UNKNOWN' end
    return a and first or b and second or third
end
function Domain(unit)
    local ok,domain=pcall(classify,unit,'LAND','AIR','NAVAL')
    return ok and domain or 'UNKNOWN'
end
function Tier(unit)
    local ok,tier=pcall(classify,unit,'TECH1','TECH2','TECH3')
    return ok and tier or 'UNKNOWN'
end
local function identity(unit)
    if not unit then return end
    local ok,id=pcall(function() return unit:GetEntityId() end)
    if ok and (type(id)=='string' or finite(id)) then return id end
end
function New(army)
    return {army=army,epoch=0,records={},count=0,serial=0,pending={},queued={},head=1,tail=0,
        transports={},transportCount=0,routes={},unknown=0,limited=0,patrolLimited=0,ferry={},
        discoveryLimited=false,rejects={},queueFaults={},empty=0}
end
function Reset(o)
    o.epoch=o.epoch+1
    o.records,o.routes,o.pending,o.queued={},{},{},{}
    o.count,o.serial,o.head,o.tail,o.unknown,o.limited=0,0,1,0,0,0
    o.transports,o.transportCount,o.patrolLimited,o.ferry={},0,0,{}
    o.discoveryLimited=false
    o.rejects,o.queueFaults,o.empty={},{},0
end
function Release(o,id)
    if o.records[id] then o.records[id]=nil;o.count=o.count-1 end
    if o.transports[id] then o.transports[id]=nil;o.transportCount=o.transportCount-1 end
    o.queued[id]=nil
end
local function seeTransport(o,unit,id,epoch)
    local current=o.transports[id]
    if current==unit then return true end
    local ok,transport=pcall(function() return unit:IsInCategory('TRANSPORTATION') end)
    if not ok or transport~=true or epoch~=o.epoch or o.transports[id]~=current then return false end
    if not RenderValid(unit,id,o.army) or epoch~=o.epoch or o.transports[id]~=current then return false end
    if not current then
        if o.transportCount>=MAX_TRANSPORTS then return true end
        o.transportCount=o.transportCount+1
    end
    o.transports[id]=unit
    return true
end
function Observe(o,unit)
    local epoch=o.epoch
    local id=identity(unit)
    if epoch~=o.epoch then return end
    if id==nil then o.rejects.id=(o.rejects.id or 0)+1;return end
    local existing=o.records[id]
    local accepted,reason=Valid(unit,id,o.army)
    if epoch~=o.epoch then return end
    if not accepted then
        if reason=='category' and seeTransport(o,unit,id,epoch) then return end
        if epoch==o.epoch then o.rejects[reason]=(o.rejects[reason] or 0)+1 end
        return
    end
    if o.records[id]~=existing then return end
    if existing and existing.unit~=unit then Release(o,id);existing=nil end
    if existing then return end
    if o.count>=MAX_TRACKED then o.discoveryLimited=true;return end
    local domain=Domain(unit)
    -- Category getters can re-enter native callbacks. Revalidate before
    -- reading the next category group and before publishing the receipt.
    if epoch~=o.epoch or o.records[id]~=nil then return end
    if not Valid(unit,id,o.army) or epoch~=o.epoch or o.records[id]~=nil then return end
    local tier=Tier(unit)
    if epoch~=o.epoch or o.records[id]~=nil then return end
    if not Valid(unit,id,o.army) or epoch~=o.epoch or o.records[id]~=nil then return end
    o.serial=o.serial+1
    o.records[id]={id=id,unit=unit,serial=o.serial,domain=domain,tier=tier}
    o.count=o.count+1
end
function Enqueue(o,id)
    if type(id)~='string' and not finite(id) then return end
    if o.queued[id] then return end
    if o.tail-o.head+1>=MAX_PENDING then o.discoveryLimited=true;return end
    local token={id=id}
    o.tail=o.tail+1;o.pending[o.tail]=token;o.queued[id]=token
end
function Discover(o,budget)
    for _=1,budget do
        if o.head>o.tail then o.pending={};o.head,o.tail=1,0;return end
        local token=o.pending[o.head];o.pending[o.head]=nil;o.head=o.head+1
        if o.queued[token.id]==token then
            o.queued[token.id]=nil
            local epoch=o.epoch
            local ok,unit=pcall(GetUnitById,token.id)
            if epoch~=o.epoch then return end
            if ok and unit then Observe(o,unit) end
        end
    end
end
local function sameQueue(a,b)
    if not a or len(a)~=len(b) then return false end
    for i=1,len(b) do
        if a[i].kind~=b[i].kind or a[i].id~=b[i].id or not same(a[i].position,b[i].position) then return false end
    end
    return true
end
local function readFerry(unit)
    local queue=unit:GetCommandQueue()
    if type(queue)~='table' or type(queue[1])~='table' or queue[1].type~='Ferry'
        or type(queue[2])~='table' or queue[2].type~='Ferry' then return end
    local count=queueCount(queue)
    if not count then return end
    local route={}
    for i=1,count do
        local entry=queue[i]
        if type(entry)~='table' then return end
        -- The head owns the beacon; only its consecutive Ferry anchors
        -- belong to this trip. A later Move/Unload is not a ferry waypoint.
        if entry.type~='Ferry' then break end
        local step=copyEntry(entry)
        if not step then return end
        route[i]=step
    end
    return route
end
local function sameFerry(a,b)
    if len(a)~=len(b) then return false end
    for i=1,len(a) do
        if not same(a[i].position,b[i].position) then return false end
    end
    return true
end
local function ferryIndex(o,epoch,stats)
    local pickups={}
    for id,unit in pairs(o.transports) do
        local valid=RenderValid(unit,id,o.army)
        if epoch~=o.epoch or o.transports[id]~=unit then return {} end
        if not valid then
            o.transports[id]=nil;o.transportCount=o.transportCount-1
        else
            local ok,route=pcall(readFerry,unit)
            valid=RenderValid(unit,id,o.army)
            if epoch~=o.epoch or o.transports[id]~=unit then return {} end
            if valid and ok and route then
                stats.pickups=stats.pickups+1
                -- Match exact horizontal anchors, not proximity or an
                -- intersection. Air and ground orders may have different Y.
                local p=route[1].position
                local byZ=pickups[p[1]]
                if not byZ then byZ={};pickups[p[1]]=byZ end
                local previous=byZ[p[3]]
                if previous==nil then byZ[p[3]]=route
                elseif previous and not sameFerry(previous,route) then byZ[p[3]]=false end
            end
        end
    end
    return pickups
end
local function read(record,ferryAt)
    local origin=CopyPosition(record.unit:GetInterpolatedPosition())
    if not origin then return nil,nil,'unknown','origin' end
    local queue,reason,detail,terminal=CopyQueue(record.unit:GetCommandQueue(),ferryAt)
    return origin,queue,reason,detail,terminal
end
function Sample(o,beforeInvalid)
    local routes,unknown,limited,patrolLimited,empty,faults={},0,0,0,0,{}
    local epoch=o.epoch
    local ferryStats={loadOrders=0,joined=0,pickups=0}
    local pickups
    local function ferryAt(p,kind)
        if kind=='TransportLoadUnits' then ferryStats.loadOrders=ferryStats.loadOrders+1 end
        if not pickups then pickups=ferryIndex(o,epoch,ferryStats) end
        local byZ=pickups[p[1]]
        local route=byZ and byZ[p[3]]
        if route then ferryStats.joined=ferryStats.joined+1 end
        return route
    end
    for id,record in pairs(o.records) do
        local isValid=Valid(record.unit,id,o.army)
        if epoch~=o.epoch then return end
        if o.records[id]~=record then return end
        if not isValid then
            if beforeInvalid then beforeInvalid(record) end
            if epoch~=o.epoch or o.records[id]~=record then return end
            Release(o,id)
        else
            local ok,origin,queue,reason,detail,terminal=pcall(read,record,ferryAt)
            -- Reentrant owner changes and raw ID reuse must not retain stale
            -- geometry even when the previous query returned good data.
            local remainsValid=Valid(record.unit,id,o.army)
            if epoch~=o.epoch or o.records[id]~=record then return end
            if not remainsValid then
                if beforeInvalid then beforeInvalid(record) end
                if epoch~=o.epoch or o.records[id]~=record then return end
                Release(o,id)
            elseif not ok or not origin or not queue then
                record.origin,record.queue,record.geometry=nil,nil,nil
                if reason=='limit' then limited=limited+1
                elseif reason=='patrol-limit' then patrolLimited=patrolLimited+1
                else
                    unknown=unknown+1
                    local fault=ok and detail or 'api'
                    faults[fault or 'unknown']=(faults[fault or 'unknown'] or 0)+1
                    if terminal then faults['valid-terminal']=(faults['valid-terminal'] or 0)+1 end
                end
            else
                if not same(record.origin,origin) or not sameQueue(record.queue,queue) then
                    record.origin,record.queue,record.geometry=origin,queue,nil
                end
                if queue[1] then table.insert(routes,record) else empty=empty+1 end
            end
        end
    end
    table.sort(routes,function(a,b) return a.serial<b.serial end)
    o.routes,o.unknown,o.limited,o.empty,o.queueFaults=routes,unknown,limited,empty,faults
    o.patrolLimited=patrolLimited
    o.ferry=ferryStats
end
