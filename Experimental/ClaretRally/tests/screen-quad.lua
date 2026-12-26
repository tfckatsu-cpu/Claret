local p=(arg and arg[1]) or 'ClaretRally'
local env=setmetatable({},{__index=_G})
env.import=function(_) return {} end
assert(loadfile(p..'/modules/ScreenLines.lua','t',env))()
local q=env.Quad
local eps=1e-10
local function finite(n)return type(n)=='number' and n-n==0 end
local function valid(a)
 assert(a)
 for _,k in ipairs({'l','t','r','b','u0','v0','u1','v1'}) do assert(finite(a[k]),k) end
 assert(a.l>=0 and a.t>=0 and a.r<=500 and a.b<=500 and a.r>a.l and a.b>a.t)
 for _,k in ipairs({'u0','v0','u1','v1'}) do assert(a[k]>=0 and a[k]<=1,k) end
 return a
end
local function uv(a,x,y) return a.u0+(x-a.l)/(a.r-a.l)*(a.u1-a.u0),a.v0+(y-a.t)/(a.b-a.t)*(a.v1-a.v0) end
for _,pair in ipairs({
 {40,60,460,440},{40,440,460,60},{460,60,40,440},{460,440,40,60},
 {-100,-100,600,600},{-100,600,600,-100},{-200,200,700,400},{200,-200,400,700},
 {50,250,450,250.1},{250,50,250.1,450}
}) do
 local x,y,xx,yy=table.unpack(pair)
 local a=valid(q(x,y,xx,yy,4,0,0,500,500))
 assert(a.kind=='diagonal')
 local cx,cy=(x+xx)/2,(y+yy)/2
 local u,v=uv(a,cx,cy)
 assert(math.abs(u-v)<eps,'centerline leaves stripe')
 local dx,dy=xx-x,yy-y;local length=math.sqrt(dx*dx+dy*dy)
 u,v=uv(a,cx-dy*2/length,cy+dx*2/length)
 assert(math.abs(math.abs(u-v)-1/1024)<eps,'half-width leaves expected stripe')
end
local h=valid(q(-300,250,700,250,4,0,0,500,500));assert(h.kind=='solid' and h.l==0 and h.r==500 and h.t==248 and h.b==252)
local v=valid(q(250,700,250,-300,4,0,0,500,500));assert(v.kind=='solid' and v.t==0 and v.b==500 and v.l==248 and v.r==252)
assert(not q(-300,-100,-50,-100,4,0,0,500,500))
assert(not q(10,10,10,10,4,0,0,500,500))
local a=q(-1e308,-1e308,1e308,1e308,4,0,0,500,500)
if a then valid(a) end
for _,scale in ipairs({1,1.25,2}) do
 local prev=0
 for _,width in ipairs({2,3,4.5}) do
  local line=valid(q(50,250,450,250,width*scale,0,0,500,500))
  local height=line.b-line.t
  assert(height>prev and math.abs((line.t+line.b)/2-250)<=.5,'axis width remains independently visible and centered')
  prev=height
 end
end
print('Independent screen quad: ten exact stripe orientations/widths, axes crossing, offscreen & zero, extreme guard PASS')

local glow=env.GlowQuad
for i=0,32 do
 local theta=i*math.pi/16
 for _,length in ipairs({.2,2,7,30,200}) do
  local dx,dy=math.cos(theta)*length,math.sin(theta)*length
  local a=valid(glow(250-dx/2,250-dy/2,250+dx/2,250+dy/2,9,0,0,500,500))
  local u,v=uv(a,250,250)
  assert(a.kind=='glow' and math.abs((u*2048)%64-32)<1e-8 and math.abs((v*256)%64-32)<1e-8,'soft lobe centered in its actual atlas cell')
  local clipped=assert(glow(250-dx/2,250-dy/2,250+dx/2,250+dy/2,9,250,250,500,500))
  local u2,v2=uv(clipped,250,250)
  assert(math.abs(u-u2)<1e-10 and math.abs(v-v2)<1e-10,'clipping cannot remap pulse')
  assert((math.floor(a.u0*2048/64)==math.floor(a.u1*2048/64)) and
    (math.floor(a.v0*256/64)==math.floor(a.v1*256/64)),'pulse UV cannot bleed into adjoining atlas cells')
 end
end
print('PASS soft lobe: 165 geometries, clipped and signed UVs, actual tile centers')

for _,rails in ipairs({1,2,3}) do
 for _,pair in ipairs({{40,60,460,440},{40,440,460,60},{-100,250,600,250},{250,-100,250,600}}) do
  local x,y,xx,yy=table.unpack(pair)
  local a=valid(q(x,y,xx,yy,13.5+2*(rails-1),0,0,500,500,rails,true))
  assert(a.kind:find('ribbon-tier'..rails..'-',1,true)==1)
  if a.kind:find('diagonal',1,true) then
   local cx,cy=(x+xx)/2,(y+yy)/2
   local u,v=uv(a,cx,cy)
   assert(math.abs(u-v)<1e-10,'ribbon centerline shifted off native anchors')
  end
 end
end
print('PASS 12 distinct ribbon-tier/viewport geometry cases')

-- The Ribbon sheen reverses its directed ramp without changing placement
-- (Minimalism still has an even radial lobe).
for _,pair in ipairs({{100,100,130,130},{100,130,130,100},{100,100,130,100}}) do
 local x,y,xx,yy=table.unpack(pair)
 local a=valid(glow(x,y,xx,yy,12,0,0,500,500,true))
 local b=valid(glow(xx,yy,x,y,12,0,0,500,500,true))
 assert(a.kind=='ribbon-sheen' and b.kind=='ribbon-sheen')
 assert(a.l==b.l and a.r==b.r and a.t==b.t and a.b==b.b)
 assert(math.abs(a.u0-b.u1)<1e-10 and math.abs(a.v0-b.v1)<1e-10,'ribbon veil must reverse in both UV axes')
end
print('PASS directional Ribbon sheen: signed reverse samples, exact same bounds')

local vertical=valid(glow(100,80,100,130,12,0,0,500,500,true))
local reversed=valid(glow(100,130,100,80,12,0,0,500,500,true))
assert(vertical.l==reversed.l and vertical.r==reversed.r and vertical.t==reversed.t and vertical.b==reversed.b)
assert(math.abs(vertical.v0-reversed.v1)<1e-10 and math.abs(vertical.v1-reversed.v0)<1e-10,'pure vertical ramp must reverse with the command')
local cap=valid(glow(100,220,400,220,13.6,0,0,500,500,true))
assert(cap.r-cap.l<=38,'stock-style sheen remains bounded under projected zoom')
print('PASS pure vertical direction and bounded zoomed ribbon veil')
