-- texlua PATH/TO/page-input-stock.lua /path/to/checked/FAF3841
-- Run in candidate repository root. Actual stock slider code compiled after
-- the mechanical ~= substitution for FAF's !=. Engine calls are test doubles.
local src=assert(arg[1],'provide FAF3841 path')
local fixture=dofile('Experimental/ClaretReclaim/tests/fixture.lua')
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a');f:close();return s end
local function start()
 local f=fixture(false);f.create(false);local g=f.globals;local old=g.import
 local function dragger() local d={};function d:Destroy()self.dead=true end;return d end
 local function post(_,code,d)
     assert(code=='LBUTTON','PostDragger: expected LBUTTON; got '..tostring(code))
     f.active=d;f.drags=(f.drags or 0)+1
 end
 local group={__init=function() end}
 local function cls(super) return function(proto) return setmetatable(proto,{
  __index=super,__call=function(class,parent,...)
      local c=f.control('actual-stock-slider',parent);setmetatable(c,{__index=class})
      function c:SetName(n) self.name=n end;function c:GetRootFrame()return f.root end
      class.__init(c,parent,...);return c
  end}) end end
 local function bitmap(p,tex)
     local c=f.control('native-bitmap',p);c.texture=tex;c.Width:Set(16);c.Height:Set(24)
     local raw=c.SetTexture;function c:SetTexture(v)assert(not self.dead,'stock attempted SetTexture on destroyed thumb');raw(self,v) end
     return c
 end
 local lv={};function lv.Create(n)return setmetatable({x=n,Set=function(o,x)o.x=x end},{__call=function(o)return o.x end})end
 local lay={AtVerticalCenterIn=function(o,p)o.Top:Set(function()return p.Top()+(p.Height()-o.Height())/2 end)end,
  AtHorizontalCenterIn=function(o,p)o.Left:Set(function()return p.Left()+(p.Width()-o.Width())/2 end)end}
 local upstream={['/lua/maui/group.lua']={Group=group},['/lua/maui/bitmap.lua']={Bitmap=bitmap},['/lua/maui/dragger.lua']={Dragger=dragger},['/lua/maui/layouthelpers.lua']=lay,['/lua/lazyvar.lua']=lv,['/lua/ui/uiutil.lua']={SkinnableFile=function(p)return p end}}
 local stockEnv=setmetatable({ClassUI=cls,PostDragger=post,import=function(p)return assert(upstream[p],p)end},{__index=g})
 local body=string.gsub(read(src..'/lua/maui/slider.lua'),'!=','~=')
 assert(load(body,'@stock/lua/maui/slider.lua','t',stockEnv))()
 g.PostDragger=post
 g.import=function(p)
     if p=='/lua/maui/slider.lua' then return stockEnv end
     if p=='/lua/maui/dragger.lua' then return {Dragger=dragger} end
     return old(p)
 end
 local settings=g.import('/mods/ClaretReclaim/modules/Settings.lua')
 local session=settings.Session(f.core.APIv1,f.options)
 session.isActive=g.import('/mods/ClaretReclaim/modules/State.lua').Active
 local pageApi
 if arg[2] then
     pageApi=setmetatable({},{__index=g});assert(loadfile(arg[2],'t',pageApi))()
 else pageApi=g.import('/mods/ClaretReclaim/modules/Page.lua') end
 local page=pageApi.Create(f.root,{scale=1.25,setSize=function()end},session)
 page:AfterParentShow()
 -- Native LazyVars assigned to other LazyVars evaluate through that link;
 -- the shared host only implements closures for methods not using stock slider.
 for _,control in ipairs(f.controls) do
     for _,name in ipairs({'Left','Right','Top','Bottom','Width','Height','Depth'}) do
         local var=control[name];if var then
             local mt=getmetatable(var)
             mt.__call=function(p)local val=p.v
                 if type(val)=='function' or (type(val)=='table' and getmetatable(val) and getmetatable(val).__call) then return val() end
                 return val
             end
         end
     end
 end
 local slider
 for _,c in ipairs(f.controls) do if c.kind=='actual-stock-slider' then slider=c;break end end
 assert(slider and slider._thumb,'did not exercise product page with stock slider')
 return f,page,slider
end
local pass,fail=0,0
local function test(name,fn)local ok,res=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end;print((ok and 'PASS ' or 'FAIL ')..name..(ok and '' or ': '..tostring(res))) end
local function press(slider,kind)
    local x=slider._thumb.Left()+slider._thumb.Width()/2; local y=slider._thumb.Top()+slider._thumb.Height()/2
    local e={Type='ButtonPress',MouseX=x,MouseY=y,Modifiers={Left=true}}
    if kind=='symbol' then e.KeyCode='LBUTTON' elseif kind=='numeric' then e.KeyCode=1 elseif kind=='raw' then e.RawKeyCode=1 end
    slider._thumb:HandleEvent(e);return x,y
end
for _,kind in ipairs({'symbol','numeric','raw'}) do test('release via '..kind..' left: documented PostDragger key and save',function()
 local f,p,s=start();local before=#f.saves;local x,y=press(s,kind)
 assert(f.active,'lost validated left input');local d=f.active
 d:OnMove(x+80,y);assert(#f.saves==before,'saved during scrub');d:OnRelease(x+80,y)
 assert(#f.saves==before+1,'did not persist exactly once');assert(d.dead,'own dragger not retired')
end) end
test('queued drag callbacks after page destruction cannot address retired controls or save',function()
 local f,p,s=start();local before=#f.saves;local x,y=press(s,'symbol');local d=assert(f.active)
 p:Destroy();d:OnMove(x+50,y);d:OnRelease(x+50,y)
 assert(#f.saves==before,'late release persisted after destroy')
end)
test('hidden page cannot commit old drag on release',function()
 local f,p,s=start();local before=#f.saves;local x,y=press(s,'symbol');local d=assert(f.active)
 if p.BeforeParentHide then p:BeforeParentHide() end;p:Hide()
 d:OnMove(x+50,y);d:OnRelease(x+50,y);assert(#f.saves==before,'late drag persisted on a hidden page')
end)
test('superimposed RMB/doubleclick never acquires the native dragger',function()
 local f,p,s=start();local x=s._thumb.Left();local y=s._thumb.Top();local before=#f.saves
 s._thumb:HandleEvent({Type='ButtonPress',MouseX=x,MouseY=y,Modifiers={Right=true},KeyCode='RBUTTON'})
 s._thumb:HandleEvent({Type='ButtonDClick',MouseX=x,MouseY=y,KeyCode='LBUTTON'})
 assert(f.active==nil and #f.saves==before,'spurious acquisition')
end)
print(string.format('%d/%d pinned-source slider event cases. No actual engine mouse or GPU.',pass,pass+fail))
if fail>0 then os.exit(1) end
