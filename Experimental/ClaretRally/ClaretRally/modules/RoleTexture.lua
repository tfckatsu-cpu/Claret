-- Use the same theme tint when the optional binary SetColorMask method is
-- available. A client without that method uses original baked role masks
-- matching Core .46/.49's palette; no additional assets load on healthy UI.
local Bitmap=import('/lua/maui/bitmap.lua').Bitmap
local PREFIX='/mods/ClaretRally/textures/'

-- Same first-publication rule as ClaretQoL AssistMarkers.Acquire/DrawRole:
-- no default-position or partially initialized new bitmap is ever visible.
function New(slot)
    local c=Bitmap(slot.layer)
    c:Hide()
    c:DisableHitTest()
    return c
end

local function selectTexture(slot,c,path,border,stage)
    if c._rallyTexture==path then return end
    slot.frameStage=stage..'-texture'
    c:SetTexture(path,border)
    c._rallyTexture=path
    -- Some native texture changes reset texture sampling/tint state.
    c._rallyU0,c._rallyColor,c._rallyAlpha=nil,nil,nil
end

-- Set all four screen-space layout inputs before the first SetTexture.
-- This is shared by glyphs, lines, shadows, flow and transient effects.
-- Stock Bitmap starts with texture-size-derived dimensions; do not let an
-- unpositioned/recycled quad adopt those dimensions when binding a mask.
function Apply(slot,c,kind,role,color,border,stage,x,y,w,h)
    slot.frameStage=stage..'-layout'
    if c._rallyX~=x then c.Left:SetValue(x);c._rallyX=x end
    if c._rallyY~=y then c.Top:SetValue(y);c._rallyY=y end
    if c._rallyW~=w then c.Width:SetValue(w);c._rallyW=w end
    if c._rallyH~=h then c.Height:SetValue(h);c._rallyH=h end
    local base=PREFIX..kind..'.png'
    if not slot.noTint then
        selectTexture(slot,c,base,border,stage)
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
    local path=role=='white' and base or PREFIX..'fallback/'..role..'/'..kind..'.png'
    selectTexture(slot,c,path,border,stage)
end
