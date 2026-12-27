-- Draw the Ferry section of an observed route, not a second order graph.
-- One axis-aligned MAUI bitmap covers four directed repeats. Its footprint
-- stays put while the UVs scroll inside one padded angular atlas cell.
-- Based on UNITCOMMAND_Ferry: broad filled arrow, transport purple, 0.50 UV
-- aspect (one repeat per two line widths). The atlas is original artwork.
local floor,ceil,min,max,abs,sqrt=math.floor,math.ceil,math.min,math.max,math.abs,math.sqrt
local CELL,ATLAS,ART_W,REPEATS=192,1024,15,4
local cos,sin={},{}
for i=0,16 do
    local angle=i*math.pi/32
    cos[i],sin[i]=math.cos(angle),math.sin(angle)
end
local function finite(n) return type(n)=='number' and n-n==0 end

-- Some clients expose simulation time only once per tick. Interpolate no
-- farther than the next 100 ms tick; steady camera + stepping simulation
-- must not turn a moving arrow train into a 10 FPS flipbook. A genuinely
-- interpolated clock passes through. Pause, seek and clock resets are local.
function Phase(slot,wall,sim,paused)
    if not finite(wall) then return 0 end
    if not finite(sim) then return math.mod(wall*2,1) end
    local c=slot.ferryClock
    if not c or wall<c.wall or sim<c.sim or sim-c.sim>.5 then
        c={wall=wall,sim=sim,rate=1,last=sim}
        slot.ferryClock=c
    elseif sim~=c.sim then
        local dt=wall-c.wall
        if dt>.00001 then c.rate=min(20,max(.05,(sim-c.sim)/dt)) end
        c.wall,c.sim=wall,sim
    end
    if paused then
        c.wall=wall
    else
        local candidate=sim+min(.099,max(0,wall-c.wall)*c.rate)
        c.last=max(sim,min(sim+.099,max(c.last,candidate)))
    end
    return math.mod(c.last*2,1)
end

function Measure(a,b,width,l,t,r,bottom,clip)
    if not finite(width) or width<=0 then return end
    local dx,dy=b.x-a.x,b.y-a.y
    local length=sqrt(dx*dx+dy*dy)
    if not finite(length) or length<.1 then return end
    local nx,ny=dx/length,dy/length
    local margin=width*.65+2
    local x,y,xx,yy=clip(a.x,a.y,dx,dy,l-margin,t-margin,r+margin,bottom+margin)
    if not x then return end
    local first=max(0,(x-a.x)*nx+(y-a.y)*ny)
    local last=min(length,(xx-a.x)*nx+(yy-a.y)*ny)
    if last<=first then return end
    local group=2*width*REPEATS
    local i0=max(0,floor(first/group))
    local i1=max(i0,ceil(last/group)-1)
    local angle=floor(math.acos(min(1,abs(nx)))*32/math.pi+.5)
    angle=max(0,min(16,angle))
    local cc,ss=cos[angle],sin[angle]
    -- Correct the selected tile's small slope error without ever squeezing
    -- near-axis arrows down to a hairline. Signs preserve pickup -> drop-off.
    local rx,ry=1,1
    if abs(nx)>.0001 and cc>.0001 then rx=min(1.15,max(.87,cc/abs(nx))) end
    if abs(ny)>.0001 and ss>.0001 then ry=min(1.15,max(.87,ss/abs(ny))) end
    local unit=ART_W/width
    return {x=a.x,y=a.y,dx=nx,dy=ny,length=length,width=width,
        first=first,last=last,i0=i0,i1=i1,want=i1-i0+1,group=group,
        cc=cc,ss=ss,rx=(nx<0 and -rx or rx)*unit,ry=(ny<0 and -ry or ry)*unit,
        tileX=math.mod(angle,5)*CELL,tileY=floor(angle/5)*CELL}
end

-- Reserve one batch per visible admitted leg before distributing surplus.
-- Usual scenes keep every dash. In pathological scenes spread batches
-- across each leg: do not grow the arrows, drop an entire route or slow
-- down the update loop merely because another route is long.
function Allowance(want,legs,total,budget)
    if total<=budget then return want end
    return min(want,1+floor(max(0,budget-legs)*(want-1)/max(1,total-legs)))
end
local function boundary(v) return floor(v+.5) end
function Emit(leg,allowance,phase,l,t,r,bottom,emit)
    local dx,dy,x,y=leg.dx,leg.dy,leg.x,leg.y
    local width,group=leg.width,leg.group
    local alongX=abs(dx)>=abs(dy)
    local margin=width*.67+1
    local scroll=(math.mod(phase+.5,1)-.5)*2*ART_W
    local midU=leg.tileX+CELL*.5-scroll*leg.cc
    local midV=leg.tileY+CELL*.5-scroll*leg.ss
    local count=0
    for n=1,allowance do
        local i
        if allowance>=leg.want then i=leg.i0+n-1
        else i=leg.i0+floor((n-.5)*leg.want/allowance) end
        local start=i*group
        local first,last=max(start,leg.first),min(start+group,leg.last,leg.length)
        if last>first then
            local x0,y0=x+first*dx,y+first*dy
            local x1,y1=x+last*dx,y+last*dy
            local left,right,top,bot
            -- Adjacent batches abut at the same dominant-axis pixel edge.
            -- Do not stack their alpha at a seam, float past a destination,
            -- or anchor the repeat to the viewport when panning.
            if alongX then
                left,right=boundary(min(x0,x1)),boundary(max(x0,x1))
                top,bot=floor(min(y0,y1)-margin),ceil(max(y0,y1)+margin)
            else
                left,right=floor(min(x0,x1)-margin),ceil(max(x0,x1)+margin)
                top,bot=boundary(min(y0,y1)),boundary(max(y0,y1))
            end
            left,right,top,bot=max(l,left),min(r,right),max(t,top),min(bottom,bot)
            if right>left and bot>top then
                local mid=start+group*.5
                local cx,cy=x+mid*dx,y+mid*dy
                local u0,u1=midU+(left-cx)*leg.rx,midU+(right-cx)*leg.rx
                local v0,v1=midV+(top-cy)*leg.ry,midV+(bot-cy)*leg.ry
                -- Padding must remain within the *same* cell, including
                -- mirrored headings, subpixel clip and all animation phases.
                if min(u0,u1)>=leg.tileX+.5 and max(u0,u1)<=leg.tileX+CELL-.5
                    and min(v0,v1)>=leg.tileY+.5 and max(v0,v1)<=leg.tileY+CELL-.5 then
                    count=count+1
                    emit(n,{l=left,t=top,r=right,b=bot,u0=u0/ATLAS,u1=u1/ATLAS,
                        v0=v0/ATLAS,v1=v1/ATLAS,batch=i})
                end
            end
        end
    end
    return count
end
