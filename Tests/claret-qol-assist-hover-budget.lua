-- Actual AssistLinks + structure renderer, bounded per-view base lines.
-- No FAF rendering/input/FPS measurements.
table.getn=table.getn or function(t)return #t end
math.mod=math.mod or math.fmod
local function World(count,structure)
    local hovered,lines,checks,queries=nil,{},0,0
    local function unit(id,x)
        local u={id=id,x=x,army=1}
        function u:GetArmy() return self.army end
        function u:GetEntityId() return self.id end
        function u:IsDead() return self.dead end
        function u:GetGuardedEntity() checks=checks+1;return self.guard end
        function u:GetInterpolatedPosition() queries=queries+1;if not self.missing then return {self.x,0,0} end end
        return u
    end
    local function view(cursor)
        local v={CursorOverWorld=cursor}
        function v:IsHidden() return self.hidden end
        function v:AddShape(shape,id) self.shape=shape;self.id=id end
        function v:RemoveShape(id) assert(id==self.id);self.shape=nil end
        return v
    end
    local env=setmetatable({IsDestroyed=function(v) return v.dead end,GetFocusArmy=function() return 1 end,
        GetRolloverInfo=function() return hovered and {userUnit=hovered} end,GetGameTimeSeconds=function() return 1.1 end,
        Vector=function(x,y,z) return {x,y,z} end,UI_DrawLine=function(a,b,c) lines[#lines+1]={from=a[1],to=b[1],color=c} end}, {__index=_G})
    local imports={['/lua/ui/game/gamemain.lua']={},['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return 1 end},
        ['/mods/ClaretCore/modules/Theme.lua']={Colors={text='ffe8e8e6',danger='fff06b7a',hudShield='ff55d6ff'}}}
    env.import=function(path)
        if not imports[path] then
            local module=setmetatable({}, {__index=env});assert(loadfile('..'..path,'t',module))();imports[path]=module
        end
        return imports[path]
    end
    local links=env.import('/mods/ClaretQoL/modules/AssistLinks.lua')
    local target=unit(1,0);local group={target=target,helpers={}}
    if structure then group.footprint={x=2,z=2};group.structures={} end
    local owner={army=1,enabled=true,showLinks=true,hoverLinks=true,alwaysLinks=false,economy=true,groups={[1]=group},parents={},silver={}}
    for i=1,count do
        local helper=unit(i+1,i*5);helper.guard=target;group.helpers[i]=helper;owner.parents[helper.id]=1;owner.silver[helper.id]=helper
        if structure then group.structures[helper]={x=2,z=2} end
    end
    local left,right=view(true),view(false);links.Attach(owner,left,{opacity=1});links.Attach(owner,right,{opacity=1})
    local world={owner=owner,group=group,target=target,left=left,right=right,Unit=unit}
    function world:Render(which,hover)
        hovered=hover;lines={};checks=0;queries=0;which.shape:Render();return lines,checks,queries
    end
    return world
end
local passed,failures=0,{}
local function Case(name,fn)
    local ok,err=pcall(fn)
    if ok then passed=passed+1;print('HOVER BUDGET PASS '..name)
    else failures[#failures+1]=name..': '..tostring(err);print('HOVER BUDGET FAIL '..failures[#failures]) end
end
local function highlighted(lines,unit)
    local n=0
    for _,line in ipairs(lines) do if line.color=='b3e8e8e6' then assert(line.to==unit.x,'wrong highlighted unit');n=n+1 end end
    return n
end
for _,count in ipairs({1,32,33,64,600}) do
    Case('mobile hovered last among '..count,function()
        local w=World(count);local hover=w.group.helpers[count];local lines,checks,queries=w:Render(w.left,hover)
        assert(#lines==math.min(count,32) and highlighted(lines,hover)==1,'hovered valid helper must have a highlighted base line within cap')
        for i=1,#lines-1 do assert(lines[i].to==w.group.helpers[i].x,'other admitted lines retain their order') end
        assert(lines[#lines].to==hover.x,'last slot is reserved only if needed')
        assert(checks<=1 and queries<=34,'no whole-group engine query scan')
    end)
end
for _,index in ipairs({1,16,32}) do
    Case('existing in-budget hover at '..index..' does not reorder the prefix',function()
        local w=World(600);local hover=w.group.helpers[index];local lines=w:Render(w.left,hover)
        assert(#lines==32 and highlighted(lines,hover)==1)
        for i,line in ipairs(lines) do assert(line.to==w.group.helpers[i].x) end
    end)
end
Case('stale guard within admitted prefix does not remain highlighted',function()
    local w=World(64);local hover=w.group.helpers[5];hover.guard=nil
    assert(#w:Render(w.left,hover)==0)
    w.owner.alwaysLinks=true;local lines=w:Render(w.left,hover)
    assert(#lines==32 and highlighted(lines,hover)==0)
end)
Case('unreadable hovered guard is not an ownership receipt',function()
    local w=World(64);local hover=w.group.helpers[64];hover.GetGuardedEntity=function() error('stale handle') end
    assert(#w:Render(w.left,hover)==0)
end)
Case('hovering group target keeps first 32 and neutral mobile lines',function()
    local w=World(64);local lines,checks=w:Render(w.left,w.target);assert(#lines==32 and checks==0)
    for i,line in ipairs(lines) do assert(line.to==w.group.helpers[i].x and line.color=='66e8e8e6') end
end)
for _,change in ipairs({'guard','dead','army','recycled ID','missing position'}) do
    Case('stale helper '..change..' cannot claim reserved slot',function()
        local w=World(64);local hover=w.group.helpers[64]
        if change=='guard' then hover.guard=nil
        elseif change=='dead' then hover.dead=true
        elseif change=='army' then hover.army=2
        elseif change=='recycled ID' then hover=w.Unit(hover.id,hover.x+1000);hover.guard=w.target
        elseif change=='missing position' then hover.missing=true end
        local lines=w:Render(w.left,hover)
        if change=='missing position' then assert(#lines==32 and highlighted(lines,hover)==0)
        else assert(#lines==0,'stale rollover is not the observed live helper') end
        w.owner.alwaysLinks=true;lines=w:Render(w.left,hover);assert(#lines==32 and highlighted(lines,hover)==0,'combined mode keeps normal sampled links but does not highlight stale helper')
    end)
end
Case('combined modes reserve left hover once; other view remains ordinary',function()
    local w=World(64);w.owner.alwaysLinks=true;local hover=w.group.helpers[64]
    local lines=w:Render(w.left,hover);assert(#lines==32 and highlighted(lines,hover)==1)
    local other,checks=w:Render(w.right,hover);assert(#other==32 and checks==0 and highlighted(other,hover)==0)
    for i,line in ipairs(other) do assert(line.to==w.group.helpers[i].x) end
    w.owner.hoverLinks=false;local always=w:Render(w.left,hover);assert(#always==32 and highlighted(always,hover)==0,'always-only mobile style remains neutral')
end)
Case('actual structure route reserves one base line and keeps highlight plus pulse policy',function()
    local w=World(64,true);local hover=w.group.helpers[64]
    local lines=w:Render(w.left,hover);local state=w.left.shape.structures
    assert(state.previous==32 and #state.lines==32,'32 base lines, native pulse accent may add strokes')
    local found=0
    for i,item in ipairs(state.lines) do
        if item.highlighted then found=found+1;assert(item.hx==hover.x and item.focused)
        elseif i<32 then assert(item.hx==w.group.helpers[i].x) end
    end
    assert(found==1 and #lines>=32,'hovered structure is emphasized within existing base budget')
end)
print('HOVER BUDGET GROUPS',passed,#failures)
assert(#failures==0,table.concat(failures,'; '))
