-- Original click-through tactical overlay. World links are rendered by the
-- native WorldView shape component; screen badges project exact queue XYZ.
local Group=import('/lua/maui/group.lua').Group
local Bitmap=import('/lua/maui/bitmap.lua').Bitmap
local Layout=import('/lua/maui/layouthelpers.lua')
local UI=import('/lua/ui/uiutil.lua')
local Ledger=import('/mods/ClaretRally/modules/Ledger.lua')
local Geometry=import('/mods/ClaretRally/modules/Geometry.lua')
local ScreenLines=import('/mods/ClaretRally/modules/ScreenLines.lua')
local floor,min,max=math.floor,math.min,math.max
local len=table.getn
local ID='ClaretRally.RouteShapes'
local SIZES={origin=11,step=8,terminal=15}
local LABEL_LIMIT=96
local function finite(n) return type(n)=='number' and n-n==0 end

local function tint(color,opacity)
    return string.format('%02x',floor(255*opacity+.5))..string.sub(color,3)
end

local function owns(slot)
    local view=slot.view
    if slot.backend=='screen' then
        return view and not IsDestroyed(view) and slot.layer and not IsDestroyed(slot.layer)
            and not (type(view.Shapes)=='table' and view.Shapes[ID])
    end
    return slot.shape~=nil and view and not IsDestroyed(view) and type(view.Shapes)=='table' and view.Shapes[ID]==slot.shape
end
function Owns(slot) return slot and not slot.dead and owns(slot) end

local function visibleRecord(owner,record)
    return owner.ledger.records[record.id]==record and record.geometry
        and Ledger.RenderValid(record.unit,record.id,owner.ledger.army)
        and owner.ledger.records[record.id]==record
end

local function render(slot)
    slot.drawCount=0
    local owner=slot.owner
    if not Owns(slot) or not owner.canDraw(slot.view) then return end
    slot.hasRendered=true
    local cfg,colors=owner.config,owner.theme.Colors
    local fade=owner.alpha or 1
    if fade<=0 then return end
    local opacity=cfg.opacity*fade
    local line=tint(colors.accentText,opacity)
    local shadow=tint(colors.canvas,min(1,cfg.opacity+.13)*fade)
    local width=cfg.width==3 and .27 or cfg.width==1 and .12 or .18
    local scale=Layout.GetPixelScaleFactor()
    if not finite(scale) or scale<=0 then scale=1 end
    local weight=width*min(2,scale)
    local time
    if cfg.flow then
        local ok,now=pcall(GetSystemTimeSeconds)
        if ok and finite(now) then time=now end
    end
    local visible={}
    for _,record in ipairs(owner.plan) do
        if visibleRecord(owner,record) then table.insert(visible,record) end
    end
    -- All outlines precede all colored strokes: a later crossing route
    -- cannot punch a misleading dark gap into an earlier centerline.
    for pass=1,2 do
        if not owner.canDraw(slot.view) then return end
        local under=pass==1
        for _,record in ipairs(visible) do
            if owner.ledger.records[record.id]==record and record.geometry then
                for _,l in ipairs(record.geometry.links) do
                    UI_DrawLine(l.a,l.b,under and shadow or line,under and weight*1.9 or weight)
                    slot.drawCount=slot.drawCount+1
                end

            end
        end
    end
    if time then
        for _,record in ipairs(visible) do
            if owner.ledger.records[record.id]==record and record.geometry then
                local a,b,c,d,coverage=Geometry.Pulse(record.geometry,time,record.serial)
                if coverage then
                    -- Fade the glint into/out of the route ends without
                    -- pulsing fixed waypoints, adding geometry or changing
                    -- the regular base line.
                    local shine=tint(colors.hudValue,min(1,cfg.opacity*1.14)*min(1,coverage*2)*fade)
                    if a then UI_DrawLine(a,b,shine,weight*.85);slot.drawCount=slot.drawCount+1 end
                    if c then UI_DrawLine(c,d,shine,weight*.85);slot.drawCount=slot.drawCount+1 end
                end
            end
        end
    end
end

local function show(c,on)
    if c._rallyShown~=on then
        c._rallyShown=on
        if on then c:Show() else c:Hide() end
    end
end
local function text(parent,size,font)
    local c=UI.CreateText(parent,' ',size,font,true)
    c:DisableHitTest();c:SetDropShadow(true);return c
end
local function texture(c,kind,color)
    if c._rallyKind~=kind then
        c._rallyKind=kind
        c:SetTexture('/mods/ClaretRally/textures/'..kind..'.png')
        c:SetColorMask(color)
    end
end
local function position(c,x,y,w,h)
    if c._rallyX~=x then c._rallyX=x;c.Left:SetValue(x) end
    if c._rallyY~=y then c._rallyY=y;c.Top:SetValue(y) end
    if c._rallyW~=w then c._rallyW=w;c.Width:SetValue(w) end
    if c._rallyH~=h then c._rallyH=h;c.Height:SetValue(h) end
end
local function alpha(c,v)
    if c._rallyAlpha~=v then c._rallyAlpha=v;c:SetAlpha(v) end
end
local function value(c,v)
    if c._rallyText~=v then c._rallyText=v;c:SetText(v) end
end

function Hide(slot)
    if slot and not slot.dead and slot.layer and not IsDestroyed(slot.layer) then
        show(slot.layer,false)
    end
end

function Destroy(slot)
    if not slot or slot.cleaned then return end
    slot.dead,slot.cleaned=true,true
    if slot.backend=='native' and owns(slot) then
        local ok,err=pcall(slot.view.RemoveShape,slot.view,ID)
        if not ok then WARN('[Claret Rally] Shape detach: '..tostring(err)) end
    end
    if slot.layer and not IsDestroyed(slot.layer) then slot.layer:Destroy() end
end

function Attach(owner,view)
    if not view or IsDestroyed(view) then return nil,'destroyed-view' end
    local native=type(UI_DrawLine)=='function' and type(view.Shapes)=='table' and type(view.AddShape)=='function' and type(view.RemoveShape)=='function'
    if type(view.Shapes)=='table' and view.Shapes[ID] then return nil,'foreign-shape' end
    local slot={owner=owner,view=view,icons={},labels={},labelBacks={},backend=native and 'native' or 'screen'}
    if not native then slot.strokePools={{},{},{}} end
    local ok,err=pcall(function()
        local layer=Group(view)
        slot.layer=layer
        layer:DisableHitTest()
        Layout.FillParent(layer,view)
        layer.Depth:Set(function() return view.Depth()+2 end)
        local theme=owner.theme
        slot.status=text(layer,theme.Metrics.caption,theme.Fonts.body)
        slot.status:SetColor(theme.Colors.warning)
        Layout.AtLeftTopIn(slot.status,layer,8,7)
        slot.status.Right:Set(function() return max(slot.status.Left(),layer.Right()-4) end)
        slot.status:SetClipToWidth(true)
        show(slot.status,false)
        if native then
            local shape={OnRender=true}
            slot.shape=shape
            function shape:Render() render(slot) end
            function shape:Destroy()
                -- Trash owns retired registrations too. Never remove by ID
                -- here or let an old view's destructor affect a new owner.
                slot.dead=true
                if slot.layer and not IsDestroyed(slot.layer) then slot.layer:Destroy() end
            end
            view:AddShape(shape,ID)
            if slot.dead or not owns(slot) then error('shape registration failed') end
        else
            slot.status.Depth:Set(function() return layer.Depth()+7 end)
        end
    end)
    if not ok then
        Destroy(slot)
        WARN('[Claret Rally] View attach: '..tostring(err))
        return nil,'attach-error'
    end
    return slot
end

local function projection(view,p)
    local ok,x,y=pcall(function()
        local q=view:Project(p)
        if not q then return end
        local a,b=q.x,q.y
        if a==nil then a=q[1] end
        if b==nil then b=q[2] end
        return a,b
    end)
    if ok and finite(x) and finite(y) then return x,y end
end

-- Grid buckets accelerate exact pixel-rectangle overlap (the coarse cell
-- itself is NOT a collision). Labels are optional and never hide geometry.
local function cells(rect,step,visit)
    for y=floor(rect.t/step),floor((rect.b-1)/step) do
        for x=floor(rect.l/step),floor((rect.r-1)/step) do
            if visit(x,y) then return true end
        end
    end
end
local function reserve(grid,rect)
    cells(rect,grid.step,function(x,y)
        local row=grid.rows[y]
        if not row then row={};grid.rows[y]=row end
        local cell=row[x]
        if not cell then cell={};row[x]=cell end
        table.insert(cell,rect)
    end)
end
local function overlaps(grid,rect)
    return cells(rect,grid.step,function(x,y)
        local row=grid.rows[y];local cell=row and row[x]
        for _,q in ipairs(cell or {}) do
            if rect.l<q.r and rect.r>q.l and rect.t<q.b and rect.b>q.t then return true end
        end
    end)
end

function Frame(slot)
    if not Owns(slot) then return false end
    local owner,view=slot.owner,slot.view
    if not owner.canDraw(view) then return false end
    local l,t,r,b=view.Left(),view.Top(),view.Right(),view.Bottom()
    local scale=Layout.GetPixelScaleFactor()
    if not (finite(l) and finite(t) and finite(r) and finite(b) and finite(scale) and scale>0 and r>l and b>t) then
        return false
    end
    local C,M,F=owner.theme.Colors,owner.theme.Metrics,owner.theme.Fonts
    local fade=owner.alpha or 1
    local opacity=owner.config.opacity*fade
    local grid={step=max(16,floor(24*scale+.5)),rows={}}
    local count,candidates=0,{}
    local screenRoutes={}
    for _,record in ipairs(owner.plan) do
        if visibleRecord(owner,record) then
            local points
            if slot.backend=='screen' then
                points={}
                table.insert(screenRoutes,{record=record,points=points})
            end
            for index,mark in ipairs(record.geometry.markers) do
                local x,y=projection(view,mark.point)
                if not Owns(slot) or owner.paused then Hide(slot);return false end
                if x then
                    if points then points[index]={x=l+x,y=t+y} end
                    x,y=floor(l+x+.5),floor(t+y+.5)
                    local size=max(4,floor(SIZES[mark.kind]*scale+.5))
                    -- All three point glyphs have their true center on
                    -- the native waypoint. Terminal differs by ring/size,
                    -- never by a displaced flag, arrow or path prediction.
                    local rx=floor(x-size/2+.5)
                    local ry=floor(y-size/2+.5)
                    local cl,ct=max(l,rx),max(t,ry)
                    local cr,cb=min(r,rx+size),min(b,ry+size)
                    if cr>cl and cb>ct then
                        count=count+1
                        local icon=slot.icons[count]
                        if not icon then
                            icon=Bitmap(slot.layer);icon:DisableHitTest();slot.icons[count]=icon
                            if points then icon.Depth:Set(function() return slot.layer.Depth()+4 end) end
                        end
                        local color=mark.kind=='terminal' and C.accentText or
                            mark.kind=='origin' and C.muted or C.accentText
                        texture(icon,mark.kind,color)
                        position(icon,cl,ct,cr-cl,cb-ct)
                        local uv=table.concat({cl-rx,ct-ry,cr-rx,cb-ry,size},':')
                        if icon._rallyUV~=uv then
                            icon._rallyUV=uv
                            icon:SetUV((cl-rx)/size,(ct-ry)/size,(cr-rx)/size,(cb-ry)/size)
                        end
                        alpha(icon,opacity);show(icon,true)
                        reserve(grid,{l=cl,t=ct,r=cr,b=cb})
                        if owner.config.numbers and mark.index then
                            table.insert(candidates,{mark=mark,x=cr+floor(3*scale+.5),y=floor((ct+cb)/2),
                                terminal=mark.kind=='terminal',serial=record.serial})
                        end
                    end
                end
            end
        end
    end
    if slot.backend=='screen' then
        if not Owns(slot) or not owner.canDraw(view) then Hide(slot);return false end
        local ok=ScreenLines.Frame(slot,screenRoutes,l,t,r,b,scale,function(p)
            local x,y=projection(view,p)
            if x then return {x=l+x,y=t+y} end
        end)
        if not ok then Hide(slot);return false end
    end
    slot.visibleCount=count
    for i=count+1,len(slot.icons) do show(slot.icons[i],false) end
    -- Stable total ordering: terminals first, then originating factory /
    -- queue order. Actual anchors never move to solve label collisions.
    table.sort(candidates,function(a,b)
        if a.terminal~=b.terminal then return a.terminal end
        if a.serial~=b.serial then return a.serial<b.serial end
        return a.mark.index<b.mark.index
    end)
    local used=0
    local w,h=max(16,floor(24*scale+.5)),max(12,floor(17*scale+.5))
    for _,d in ipairs(candidates) do
        if used>=LABEL_LIMIT then break end
        local x,y=d.x,floor(d.y-h/2+.5)
        local rect={l=x,t=y,r=x+w,b=y+h}
        if x>=l and y>=t and rect.r<=r and rect.b<=b and not overlaps(grid,rect) then
            used=used+1
            local back,c=slot.labelBacks[used],slot.labels[used]
            if not back then
                back=Bitmap(slot.layer);back:DisableHitTest()
                back:SetSolidColor(C.canvas)
                if slot.backend=='screen' then back.Depth:Set(function() return slot.layer.Depth()+5 end) end
                c=text(slot.layer,M.caption,F.body)
                c.Depth:Set(function() return back.Depth()+1 end)
                slot.labelBacks[used],slot.labels[used]=back,c
            end
            local str=tostring(d.mark.index)
            local changed=c._rallyText~=str
            if c._rallyScale~=scale then
                c._rallyScale=scale;c:SetFont(F.body,M.caption);changed=true
            end
            value(c,str)
            local color=d.terminal and C.hudValue or C.accentText
            if c._rallyColor~=color then c._rallyColor=color;c:SetColor(color) end
            if changed then c._rallyWidth=c:GetStringAdvance(str) end
            local tw=c._rallyWidth
            if finite(tw) and tw<=w then
                position(back,x,y,w,h)
                local tx,ty=x+floor((w-tw)/2),y+floor((h-c.Height())/2)
                if c._rallyX~=tx then c._rallyX=tx;c.Left:SetValue(tx) end
                if c._rallyY~=ty then c._rallyY=ty;c.Top:SetValue(ty) end
                alpha(back,opacity*.88);alpha(c,opacity);show(back,true);show(c,true)
                reserve(grid,rect)
            else
                show(back,false);show(c,false)
            end
        end
    end
    for i=used+1,len(slot.labels) do show(slot.labels[i],false);show(slot.labelBacks[i],false) end
    local status=''
    if owner.ledger.unknown>0 then status=string.format(owner.localize('claretrally.unknown'),owner.ledger.unknown) end
    local omitted=owner.omitted+owner.ledger.limited
    if omitted>0 then
        if status~='' then status=status..'  |  ' end
        status=status..string.format(owner.localize('claretrally.limited'),omitted)
    end
    if owner.ledger.discoveryLimited then
        if status~='' then status=status..'  |  ' end
        status=status..owner.localize('claretrally.capacity')
    end
    if slot.status._rallyScale~=scale then slot.status._rallyScale=scale;slot.status:SetFont(F.body,M.caption) end
    value(slot.status,status);alpha(slot.status,fade);show(slot.status,status~='')
    if not Owns(slot) or not owner.canDraw(view) then Hide(slot);return false end
    show(slot.layer,true)
    return true
end
