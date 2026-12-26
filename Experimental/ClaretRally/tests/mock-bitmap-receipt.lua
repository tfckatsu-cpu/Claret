-- Native CMauiBitmap:SetTexture exposes source width/height via two lazyvars.
-- Return the checked-in texture dimensions, not position/size caches.
local function size(path)
 local kind=path and path:match('([^/]+)%.png$') or ''
 if kind=='origin' or kind=='step' or kind=='terminal' then return 64,64 end
 if kind=='line-solid' then return 16,16 end
 if kind=='line-glow' or kind=='line-ribbon-sheen' then return 2048,256 end
 if kind:find('-diagonal',1,true) then return 1024,1024 end
 local h=kind:find('line-ribbon-',1,true) and 96 or 64
 if kind:find('-horizontal',1,true) then return 16,h end
 if kind:find('-vertical',1,true) then return h,16 end
 return 0,0
end
return function(c)
 function c.BitmapWidth() local w,h=size(c.texture);return w-2*(c.textureBorder or 1) end
 function c.BitmapHeight() local w,h=size(c.texture);return h-2*(c.textureBorder or 1) end
 function c:SetTiled(flag) self.tiled=flag end
 function c:GetAlpha() return self.alpha or 1 end
end
