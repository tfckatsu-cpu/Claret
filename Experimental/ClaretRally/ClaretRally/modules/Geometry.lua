-- Original route visual geometry. Connect queue anchors, not a prediction
-- of sim pathfinding. Native DrawLine clips the actual world segments.
local min,max,sqrt=math.min,math.max,math.sqrt
local function mix(a,b,t)
    return Vector(a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t,a[3]+(b[3]-a[3])*t)
end
local function vector(p) return Vector(p[1],p[2],p[3]) end

function Build(origin,queue)
    local links,markers={},{ {point=vector(origin),kind='origin'} }
    local a,total=origin,0
    for i,b in ipairs(queue) do
        local p=b.position
        local dx,dy,dz=p[1]-a[1],p[2]-a[2],p[3]-a[3]
        local d=sqrt(dx*dx+dy*dy+dz*dz)
        if d>0 then
            links[table.getn(links)+1]={a=vector(a),b=vector(p),start=total,finish=total+d,
                first=a,last=p,length=d,kind=b.kind,index=i}
            total=total+d
        end
        table.insert(markers,{point=vector(p),kind=i==table.getn(queue) and 'terminal' or 'step',
            index=i,command=b.kind})
        a=p
    end
    return {links=links,total=total,markers=markers}
end

-- One quiet highlight per ordered route. Cumulative lengths are built only
-- when the actual queue changes, and a binary search locates the current leg.
-- At most two real strokes (current/preceding leg), never a chord across a
-- corner even with very closely spaced native waypoints.
function Pulse(geometry,time,serial)
    local total=geometry.total
    if type(time)~='number' or time-time~=0 or total<=0 then return end
    local span=min(7,max(.8,total*.12),total)
    local period=max(3.2,min(6,total/18+2.6))
    local head=math.mod(time+math.mod(serial,7)*.29,period)/period*(total+span)
    local tail=max(0,head-span)
    head=min(head,total)
    if head<=tail then return end
    local links=geometry.links
    local l,r=1,table.getn(links)
    while l<r do
        local m=math.floor((l+r)/2)
        if links[m].finish<head then l=m+1 else r=m end
    end
    local function on(line)
        if not line then return end
        local start,finish=max(line.start,tail),min(line.finish,head)
        if finish<=start then return end
        return mix(line.first,line.last,(start-line.start)/line.length),
            mix(line.first,line.last,(finish-line.start)/line.length)
    end
    local a,b=on(links[l-1])
    local c,d=on(links[l])
    -- Optional exact leg indices let the screen glow respect the same
    -- projected endpoint validity as the underlying line.
    return a,b,c,d,min(1,(head-tail)/span),links[l-1] and links[l-1].index,links[l].index
end
