table.getn = table.getn or function(t) return #t end
local controls, beat, onSync, onSelection = {}, nil, nil, nil
local now, army, scale, checks = 0, 1, 1, 0
local visualTime, shiftHeld = 1.1, false
local frameTime, projections, vectors = nil, 0, 0
local hovered, selectedUnits, lineCalls, menuBlocked = nil, nil, {}, false
local function var(initial)
    return setmetatable({value=initial, SetValue=function(self, value) self.value=value end, Set=function() end},
        {__call=function(self)
            assert(self.value ~= nil, 'MAUI geometry must be assigned before it is read')
            return self.value
        end})
end
local function control(parent)
    local c = {parent=parent, children={}, Left=var(0), Top=var(0), Width=var(350), Height=var(250), Depth=var(0)}
    if parent then parent.children[#parent.children + 1] = c end
    controls[#controls + 1] = c
    function c:DisableHitTest() self.passive=true end
    function c:SetNeedsFrameUpdate(on) self.frame=on end
    function c:Hide() self.hidden=true end
    function c:Show() self.hidden=false end
    function c:IsHidden() return self.hidden end
    function c:SetTexture(path) self.role=path:match('assist%-(%a+)%.png') end
    function c:Destroy()
        self.dead=true
        for _, child in ipairs(self.children) do child:Destroy() end
    end
    function c:Project(position)
        assert(position.interpolated, 'project the engine-interpolated unit position')
        projections = projections + 1
        return {x=position.x + (self.cameraX or 0), y=position.y}
    end
    c.camera = {
        GetMinZoom=function() return 0 end, GetMaxZoom=function() return 100 end,
        GetZoom=function() return c.zoom or 0 end,
        GetFocusPosition=function() return {c.cameraX or 0, 0, 0} end,
    }
    function c:GetCamera() return self.camera end
    function c:AddShape(shape, id) self.shape, self.shapeId = shape, id end
    function c:RemoveShape(id)
        assert(id == self.shapeId, 'only clean up the owned hover shape')
        self.shape, self.shapeId = nil, nil
    end
    return c
end
local function bitmap(parent)
    local c = control(parent)
    function c:SetAlpha(alpha) self.alpha = alpha end
    c.Left, c.Top, c.Width, c.Height = var(), var(), var(), var()
    function c:Show()
        assert(self.Width() == self.Height() and self.Left() >= 0 and self.Top() >= 0,
            'show a star only after both axes have valid geometry')
        self.hidden = false
    end
    return c
end
local root, view = control(), control()
local world = {viewLeft=view}
local scope, driver = {bindings={}}, nil
function scope:Own(obj) driver=obj; return obj end
function scope:Bind(signal, fn) self.bindings[signal]=fn end
function scope:Defer(fn) self.cleanup=fn end
local function option(value)
    return {value=value, OnChanged={}, Get=function(self) return self.value end, Set=function(self, v)
        self.value=v
        scope.bindings[self.OnChanged]()
    end}
end
local options = {selectionSkipAssist=option(false), selectionAssistStarScale=option(100),
    selectionAssistTargets=option(true), selectionAssistHelpers=option(true),
    selectionAssistLinks=option(false), selectionAssistLinksAlways=option(false),
    selectionAssistEconomy=option(false), selectionAssistHideFar=option(false)}
local roster = {}
local factoryHash = {STRUCTURE=true, FACTORY=true}
local function unit(id, owner, x)
    local u = {id=id, army=owner, x=x}
    function u:GetEntityId() return self.id end
    function u:GetArmy() return self.army end
    function u:GetBlueprint()
        return {BlueprintId=self.blueprintId, CategoriesHash=self.categoryHash or (self.structure and factoryHash),
            Footprint={SizeX=4, SizeZ=4}}
    end
    function u:IsDead() return self.dead end
    function u:GetGuardedEntity() checks=checks+1; return self.guard end
    function u:GetInterpolatedPosition()
        return {self.x or 100, self.elevation or 0, self.z or 0, x=self.x or 100, y=self.y or 100, interpolated=true}
    end
    roster[id] = u
    return u
end
local a, b, c, allied = unit(1, 1, 70), unit(2, 1, 130), unit(3, 1, 190), unit(4, 2, 250)
a.guard, b.guard, allied.guard = b, c, a
local game = {
    AddBeatFunction=function(fn) beat=fn end,
    RemoveBeatFunction=function(fn) if beat == fn then beat=nil end end,
    ObserveSelection={AddObserver=function(_, callback) onSelection=callback end},
}
local scaleModule = {}
assert(loadfile('../mods/ClaretQoL/modules/AssistStarScale.lua', 't', setmetatable(scaleModule, {__index=_G})),
    'load shared scale rules')()
local imports = {
    ['/lua/maui/bitmap.lua']={Bitmap=bitmap},
    ['/lua/maui/group.lua']={Group=control},
    ['/lua/maui/layouthelpers.lua']={FillParent=function() end,GetPixelScaleFactor=function() return scale end},
    ['/lua/ui/game/gamemain.lua']=game,
    ['/lua/ui/game/worldview.lua']=world,
    ['/mods/ClaretQoL/modules/AssistStarScale.lua']=scaleModule,
    ['/mods/ClaretCore/modules/Theme.lua']={Metrics={text=16},
        Colors={text='ffe8e8e6', danger='fff06b7a', hudShield='ff55d6ff'}},
    ['/lua/user/prefs.lua']={GetFromCurrentProfile=function() return {} end},
}
local fade = setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/MarkerFade.lua', 't', fade), 'load marker fade')()
imports['/mods/ClaretCore/modules/MarkerFade.lua'] = fade
local env = setmetatable({
    table=dofile('Tests/lua50-sizes-helper.lua')(),
    import=function(path) return assert(imports[path], 'unexpected import: '..path) end,
    GetFrame=function() return root end,
    GetSelectedUnits=function() return {a} end,
    GetFocusArmy=function() return army end,
    GetSystemTimeSeconds=function() return frameTime or now end,
    GetGameTimeSeconds=function() return visualTime end,
    IsKeyDown=function(key) return key == 'Shift' and shiftHeld end,
    Vector=function(x, y, z) vectors=vectors+1; return {x, y, z, x=x} end,
    GetUnitById=function(id) return roster[id] end,
    categories={STRUCTURE='STRUCTURE'},
    EntityCategoryContains=function(category, u) return category == 'STRUCTURE' and u.structure end,
    IsDestroyed=function(obj) return obj.dead end,
    GetRolloverInfo=function() return hovered and {userUnit=hovered} end,
    GetInputCapture=function() return false end,
    SelectUnits=function(units) selectedUnits=units end,
    UI_DrawLine=function(from, to, color, width)
        lineCalls[#lineCalls + 1] = {from=from.x, to=to.x, fromZ=from[3], toZ=to[3], color=color, width=width}
    end,
    AddOnSyncCallback=function(fn) onSync=fn end,
    RemoveOnSyncCallback=function() onSync=nil end,
    UnitData={[2]={army=1},[4]={army=2}},
}, {__index=_G})
local displayModule = setmetatable({}, {__index=env})
assert(loadfile('../mods/ClaretQoL/modules/AssistDisplay.lua', 't', displayModule), 'load production display policy')()
imports['/mods/ClaretQoL/modules/AssistDisplay.lua'] = displayModule
local markerModule = setmetatable({}, {__index=env})
assert(loadfile('../mods/ClaretQoL/modules/AssistMarkers.lua', 't', markerModule), 'load production star renderer')()
imports['/mods/ClaretQoL/modules/AssistMarkers.lua'] = markerModule
local structureLinksModule = setmetatable({}, {__index=env})
assert(loadfile('../mods/ClaretQoL/modules/AssistStructureLinks.lua', 't', structureLinksModule),
    'load production building link renderer')()
imports['/mods/ClaretQoL/modules/AssistStructureLinks.lua'] = structureLinksModule
local linksModule = setmetatable({}, {__index=env})
assert(loadfile('../mods/ClaretQoL/modules/AssistLinks.lua', 't', linksModule), 'load production link renderer')()
imports['/mods/ClaretQoL/modules/AssistLinks.lua'] = linksModule
assert(loadfile('../mods/ClaretQoL/modules/AssistStars.lua', 't', env), 'load production stars')()
local nativeKeys = {keyActions={}}
assert(loadfile('../mods/ClaretQoL/hook/lua/keymap/keyactions.lua', 't', nativeKeys), 'load native assist shortcut')()
assert(nativeKeys.keyActions.ClaretQoL_SelectAssistGroup.action:find('SelectHoveredGroup()', 1, true),
    'the stock key mapper invokes the hover selection entry point')
local function visible(role, worldView)
    local result = {}
    for _, obj in ipairs(controls) do
        if obj.role == role and not obj.dead and not obj.hidden
            and (not worldView or obj.parent.parent == worldView) then result[#result + 1] = obj end
    end
    return result
end
local targetX, targetY
env.Start(scope, options, nil, function() return menuBlocked end, {Get=function(id)
    if id == 'qol.assist_target' then return targetX, targetY end
end})
assert(not beat and not onSync and not driver.frame, 'the parent must be enabled to activate the overlay')
options.selectionSkipAssist:Set(true)
assert(beat and onSync and onSelection and driver.frame and checks == 2,
    'seed sync and selection units without querying other armies')
driver:OnFrame(1 / 60)
local gold, silver = visible('gold'), visible('silver')
assert(#gold == 2 and #silver == 2, 'both links show both roles, including two icons on the middle unit')
assert(gold[1].alpha > 0 and gold[1].alpha < 1 and silver[1].alpha == gold[1].alpha, 'both textures fade in')
for _, icons in ipairs({gold, silver}) do
    for _, icon in ipairs(icons) do assert(icon.passive and icon.Width() == 16, 'icons do not capture clicks') end
end
local assistant = silver[1].Left() < silver[2].Left() and silver[1] or silver[2]
local initialX = assistant.Left()
a.x = a.x + 0.5
driver:OnFrame(1 / 60)
a.x = a.x + 0.5
driver:OnFrame(1 / 60)
assert(assistant.Left() == initialX + 1 and checks == 2, 'project fractional engine motion every frame without rechecking assist')
view.cameraX = 8
driver:OnFrame(1 / 60)
assert(assistant.Left() == initialX + 9, 'camera movement updates on the same frame')
view.cameraX = nil
options.selectionAssistEconomy:Set(true)
frameTime = 0
driver:OnFrame(1 / 60)
local projected = projections
frameTime = 0.016
driver:OnFrame(1 / 60)
assert(projections == projected, 'economy reuses star projections before 1/30 second')
view.cameraX = 4
driver:OnFrame(1 / 60)
assert(projections > projected and assistant.Left() == initialX + 5, 'camera pan forces immediate star projection')
projected = projections
frameTime = 0.06
driver:OnFrame(1 / 60)
assert(projections > projected, 'stationary camera refreshes star projections after 1/30 second')
view.cameraX, frameTime = nil, nil
options.selectionAssistEconomy:Set(false)
b.x, b.y = 1, 1
driver:OnFrame(1 / 60)
assert((gold[1].Left() == 0 or gold[2].Left() == 0) and (silver[1].Left() == 18 or silver[2].Left() == 18),
    'a unit on the viewport edge keeps both stars visible and separated')
b.x, b.y = 130, 100
driver:OnFrame(1 / 60)
local pairGold = gold[1].Left() < gold[2].Left() and gold[1] or gold[2]
local pairSilver = silver[1].Left() < silver[2].Left() and silver[2] or silver[1]
local pairedLeft, pairedTop = pairSilver.Left(), pairSilver.Top()
targetX, targetY = 20, 20
driver:OnFrame(1 / 60)
assert(pairGold.Left() == 142 and pairGold.Top() == 112, 'the custom target offset uses the centre of its star')
assert(pairSilver.Left() == pairedLeft and pairSilver.Top() == pairedTop, 'moving the target star leaves the helper at its own position')
targetX, targetY = nil, nil
scaleModule.SetPreview(150)
driver:OnFrame(1 / 60)
assert(gold[1].Width() == 24 and silver[1].Width() == 24 and options.selectionAssistStarScale:Get() == 100,
    'a scale preview grows both stars without modifying the saved option')
scaleModule.SetPreview(nil)
options.selectionAssistStarScale:Set(200)
scale = 0.75
world.viewRight = control()
driver:OnFrame(0.15)
assert(#visible('gold', world.viewRight) == 2 and #visible('silver', world.viewRight) == 2, 'split view projects both roles')
assert(gold[1].Width() == 24 and silver[1].Width() == 24, 'one scale sizes both textures and applies UI scale once')
options.selectionAssistTargets:Set(false)
driver:OnFrame(1 / 60)
assert(#visible('gold') == 4 and gold[1].alpha < 1, 'turning off a role fades its icon before release')
driver:OnFrame(0.15)
assert(#visible('gold') == 0 and #visible('silver') == 4, 'target visibility is independent in both views')
options.selectionAssistTargets:Set(true)
options.selectionAssistHelpers:Set(false)
driver:OnFrame(0.15)
assert(#visible('gold') == 4 and #visible('silver') == 0, 'helper visibility is independent in both views')
options.selectionAssistHelpers:Set(true)
beat()
assert(checks == 2, 'orders are not queried again before the interval')
a.guard, b.guard = nil, nil
now = 0.25
beat()
driver:OnFrame(0.15)
assert(not driver.frame and #visible('gold') == 0 and #visible('silver') == 0, 'changing orders removes both roles')

a.guard, b.guard = c, c
options.selectionAssistLinks:Set(true)
options.selectionAssistTargets:Set(false)
options.selectionAssistHelpers:Set(false)
now = 0.5
beat()
driver:OnFrame()
assert(view.shape and not next(visible('gold')) and not next(visible('silver')), 'hover links can run without stars')
view.CursorOverWorld = true
view.shape:Render()
assert(#lineCalls == 0 and not env.SelectHoveredGroup(), 'no rollover means no lines and no selection')
hovered = a
view.shape:Render()
assert(#lineCalls == 2 and lineCalls[1].from == c.x and lineCalls[2].from == c.x,
    'hovering one assistant shows the target and both direct links')
for _, line in ipairs(lineCalls) do
    assert(line.width == 0 and line.color == (line.to == a.x and 'b3e8e8e6' or '66e8e8e6'),
        'thin translucent links emphasize only the hovered assistant')
end
view.CursorOverWorld = false
view.shape:Render()
assert(#lineCalls == 2 and not env.SelectHoveredGroup(), 'leaving the map ignores stale rollover data')
view.CursorOverWorld = true
menuBlocked = true
assert(not env.SelectHoveredGroup() and not selectedUnits, 'the hotkey does not select while using Claret settings')
menuBlocked = false
assert(env.SelectHoveredGroup() and selectedUnits[1] == c and #selectedUnits == 3, 'native action selects the direct group')
a.guard = nil
assert(not env.SelectHoveredGroup(), 'a formerly assisting hovered unit does not select a stale group')
hovered = c
assert(env.SelectHoveredGroup() and #selectedUnits == 2 and selectedUnits[2] == b,
    'selection rechecks helpers before altering selection')
options.selectionAssistLinksAlways:Set(true)
a.guard = b
now = 0.75
beat()
hovered, lineCalls = a, {}
view.shape:Render()
assert(#lineCalls == 2 and lineCalls[1].from == b.x and lineCalls[1].to == a.x
    and lineCalls[1].color == 'b3e8e8e6' and lineCalls[2].from == c.x,
    'combined modes prioritize and highlight the hovered group without drawing it twice')
options.selectionAssistLinks:Set(false)
hovered, view.CursorOverWorld, lineCalls = nil, false, {}
local guardChecks = checks
view.shape:Render()
world.viewRight.shape:Render()
assert(#lineCalls == 4 and checks == guardChecks and not env.SelectHoveredGroup(),
    'always mode draws both direct links in both views without hover or new order queries')
for _, line in ipairs(lineCalls) do
    assert(line.color == '66e8e8e6', 'always mode alone does not highlight any unit')
end
game.gameUIHidden, lineCalls = true, {}
view.shape:Render()
assert(#lineCalls == 0, 'always mode respects hidden game UI')
game.gameUIHidden = false
a.structure, b.structure, c.structure = true, true, true
a.x, a.z, a.elevation = b.x, 20, 100
options.selectionAssistLinks:Set(true)
now = 1
beat()
hovered, view.CursorOverWorld, lineCalls = a, true, {}
view.shape:Render()
assert(#lineCalls == 4 and lineCalls[1].from == c.x - 2 and lineCalls[1].color == '3055d6ff'
    and lineCalls[3].fromZ == 2 and lineCalls[3].toZ == 18 and lineCalls[3].color == 'e6f06b7a',
    'building lines end at footprint edges; the red near line draws over the dimmed blue group')
local previousPulse = lineCalls[4].toZ
visualTime, lineCalls = 1.5, {}
view.shape:Render()
assert(lineCalls[4].toZ > previousPulse and lineCalls[4].toZ < 18,
    'the red pulse advances from the assisted building toward the helper')
a.structure = false
now = 1.25
beat()
lineCalls = {}
view.shape:Render()
assert(#lineCalls == 3 and lineCalls[1].color == 'b3e8e8e6' and lineCalls[2].color == '6655d6ff',
    'a mobile helper linked to a building retains the neutral hover style')
options.selectionAssistLinks:Set(false)
a.structure, b.guard, c.guard = true, nil, b
c.x, c.z = b.x, 60
onSync({UnitData={[3]={army=1}}})
now = 1.5
beat()
hovered, lineCalls = b, {}
view.shape:Render()
assert(lineCalls[1].from ~= b.x and lineCalls[1].fromZ == 2 and lineCalls[1].toZ == 58
    and lineCalls[3].from == b.x and lineCalls[3].fromZ == 2,
    'a blue line sharing the red path is offset while both end at the building edges')
view.CursorOverWorld, lineCalls = false, {}
view.shape:Render()
assert(#lineCalls == 4, 'only lines and pulses are drawn without hover')
shiftHeld, lineCalls = true, {}
view.shape:Render()
assert(#lineCalls == 4, 'Shift does not add any strokes to building links')
options.selectionAssistEconomy:Set(true)
local beforeVectors = vectors
lineCalls = {}
view.shape:Render()
assert(#lineCalls == 2 and vectors == beforeVectors, 'economy skips pulses without hover and reuses geometry')
view.CursorOverWorld, lineCalls = true, {}
view.shape:Render()
assert(#lineCalls == 4, 'economy animates the building group under the cursor')
options.selectionAssistHideFar:Set(true)
options.selectionAssistTargets:Set(true)
driver:OnFrame(0.15)
assert(#visible('gold', view) == 1, 'near zoom keeps the star visible')
view.zoom, view.CursorOverWorld, lineCalls = 60, false, {}
driver:OnFrame(0.15)
view.shape:Render()
local fadedGold = visible('gold', view)[1]
assert(fadedGold.alpha > 0.49 and fadedGold.alpha < 0.51 and lineCalls[1].color == '3355d6ff',
    'halfway through the engineer zoom range fades stars and links together')
view.zoom, lineCalls = 70, {}
driver:OnFrame(0.15)
view.shape:Render()
assert(#lineCalls == 0 and #visible('gold', view) == 0 and #visible('gold', world.viewRight) == 1,
    'far zoom hides both overlays independently in one view')
options.selectionAssistHideFar:Set(false)
options.selectionAssistEconomy:Set(false)
options.selectionAssistTargets:Set(false)
options.selectionAssistLinksAlways:Set(false)
driver:OnFrame(0.15)
assert(not view.shape and not beat and not env.SelectHoveredGroup(), 'disabling the last display mode removes shapes and shortcut behavior')
a.guard = nil
b.guard = nil
c.guard = nil
options.selectionAssistTargets:Set(true)
options.selectionAssistHelpers:Set(true)
local selected = unit(5, 1, 200)
onSelection({added={selected}})
for id = 6, 144 do
    unit(id, 1, 100)
    onSync({UnitData={[id]={}}})
end
selected.guard = c
local before = checks
now = 1.75
beat()
assert(checks-before == 128 and not driver.frame, 'a large roster is sampled in bounded chunks')
now = 2
beat()
assert(driver.frame, 'the completed sweep publishes the new roles')
driver:OnFrame(1 / 60)
assert(#visible('gold', view) == 1 and #visible('silver', view) == 1,
    'a source seen only through the selection event shows assist')
options.selectionSkipAssist:Set(false)
assert(not beat and not onSync and not onSelection and driver.frame, 'the parent stops assist checks before the last fade finishes')
driver:OnFrame(0.15)
assert(not beat and not onSync and not onSelection and not driver.frame and #visible('gold') == 0 and #visible('silver') == 0,
    'the parent removes layers after the last fade')
assert(options.selectionAssistStarScale:Get() == 200, 'disabling preserves scale')
options.selectionSkipAssist:Set(true)
options.selectionAssistTargets:Set(false)
options.selectionAssistHelpers:Set(false)
assert(not beat and not onSync and not onSelection and not driver.frame, 'hiding both roles stops assist checks')
options.selectionAssistEconomy:Set(true)
options.selectionAssistHelpers:Set(true)
assert(beat and onSync and onSelection, 'enabling either role restarts assist checks')
local afterRestart = checks
now = 2.25
beat()
assert(checks == afterRestart, 'optimization skips a sample before 0.3 seconds')
now = 2.31
beat()
assert(checks > afterRestart, 'optimization samples on the first beat after 0.3 seconds')
options.selectionAssistEconomy:Set(false)
now = 2.62
beat()
local afterToggle = checks
now = 2.83
beat()
assert(checks > afterToggle, 'disabling optimization restores the 0.2-second interval')

options.selectionSkipAssist:Set(false)
env.UnitData = {[2]={army=1}}
a.structure, a.blueprintId, a.guard = false, 'url0105', b
b.structure, b.guard = true, nil
options.selectionAssistTargets:Set(true)
options.selectionAssistLinks:Set(true)
options.selectionAssistLinksAlways:Set(true)
options.selectionSkipAssist:Set(true)
view.CursorOverWorld = true
local function sampleGroup(hover)
    now = now + 0.25
    beat()
    driver:OnFrame(0.15)
    hovered, lineCalls = hover, {}
    if view.shape then view.shape:Render() end
end
for _, spec in ipairs({
    {'factory', factoryHash},
    {'external factory', {STRUCTURE=true, EXTERNALFACTORY=true}},
    {'shield', {STRUCTURE=true, SHIELD=true}},
    {'TML', {STRUCTURE=true, SILO=true, TACTICALMISSILEPLATFORM=true}},
    {'SMD', {STRUCTURE=true, SILO=true, ANTIMISSILE=true}},
    {'nuke launcher', {STRUCTURE=true, SILO=true, NUKE=true}},
}) do
    b.categoryHash = spec[2]
    sampleGroup(b)
    assert(#visible('gold', view) == 1 and #visible('silver', view) == 1 and #lineCalls == 1
        and env.SelectHoveredGroup() and selectedUnits[1] == b and selectedUnits[2] == a,
        spec[1] .. ' shows both roles and links for a normal Cybran engineer')
end
for _, spec in ipairs({
    {'other building', {STRUCTURE=true}},
    {'tactical missile defense', {STRUCTURE=true, ANTIMISSILE=true}},
    {'ura0001'}, {'ura0001o'}, {'ura0002o'}, {'ura0003o'},
}) do
    b.structure, b.categoryHash, b.blueprintId = spec[2] ~= nil, spec[2], spec[1]
    for _, asHelper in ipairs({false, true}) do
        a.guard, b.guard = nil, nil
        if asHelper then b.guard = a else a.guard = b end
        sampleGroup(b)
        assert(#visible('gold', view) == 0 and #visible('silver', view) == 0 and #lineCalls == 0
            and not env.SelectHoveredGroup(),
            spec[1] .. (asHelper and ' helper' or ' target') .. ' is absent from the assist overlay and group selection')
    end
end
scope.cleanup()
assert(not beat and not onSync and not driver.frame, 'component teardown unregisters readers')

-- A large snapshot keeps the complete group even when only some stars are admitted.
world.viewRight, env.UnitData = nil, {}
a.guard, a.x, a.structure, a.blueprintId = nil, 100, false, nil
for id = 1001, 1600 do
    unit(id, 1, 110).guard = a
    env.UnitData[id] = {army=1}
end
options.selectionAssistEconomy.value = true
env.Start(scope, options)
for _ = 1, 4 do now = now + 0.31; beat() end
local function draw(x)
    view.cameraX = x
    local beforeControls, beforeProjections = #controls, projections
    driver:OnFrame(1 / 60)
    return #controls - beforeControls, projections - beforeProjections
end
local created, projectedNow = draw(0)
assert(created <= 14 and projectedNow <= 13 and #visible('gold') == 1 and #visible('silver') > 0,
    'one target, a bounded first batch of helpers and one view layer')
for x = 1, 12 do
    created, projectedNow = draw(x)
    assert(created <= 12 and projectedNow <= 177, 'a moving camera admits helpers in bounded batches')
end
assert(#visible('silver') == 128 and #visible('gold') == 1, 'optimization caps the roles independently')
hovered, view.CursorOverWorld = a, true
assert(env.SelectHoveredGroup() and #selectedUnits == 601, 'the display limit does not truncate group selection')
created, projectedNow = draw(12)
assert(created == 0 and projectedNow == 0, 'a stationary cached frame needs no fresh projections')
created, projectedNow = draw(1000)
assert(#visible('silver') == 0 and projectedNow <= 177, 'offscreen helpers leave immediately')
for x = 1, 12 do
    created, projectedNow = draw(x)
    assert(created == 0 and projectedNow <= 177, 'returning to the same group reuses every optimized control')
end
assert(#visible('silver') == 128 and #visible('gold') == 1)
for id = 1001, 1600 do roster[id].x = -1000 end
roster[1600].x = 90
for x = 13, 26 do
    created, projectedNow = draw(x)
    assert(projectedNow <= 177, 'offscreen discovery remains bounded')
end
assert(#visible('silver') == 1, 'the scan reaches a lone visible helper beyond the first batch')
options.selectionAssistEconomy:Set(false)
for id = 1001, 1600 do roster[id].x = 90 end
for x = 1, 53 do
    created = draw(x)
    assert(created <= 12, 'normal display also spreads control creation across frames')
end
assert(#visible('silver') == 600, 'normal display has no permanent cap')
draw(1000)
created = draw(0)
assert(created == 0 and #visible('silver') <= 12, 'normal pan reuses the bounded pool before allocating')
scope.cleanup()
assert(not driver.frame and not beat and not visible('silver')[1], 'large roster teardown releases both active and spare controls')
print('PASS: shared assist stars, building and build-bot restrictions, scaling, sampling and cleanup')
