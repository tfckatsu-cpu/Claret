-- One publication/retirement boundary for every projected bitmap. Native
-- MAUI draws the actual Left/Top/Right/Bottom lazyvars, not Lua caches,
-- and its cached render list can still contain a deferred-destroy child.
local Bitmap=import('/lua/maui/bitmap.lua').Bitmap
local PREFIX='/mods/ClaretUI/textures/rally/'
-- Native commandgraphparams.UNITCOMMAND_Ferry waypoint_texture.
-- This is the actual game-supplied purple marker, not a reskinned order
-- button or a duplicate texture packaged inside ClaretUI.
local FERRY_WAYPOINT='/textures/ui/common/game/waypoints/ferry_btn_up.dds'
local function ferryWaypoint(kind) return kind=='ferry-step' or kind=='ferry-terminal' end
local abs=math.abs
local function finite(n) return type(n)=='number' and n-n==0 end
local function same(a,b) return finite(a) and abs(a-b)<=.0625 end
local function sameAlpha(a,b) return finite(a) and abs(a-b)<=.0041 end

function Silence(c,children)
    if c and not IsDestroyed(c) then
        -- Explicitly neutralize the render-list receipt before invalidating
        -- it. Destroy alone does not set mIsHidden on the public engine.
        pcall(function() c:SetAlpha(0,children==true) end)
        pcall(function() c:Hide() end)
        -- A retired control never needs another pass. Independent native
        -- render-list mask guard even when alpha/Hide itself fails.
        pcall(function() c:SetRenderPass(0) end)
    end
end
function Retire(c,children)
    if c and not IsDestroyed(c) then
        Silence(c,children)
        c:Destroy()
    end
end
function New(slot)
    local c=Bitmap(slot.layer)
    c:SetAlpha(0,false)
    c:Hide()
    c:SetTiled(false)
    c:DisableHitTest()
    return c
end

local function targetPath(slot,kind,role)
    if ferryWaypoint(kind) then return FERRY_WAYPOINT end
    if slot.noTint and role~='white' and role~='ferry' then return PREFIX..'fallback/'..role..'/'..kind..'.png' end
    return PREFIX..kind..'.png'
end
function Matches(slot,c,kind,role)
    return c and not IsDestroyed(c) and c._rallyTexture==targetPath(slot,kind,role)
end

local function selectTexture(slot,c,path,border,stage)
    if c._rallyTexture==path then return end
    slot.frameStage=stage..'-texture'
    c:SetTexture(path,border)
    c._rallyTexture=path
    c._rallyU0,c._rallyColor,c._rallyAlpha=nil,nil,nil
end
local function material(slot,c,kind,role,color,border,stage)
    if role=='ferry' then
        -- Intrinsic colours of the original Ferry marker and Claret's
        -- transport-arrow material, including without SetColorMask.
        selectTexture(slot,c,targetPath(slot,kind,role),border,stage)
        c._rallyColor=color
        return
    end
    if not slot.noTint then
        selectTexture(slot,c,PREFIX..kind..'.png',border,stage)
        if c._rallyColor~=color then
            slot.frameStage=stage..'-tint'
            local ok=pcall(function() c:SetColorMask(color) end)
            if ok then
                c._rallyColor=color
                c._rallyTinted=true
                return
            end
            slot.noTint=true
            -- If the optional binder failed after a partial change, try to
            -- neutralize it before using the baked texture, once only.
            pcall(function() c:SetColorMask('ffffffff') end)
            if not slot.owner.reportedTint then
                slot.owner.reportedTint=true
                WARN('[Claret Rally] optional color mask unavailable; using built-in role palette')
            end
        else return end
    end
    if c._rallyTinted then
        pcall(function() c:SetColorMask('ffffffff') end)
        c._rallyTinted=nil
    end
    selectTexture(slot,c,targetPath(slot,kind,role),border,stage)
end

local function rectMatches(c,q)
    -- These are the four actual values used by CMauiBitmap::DoRender.
    -- Do not infer right/bottom from cached Left+Width or Top+Height.
    local l,t,r,b=c.Left(),c.Top(),c.Right(),c.Bottom()
    return same(l,q.l) and same(t,q.t) and same(r,q.r) and same(b,q.b)
        and r>l and b>t
end

function MatchesRaster(c,q)
    return c._rallyX==q.l and c._rallyY==q.t and c._rallyR==q.r and c._rallyB==q.b
        and c._rallyU0==q.u0 and c._rallyV0==q.v0 and c._rallyU1==q.u1 and c._rallyV1==q.v1
        and rectMatches(c,q)
end

local function writeRect(c,q)
    -- Decouple the four rendered edges from the default circular layout.
    -- Width/Height are also explicit for the other native control queries.
    c.Left:SetValue(q.l);c.Top:SetValue(q.t)
    c.Right:SetValue(q.r);c.Bottom:SetValue(q.b)
    c.Width:SetValue(q.r-q.l);c.Height:SetValue(q.b-q.t)
end
local function expectedSize(kind)
    if ferryWaypoint(kind) then return 128,128 end
    if kind=='origin' or kind=='step' or kind=='terminal' then return 64,64 end
    if kind=='line-ferry-arrows' then return 1024,1024 end
    if kind=='line-solid' then return 16,16 end
    if kind=='line-glow' or kind=='line-ribbon-sheen' then return 2048,256 end
    if string.find(kind,'-diagonal',1,true) then return 1024,1024 end
    local h=string.find(kind,'line-ribbon-',1,true) and 96 or 64
    if string.find(kind,'-horizontal',1,true) then return 16,h end
    if string.find(kind,'-vertical',1,true) then return h,16 end
end
local function safeUv(x) return finite(x) and x>=0 and x<=1 end
local function reject(slot,c,stage,reason)
    slot.frameStage=stage..'-receipt'
    Retire(c,false)
    -- Fixed, non-sensitive operation tokens. Runtime retires the whole
    -- owned view on this mismatch; never log raw screen coordinates.
    error('unsafe raster receipt: '..reason,0)
end

function Publish(slot,c,kind,role,color,border,stage,q,alpha)
    local bounds=slot.rasterBounds
    if not bounds or not (finite(q.l) and finite(q.t) and finite(q.r) and finite(q.b))
        or q.r<=q.l or q.b<=q.t
        or q.l<bounds.l or q.t<bounds.t or q.r>bounds.r or q.b>bounds.b
        or not (safeUv(q.u0) and safeUv(q.v0) and safeUv(q.u1) and safeUv(q.v1))
        or q.u0==q.u1 or q.v0==q.v1
        or not finite(alpha) or alpha<0 or alpha>1 then
        reject(slot,c,stage,'geometry-or-uv')
    end
    if (kind=='line-glow' or kind=='line-ribbon-sheen' or stage=='glint')
        and (q.r-q.l>320 or q.b-q.t>320) then reject(slot,c,stage,'glint-cap') end
    if kind=='line-ferry-arrows' and (q.r-q.l>640 or q.b-q.t>640) then reject(slot,c,stage,'ferry-cap') end
    local changed=c._rallyX~=q.l or c._rallyY~=q.t or c._rallyR~=q.r or c._rallyB~=q.b
    local uvChanged=c._rallyU0~=q.u0 or c._rallyV0~=q.v0 or c._rallyU1~=q.u1 or c._rallyV1~=q.v1
    local newTexture=c._rallyTexture~=targetPath(slot,kind,role)
    local tintChanged=not slot.noTint and c._rallyColor~=color
    local function verifyTexture()
        if newTexture or stage=='glint' or stage=='marker' or c._rallyCheckedTexture~=c._rallyTexture then
            local ew,eh=expectedSize(kind)
            local bw,bh=c.BitmapWidth(),c.BitmapHeight()
            -- CD3DRawBatchTexture's reported content size excludes 2*border.
            -- Original markers are 64 px, stock Ferry DDS is 128 px.
            -- border=1 reports 62 or 126 pixels, respectively.
            if not ew or not same(bw,ew-2*border) or not same(bh,eh-2*border) then
                reject(slot,c,stage,'native-texture-size')
            end
            c._rallyCheckedTexture=c._rallyTexture
        end
    end
    -- Stable controls still check all four *real* native draw edges.
    -- Do not repeatedly dirty links which have not moved or changed.
    if not (changed or uvChanged or newTexture or tintChanged) and c._rallyShown and rectMatches(c,q) then
        verifyTexture()
        if c._rallyAlpha~=alpha then c:SetAlpha(alpha,false);c._rallyAlpha=alpha end
        if not sameAlpha(c:GetAlpha(),alpha) then reject(slot,c,stage,'native-alpha') end
        return
    end
    -- Never publish default geometry or leave a bright control visible
    -- while a native layout/texture/UV change is pending. This includes
    -- a silent native edge mismatch even when our Lua cache is unchanged.
    c:SetAlpha(0,false)
    c._rallyAlpha=nil
    if not finite(c:GetAlpha()) or c:GetAlpha()>1/255 then reject(slot,c,stage,'native-neutralization') end
    if newTexture or tintChanged or not rectMatches(c,q) then c:Hide();c._rallyShown=false end
    slot.frameStage=stage..'-layout'
    if changed or not rectMatches(c,q) then writeRect(c,q) end
    material(slot,c,kind,role,color,border,stage)
    verifyTexture()
    -- Native setters can silently swallow a failed lazy-variable update.
    -- Readback after the texture binding, then repair once explicitly or
    -- fail closed. Never accept a cached successful Lua call as evidence.
    slot.frameStage=stage..'-layout-check'
    if not rectMatches(c,q) then
        c:SetAlpha(0,false);c._rallyAlpha=nil
        writeRect(c,q)
        if not rectMatches(c,q) then reject(slot,c,stage,'native-edges') end
    end
    slot.frameStage=stage..'-uv'
    if c._rallyU0~=q.u0 or c._rallyV0~=q.v0 or c._rallyU1~=q.u1 or c._rallyV1~=q.v1 then
        c:SetUV(q.u0,q.v0,q.u1,q.v1)
        c._rallyU0,c._rallyV0,c._rallyU1,c._rallyV1=q.u0,q.v0,q.u1,q.v1
    end
    -- The final native draw edges must still be correct following the UV
    -- update. A bad payload never reaches SetAlpha or Show.
    if not rectMatches(c,q) then reject(slot,c,stage,'native-uv-edges') end
    c._rallyX,c._rallyY,c._rallyR,c._rallyB=q.l,q.t,q.r,q.b
    slot.frameStage=stage..'-alpha-show'
    if c._rallyAlpha~=alpha then c:SetAlpha(alpha,false);c._rallyAlpha=alpha end
    if not sameAlpha(c:GetAlpha(),alpha) then reject(slot,c,stage,'native-alpha') end
    if not c._rallyShown then c:Show();c._rallyShown=true end
    if not rectMatches(c,q) then reject(slot,c,stage,'native-show-edges') end
end
