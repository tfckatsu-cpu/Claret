-- Real Runtime scheduler + Director on a controlled UI clock. WaitSeconds
-- in the adapter uses the initial frame cadence, matching the prior timing
-- counterexample; this is not a game performance benchmark.
local world=assert(loadfile('Tests/caster-current-native-helper.lua','t'))()
local good,failed=0,{}
local function scenario(name,f)
    local ok,err=pcall(f)
    if ok then good=good+1;print('PREVIEW TIME PASS '..name)
    else failed[#failed+1]=name..': '..tostring(err);print('PREVIEW TIME FAIL '..failed[#failed]) end
end
scenario('spin ends at UI deadline even when frames slow down',function()
    local w=world();local d=w.r.GetDirector()
    local before=w.camera.pose
    assert(d.Play('spin',true))
    w.camera.pose={Focus={x=400,y=0,z=250},Heading=.5,Pitch=.9,Zoom=105}
    w:tick(8,.125) -- one second
    w:tick(15,.25) -- total 4.75
    assert(d.IsActive() and w.camera.spin[1]~=0,'not before deadline')
    w:tick(1,.25)
    assert(not d.IsActive() and w.camera.spin[1]==0 and w.camera.pose==before,'restore at five UI seconds')
    w:teardown()
end)
scenario('spin does not end early when frames speed up',function()
    local w=world();local d=w.r.GetDirector()
    local before=w.camera.pose
    assert(d.Play('spin',true))
    w:tick(60,.0625);assert(d.IsActive(),'more frames do not shorten preview')
    w:tick(20,.0625);assert(not d.IsActive() and w.camera.pose==before)
    w:teardown()
end)
scenario('pan preview deadline uses its existing duration and returns once',function()
    local w=world();local d=w.r.GetDirector()
    local before=w.camera.pose
    assert(d.Play('pan',true))
    local duration=w.camera.move[4]
    w.camera.pose={Focus={x=401,y=0,z=250},Heading=.5,Pitch=.9,Zoom=105}
    w:tick(duration*2-1,.5);assert(d.IsActive())
    w:tick(1,.5);assert(not d.IsActive() and w.camera.pose==before and w.camera.restores==1)
    w:tick(30,.5);assert(w.camera.restores==1)
    w:teardown()
end)
scenario('retired preview scheduler exits on the next frame',function()
    local w=world();local d=w.r.GetDirector()
    assert(d.Play('spin',true))
    local timer=w.threads[#w.threads]
    assert(timer and not timer.dead)
    assert(d.Stop());w:tick(1,.125)
    assert(timer.dead,'retired timer does not continue waiting for its old deadline')
    w:teardown()
end)
scenario('cancelled preview never restores replacement movement',function()
    local w=world();local d=w.r.GetDirector()
    assert(d.Play('spin',true));w:tick(8,.125)
    assert(d.Stop() and d.Play('spin',false))
    local spins,restores=w.camera.spins,w.camera.restores
    w:tick(60,.25)
    assert(d.IsActive() and w.camera.spins==spins and w.camera.restores==restores)
    w:teardown()
end)
print('PREVIEW TIME GROUPS',good,#failed)
assert(#failed==0,table.concat(failed,'; '))
