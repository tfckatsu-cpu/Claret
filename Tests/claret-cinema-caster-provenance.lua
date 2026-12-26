-- Browser/game-free replay fixture. Independent input schedules; observations are made
-- on actual camera/HUD/owner and board projection adapters, not private caster fields.
local world=assert(loadfile('Tests/caster-current-native-helper.lua','t'))()
local good,fail=0,{}
local function scenario(name,f)
    local ok,reason=pcall(f);if not ok then fail[#fail+1]=name..': '..tostring(reason);print('CAST FAIL '..fail[#fail]) else good=good+1;print('CAST PASS '..name) end
end
local function nextCard(w,i)
    assert(w.r.RunDrawer('move_next'))
    w:untilTrue(function() return #w.visits==i end,'player '..i)
end
local function board(w)
    assert(w.r.RunDrawer('move_next'));w:untilTrue(function() return #w.boards==1 and w.r.GetDirector().IsWaiting() end,'rendered final matchup enters the wait state')
end
local function full(w)
    for i=1,4 do nextCard(w,i) end;board(w)
end
local function finish(w)
    assert(w.r.RunDrawer('move_next'));w:untilTrue(function() return not w.r.IsCasterPresenting() end,'presentation teardown')
end
local function projectContains(w,xy)
    for _,p in ipairs(w.projected) do if p.phase=='Matchup' and p.x==xy[1] and p.z==xy[3] then return true end end
    return false
end
local function passed(r) local good,why=r.RunDrawer('caster');assert(good,why) end
scenario('ordinary player, role transition and current observer admission',function()
    local ordinary=world({replay=false});local ok,why=ordinary.r.RunDrawer('caster')
    assert(not ok and why=='cinema.caster_replay' and not ordinary.r.CanCast());ordinary.observer=true
    assert(not ordinary.r.CanCast(),'ordinary player cannot become eligible by entering observer later');ordinary:teardown()
    local obs=world({replay=false,observer=true})
    assert(obs.r.CanCast());obs.r.RememberStarts(obs.spawns);passed(obs.r);assert(obs.r.IsCasterPresenting())
    obs.r.RunDrawer('motion_stop');obs.observer=false;assert(not obs.r.CanCast());obs:teardown()
end)
scenario('ordered manual tour, zoom, official labels, stationary board, and exact cleanup',function()
    local w=world();local owner,pane=w:mountDrawer()
    w.r.RememberStarts(w.spawns);passed(w.r);assert(w.r.IsCasterPresenting() and w.icons==1 and not w.bars and w.cursor.hidden and w.game.gameUIHidden)
    w:tick(12);assert(#w.visits==0,'arm does not visit a player until Next')
    full(w)
    assert(table.concat(w.visits,',')=='1,3,4,2','each valid player in expected order for this asymmetric map')
    local roster=table.concat(w.boards[1],',');for _,name in ipairs({'Ana','Bela','Cip','Dax'}) do assert(roster:find(name,1,true)) end
    for _,p in pairs(w.spawns) do assert(projectContains(w,p),'each official start reaches the actual map-label projection') end
    local f=w.camera.pose;assert(f.Focus.x==384 and f.Focus.z==224 and math.abs(math.deg(f.Pitch)-82)<.001 and math.abs(f.Zoom-w.maxZoom)<.001)
    w:tick(15);assert(w.r.IsCasterPresenting() and #w.boards==1,'board stays until explicitly dismissed')
    finish(w);assert(pane:IsHidden() and not owner:IsHidden(),'show the edge, fold the opened drawer on completion')
    assert(w.destroy.Create==4 and w.destroy.Matchup==1 and w.icons==0 and w.bars and not w.game.gameUIHidden and not w.cursor.hidden
        and not w.r.GetState(),'clear all personal/VS cards, restore owned cursor and icons and prior keymap')
    assert(#w.warnings==0,table.concat(w.warnings,'; '));for _,c in ipairs(w.commands) do assert(c~='cam_Free','normal-icon presentation must not switch engine Free Camera') end
    owner:Destroy();assert(owner.nativeDisposed,'actual Drawer cleanup chains the original Group destructor');w:teardown()
end)
scenario('cancel keeps a preexisting Cinema layout and foreign-hidden HUD',function()
    local w=world({auto=true,hidden=true,icons=1});assert(w.r.GetState())
    w.r.RememberStarts(w.spawns);passed(w.r);nextCard(w,1)
    assert(w.r.RunDrawer('motion_stop'));w:tick(12)
    assert(not w.r.IsCasterPresenting() and w.r.GetState() and w.game.gameUIHidden and w.icons==1 and #w.boards==0
        and w.destroy.Create==1 and not w.cursor.hidden and w.bars,'cancel releases exactly what Caster owned, no spurious finale')
    w:teardown()
end)
scenario('completed partial tour keeps unlocated players in the board without inventing a position',function()
    local w=world();w.r.RememberStarts({ARMY_1=w.spawns.ARMY_1});passed(w.r)
    w:untilTrue(function() return w.r.GetDirector().IsWaiting() end,'survey finishes with one valid position')
    nextCard(w,1);board(w);assert(#w.boards[1]==4 and #w.visits==1 and w.visits[1]==1)
    assert(projectContains(w,w.spawns.ARMY_1));for i=2,4 do assert(not projectContains(w,w.spawns['ARMY_'..i])) end
    local reported=false;for _,e in ipairs(w.events) do if e.kind=='action' and e.ok==true and e.why==nil then reported=true end end
    assert(reported,'bounded survey reports usable partial success to the actual Runtime subscription')
    finish(w);w:teardown()
end)
scenario('no usable participant gets a precise failure; canceling a pending lookup stays canceled',function()
    local w=world();passed(w.r);w:tick(40);local failure=0
    for _,e in ipairs(w.events) do if e.kind=='action' and not e.ok and e.why=='cinema.caster_no_commanders' then failure=failure+1 end end
    assert(failure==1 and not w.r.IsCasterPresenting() and #w.visits==0 and #w.boards==0,'one explicit failure, no fake tour')
    passed(w.r);w:tick(2);assert(w.r.RunDrawer('motion_stop'));local events=#w.events
    w.r.RememberStarts(w.spawns);w:tick(40)
    for i=events+1,#w.events do assert(w.events[i].kind=='bindings','cancel may notify UI that an in-flight lookup ended; must not start a tour') end
    assert(not w.r.IsCasterPresenting() and #w.visits==0 and #w.boards==0,'late data must not resurrect a canceled arm');w:teardown()
end)
scenario('official coordinates outrank current commanders; turning off optional labels leaves board intact',function()
    for _,wantLabels in ipairs({true,false}) do
        local w=world({labels=wantLabels});local moved={609,0,243}
        w:commander(4,98765,moved);w.r.RememberStarts(w.spawns);passed(w.r);full(w)
        assert(#w.boards[1]==4 and not projectContains(w,moved),'current unit must not override official start')
        assert(projectContains(w,w.spawns.ARMY_4)==wantLabels,'only enabled verified labels reach the map')
        finish(w);w:teardown()
    end
end)
scenario('map-edge shot with partial terrain data stays bounded; illegal coordinates do not create visits',function()
    local w=world({terrain=function(x,z) if x>450 then return 48 end end,water=function() return nil end})
    local near={2,0,3};w.r.RememberStarts({ARMY_1=near,ARMY_2={-5,0,200},ARMY_3={math.huge,0,120}});passed(w.r)
    w:untilTrue(function() return w.r.GetDirector().IsWaiting() end,'survey finishes despite invalid coordinates')
    nextCard(w,1);local p=w.camera.pose;assert(p.Zoom>=30 and p.Zoom<=w.maxZoom and math.deg(p.Pitch)>75,'edge camera is bounded and steep, not a native terrain-collision guarantee')
    board(w);assert(#w.visits==1 and w.visits[1]==1 and #w.boards[1]==4 and projectContains(w,near))
    assert(w.camera.minFocusX>=0 and w.camera.minFocusZ>=0 and w.camera.maxFocusX<=768 and w.camera.maxFocusZ<=448,'no off-map focus command')
    finish(w);w:teardown()
end)
scenario('a hidden assignment is not promoted by a late public-looking table',function()
    local w=world();w.map.Options.TeamSpawn='random';w.r.RememberStarts(w.spawns);passed(w.r);w:tick(40)
    assert(not w.r.IsCasterPresenting() and #w.visits==0 and #w.boards==0,'unrevealed spawn mode must not consume untrusted marker assignments')
    w:teardown()
end)
scenario('late fully official reveal repairs the same in-progress arm',function()
    local w=world();passed(w.r);w:tick(3);assert(w.r.IsCasterPresenting())
    w.r.RememberStarts(w.spawns);w:tick(40)
    local ok=w.r.GetDirector().IsWaiting()
    if not ok then local reason;for _,e in ipairs(w.events) do if e.kind=='action' then reason=e.why end end
        print('CAST WITNESS late',tostring(reason),#w.visits,not not w.r.IsCasterPresenting());passed(w.r)
        assert(w.r.GetDirector().IsWaiting(),'identical data works on immediate re-arm') end
    w.r.RunDrawer('motion_stop');w:teardown()
    assert(ok,'the existing arm must consume official starts instead of requiring a second arm')
end)
scenario('current commander is not an authoritative historical spawn label',function()
    local w=world();local starts={ARMY_1=w.spawns.ARMY_1,ARMY_2=w.spawns.ARMY_2,ARMY_3=w.spawns.ARMY_3}
    local later={610,0,242};w:commander(4,98765,later);w.r.RememberStarts(starts);passed(w.r)
    full(w);assert(#w.visits==4 and projectContains(w,w.spawns.ARMY_1),'current position may support an individual visiting shot; confirmed starts still label normally')
    local wrong=projectContains(w,later);print('CAST WITNESS later_position_as_spawn',tostring(wrong))
    assert(table.concat(w.logs,'|'):find('VS pairing: unpaired',1,true),
        'unknown starts do not enter geometric pairing or a mirrored fallback')
    finish(w);w:teardown();assert(not wrong,'do not mark a moving commander location as a confirmed start in final overview')
end)
scenario('manual wheel during a player or in the last leg does not crop the full-map board',function()
    local outcomes={}
    for _,when in ipairs({'player','final_leg'}) do
        local w=world();w.r.RememberStarts(w.spawns);passed(w.r);nextCard(w,1)
        if when=='player' then
            local before=w.camera.pose.Zoom
            assert(w.r.CameraWheel({WheelRotation=480,WheelDelta=120}));w:tick(14)
            assert(w.camera.pose.Zoom<before,'manual zoom actually affected the visit')
        end
        for i=2,4 do nextCard(w,i) end
        if when=='final_leg' then
            assert(w.r.RunDrawer('move_next'));w:tick(1)
            assert(w.r.CameraWheel({WheelRotation=480,WheelDelta=120}),'consume wheel in final leg')
            w:untilTrue(function() local p=w.camera.pose;return math.abs(p.Focus.x-384)<.000001 and math.abs(p.Focus.z-224)<.000001 end,'last camera sample before board')
            assert(#w.boards==0 and w.r.CameraWheel({WheelRotation=-120,WheelDelta=120}),'pre-projection wheel cannot move the map')
            w:untilTrue(function() return #w.boards==1 and w.r.GetDirector().IsWaiting() end,'board after final-frame gesture')
        else board(w) end
        local final=w.camera.pose;outcomes[#outcomes+1]=math.abs(final.Zoom-w.maxZoom)<.001
        print('CAST WITNESS wheel_then_final',when,final.Focus.x,final.Focus.z,final.Zoom,w.maxZoom)
        assert(final.Focus.x==384 and final.Focus.z==224,'center should not drift');finish(w);w:teardown()
    end
    assert(outcomes[1] and outcomes[2],'restore full map at the board regardless of timing of the earlier wheel adjustment')
end)
scenario('departing for final overview retains the last displayed manual zoom until departure',function()
    for _,animate in ipairs({true,false}) do
        local w=world({animate=animate})
        w.r.RememberStarts(w.spawns);passed(w.r)
        for i=1,4 do nextCard(w,i) end
        assert(w.r.CameraWheel({WheelRotation=480,WheelDelta=120}));w:tick(8)
        local last=w.camera.pose.Zoom
        assert(last<w.maxZoom)
        assert(w.r.RunDrawer('move_next'));w:tick(1)
        if animate then
            assert(math.abs(w.camera.pose.Zoom-last)<.001,'card fade must not change camera zoom')
        end
        w:untilTrue(function() return w.destroy.Create==4 end,'outgoing player card removed')
        assert(math.abs(w.camera.pose.Zoom-last)<1,'first flight sample must not jump to the unadjusted player zoom')
        w:untilTrue(function() return #w.boards==1 and w.r.GetDirector().IsWaiting() end,'overview after last visit')
        assert(math.abs(w.camera.pose.Zoom-w.maxZoom)<.001)
        assert(w.r.CameraWheel({WheelRotation=120,WheelDelta=120}),'consume wheel while board is parked')
        finish(w)
        assert(not w.r.CameraWheel({WheelRotation=120,WheelDelta=120}),'native zoom resumes after dismissal')
        w:teardown()
    end
end)
scenario('partial late reveal merges valid positions and supersedes a current ACU',function()
    local w=world()
    local moved={610,0,242};w:commander(4,98765,moved)
    passed(w.r);w:tick(3)
    w.r.RememberStarts({ARMY_1=w.spawns.ARMY_1,ARMY_4=w.spawns.ARMY_4})
    w:tick(1)
    w.r.RememberStarts({ARMY_1={-5,0,35},ARMY_2=w.spawns.ARMY_2,ARMY_4='invalid'})
    w.r.RememberStarts({ARMY_3=w.spawns.ARMY_3})
    w:untilTrue(function() return w.r.GetDirector().IsWaiting() end,'merged official reveals finish same survey')
    full(w)
    assert(#w.visits==4 and #w.boards[1]==4)
    for _,p in pairs(w.spawns) do assert(projectContains(w,p),'every valid revealed start survives partial callbacks') end
    assert(not projectContains(w,moved),'late official reveal replaces the fallback commander position')
    finish(w);w:teardown()
end)
scenario('force reset during a survey performs actual reset and releases its generation once',function()
    local w=world();local resets=0
    function w.camera:Reset() resets=resets+1 end
    local function render()
        for i=#w.commands,1,-1 do
            local state=w.commands[i]:match('^ren_UI (.*)$')
            if state then return state end
        end
    end
    assert(w.r.Toggle() and w.r.RunDrawer('hud'))
    assert(render()=='false' and w.cursor.hidden)
    passed(w.r);w:tick(2)
    assert(w.r.IsCasterPresenting())
    assert(w.r.RunDrawer('force_reset'))
    assert(not w.r.IsCasterPresenting() and w.r.GetState() and resets==1
        and render()=='true' and not w.cursor.hidden,'one Reset cancels search, restores manual HUD and cursor, and resets the camera')
    w.r.RememberStarts(w.spawns)
    passed(w.r);w:tick(40)
    assert(w.r.IsCasterPresenting() and w.r.GetDirector().IsWaiting()
        and resets==1 and #w.visits==0,'retired survey callback must not disturb new presentation')
    w.r.RunDrawer('motion_stop');w:teardown()
end)
print('CAST GROUPS',good,#fail);assert(#fail==0,table.concat(fail,'; '))
