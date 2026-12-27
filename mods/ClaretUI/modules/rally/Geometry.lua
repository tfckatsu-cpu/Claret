-- Original route visual geometry. Connect queue anchors, not a prediction
-- of sim pathfinding. Native DrawLine clips the actual world segments.
local min,max,sqrt,abs=math.min,math.max,math.sqrt,math.abs
local function vector(p) return Vector(p[1],p[2],p[3]) end

function LinkPoint(link,fraction)
    local a,b=link.first,link.last
    return Vector(a[1]+(b[1]-a[1])*fraction,a[2]+(b[2]-a[2])*fraction,a[3]+(b[3]-a[3])*fraction)
end

local function positive(value)
    if type(value)=='number' and value>0 and value-value==0 then return value end
end

local function factoryStart(link,blueprint)
    if not link or link.fromIndex~=1 then return end
    local footprint=type(blueprint.Footprint)=='table' and blueprint.Footprint or {}
    local physics=type(blueprint.Physics)=='table' and blueprint.Physics or {}
    local halfX=(positive(footprint.SizeX) or positive(physics.SkirtSizeX) or positive(blueprint.SizeX) or 4)*.5
    local halfZ=(positive(footprint.SizeZ) or positive(physics.SkirtSizeZ) or positive(blueprint.SizeZ) or 4)*.5
    local dx,dz=abs(link.last[1]-link.first[1]),abs(link.last[3]-link.first[3])
    local length=sqrt(dx*dx+dz*dz)
    if length<=0 then return end
    local edge=dx>0 and halfX/dx or halfZ/dz
    if dz>0 then edge=min(edge,halfZ/dz) end
    local fraction=edge+.5/length
    if fraction<1 then return LinkPoint(link,fraction),fraction end
end

function Build(origin,queue,blueprint)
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
    local start,fraction=factoryStart(links[1],type(blueprint)=='table' and blueprint or {})
    return {links=links,total=total,markers=markers,start=start,startFraction=fraction,
        loopStart=patrol and patrol<count and not ambiguousAttack and patrolDistance<total and patrolDistance or nil}
end

-- The approach and confirmed patrol loop have independent phases.
-- A packet follows one leg at a time and finishes at its waypoint.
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
    local function lane(lo,hi,loop,slot)
        local length=hi-lo
        if length<=0 then return end
        local period=max(.70,min(1.65,length/65+.52))
        local phase=math.mod(math.mod(time,period)+math.mod(serial,7)*.13+(loop and .27 or 0),period)/period
        local position=lo+phase*length
        local leg=links[edgeAt(links,position)]
        if not leg or leg.finish<=lo or leg.start>=hi then return end
        local span=min(22,max(1.2,length*.24),leg.length*.45)
        -- Fit the entrance and exit into this leg's time. Its tail reaches
        -- the waypoint before the next leg's head becomes visible.
        local head=(position-leg.start)/leg.length*(leg.length+span)
        local tail=head-span
        local first,last=max(0,tail),min(leg.length,head)
        if last>first then
            output[slot]={first=first/leg.length,last=last/leg.length,
                strength=min(1,(last-first)/span*2),leg=leg}
        end
    end
    if geometry.loopStart then
        lane(0,geometry.loopStart,false,1)
        lane(geometry.loopStart,geometry.total,true,2)
    else lane(0,geometry.total,false,1) end
    return output
end
