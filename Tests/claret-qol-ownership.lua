table.getn = function(value) return #value end
local oldRoster=rawget(_G,'__active_mods')
local realActions=setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretHotbuild/modules/ContextActions.lua','t',realActions))()
local hotbuildManifest, qolManifest = {}, {}
assert(loadfile('../mods/ClaretHotbuild/mod_info.lua','t',hotbuildManifest))()
assert(loadfile('../mods/ClaretQoL/mod_info.lua','t',qolManifest))()
local function run(roster, replay, probe)
    _G.__active_mods=roster
    local installed, features = {}, {}
    local hasHotbuild, probeCount = nil, 0
    local api={
        Localization={Register=function() return true end},
        RegisterModule=function() return true end,
        RegisterFeature=function(id) features[id]=true; return true end,
    }
    local env=setmetatable({
        ReUI={
            Require=function() end,
            Options={Mods={ClaretQoL={fpsLimit={},ctrlLock={},instantAssist={},startupFactory={},mixedEngineerAssist={}}}},
            ClaretCore={HasCapability=function() return true end, APIv1=api, IsKeyCaptureActive=function() return false end},
        },
        import=function(path)
            if path == '/mods/ClaretHotbuild/modules/ContextActions.lua' then
                probeCount=probeCount+1
                if probe == 'error' then error('unavailable') end
                if probe == 'nil' then return nil end
                if probe == nil then return {} end
                return probe
            end
            if path == '/mods/ClaretCore/modules/OfficialModules.lua' then return {RegisterQoL=function() return true end} end
            if path == '/mods/ClaretQoL/modules/Localization.lua' then return {Strings={}} end
            if path == '/mods/ClaretQoL/modules/SelectionLockFilter.lua' then return {} end
            if path == '/mods/ClaretQoL/modules/SmartSelectionPolicy.lua' then return {CreateBuilder=function() return {} end} end
            if path == '/mods/ClaretQoL/modules/MixedEngineerAssist.lua' then
                installed[path]=true
                return {Install=function() end}
            end
            if path == '/mods/ClaretQoL/modules/CtrlInput.lua'
                or path == '/mods/ClaretQoL/modules/InstantAssist.lua'
                or path == '/mods/ClaretQoL/modules/StartupFactory.lua' then
                installed[path]=true
                return {Install=function(_, _, hotbuild)
                    if path == '/mods/ClaretQoL/modules/CtrlInput.lua' then hasHotbuild=hotbuild end
                    return function() end
                end}
            end
            error('unexpected import '..path)
        end,
        LOG=function() end,
    }, {__index=_G})
    assert(loadfile('../mods/ClaretQoL/Main.lua','t',env))()
    env.Main(replay)
    return installed['/mods/ClaretQoL/modules/CtrlInput.lua'] == true, hasHotbuild,
        installed['/mods/ClaretQoL/modules/MixedEngineerAssist.lua'] == true, probeCount
end
local selfMod={uid='claret-qol-008',name='Claret QoL'}
local installed, hasHotbuild, mixedAssist=run({selfMod},false)
assert(mixedAssist, 'mixed assist hook installs in live mode')
assert(installed and hasHotbuild==false, 'QoL alone owns Ctrl without a Hotbuild hook')
assert(run({selfMod,{uid='claret-hotbuild-105',name='Claret Hotbuild'}},false),
    'migrated Hotbuild permits QoL ownership')
installed, hasHotbuild=run({selfMod,{uid='claret-hotbuild-106',name='Claret Hotbuild'}},false)
assert(installed and hasHotbuild==true, 'previous Hotbuild permits QoL ownership and the keyboard hook')
installed, hasHotbuild=run({selfMod,{uid='claret-hotbuild-107',name='Claret Hotbuild'}},false)
assert(installed and hasHotbuild==true, 'new Hotbuild permits QoL ownership and the keyboard hook')
local releasedSelf={uid=qolManifest.uid,name=qolManifest.name}
local releasedHotbuild={uid=hotbuildManifest.uid,name=hotbuildManifest.name}
local probes
installed,hasHotbuild,_,probes=run({releasedSelf,releasedHotbuild},false,realActions)
assert(installed and hasHotbuild and probes==1, 'prepared manifests and real contract enable the hook')
for _,uid in ipairs({'claret-qol-009','claret-qol-032'}) do
    installed,_,_,probes=run({releasedSelf,{uid=uid,name='Claret QoL'},releasedHotbuild},false,realActions)
    assert(not installed and probes==0, 'an earlier QoL UID still vetoes duplicate ownership: '..uid)
end
installed,hasHotbuild,_,probes=run({selfMod,{uid='claret-hotbuild-999',name='Claret Hotbuild'}},false,realActions)
assert(installed and hasHotbuild and probes==1, 'future Hotbuild UID uses the explicit contract')
for _, bad in ipairs({'error','nil',false,{}, {CtrlSelectionContract=2,Execute=function() end},
    {CtrlSelectionContract=1}, setmetatable({}, {__index={CtrlSelectionContract=1,Execute=function() end}})}) do
    installed,_,_,probes=run({selfMod,releasedHotbuild},false,bad)
    assert(not installed and probes==1, 'failed, malformed or inherited contracts fail closed')
end
installed,_,_,probes=run({selfMod,releasedHotbuild,{uid='ctrl-v02'}},false)
assert(not installed and probes==0, 'standalone Ctrl vetoes before probing')
installed,_,_,probes=run({selfMod,releasedHotbuild,'invalid'},false)
assert(not installed and probes==0, 'malformed roster vetoes before probing')
installed,_,_,probes=run({selfMod,releasedHotbuild,releasedHotbuild},false)
assert(not installed and probes==0, 'duplicate Hotbuild vetoes before probing')
installed,_,_,probes=run({selfMod,{uid='claret-qol-006',name='Claret QoL'},releasedHotbuild},false,realActions)
assert(not installed and probes==0, 'duplicate QoL vetoes before probing')
installed,_,_,probes=run({selfMod,{uid='claret-hotbuild-bad',name='Claret Hotbuild'}},false,realActions)
assert(not installed and probes==0, 'malformed canonical Hotbuild UID vetoes before probing')
installed,_,_,probes=run({selfMod,releasedHotbuild},true)
assert(not installed and probes==0, 'replay never probes Hotbuild')
installed,_,_,probes=run({selfMod,{uid='claret-hotbuild-107',name='Claret Hotbuild'}},false)
assert(installed and probes==0, 'known compatible historical Hotbuild needs no probe')
installed,_,_,probes=run({selfMod},false)
assert(installed and probes==0, 'QoL alone needs no probe')
assert(not run({selfMod,{uid='claret-qol-002',name='Claret QoL'}},false),
    'the previous QoL UID is a conflicting duplicate')
assert(not run({selfMod,{uid='claret-qol-006',name='Claret QoL'}},false),
    'the outgoing QoL UID is a conflicting duplicate')
assert(not run({selfMod,{uid='claret-qol-007',name='Claret QoL'}},false),
    'the previous QoL release UID is a conflicting duplicate')
assert(not run({selfMod,{uid='claret-hotbuild-104',name='Claret Hotbuild'}},false),
    'old Hotbuild retains ownership')
assert(not run({[2]=selfMod,[3]={uid='ctrl-v02'}},false), 'standalone Ctrl vetoes QoL')
assert(not run({selfMod,{uid='claret-hotbuild-105',name='Claret Hotbuild'},{uid='claret-hotbuild-104'}},false),
    'old and new Hotbuild together veto QoL')
assert(not run(nil,false), 'missing roster fails closed')
assert(not run({},false), 'empty roster fails closed')
assert(not run({selfMod,'invalid'},false), 'malformed roster fails closed')
assert(not run({selfMod,{uid='claret-hotbuild-105',name='Other'}},false), 'conflicting identity fails closed')
assert(not run({selfMod,{uid='claret-hotbuild-105',name='Claret Hotbuild'},
    {uid='claret-hotbuild-105',name='Claret Hotbuild'}},false), 'duplicate migrated identities fail closed')
assert(not run({selfMod},true), 'replay does not install Ctrl')
local _, _, replayAssist=run({selfMod},true)
assert(not replayAssist, 'mixed assist hook does not install in replay')
_G.__active_mods=oldRoster
print('PASS: Ctrl ownership matrix for replay, conflicts and Hotbuild versions')
