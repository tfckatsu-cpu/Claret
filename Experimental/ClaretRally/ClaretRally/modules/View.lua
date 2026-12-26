-- Original click-through tactical overlay. World links are rendered by the
-- native WorldView shape component; screen badges project exact queue XYZ.
local Group=import('/lua/maui/group.lua').Group
local Layout=import('/lua/maui/layouthelpers.lua')
local UI=import('/lua/ui/uiutil.lua')
local Ledger=import('/mods/ClaretRally/modules/Ledger.lua')
local Geometry=import('/mods/ClaretRally/modules/Geometry.lua')
local ScreenLines=import('/mods/ClaretRally/modules/ScreenLines.lua')
local RoleTexture=import('/mods/ClaretRally/modules/RoleTexture.lua')
local Palette=import('/mods/ClaretRally/modules/Palette.lua')
local Death=import('/mods/ClaretRally/modules/DeathReceipts.lua')
local floor,min,max=math.floor,math.min,math.max
local len=table.getn
local ID='ClaretRally.RouteShapes'
local SIZES={origin=11,step=8,terminal=15}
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
    slot.nativeDrawn={}
    local owner=slot.owner
    if not Owns(slot) or not owner.canDraw(slot.view) then return end
    slot.hasRendered=true
    local cfg,colors=owner.config,owner.theme.Colors
    local fade=owner.alpha or 1
    if fade<=0 then return end
    local opacity=cfg.opacity*fade
    local lineColors={}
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
    local visible,drawn={},{}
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
                local geometry=record.geometry
                for _,l in ipairs(geometry.links) do
                    local line=shadow
                    if not under then
                        local role,color=Palette.Style(colors,record.domain,l.kind)
                        line=lineColors[role]
                        if not line then line=tint(color,opacity);lineColors[role]=line end
                    end
                    local rails,extra=Palette.Rails(record.tier)
                    local body=weight+extra*.06*min(2,scale)
                    UI_DrawLine(l.a,l.b,line,under and body+weight*.9 or body)
                    if not under and record.geometry==geometry and owner.ledger.records[record.id]==record then drawn[record]=geometry end
                    slot.drawCount=slot.drawCount+1
                    if not under and rails>1 then
                        -- Same actual endpoints: a dark inner strip leaves
                        -- two colored rails, plus a center strip for TECH3.
                        -- This approximates the screen material in world
                        -- units without offsetting the route geometry.
                        UI_DrawLine(l.a,l.b,shadow,body*(rails==2 and .35 or .64))
                        slot.drawCount=slot.drawCount+1
                        if rails==3 then
                            UI_DrawLine(l.a,l.b,line,body*.23)
                            slot.drawCount=slot.drawCount+1
                        end
                    end
                end
                if record.geometry~=geometry or owner.ledger.records[record.id]~=record then drawn[record]=nil end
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
    if string.find(problem,'table contains non-strings',1,true) then class='lua-concat-non-string'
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
        'texture not found','control has been destroyed'}) do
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

-- Never keep unused hidden render controls in a visible ancestor. Native
-- SetHidden recurses into all children, so cached logical Hide can be undone.
local function retireAt(pool,index)
    local c=pool[index]
    if c and not IsDestroyed(c) then c:Destroy() end
    table.remove(pool,index)
end
local function retireTail(pool,count)
    while len(pool)>count do retireAt(pool,len(pool)) end
end
local function retireStatus(slot)
    if slot.status and not IsDestroyed(slot.status) then slot.status:Destroy() end
    slot.status=nil
end

function Destroy(slot)
    if not slot or slot.cleaned then return end
    slot.dead,slot.cleaned=true,true
    Death.Retire(slot.death)
    slot.frameStage='death-retire'
    local deathOK,deathError=pcall(ScreenLines.RetireDeath,slot)
    if not deathOK then ReportFailure(slot,deathError,false) end
    -- Screen glint quads may have deferred native render receipts; neutralize
    -- and destroy them explicitly before the ordinary owning layer teardown.
    if slot.backend=='screen' then
        slot.frameStage='glint-retire'
        local ok,err=pcall(ScreenLines.RetireGlints,slot)
        if not ok then ReportFailure(slot,err,false) end
    end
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
    local slot={owner=owner,view=view,icons={},deathPool={},backend=native and 'native' or 'screen'}
    slot.death=Death.New(slot)
    if not native then slot.strokePools={{},{}};slot.glintRecords={} end
    local ok,err=pcall(function()
        slot.frameStage='attach-layer'
        local layer=Group(view)
        slot.layer=layer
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
                Death.Retire(slot.death)
                pcall(ScreenLines.RetireDeath,slot)
                if slot.layer and not IsDestroyed(slot.layer) then slot.layer:Destroy() end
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
    if not owner.canDraw(view) then return false end
    slot.frameStage='view-geometry'
    local l,t,r,b=view.Left(),view.Top(),view.Right(),view.Bottom()
    local scale=Layout.GetPixelScaleFactor()
    if not (finite(l) and finite(t) and finite(r) and finite(b) and finite(scale) and scale>0 and r>l and b>t) then
        return false
    end
    local C,M,F=owner.theme.Colors,owner.theme.Metrics,owner.theme.Fonts
    local fade=owner.alpha or 1
    local opacity=owner.config.opacity*fade
    local count=0
    local plan=owner.plan
    local screenRoutes,visibleMarkers,leases={},{},{}
    for _,record in ipairs(plan) do
        if visibleRecord(owner,record) then
            local geometry=record.geometry
            leases[record]=geometry
            local points
            if slot.backend=='screen' then
                points={}
                table.insert(screenRoutes,{record=record,geometry=geometry,points=points})
            end
            for index,mark in ipairs(geometry.markers) do
                slot.frameStage='marker-project'
                local x,y=projection(view,mark.point)
                if not Owns(slot) or owner.paused or owner.plan~=plan
                    or owner.ledger.records[record.id]~=record or record.geometry~=geometry then return false end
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
                            slot.frameStage='marker-create'
                            icon=RoleTexture.New(slot);slot.icons[count]=icon
                            slot.frameStage='marker-depth'
                            if points then icon.Depth:Set(function() return slot.layer.Depth()+4 end) end
                        end
                        local role,color=Palette.Style(C,record.domain,mark.command)
                        RoleTexture.Apply(slot,icon,mark.kind,role,color,1,'marker',cl,ct,cr-cl,cb-ct)
                        -- LuaPlus table.concat accepts strings only. Keep the
                        -- exact numeric UV tuple, matching the screen strokes.
                        local u0,v0,u1,v1=(cl-rx)/size,(ct-ry)/size,(cr-rx)/size,(cb-ry)/size
                        slot.frameStage='marker-uv'
                        if icon._rallyU0~=u0 or icon._rallyV0~=v0 or icon._rallyU1~=u1 or icon._rallyV1~=v1 then
                            icon:SetUV(u0,v0,u1,v1)
                            icon._rallyU0,icon._rallyV0,icon._rallyU1,icon._rallyV1=u0,v0,u1,v1
                        end
                        slot.frameStage='marker-alpha-show'
                        alpha(icon,opacity);show(icon)
                        if opacity>0 and record.geometry==geometry and owner.ledger.records[record.id]==record then visibleMarkers[record]=geometry end
                    end
                end
            end
        elseif owner.captureDeath and slot.death.receipts[record] then
            owner.captureDeath(record,true)
            if not Owns(slot) or owner.paused then return false end
        end
    end
    local visible={}
    if slot.backend=='screen' then
        slot.frameStage='screen-strokes'
        if not Owns(slot) or not owner.canDraw(view) then return false end
        local ok,drawn=ScreenLines.Frame(slot,screenRoutes,l,t,r,b,scale,function(p)
            local x,y=projection(view,p)
            if x then return {x=l+x,y=t+y} end
        end)
        if not ok then return false end
        visible=drawn
    else
        -- Native line visibility itself is not exposed. Require an actual
        -- completed native centerline receipt plus a visible marker in this view.
        for record,geometry in pairs(visibleMarkers) do
            if slot.nativeDrawn and slot.nativeDrawn[record]==geometry then visible[record]=geometry end
        end
    end
    slot.visibleCount=count
    slot.frameStage='marker-pool-retire'
    retireTail(slot.icons,count)
    local incomplete=owner.ledger.unknown>0 or owner.omitted+owner.ledger.limited>0 or owner.ledger.discoveryLimited
    if slot.statusDisabled and incomplete then
        slot.frameStage='status-required'
        error('required capacity status unavailable')
    end
    if not slot.statusDisabled then
        local function Status()
            slot.frameStage='status-text'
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
    if deathSafe(slot) then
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
    else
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
