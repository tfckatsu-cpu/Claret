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
    if v and v.shown then v.layer:Hide(); v.shown=false; v.sample=nil; v.probeSample=nil; v.probePaint=nil end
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

local function badge(v,text,groundText)
    groundText=groundText or ''
    assign(v.detail,'_crText',text,label); assign(v.detail,'_crShow',text~='',visible)
    assign(v.groundDetail,'_crText',groundText,label); assign(v.groundDetail,'_crShow',groundText~='',visible)
end

-- Numbers have no world-space displacement: only their adjacent callouts are
-- decluttered. Every colored dot is anchored on its actual wreck. A limited
-- fixed-height text lane per screen tile keeps layout cost bounded.
local function occupy(used,x,y,w,h,step,force)
    local i0,i1=floor(x/step),floor((x+w-1)/step)
    local j0,j1=floor(y/step),floor((y+h-1)/step)
    if not force then
        for j=j0,j1 do
            local row=used[j]
            if row then for i=i0,i1 do if row[i] then return false end end end
        end
    end
    for j=j0,j1 do
        local row=used[j]
        if not row then row={}; used[j]=row end
        for i=i0,i1 do row[i]=true end
    end
    return true
end

-- Reserve every actual icon rectangle before laying out captions. Icons
-- may coincide when true anchors do; no shift, fake representative or sum.
-- UV cropping preserves the icon's original scale/center at view edges.
local function paint(v,opts,details)
    local q,points=v.result,v.projected
    local used=details and {} or nil
    local nd,nt=0,0
    local scale,font=v.scale,opts.claret_exact_font
    local width,height=v.right-v.left,v.bottom-v.top
    local step=max(2,floor(4*scale))
    local labels=v.labels
    for i=1,v.itemCount do
        local p=points[i]
        local x0,y0=p and p[1],p and p[2]
        if finite(x0) and finite(y0) and x0>=0 and x0<width and y0>=0 and y0<height then
            local e=q.items[i]
            local colorTier=tier(e.mass)
            local dot=v.dots[nd+1]
            if not dot then
                dot=Bitmap(v.layer)
                dot:SetTexture(v.texture)
                dot:DisableHitTest()
                v.dots[nd+1]=dot
            end
            nd=nd+1
            local diameter=max(4,floor((8+2*colorTier)*scale+.5))
            local px,py=v.left+x0,v.top+y0
            local rawX,rawY=floor(px-diameter/2+.5),floor(py-diameter/2+.5)
            local cl,ct=max(v.left,rawX),max(v.top,rawY)
            local dw,dh=min(v.right,rawX+diameter)-cl,min(v.bottom,rawY+diameter)-ct
            local u0,v0=(cl-rawX)/diameter,(ct-rawY)/diameter
            local u1,v1=(cl+dw-rawX)/diameter,(ct+dh-rawY)/diameter
            if dot._crW~=dw then dot.Width:SetValue(dw); dot._crW=dw end
            if dot._crH~=dh then dot.Height:SetValue(dh); dot._crH=dh end
            if dot._crU0~=u0 or dot._crV0~=v0 or dot._crU1~=u1 or dot._crV1~=v1 then
                dot:SetUV(u0,v0,u1,v1)
                dot._crU0,dot._crV0,dot._crU1,dot._crV1=u0,v0,u1,v1
            end
            assign(dot,'_crLeft',cl,left); assign(dot,'_crTop',ct,top)
            dot._crX,dot._crY,dot._crEntry,dot._crRadius=px,py,e,diameter/2
            assign(dot,'_crColor',v.palette[colorTier],tint)
            assign(dot,'_crShow',true,visible)
            if details then occupy(used,cl-v.left,ct-v.top,dw,dh,step,true) end
        end
    end
    if details then
        local h=v.measureHeight
        local gap=step+1
        for i=1,nd do
            if nt>=96 then break end
            local dot=v.dots[i]
            local e=dot._crEntry
            local m=v.measures[e.mass]
            if not m then
                local text=number(e.mass)
                m={text=text,width=max(1,v.measure:GetStringAdvance(text))}
                v.measures[e.mass]=m
            end
            local w=m.width
            local x0,y0=dot._crX-v.left,dot._crY-v.top
            local x,y=floor(x0+dot._crRadius+gap+.5),floor(y0-h/2+.5)
            local function fits(at)
                return at>=0 and y>=0 and at+w<=width and y+h<=height
                    and occupy(used,at,y,w+scale,h+scale,step)
            end
            local fit=fits(x)
            if not fit then x=floor(x0-dot._crRadius-w-gap); fit=fits(x) end
            if fit then
                local c=labels[nt+1]
                if not c then c=newText(v.layer,font,v.font); labels[nt+1]=c end
                nt=nt+1
                if c._crFont~=font or c._crScale~=scale then
                    c:SetFont(v.font,font); c._crFont,c._crScale=font,scale
                end
                assign(c,'_crText',m.text,label)
                assign(c,'_crColor',v.palette[tier(e.mass)],ink)
                assign(c,'_crLeft',v.left+x,left); assign(c,'_crTop',v.top+y,top)
                assign(c,'_crShow',true,visible)
            end
        end
    end
    for i=nd+1,v.nd or 0 do
        assign(v.dots[i],'_crShow',false,visible); v.dots[i]._crEntry=nil
    end
    for i=nt+1,v.nt or 0 do assign(labels[i],'_crShow',false,visible) end
    v.nd,v.nt=nd,nt
    v.paintVersion=(v.paintVersion or 0)+1
end

local function header(v,opts)
    local caption
    if v.foot then
        local q=v.result
        caption=string.format(v.T('area'),number(q.mass),v.nd or 0,q.count)
        if v.rewound then caption=caption..v.T('partial') end
        if opts.claret_exact_min>0 then caption=caption..string.format('  |  ≥%d M',opts.claret_exact_min) end
    else caption=v.T('unavailable') end
    assign(v.header,'_crText',caption,label)
end

-- Distinguish a changed selection's actual records from a changed geometry.
-- Reuse the ordered XYZ input only; a matching input does not establish that
-- the engine's current projection is unchanged.
local function adopt(v,q)
    local old=v.result
    local n=len(q.items)
    local positionsChanged=n~=v.itemCount
    local entriesChanged=positionsChanged
    if not positionsChanged then
        for i=1,n do
            local a,b=old.items[i],q.items[i]
            if a~=b then
                entriesChanged=true
                local p,r=a.position,b.position
                if p[1]~=r[1] or p[2]~=r[2] or p[3]~=r[3] then positionsChanged=true end
            end
        end
    end
    v.result,v.itemCount=q,n
    if positionsChanged or not v.positions then
        local points={}
        for i=1,n do points[i]=q.items[i].position end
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
        if abs(dx)<=r and abs(dy)<=r then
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
    local fontChanged=details and (v.detailScale~=scale or v.labelFont~=opts.claret_exact_font)
    local modeChanged=v.details~=details
    v.details=details
    local configChanged=v.config~=opts.version
    local filterChanged=v.minimum~=opts.claret_exact_min or v.limit~=opts.claret_exact_markers
    local a,h,c,d=ground(view,l,t,r,b)
    local shapeChanged,cornerChanged=groundChanges(v.sample,a,h,c,d)
    local layoutDirty=opened or resized or scaleChanged or fontChanged or modeChanged
    local indexChanged=v.index~=index
    local dataDirty=indexChanged or Index.Affects(index,v.version,v.foot)
    v.left,v.top,v.right,v.bottom,v.scale=l,t,r,b,scale
    v.version,v.config,v.index=index.version,opts.version,index
    v.minimum,v.limit=opts.claret_exact_min,opts.claret_exact_markers
    v.rewound=index.rewound
    if cornerChanged then v.sample=groundSample(a,h,c,d) end
    if shapeChanged then v.foot=Index.Footprint(a,h,c,d) end
    local entryDirty=false
    if shapeChanged or dataDirty or filterChanged or not v.result then
        entryDirty=adopt(v,Index.Query(index,v.foot,v.minimum,v.limit))
    end
    if fontChanged then
        v.labelFont,v.detailScale=opts.claret_exact_font,scale
        v.measure:SetFont(v.font,v.labelFont)
        v.measureHeight=max(1,v.measure.Height())
        v.header:SetFont(v.font,v.captionSize); v.detail:SetFont(v.font,v.captionSize); v.groundDetail:SetFont(v.font,v.captionSize)
    end
    if entryDirty or fontChanged or not v.measures then v.measures={} end
    local pixelsChanged=project(v)
    local oldDrawn=v.nd
    if pixelsChanged or entryDirty or layoutDirty or not v.nd then paint(v,opts,details) end
    if details then
        if modeChanged or oldDrawn~=v.nd or opened or shapeChanged or dataDirty or filterChanged or configChanged or fontChanged or entryDirty then header(v,opts) end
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
