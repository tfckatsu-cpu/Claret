-- Screen-space MAUI fallback for clients without the native UI_DrawLine
-- binding. No rotation API: a single original diagonal alpha mask mapped
-- by signed UVs gives a continuous line with screen-space thickness.
local Geometry=import('/mods/ClaretRally/modules/Geometry.lua')
local RoleTexture=import('/mods/ClaretRally/modules/RoleTexture.lua')
local Palette=import('/mods/ClaretRally/modules/Palette.lua')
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
function Quad(x,y,xx,yy,width,l,t,r,b,rails,ribbon)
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
        if rails then
            kind='tier'..rails..'-horizontal'
            v0,v1=(top-edge)/pixels,(bottom-edge)/pixels
        end
    elseif abs(dx)<.00001 then
        local pixels=max(1,floor(width+.5))
        local edge=floor(cx-pixels*.5+.5)
        left,top,right,bottom=max(l,edge),max(t,floor(min(y,yy))),min(r,edge+pixels),min(b,ceil(max(y,yy)))
        if rails then
            kind='tier'..rails..'-vertical'
            u0,u1=(left-edge)/pixels,(right-edge)/pixels
        end
    else
        left,top,right,bottom=max(l,floor(x-margin)),max(t,floor(min(y,yy)-margin)),min(r,ceil(xx+margin)),min(b,ceil(max(y,yy)+margin))
        if right<=left or bottom<=top then return end
        local length=sqrt(dx*dx+dy*dy)
        local band=ribbon and 6*BAND or rails and 4*BAND or BAND
        local du,dv=band*abs(dy)/(h*length),band*dx/(h*length)
        local sx=max(abs(left-cx),abs(right-cx))*du
        local sy=max(abs(top-cy),abs(bottom-cy))*dv
        local factor=min(1,.499/max(sx,sy,.0000001))
        du,dv=du*factor,dv*factor
        if dy<0 then dv=-dv end
        u0,u1=.5+(left-cx)*du,.5+(right-cx)*du
        v0,v1=.5+(top-cy)*dv,.5+(bottom-cy)*dv
        kind=rails and 'tier'..rails..'-diagonal' or 'diagonal'
    end
    if right<=left or bottom<=top then return end
    if ribbon then kind='ribbon-'..kind end
    return {l=left,t=top,r=right,b=bottom,u0=u0,v0=v0,u1=u1,v1=v1,kind=kind}
end

-- A single soft rotated-lobe atlas tile. Sample the full (unclipped)
-- projected pulse, then crop its screen rectangle/UV together. Rounding
-- affects only raster extents, never the projected route's center. Choose
-- 17 rotations and four aspect ratios; signed V mirrors descending legs.
-- Perceptual angular error is bounded on purpose by capping the luminous
-- lobe's major length, not by moving or limiting any route anchor.
function GlowQuad(x,y,xx,yy,width,l,t,r,b,ribbon)
    if not (finite(x) and finite(y) and finite(xx) and finite(yy) and finite(width)) or width<=0 then return end
    local reverse=xx<x
    if reverse then x,y,xx,yy=xx,yy,x,y end
    local dx,dy=xx-x,yy-y
    local length=sqrt(dx*dx+dy*dy)
    if not finite(length) or length<.001 then return end
    local h=min(length*.5,width*(ribbon and 1.3 or 2.7))
    local halfW=width*.5
    local ca,sa=dx/length,dy/length
    local ex,ey
    if ribbon then
        -- The directional veil uses a rounded rectangular footprint with
        -- independently feathered axes. Fit the full oriented extent.
        ex=h*ca+halfW*abs(sa);ey=h*abs(sa)+halfW*ca
    else
        ex=sqrt((h*ca)^2+(halfW*sa)^2)
        ey=sqrt((h*sa)^2+(halfW*ca)^2)
    end
    if not finite(ex) or not finite(ey) or ex<=0 or ey<=0 then return end
    local cx,cy=x+dx*.5,y+dy*.5
    local il,it,ir,ib=floor(cx-ex-1),floor(cy-ey-1),ceil(cx+ex+1),ceil(cy+ey+1)
    local cl,ct,cr,cb=max(l,il),max(t,it),min(r,ir),min(b,ib)
    if cr<=cl or cb<=ct then return end
    local col=floor(math.acos(min(1,max(0,ca)))*32/math.pi+.5)
    local aspect=max(1,h/halfW)
    local row=max(0,min(3,floor(math.log(aspect)/math.log(2)+.5)))
    -- Atlas padding remains transparent. Quantized aspect and angle are
    -- fitted to the exact original center and clipped ellipse extents.
    local sx,sy=max(cx-il,ir-cx),max(cy-it,ib-cy)
    local u0=(col*64+32+(cl-cx)/sx*30)/2048
    local u1=(col*64+32+(cr-cx)/sx*30)/2048
    local v0=(row*64+32+(ct-cy)/sy*30)/256
    local v1=(row*64+32+(cb-cy)/sy*30)/256
    if dy<0 then local mirror=(2*row+1)*64/256;v0,v1=mirror-v0,mirror-v1 end
    if ribbon and reverse then
        local mirrorU=(2*col+1)*64/2048
        local mirrorV=(2*row+1)*64/256
        u0,u1=mirrorU-u0,mirrorU-u1
        v0,v1=mirrorV-v0,mirrorV-v1
    end
    return {l=cl,t=ct,r=cr,b=cb,u0=u0,v0=v0,u1=u1,v1=v1,kind=ribbon and 'ribbon-sheen' or 'glow'}
end

-- Only the fast-moving highlight uses projected route receipts. A changed
-- camera/route admission retires the prior native quad before publishing the
-- new one. On an unchanged projected route, normal pulse bounds/UV/alpha
-- continue updating the same control: no per-animation-frame allocation.
local function retireGlint(c)
    RoleTexture.Retire(c,false)
end
local function sameGlint(c,item,geometry,l,t,r,bottom,scale)
    local old=c and c._rallyGlintItem
    if not old or old.record~=item.record or c._rallyGlintGeometry~=geometry
        or c._rallyGlintLeft~=l or c._rallyGlintTop~=t or c._rallyGlintRight~=r
        or c._rallyGlintBottom~=bottom or c._rallyGlintScale~=scale then return false end
    -- Full marker count comes from the admitted immutable geometry, not
    -- LuaPlus length of a possibly sparse projection result.
    for i=1,len(geometry.markers) do
        local a,b=old.points[i],item.points[i]
        if a~=b and (not a or not b or a.x~=b.x or a.y~=b.y) then return false end
    end
    return true
end
function RetireGlints(slot)
    local records=slot.glintRecords
    if not records then return end
    local failed
    for record,pieces in pairs(records) do
        for i=1,4 do
            local ok,err=pcall(retireGlint,pieces[i])
            if not ok and not failed then failed=err end
        end
        records[record]=nil
    end
    if failed then error(failed,0) end
end
local function draw(slot,pool,index,depth,q,color,role,alpha,item,geometry,l,t,r,bottom,scale)
    local c=pool[index]
    -- Texture identity is immutable over a published physical control.
    -- A kind/role-fallback or camera receipt change retires it, never
    -- rebinds another texture onto a visible native raster object.
    if c and (not RoleTexture.Matches(slot,c,'line-'..q.kind,role)
        or (depth==3 and not sameGlint(c,item,geometry,l,t,r,bottom,scale))) then
        slot.frameStage='stroke-retire'
        retireGlint(c)
        c=nil;pool[index]=nil
    end
    if not c then
        slot.frameStage='stroke-create'
        c=RoleTexture.New(slot);pool[index]=c
        slot.frameStage='stroke-depth'
        c.Depth:Set(function() return slot.layer.Depth()+depth end)
    end
    RoleTexture.Publish(slot,c,'line-'..q.kind,role,color,0,depth==3 and 'glint' or 'stroke',q,alpha)
    if depth==3 then
        c._rallyGlintItem,c._rallyGlintGeometry=item,geometry
        c._rallyGlintLeft,c._rallyGlintTop,c._rallyGlintRight,c._rallyGlintBottom,c._rallyGlintScale=l,t,r,bottom,scale
    end
end

-- One pooled control per clipped stroke. Whole-route admission is already
-- bounded by the 384 marker budget; two base passes and at most four
-- glints per route (two each for approach and closed patrol). All shadows are behind all centerlines at crossings.
function Frame(slot,routes,l,t,r,bottom,scale,project,glintOnly)
    local owner=slot.owner
    local C,cfg=owner.theme.Colors,owner.config
    local fade=owner.alpha or 1
    local ribbon=cfg.style==2
    local width=Palette.ScreenWidth(cfg.width,scale,cfg.style)
    local time
    if cfg.flow then
        local ok,now=pcall(GetSystemTimeSeconds)
        if ok and finite(now) then time=now end
    end
    local counts={0,0,0}
    local visible={}
    -- Stable per-record ownership avoids a disappearing pulse shifting all
    -- later dense pool indices and recreating unrelated glints.
    slot.glintRecords=slot.glintRecords or {}
    local stamp={}
    local function live()
        return not slot.dead and not owner.paused and not IsDestroyed(slot.layer)
    end
    for pass=glintOnly and 3 or 1,3 do
        if not live() or not owner.canDraw(slot.view) then return false end
        local pool=slot.strokePools[pass]
        local color=pass==1 and C.canvas or pass==3 and C.hudValue or C.accentText
        local opacity=(pass==1 and cfg.opacity*(ribbon and .055 or .45) or cfg.opacity)*fade
        local count=0
        local function stroke(a,b,alpha,item,geometry,piece,legKind)
            if not a or not b or alpha<=0 or not live() then return end
            local rails,extra=Palette.Rails(item.record.tier)
            local body=width+extra*min(2,scale)
            local size=pass==1 and body+width*(ribbon and .09 or .32) or pass==3 and body*.85 or body
            slot.frameStage='stroke-quad'
            local q
            if pass==3 and not ribbon then
                -- Native screenshot alpha .924 identified the new large
                -- white ellipse atlas as the unsafe path. Minimalism
                -- returns to the small, clipped line mask used in .1.9.
                local dx,dy=b.x-a.x,b.y-a.y
                local length=sqrt(dx*dx+dy*dy)
                if not finite(length) or length<=0 then return end
                local cx,cy=a.x+dx*.5,a.y+dy*.5
                local fraction=min(.5,24/length)
                local narrow=(cfg.width==1 and 2 or cfg.width==3 and 4.5 or 3)*min(2,scale)*.85
                q=Quad(cx-dx*fraction,cy-dy*fraction,cx+dx*fraction,cy+dy*fraction,narrow,l,t,r,bottom)
            elseif pass==3 then q=GlowQuad(a.x,a.y,b.x,b.y,size,l,t,r,bottom,true)
            else q=Quad(a.x,a.y,b.x,b.y,size,l,t,r,bottom,pass==2 and rails or 1,ribbon) end
            if q and ribbon and pass==2 and (legKind=='Patrol' or legKind=='AggressiveMove') then
                q.kind=string.gsub(q.kind,'^ribbon%-tier','ribbon-scroll-tier')
            end
            if q then
                count=count+1
                local strokeColor,role=color,pass==1 and 'shadow' or 'white'
                if pass==2 or (pass==3 and ribbon) then
                    role,strokeColor=Palette.Style(C,item.record.domain,legKind)
                end
                if pass==3 then
                    local record=item.record
                    local pieces=slot.glintRecords[record]
                    if not pieces then pieces={};slot.glintRecords[record]=pieces end
                    draw(slot,pieces,piece,pass,q,strokeColor,role,alpha,item,geometry,l,t,r,bottom,scale)
                    pieces[piece]._rallyGlintStamp=stamp
                else
                    draw(slot,pool,count,pass,q,strokeColor,role,alpha,item,geometry,l,t,r,bottom,scale)
                    if pass==2 then visible[item.record]=item.geometry end
                end
            end
        end
        local function glint(item,geometry,first,last,shine,piece,leg)
            -- No white-only mark if a required projected endpoint of its
            -- actual base leg is unavailable.
            if not first or not leg or not item.points[leg.fromIndex] or not item.points[leg.toIndex] then return end
            local projectedFirst,projectedLast=project(first),project(last)
            local record=item.record
            -- Projection may re-enter native focus/queue/drag callbacks.
            -- Never submit an obsolete geometry receipt.
            if live() and owner.ledger.records[record.id]==record and record.geometry==geometry then
                stroke(projectedFirst,projectedLast,shine,item,geometry,piece,leg.kind)
            end
        end
        for _,item in ipairs(routes) do
            if not live() then return false end
            local record=item.record
            if owner.ledger.records[record.id]==record and item.geometry and record.geometry==item.geometry then
                if pass<3 then
                    for _,link in ipairs(item.geometry.links) do
                        stroke(item.points[link.fromIndex],item.points[link.toIndex],opacity,item,nil,nil,link.kind)
                    end
                elseif time and (not glintOnly or (slot.nativeDrawn and slot.nativeDrawn[record]==item.geometry)) then
                    slot.frameStage='stroke-flow-project'
                    local geometry=item.geometry
                    local flow=Geometry.Flow(geometry,time,record.serial)
                    if flow then
                        for i=1,4 do
                            local pulse=flow[i]
                            if pulse then
                                local strength=1.14
                                if ribbon then strength=(pulse.leg.kind=='Patrol' or pulse.leg.kind=='AggressiveMove') and .86 or .56 end
                                local shine=min(1,cfg.opacity*strength)*pulse.strength*fade
                                glint(item,geometry,pulse.a,pulse.b,shine,i,pulse.leg)
                            end
                        end
                    end
                end
            end
        end
        -- A native ancestor Show recursively reveals retained children.
        -- Remove obsolete strokes from both the render tree and the dense
        -- LuaPlus array; continue reusing only current visible strokes.
        slot.frameStage='stroke-retire'
        if pass==3 then
            for record,pieces in pairs(slot.glintRecords) do
                for i=1,4 do
                    local c=pieces[i]
                    if c and c._rallyGlintStamp~=stamp then
                        retireGlint(c)
                        pieces[i]=nil
                    end
                end
                if not pieces[1] and not pieces[2] and not pieces[3] and not pieces[4] then slot.glintRecords[record]=nil end
            end
        else
            while len(pool)>count do
                local c=pool[len(pool)]
                RoleTexture.Retire(c,false)
                table.remove(pool)
            end
        end
        counts[pass]=count
    end
    slot.screenCount=counts[1]+counts[2]+counts[3]
    return live() and owner.canDraw(slot.view),visible
end

-- One short red retracting segment per old actual leg, no synthetic queue,
-- marker, tier rail or flow. Same screen-clip and pooled line ownership works
-- on either native or MAUI backend, avoiding new native render callbacks.
local function retireDeathControl(c)
    RoleTexture.Retire(c,false)
end
function RetireDeath(slot)
    local pool=slot.deathPool
    local failure
    for index,c in pairs(pool) do
        local ok,err=pcall(retireDeathControl,c)
        pool[index]=nil
        if not ok and not failure then failure=err end
    end
    slot.deathProjection={}
    if failure then error(failure,0) end
end
function DeathFrame(slot,effects,l,t,r,bottom,scale,project)
    local owner=slot.owner
    local pool=slot.deathPool
    local count=0
    local width=Palette.ScreenWidth(owner.config.width,scale,owner.config.style)
    local _,color=Palette.Style(owner.theme.Colors,nil,'Attack')
    -- Optional transient effects must never reuse a deferred screen receipt
    -- on a moved camera. Drop them on any projected-anchor/viewport change,
    -- rather than preserving old pixels or attaching to a different view.
    local previous=slot.deathProjection or {}
    local nextProjection={}
    local function cancel()
        slot.death.effects={}
        RetireDeath(slot)
        return true
    end
    for _,effect in ipairs(effects) do
        if slot.dead or not owner.canDeathDraw(slot.view) or owner.ledger.records[effect.id] then return false end
        local old=previous[effect]
        if old and (old.l~=l or old.t~=t or old.r~=r or old.b~=bottom or old.scale~=scale) then return cancel() end
        local points={}
        for i,p in ipairs(effect.points) do
            local q=project(Vector(p[1],p[2],p[3]))
            if not q or (old and (not old.points[i] or old.points[i].x~=q.x or old.points[i].y~=q.y)) then return cancel() end
            points[i]=q
        end
        nextProjection[effect]={l=l,t=t,r=r,b=bottom,scale=scale,points=points}
    end
    for _,effect in ipairs(effects) do
        local fade=1-effect.age/effect.duration
        local fraction=.82*fade
        local opacity=owner.config.opacity*fade
        for i,edge in ipairs(effect.edges) do
            if slot.dead or not owner.canDeathDraw(slot.view) or owner.ledger.records[effect.id] then return false end
            local a,b=effect.points[edge.fromIndex],effect.points[edge.toIndex]
            local first=nextProjection[effect].points[edge.fromIndex]
            local last=project(Vector(a[1]+(b[1]-a[1])*fraction,a[2]+(b[2]-a[2])*fraction,a[3]+(b[3]-a[3])*fraction))
            if slot.dead or not owner.canDeathDraw(slot.view) or owner.ledger.records[effect.id] then return false end
            local q=first and last and Quad(first.x,first.y,last.x,last.y,width,l,t,r,bottom,1,owner.config.style==2)
            if q and opacity>0 then
                count=count+1
                local old=pool[count]
                if old and (old._rallyDeathEffect~=effect or old._rallyDeathLeg~=i) then
                    retireDeathControl(old)
                    pool[count]=nil
                end
                draw(slot,pool,count,5,q,color,'attack',opacity)
                pool[count]._rallyDeathEffect,pool[count]._rallyDeathLeg=effect,i
            end
        end
    end
    while len(pool)>count do
        retireDeathControl(pool[len(pool)])
        table.remove(pool)
    end
    slot.deathProjection=nextProjection
    return not slot.dead
end
