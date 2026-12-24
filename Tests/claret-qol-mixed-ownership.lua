-- Real mixed-assist hook, synthetic command/selection callbacks (not engine order execution).
table.getn = function(t) return #t end
local function run(name, check)
    local w = { orders={}, guards=0, selects=0, writes={}, pending={}, ignore=false, army=1, active=true }
    local function unit(id, tech, can)
        return { GetEntityId=function() return id end, GetArmy=function() return 1 end,
            IsDead=function() return false end, IsInCategory=function(_, tag)
                return tag=='ENGINEER' or tag=='TECH'..tech end, can=can }
    end
    w.junior=unit(1,1,{low=true}); w.senior=unit(2,3,{low=true,high=true,other=true})
    w.foreign=unit(3,2,{low=true}); w.original={w.junior,w.senior}; w.selection=w.original
    w.mode={false,false}
    local hook
    local env=setmetatable({
        WARN=function() end, __blueprints={low={CategoriesHash={STRUCTURE=true}},
            high={CategoriesHash={STRUCTURE=true}},other={CategoriesHash={STRUCTURE=true}}},
        GetFocusArmy=function() return w.army end, GetSelectedUnits=function() return w.selection end,
        GetActiveBuildTemplate=function() return w.template end,
        GetUnitCommandData=function(units) return nil,nil,units[1].can end,
        EntityCategoryContains=function(can,bp) return can[bp] end,
        SelectUnits=function(units)
            w.selects=w.selects+1; table.insert(w.writes,units); w.selection=units
            if w.onSelect then w.onSelect(units) end
        end,
        SimCallback=function(data,pass)
            assert(pass and data.Func=='SelectHighestEngineerAndAssist' and data.Args.TargetId==2)
            assert(#w.selection==1 and w.selection[1]==w.junior,'only junior selected for Guard')
            w.guards=w.guards+1; if w.onGuard then w.onGuard() end
        end,
        ForkThread=function(callback)
            local co=coroutine.create(callback); local ok,frame=coroutine.resume(co)
            assert(ok and frame==1); table.insert(w.pending,co)
        end, WaitFrames=coroutine.yield,
        import=function(path)
            if path=='/lua/ui/game/commandmode.lua' then return {GetCommandMode=function() return w.mode end} end
            assert(path=='/lua/ui/game/gamemain.lua')
            return {SetIgnoreSelection=function(value)
                w.ignore=value; if value and w.onAcquire then w.onAcquire() end
            end}
        end,
    },{__index=_G})
    env._G=env
    assert(loadfile('../mods/ClaretQoL/modules/MixedEngineerAssist.lua','t',env))()
    w.invalidate=env.Install({Core={Hook=function(_,_,cb) hook=cb end}},function() return w.active end)
    w.issue=hook(function(c)
        table.insert(w.orders,c.CommandType)
        if w.onStock then w.onStock(c) end
        return 'forwarded'
    end)
    function w:order(bp,kind,clear)
        return self.issue({CommandType=kind or 'BuildMobile',Blueprint=bp,Units=self.original,
            Target={Type='Position'},Clear=clear or false})
    end
    function w:open()
        self.mode={'build',{name='low'}}
        self.template={2,2,{'low',0,0,0},{'high',0,1,1}}
    end
    function w:frame()
        local pending=self.pending;self.pending={}
        for _,co in ipairs(pending) do
            local ok,err=coroutine.resume(co);assert(ok,tostring(err));assert(coroutine.status(co)=='dead')
        end
    end
    local ok,err=pcall(check,w)
    if not ok then return name..': '..tostring(err) end
    assert(not w.ignore,'left selection suppressed: '..name)
end
local cases={
    {'ordinary single',function(w)
        assert(w:order('high')=='forwarded' and w.guards==1 and w.selection==w.original and w.selects==2)
    end},
    {'ordinary-only partial template',function(w)
        w:open();w:order('low');w:order('low');w:frame()
        assert(w.guards==0 and w.selects==0 and #w.orders==2,'do not replace order for unissued high blueprint')
    end},
    {'only advanced member',function(w)
        w:open();w:order('high');w:frame();assert(w.guards==1 and #w.orders==1 and w.selection==w.original)
    end},
    {'matching members and terminal None',function(w)
        w:open();w.onStock=function(c) if c.Clear then w.mode={false,false};w.template=nil end end
        w:order('low',nil,true);w:order('high');w:order(nil,'None');w:frame()
        assert(w.guards==1 and w.selection==w.original and #w.orders==3)
    end},
    {'newer non-template order',function(w)
        w.onStock=function(c) if c.CommandType=='BuildMobile' then w:order(nil,'Move') end end
        w:order('high');assert(w.guards==0 and w.selects==0 and #w.orders==2,'stale Guard after nested Move')
    end},
    {'meaningful order without a readable roster',function(w)
        w.onStock=function(c) if c.CommandType=='BuildMobile' then w.issue({CommandType='Move'}) end end
        w:order('high');assert(w.guards==0 and w.selects==0 and #w.orders==2)
    end},
    {'empty-order recipients retire pending template',function(w)
        w:open();w:order('high');w.issue({CommandType='Patrol',Units={}});w:frame()
        assert(w.guards==0 and w.selects==0 and #w.orders==2)
    end},
    {'terminal None during single',function(w)
        w.onStock=function(c) if c.CommandType=='BuildMobile' then w:order(nil,'None') end end
        w:order('high');assert(w.guards==1 and #w.orders==2)
    end},
    {'selection claimed in simulated Guard',function(w)
        w.onGuard=function() w.selection={w.foreign} end
        w:order('high');assert(w.guards==1 and w.selects==1 and w.selection[1]==w.foreign,'do not overwrite replacement')
    end},
    {'explicitly empty selection after Guard',function(w)
        w.onGuard=function() w.selection={} end;w:order('high')
        assert(w.guards==1 and w.selects==1 and #w.selection==0,'do not undo a later empty selection')
    end},
    {'foreign selection during temporary select',function(w)
        w.onSelect=function(units) if units[1]==w.junior and not units[2] then w.selection={w.foreign} end end
        w:order('high');assert(w.guards==0 and w.selects==1 and w.selection[1]==w.foreign,'neither dispatch nor overwrite')
    end},
    {'empty selection during temporary select',function(w)
        w.onSelect=function(units) if not units[2] then w.selection={} end end
        w:order('high');assert(w.guards==0 and w.selects==1 and #w.selection==0,'empty cannot prove temporary ownership')
    end},
    {'focus changed during Guard',function(w)
        w.onGuard=function() w.army=2;w.selection={w.foreign} end
        w:order('high');assert(w.guards==1 and w.selects==1 and w.selection[1]==w.foreign)
    end},
    {'selection changed in suppression',function(w)
        w.onAcquire=function() w.selection={w.foreign} end;w:order('high')
        assert(w.guards==0 and w.selects==0 and w.selection[1]==w.foreign,'suppress does not confer ownership')
    end},
    {'nested command while selecting helpers',function(w)
        w.onSelect=function(units) if not units[2] then w:order(nil,'Patrol') end end
        w:order('high');assert(w.guards==0 and w.selection==w.original,'queued Patrol retires pending assist')
    end},
    {'stopped generation during original',function(w)
        w.onStock=function() w.invalidate() end;w:order('high')
        assert(w.guards==0 and w.selects==0,'teardown retires even an immediate action')
    end},
    {'forwarded errors cancel pending group',function(w)
        w:open();w:order('high')
        w.onStock=function() error('stock issue failed') end
        local ok,reason=pcall(w.order,w,'low');assert(not ok and tostring(reason):find('stock issue failed',1,true))
        w:frame();assert(w.guards==0 and #w.orders==2,'do not act on a failed group')
    end},
    {'mutated callback not admitted',function(w)
        w:open();w.onStock=function(c)c.Blueprint='other' end
        w:order('high');w:frame();assert(w.guards==0 and w.selects==0)
    end},
}
local failed={}
for _,test in ipairs(cases) do local reason=run(test[1],test[2]);if reason then table.insert(failed,reason) end end
print('Mixed-assist ownership cases: '..(#cases-#failed)..'/'..#cases)
assert(#failed==0,table.concat(failed,'; '))
