-- Real Home drawer slider and reset action; the caller-provided stock option
-- models FAF 3841 /lua/options/options.lua:1681–1696. No renderer or FAF profile.
local world=assert(loadfile('Tests/caster-current-native-helper.lua','t'))()
local good,failed=0,{}
local function scenario(name,f)
    local ok,err=pcall(f)
    if ok then good=good+1 else failed[#failed+1]=name..': '..tostring(err) end
end
local function commands(w)
    local out={}
    for _,c in ipairs(w.commands) do if c:find('^ren_ShadowLOD ') then out[#out+1]=c end end
    return out
end
local function shadow(w)
    return w.r.GetDirector().GetVisual('shadowLod')
end
local function control(w)
    local result={}
    for _,n in ipairs(w.nodes) do if n._thumb and n.OnValueChanged and not n.dead then result[#result+1]=n end end
    assert(result[5],'actual shadow distance slider must be mounted')
    return result[5]
end
local function reset(w)
    for _,n in ipairs(w.nodes) do
        if n.label=='Restore Cinema visual defaults' and n.parent and n.parent.HandleEvent and not n.dead then
            n.parent:HandleEvent({Type='ButtonPress',Modifiers={Left=true}});return true
        end
    end
end
for _,sample in ipairs({{200,200},{260,260},{340,340},{440,440},{nil,260},{'bad',260},{180,260},{460,260},{270,260}}) do
    scenario('stock option '..tostring(sample[1]),function()
        local w=world({shadowDistance=sample[1]});w:mountDrawer()
        assert(shadow(w)==sample[2] and control(w):GetValue()==(sample[2]-100)/10,
            'Home reads saved stock distance or stock default; thumb and text agree')
        assert(#commands(w)==0 and w.profileWrites==0,'open is read-only')
        assert(w.r.GetDirector().ResetVisual() and #commands(w)==0,'untouched reset is read-only')
        w:teardown()
    end)
end
scenario('untouched FOV and shadow size are independent of distance',function()
    local w=world({shadowDistance=440});w:mountDrawer();local d=w.r.GetDirector()
    assert(d.GetVisual('nearFov')==80 and d.GetVisual('shadowSize')==1024 and #commands(w)==0)
    local fov=w.G.import('/mods/ClaretCinema/modules/Director.lua').Visual[1]
    assert(d.SetVisual(fov,65) and d.ResetVisual() and w.commands[#w.commands]=='cam_NearFOV 80' and #commands(w)==0)
    w:teardown()
end)
scenario('stock option can change before a Cinema edit',function()
    local w=world({shadowDistance=200});w:mountDrawer();w.cfg.shadowDistance=400
    assert(shadow(w)==400 and #commands(w)==0 and w.profileWrites==0);w:teardown()
end)
scenario('unavailable stock read does not block or write',function()
    local w=world({shadowFault=true});w:mountDrawer()
    assert(shadow(w)==260 and #commands(w)==0);w:teardown()
end)
scenario('local adjustment and reset affect only owned shadow distance',function()
    local w=world({shadowDistance=440});w:mountDrawer()
    local slider=control(w);local before=#w.commands
    slider:OnValueChanged(50) -- existing wider Cinema range: 100 + 50*10 = 600
    assert(shadow(w)==600 and #w.commands==before+1 and w.commands[#w.commands]=='ren_ShadowLOD 600')
    assert(reset(w) and #w.commands==before+2 and w.commands[#w.commands]=='ren_ShadowLOD 260'
        and shadow(w)==260 and control(w):GetValue()==16,'explicit Reset uses the documented Cinema/stock default, not 500 or the saved 440')
    assert(reset(w) and #w.commands==before+2 and w.profileWrites==0,'no stray FOV/profile/second reset writes')
    w:teardown()
end)
scenario('failed adjustment does not claim ownership',function()
    local w=world({shadowDistance=320});w:mountDrawer()
    local native=w.G.ConExecute
    w.G.ConExecute=function(c) if c=='ren_ShadowLOD 600' then error('fixture command unavailable') end return native(c) end
    control(w):OnValueChanged(50)
    assert(shadow(w)==320 and w.r.GetDirector().ResetVisual() and #commands(w)==0)
    w:teardown()
end)
print('SHADOW DISTANCE',good,#failed)
assert(#failed==0,table.concat(failed,'; '))
