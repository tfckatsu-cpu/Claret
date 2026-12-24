-- Real Cinema Runtime, input overlay, Director and HUD commands. The native
-- map receives a Core menu definition after the manual route has started.
-- No physical keyboard, drawer rendering or engine camera in this fixture.
local world=assert(loadfile('Tests/caster-current-native-helper.lua','t'))()
local good,failed=0,{}
local function scenario(name,f)
    local ok,err=pcall(f)
    if ok then good=good+1 else failed[#failed+1]=name..': '..tostring(err) end
end
local menu={action='UI_Lua import("/mods/ClaretCore/modules/MenuKey.lua").Open()',category='UI'}
local function claim(w,key) w.G.IN_AddKeyMapTable({[key or 'V']=menu}) end
local function visible(w)
    for i=#w.events,1,-1 do
        if w.events[i].kind=='visibility' then return w.events[i].ok end
    end
end
local function route(w,steps,waypoint)
    local d=w.r.GetDirector()
    assert(d.Capture('move','origin'))
    w.camera.pose={Focus={x=500,y=0,z=300},Heading=.25,Pitch=.9,Zoom=170}
    assert(d.Capture('move','target'))
    if waypoint then
        w.camera.pose={Focus={x=200,y=0,z=100},Heading=.25,Pitch=.9,Zoom=60}
        assert(d.CaptureWaypoint())
    end
    if steps then d.ToggleSteps() end
    assert(d.Play('move',false))
    return d
end
for _,hide in ipairs({true,'icons'}) do
    scenario('parked Next claimed, view '..tostring(hide),function()
        local w=world({auto=true,autoHide=hide});local d=route(w,true)
        assert(d.IsWaiting() and w.cursor.hidden and visible(w)==false)
        claim(w)
        local chord,blocked=w.r.GetChord('move_next')
        assert(w.keys.V.action==menu.action and chord=='V' and blocked and w.profileWrites==0,
            'Core owns the chord; Cinema must not rewrite either key preference')
        assert(d.IsWaiting() and visible(w)==true and not w.cursor.hidden and not w.game.gameUIHidden,
            'restore the flight-owned view and drawer without advancing or stopping the parked route')
        w.G.IN_RemoveKeyMapTable({V=true})
        assert(w.keys.V.action:find('move_next',1,true) and not w.cursor.hidden,'do not auto-hide again')
        assert(w.r.RunDrawer('move_next'));w:tick(30)
        assert(not d.IsActive() and w.camera.pose.Focus.x==500 and w.profileWrites==0)
        w:teardown()
    end)
end
scenario('claim while flying toward another step',function()
    local w=world({auto=true,autoHide=true});local d=route(w,true,true)
    assert(w.r.RunDrawer('move_next'));w:tick(1);claim(w)
    assert(w.cursor.hidden and visible(w)==false,'do not disturb a leg that is still in motion')
    w:untilTrue(d.IsWaiting,'second wait')
    assert(visible(w)==true and not w.cursor.hidden and w.keys.V.action==menu.action,
        'the next parked step must be accessible even if the key changed during a leg')
    assert(w.r.RunDrawer('move_next'));w:tick(30);assert(not d.IsActive());w:teardown()
end)
scenario('temporary claim clears before the route parks',function()
    local w=world({auto=true,autoHide=true});local d=route(w,true,true)
    assert(w.r.RunDrawer('move_next'));w:tick(1);claim(w)
    w.G.IN_RemoveKeyMapTable({V=true});w:untilTrue(d.IsWaiting,'second wait')
    assert(w.cursor.hidden and visible(w)==false and w.keys.V.action:find('move_next',1,true))
    w:teardown()
end)
scenario('unrelated chord and final leg retain the planned flight view',function()
    local w=world({auto=true,autoHide=true});local d=route(w,true)
    claim(w,'Q');assert(d.IsWaiting() and w.cursor.hidden and visible(w)==false)
    assert(w.r.RunDrawer('move_next'));w:tick(1);claim(w)
    assert(w.cursor.hidden and visible(w)==false,'last leg has no subsequent wait')
    w:tick(30);assert(not d.IsActive() and not w.cursor.hidden);w:teardown()
end)
scenario('manual hidden view and foreign hidden panels stay owned',function()
    local w=world({auto=true,autoHide=true})
    assert(w.r.RunDrawer('icons'))
    local d=route(w,true);claim(w)
    assert(d.IsWaiting() and visible(w)==false and w.game.gameUIHidden and w.icons==1,
        'return to the manual icons-only view, not a fully visible HUD')
    assert(w.r.RunDrawer('icons') and visible(w)==true);w:teardown()
    w=world({auto=true,autoHide='icons',hidden=true});d=route(w,true);claim(w)
    assert(d.IsWaiting() and w.game.gameUIHidden and not w.cursor.hidden,
        'never show native panels that Cinema did not hide')
    w:teardown()
end)
scenario('continuous path and Caster are not manual step fallback',function()
    local w=world({auto=true,autoHide=true});local d=route(w,false)
    claim(w);assert(d.IsActive() and not d.IsWaiting() and w.cursor.hidden)
    w:tick(30);assert(not d.IsActive());w:teardown()
    w=world();w.r.RememberStarts(w.spawns);assert(w.r.RunDrawer('caster'))
    claim(w)
    assert(w.r.IsCasterPresenting() and w.cursor.hidden and visible(w)==false,
        'never retire an independent Caster presentation via manual route fallback')
    assert(w.r.RunDrawer('motion_stop'));w:teardown()
end)
scenario('explicit new bind remains usable; clearing it exposes the drawer',function()
    local w=world({auto=true,autoHide=true});local d=route(w,true)
    w.G.SavePreferences=function() end -- authorized changes to a synthetic preference only
    assert(w.r.Assign('move_next','J') and w.keys.J.action:find('move_next',1,true) and w.cursor.hidden)
    assert(w.r.Clear('J') and not w.r.GetChord('move_next') and d.IsWaiting()
        and visible(w)==true and not w.cursor.hidden,'only a committed loss of the last usable Next releases the view')
    assert(w.r.RunDrawer('move_next'));w:tick(30);assert(not d.IsActive());assert(w.profileWrites==2);w.r.Unsubscribe(w);w.stop()
end)
scenario('preblocked Next never hides the drawer',function()
    local w=world({auto=true,autoHide=true});claim(w);local d=route(w,true)
    assert(d.IsWaiting() and not w.cursor.hidden and visible(w)~=false)
    assert(w.r.RunDrawer('move_next'));w:tick(30);assert(not d.IsActive());w:teardown()
end)
scenario('mounted Drawer Next stays clickable',function()
    local w=world({auto=true,autoHide=true});local owner,pane=w:mountDrawer()
    local d=route(w,true)
    assert(owner:IsHidden());claim(w);assert(not owner:IsHidden() and not pane:IsHidden())
    local function press(pattern)
        for _,n in ipairs(w.nodes) do
            if type(n.label)=='string' and not n.dead and n.label:match(pattern) and n.parent and n.parent.HandleEvent then
                n.parent:HandleEvent({Type='ButtonPress',Modifiers={Left=true}});return true
            end
        end
    end
    assert(press('^Flight$') and press('^Next') and not d.IsWaiting(),'actual drawer button handler advances')
    w:tick(30);assert(not d.IsActive() and w.keys.V.action==menu.action);w:teardown()
end)
scenario('failed restore is reported and retried without key mutation',function()
    local w=world({auto=true,autoHide=true});local d=route(w,true)
    local native=w.G.ConExecute;local fail=true
    w.G.ConExecute=function(c)
        if c=='ren_UI true' and fail then error('fixture restore unavailable') end
        return native(c)
    end
    claim(w);w:tick(1)
    local warned=false
    for _,e in ipairs(w.events) do
        if e.kind=='action' and e.ok==false and e.why=='cinema.hud_restore_failed' then warned=true end
    end
    assert(warned and visible(w)==false and d.IsWaiting() and w.keys.V.action==menu.action,
        'never claim a failed native restore made the drawer available')
    fail=false;w:tick(1)
    assert(visible(w)==true and not w.cursor.hidden and w.profileWrites==0);w:teardown()
end)
print('CINEMA STEP ACCESS',good,#failed)
assert(#failed==0,table.concat(failed,'; '))
