-- Buckets accelerate queries; only entity records ever leave the index as markers.
-- A bucket stores an exact sum and a max-heap, not a representative position.
local floor, min, max = math.floor, math.min, math.max
local bytes, strlen = string.byte, string.len
local size = 32

local function finite(n)
    return type(n) == 'number' and n - n == 0
end

function New()
    return { byId = {}, columns = {}, cells = {}, cellCount = 0, history = {}, version = 0 }
end

-- FAF's prop EntityId contract is opaque. Keep numbers and strings as
-- different keys, even when they print alike (1, "1", and "01").
-- String comparison is bytewise, independent of the process locale.
function IdBefore(a, b)
    local kind = type(a)
    if kind ~= type(b) then return kind == 'number' end
    if kind == 'number' then return a < b end
    if a == b then return false end
    local an, bn = strlen(a), strlen(b)
    for i = 1, min(an, bn) do
        local x, y = bytes(a, i), bytes(b, i)
        if x ~= y then return x < y end
    end
    return an < bn
end

local idBefore = IdBefore
local function first(a, b)
    return a.mass > b.mass or (a.mass == b.mass and idBefore(a.id, b.id))
end

local function readXYZ(p)
    return p[1], p[2], p[3]
end

-- Synced arrays are the common path. Allow native/indexable vector wrappers
-- without letting a malformed scalar or unreadable userdata abort a packet.
local function xyz(p)
    local kind = type(p)
    if kind == 'table' and not getmetatable(p) then return p[1], p[2], p[3] end
    if kind == 'table' or kind == 'userdata' then
        local ok, x, y, z = pcall(readXYZ, p)
        if ok then return x, y, z end
    end
end

-- The same heap algorithms serve both persistent buckets (track slot) and
-- transient search frontiers (never touch the bucket slot).
local function write(t, i, e, tracked)
    t[i] = e
    if tracked then e.slot = i end
end

local function up(t, i, e, tracked)
    while i > 1 do
        local parent = floor(i / 2)
        if not first(e, t[parent]) then break end
        write(t, i, t[parent], tracked)
        i = parent
    end
    write(t, i, e, tracked)
end

local function down(t, n, slot, e, tracked)
    local child=slot*2
    while child<=n do
        if child<n and first(t[child+1],t[child]) then child=child+1 end
        if not first(t[child],e) then break end
        write(t,slot,t[child],tracked)
        slot,child=child,child*2
    end
    write(t,slot,e,tracked)
end

-- All heap/array lengths in hot loops are explicit. Lua 5.0 can scan an
-- untracked dense array to answer table.getn; direct writes do not record n.
local function remove(t, n, slot, tracked)
    local last=t[n]
    t[n]=nil
    if slot==n then return end
    if slot>1 and first(last,t[floor(slot/2)]) then up(t,slot,last,tracked)
    else down(t,n-1,slot,last,tracked) end
end

-- Keep only the best k actual records in a worst-first heap. The count is
-- private; never tag a returned record array with a synthetic record.
local function keep(t,n,e,k)
    if n<k then
        local i=n+1
        while i>1 do
            local j=floor(i/2)
            if not first(t[j],e) then break end
            t[i],i=t[j],j
        end
        t[i]=e
        return n+1
    elseif first(e,t[1]) then
        local i=1
        while i*2<=n do
            local j=i*2
            if j<n and first(t[j],t[j+1]) then j=j+1 end
            if not first(e,t[j]) then break end
            t[i],i=t[j],j
        end
        t[i]=e
    end
    return n
end

-- Common terrain needs just one sparse 32-unit bucket. Refine only a
-- crowded bucket, once, into up to 64 occupied four-unit leaves. Empty
-- branches are removed. A conservative envelope needs no O(n) rescan on a
-- deletion: an old extremum can cost extra work, never include a wrong point.
local function addTotals(c,e)
    c.n,c.mass=c.n+1,c.mass+e.mass
    local x,z=e.position[1],e.position[3]
    if c.x0 then
        c.x0,c.x1,c.z0,c.z1=min(c.x0,x),max(c.x1,x),min(c.z0,z),max(c.z1,z)
    else c.x0,c.x1,c.z0,c.z1=x,x,z,z end
end

local function insertLeaf(c,e)
    e.cell=c
    up(c.heap,c.n+1,e,true)
    addTotals(c,e)
end

local function childOf(c,e)
    local x=floor((e.position[1]-c.x*size)/4)
    local z=floor((e.position[3]-c.z*size)/4)
    local key=1+x+8*z
    local child=c.children[key]
    if not child then
        child={parent=c,key=key,heap={},mass=0,n=0}
        c.children[key]=child
    end
    return child
end

local function erase(s,e)
    local leaf=e.cell
    remove(leaf.heap,leaf.n,e.slot,true)
    leaf.n,leaf.mass=leaf.n-1,leaf.mass-e.mass
    if leaf.n>0 then
        local x,z=e.position[1],e.position[3]
        if x==leaf.x0 or x==leaf.x1 or z==leaf.z0 or z==leaf.z1 then leaf.loose=true end
    end
    local c=leaf.parent or leaf
    if c~=leaf then
        if leaf.n==0 then c.children[leaf.key]=nil end
        c.n,c.mass=c.n-1,c.mass-e.mass
    end
    s.byId[e.id]=nil
    if c.n==0 then
        local n=s.cellCount
        local last=s.cells[n]
        s.cells[c.slot],last.slot=last,c.slot
        s.cells[n],s.cellCount=nil,n-1
        local column=s.columns[c.x]
        column[c.z]=nil
        if not next(column) then s.columns[c.x]=nil end
    end
end

local function put(s,id,mass,px,py,pz)
    local x,z=floor(px/size),floor(pz/size)
    local column=s.columns[x]
    if not column then column={}; s.columns[x]=column end
    local c=column[z]
    if not c then
        local n=s.cellCount+1
        c={x=x,z=z,heap={},mass=0,n=0,slot=n}
        column[z],s.cells[n],s.cellCount=c,c,n
    end
    local e={id=id,mass=mass,position={px,py,pz}}
    s.byId[id]=e
    if c.children then
        addTotals(c,e)
        insertLeaf(childOf(c,e),e)
    else
        insertLeaf(c,e)
        if c.n==129 then
            local old=c.heap
            c.heap,c.children=nil,{}
            for i=1,c.n do insertLeaf(childOf(c,old[i]),old[i]) end
        end
    end
end

local HISTORY = 16
local function record(s, bounds)
    s.version=s.version+1
    s.history[math.mod(s.version,HISTORY)+1]=bounds
end

-- Bounds can over-report a change, never under-report one. If a reader
-- slept past the short history or the playable area changed, refresh it.
function Affects(s, version, q)
    if version == s.version then return false end
    if not q or version<0 or version>s.version or s.version-version>HISTORY then return true end
    for v=version+1,s.version do
        local r=s.history[math.mod(v,HISTORY)+1]
        if not r or (r[1]<=q.right and r[3]>=q.left and r[2]<=q.bottom and r[4]>=q.top) then return true end
    end
    return false
end

function Apply(s, points)
    local bounds
    local function touch(x,z)
        if not bounds then bounds={x,z,x,z}
        else bounds[1],bounds[2],bounds[3],bounds[4]=min(bounds[1],x),min(bounds[2],z),max(bounds[3],x),max(bounds[4],z) end
    end
    for id, p in pairs(points) do
        local old = s.byId[id]
        if p == false then
            if old then touch(old.position[1],old.position[3]); erase(s, old) end
        elseif (type(id)=='string' or finite(id)) and type(p)=='table' and finite(p.mass) and p.mass>=0 then
            local x,y,z=xyz(p.position)
            if finite(x) and finite(y) and finite(z) then
                if not old or old.mass~=p.mass or old.position[1]~=x
                    or old.position[2]~=y or old.position[3]~=z then
                    if old then touch(old.position[1],old.position[3]); erase(s, old) end
                    touch(x,z)
                    put(s,id,p.mass,x,y,z)
                end
            end
        end
    end
    if bounds then record(s,bounds) end
end

function SetArea(s, rect)
    if not rect then s.area=nil
    elseif type(rect)=='table' and finite(rect[1]) and finite(rect[2]) and finite(rect[3]) and finite(rect[4]) then
        s.area={rect[1],rect[2],rect[3],rect[4]}
    else return end -- keep the last valid area rather than poison all future queries
    record(s,false)
end

-- Query the convex four-corner ground footprint (clockwise or counter-clockwise).
-- Invalid/degenerate projection is unknown, not "the whole map".
function Footprint(a,b,c,d)
    local corners,xs,zs={a,b,c,d},{},{}
    for i=1,4 do
        local x,y,z=xyz(corners[i])
        if not finite(x) or not finite(z) then return nil end
        xs[i],zs[i]=x,z
    end
    local edges={}
    local x0,x1,z0,z1=xs[1],xs[1],zs[1],zs[1]
    local sign,aligned=nil,true
    for i=1,4 do
        local j,k=math.mod(i,4)+1,math.mod(i+1,4)+1
        local px,pz=xs[i],zs[i]
        local dx,dz=xs[j]-px,zs[j]-pz
        local cross=dx*(zs[k]-zs[j])-dz*(xs[k]-xs[j])
        if not finite(cross) or cross==0 then return nil end
        local direction=cross>0 and 1 or -1
        if sign and direction~=sign then return nil end
        sign=direction
        if dx~=0 and dz~=0 then aligned=false end
        -- Store the origin, not an expanded constant. At a supplied corner
        -- a closed edge must still include the corner after floating arithmetic.
        edges[i]={-dz*sign,dx*sign,px,pz}
        x0,x1,z0,z1=min(x0,px),max(x1,px),min(z0,pz),max(z1,pz)
    end
    return {edges=edges,left=x0,right=x1,top=z0,bottom=z1,aligned=aligned}
end

local function inside(q, area, e)
    local x,z = e.position[1],e.position[3]
    if area and (x <= area[1] or x >= area[3] or z <= area[2] or z >= area[4]) then return false end
    if q.aligned then return x>=q.left and x<=q.right and z>=q.top and z<=q.bottom end
    for i=1,4 do
        local a=q.edges[i]
        if a[1]*(x-a[3])+a[2]*(z-a[4])<0 then return false end
    end
    return true
end

-- -1 outside, 0 boundary, 1 wholly inside. The playable rect is strictly open.
local function classify(q,area,c)
    local x,z,X,Z = c.x0,c.z0,c.x1,c.z1
    local full = true
    if area then
        if X <= area[1] or x >= area[3] or Z <= area[2] or z >= area[4] then return -1 end
        full = x > area[1] and X < area[3] and z > area[2] and Z < area[4]
    end
    if q.aligned then
        if X<q.left or x>q.right or Z<q.top or z>q.bottom then return -1 end
        return full and x>=q.left and X<=q.right and z>=q.top and Z<=q.bottom and 1 or 0
    end
    for i=1,4 do
        local a=q.edges[i]
        local lx,hx,lz,hz=x,X,z,Z
        if a[1]<0 then lx,hx=X,x end
        if a[2]<0 then lz,hz=Z,z end
        -- Evaluate the actual low/high corners with the same relative
        -- predicate as individual records; do not reconstruct hi as lo+span.
        if a[1]*(hx-a[3])+a[2]*(hz-a[4])<0 then return -1 end
        if a[1]*(lx-a[3])+a[2]*(lz-a[4])<0 then full=false end
    end
    return full and 1 or 0
end

-- Exact uncapped totals (before display minimum); stable top-k by mass, then ID.
-- Work counters are deterministic and optional. Queries never change records or
-- their order. A necessary boundary scan may also tighten a stale leaf envelope.
function Query(s, q, minimum, limit, metrics)
    local result = {count=0,mass=0,items={}}
    if not q then return result end
    local frontier, boundary = {}, {}
    local fn,bn,drawn=0,0,0
    local cells,tested,pops,probes,occupied,repaired,seeds=0,0,0,0,0,0,0
    local function seed(c)
        local e=c.heap[1]
        if limit>0 and e.mass>=minimum then
            -- A discarded root is outranked by k actual eligible roots from
            -- different leaves. None of its descendants can enter the top k.
            seeds=seeds+1
            fn=keep(frontier,fn,e,limit)
        end
    end
    local function consider(c)
        cells=cells+1
        local kind=classify(q,s.area,c)
        if kind==-1 then return end
        if kind==1 then
            result.count,result.mass=result.count+c.n,result.mass+c.mass
            if c.children then
                for _,child in pairs(c.children) do seed(child) end
            else seed(c) end
        elseif c.children then
            for _,child in pairs(c.children) do consider(child) end
        else
            -- After an extremal removal, a necessary partial pass is also
            -- enough to recover the exact leaf bounds. Never do a second pass.
            local tighten=c.loose
            local x0,x1,z0,z1
            if tighten then
                local p=c.heap[1].position
                x0,x1,z0,z1=p[1],p[1],p[3],p[3]
            end
            for i=1,c.n do
                local e=c.heap[i]
                if tighten then
                    local x,z=e.position[1],e.position[3]
                    if x<x0 then x0=x elseif x>x1 then x1=x end
                    if z<z0 then z0=z elseif z>z1 then z1=z end
                end
                tested=tested+1
                if inside(q,s.area,e) then
                    result.count,result.mass=result.count+1,result.mass+e.mass
                    if limit>0 and e.mass>=minimum then bn=keep(boundary,bn,e,limit) end
                end
            end
            if tighten then
                c.x0,c.x1,c.z0,c.z1,c.loose=x0,x1,z0,z1,nil
                repaired=repaired+1
            end
        end
    end
    local x0,x1,z0,z1=floor(q.left/size),floor(q.right/size),floor(q.top/size),floor(q.bottom/size)
    if (x1-x0+1)*(z1-z0+1) <= s.cellCount*2 then
        for x=x0,x1 do
            local column=s.columns[x]
            if column then for z=z0,z1 do probes=probes+1; if column[z] then consider(column[z]) end end end
        end
    else
        for i=1,s.cellCount do
            occupied=occupied+1
            local c=s.cells[i]
            if c.x>=x0 and c.x<=x1 and c.z>=z0 and c.z<=z1 then consider(c) end
        end
    end
    -- Turn the at-most-k admitted roots into the best-first search frontier.
    local seedCount=fn
    for i=floor(fn/2),1,-1 do down(frontier,fn,i,frontier[i]) end
    boundary.n=bn -- private array: Lua 5.0's table.sort reads its length
    table.sort(boundary,first)
    local bi=1
    while (fn>0 or bi<=bn) and drawn<limit do
        drawn=drawn+1
        if bi<=bn and (fn==0 or first(boundary[bi],frontier[1])) then
            result.items[drawn]=boundary[bi]
            bi=bi+1
        else
            local e=frontier[1]
            remove(frontier,fn,1)
            fn,pops=fn-1,pops+1
            result.items[drawn]=e
            local h=e.cell.heap
            for i=e.slot*2,e.slot*2+1 do
                if h[i] and h[i].mass>=minimum then
                    fn=fn+1
                    up(frontier,fn,h[i])
                end
            end
        end
    end
    if metrics then
        metrics.bucketProbes=probes; metrics.occupiedVisited=occupied; metrics.boundarySorted=bn; metrics.repairedLeaves=repaired
        metrics.cells=cells; metrics.boundaryTests=tested; metrics.frontierPops=pops
        metrics.seedCandidates=seeds; metrics.seedRetained=seedCount
    end
    return result
end
