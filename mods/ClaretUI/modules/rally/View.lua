-- Original click-through tactical overlay. World links are rendered by the
-- native WorldView shape component; screen badges project exact queue XYZ.
local Group=import('/lua/maui/group.lua').Group
local Layout=import('/lua/maui/layouthelpers.lua')
local UI=import('/lua/ui/uiutil.lua')
local Ledger=import('/mods/ClaretUI/modules/rally/Ledger.lua')
local ScreenLines=import('/mods/ClaretUI/modules/rally/ScreenLines.lua')
local RoleTexture=import('/mods/ClaretUI/modules/rally/RoleTexture.lua')
local Palette=import('/mods/ClaretUI/modules/rally/Palette.lua')
local Death=import('/mods/ClaretUI/modules/rally/DeathReceipts.lua')
local floor,min,max=math.floor,math.min,math.max
local ID='ClaretUI.Rally.RouteShapes'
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
function Owns(slot)
    return slot and not slot.dead and slot.style==(slot.owner.config.style==2 and 2 or 1) and owns(slot)
end

local function visibleRecord(owner,record)
    local geometry=record.geometry
    return owner.ledger.records[record.id]==record and geometry
        and Ledger.RenderValid(record.unit,record.id,owner.ledger.army)
        and owner.ledger.records[record.id]==record and record.geometry==geometry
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

local function clearOf(pointX,pointY,x,y,radius)
    if not x then return false end
    local dx,dy=pointX-x,pointY-y
    return dx*dx+dy*dy>radius*radius
end

local function render(slot)
    slot.drawCount=0
    slot.nativeDrawn={}
    local owner=slot.owner
    if not Owns(slot) or not owner.canDraw(slot.view) then return end
    local drawLine=UI_DrawLine
    slot.hasRendered=true
    local cfg,colors=owner.config,owner.theme.Colors
    local fade=owner.alpha or 1
    if fade<=0 then return end
    local opacity=cfg.opacity*fade
    local lineColors={}
    local shadow=tint(colors.canvas,cfg.opacity*.45*fade)
    local width=cfg.width==3 and .405 or cfg.width==1 and .18 or .27
    local scale=Layout.GetPixelScaleFactor()
    if not finite(scale) or scale<=0 then scale=1 end
    local weight=width*min(2,scale)
    local visible,drawn={},{}
    for _,record in ipairs(owner.plan) do
        if visibleRecord(owner,record) then
            table.insert(visible,record)
        end
    end
    -- All outlines precede all colored strokes: a later crossing route
    -- cannot punch a misleading dark gap into an earlier centerline.
    for pass=1,2 do
        if not owner.canDraw(slot.view) then return end
        local under=pass==1
        for _,record in ipairs(visible) do
            local geometry=record.geometry
            if geometry and owner.ledger.records[record.id]==record then
                for _,l in ipairs(geometry.links) do
                    local start=l.a
                    if l.fromIndex==1 then start=geometry.start end
                    -- UI_DrawLine cannot sample an orderline texture. Ferry's
                    -- owned screen batch is shared by native and MAUI clients.
                    if start and l.kind~='Ferry' then
                        local line=shadow
                        if not under then
                            local role,color=Palette.Style(colors,record.domain,l.kind)
                            line=lineColors[role]
                            if not line then line=tint(color,opacity);lineColors[role]=line end
                        end
                        local rails,extra=Palette.Rails(record.tier)
                        local body=weight+extra*.06*min(2,scale)
                        drawLine(start,l.b,line,under and body+weight*.32 or body)
                        slot.drawCount=slot.drawCount+1
                        if not under and rails>1 then
                            -- A dark inner strip leaves two colored rails,
                            -- plus a center strip for TECH3.
                            drawLine(start,l.b,shadow,body*(rails==2 and .35 or .64))
                            slot.drawCount=slot.drawCount+1
                            if rails==3 then
                                drawLine(start,l.b,line,body*.23)
                                slot.drawCount=slot.drawCount+1
                            end
                        end
                        if not under and record.geometry==geometry and owner.ledger.records[record.id]==record then drawn[record]=geometry end
                    end
                end
                if record.geometry~=geometry or owner.ledger.records[record.id]~=record then drawn[record]=nil end
            end
        end
    end
    if Owns(slot) and owner.canDraw(slot.view) then slot.nativeDrawn=drawn end
end

local function show(c)
    if not c._rallyShown then
        c._rallyShown=true
        c:Show()
    end
end
local function text(parent,size,font)
    local c=UI.CreateText(parent,' ',size,font,true)
    c:DisableHitTest();c:SetDropShadow(true);return c
end
local function alpha(c,v)
    if c._rallyAlpha~=v then c._rallyAlpha=v;c:SetAlpha(v) end
end
local function value(c,v)
    if c._rallyText~=v then c._rallyText=v;c:SetText(v) end
end

-- Fixed operation/class tokens only. Never copy a native error path, unit
-- identifier, coordinate or arbitrary exception message into the log.
function ReportFailure(slot,err,optional)
    local owner=slot.owner
    owner.viewFaults=owner.viewFaults or {}
    owner.viewFaultCount=owner.viewFaultCount or 0
    local stage=slot.frameStage or 'view'
    local problem=type(err)=='string' and string.lower(err) or ''
    local class='operation-error'
    if string.find(problem,'unsafe raster receipt',1,true) then class='unsafe-raster-receipt'
    elseif string.find(problem,'table contains non-strings',1,true) then class='lua-concat-non-string'
    elseif string.find(problem,'nonexistent',1,true) or string.find(problem,'nil value',1,true) then class='missing-member'
    elseif string.find(problem,'argument',1,true) or string.find(problem,'expected',1,true) then class='invalid-argument'
    elseif string.find(problem,'texture',1,true) then class='texture-error'
    elseif string.find(problem,'destroyed',1,true) then class='destroyed-control' end
    -- Return only recognized standard Lua/native snippets and known MAUI
    -- API symbols. Unknown exception text is explicitly redacted; paths,
    -- entity IDs, arbitrary quoted strings and coordinates cannot escape.
    local detail='redacted'
    for _,snippet in ipairs({'table contains non-strings','attempt to call a nil value',
        'attempt to index a nil value','attempt to perform arithmetic on a nil value',
        'attempt to call method','attempt to index field','attempt to call field',
        'access to nonexistent global variable','bad argument','invalid argument',
        'number expected','string expected','boolean expected','table expected','no such method',
        'texture not found','control has been destroyed','unsafe raster receipt: native-edges','unsafe raster receipt: geometry-or-uv',
        'unsafe raster receipt: native-uv-edges','unsafe raster receipt: native-show-edges','unsafe raster receipt: glint-cap','unsafe raster receipt: native-texture-size','unsafe raster receipt: native-alpha','unsafe raster receipt: native-neutralization'}) do
        if string.find(problem,snippet,1,true) then detail=snippet;break end
    end
    for _,method in ipairs({'Bitmap','SetTexture','SetColorMask','SetUV','SetAlpha','SetValue',
        'SetFont','GetStringAdvance','SetText','SetSolidColor','SetClipToWidth','DisableHitTest',
        'SetDropShadow','SetRenderPass','Project','CreateText','Show','Hide'}) do
        if string.find(problem,string.lower(method),1,true) then
            detail=detail..' ['..method..']';break
        end
    end
    local key=stage..':'..class
    if owner.viewFaultCount<8 and not owner.viewFaults[key] then
        owner.viewFaults[key]=true
        owner.viewFaultCount=owner.viewFaultCount+1
        WARN('[Claret Rally] View '..(optional and 'optional element' or 'frame/attach')..' failed stage='..stage..' class='..class..' detail='..detail..(optional and '; optional element retired' or '; owned layer retired'))
    end
end

local function matchesMarkerMaterial(slot,icon,q)
    return RoleTexture.Matches(slot,icon,q.kind,q.role)
        and (slot.noTint or icon._rallyColor==q.color)
end

local function markerRouteIsCurrent(slot,plan,record,geometry)
    local owner=slot.owner
    return Owns(slot) and not owner.paused and owner.plan==plan
        and owner.ledger.records[record.id]==record and record.geometry==geometry
end

local function syncMarkers(slot,plan,routes,layouts,opacity)
    -- Retire every changed or missing native bitmap before publishing the
    -- projected frame. Retargeting a visible bitmap can leave its old
    -- footprint in the native render list.
    slot.frameStage='marker-retire'
    for record,icons in pairs(slot.icons) do
        local markers=layouts[record]
        for index,icon in pairs(icons) do
            local q=markers and markers[index]
            if not q or not matchesMarkerMaterial(slot,icon,q) or not RoleTexture.MatchesRaster(icon,q) then
                RoleTexture.Retire(icon,false)
                icons[index]=nil
            end
        end
        if not next(icons) then slot.icons[record]=nil end
    end
    local visible={}
    for _,route in ipairs(routes) do
        local record,geometry=route.record,route.geometry
        if not markerRouteIsCurrent(slot,plan,record,geometry) then return end
        local markers=layouts[record]
        if markers then
            local icons=slot.icons[record]
            if not icons then icons={};slot.icons[record]=icons end
            for index in ipairs(geometry.markers) do
                local q=markers[index]
                if q then
                    local icon=icons[index]
                    -- A preceding new bitmap may have switched the view
                    -- to baked textures while this marker was retained.
                    if icon and not matchesMarkerMaterial(slot,icon,q) then
                        RoleTexture.Retire(icon,false);icons[index]=nil;icon=nil
                    end
                    if not markerRouteIsCurrent(slot,plan,record,geometry) then return end
                    if not icon then
                        slot.frameStage='marker-create'
                        icon=RoleTexture.New(slot)
                        if not markerRouteIsCurrent(slot,plan,record,geometry) then
                            RoleTexture.Retire(icon,false)
                            return
                        end
                        icons[index]=icon
                        icon.Depth:Set(function() return slot.layer.Depth()+4 end)
                        if not markerRouteIsCurrent(slot,plan,record,geometry) then return end
                    end
                    RoleTexture.Publish(slot,icon,q.kind,q.role,q.color,1,'marker',q,opacity)
                    if not markerRouteIsCurrent(slot,plan,record,geometry) then
                        RoleTexture.Retire(icon,false);icons[index]=nil
                        return
                    end
                    if opacity>0 then visible[record]=geometry end
                end
            end
        end
    end
    return visible
end
local function retireStatus(slot)
    RoleTexture.Retire(slot.status,false)
    slot.status=nil
end

local function silenceOwned(slot)
    -- SetRenderPass is not recursive. Explicitly silence every ordinary
    -- drawable before the parent layer queues its own child deletion.
    RoleTexture.Silence(slot.layer,true)
    for _,markers in pairs(slot.icons) do
        for _,c in pairs(markers) do RoleTexture.Silence(c,false) end
    end
    for _,pool in pairs(slot.strokePools or {}) do
        for _,legs in pairs(pool) do
            for _,c in pairs(legs) do RoleTexture.Silence(c,false) end
        end
    end
    RoleTexture.Silence(slot.status,false)
end

function Destroy(slot)
    if not slot or slot.cleaned then return end
    slot.dead,slot.cleaned=true,true
    silenceOwned(slot)
    Death.Retire(slot.death)
    slot.frameStage='death-retire'
    local deathOK,deathError=pcall(ScreenLines.RetireDeath,slot)
    if not deathOK then ReportFailure(slot,deathError,false) end
    -- Screen glint quads may have deferred native render receipts; neutralize
    -- and destroy them explicitly before the ordinary owning layer teardown.
    if slot.glintRecords then
        slot.frameStage='glint-retire'
        local ok,err=pcall(ScreenLines.RetireGlints,slot)
        if not ok then ReportFailure(slot,err,false) end
    end
    if slot.backend=='native' and owns(slot) then
        local ok,err=pcall(slot.view.RemoveShape,slot.view,ID)
        if not ok then WARN('[Claret Rally] Shape detach: '..tostring(err)) end
    end
    RoleTexture.Retire(slot.layer,true)
end

function HasNativeDraw(view)
    if type(view.Shapes)~='table' or type(view.AddShape)~='function' or type(view.RemoveShape)~='function' then return false end
    -- Some clients do not expose this binder and use strict Lua globals.
    local ok, drawLine=pcall(function() return UI_DrawLine end)
    return ok and type(drawLine)=='function'
end

function Attach(owner,view,minimap)
    if not view or IsDestroyed(view) then return nil,'destroyed-view' end
    local style=owner.config.style==2 and 2 or 1
    local native=not minimap and style==1 and HasNativeDraw(view)
    if type(view.Shapes)=='table' and view.Shapes[ID] then return nil,'foreign-shape' end
    local slot={owner=owner,view=view,icons={},deathPool={},style=style,minimap=minimap,backend=native and 'native' or 'screen'}
    slot.death=Death.New(slot)
    slot.strokePools={{},{}};slot.glintRecords={}
    local ok,err=pcall(function()
        slot.frameStage='attach-layer'
        local layer=Group(view)
        slot.layer=layer
        layer:Hide()
        -- Stock views draw under the world AND after glow. MAUI children
        -- copy their parent's pass mask at construction. Our projected
        -- controls belong only in the final UI pass, including the first
        -- frame and both split views. Never change the native view's mask.
        slot.frameStage='attach-overlay-pass'
        layer:SetRenderPass(UI.UIRP_PostGlow)
        layer:DisableHitTest()
        Layout.FillParent(layer,view)
        layer.Depth:Set(function() return view.Depth()+2 end)
        if native then
            slot.frameStage='attach-native-shape'
            local shape={OnRender=true}
            slot.shape=shape
            function shape:Render() render(slot) end
            function shape:Destroy()
                -- Trash owns retired registrations too. Never remove by ID
                -- here or let an old view's destructor affect a new owner.
                slot.dead=true
                silenceOwned(slot)
                Death.Retire(slot.death)
                pcall(ScreenLines.RetireDeath,slot)
                pcall(ScreenLines.RetireGlints,slot)
                RoleTexture.Retire(slot.layer,true)
            end
            view:AddShape(shape,ID)
            if slot.dead or not owns(slot) then error('shape registration failed') end
        end
    end)
    if not ok then
        ReportFailure(slot,err,false)
        Destroy(slot)
        return nil,'attach-error'
    end
    return slot
end

local function deathSafe(slot)
    return Owns(slot) and slot.owner.canDeathDraw and slot.owner.canDeathDraw(slot.view)
end
function HasDeath(slot)
    return slot and not slot.dead and slot.death and slot.death.effects[1]~=nil
end
function CaptureDeath(slot,record)
    return Death.Capture(slot.death,slot.owner.ledger,slot,function() return deathSafe(slot) end,record)
end
function Frame(slot,delta,remaining)
    slot.frameStage='view-ownership'
    if not Owns(slot) then return false end
    local owner,view=slot.owner,slot.view
    local minimap=slot.minimap
    if not owner.canDraw(view) then return false end
    slot.frameStage='view-geometry'
    local l,t,r,b=view.Left(),view.Top(),view.Right(),view.Bottom()
    local scale=Layout.GetPixelScaleFactor()
    if not (finite(l) and finite(t) and finite(r) and finite(b) and finite(scale) and scale>0 and r>l and b>t) then
        return false
    end
    slot.rasterBounds={l=l,t=t,r=r,b=b}
    local C,M,F=owner.theme.Colors,owner.theme.Metrics,owner.theme.Fonts
    local fade=owner.alpha or 1
    local opacity=minimap and 1 or owner.config.opacity*fade
    local count=0
    local plan=owner.plan
    local screenRoutes,layouts,leases={},{},{}
    for _,record in ipairs(plan) do
        if visibleRecord(owner,record) then
            local geometry=record.geometry
            leases[record]=geometry
            local points={}
            local route={record=record,geometry=geometry,points=points}
            table.insert(screenRoutes,route)
            for index,mark in ipairs(geometry.markers) do
                slot.frameStage='marker-project'
                local x,y
                local drawMarker=true
                if index==1 then
                    if geometry.start then x,y=projection(view,geometry.start) end
                    if x then
                        local factoryX,factoryY=projection(view,mark.point)
                        local targetX,targetY=projection(view,geometry.links[1].b)
                        drawMarker=clearOf(x,y,factoryX,factoryY,(minimap and 8 or 22)*scale)
                            and clearOf(x,y,targetX,targetY,(minimap and 11 or 18)*scale)
                    end
                else
                    x,y=projection(view,mark.point)
                end
                if not Owns(slot) or owner.paused or owner.plan~=plan
                    or owner.ledger.records[record.id]~=record or record.geometry~=geometry then return false end
                if x then points[index]={x=l+x,y=t+y} end
                if x and drawMarker then
                    x,y=floor(l+x+.5),floor(t+y+.5)
                    local role,color=Palette.Style(C,record.domain,mark.command)
                    local kind=role=='ferry' and 'ferry-'..mark.kind or mark.kind
                    local size=Palette.MarkerSize(kind,scale,minimap)
                    -- Queue waypoints retain their exact projected centers.
                    -- Only the decorative factory marker is offset.
                    local rx=floor(x-size/2+.5)
                    local ry=floor(y-size/2+.5)
                    local cl,ct=max(l,rx),max(t,ry)
                    local cr,cb=min(r,rx+size),min(b,ry+size)
                    if cr>cl and cb>ct then
                        count=count+1
                        local markers=layouts[record]
                        if not markers then markers={};layouts[record]=markers end
                        markers[index]={kind=kind,role=role,color=color,l=cl,t=ct,r=cr,b=cb,
                            u0=(cl-rx)/size,v0=(ct-ry)/size,u1=(cr-rx)/size,v1=(cb-ry)/size}
                    end
                end
            end
        elseif owner.captureDeath and slot.death.receipts[record] then
            owner.captureDeath(record,true)
            if not Owns(slot) or owner.paused then return false end
        end
    end
    if not Owns(slot) or not owner.canDraw(view) then return false end
    local visibleMarkers=syncMarkers(slot,plan,screenRoutes,layouts,opacity)
    if not visibleMarkers then return false end
    local visible={}
    slot.frameStage='screen-strokes'
    -- Both backends use the same feathered screen texture for flow;
    -- UI_DrawLine cannot sample an oriented ribbon texture natively.
    local ok,drawn=ScreenLines.Frame(slot,screenRoutes,l,t,r,b,scale,function(p)
        local x,y=projection(view,p)
        if x then return {x=l+x,y=t+y} end
    end,slot.backend=='native')
    if not ok then return false end
    if slot.backend=='screen' then
        visible=drawn
    else
        -- Native line visibility itself is not exposed. Require an actual
        -- completed native centerline receipt plus a visible marker in this view.
        for record,geometry in pairs(visibleMarkers) do
            if drawn[record]==geometry or (slot.nativeDrawn and slot.nativeDrawn[record]==geometry) then
                visible[record]=geometry
            end
        end
    end
    slot.visibleCount=count
    local incomplete=not minimap and (owner.ledger.unknown>0 or owner.omitted+owner.ledger.limited>0 or owner.ledger.discoveryLimited)
    if slot.statusDisabled and incomplete then
        slot.frameStage='status-required'
        error('required capacity status unavailable')
    end
    if not minimap and not slot.statusDisabled then
        local function Status()
            slot.frameStage='status-text'
            local status=''
            if owner.ledger.unknown>0 then status=string.format(owner.localize('claretui.rally.unknown'),owner.ledger.unknown) end
            local omitted=owner.omitted+owner.ledger.limited
            if omitted>0 then
                if status~='' then status=status..'  |  ' end
                status=status..string.format(owner.localize('claretui.rally.limited'),omitted)
            end
            if owner.ledger.discoveryLimited then
                if status~='' then status=status..'  |  ' end
                status=status..owner.localize('claretui.rally.capacity')
            end
            if status=='' then
                slot.frameStage='status-retire'
                retireStatus(slot)
                return
            end
            if not slot.status then
                slot.frameStage='status-create'
                slot.status=text(slot.layer,M.caption,F.body)
                slot.status:SetColor(C.warning)
                Layout.AtLeftTopIn(slot.status,slot.layer,8,7)
                slot.status.Right:Set(function() return max(slot.status.Left(),slot.layer.Right()-4) end)
                slot.status:SetClipToWidth(true)
                if slot.backend=='screen' then slot.status.Depth:Set(function() return slot.layer.Depth()+7 end) end
            end
            slot.frameStage='status-font'
            if slot.status._rallyScale~=scale then slot.status._rallyScale=scale;slot.status:SetFont(F.body,M.caption) end
            slot.frameStage='status-alpha-show'
            value(slot.status,status);alpha(slot.status,fade);show(slot.status)
        end
        local ok,err=pcall(Status)
        if not ok then
            -- Never show an incomplete roster without its required warning.
            if incomplete then error(err,0) end
            slot.statusDisabled=true
            ReportFailure(slot,err,true)
            retireStatus(slot)
        end
    end
    if not Owns(slot) or not owner.canDraw(view) then return false end
    slot.frameStage='layer-show'
    show(slot.layer)
    if not minimap and deathSafe(slot) then
        if slot.death.closed then slot.death=Death.New(slot) end
        local safe=function() return deathSafe(slot) end
        if Death.Commit(slot.death,owner.ledger,slot,safe,visible) then
            local effects=Death.Advance(slot.death,owner.ledger,slot,safe,delta,remaining)
            slot.frameStage='death-effect'
            local ok,result=pcall(ScreenLines.DeathFrame,slot,effects,l,t,r,b,scale,function(p)
                local x,y=projection(view,p)
                if x then return {x=l+x,y=t+y} end
            end)
            if not ok then
                if not Owns(slot) or not owner.canDraw(view) then return false end
                ReportFailure(slot,result,true)
                Death.Retire(slot.death)
                ScreenLines.RetireDeath(slot)
            elseif not result then return false end
        end
    elseif not minimap then
        Death.Retire(slot.death)
        ScreenLines.RetireDeath(slot)
    end
    if not Owns(slot) or not owner.canDraw(view) or owner.plan~=plan then return false end
    -- A later Project/stock callback can invalidate a previously painted
    -- peer. Reject the entire mixed frame before MAUI renders it. Runtime
    -- retires this owned layer (no quarantine); next frame projects anew.
    for record,geometry in pairs(leases) do
        if owner.ledger.records[record.id]~=record or record.geometry~=geometry then return false end
    end
    return true
end
