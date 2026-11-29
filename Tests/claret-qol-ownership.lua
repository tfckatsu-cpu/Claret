table.getn = function(value) return #value end
local oldRoster=rawget(_G,'__active_mods')
local function run(roster, replay)
    _G.__active_mods=roster
    local installed, features = {}, {}
    local hasHotbuild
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
            if path == '/mods/ClaretCore/modules/OfficialModules.lua' then return {RegisterQoL=function() return true end} end
            if path == '/mods/ClaretQoL/modules/Localization.lua' then return {Strings={}} end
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
        installed['/mods/ClaretQoL/modules/MixedEngineerAssist.lua'] == true
end
local selfMod={uid='claret-qol-006',name='Claret QoL'}
local installed, hasHotbuild, mixedAssist=run({selfMod},false)
assert(mixedAssist, 'mixed assist hook installs in live mode')
assert(installed and hasHotbuild==false, 'QoL alone owns Ctrl without a Hotbuild hook')
assert(run({selfMod,{uid='claret-hotbuild-105',name='Claret Hotbuild'}},false),
    'migrated Hotbuild permits QoL ownership')
installed, hasHotbuild=run({selfMod,{uid='claret-hotbuild-106',name='Claret Hotbuild'}},false)
assert(installed and hasHotbuild==true, 'previous Hotbuild permits QoL ownership and the keyboard hook')
installed, hasHotbuild=run({selfMod,{uid='claret-hotbuild-107',name='Claret Hotbuild'}},false)
assert(installed and hasHotbuild==true, 'new Hotbuild permits QoL ownership and the keyboard hook')
assert(not run({selfMod,{uid='claret-qol-002',name='Claret QoL'}},false),
    'the previous QoL UID is a conflicting duplicate')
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
