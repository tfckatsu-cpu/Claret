-- Screen-space MAUI fallback for clients without the native UI_DrawLine
-- binding. No rotation API: a single original diagonal alpha mask mapped
-- by signed UVs gives a continuous line with screen-space thickness.
local Bitmap=import('/lua/maui/bitmap.lua').Bitmap
local Geometry=import('/mods/ClaretRally/modules/Geometry.lua')
local RoleTexture=import('/mods/ClaretRally/modules/RoleTexture.lua')
local floor,ceil,min,max,abs,sqrt=math.floor,math.ceil,math.min,math.max,math.abs,math.sqrt
local len=table.getn
local BAND=1/1024
local function finite(n) return type(n)=='number' and n-n==0 end

-- Clip the centerline to an expanded viewport. A partially visible stroke
-- must not disappear merely because both endpoints are outside the view.
local function clip(x,y,dx,dy,l,t,r,b)
    local a,z=0,1
    local function edge(p,q)
        if p==0 then return q>=0 end
        local n=q/p
        if p<0 then
            if n>z then return false end
            a=max(a,n)
        else
            if n<a then return false end
            z=min(z,n)
        end
        return true
    end
    if not edge(-dx,x-l) or not edge(dx,r-x) or not edge(-dy,y-t) or not edge(dy,b-y) then return end
    return x+a*dx,y+a*dy,x+z*dx,y+z*dy
end

-- Output an axis-aligned cropped quad and its exact signed UV mapping.
-- For a diagonal, |u-v| is proportional to perpendicular pixel distance;
-- descending segments mirror V (native SetUV preserves signed endpoints).
-- Long/extreme spans clamp the common UV scale, never independently stretch
-- the endpoints. This can slightly increase the narrowest raster width.
function Quad(x,y,xx,yy,width,l,t,r,b)
    if not (finite(x) and finite(y) and finite(xx) and finite(yy) and finite(width)) or width<=0 then return end
    local dx0,dy0=xx-x,yy-y
    if not finite(dx0) or not finite(dy0) then return end
    local h=width*.5
    local margin=h+1
    x,y,xx,yy=clip(x,y,dx0,dy0,l-margin,t-margin,r+margin,b+margin)
    if not (finite(x) and finite(y) and finite(xx) and finite(yy)) then return end
    if xx<x then x,y,xx,yy=xx,yy,x,y end
    local dx,dy=xx-x,yy-y
    if abs(dx)<.00001 and abs(dy)<.00001 then return end
    local cx,cy=(x+xx)*.5,(y+yy)*.5
    local left,top,right,bottom
    local u0,v0,u1,v1=0,0,1,1
    local kind='solid'
    if abs(dy)<.00001 then
        local pixels=max(1,floor(width+.5))
        local edge=floor(cy-pixels*.5+.5)
        left,top,right,bottom=max(l,floor(x)),max(t,edge),min(r,ceil(xx)),min(b,edge+pixels)
    elseif abs(dx)<.00001 then
        local pixels=max(1,floor(width+.5))
        local edge=floor(cx-pixels*.5+.5)
        left,top,right,bottom=max(l,edge),max(t,floor(min(y,yy))),min(r,edge+pixels),min(b,ceil(max(y,yy)))
    else
        left,top,right,bottom=max(l,floor(x-margin)),max(t,floor(min(y,yy)-margin)),min(r,ceil(xx+margin)),min(b,ceil(max(y,yy)+margin))
        if right<=left or bottom<=top then return end
        local length=sqrt(dx*dx+dy*dy)
        local du,dv=BAND*abs(dy)/(h*length),BAND*dx/(h*length)
        local sx=max(abs(left-cx),abs(right-cx))*du
        local sy=max(abs(top-cy),abs(bottom-cy))*dv
        local factor=min(1,.499/max(sx,sy,.0000001))
        du,dv=du*factor,dv*factor
        if dy<0 then dv=-dv end
        u0,u1=.5+(left-cx)*du,.5+(right-cx)*du
        v0,v1=.5+(top-cy)*dv,.5+(bottom-cy)*dv
        kind='diagonal'
    end
    if right<=left or bottom<=top then return end
    return {l=left,t=top,r=right,b=bottom,u0=u0,v0=v0,u1=u1,v1=v1,kind=kind}
end

local function setPosition(c,q)
    if c._rallyXL~=q.l then c._rallyXL=q.l;c.Left:SetValue(q.l) end
    if c._rallyYT~=q.t then c._rallyYT=q.t;c.Top:SetValue(q.t) end
    local w,h=q.r-q.l,q.b-q.t
    if c._rallyW~=w then c._rallyW=w;c.Width:SetValue(w) end
    if c._rallyH~=h then c._rallyH=h;c.Height:SetValue(h) end
end
local function shown(c)
    if not c._rallyShown then
        c._rallyShown=true
        c:Show()
    end
end
local function draw(slot,pool,index,depth,q,color,alpha)
    local c=pool[index]
    if not c then
        slot.frameStage='stroke-create'
        c=Bitmap(slot.layer);c:DisableHitTest();pool[index]=c
        slot.frameStage='stroke-depth'
        c.Depth:Set(function() return slot.layer.Depth()+depth end)
    end
    RoleTexture.Apply(slot,c,'line-'..q.kind,depth==1 and 'shadow' or depth==2 and 'accent' or 'white',color,0,'stroke')
    slot.frameStage='stroke-layout'
    setPosition(c,q)
    slot.frameStage='stroke-uv'
    if c._rallyU0~=q.u0 or c._rallyV0~=q.v0 or c._rallyU1~=q.u1 or c._rallyV1~=q.v1 then
        c._rallyU0,c._rallyV0,c._rallyU1,c._rallyV1=q.u0,q.v0,q.u1,q.v1
        c:SetUV(q.u0,q.v0,q.u1,q.v1)
    end
    slot.frameStage='stroke-alpha-show'
    if c._rallyAlpha~=alpha then c._rallyAlpha=alpha;c:SetAlpha(alpha) end
    shown(c)
end

-- One pooled control per clipped stroke. Whole-route admission is already
-- bounded by the 384 marker budget; at most two base passes plus two glint
-- strokes per route. All shadows are behind all centerlines at crossings.
function Frame(slot,routes,l,t,r,bottom,scale,project)
    local owner=slot.owner
    local C,cfg=owner.theme.Colors,owner.config
    local fade=owner.alpha or 1
    local width=(cfg.width==1 and 2 or cfg.width==3 and 4.5 or 3)*min(2,scale)
    local time
    if cfg.flow then
        local ok,now=pcall(GetSystemTimeSeconds)
        if ok and finite(now) then time=now end
    end
    local counts={0,0,0}
    local function live()
        return not slot.dead and not owner.paused and not IsDestroyed(slot.layer)
    end
    for pass=1,3 do
        if not live() or not owner.canDraw(slot.view) then return false end
        local pool=slot.strokePools[pass]
        local size=pass==1 and width*1.9 or pass==3 and width*.85 or width
        local color=pass==1 and C.canvas or pass==3 and C.hudValue or C.accentText
        local opacity=(pass==1 and min(1,cfg.opacity+.13) or cfg.opacity)*fade
        local count=0
        local function stroke(a,b,alpha)
            if not a or not b or alpha<=0 or not live() then return end
            slot.frameStage='stroke-quad'
            local q=Quad(a.x,a.y,b.x,b.y,size,l,t,r,bottom)
            if q then
                count=count+1
                draw(slot,pool,count,pass,q,color,alpha)
            end
        end
        for _,item in ipairs(routes) do
            if not live() then return false end
            local record=item.record
            if owner.ledger.records[record.id]==record and record.geometry then
                if pass<3 then
                    for _,link in ipairs(record.geometry.links) do
                        stroke(item.points[link.index],item.points[link.index+1],opacity)
                    end
                elseif time then
                    slot.frameStage='stroke-flow-project'
                    local a,b,c,d,coverage=Geometry.Pulse(record.geometry,time,record.serial)
                    if coverage then
                        local shine=min(1,cfg.opacity*1.14)*min(1,coverage*2)*fade
                        if a then stroke(project(a),project(b),shine) end
                        if c then stroke(project(c),project(d),shine) end
                    end
                end
            end
        end
        -- A native ancestor Show recursively reveals retained children.
        -- Remove obsolete strokes from both the render tree and the dense
        -- LuaPlus array; continue reusing only current visible strokes.
        slot.frameStage='stroke-retire'
        while len(pool)>count do
            local c=pool[len(pool)]
            if c and not IsDestroyed(c) then c:Destroy() end
            table.remove(pool)
        end
        counts[pass]=count
    end
    slot.screenCount=counts[1]+counts[2]+counts[3]
    return live() and owner.canDraw(slot.view)
end
