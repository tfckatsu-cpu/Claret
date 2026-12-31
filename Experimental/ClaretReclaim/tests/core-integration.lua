-- Real Core.Main/.Menu/.Registry/.Lifecycle/.PublicLocalization/.Theme and the
-- installable add-on. ReUI loader, OptionValue storage, stock hooks/MAUI and
-- pointer events are adapters, not native FAF controls. PUC Lua 5.0.3 or 5.3+.
local fixture=dofile('Experimental/ClaretReclaim/tests/fixture.lua')
local root=arg and arg[1] -- optional path to another compatible Core mirror, ending in /
local checks=0
local function check(x,msg) checks=checks+1;assert(x,msg) end
local function eq(a,b,msg) check(a==b,(msg or 'value')..': '..tostring(a)..' ~= '..tostring(b)) end
local function n(t)local count=0; for _ in pairs(t or {}) do count=count+1 end; return count end
local function make(spec,store) spec=spec or {};spec.coreRoot=root;return fixture(spec,store) end
local function find(f,value)
    for _,c in ipairs(f.controls) do if c.text==value and not c.dead and not c:IsHidden() then return c end end
end
local function optionsCount(f)
    local count=0;for _,option in pairs(f.options or {}) do count=count+n(option.OnChanged.callbacks) end;return count
end
local function driver(f)
    for _,c in ipairs((f.altParent or f.root).children) do if c.kind=='group' and c.OnFrame and not c.dead then return c end end
end
local function link(f)return f.globals.import('/mods/ClaretReclaim/modules/State.lua') end
local function page(f,title)
    f.f10();local label=find(f,title);check(label~=nil,'F10 launcher tile '..title)
    label.parent:HandleEvent({Type='ButtonPress',KeyCode='LBUTTON'})
end
local function pointer(c,kind,k,where)
    local x,y=c.Left()+c.Width()*.5,c.Top()+c.Height()*.5
    c:HandleEvent({Type=kind,KeyCode=k,MouseX=where=='outside' and c.Right()+3 or x,MouseY=y,Modifiers={}})
end
local function click(f,c)
    local x,y=c.Left()+c.Width()*.5,c.Top()+c.Height()*.5
    f.drag=nil
    pointer(c,'ButtonPress','LBUTTON')
    if f.drag then f.drag:OnRelease(x,y) end
end
local store={old={claret_exact_markers=384,claret_exact_probe=1},own={claret_exact_font=16,futureKey='preserved'},foreign={sentinel=77}}
local f=make({},store);local payload={[1]={mass=25,position={80,7,90}}}
f.source(payload);eq(f.cachedPackets[1],payload,'pre-UI stock payload identity')
f.native.ShowReclaim(false);eq(f.oldCalls,1,'no takeover before Core')
f.create(true)
local api=f.core.APIv1;eq(api.GetModuleState('reclaim.exact').group,'extension','real public module registry')
eq(api.GetFeatureState('reclaim.exact'),'running','real Core lifecycle')
eq(n(f.reads),5,'only five historical keys');eq(n(f.saves),0);eq(f.flushes,0)
eq(f.options.claret_exact_markers:Get(),384,'legacy default');eq(f.options.claret_exact_font:Get(),16,'own saved value wins')
f.native.ToggleReclaim(); f.frame(14); local ds,caption=f.read();eq(n(ds),1,'pre-UI feed retained');check(string.find(caption,'Area: 25 M',1,true),caption)
local shown=driver(f);check(shown and shown.frames,'true driver owner')
page(f,'Reclaim');local row=assert(find(f,'Inspect wrecks under the pointer')).parent
check(find(f,'Mass label size').family=='Nunito','actual Core font');eq(f.flushes,0,'opening and mounting write nothing')
for _,b in ipairs({'MBUTTON','RBUTTON','unknown'}) do pointer(row,'ButtonPress',b); pointer(row,'ButtonRelease',b) end
pointer(row,'ButtonPress','LBUTTON');pointer(row,'ButtonRelease','RBUTTON')
pointer(row,'ButtonPress','LBUTTON');pointer(row,'ButtonRelease','LBUTTON','outside')
pointer(row,'ButtonPress','LBUTTON');row:HandleEvent({Type='MouseExit'});pointer(row,'ButtonRelease','LBUTTON')
pointer(row,'ButtonRelease','LBUTTON');eq(f.flushes,0,'wrong button, release outside or unarmed release cannot write')
click(f,row);eq(f.flushes,1);eq(store.own.claret_exact_probe,false,'only owning key saved on confirmed release')
local slider
for _,c in ipairs(f.controls) do if c.kind=='slider' and c.hi==1024 and not c.dead then slider=c end end
check(slider~=nil,'real page mounted its range controls');eq(slider:GetValue(),384);eq(slider.hi,1024);eq(slider.lo,32)
slider:SetValue(512);eq(f.flushes,1,'slider preview does not save');slider:OnValueSet(512);eq(f.flushes,2)
eq(store.own.claret_exact_markers,512,'one commit on release');eq(store.old.claret_exact_markers,384,'legacy field unchanged')
f.failSave=true;click(f,row);eq(store.own.claret_exact_probe,false,'rollback after injected save failure');check(find(f,'Could not save this setting.'),'visible failure')
local before=f.flushes;f.core.Localization.SetLanguage('ru');eq(api.GetModuleState('reclaim.exact').title,'Реклейм','launcher follows active Core locale')
check(find(f,'Размер цифр массы') and find(f,'Обломки под курсором'),'open settings translated without reopening')
f.frame(15);ds,caption=f.read();check(string.find(caption,'В области:',1,true),'settled HUD language changes too');eq(f.flushes,before)
eq(store.foreign.sentinel,77);eq(store.own.futureKey,'preserved');eq(store.old.claret_exact_probe,1)
f.root:Destroy();eq(optionsCount(f),0,'feature and open menu subscriptions removed');check(not link(f).Active(),'owner revoked')
click(f,row);slider:OnValueSet(900);eq(f.flushes,before,'destroyed controls cannot save')
local g=make({},store);g.create(false);eq(g.options.claret_exact_markers:Get(),512,'durable restart');eq(g.options.claret_exact_probe:Get(),false,'saved false not migrated back to true')
local d=driver(g);local wake=g.start;d:Destroy();eq(optionsCount(g),0,'direct driver teardown removes settings listeners before Core disposal')
g.core.Localization.SetLanguage('ru');g.set('claret_exact_probe',true);wake();d:OnFrame(.02);g.native.ToggleReclaim();eq(g.oldCalls,1,'native handoff after direct retire')
g.root:Destroy();eq(optionsCount(g),0,'no double unbind')
-- A fresh Core scope can start after native replaces the parent while the old
-- parent is still alive. Old callbacks/teardown cannot affect the successor.
local r=make();r.create(true);local old=driver(r);local oldWake=r.start;local oldFrame=old.OnFrame
r.native.ToggleReclaim();r.frame(12);check(r.world.viewLeft.ShowingReclaim,'old view marked')
r.altParent=r.control('new gameParent',nil)
local settings=r.globals.import('/mods/ClaretReclaim/modules/Settings.lua')
local cfg=settings.Session(r.core.APIv1,r.options)
local nextRun=r.globals.import('/mods/ClaretCore/modules/Lifecycle.lua').Create(function(scope)link(r).Start(scope,cfg) end,error)
check(nextRun:SetEnabled(true),'replacement parent starts');local successor=driver(r);check(old.dead and successor and successor~=old,'fresh driver')
r.native.ToggleReclaim(); r.frame(18);check(r.world.viewLeft.ShowingReclaim,'successor can pin')
successor:SetNeedsFrameUpdate(false);oldWake();oldFrame(old,.02);old:OnDestroy();check(not successor.frames,'retired callbacks cannot wake successor');check(r.world.viewLeft.ShowingReclaim,'late cleanup cannot erase successor flag')
successor:SetNeedsFrameUpdate(true);r.world.viewLeft.ReclaimThread={foreign=true};r.frame(1)
check(not link(r).Active() and r.world.viewLeft.ShowingReclaim==true,'foreign native thread retains true flag on handoff');eq(nextRun:GetState(),'error')
nextRun:Destroy();r.root:Destroy()
for _,s in ipairs({{conflict=true},{noCore=true},{badUID=true},{badRoster=true},{noRoster=true},{duplicate=true}}) do
    local x=make(s);for name,fn in pairs(x.original) do eq(x.native[name],fn,'ineligible roster: no native wrapper '..name) end
    x.create(true);x.native.ToggleReclaim();eq(x.oldCalls,1);eq(n(x.reads),0);eq(x.flushes,0);check(x.start==nil and x.ending==nil)
    if x.core then check(not x.core.APIv1.GetModuleState('reclaim.exact')) end
    x.root:Destroy()
end
for _,s in ipairs({{invalidAPI=true},{noCapability=true},{noFramework=true},{skipMain=true},{brokenTheme=true},{duplicateFeature=true},{duplicateModule=true},{endFailure=true}}) do
    local x=make(s); x.source(payload);x.create(true);x.native.ToggleReclaim();x.native.ShowReclaim(false);x.native.OnCommandGraphShow(true)
    eq(x.oldCalls,3,'failed/incomplete Core passes through');check(not link(x).CanReceive() and not link(x).Active(),'no retired feed or renderer');eq(x.flushes,0)
    if x.core then
        local module=x.core.APIv1.GetModuleState('reclaim.exact')
        if s.duplicateModule then eq(module.title,'Existing provider');eq(x.core.APIv1.GetFeatureState('reclaim.exact'),'disabled')
        elseif s.endFailure then eq(x.core.APIv1.GetFeatureState('reclaim.exact'),'error');page(x,'Reclaim');check(find(x,'The stock reclaim display is in use.'))
        else check(not module,'invalid provider cannot register a dead tile') end
    end
    x.root:Destroy();eq(optionsCount(x),0,'partial callback installation left no active listeners')
end
-- Like UserSync, hold the functions cached at import. Failure in our reader
-- must not stop later native packet fields. A native predecessor error, on the
-- other hand, is NOT ours to catch. Check both receipt order and retirement.
for _,key in ipairs({'Receive','Area'}) do
    local x=make(); x.create(true)
    local state=link(x);local calls=0
    state[key]=function() calls=calls+1;error('injected observer fault') end
    local rect={0,0,48,48}
    x.source(payload);x.area(rect)
    eq(x.cachedPackets[1],payload);eq(x.stockAreas[1],rect);eq(calls,1)
    check(not state.Active() and not state.CanReceive());eq(x.core.APIv1.GetFeatureState('reclaim.exact'),'error')
    eq(optionsCount(x),0);x.source(payload);x.area(rect);eq(calls,1,'bad observer must not run again')
    local warnings=0;for _,line in ipairs(x.logs) do if string.find(line,'Extra feed retired:',1,true) then warnings=warnings+1 end end
    eq(warnings,1,'one add-on fault diagnostic');x.native.ToggleReclaim();eq(x.oldCalls,1);x.root:Destroy()
    local y=make();y.create(true);y.failStock=key
    local forwarded=0;link(y)[key]=function()forwarded=forwarded+1 end
    local success,why=pcall(key=='Receive' and y.source or y.area,key=='Receive' and payload or rect)
    check(not success and string.find(tostring(why),'stock ',1,true),'leave original stock error visible')
    eq(forwarded,0,'never call secondary observer after original failure');y.root:Destroy()
end
local failed=make({createFails=true});failed.source(payload);local ok=pcall(failed.create,true);check(not ok,'preserve native CreateUI error');check(not link(failed).CanReceive());failed.root:Destroy()
for _,scale in ipairs({1,1.25,1.5}) do
    local x=make();x.scale=scale;x.create(true);page(x,'Reclaim');check(find(x,'Maximum dots per view'),'fitted menu at '..scale);eq(x.flushes,0);x.root:Destroy()
end
print('PASS: '..checks..' Core/reclaim integration assertions (real Core; mocked engine, ReUI options and MAUI).')
