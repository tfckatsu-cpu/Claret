-- Use the same theme tint when the optional binary SetColorMask method is
-- available. A client without that method uses original baked role masks
-- matching Core .46/.49's palette; no additional assets load on healthy UI.
local PREFIX='/mods/ClaretRally/textures/'
local function selectTexture(slot,c,path,border,stage)
    if c._rallyTexture==path then return end
    slot.frameStage=stage..'-texture'
    c:SetTexture(path,border)
    c._rallyTexture=path
    -- Some native texture changes reset texture sampling/tint state.
    c._rallyU0,c._rallyColor,c._rallyAlpha=nil,nil,nil
end

function Apply(slot,c,kind,role,color,border,stage)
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
