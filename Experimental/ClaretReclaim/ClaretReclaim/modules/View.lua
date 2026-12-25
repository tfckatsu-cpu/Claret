local Index = import('/mods/ClaretReclaim/modules/Index.lua')
local T = import('/mods/ClaretReclaim/modules/Settings.lua').T
local Group = import('/lua/maui/group.lua').Group
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local Layout = import('/lua/maui/layouthelpers.lua')
local UI = import('/lua/ui/uiutil.lua')
local floor,min,max,abs = math.floor,math.min,math.max,math.abs
local len = table.getn

local palette = {'ff9bd0b6','ffffd57b','ffff966d'}
local function tier(m)
    if m >= 500 then return 3 elseif m >= 100 then return 2 else return 1 end
end
local function number(n)
    if n == floor(n) then return tostring(n) end
    return string.format('%.2f',n):gsub('0+$',''):gsub('%.$','')
end
local function newText(parent,size)
    local c=UI.CreateText(parent,' ',size,UI.bodyFont,true)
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

function Create(view)
    local layer=Group(view)
    layer:DisableHitTest()
    Layout.FillParent(layer,view)
    layer.Depth:Set(function() return view.Depth()+2 end)
    local header, detail,measure=newText(layer,11),newText(layer,11),newText(layer,11)
    Layout.AtLeftTopIn(header,layer,8,7)
    Layout.Below(detail,header,1)
    detail:SetColor('ffe8e8e8')
    Layout.AtLeftTopIn(measure,layer)
    measure:Hide(); detail:Hide()
    local v={view=view,layer=layer,header=header,detail=detail,measure=measure,dots={},labels={},
        version=-1,config=-1,elapsed=1,sample=nil,shown=false}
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

local function badge(v,text)
    local c=v.detail
    assign(c,'_crText',text,label)
    assign(c,'_crShow',text~='',visible)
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
            if dot._crSize ~= diameter then
                dot.Width:SetValue(diameter); dot.Height:SetValue(diameter); dot._crSize=diameter
            end
            local px,py=v.left+x0,v.top+y0
            assign(dot,'_crLeft',floor(px-diameter/2+.5),left)
            assign(dot,'_crTop',floor(py-diameter/2+.5),top)
            assign(dot,'_crColor',palette[colorTier],tint)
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
                        if not c then c=newText(v.layer,font); v.labels[nt+1]=c; newTextCount=newTextCount+1 end
                        nt=nt+1
                        if c._crFont~=font or c._crScale~=scale then
                            c:SetFont(UI.bodyFont,font); c._crFont,c._crScale=font,scale
                        end
                        assign(c,'_crText',text,label)
                        assign(c,'_crColor',palette[colorTier],ink)
                        assign(c,'_crLeft',v.left+x,left); assign(c,'_crTop',v.top+y,top)
                        assign(c,'_crShow',true,visible)
                    end
                end
            end
        end
    end
    for i=nd+1,v.nd or 0 do assign(v.dots[i],'_crShow',false,visible) end
    for i=nt+1,v.nt or 0 do assign(v.labels[i],'_crShow',false,visible) end
    v.nd,v.nt,v.filling=nd,nt,wantMore
    local caption
    if moving then
        caption=T('Reclaim: moving view…','Реклейм: движение камеры…')
    elseif v.foot then
        caption=string.format(T('Area: %s M  |  dots %d/%d','В области: %s M  |  точек %d/%d'),number(q.mass),nd,q.count)
        if v.rewound then caption=caption..T('  |  only resynced since rewind','  |  только данные после перемотки') end
        if opts.claret_exact_min>0 then caption=caption..string.format('  |  ≥%d M',opts.claret_exact_min) end
    else caption=T('Reclaim: view unavailable','Реклейм: область не определена') end
    assign(v.header,'_crText',caption,label)
end

local function probe(v,index,opts,dirty)
    local p=GetMouseScreenPos()
    local x,y=p and p[1],p and p[2]
    if opts.claret_exact_probe~=1 or not v.foot or not x or not y or x~=x or y~=y or x<v.left or x>=v.right or y<v.top or y>=v.bottom then
        v.mx,v.my=nil,nil; badge(v,''); return
    end
    if not dirty and v.mx==x and v.my==y then return end
    v.mx,v.my=x,y
    local r=max(3,floor(7*v.scale+.5))
    local small=Index.Footprint(ground(v.view,max(v.left,x-r),max(v.top,y-r),min(v.right,x+r),min(v.bottom,y+r)))
    local q=Index.Query(index,small,0,3)
    if not q.items[1] then badge(v,''); return end
    local parts={}
    for i=1,len(q.items) do
        parts[i]=string.format('#%d: %s M',q.items[i].id,number(q.items[i].mass))
    end
    local extra=q.count-len(q.items)
    local rest=extra>0 and ('  (+'..tostring(extra)..')') or ''
    badge(v,string.format(T('Pointer: %d / %s M  |  %s%s','Под курсором: %d / %s M  |  %s%s'),
        q.count,number(q.mass),table.concat(parts,' · '),rest))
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
            if conf then v.measure:SetFont(UI.bodyFont,opts.claret_exact_font) end
            paint(v,opts)
        elseif v.filling then paint(v,opts) end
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
