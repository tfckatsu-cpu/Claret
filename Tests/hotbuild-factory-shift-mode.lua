-- Real factory adapter and modeled FAF 3841 commandmode clear/restore/beat
-- contract. Command notification is supplied by the fixture, not a game.
table.getn=table.getn or function(t)return #t end
local function run(subset,template,order,signal,when,prior)
    local mode, data, cached, cachedData = 'order',{name=order}
    local originalMode, originalData=mode,data
    local issued, held, ignore=prior==true,true,false
    local refreshes,writes,caches,restores=0,0,0,0
    local native={
        CacheAndClearCommandMode=function() caches=caches+1;cached,cachedData=mode,data;mode,data=false,false end,
        RestoreCommandMode=function(ignorePrevious)
            restores=restores+1
            if cached and cachedData then
                if ignorePrevious then issued=false end
                mode,data=cached,cachedData
            end
        end,
    }
    local function beat()
        if issued and not held and not ignore then mode,data,issued=false,false,false end
    end
    local function factory(available)
        return {IsDead=function()return false end,IsInCategory=function(_,tag)return tag=='FACTORY' or tag=='LAND' end,
            GetBlueprint=function()return {General={FactionName='UEF'}} end,available=available}
    end
    local capable=factory({'unit'}); local original={capable}
    if subset then original[2]=factory({'different'}) end
    local selected=original
    local rec={kind='LAND',id='unit',faction='UEF',tech='T1'}
    local tpl={kind='LAND',id='template',faction='UEF',tech='T1',unitTemplate=true,queueData={{'unit',3,false}}}
    local root=setmetatable({
        GetSelectedUnits=function()return selected end,GetFocusArmy=function()return 1 end,
        GetUnitCommandData=function(units)return {},{},units[1].available end,
        EntityCategoryGetUnitList=function(category)return category end,
        SelectUnits=function(units)assert(ignore);selected=units end,
        IssueBlueprintCommand=function(kind,id,count)
            if when=='before' then error('before notification') end
            assert(kind=='UNITCOMMAND_BuildFactory' and id=='unit' and count==(template and 3 or 1))
            assert(#selected==1 and selected[1]==capable,'only eligible factory receives the modeled order')
            writes=writes+1
            if signal then issued=true end -- stock OnCommandIssued(!Clear)
            if when=='after' then error('after notification') end
        end,
        import=function(path)
            if path=='/lua/ui/game/commandmode.lua' then return native end
            if path=='/lua/ui/game/gamemain.lua' then return {SetIgnoreSelection=function(value)ignore=value end} end
            assert(path=='/lua/ui/game/construction.lua')
            return {GetCurrentTechTab=function()return 1 end,RefreshUI=function()refreshes=refreshes+1 end}
        end,
    },{__index=_G})
    assert(loadfile('../mods/ClaretHotbuild/modules/Adapter.lua','t',root))()
    local adapter=root.Create({Get=function(_,id)return id=='unit' and rec or tpl end})
    local ctx=adapter:Context(false);ctx.shiftHeld=true
    local ok,result=pcall(adapter.Build,adapter,template and 'template' or 'unit',ctx)
    assert(ok==(when==nil));if when then assert(tostring(result):find(when,1,true)) else assert(result) end
    assert(selected==original and not ignore and caches==(subset and 1 or 0) and restores==caches)
    assert(writes==(when=='before' and 0 or 1) and refreshes==(when and 0 or 1))
    beat();assert(mode==originalMode and data==originalData,'existing cursor stays active while Shift is held')
    held=false;beat()
    assert((not mode)==(prior==true or signal and when~='before'),
        'only stock issued evidence ends the held cursor on release: subset='..tostring(subset)..'/'..order..'/'..tostring(when))
end
local good,err=0,{}
for _,subset in ipairs({false,true}) do
    for _,template in ipairs({false,true}) do
        for _,order in ipairs({'RULEUCC_Move','RULEUCC_Patrol'}) do
            for _,c in ipairs({{true},{false},{false,'before'},{true,'after'},{false,'before',true}}) do
                local ok,msg=pcall(run,subset,template,order,c[1],c[2],c[3])
                if ok then good=good+1 else err[#err+1]=msg end
            end
        end
    end
end
print('Factory Shift-mode cases: '..good..'/'..(good+#err))
assert(#err==0,table.concat(err,'; '))
