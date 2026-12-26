-- Original route visual geometry. Connect queue anchors, not a prediction
-- of sim pathfinding. Native DrawLine clips the actual world segments.
local min,max,sqrt=math.min,math.max,math.sqrt
local function mix(a,b,t)
    return Vector(a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t,a[3]+(b[3]-a[3])*t)
end
local function vector(p) return Vector(p[1],p[2],p[3]) end

function Build(origin,queue)
    local links,markers={},{ {point=vector(origin),kind='origin'} }
    local previous,total=origin,0
    local patrol,patrolDistance,ambiguousAttack
    local function add(a,b,fromIndex,toIndex,kind)
        local dx,dy,dz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
        local d=sqrt(dx*dx+dy*dy+dz*dz)
        if d>0 then
            links[table.getn(links)+1]={a=vector(a),b=vector(b),start=total,finish=total+d,
                first=a,last=b,length=d,kind=kind,fromIndex=fromIndex,toIndex=toIndex}
            total=total+d
        end
    end
    local count=table.getn(queue)
    for i,b in ipairs(queue) do
        local p=b.position
        add(previous,p,i,i+1,b.kind)
        table.insert(markers,{point=vector(p),kind=i==count and 'terminal' or 'step',
            index=i,command=b.kind})
        -- The native command graph remembers its FIRST looping anchor.
        -- Attack may anchor if directed at terrain; UICommandInfo does not
        -- report that distinction. An earlier Attack makes this ambiguous.
        if not patrol then
            if b.kind=='Attack' then ambiguousAttack=true end
            if b.kind=='Patrol' then patrol=i;patrolDistance=total end
        end
        previous=p
    end
    -- Native AddCommandQueueToCommandGraph closes the final node to the
    -- remembered anchor. It never includes the preceding Move in the
    -- return link or closes each apparent contiguous patrol run separately.
    -- No extra marker: this is one edge between two existing native nodes.
    if patrol and patrol<count and not ambiguousAttack then
        add(previous,queue[patrol].position,count+1,patrol+1,'Patrol')
    end
    return {links=links,total=total,markers=markers,loopStart=patrol and patrol<count and not ambiguousAttack and patrolDistance<total and patrolDistance or nil}
end

-- A brighter, faster flow. Open ingress peels in/out at each end; a
-- confirmed patrol loop has its own phase and wraps to the patrol anchor,
-- never back to the factory/approach. A lane owns at most two short pieces.
local function edgeAt(links,distance)
    local l,r=1,table.getn(links)
    while l<r do
        local m=math.floor((l+r)/2)
        if links[m].finish<distance then l=m+1 else r=m end
    end
    return l
end

function Flow(geometry,time,serial)
    if type(time)~='number' or time-time~=0 or geometry.total<=0 then return end
    local output={}
    local links=geometry.links
    local function lane(lo,hi,loop,offset)
        local length=hi-lo
        if length<=0 then return end
        local span=min(22,max(1.2,length*.24),length*.45)
        local period=max(.70,min(1.65,length/65+.52))
        local phase=math.mod(math.mod(time,period)+math.mod(serial,7)*.13+(loop and .27 or 0),period)/period
        local head=lo+phase*(length+(loop and 0 or span))
        local tail=head-span
        local function piece(index,a,b,slot)
            local e=links[index]
            if not e then return end
            local first,last=max(lo,a,e.start),min(hi,b,e.finish)
            if last<=first then return end
            output[slot]={a=mix(e.first,e.last,(first-e.start)/e.length),
                b=mix(e.first,e.last,(last-e.start)/e.length),
                strength=min(1,(last-first)/span*2),leg=e}
        end
        local clippedHead=min(hi,head)
        local index=edgeAt(links,clippedHead)
        if loop and tail<lo then
            -- The final real edge and first actual loop edge meet at the
            -- anchor; a white lobe must not jump to the approach.
            piece(edgeAt(links,hi),hi+(tail-lo),hi,offset+1)
            piece(index,lo,clippedHead,offset+2)
        else
            piece(index-1,tail,clippedHead,offset+1)
            piece(index,tail,clippedHead,offset+2)
        end
    end
    if geometry.loopStart then
        lane(0,geometry.loopStart,false,0)
        lane(geometry.loopStart,geometry.total,true,2)
    else lane(0,geometry.total,false,0) end
    return output
end
