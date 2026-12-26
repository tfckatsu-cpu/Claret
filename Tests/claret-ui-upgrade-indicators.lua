local controls, beat, driver = {}, nil, nil
local now, gameTime, army, pixel = 0, 0, 1, 1
local ignored, capture, mode, discoveries = false, false, nil, 0
local modeData,cachedMode,cachedData=false,false,false
local cacheCalls,restoreCalls=0,0
local customX, customY, observations = nil, nil, 0
local selected, candidates, selection = nil, {}, nil
local sampleWarnings = {}
local rollover, upgradeUnderCursor, nativeCalls

local function Var(value)
    return setmetatable({ value=value, SetValue=function(self, v) self.value=v end, Set=function() end },
        { __call=function(self)
            assert(self.value ~= nil, 'MAUI geometry must be initialized before reading')
            return self.value
        end })
end

local function Control(parent)
    local c = { parent=parent, Left=Var(), Top=Var(), Width=Var(), Height=Var(), Depth=Var(0) }
    table.insert(controls, c)
    function c:DisableHitTest() self.passive=true end
    function c:SetNeedsFrameUpdate(on) self.frames=on end
    function c:SetAlpha(alpha) self.alpha=alpha end
    function c:SetTexture(path)
        assert(self.Width() > 0 and self.Height() > 0 and self.Left() >= 0 and self.Top() >= 0,
            'initialize geometry before assigning the arrow texture')
        self.texture=path
    end
    function c:Hide() self.hidden=true end
    function c:Show() self.hidden=false end
    function c:IsHidden() return self.hidden end
    function c:Destroy() self.destroyed=true end
    return c
end

local function View(left, top)
    local view = Control()
    view.Left, view.Top, view.Width, view.Height = Var(left), Var(top), Var(500), Var(250)
    function view:GetScreenPos(unit) return unit.point end
    return view
end

local function Unit(id, x, category, general)
    local u = { id=id, army=1, fraction=1, point={x=x, y=100} }
    local hash = category and { STRUCTURE=true, [category]=true } or { MOBILE=true }
    local bp = { BlueprintId='bp' .. id, CategoriesHash=hash, General=general or {} }
    function u:GetArmy() return self.army end
    function u:GetEntityId() return id end
    function u:GetBlueprint() return bp end
    function u:IsInCategory(name) return hash[name] == true end
    function u:GetFractionComplete() return self.fraction end
    function u:IsDead() return self.dead end
    function u:GetFocus() observations=observations+1; return self.focus end
    return u
end

local function Load(path, environment)
    assert(loadfile('..' .. path, 't', environment), 'load ' .. path)()
    return environment
end

local depthScope = { bindings={} }
function depthScope:Bind(signal, callback) self.bindings[signal]=callback end
function depthScope:Own(control) driver=control; return control end
function depthScope:Defer(callback) self.cleanup=callback end
local function Option(value)
    local option = { OnChanged={}, Get=function() return value end }
    function option:Set(v) value=v; depthScope.bindings[self.OnChanged]() end
    return option
end
local options = { mexNumbers=Option(false), upgradeFactories=Option(false), upgradeMarkerScale=Option(100),
    upgradeShields=Option(false), upgradeRadar=Option(false), upgradeSonar=Option(false) }

local root = Control()
local world = { viewLeft=View(10, 20) }
local selectionObservers = {}
local game = {
    SetIgnoreSelection=function(on) ignored=on end,
    AddBeatFunction=function(fn) assert(not beat, 'single registered reader'); beat=fn end,
    RemoveBeatFunction=function(fn) assert(beat == fn, 'remove own reader'); beat=nil end,
    ObserveSelection={
        AddObserver=function(_, callback, id) selectionObservers[id]=callback end,
    },
}
local modules = {
    ['/lua/maui/bitmap.lua']={Bitmap=Control},
    ['/lua/maui/group.lua']={Group=Control},
    ['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return pixel end},
    ['/lua/ui/game/gamemain.lua']=game,
    ['/lua/ui/game/worldview.lua']=world,
    ['/lua/ui/game/commandmode.lua']={
        GetCommandMode=function() return {mode,modeData} end,
        CacheAndClearCommandMode=function()
            cacheCalls=cacheCalls+1
            cachedMode,cachedData,mode,modeData=mode,modeData,false,false
        end,
        RestoreCommandMode=function()
            restoreCalls=restoreCalls+1
            assert(not ignored, 'restore mode after selection')
            if cachedMode and cachedData then mode,modeData=cachedMode,cachedData end
        end,
    },
}
local env = setmetatable({
    table=dofile('Tests/lua50-sizes-helper.lua')(),
    import=function(path) return modules[path] or Load(path, setmetatable({}, {__index=_G})) end,
    GetFrame=function() return root end,
    GetFocusArmy=function() return army end,
    GetSystemTimeSeconds=function() return now end,
    GetGameTimeSeconds=function() return gameTime end,
    GetInputCapture=function() return capture end,
    IsDestroyed=function(obj) return obj.destroyed end,
    GetSelectedUnits=function() return selection end,
    GetRolloverInfo=function() return rollover end,
    ReUI={Core={Hook=function(path, name, wrap)
        assert(path == '/lua/ui/game/hotkeys/upgrade-structure.lua' and name == 'UpgradeStructure',
            'observe the native action used by the cursor binding')
        upgradeUnderCursor = wrap(function(pause)
            assert(pause == false, 'forward the native pause argument')
            nativeCalls = (nativeCalls or 0) + 1
        end)
    end}},
    SelectUnits=function(units) assert(ignored, 'only guarded selection restoration'); selection=units end,
    UISelectionByCategory=function(category)
        assert(ignored and category == 'STRUCTURE', 'discover structures without publishing selection')
        selection=candidates
        discoveries=discoveries+1
    end,
    WARN=function(message) table.insert(sampleWarnings, message) end,
}, { __index=_G })
Load('/mods/ClaretUI/modules/features/UpgradeIndicators.lua', env)
env.Install()
local anchor = { Get=function(id)
    assert(id == 'ui.mex_upgrade', 'use the saved marker layout key')
    return customX, customY
end }

local function Advance(time, delta)
    now=now+time
    if beat then beat() end
    if driver.frames then driver:OnFrame(delta or 0.15) end
end

local function PlayerSelect(units)
    selection=units
    for _, callback in pairs(selectionObservers) do callback({newSelection=units}) end
end

local function Visible()
    local byX, n = {}, 0
    for _, c in ipairs(controls) do
        if c.texture and not c.destroyed and not c.hidden then
            assert(c.texture == '/mods/ClaretUI/textures/mexes/upgrade-arrow.png' and c.passive,
                'reuse the passive gold arrow')
            byX[c.Left()], n = c, n+1
        end
    end
    return byX, n
end

selected={Unit(50, 50)}
selection=selected
local factory = Unit(1, 70, 'FACTORY', {UpgradesTo='bp11', UpgradesFromBase='base'})
local mex = Unit(2, 130, 'MASSEXTRACTION', {UpgradesTo='bp12'})
local shield = Unit(3, 190, 'SHIELD', {UpgradesTo='bp13'})
local radar = Unit(4, 250, 'RADAR', {UpgradesTo='bp14'})
local sonar = Unit(5, 310, 'SONAR', {UpgradesTo='bp15'})
local production = Unit(10, 70)
local targetFactory = Unit(11, 70, 'FACTORY', { UpgradesFromBase='base' })
local targetMex = Unit(12, 130, 'MASSEXTRACTION')
local targetShield = Unit(13, 190, 'SHIELD', { UpgradesFrom='bp3', UpgradesTo='bp19' })
local targetRadar = Unit(14, 250, 'OMNI')
local targetSonar = Unit(15, 310) -- FAF's T3 sonar can be mobile.
local allied = Unit(16, 370, 'MASSEXTRACTION', {UpgradesTo='bp17'})
local alliedTarget = Unit(17, 370, 'MASSEXTRACTION')
local mobile = Unit(18, 430, nil, {UpgradesTo='bp15'})
local targetShield2 = Unit(19, 190, 'SHIELD', {UpgradesFrom='bp13'})
local support = Unit(20, 70, 'FACTORY', { UpgradesFrom='bp1' })
local alternate = Unit(21, 70, 'FACTORY', { UpgradesFrom='other', UpgradesFromBase='base' })
for _, dest in ipairs({production, targetFactory, targetMex, targetShield, targetRadar, targetSonar, alliedTarget,
    targetShield2, support, alternate}) do dest.fraction=0.1 end
allied.army, alliedTarget.army = 2, 2
factory.focus, mex.focus, shield.focus, radar.focus, sonar.focus = production, targetMex, targetShield, targetRadar, targetSonar
allied.focus, mobile.focus = alliedTarget, targetSonar
candidates={factory, mex, shield, radar, sonar, allied, mobile}

env.Start(env, depthScope, true, options, anchor)
assert(not driver and not beat, 'replays do not create the indicator')
env.Start(env, depthScope, false, options, anchor)
assert(not beat and not driver.frames, 'all types off means no discovery or frame update')
options.mexNumbers:Set(true)
Advance(0.25)
assert(discoveries == 0, 'do not disturb the startup selection')
gameTime, mode = 30, 'build'
Advance(0.25)
assert(discoveries == 0, 'defer discovery while the build cursor is active')
mode, capture = nil, true
Advance(0.25)
assert(discoveries == 0, 'defer discovery during captured input')
capture=false
Advance(0.25, 0.075)
local visible, n = Visible()
assert(discoveries == 1 and selection == selected and not ignored, 'discovery restores the original selection')
assert(n == 1 and visible[142].alpha == 0.5, 'the saved mex option shows one fading arrow on the source, not on its target')
mex.paused, targetMex.fraction = true, 0
Advance(0.25)
assert(discoveries == 1 and select(2, Visible()) == 1,
    'discovery is throttled and a paused upgrade with a live focus at zero progress remains marked')
options.upgradeFactories:Set(true)
Advance(0.25)
assert(select(2, Visible()) == 1, 'normal factory production does not count as an upgrade')
factory.focus=targetFactory
Advance(0.25)
assert(select(2, Visible()) == 2, 'active factory upgrade shows a marker')
factory.focus=support
Advance(0.25)
assert(select(2, Visible()) == 2, 'a non-default support upgrade is recognized')
factory.focus=alternate
Advance(0.25)
assert(select(2, Visible()) == 2, 'alternate factory upgrades can match the shared blueprint base')
for _, key in ipairs({'upgradeShields', 'upgradeRadar', 'upgradeSonar'}) do options[key]:Set(true) end
Advance(0.25)
assert(select(2, Visible()) == 5, 'shields, radars and sonars can be enabled independently alongside the other types')
options.upgradeRadar:Set(false)
Advance(0.25)
assert(not next(sampleWarnings), 'pruning disabled entries must not read past the remaining roster')
assert(select(2, Visible()) == 4, 'turning off a single category removes only its arrow')
shield.dead, targetShield.fraction, targetShield.focus = true, 1, targetShield2
Advance(0.25)
assert(select(2, Visible()) == 4, 'a replacement shield continues a chain without another discovery')
targetSonar.fraction=1
mex.focus=nil
Advance(0.25, 0.075)
visible, n = Visible()
assert(n == 4 and visible[142].alpha == 0.5 and visible[322].alpha == 0.5,
    'cancellation and completion fade out, including a mobile sonar target')
Advance(0.05, 0.075)
assert(select(2, Visible()) == 2, 'completed fades release the arrows')

pixel, customX, customY = 1.5, 24, -12
local checked = observations
world.viewLeft=View(30, 40)
driver:OnFrame(0.15)
visible, n = Visible()
local custom = visible[125]
assert(n == 2 and custom and custom.parent == world.viewLeft and custom.Width() == 21 and custom.Height() == 22
    and custom.Top() == 111 and observations == checked, 'view replacement projects the saved offset at fractional scale without sampling')
options.upgradeMarkerScale:Set(200)
driver:OnFrame(0.15)
assert(custom.Width() == 42 and custom.Height() == 45 and custom.Left() == 115 and custom.Top() == 99
    and observations == checked, 'live arrow resizing keeps the saved centre and does not rescan units')
options.upgradeMarkerScale:Set(0/0)
driver:OnFrame(0.15)
assert(custom.Width() == 21 and custom.Top() == 111, 'invalid arrow scale uses the default')
options.upgradeMarkerScale:Set(100)
world.viewLeft:Hide()
driver:OnFrame(0.15)
assert(select(2, Visible()) == 0, 'hiding the view removes its arrows')
world.viewLeft:Show()
driver:OnFrame(0.15)
assert(select(2, Visible()) == 2, 'arrows return when the primary view becomes visible')
army=2
Advance(0)
assert(select(2, Visible()) == 1, 'switching army discards the old roster and only shows the new owner')
for _, key in ipairs({'mexNumbers', 'upgradeFactories', 'upgradeShields', 'upgradeSonar'}) do options[key]:Set(false) end
Advance(0.25)
assert(not beat and not driver.frames and select(2, Visible()) == 0, 'disabling the last type finishes the fade and stops')
assert(not next(selectionObservers), 'disabled arrows stop observing selection')

army, candidates = 1, {}
options.mexNumbers:Set(true)
local missed = Unit(31, 130, 'MASSEXTRACTION', {UpgradesTo='bp32'})
local missedTarget = Unit(32, 130, 'MASSEXTRACTION')
missedTarget.fraction = 0.25
PlayerSelect({missed})
PlayerSelect(nil)
mode = 'build'
local before = discoveries
missed.focus = missedTarget
Advance(0.25)
assert(select(2, Visible()) == 1 and discoveries == before and not selection,
    'a mex omitted from the scan is remembered after deselection and checked during command mode')
missed.focus = nil
Advance(0.25)
assert(select(2, Visible()) == 0, 'the remembered mex loses its arrow when the upgrade stops')
missed.focus = missedTarget
Advance(0.25)
assert(select(2, Visible()) == 1, 'a later upgrade on the same mex restores the arrow without rediscovery')
missed.focus = nil
local hovered = Unit(33, 180, 'MASSEXTRACTION', {UpgradesTo='bp34'})
hovered:GetBlueprint().CategoriesHash = nil
function hovered:GetEntityId() return '33' end
local hoveredTarget = Unit(34, 180, 'MASSEXTRACTION')
hoveredTarget.fraction = 0.25
rollover = {userUnit=hovered}
upgradeUnderCursor(false)
rollover = nil
Advance(0.25)
assert(nativeCalls == 1 and select(2, Visible()) == 0,
    'one native call with no upgrade focus does not show an arrow')
hovered.focus = hoveredTarget
Advance(0.25)
assert(select(2, Visible()) == 1 and discoveries == before and not selection,
    'an unselected mex upgraded under the cursor is remembered without scanning or changing selection')
missed.dead, missedTarget.dead, hovered.dead, hoveredTarget.dead = true, true, true, true
Advance(0.25)
assert(not next(sampleWarnings) and select(2, Visible()) == 0,
    'pruning the entire roster leaves no stale slots or arrows')
local nextMex = Unit(35, 185, 'MASSEXTRACTION', {UpgradesTo='bp36'})
local nextTarget = Unit(36, 185, 'MASSEXTRACTION')
nextMex.focus, nextTarget.fraction = nextTarget, 0.1
PlayerSelect({nextMex})
Advance(0.25)
assert(not next(sampleWarnings) and select(2, Visible()) == 1,
    'a new structure shows its arrow after the previous roster is gone')
PlayerSelect(nil)
options.mexNumbers:Set(false)
mode = nil

army=1
candidates={}
for id = 100, 245 do candidates[#candidates+1] = Unit(id, 50, 'FACTORY') end
options.upgradeFactories:Set(true)
checked=observations
Advance(0.25)
assert(observations - checked == 128, 'a large roster never exceeds the focus check budget per beat')
local noId = Unit(250, 50, 'FACTORY')
function noId:GetEntityId() return nil end
PlayerSelect({noId})
assert(not next(sampleWarnings), 'a structure without an entity ID does not enter the roster')
local broken = candidates[1]
local getFocus = broken.GetFocus
function broken:GetFocus() error('test sampling failure') end
Advance(0.25)
assert(#sampleWarnings == 1, 'a failed read does not escape into the shared beat')
Advance(0.25)
assert(#sampleWarnings == 1, 'the failed sampler does not retry each beat')
broken.GetFocus = getFocus
checked = observations
options.upgradeShields:Set(true)
assert(observations > checked, 'changing settings can restart the failed sampler')
-- Factories-only arrow discovery has the same cache contract, independently
-- from Mex and without the other indicator groups enabled.
for _,key in ipairs({'mexNumbers','upgradeShields','upgradeRadar','upgradeSonar'}) do options[key]:Set(false) end
assert(options.upgradeFactories:Get())
local commands=modules['/lua/ui/game/commandmode.lua']
for _,state in ipairs({{'build',{name='ueb0101'}},{'order',{name='RULEUCC_Repair'}}}) do
    local previous=selection
    mode,modeData=state[1],state[2]
    commands.CacheAndClearCommandMode() -- stock Alt entered
    local before,cb,rb=discoveries,cacheCalls,restoreCalls
    Advance(2.25)
    assert(discoveries==before+1 and selection==previous and not ignored and not mode,
        'factory-only marker scan runs during the empty native mode')
    assert(cacheCalls==cb and restoreCalls==rb and cachedMode==state[1] and cachedData==state[2],
        'factory-only UpgradeIndicators must leave the native Alt cache untouched')
    commands.RestoreCommandMode()
    assert(mode==state[1] and modeData==state[2], 'restore the exact native build/repair mode')
    mode,modeData,cachedMode,cachedData=false,false,false,false
end
depthScope.cleanup()
assert(not beat and not driver.frames and not next(selectionObservers), 'teardown unregisters beat and selection and stops frame updates')
print('PASS: independent upgrades, native discovery guards, category and upgrade matching, marker fade and cleanup')
