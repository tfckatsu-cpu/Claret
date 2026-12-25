-- Buckets accelerate queries; only entity records ever leave the index as markers.
-- A bucket stores an exact sum and a max-heap, not a representative position.
local floor, min, max = math.floor, math.min, math.max
local len = table.getn
local size = 32

local function finite(n)
    return type(n) == 'number' and n - n == 0
end

function New()
    return { byId = {}, columns = {}, cells = {}, history = {}, version = 0 }
end

local function first(a, b)
    return a.mass > b.mass or (a.mass == b.mass and a.id < b.id)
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

local function remove(t, slot, tracked)
    local n = len(t)
    local last = t[n]
    t[n] = nil
    if slot == n then return end
    if slot > 1 and first(last, t[floor(slot / 2)]) then
        up(t, slot, last, tracked)
        return
    end
    local child = 2 * slot
    while child < n do
        if child + 1 < n and first(t[child+1], t[child]) then child = child + 1 end
        if not first(t[child], last) then break end
        write(t, slot, t[child], tracked)
        slot, child = child, child * 2
    end
    write(t, slot, last, tracked)
end

local function erase(s, e)
    local c = e.cell
    remove(c.heap, e.slot, true)
    c.mass = c.mass - e.mass
    s.byId[e.id] = nil
    if not c.heap[1] then
        local n = len(s.cells)
        local last = s.cells[n]
        s.cells[c.slot], last.slot = last, c.slot
        s.cells[n] = nil
        local column = s.columns[c.x]
        column[c.z] = nil
        if not next(column) then s.columns[c.x] = nil end
    end
end

local function put(s, id, mass, p)
    local x, z = floor(p[1] / size), floor(p[3] / size)
    local column = s.columns[x]
    if not column then column = {}; s.columns[x] = column end
    local c = column[z]
    if not c then
        c = {x=x, z=z, heap={}, mass=0, slot=len(s.cells)+1}
        column[z], s.cells[c.slot] = c, c
    end
    local e = { id=id, mass=mass, position={p[1], p[2], p[3]}, cell=c }
    up(c.heap, len(c.heap)+1, e, true)
    c.mass, s.byId[id] = c.mass + mass, e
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
    local function touch(v)
        local x,z=v[1],v[3]
        if not bounds then bounds={x,z,x,z}
        else bounds[1],bounds[2],bounds[3],bounds[4]=min(bounds[1],x),min(bounds[2],z),max(bounds[3],x),max(bounds[4],z) end
    end
    for id, p in pairs(points) do
        local old = s.byId[id]
        if p == false then
            if old then touch(old.position); erase(s, old) end
        elseif finite(id) and type(p) == 'table' and finite(p.mass) and p.mass >= 0 then
            local v = p.position
            if v and finite(v[1]) and finite(v[2]) and finite(v[3]) then
                if not old or old.mass ~= p.mass or old.position[1] ~= v[1]
                    or old.position[2] ~= v[2] or old.position[3] ~= v[3] then
                    if old then touch(old.position); erase(s, old) end
                    touch(v)
                    put(s, id, p.mass, v)
                end
            end
        end
    end
    if bounds then record(s,bounds) end
end

function SetArea(s, rect)
    if not rect then s.area = nil
    else s.area = {rect[1],rect[2],rect[3],rect[4]} end
    record(s,false)
end

-- Query the convex four-corner ground footprint (clockwise or counter-clockwise).
-- Invalid/degenerate projection is unknown, not "the whole map".
function Footprint(a,b,c,d)
    local corners = {a,b,c,d}
    for i=1,4 do
        local p = corners[i]
        if not p or not finite(p[1]) or not finite(p[3]) then return nil end
    end
    local edges = {}
    local x0,x1,z0,z1 = a[1],a[1],a[3],a[3]
    local sign
    for i=1,4 do
        local p,q,r = corners[i], corners[math.mod(i,4)+1], corners[math.mod(i+1,4)+1]
        local dx,dz = q[1]-p[1],q[3]-p[3]
        local cross = dx*(r[3]-q[3])-dz*(r[1]-q[1])
        if cross == 0 then return nil end
        local direction = cross > 0 and 1 or -1
        if sign and direction ~= sign then return nil end
        sign = direction
        local nx,nz = -dz*sign,dx*sign
        edges[i] = {nx,nz,-nx*p[1]-nz*p[3]}
        x0,x1,z0,z1 = min(x0,p[1]),max(x1,p[1]),min(z0,p[3]),max(z1,p[3])
    end
    return {edges=edges,left=x0,right=x1,top=z0,bottom=z1}
end

local function inside(q, area, e)
    local x,z = e.position[1],e.position[3]
    if area and (x <= area[1] or x >= area[3] or z <= area[2] or z >= area[4]) then return false end
    for i=1,4 do
        local a = q.edges[i]
        if a[1]*x+a[2]*z+a[3] < 0 then return false end
    end
    return true
end

-- -1 outside, 0 boundary, 1 wholly inside. The playable rect is strictly open.
local function classify(q,area,c)
    local x,z = c.x*size,c.z*size
    local X,Z = x+size,z+size
    local full = true
    if area then
        if X <= area[1] or x >= area[3] or Z <= area[2] or z >= area[4] then return -1 end
        full = x > area[1] and X < area[3] and z > area[2] and Z < area[4]
    end
    for i=1,4 do
        local a = q.edges[i]
        local dx,dz = a[1]*size,a[2]*size
        local lo = a[1]*x+a[2]*z+a[3] + min(0,dx) + min(0,dz)
        if lo + math.abs(dx) + math.abs(dz) < 0 then return -1 end
        if lo < 0 then full = false end
    end
    return full and 1 or 0
end

-- Exact uncapped totals (before display minimum); stable top-k by mass, then ID.
-- Work counters are deterministic and optional. Queries never mutate the index.
function Query(s, q, minimum, limit, metrics)
    local result = {count=0,mass=0,items={}}
    if not q then return result end
    local frontier, boundary = {}, {}
    local cells, tested, pops, probes, occupied = 0,0,0,0,0
    -- Boundary records have already paid for an exact containment test. Keep
    -- their best k in a worst-first heap instead of later popping thousands
    -- of heavier, unseen objects from the source bucket a second time.
    local function retain(e)
        if limit <= 0 or e.mass < minimum then return end
        local n = len(boundary)
        if n < limit then
            local i = n + 1
            while i > 1 do
                local j = floor(i/2)
                if not first(boundary[j],e) then break end
                boundary[i],i = boundary[j],j
            end
            boundary[i]=e
        elseif first(e,boundary[1]) then
            local i=1
            while i*2<=n do
                local j=i*2
                if j<n and first(boundary[j],boundary[j+1]) then j=j+1 end
                if not first(e,boundary[j]) then break end
                boundary[i],i=boundary[j],j
            end
            boundary[i]=e
        end
    end
    local function consider(c)
        cells = cells+1
        local kind = classify(q,s.area,c)
        if kind == -1 then return end
        if kind == 1 then
            result.count,result.mass = result.count+len(c.heap),result.mass+c.mass
        else
            for i=1,len(c.heap) do
                local e = c.heap[i]
                tested = tested+1
                if inside(q,s.area,e) then
                    result.count,result.mass = result.count+1,result.mass+e.mass
                    retain(e)
                end
            end
            return
        end
        if limit > 0 and c.heap[1].mass >= minimum then up(frontier,len(frontier)+1,c.heap[1]) end
    end
    local x0,x1,z0,z1=floor(q.left/size),floor(q.right/size),floor(q.top/size),floor(q.bottom/size)
    if (x1-x0+1)*(z1-z0+1) <= len(s.cells)*2 then
        for x=x0,x1 do
            local column=s.columns[x]
            if column then for z=z0,z1 do probes=probes+1; if column[z] then consider(column[z]) end end end
        end
    else
        for i=1,len(s.cells) do
            occupied=occupied+1
            local c=s.cells[i]
            if c.x>=x0 and c.x<=x1 and c.z>=z0 and c.z<=z1 then consider(c) end
        end
    end
    table.sort(boundary,first)
    local bi=1
    while (frontier[1] or boundary[bi]) and len(result.items) < limit do
        if boundary[bi] and (not frontier[1] or first(boundary[bi],frontier[1])) then
            result.items[len(result.items)+1]=boundary[bi]
            bi=bi+1
        else
        local e=frontier[1]
        remove(frontier,1)
        pops=pops+1
        result.items[len(result.items)+1]=e
        local h=e.cell.heap
        for i=e.slot*2,e.slot*2+1 do
            if h[i] and h[i].mass>=minimum then up(frontier,len(frontier)+1,h[i]) end
        end
        end
    end
    if metrics then
        metrics.bucketProbes=probes; metrics.occupiedVisited=occupied; metrics.boundarySorted=len(boundary)
        metrics.cells=cells; metrics.boundaryTests=tested; metrics.frontierPops=pops
    end
    return result
end
