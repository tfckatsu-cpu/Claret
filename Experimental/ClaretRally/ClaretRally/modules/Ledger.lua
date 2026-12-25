-- Only delivered own structure-factory handles, no selection changes.
local len=table.getn
local MAX_TRACKED,MAX_QUEUE,MAX_PENDING=256,64,4096
local MOVE={Move=true,Patrol=true,AggressiveMove=true}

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
function CopyQueue(queue)
    if type(queue)~='table' then return nil,'unknown' end
    local count,maximum=0,0
    for k in pairs(queue) do
        if not finite(k) or k<1 or k~=math.floor(k) then return nil,'unknown' end
        if k>MAX_QUEUE then return nil,'limit' end
        count,maximum=count+1,math.max(maximum,k)
    end
    if count~=maximum then return nil,'unknown' end
    local result={}
    for i=1,count do
        local c=queue[i]
        if type(c)~='table' or type(c.type)~='string' or not MOVE[c.type] then return nil,'unknown' end
        local position=CopyPosition(c.position)
        if not position then return nil,'unknown' end
        local commandId=rawget(c,'ID')
        if commandId~=nil and type(commandId)~='string' and not finite(commandId) then return nil,'unknown' end
        result[i]={kind=c.type,position=position,id=commandId}
    end
    return result
end

local function identityValid(unit,id,army)
    return unit and not IsDestroyed(unit) and not unit:IsDead()
        and unit:GetArmy()==army and unit:GetEntityId()==id and GetUnitById(id)==unit
end
function RenderValid(unit,id,army)
    local ok,result=pcall(identityValid,unit,id,army)
    return ok and result==true
end
local function valid(unit,id,army)
    return identityValid(unit,id,army) and unit:IsInCategory('FACTORY') and unit:IsInCategory('STRUCTURE')
end
function Valid(unit,id,army)
    local ok,result=pcall(valid,unit,id,army)
    return ok and result==true
end
local function identity(unit)
    if not unit then return end
    local ok,id=pcall(function() return unit:GetEntityId() end)
    if ok and (type(id)=='string' or finite(id)) then return id end
end
function New(army)
    return {army=army,epoch=0,records={},count=0,serial=0,pending={},queued={},head=1,tail=0,
        routes={},unknown=0,limited=0,discoveryLimited=false}
end
function Reset(o)
    o.epoch=o.epoch+1
    o.records,o.routes,o.pending,o.queued={},{},{},{}
    o.count,o.serial,o.head,o.tail,o.unknown,o.limited=0,0,1,0,0,0
    o.discoveryLimited=false
end
function Release(o,id)
    if o.records[id] then o.records[id]=nil;o.count=o.count-1 end
    o.queued[id]=nil
end
function Observe(o,unit)
    local epoch=o.epoch
    local id=identity(unit)
    if epoch~=o.epoch then return end
    if id==nil then return end
    local existing=o.records[id]
    if not Valid(unit,id,o.army) or epoch~=o.epoch then return end
    if o.records[id]~=existing then return end
    if existing and existing.unit~=unit then Release(o,id);existing=nil end
    if existing then return end
    if o.count>=MAX_TRACKED then o.discoveryLimited=true;return end
    o.serial=o.serial+1
    o.records[id]={id=id,unit=unit,serial=o.serial}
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
local function read(record)
    local origin=CopyPosition(record.unit:GetInterpolatedPosition())
    if not origin then return nil,nil,'unknown' end
    local queue,reason=CopyQueue(record.unit:GetCommandQueue())
    return origin,queue,reason
end
function Sample(o)
    local routes,unknown,limited={},0,0
    local epoch=o.epoch
    for id,record in pairs(o.records) do
        local isValid=Valid(record.unit,id,o.army)
        if epoch~=o.epoch then return end
        if o.records[id]~=record then return end
        if not isValid then Release(o,id)
        else
            local ok,origin,queue,reason=pcall(read,record)
            -- Reentrant owner changes and raw ID reuse must not retain stale
            -- geometry even when the previous query returned good data.
            local remainsValid=Valid(record.unit,id,o.army)
            if epoch~=o.epoch or o.records[id]~=record then return end
            if not remainsValid then Release(o,id)
            elseif not ok or not origin or not queue then
                record.origin,record.queue,record.geometry=nil,nil,nil
                if reason=='limit' then limited=limited+1 else unknown=unknown+1 end
            else
                if not same(record.origin,origin) or not sameQueue(record.queue,queue) then
                    record.origin,record.queue,record.geometry=origin,queue,nil
                end
                if queue[1] then table.insert(routes,record) end
            end
        end
    end
    table.sort(routes,function(a,b) return a.serial<b.serial end)
    o.routes,o.unknown,o.limited=routes,unknown,limited
end
