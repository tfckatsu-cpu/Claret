-- Actual Core ring service, stock-like primary-view factory and two weak
-- registries. Only synthetic vision circles are drawn; no unit orders.
local function Setup()
    local id='ClaretStrategicRings'
    local draws,warnings={},{}
    local world={}
    local point={100,0,120}
    local mode,nextView,keepOld
    local function NewView()
        local v={Shapes=setmetatable({},{__mode='v'}),Trash=setmetatable({},{__mode='v'}),adds=0,removes=0}
        function v:AddShape(shape,key)
            self.adds=self.adds+1
            self.Trash[self.adds]=shape;self.Shapes[key]=shape
            if self.failAdd then error('native AddShape failed after registering') end
        end
        function v:RemoveShape(key)
            self.removes=self.removes+1
            if self.failRemove then error('native RemoveShape failed before unlinking') end
            self.Shapes[key]=nil
        end
        function v:Destroy()
            self.dead=true
            for i, shape in pairs(self.Trash) do self.Trash[i]=nil;shape:Destroy() end
        end
        function v:Render()
            for _,shape in pairs(self.Shapes) do if shape.OnRender then shape:Render() end end
        end
        return v
    end
    local original
    original=function(parent,mapGroup,mapGroupRight)
        if mode=='before' then error('factory failed before publishing') end
        if mode=='nested' then mode=nil;return world.CreateMainWorldView(parent,mapGroup,mapGroupRight) end
        if not keepOld and world.viewLeft then world.viewLeft:Destroy() end
        world.viewLeft=nextView or NewView()
        if mode=='after' then error('factory failed after publishing') end
        return 'native factory result'
    end
    world.CreateMainWorldView=original
    world.viewLeft=NewView()
    local env=setmetatable({table=dofile('Tests/lua50-sizes-helper.lua')(),
        math=setmetatable({mod=math.fmod},{__index=math}),
        __blueprints={test={BlueprintId='test',Intel={VisionRadius=10}}},categories={STRUCTURE=1},
        EntityCategoryContains=function(category,blueprint) return category==1 and blueprint=='test' end,
        GetRolloverInfo=function() return {blueprintId='test',position=point} end,
        UI_DrawCircle=function(position,radius,color,thickness) draws[#draws+1]={position=position,radius=radius} end,
        Vector=function(x,y,z) return {x,y,z} end,IsDestroyed=function(v) return v.dead==true end,
        WARN=function(message) warnings[#warnings+1]=message end,
        import=function(path)
            if path=='/lua/ui/game/worldview.lua' then return world end
            assert(path=='/lua/ui/game/rangeoverlayparams.lua');return {RangeOverlayParams={}}
        end,
    },{__index=_G})
    assert(loadfile('../mods/ClaretCore/modules/StrategicRings.lua','t',env))()
    local service=env.Create()
    local t={world=world,service=service,id=id,original=original,NewView=NewView,warnings=warnings}
    function t.Create(x,z)
        if x then point={x,0,z} end
        return service:CreateHover(true)
    end
    function t.Recreate(view,retain,flag)
        nextView,keepOld,mode=view,retain,flag
        local ok,result=pcall(world.CreateMainWorldView,{}, {}, nil)
        mode,nextView,keepOld=nil,nil,nil
        return ok,result
    end
    function t.Draw(view)
        draws={};(view or world.viewLeft):Render();return draws
    end
    function t.DrawShape(shape)
        draws={};shape:Render();return draws
    end
    function t.Foreign(view)
        local foreign={OnRender=true, Render=function() end,Destroy=function() end}
        view:AddShape(foreign,id);return foreign
    end
    return t
end
local failures,count={},0
local function Case(name,fn)
    count=count+1;local ok,err=pcall(fn)
    if not ok then failures[#failures+1]=name .. ': ' .. tostring(err) end
end
Case('ordinary ring and duplicate request',function()
    local t=Setup();local view=t.world.viewLeft
    assert(t.Create());assert(t.Create());assert(view.adds==1)
    local drawn=t.Draw();assert(#drawn==1 and drawn[1].radius==10 and drawn[1].position[1]==100)
    assert(t.service:DeleteAtBrush({110,0,120},2)==1 and #t.Draw()==0)
    t.service:Destroy();assert(not view.Shapes[t.id] and t.world.CreateMainWorldView==t.original)
end)
Case('actual factory replacement preserves an existing ring before new creation',function()
    local t=Setup();assert(t.Create());local old=t.world.viewLeft
    local fresh=t.NewView();local ok,result=t.Recreate(fresh)
    assert(ok and result=='native factory result' and old.dead)
    local drawn=t.Draw(fresh);assert(#drawn==1 and drawn[1].position[1]==100,'ring should already render on new primary view')
    local final=t.NewView();assert(t.Recreate(final));assert(fresh.dead and #t.Draw(final)==1 and final.adds==1)
    t.service:Destroy();assert(not final.Shapes[t.id])
end)
Case('retired destructor cannot clear new renderer',function()
    local t=Setup();assert(t.Create());local old=t.world.viewLeft;local retired=old.Shapes[t.id]
    local fresh=t.NewView();assert(t.Recreate(fresh,true));assert(not old.Shapes[t.id])
    local current=fresh.Shapes[t.id];assert(current and current~=retired)
    retired:Destroy();assert(t.Create(400,450));assert(fresh.Shapes[t.id]==current and fresh.adds==1,'same renderer stays owned')
    local drawn=t.Draw(fresh);assert(#drawn==2 and drawn[1].position[1]==100 and drawn[2].position[1]==400)
    t.service:Destroy();assert(not fresh.Shapes[t.id]);retired:Render();assert(#t.Draw(old)==0)
end)
Case('occupied new primary ID is not stolen',function()
    local t=Setup();assert(t.Create());local old=t.world.viewLeft;local oldShape=old.Shapes[t.id]
    local fresh=t.NewView();local foreign=t.Foreign(fresh)
    assert(t.Recreate(fresh,true));assert(fresh.Shapes[t.id]==foreign and old.Shapes[t.id]==oldShape)
    assert(not t.Create(400,450),'unavailable owned ID declines ring creation')
    assert(fresh.Shapes[t.id]==foreign and fresh.adds==1 and old.Shapes[t.id]==oldShape)
    local valid=t.NewView();assert(t.Recreate(valid,true));assert(#t.Draw(valid)==1 and not old.Shapes[t.id])
    t.service:Destroy();assert(fresh.Shapes[t.id]==foreign)
end)
Case('foreign replacement of same ID is never detached',function()
    local t=Setup();assert(t.Create());local view=t.world.viewLeft;local mine=view.Shapes[t.id]
    local foreign=t.Foreign(view);assert(not t.Create(200,220),'foreign-owned slot is not reclaimed')
    assert(#t.DrawShape(mine)==0,'captured old renderer is inert after same-ID replacement')
    t.service:Destroy();assert(view.Shapes[t.id]==foreign and view.removes==0)
    mine:Destroy();assert(view.Shapes[t.id]==foreign)
end)
Case('foreign factory wrapper is not overwritten on close',function()
    local t=Setup();assert(t.Create());local wrapped=t.world.CreateMainWorldView
    local foreign=function(parent,left,right) return wrapped(parent,left,right) end
    t.world.CreateMainWorldView=foreign;t.service:Destroy()
    assert(t.world.CreateMainWorldView==foreign)
    local fresh=t.NewView();assert(t.Recreate(fresh));assert(not fresh.Shapes[t.id] and fresh.adds==0)
end)
Case('failed native factory before publish keeps healthy owned view',function()
    local t=Setup();assert(t.Create());local old=t.world.viewLeft;local shape=old.Shapes[t.id]
    local ok,result=t.Recreate(t.NewView(),false,'before')
    assert(not ok and string.find(result,'factory failed before publishing',1,true) and t.world.viewLeft==old and old.Shapes[t.id]==shape)
    assert(t.Create() and old.adds==1)
    t.service:Destroy()
end)
Case('incomplete published view is not attached until successful factory',function()
    local t=Setup();assert(t.Create());local incomplete=t.NewView()
    local ok,result=t.Recreate(incomplete,false,'after')
    assert(not ok and string.find(result,'factory failed after publishing',1,true) and incomplete.adds==0)
    assert(not t.Create(300,330) and incomplete.adds==0,'avoid retry on incomplete factory result')
    local valid=t.NewView();assert(t.Recreate(valid));assert(#t.Draw(valid)==1)
    t.service:Destroy()
end)
Case('partial optional shape acquisition cannot break native factory',function()
    local t=Setup();assert(t.Create());local old=t.world.viewLeft;local oldShape=old.Shapes[t.id]
    local failed=t.NewView();failed.failAdd=true
    local ok,result=t.Recreate(failed,true)
    assert(ok and result=='native factory result' and not failed.Shapes[t.id] and old.Shapes[t.id]==oldShape and #t.warnings>0)
    local valid=t.NewView();assert(t.Recreate(valid,true));assert(#t.Draw(valid)==1 and not old.Shapes[t.id])
    t.service:Destroy()
end)
Case('failed retirement cannot keep an active old renderer',function()
    local t=Setup();assert(t.Create());local old=t.world.viewLeft;local retired=old.Shapes[t.id];old.failRemove=true
    local valid=t.NewView();assert(t.Recreate(valid,true));assert(#t.Draw(valid)==1 and #t.Draw(old)==0 and #t.warnings>0)
    retired:Destroy();assert(#t.Draw(valid)==1)
    t.service:Destroy();assert(not valid.Shapes[t.id])
end)
Case('nested factory attaches at outer completion only',function()
    local t=Setup();assert(t.Create());local fresh=t.NewView()
    assert(t.Recreate(fresh,false,'nested'));assert(fresh.adds==1 and #t.Draw(fresh)==1)
    t.service:Destroy()
end)
assert(#failures==0,table.concat(failures,'\n'))
print('PASS: Core strategic-ring renderer ownership ('..count..' source cases)')
