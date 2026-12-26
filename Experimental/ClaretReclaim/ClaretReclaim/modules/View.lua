local Index = import('/mods/ClaretReclaim/modules/Index.lua')
local Group = import('/lua/maui/group.lua').Group
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local Layout = import('/lua/maui/layouthelpers.lua')
local UI = import('/lua/ui/uiutil.lua')
local floor,min,max,abs = math.floor,math.min,math.max,math.abs
local len = table.getn

local function tier(m)
    if m >= 500 then return 3 elseif m >= 100 then return 2 else return 1 end
end
local function number(n)
    if n == floor(n) then return tostring(n) end
    local result=string.gsub(string.format('%.2f',n),'0+$','')
    result=string.gsub(result,'%.$','')
    return result
end
local function newText(parent,size,font)
    local c=UI.CreateText(parent,' ',size,font,true)
    c:DisableHitTest()
    return c
end
local function assign(c,k,v,set)
    if c[k] ~= v then c[k]=v; set(c,v) end
end
local function left(c,v) c.Left:SetValue(v) end
local function top(c,v) c.Top:SetValue(v) end
local function label(c,v) c:SetText(v) end
local function visible(c,v) if v then c:Show() else c:Hide() end end
local function ink(c,v) c:SetColor(v) end
local function tint(c,v) c:SetColorMask(v) end
local function clipLine(c,layer)
    c.Right:Set(function() return max(c.Left(), layer.Right()-floor(4*Layout.GetPixelScaleFactor())) end)
    c:SetClipToWidth(true)
end

function Create(view,config)
    local layer=Group(view)
    layer:DisableHitTest()
    Layout.FillParent(layer,view)
    layer.Depth:Set(function() return view.Depth()+2 end)
    local C,M,F=config.theme.Colors,config.theme.Metrics,config.theme.Fonts
    local function caption() return newText(layer,M.caption,F.body) end
    local header,detail,groundDetail,measure=caption(),caption(),caption(),caption()
    Layout.AtLeftTopIn(header,layer,8,7)
    Layout.Below(detail,header,1); Layout.Below(groundDetail,detail,1)
    clipLine(header,layer); clipLine(detail,layer); clipLine(groundDetail,layer)
    header:SetColor(C.hudValue); detail:SetColor(C.text); groundDetail:SetColor(C.text)
    Layout.AtLeftTopIn(measure,layer)
    measure:Hide(); header:Hide(); detail:Hide(); groundDetail:Hide()
    header._crShow=false; detail._crShow=false; groundDetail._crShow=false
    local v={view=view,layer=layer,header=header,detail=detail,groundDetail=groundDetail,measure=measure,dots={},labels={},
        version=-1,config=-1,shown=false,font=F.body,captionSize=M.caption,
        texture=UI.UIFile('/game/build-ui/icon-mass_bmp.dds'),
        T=config.text,palette={C.success,C.warning,C.danger}}
    return v
end

function Hide(v)
    if v and v.shown then v.layer:Hide(); v.shown=false; v.sample=nil; v.marginSample=nil; v.probeSample=nil; v.probePaint=nil end
end
function Destroy(v)
    if v and not IsDestroyed(v.layer) then v.layer:Destroy() end
end

-- Input is absolute screen space; the stock single-vector Project returns
-- view-local device pixels (FAF's DisplayPing adds self.Left()/Top()).
-- Add the absolute viewport origin exactly once when painting.
local function ground(view,l,t,r,b)
    return UnProject(view,Vector2(l,t)),UnProject(view,Vector2(r,t)),
        UnProject(view,Vector2(r,b)),UnProject(view,Vector2(l,b))
end
local function finite(n)
    return type(n)=='number' and n-n==0
end

-- Compare the actual native corner values, including terrain elevation.
-- False represents an unavailable vector; never cache borrowed engine objects.
local function groundChanges(old,a,b,c,d)
    local corners={a,b,c,d}
    local xz,xyz=not old,not old
    for i=1,4 do
        local p=corners[i]
        local x,y,z=false,false,false
        if p then
            x,y,z=finite(p[1]) and p[1] or false,finite(p[2]) and p[2] or false,finite(p[3]) and p[3] or false
        end
        local k=i*3-2
        if old then
            if old[k]~=x or old[k+2]~=z then xz,xyz=true,true end
            if old[k+1]~=y then xyz=true end
        end
    end
    return xz,xyz
end

local function groundSample(a,b,c,d)
    local corners={a,b,c,d}
    local result={}
    for i=1,4 do
        local p=corners[i]
        local k=i*3-2
        local x,y,z=false,false,false
        if p then
            x,y,z=finite(p[1]) and p[1] or false,finite(p[2]) and p[2] or false,finite(p[3]) and p[3] or false
        end
        result[k],result[k+1],result[k+2]=x,y,z
    end
    return result
end

-- Keep invalid/off-view projection receipts isolated from the real footprint.
-- A malformed vector as well as an exception is a missing margin, not a
-- reason to retire an otherwise working interior renderer.
local function sampleMargin(v,view,l,t,r,b)
    local a,b1,c,d=ground(view,l,t,r,b)
    local shape,changed=groundChanges(v.marginSample,a,b1,c,d)
    local sample,raw=v.marginSample,v.marginRaw
    if changed then sample=groundSample(a,b1,c,d) end
    if shape then raw=Index.Footprint(a,b1,c,d) end
    return sample,raw
end

local function sameFootprint(a,b)
    if a==b then return true end
    if not a or not b then return false end
    if a.left~=b.left or a.right~=b.right or a.top~=b.top or a.bottom~=b.bottom then return false end
    for i=1,4 do
        for j=1,4 do if a.edges[i][j]~=b.edges[i][j] then return false end end
    end
    return true
end

local function diameter(level,scale,markerScale)
    return max(4,floor((8+2*level)*scale*markerScale*.01+.5))
end

local function badge(v,text,groundText)
    groundText=groundText or ''
    assign(v.detail,'_crText',text,label); assign(v.detail,'_crShow',text~='',visible)
    assign(v.groundDetail,'_crText',groundText,label); assign(v.groundDetail,'_crShow',groundText~='',visible)
end

-- Screen cells only accelerate exact half-open rectangle checks. A shared
-- cell is NOT a collision: subpixel movement must not toggle a legal side.
local function addRect(grid,rect)
    local step=grid.step
    for j=floor(rect.t/step),floor(rect.b/step) do
        local row=grid.rows[j]
        if not row then row={}; grid.rows[j]=row end
        for i=floor(rect.l/step),floor(rect.r/step) do
            local cell=row[i]
            if not cell then cell={n=0}; row[i]=cell end
            local n=cell.n+1
            cell.n,cell[n]=n,rect
        end
    end
end

local function collides(grid,x,y,w,h,pad)
    local step=grid.step
    local l,t,r,b=x-pad,y-pad,x+w+pad,y+h+pad
    local stamp=grid.stamp+1
    grid.stamp=stamp
    for j=floor(t/step),floor(b/step) do
        local row=grid.rows[j]
        if row then
            for i=floor(l/step),floor(r/step) do
                local cell=row[i]
                if cell then
                    for k=1,cell.n do
                        local rect=cell[k]
                        if rect.seen~=stamp then
                            rect.seen=stamp
                            if l<rect.r and r>rect.l and t<rect.b and b>rect.t then return true end
                        end
                    end
                end
            end
        end
    end
    return false
end

local function textMeasure(v,mass)
    local m=v.measures[mass]
    if not m then
        local text=number(mass)
        m={text=text,width=max(1,math.ceil(v.measure:GetStringAdvance(text)))}
        v.measures[mass]=m
    end
    return m
end

-- Keep deterministic mass/ID order. A still-legal previous side wins over
-- the alternative, regardless of which spatial cell now contains the icon.
-- A newly legal caption appears on this same frame; never add a re-entry
-- delay or extra exclusion margin to achieve superficial steadiness.
local function placements(v,grid,nd,width,height)
    local result,history={},{}
    local previous=v.captionHistory or {}
    local n,h=0,v.measureHeight
    local base=max(1,floor(v.scale+.5))
    local gap=base+max(1,floor(2*v.scale+.5))
    for i=1,nd do
        local dot=v.dots[i]
        local e=dot._crEntry
        local side=previous[e.id] or 1
        history[e.id]=side
        if n<96 and h<=height then
            local m=textMeasure(v,e.mass)
            local w=m.width
            -- Round relative to the actual icon bounds, not independently
            -- to a cell. On a vertical edge keep the entire adjacent caption
            -- in the view while its icon still intersects it.
            local y=max(0,min(floor(height-h),floor(dot._crY-v.top-h/2+.5)))
            local leftX=dot._crLeft-v.left-gap-w
            local rightX=dot._crLeft-v.left+dot._crW+gap
            local function at(side)
                local x=side==1 and rightX or leftX
                if x<0 or x+w>width then return nil end
                if collides(grid,x,y,w,h,base) then return nil end
                return x
            end
            local x=at(side)
            if x==nil then side=-side; x=at(side) end
            if x~=nil then
                n=n+1
                history[e.id]=side
                result[n]={entry=e,text=m.text,x=x,y=y,side=side}
                addRect(grid,{l=x,t=y,r=x+w,b=y+h})
            end
        end
    end
    v.captionHistory=history
    return result,n
end

-- A label belongs to its actual raw EntityId for its visible lifetime.
-- Reuse an unclaimed native control only after retiring its old identity.
-- Active list order follows the mass/ID ranking; total controls never
-- exceed the historical 96-caption budget.
local function paintCaptions(v,wanted,n,font,scale)
    local keep,byId,active={},{},{}
    local old=v.captionControls or {}
    local free=v.captionFree or {}
    local fn=v.captionFreeCount or 0
    for i=1,n do keep[wanted[i].entry.id]=true end
    for i=1,v.nt or 0 do
        local c=v.labels[i]
        if not keep[c._crLabelId] then
            assign(c,'_crShow',false,visible)
            c._crLabelId,c._crLabelMass,c._crSide=nil,nil,nil
            fn=fn+1; free[fn]=c
        end
    end
    for i=1,n do
        local d=wanted[i]
        local e=d.entry
        local c=old[e.id]
        if not c then
            if fn>0 then c=free[fn]; free[fn]=nil; fn=fn-1
            else c=newText(v.layer,font,v.font) end
        end
        if c._crFont~=font or c._crScale~=scale then
            c:SetFont(v.font,font); c._crFont,c._crScale=font,scale
        end
        c._crLabelId,c._crLabelMass,c._crSide=e.id,e.mass,d.side
        assign(c,'_crText',d.text,label)
        assign(c,'_crColor',v.palette[tier(e.mass)],ink)
        assign(c,'_crLeft',v.left+d.x,left); assign(c,'_crTop',v.top+d.y,top)
        assign(c,'_crShow',true,visible)
        active[i],byId[e.id]=c,c
    end
    v.labels,v.captionControls,v.captionFree,v.captionFreeCount=active,byId,free,fn
end

-- Reserve every actual icon rectangle before laying out captions. Icons
-- may coincide when true anchors do; no shift, fake representative or sum.
-- UV cropping preserves the icon's original scale/center at view edges.
local function paint(v,opts,details)
    local points=v.projected
    local grid=details and {step=max(12,floor(24*v.scale+.5)),rows={},stamp=0} or nil
    local nd,nt,edgeDots=0,0,0
    local scale,font=v.scale,opts.claret_exact_font
    local width,height=v.right-v.left,v.bottom-v.top
    for i=1,v.itemCount do
        if nd>=v.limit then break end
        local p=points[i]
        local x0,y0=p and p[1],p and p[2]
        if finite(x0) and finite(y0) then
            local e=v.selection[i]
            local colorTier=tier(e.mass)
            local size=diameter(colorTier,scale,v.markerScale)
            local px,py=v.left+x0,v.top+y0
            local rawX,rawY=floor(px-size/2+.5),floor(py-size/2+.5)
            local cl,ct=max(v.left,rawX),max(v.top,rawY)
            local dw,dh=min(v.right,rawX+size)-cl,min(v.bottom,rawY+size)-ct
            -- A true icon rectangle can still intersect the viewport after
            -- its center has crossed an edge. Strict positive device extent
            -- decides visibility; the true center is never clamped/moved.
            if dw>0 and dh>0 then
                local dot=v.dots[nd+1]
                if not dot then
                    dot=Bitmap(v.layer)
                    dot:SetTexture(v.texture)
                    dot:DisableHitTest()
                    v.dots[nd+1]=dot
                end
                nd=nd+1
                if not v.groundCandidates[e.id] then edgeDots=edgeDots+1 end
                local u0,v0=(cl-rawX)/size,(ct-rawY)/size
                local u1,v1=(cl+dw-rawX)/size,(ct+dh-rawY)/size
                if dot._crW~=dw then dot.Width:SetValue(dw); dot._crW=dw end
                if dot._crH~=dh then dot.Height:SetValue(dh); dot._crH=dh end
                if dot._crU0~=u0 or dot._crV0~=v0 or dot._crU1~=u1 or dot._crV1~=v1 then
                    dot:SetUV(u0,v0,u1,v1)
                    dot._crU0,dot._crV0,dot._crU1,dot._crV1=u0,v0,u1,v1
                end
                assign(dot,'_crLeft',cl,left); assign(dot,'_crTop',ct,top)
                dot._crX,dot._crY,dot._crEntry,dot._crRadius=px,py,e,size/2
                assign(dot,'_crColor',v.palette[colorTier],tint)
                assign(dot,'_crShow',true,visible)
                if details then
                    local x,y=cl-v.left,ct-v.top
                    addRect(grid,{l=x,t=y,r=x+dw,b=y+dh})
                end
            end
        end
    end
    local wanted={}
    if details then wanted,nt=placements(v,grid,nd,width,height)
    else v.captionHistory={} end
    paintCaptions(v,wanted,nt,font,scale)
    for i=nd+1,v.nd or 0 do
        assign(v.dots[i],'_crShow',false,visible); v.dots[i]._crEntry=nil
    end
    v.nd,v.nt,v.edgeDots=nd,nt,edgeDots
    v.paintVersion=(v.paintVersion or 0)+1
end

local function header(v,opts)
    local caption
    if v.foot then
        local q=v.result
        if v.edgeDots and v.edgeDots>0 then
            caption=string.format(v.T('area_edge'),number(q.mass),q.count,v.nd or 0)
        else caption=string.format(v.T('area'),number(q.mass),v.nd or 0,q.count) end
        if v.rewound then caption=caption..v.T('partial') end
        if opts.claret_exact_min>0 then caption=caption..string.format('  |  ≥%d M',opts.claret_exact_min) end
    else caption=v.T('unavailable') end
    assign(v.header,'_crText',caption,label)
end

-- Two independent exact bounded queries: the actual ground footprint
-- always owns the uncapped count/mass. Its top-k remains eligible even if
-- high-mass expanded-margin candidates are later found to be offscreen.
-- Merge the two ordered top-k streams by real typed ID; at most 2*k inputs
-- are projected per view. Paint ranks only actual intersecting rectangles
-- from that bounded union, never count a margin prop as ground mass.
local function before(a,b)
    return a.mass>b.mass or a.mass==b.mass and Index.IdBefore(a.id,b.id)
end

local function adopt(v,q,expanded)
    local orig=q.items
    local extras=expanded and expanded.items or {}
    local originalCount,extraCount=len(orig),len(extras)
    local items,groundIds={},{}
    local i,j,n=1,1,0
    while i<=originalCount or j<=extraCount do
        local a,b=orig[i],extras[j]
        local e
        if a and b and a.id==b.id then
            e=a; groundIds[a.id]=true; i,j=i+1,j+1
        elseif a and (not b or before(a,b)) then
            e=a; groundIds[a.id]=true; i=i+1
        else
            e=b; j=j+1
        end
        n=n+1; items[n]=e
    end
    local old=v.selection
    local positionsChanged=n~=v.itemCount
    local entriesChanged=positionsChanged
    if not positionsChanged then
        for k=1,n do
            local a,b=old[k],items[k]
            if a~=b then
                entriesChanged=true
                local p,r=a.position,b.position
                if p[1]~=r[1] or p[2]~=r[2] or p[3]~=r[3] then positionsChanged=true end
            end
            if (v.groundCandidates[b.id]==true)~=(groundIds[b.id]==true) then entriesChanged=true end
        end
    end
    v.result,v.selection,v.itemCount,v.groundCandidates=q,items,n,groundIds
    if positionsChanged or not v.positions then
        local points={}
        for k=1,n do points[k]=items[k].position end
        v.positions=points
    end
    return entriesChanged
end

-- Sample the stock single-vector projection for every selected real record
-- on *every* native frame callback. Neither a saved camera pose nor identical
-- ground corners prove the actual render transform (or batch result) current.
-- Cache only copied pixel output to avoid redundant layout and native setters.
local function project(v)
    local points=v.projected or {}
    local oldCount=v.projectedCount or 0
    local changed=not v.projected or oldCount~=v.itemCount
    for i=1,v.itemCount do
        local p=v.view:Project(v.positions[i])
        local x,y=p and (p.x or p[1]),p and (p.y or p[2])
        local old=points[i]
        if finite(x) and finite(y) then
            if not old then points[i]={x,y}; changed=true
            elseif old[1]~=x or old[2]~=y then old[1],old[2]=x,y; changed=true end
        elseif old then points[i]=nil; changed=true end
    end
    for i=v.itemCount+1,oldCount do points[i]=nil end
    v.projected,v.projectedCount=points,v.itemCount
    return changed
end

-- ID type is part of identity. Never parse numeric-looking strings, and never
-- allow control characters inside an opaque ID to create another HUD line.
local function idText(id)
    if type(id)=='number' then return '#'..tostring(id) end
    local escaped=string.gsub(id,'[%c\128-\255\\"]',function(ch)
        if ch=='"' or ch=='\\' then return '\\'..ch end
        return string.format('\\%03d',string.byte(ch))
    end)
    return '["'..escaped..'"]'
end
local function formatEntry(e)
    return idText(e.id)..': '..number(e.mass)..' M'
end

-- Show whole IDs only. If some do not fit, +N always describes this row's
-- own scope (painted dots or all ground records), not the other counter.
local function fitIds(v,heading,records,total)
    local available=max(0,v.right-v.left-12*v.scale)
    local parts={}
    for i=1,len(records) do parts[i]=formatEntry(records[i].entry) end
    for n=len(parts),0,-1 do
        local rest=total-n
        local suffix=rest>0 and ('  (+'..tostring(rest)..')') or ''
        local line=heading..(n>0 and ('  |  '..table.concat(parts,' · ',1,n)) or '')..suffix
        if n==0 or v.detail:GetStringAdvance(line)<=available then return line end
    end
end

local function probe(v,index,opts,layoutDirty,conf)
    local p=GetMouseScreenPos()
    local x,y=p and p[1],p and p[2]
    if opts.claret_exact_probe~=1 or not v.foot or not finite(x) or not finite(y) or x<v.left or x>=v.right or y<v.top or y>=v.bottom then
        if v.mx~=nil or v.detail._crShow or v.groundDetail._crShow then badge(v,'') end
        v.mx,v.my,v.probeFoot,v.probeResult,v.probeSample=nil,nil,nil,nil,nil
        return
    end
    local r=max(3,floor(7*v.scale+.5))
    -- Actual local ground geometry may change while the four outer corners
    -- are identical. Sample the hovered lens independently on this frame.
    local a,b,c,d=ground(v.view,max(v.left,x-r),max(v.top,y-r),min(v.right,x+r),min(v.bottom,y+r))
    local shapeChanged,sampleChanged=groundChanges(v.probeSample,a,b,c,d)
    if sampleChanged then v.probeSample=groundSample(a,b,c,d) end
    if shapeChanged then v.probeFoot=Index.Footprint(a,b,c,d) end
    local cursorMoved=v.mx~=x or v.my~=y or v.probeRadius~=r
    local relevant=v.probeIndex~=index or Index.Affects(index,v.probeVersion or -1,v.probeFoot)
    local repaint=shapeChanged or cursorMoved or layoutDirty or conf or relevant or v.probePaint~=v.paintVersion
    if shapeChanged or relevant or not v.probeResult then v.probeResult=Index.Query(index,v.probeFoot,0,3) end
    v.mx,v.my,v.probePaint,v.probeRadius=x,y,v.paintVersion,r
    v.probeVersion,v.probeIndex=index.version,index
    if not repaint then return end
    local small,q=v.probeFoot,v.probeResult
    local near,drawn={},0
    -- At most the configured dot budget; no whole-army or all-record projection.
    -- The ground quadrilateral is NOT a screen-box cull for elevated props.
    for i=1,v.nd or 0 do
        local dot=v.dots[i]
        local dx,dy=dot._crX-x,dot._crY-y
        if (abs(dx)<=r and abs(dy)<=r) or (x>=dot._crLeft and x<dot._crLeft+dot._crW
            and y>=dot._crTop and y<dot._crTop+dot._crH) then
            drawn=drawn+1
            local dist=dx*dx+dy*dy
            local at=1
            while at<=len(near) do
                local prev=near[at]
                if dist<prev.dist or (dist==prev.dist and Index.IdBefore(dot._crEntry.id,prev.entry.id)) then break end
                at=at+1
            end
            if at<=3 then
                for j=min(3,len(near)+1),at+1,-1 do near[j]=near[j-1] end
                near[at]={entry=dot._crEntry,dist=dist}
            end
        end
    end
    if drawn==0 and q.count==0 then badge(v,''); return end
    local groundText=small and string.format(v.T('ground'),q.count,number(q.mass))
        or v.T('noGround')
    if drawn>0 then
        badge(v,fitIds(v,string.format(v.T('painted'),drawn),near,drawn),groundText)
    else
        local ranked={}
        for i=1,len(q.items) do ranked[i]={entry=q.items[i]} end
        badge(v,fitIds(v,v.T('largest'),ranked,q.count),groundText)
    end
end

-- Every native render callback can change the camera and data while paused.
-- No elapsed-time gates or movement-only stale selection. Independent dirty
-- flags reuse safe spatial queries and identical *observed* screen values.
function Frame(v,index,opts,dt,details)
    -- nil is the historical full presentation for existing callers/tests.
    details=details~=false
    local view=v.view
    if view:IsHidden() then Hide(v); return end
    local l,t,r,b=view.Left(),view.Top(),view.Right(),view.Bottom()
    if r<=l or b<=t then Hide(v); return end
    local opened=not v.shown
    if opened then v.layer:Show(); v.shown=true end
    local scale=Layout.GetPixelScaleFactor()
    local resized=v.left~=l or v.right~=r or v.top~=t or v.bottom~=b
    local scaleChanged=v.scale~=scale
    local markerScale=opts.claret_exact_marker_scale
    if not finite(markerScale) then markerScale=100 else markerScale=max(50,min(250,markerScale)) end
    local markerScaleChanged=v.markerScale~=markerScale
    local fontChanged=details and (v.detailScale~=scale or v.labelFont~=opts.claret_exact_font)
    local modeChanged=v.details~=details
    v.details=details
    local configChanged=v.config~=opts.version
    local limitChanged=v.limit~=opts.claret_exact_markers
    local filterChanged=v.minimum~=opts.claret_exact_min or limitChanged
    local a,h,c,d=ground(view,l,t,r,b)
    local shapeChanged,cornerChanged=groundChanges(v.sample,a,h,c,d)
    local layoutDirty=opened or resized or scaleChanged or fontChanged or markerScaleChanged or modeChanged or limitChanged
    local indexChanged=v.index~=index
    local dataDirty=indexChanged or Index.Affects(index,v.version,v.foot)
    local oldVersion=v.version
    v.left,v.top,v.right,v.bottom,v.scale=l,t,r,b,scale
    v.markerScale=markerScale
    v.version,v.config,v.index=index.version,opts.version,index
    v.minimum,v.limit=opts.claret_exact_min,opts.claret_exact_markers
    v.rewound=index.rewound
    if cornerChanged then v.sample=groundSample(a,h,c,d) end
    if shapeChanged then v.foot=Index.Footprint(a,h,c,d) end
    -- Screen-space padding is conservative by the largest real icon
    -- radius, plus one pixel for rounding. Outside-view UnProject is not
    -- guaranteed: invalid/degenerate/error receipts drop only the margin
    -- query, never forge a point or substitute map-wide data.
    local pad=math.ceil(diameter(3,scale,markerScale)/2)+1
    local ok,marginSample,marginRaw=pcall(sampleMargin,v,view,l-pad,t-pad,r+pad,b+pad)
    if ok then v.marginSample,v.marginRaw=marginSample,marginRaw
    else v.marginSample,v.marginRaw=nil,nil end
    local margin=v.foot and v.marginRaw
    if sameFootprint(margin,v.foot) then margin=nil end
    local marginDirty=margin~=v.marginFoot or (margin and (indexChanged or filterChanged
        or Index.Affects(index,oldVersion,margin)))
    v.marginFoot=margin
    if marginDirty then
        if margin then v.marginResult=Index.Query(index,margin,v.minimum,v.limit)
        else v.marginResult=nil end
    end
    local entryDirty=false
    local originalDirty=shapeChanged or dataDirty or filterChanged or not v.result
    if originalDirty or marginDirty or not v.selection then
        local q=originalDirty and Index.Query(index,v.foot,v.minimum,v.limit) or v.result
        entryDirty=adopt(v,q,v.marginResult)
    end
    if fontChanged then
        v.labelFont,v.detailScale=opts.claret_exact_font,scale
        v.measure:SetFont(v.font,v.labelFont)
        v.measureHeight=max(1,v.measure.Height())
        v.header:SetFont(v.font,v.captionSize); v.detail:SetFont(v.font,v.captionSize); v.groundDetail:SetFont(v.font,v.captionSize)
    end
    if entryDirty or fontChanged or not v.measures then v.measures={} end
    local pixelsChanged=project(v)
    local oldDrawn,oldEdges=v.nd,v.edgeDots
    if pixelsChanged or entryDirty or layoutDirty or not v.nd then paint(v,opts,details) end
    if details then
        if modeChanged or oldDrawn~=v.nd or oldEdges~=v.edgeDots or opened or shapeChanged or dataDirty or filterChanged or configChanged or fontChanged or entryDirty then header(v,opts) end
        assign(v.header,'_crShow',true,visible)
        probe(v,index,opts,layoutDirty,configChanged)
    elseif modeChanged then
        -- Icons-only has no numeric surfaces, including the total and lens.
        -- Forget the lens cache so a later manual activation reads current data.
        assign(v.header,'_crShow',false,visible)
        badge(v,'')
        v.mx,v.my,v.probeFoot,v.probeResult,v.probeSample=nil,nil,nil,nil,nil
        v.probePaint=nil
    end
end
