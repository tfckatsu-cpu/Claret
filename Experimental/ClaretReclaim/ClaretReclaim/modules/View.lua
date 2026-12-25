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
local function tint(c,v) c:SetSolidColor(v) end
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
    measure:Hide(); detail:Hide(); groundDetail:Hide()
    local v={view=view,layer=layer,header=header,detail=detail,groundDetail=groundDetail,measure=measure,dots={},labels={},
        version=-1,config=-1,elapsed=1,sample=nil,shown=false,font=F.body,captionSize=M.caption,
        T=config.text,palette={C.success,C.warning,C.danger}}
    return v
end

function Hide(v)
    if v and v.shown then v.layer:Hide(); v.shown=false; v.sample=nil; v.tracked=nil; v.follow=false; v.elapsed=1 end
end
function Destroy(v)
    if v and not IsDestroyed(v.layer) then v.layer:Destroy() end
end

-- Input is absolute screen space; view:ProjectMultiple returns view-local
-- device pixels. Add the absolute viewport origin exactly once when painting.
local function ground(view,l,t,r,b)
    return UnProject(view,Vector2(l,t)),UnProject(view,Vector2(r,t)),
        UnProject(view,Vector2(r,b)),UnProject(view,Vector2(l,b))
end
local function changed(old,a,b,c,d)
    if not old then return true end
    -- Include height: hilltop/camera changes can move anchors without a change
    -- in the XZ footprint. Store numbers, not borrowed engine vectors.
    local function same(i,p) return p and old[i]==p[1] and old[i+1]==p[2] and old[i+2]==p[3] end
    return not (same(1,a) and same(4,b) and same(7,c) and same(10,d))
end
local function remember(a,b,c,d)
    if a and b and c and d then
        return {a[1],a[2],a[3],b[1],b[2],b[3],c[1],c[2],c[3],d[1],d[2],d[3]}
    end
end

local function badge(v,text,groundText)
    groundText=groundText or ''
    assign(v.detail,'_crText',text,label); assign(v.detail,'_crShow',text~='',visible)
    assign(v.groundDetail,'_crText',groundText,label); assign(v.groundDetail,'_crShow',groundText~='',visible)
end

-- Numbers have no world-space displacement: only their adjacent callouts are
-- decluttered. Every colored dot is anchored on its actual wreck. A limited
-- fixed-height text lane per screen tile keeps layout cost bounded.
local function occupy(used,x,y,w,h,step)
    local i0,i1=floor(x/step),floor((x+w-1)/step)
    local j0,j1=floor(y/step),floor((y+h-1)/step)
    for j=j0,j1 do
        local row=used[j]
        if row then for i=i0,i1 do if row[i] then return false end end end
    end
    for j=j0,j1 do
        local row=used[j]
        if not row then row={}; used[j]=row end
        for i=i0,i1 do row[i]=true end
    end
    return true
end

local function paint(v,opts,moving)
    local q=v.result
    local points=v.positions[1] and v.view:ProjectMultiple(v.positions) or {}
    local used={}
    local nd,nt,newDot,newTextCount=0,0,0,0
    local scale=v.scale
    local font=opts.claret_exact_font
    local wantMore=false
    local width,height=v.right-v.left,v.bottom-v.top
    local maxText=96
    -- Cap first-frame allocations, not data. More slots appear next frame.
    for i=1,len(q.items) do
        local p=points[i]
        local x0,y0=p and p[1],p and p[2]
        if x0==0 and y0==0 then
            -- Some camera projections report (0,0) for an unprojectable prop.
            -- Confirm the corner with the single-vector API before using it.
            local exact=v.view:Project(q.items[i].position)
            x0,y0=exact and (exact.x or exact[1]),exact and (exact.y or exact[2])
        end
        if x0 and y0 and x0>=0 and x0<width and y0>=0 and y0<height then
            local e=q.items[i]
            local colorTier=tier(e.mass)
            local dot=v.dots[nd+1]
            if not dot and newDot>=24 then wantMore=true; break end
            if not dot then
                dot=Bitmap(v.layer); dot:DisableHitTest()
                v.dots[nd+1]=dot; newDot=newDot+1
            end
            nd=nd+1
            local diameter=max(2,floor((2+colorTier)*scale+.5))
            local px,py=v.left+x0,v.top+y0
            local rawX,rawY=floor(px-diameter/2+.5),floor(py-diameter/2+.5)
            local cl,ct=max(v.left,rawX),max(v.top,rawY)
            local dw,dh=min(v.right,rawX+diameter)-cl,min(v.bottom,rawY+diameter)-ct
            if dot._crW~=dw then dot.Width:SetValue(dw); dot._crW=dw end
            if dot._crH~=dh then dot.Height:SetValue(dh); dot._crH=dh end
            assign(dot,'_crLeft',cl,left); assign(dot,'_crTop',ct,top)
            -- Keep the actual projected center, not the clipped bitmap's center.
            dot._crX,dot._crY,dot._crEntry=px,py,e
            assign(dot,'_crColor',v.palette[colorTier],tint)
            assign(dot,'_crShow',true,visible)
            if nt<maxText then
                local text=number(e.mass)
                local w,h=max(1,v.measure:GetStringAdvance(text)),max(1,v.measure.Height())
                -- Try the other side at the right edge, never shift the dot.
                local x,y=floor(x0+diameter/2+scale+.5),floor(y0-h/2+.5)
                if x+w>width then x=floor(x0-diameter/2-w-scale) end
                if x>=0 and y>=0 and x+w<=width and y+h<=height
                    and occupy(used,x,y,w+2*scale,h+scale,max(4,floor(8*scale))) then
                    local c=v.labels[nt+1]
                    if not c and newTextCount>=8 then wantMore=true
                    else
                        if not c then c=newText(v.layer,font,v.font); v.labels[nt+1]=c; newTextCount=newTextCount+1 end
                        nt=nt+1
                        if c._crFont~=font or c._crScale~=scale then
                            c:SetFont(v.font,font); c._crFont,c._crScale=font,scale
                        end
                        assign(c,'_crText',text,label)
                        assign(c,'_crColor',v.palette[colorTier],ink)
                        assign(c,'_crLeft',v.left+x,left); assign(c,'_crTop',v.top+y,top)
                        assign(c,'_crShow',true,visible)
                    end
                end
            end
        end
    end
    for i=nd+1,v.nd or 0 do assign(v.dots[i],'_crShow',false,visible) end
    for i=nt+1,v.nt or 0 do assign(v.labels[i],'_crShow',false,visible) end
    for i=nd+1,v.nd or 0 do v.dots[i]._crEntry=nil end
    v.nd,v.nt,v.filling=nd,nt,wantMore
    v.intermediate=moving==true
    v.paintVersion=(v.paintVersion or 0)+1
    local caption
    if moving then
        caption=v.T('moving')
    elseif v.foot then
        caption=string.format(v.T('area'),number(q.mass),nd,q.count)
        if v.rewound then caption=caption..v.T('partial') end
        if opts.claret_exact_min>0 then caption=caption..string.format('  |  ≥%d M',opts.claret_exact_min) end
    else caption=v.T('unavailable') end
    assign(v.header,'_crText',caption,label)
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

local function probe(v,index,opts,dirty)
    local p=GetMouseScreenPos()
    local x,y=p and p[1],p and p[2]
    if opts.claret_exact_probe~=1 or not v.foot or not x or not y or x~=x or y~=y or x<v.left or x>=v.right or y<v.top or y>=v.bottom then
        v.mx,v.my=nil,nil; badge(v,''); return
    end
    if not dirty and v.mx==x and v.my==y and v.probePaint==v.paintVersion then return end
    v.mx,v.my,v.probePaint=x,y,v.paintVersion
    local r=max(3,floor(7*v.scale+.5))
    local small=Index.Footprint(ground(v.view,max(v.left,x-r),max(v.top,y-r),min(v.right,x+r),min(v.bottom,y+r)))
    local q=Index.Query(index,small,0,3)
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

-- Sample the real camera footprint in UI time, also while simulation is paused.
-- Idle costs four corner samples per 100 ms; no dataset traversal, projection of
-- props, MAUI setters or label creation on an unchanged, settled view.
function Frame(v,index,opts,dt)
    local view=v.view
    if view:IsHidden() then Hide(v); return end
    if not v.shown then v.layer:Show(); v.shown=true; v.elapsed=1 end
    v.elapsed=v.elapsed+dt
    v.followTime=(v.followTime or 0)+dt
    local sample=v.elapsed>=0.1
    local follow=v.follow and v.followTime>=1/30
    if not sample and not follow then
        if v.filling then paint(v,opts,v.follow) end
        return
    end

    local l,t,r,b=view.Left(),view.Top(),view.Right(),view.Bottom()
    if r<=l or b<=t then Hide(v); return end
    local a,h,c,d=ground(view,l,t,r,b)
    v.followTime=0
    local moved=changed(v.tracked,a,h,c,d)
    local resized=v.left~=l or v.right~=r or v.top~=t or v.bottom~=b
    if not sample and not resized and not moved then
        -- Publish the final viewport even when the camera stopped before the
        -- next normal look-up. This also stops all between-sample projections.
        sample=true
    end
    if sample or resized then
        v.elapsed=0
        local scale=Layout.GetPixelScaleFactor()
        local conf=v.config~=opts.version or v.scale~=scale
        local dirty=conf or resized or Index.Affects(index,v.version,v.foot) or changed(v.sample,a,h,c,d)
        v.left,v.top,v.right,v.bottom,v.scale=l,t,r,b,scale
        v.version,v.config=index.version,opts.version
        v.follow=v.tracked~=nil and moved and a and h and c and d and true or false
        if dirty then
            v.sample=remember(a,h,c,d)
            v.foot=Index.Footprint(a,h,c,d)
            v.rewound=index.rewound
            v.result=Index.Query(index,v.foot,opts.claret_exact_min,opts.claret_exact_markers)
            v.positions={}
            for i=1,len(v.result.items) do v.positions[i]=v.result.items[i].position end
            if conf then
                v.measure:SetFont(v.font,opts.claret_exact_font)
                v.header:SetFont(v.font,v.captionSize); v.detail:SetFont(v.font,v.captionSize); v.groundDetail:SetFont(v.font,v.captionSize)
            end
            paint(v,opts)
        -- A sampled camera can return exactly to its last queried pose after a
        -- between-sample repaint. The index is still right; the painted pose isn't.
        elseif v.filling or v.intermediate then paint(v,opts) end
        v.tracked=v.sample
        probe(v,index,opts,dirty)
    elseif moved then
        -- Reproject the bounded current selection, not the entire data set.
        -- Do not present the previous footprint's total during this interval.
        v.tracked=remember(a,h,c,d)
        if v.tracked then paint(v,opts,true); badge(v,''); v.mx,v.my=nil,nil
        else v.elapsed=1 end
    end
end
