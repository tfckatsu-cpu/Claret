-- Real Runtime, Director and worldview hook. The native stock 3841
-- CreateMainWorldView split/unsplit route is represented by a distinct primary
-- camera and MAUI view that inherit the last saved pose. No native game.
local world=assert(loadfile('Tests/caster-current-native-helper.lua','t'))()
local good,failed=0,{}
local function scenario(name,f)
    local ok,err=pcall(f)
    if ok then good=good+1;print('CAMERA OWNER PASS '..name)
    else failed[#failed+1]=name..': '..tostring(err);print('CAMERA OWNER FAIL '..failed[#failed]) end
end
local function route(w)
    local d=w.r.GetDirector()
    assert(d.Capture('move','origin'))
    w.camera.pose={Focus={x=500,y=0,z=300},Heading=.25,Pitch=.9,Zoom=170}
    assert(d.Capture('move','target'))
    return d
end
scenario('continuous route cancels on primary replacement, can restart on new camera',function()
    local w=world({auto=true,autoHide=true})
    local d=route(w)
    assert(d.Play('move',false));w:tick(3)
    assert(d.IsActive() and w.cursor.hidden)
    local old=w:replaceWorldView()
    local retired=old.snaps or 0
    local actual=w.camera.pose
    w:tick(75)
    assert(not d.IsActive() and old.snaps==retired and w.camera.pose==actual and not w.cursor.hidden,
        'stop stale writes, preserve stock replacement pose, and release owned cursor')
    assert(d.Play('move',false));w:tick(60)
    assert(w.camera.pose.Focus.x==500 and w.camera.pose.Zoom==170,'new Play targets the new primary camera')
    w:teardown()
end)
scenario('parked stepped route stops on replacement before Next',function()
    local w=world({auto=true,autoHide=true})
    local d=route(w);d.ToggleSteps()
    assert(d.Play('move',false) and d.IsWaiting())
    local old=w:replaceWorldView()
    local before=old.snaps or 0
    assert(not d.IsActive() and not d.Next() and not w.cursor.hidden)
    w:tick(75)
    assert((old.snaps or 0)==before,'parked route has no stale Next write')
    w:teardown()
end)
scenario('same primary view is not a transition',function()
    local w=world();local d=route(w)
    assert(d.Play('move',false));w:tick(3)
    local old=w:replaceWorldView(true)
    assert(w.camera==old and d.IsActive())
    w:tick(60)
    assert(w.camera.pose.Focus.x==500 and w.camera.pose.Zoom==170)
    w:teardown()
end)
scenario('point flight retires without changing old or new rotation',function()
    local w=world();local d=w.r.GetDirector()
    assert(d.FlyTo({550,0,320}));w:tick(3)
    local old=w:replaceWorldView()
    local before=old.snaps or 0
    local actual=w.camera.pose
    w:tick(75)
    assert(not d.IsActive() and old.snaps==before and not old.reverts and w.camera.pose==actual,
        'do not revert rotation on the retired native camera')
    assert(not d.ZoomFlight(1,'standard'),'native wheel resumes')
    w:teardown()
end)
scenario('Caster releases its card/temporary layout on primary replacement',function()
    local w=world();w.r.RememberStarts(w.spawns);assert(w.r.RunDrawer('caster'))
    assert(w.r.RunDrawer('move_next'))
    w:untilTrue(function() return #w.visits==1 end,'first player')
    local old=w:replaceWorldView()
    local before=old.snaps
    w:tick(20)
    assert(not w.r.IsCasterPresenting() and w.destroy.Create==1 and #w.boards==0
        and not w.cursor.hidden and w.icons==0 and not w.r.GetState() and old.snaps==before,
        'cancel rather than complete presentation; leave no owned card or HUD')
    w:teardown()
end)
print('CAMERA OWNER GROUPS',good,#failed)
assert(#failed==0,table.concat(failed,'; '))
