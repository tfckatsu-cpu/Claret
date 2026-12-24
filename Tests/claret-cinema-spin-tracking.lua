-- Real Runtime and Director, studio model of native Spin clearing the target
-- without a tracking event. FAF3841 f643861f tracking.lua:9–18 removes only
-- its own primary-world Tracking mode text on OFF. No native UI render.
local world=assert(loadfile('Tests/caster-current-native-helper.lua','t'))()
local good,failed=0,{}
local function scenario(name,f)
    local ok,err=pcall(f)
    if ok then good=good+1;print('SPIN TRACKING PASS '..name)
    else failed[#failed+1]=name..': '..tostring(err);print('SPIN TRACKING FAIL '..failed[#failed]) end
end
scenario('successful spin start clears stale stock Tracking only',function()
    for _,preview in ipairs({true,false}) do
        local w=world();local d=w.r.GetDirector()
        w:track()
        assert(d.Play('spin',preview))
        assert(not w.camera.trackingTarget and not w.modeText.tracking and w.modeText.build=='Build Mode',
            'camera no longer follows a target; remove only old Tracking indicator')
        assert(w.trackingCalls==1)
        if preview then w:tick(40,.125) else assert(d.Stop()) end
        assert(not w.modeText.tracking and w.modeText.build=='Build Mode','end must not invent a restored tracking target')
        w:teardown()
    end
end)
scenario('failed spin does not claim stock tracking has ended',function()
    local w=world();local d=w.r.GetDirector()
    w:track();w.camera.failSpin=true
    assert(not d.Play('spin',false) and not d.IsActive())
    assert(w.camera.trackingTarget==123 and w.modeText.tracking=='Tracking' and w.trackingCalls==0)
    w:teardown()
end)
scenario('other camera modes do not emit a new explicit Tracking OFF',function()
    local w=world();local d=w.r.GetDirector();w:track()
    assert(d.Play('pan',false) and w.trackingCalls==0)
    assert(d.Stop())
    assert(d.Capture('move','target') and d.Play('move',false) and w.trackingCalls==0)
    w:teardown()
end)
scenario('optional stock indicator failure leaves a stoppable owned spin',function()
    local w=world();local d=w.r.GetDirector();w:track();w.failTracking=true
    assert(d.Play('spin',false) and d.IsActive(),'optional indicator failure is not a camera-start failure')
    assert(w.trackingCalls==1 and #w.warnings>=1)
    assert(d.Stop() and not d.IsActive() and w.camera.spin[1]==0)
    w:teardown()
end)
print('SPIN TRACKING GROUPS',good,#failed)
assert(#failed==0,table.concat(failed,'; '))
