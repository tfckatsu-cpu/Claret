table.getn = function(t) return #t end
table.getsize = function(t)
    local count=0
    for _ in pairs(t) do count=count+1 end
    return count
end

local controls, selection, candidates, onScreen = {}, {}, {}, {}
local now, beat, order, paused = 0
local gameTime, discoveryCalls, commandMode = 0, 0, false
local army = 1
local layoutLog, pendingPosition, savedPosition
local diagnostics, diagnosticLogs, censuses = false, 0, 0
local function property(default)
    return setmetatable({value=default, Set=function(self, value) self.value=value end},
        {__call=function(self)
            local meta = getmetatable(self.value)
            if type(self.value) == 'function' or (meta and meta.__call) then return self.value() end
            return self.value
        end})
end
local function control(parent)
    local c = {parent=parent, Width=property(500), Height=property(500), Depth=property(0),
        Left=property(0), Top=property(0), Right=property(500), Bottom=property(500)}
    c.Right:Set(function() return c.Left() + c.Width() end)
    c.Bottom:Set(function() return c.Top() + c.Height() end)
    function c:GetRootFrame() return controls[1] end
    function c:SetFont(_, size) self.fontSize=size end
    function c:DisableHitTest() self.hitTest=false end
    function c:EnableHitTest() self.hitTest=true end
    function c:Show() self.hidden=false end
    function c:Hide() self.hidden=true end
    function c:IsHidden() return self.hidden == true end
    function c:SetHidden(v) self.hidden=v end
    function c:Destroy()
        self.destroyed=true
        for _, child in ipairs(controls) do
            if child.parent == self then child:Destroy() end
        end
    end
    function c:SetText(v) self.text=v end
    function c:SetColor(v) self.color=v end
    function c:SetAlpha(v) self.alpha=v end
    function c:SetTexture(v) self.texture=v end
    function c:SetUV(u0,v0,u1,v1) self.uv={u0,v0,u1,v1} end
    function c:SetColorMask(v) self.colorMask=v end
    function c:SetSolidColor(v) self.fill=v end
    function c:SetNeedsFrameUpdate(v) self.frames=v end
    table.insert(controls,c)
    return c
end
local status, view = control(), control()
status.Right:Set(1200)
status.Bottom:Set(900)
function view:GetScreenPos(unit) return unit.pos end
local function layouter(scale)
    local scaleVar = property(scale)
    local item = {}
    function item:ScaleVar(value) return function() return math.floor(value * self.Scale()) end end
    function item:Width(value) self.control.Width:Set(self:ScaleVar(value)); return self end
    function item:Height(value) self.control.Height:Set(self:ScaleVar(value)); return self end
    function item:AtTopCenterIn(parent, y)
        local c, dy = self.control, self:ScaleVar(y)
        c.Top:Set(function() return parent.Top() + dy() end)
        c.Left:Set(function() return parent.Left() + math.floor((parent.Width() - c.Width()) / 2) end)
        return self
    end
    function item:AtLeftTopIn(parent, x, y)
        local c = self.control
        local dx, dy = self:ScaleVar(x), self:ScaleVar(y)
        c.Left:Set(function() return parent.Left() + dx() end)
        c.Top:Set(function() return parent.Top() + dy() end)
        c.Right:Set(function() return c.Left() + c.Width() end)
        c.Bottom:Set(function() return c.Top() + c.Height() end)
        return self
    end
    return setmetatable(item, {__call=function(self,c) self.control=c; return self end,
        __index=function(self, key)
            if key == 'Scale' then return scaleVar end
            return function() return self end
        end,
        __newindex=function(self, key, value)
            if key == 'Scale' then scaleVar:Set(value) else rawset(self, key, value) end
        end})
end
local ignored, cached = false, false
local modeData, cachedData = false, false
local cacheCalls, restoreCalls, lastRestore = 0, 0, nil
local actions, descriptions, keyMap = {}, {}, {['CTRL-M']='claret_mex_select_T1_idle',M='other'}
local applied, postedDrag
local modules = {
    ['/lua/lazyvar.lua'] = {Create=property},
    ['/lua/keymap/keyactions.lua'] = {keyActions=actions},
    ['/lua/keymap/keydescriptions.lua'] = {keyDescriptions=descriptions},
    ['/lua/keymap/keymapper.lua'] = {GetCurrentKeyMap=function() return keyMap end},
    ['/mods/ClaretCore/modules/Theme.lua'] = {Colors={canvas='canvas', health='green', text='white', hudValue='white', hudDamage='red',
        muted='muted', danger='red', warning='amber', transparent='clear', border='border'}, Metrics={buttonHeight=36,rowHeight=40,glyph=20,text=16,
        caption=12,secondaryText=14,buttonText=15}, Fonts={body='body'},
        RoundedPanel=function(panel)
            return function(width) panel.backgroundWidth=width end
        end},
    ['/lua/ui/uiutil.lua'] = {CreateText=function(parent, value) local c=control(parent); c.text=value; return c end},
    ['/lua/maui/group.lua'] = {Group=control},
    ['/lua/maui/bitmap.lua'] = {Bitmap=control},
    ['/lua/maui/layouthelpers.lua'] = {GetPixelScaleFactor=function() return 1 end},
    ['/lua/maui/dragger.lua'] = {Dragger=function() return control() end},
    ['/lua/ui/game/tooltip.lua'] = {CreateMouseoverDisplay=function() end, DestroyMouseoverDisplay=function() end},
    ['/lua/ui/game/commandmode.lua'] = {
        -- FAF 3841 uses one persistent cache for mode AND modeData. Alt can
        -- own this cache even while GetCommandMode reports false.
        GetCommandMode=function() return {commandMode,modeData} end,
        CacheAndClearCommandMode=function()
            cacheCalls=cacheCalls+1
            cached,cachedData,commandMode,modeData=commandMode,modeData,false,false
        end,
        RestoreCommandMode=function(restore)
            restoreCalls=restoreCalls+1; lastRestore=restore
            assert(not ignored, 'restore only after selection and suppression')
            if cached and cachedData then commandMode,modeData=cached,cachedData end
        end,
    },
    ['/lua/ui/game/gamemain.lua'] = {
        GetStatusCluster=function() return status end,
        SetIgnoreSelection=function(v) ignored=v end,
        AddBeatFunction=function(fn) beat=fn end,
        RemoveBeatFunction=function(fn) assert(beat == fn); beat=nil end,
    },
    ['/lua/ui/game/worldview.lua'] = {viewLeft=view},
}
local env = setmetatable({
    math={min=math.min, max=math.max, floor=math.floor, ceil=math.ceil}, -- FAF has no math.huge
    ReUI={UI={FloorLayouter=layouter},
        Options={Mods={ClaretCore={probeEnabled={Get=function() return diagnostics end}}}},
        ClaretCore={Localization={Text=function(key) return key end}}},
    import=function(path)
        if path:find('/MarkerFade.lua', 1, true) or path:find('/SelectionDiscovery.lua', 1, true) then
            local module = setmetatable({}, {__index=_G})
            assert(loadfile('..' .. path, 't', module), 'load ' .. path)()
            return module
        end
        return assert(modules[path],path)
    end,
    SavePreferences=function() savedPosition=pendingPosition end,
    PostDragger=function(_, _, drag) postedDrag=drag end,
    IN_AddKeyMapTable=function(mappings) applied=mappings end,
    GetSelectedUnits=function() return selection end,
    SelectUnits=function(units) selection=units end,
    GetFocusArmy=function() return army end,
    GetSystemTimeSeconds=function() return now end,
    GetGameTimeSeconds=function() return gameTime end,
    GetInputCapture=function() return false end,
    IsDestroyed=function(c) return not c or c.destroyed end,
    LOG=function(message)
        if message:find('mex-layout',1,true) then layoutLog=message end
        if message:find('mex-diag',1,true) then diagnosticLogs=diagnosticLogs+1 end
    end,
    string=setmetatable({format=function(pattern,...)
        if pattern:find('known=',1,true) then censuses=censuses+1 end
        return string.format(pattern,...)
    end},{__index=string}),
    WARN=function(message) error(message) end,
    UISelectionByCategory=function(category,_,onlyOnScreen,_,last)
        discoveryCalls=discoveryCalls+1
        assert(ignored and not commandMode and category == 'MASSEXTRACTION STRUCTURE' and last == false)
        selection=onlyOnScreen and onScreen or candidates
    end,
    GetIsPaused=function(units) return units[1].paused end,
    SetPaused=function(units,v)
        paused=units
        for _, unit in ipairs(units) do unit.paused=v end
    end,
    GetUnitCommandData=function() return nil,nil,'allowed' end,
    EntityCategoryContains=function(category, bp) return category == 'allowed' and (bp == 't2' or bp == 't3') end,
    IssueBlueprintCommandToUnits=function(units,command,bp,count)
        assert(command == 'UNITCOMMAND_Upgrade' and (bp == 't2' or bp == 't3') and count == 1)
        order=units
    end,
}, {__index=_G})
local function unit(id, tech, bp, upgrade)
    local u={id=id, tech=tech, fraction=1, progress=0, pos={x=100,y=200}, mass=2}
    function u:IsDead() return self.dead end
    function u:GetArmy() return 1 end
    function u:GetFractionComplete() return self.fraction end
    function u:IsInCategory(v) return v == 'MASSEXTRACTION' or v == 'STRUCTURE' or v == 'TECH' .. tostring(self.tech) end
    function u:GetBlueprint() return {BlueprintId=bp,General={UpgradesTo=upgrade},Economy={ProductionPerSecondMass=2}} end
    function u:GetFocus() return self.focus end
    function u:GetEntityId() return self.id end
    function u:GetWorkProgress() return self.progress end
    function u:GetEconData() return {massProduced=self.mass} end
    return u
end
local function option(initial)
    local signal={}
    function signal:Add(fn) self.callback=fn end
    function signal:Remove(fn) assert(self.callback == fn); self.callback=nil end
    return {value=initial, Get=function(self) return self.value end, OnChanged=signal,
        Set=function(self, value) self.value=value; self.OnChanged.callback(self, value) end}
end
local scale = option(125)
local mode = option('static')
local locked = option(false)
local transparency = option(0)
local position = option({x=100,y=50})
function position:Set(value) self.value=value end
function position:Save() pendingPosition=self.value; self.saves=(self.saves or 0)+1 end
local options={mexPanelPosition=position,mexPanel={Get=function() return true end},mexOverlay=option(false),mexOverlayScale=option(100),mexNumbers=option(true),mexPanelScale=scale,mexPanelMode=mode,mexPanelLocked=locked,mexPanelTransparency=transparency}
assert(loadfile('../mods/ClaretUI/modules/features/Mexes.lua','t',env))()
env.InstallKeys()
assert(applied['CTRL-M'] == actions.claret_mex_select_T1_idle and not applied.M)
assert(descriptions.claret_mex_pause_active and descriptions.claret_mex_resume_best_T2_paused)
local lifecycle = setmetatable({}, {__index=env})
assert(loadfile('../mods/ClaretCore/modules/Lifecycle.lua','t',lifecycle))()
local function StartMexes()
    local failure
    local controller = lifecycle.Create(function(scope) env:Start(scope,false,options) end,
        function(message) failure=message end)
    assert(controller:SetEnabled(true), failure or 'start mex panel')
    return function()
        controller:Destroy()
        assert(not failure, failure or 'clean up mex panel')
    end
end
local a,b,c = unit(1,1,'t1','t2'),unit(2,1,'t1','t2'),unit(3,2,'t2','t3')
local target = unit(4,2,'t2','t3')
target.fraction=0.5
c.pos={x=200,y=300}
candidates={a,b,c,target}
onScreen={a,c}
local original = selection
local cleanup=StartMexes()
local panel=controls[3]
local cells, updater, backdrop={}
for _, item in ipairs(controls) do
    if item.parent == status and item.OnFrame then updater=item end
end
assert(panel.hidden and panel.Width() == 0)
for _, child in ipairs(controls) do assert(child.parent ~= panel) end
env.SetVisible(env,true)
assert(discoveryCalls == 0 and selection == original, 'startup leaves the player selection untouched')
gameTime, commandMode = 15, 'build'
beat()
assert(discoveryCalls == 0 and selection == original, 'background discovery preserves active placement')
commandMode, now = false, 0.2
beat()
for _, item in ipairs(controls) do
    if item.parent == panel and item.HandleEvent then table.insert(cells,item) end
    if item.parent == panel and not item.HandleEvent then backdrop=item end
end
assert(#cells == 7)
local function hasIcon(cell, filename, alpha)
    for _, child in ipairs(controls) do
        if child.parent == cell and child.texture and child.texture:sub(-#filename) == filename
            and child.alpha == alpha then return child end
    end
end
assert(hasIcon(cells[1], 'icon_structure1_mass_rest.dds', 1))
local pauseIcon = assert(hasIcon(cells[2], 'pause_rest.dds', 1))
local mexIcon = assert(hasIcon(cells[2], 'icon_structure1_mass_rest.dds', 0.35))
assert(mexIcon.texture == '/mods/ClaretUI/textures/mexes/icon_structure1_mass_rest.dds')
assert(pauseIcon.Height() == 50 and mexIcon.Height() == 45 and pauseIcon.Depth() > mexIcon.Depth())
local function assertPauseCentered(pause, mex, coreX, coreY)
    assert(math.abs(pause.Left() + pause.Width() * 15.5 / 32 - mex.Left() - mex.Width() * coreX) <= 0.5)
    assert(math.abs(pause.Top() + pause.Height() * 7.5 / 32 - mex.Top() - mex.Height() * coreY) <= 0.5)
end
local pauseT2 = assert(hasIcon(cells[5], 'pause_rest.dds', 1))
local mexT2 = assert(hasIcon(cells[5], 'icon_structure2_mass_rest.dds', 0.35))
assertPauseCentered(pauseIcon, mexIcon, 18 / 34, 18 / 40)
assertPauseCentered(pauseT2, mexT2, 18 / 36, 17 / 40)
assert(hasIcon(cells[2], 'upgrade-arrow.png', 0.35))
assert(hasIcon(cells[4], 'icon_structure2_mass_rest.dds', 1))
assert(hasIcon(cells[7], 'icon_structure3_mass_rest.dds', 0.35))
assert(not panel.hidden and not updater.frames and not updater.hitTest and selection == original and not ignored and not cached,
    'the enabled panel does not need frame updates when the tier badges are off')
assert(backdrop and not backdrop.hitTest and backdrop.Depth() + 2 < cells[1].Depth())
local countLabel
for _, child in ipairs(controls) do
    if child.parent == cells[1] and child.text == '2' then countLabel=child end
end
assert(countLabel and countLabel.Top() == cells[1].Top() + 2)
assert(cells[1].Height() == 90 and panel.Height() == 100)
transparency:Set(75)
assert(backdrop.alpha == 0.25 and backdrop.fill == 'canvas' and cells[1].fill == 'clear' and countLabel.alpha == 1)
for _, child in ipairs(controls) do assert(child.parent ~= backdrop) end
transparency:Set(100)
assert(backdrop.alpha == 0 and cells[1].fill == 'clear' and countLabel.alpha == 1)
transparency:Set(0)
assert(backdrop.alpha == 1 and cells[1].fill ~= 'clear')
transparency:Set(75)
assert(hasIcon(cells[1], 'icon_structure1_mass_rest.dds', 1))
local function click(index, modifiers)
    local cell=cells[index]
    assert(not panel.hidden and not cell.hidden and cell.hitTest)
    assert(cell:HandleEvent({Type='ButtonPress',Modifiers=modifiers}))
    assert(cell:HandleEvent({Type='ButtonRelease'}))
end
local function holdLeft(index)
    local cell = cells[index]
    postedDrag = nil
    local x, y = cell.Left() + 3, cell.Top() + 3
    assert(cell:HandleEvent({Type='ButtonPress', Modifiers={Left=true}, MouseX=x, MouseY=y, KeyCode=1}))
    return postedDrag, x, y
end
local left, top = panel.Left(), panel.Top()
local drag, x, y = holdLeft(1)
assert(drag)
drag:OnRelease(x + 1, y + 1)
assert(#selection == 2 and panel.Left() == left and drag.destroyed and not position.saves)
selection = {c}
drag, x, y = holdLeft(1)
drag:OnMove(x + 40, y + 30)
drag:OnRelease(x + 40, y + 30)
assert(panel.Left() == left + 40 and panel.Top() == top + 30 and selection[1] == c)
assert(position.saves == 1 and savedPosition.x == 140 and savedPosition.y == 80)
locked:Set(true)
assert(not holdLeft(1))
assert(cells[1]:HandleEvent({Type='ButtonRelease'}))
assert(#selection == 2 and panel.Left() == left + 40)
locked:Set(false)
drag = holdLeft(1)
locked:Set(true)
assert(drag.destroyed)
locked:Set(false)
panel.Left:Set(left)
panel.Top:Set(top)
selection = original

local function advance(delta)
    now=now+delta
    beat()
    updater:OnFrame(0.1)
end
local function arrow()
    for _, item in ipairs(controls) do
        local plate=item.parent
        if (plate == view or plate and plate.parent == view) and not item.hidden and not item.destroyed
            and not plate.hidden and not plate.destroyed
            and item.alpha ~= 0 and item.texture == '/mods/ClaretUI/textures/mexes/upgrade-arrow.png' then
            return plate, item
        end
    end
end
local function marker(tier, color)
    local texture='/mods/ClaretUI/textures/engineers/tier-' .. tostring(tier) .. '.png'
    for _, plate in ipairs(controls) do
        if plate.parent == view and not plate.hidden and not plate.destroyed and plate.alpha ~= 0
            and plate.texture == texture and (not color or color == plate.colorMask) then
            return plate
        end
    end
end
assert(not arrow())
do
    local game, commands = modules['/lua/ui/game/gamemain.lua'], modules['/lua/ui/game/commandmode.lua']
    local getSelected, selectUnits, discover = env.GetSelectedUnits, env.SelectUnits, env.UISelectionByCategory
    local setIgnore, cacheMode, restoreMode, warn = game.SetIgnoreSelection,
        commands.CacheAndClearCommandMode, commands.RestoreCommandMode, env.WARN
    local poison=setmetatable({}, {__tostring=function() error('formatter failed') end})
    local nonString=setmetatable({}, {__tostring=function() return {} end})
    local function scenario(fail, expected, firstWarning)
        local events, warnings, reads = {}, {}, 0
        selection=fail.previousNil and nil or (fail.previous or {a})
        if fail.previousNil then selection=nil end
        local previous=selection
        ignored=false; cached=false; commandMode='build'; modeData={name='ueb0101'}; order=nil
        if fail.background then commandMode,modeData=false,false end
        env.GetSelectedUnits=function()
            reads=reads+1
            if reads==1 and fail.snapshot then error('snapshot error') end
            return selection
        end
        commands.CacheAndClearCommandMode=function()
            table.insert(events,'cache')
            if fail.cacheBefore then error('cache before') end
            cached,cachedData=commandMode,modeData
            commandMode,modeData=false,false
            if fail.cacheAfter then error('cache after') end
            if fail.cacheReject then return false end
        end
        game.SetIgnoreSelection=function(value)
            local step=value and 'on' or 'off'
            table.insert(events,step)
            if fail[step..'Before'] then error(step..' before') end
            ignored=value
            if fail[step..'After'] then error(step..' after') end
            if fail[step..'Reject'] then return false end
        end
        env.UISelectionByCategory=function()
            table.insert(events,'discover')
            if fail.discoverBefore then error('discover before') end
            selection=candidates
            if fail.discoverPoison then error(poison) end
            if fail.discoverNonString then error(nonString) end
            if fail.discoverAfter then error('discover after') end
        end
        env.SelectUnits=function(units)
            table.insert(events,'selection')
            if fail.selectionBefore then error('selection before') end
            selection=units
            if fail.selectionPoison then error(poison) end
            if fail.selectionAfter then error('selection after') end
            if fail.selectionReject then return false end
        end
        commands.RestoreCommandMode=function()
            table.insert(events,'mode')
            if fail.modeBefore then error('mode before') end
            commandMode,modeData=cached,cachedData
            cached,cachedData=false,false
            if fail.modeAfter then error('mode after') end
        end
        env.WARN=function(message) table.insert(warnings,message) end
        if fail.background then now=now+2; beat()
        else env.RunKey('claret_mex_upgrade_T1_idle') end
        assert(table.concat(events,',')==expected, 'failure cleanup order: '..table.concat(events,','))
        assert(not order, 'failed discovery must not issue an upgrade from retained mexes')
        assert(warnings[1] and warnings[1]:find(firstWarning,1,true), 'first failure is retained for diagnosis')
        if fail.discoverAfter and not fail.selectionAfter and not fail.selectionBefore and not fail.selectionReject then
            assert(selection==previous, 'discovery failure restores the exact prior selection')
        end
        return warnings
    end
    scenario({snapshot=true},'', 'snapshot error')
    scenario({cacheBefore=true},'cache','cache before')
    scenario({cacheAfter=true},'cache','cache after')
    scenario({cacheReject=true},'cache','command mode cache')
    scenario({onBefore=true},'cache,on,off,mode','on before')
    scenario({onAfter=true},'cache,on,off,mode','on after')
    scenario({onReject=true},'cache,on,off,mode','selection suppression')
    scenario({discoverBefore=true},'cache,on,discover,selection,off,mode','discover before')
    scenario({discoverAfter=true},'cache,on,discover,selection,off,mode','discover after')
    scenario({discoverAfter=true,previousNil=true},'cache,on,discover,selection,off,mode','discover after')
    scenario({discoverAfter=true,previous={}},'cache,on,discover,selection,off,mode','discover after')
    scenario({discoverAfter=true,previous={{dead=true}}},'cache,on,discover,selection,off,mode','discover after')
    scenario({discoverPoison=true},'cache,on,discover,selection,off,mode','<unprintable error>')
    scenario({discoverNonString=true},'cache,on,discover,selection,off,mode','<unprintable error>')
    scenario({selectionPoison=true},'cache,on,discover,selection,off','<unprintable error>')
    local both=scenario({discoverAfter=true,selectionAfter=true,offAfter=true},
        'cache,on,discover,selection,off','discover after')
    assert(#both==4 and both[2]:find('selection after',1,true) and both[3]:find('off after',1,true)
        and both[4]:find('skipped',1,true), 'cleanup failures and skipped mode are separately reported')
    scenario({selectionBefore=true},'cache,on,discover,selection,off','selection before')
    scenario({selectionReject=true},'cache,on,discover,selection,off','selection restore')
    scenario({offBefore=true},'cache,on,discover,selection,off','off before')
    scenario({offReject=true},'cache,on,discover,selection,off','selection suppression restore')
    scenario({modeAfter=true},'cache,on,discover,selection,off,mode','mode after')
    scenario({modeBefore=true},'cache,on,discover,selection,off,mode','mode before')
    local priorCandidates=candidates
    candidates={unit(99,1,'t1','t2')}
    scenario({background=true,discoverAfter=true},'on,discover,selection,off','discover after')
    assert(countLabel.text=='2', 'failed background scan retains known mexes and excludes new candidates')
    candidates=priorCandidates
    env.GetSelectedUnits, env.SelectUnits, env.UISelectionByCategory = getSelected, selectUnits, discover
    game.SetIgnoreSelection, commands.CacheAndClearCommandMode, commands.RestoreCommandMode = setIgnore, cacheMode, restoreMode
    env.WARN=warn
    selection=original; ignored=false; cached,cachedData=false,false; commandMode,modeData=false,false
end
env.RunKey('claret_mex_select_T1_idle')
assert(#selection == 2)
click(1,{Right=true})
assert(#selection == 1 and selection[1] == a)
local selected=selection
click(1,{Right=true,Ctrl=true})
assert(#order == 1 and order[1] == a and selection == selected)
assert(not a.paused)
env.RunKey('claret_mex_select_T3_idle')
assert(selection == selected)
a.focus,a.progress,a.fraction=target,0,0.7
candidates={b,c}
advance(1)
assert(not arrow() and not updater.frames, 'the saved arrow switch no longer starts map rendering in Mex')
a.fraction=1
a.progress=0.4
advance(0.3)
assert(not arrow(), 'an active panel upgrade does not create a map arrow')
local targetB=unit(5,2,'t2','t3')
targetB.fraction=0.2
b.focus,b.progress=targetB,0.2
advance(0.3)
local progressWidths={}
for _, track in ipairs(controls) do
    if track.parent == cells[3] and track.hidden == false and track.fill == 'border' then
        for _, fill in ipairs(controls) do
            if fill.parent == track then table.insert(progressWidths,fill.Width()) end
        end
    end
end
assert(#progressWidths == 2 and progressWidths[1] == 18 and progressWidths[2] == 9)
click(3,{Left=true,Ctrl=true})
assert(#selection == 1 and selection[1] == a, 'Ctrl+left selects the most progressed')
click(3,{Right=true,Ctrl=true})
assert(#paused == 1 and paused[1] == b and not a.paused, 'Ctrl+right pauses the least progressed')
b.focus,b.progress,b.paused=nil,0,false
click(3,{Right=true})
assert(#paused == 1 and paused[1] == a and a.paused)
advance(0.3)
assert(not arrow(), 'a paused panel upgrade does not create a map arrow')
click(2,{Right=true,Ctrl=true})
assert(not a.paused)
b.pos=nil
options.mexOverlay.value=true
advance(0.3)
local activePlate=assert(marker(1,'white'), 'the upgrading extractor keeps a white digit')
assert(marker(2,'white'))
local panelWidth = panel.Width()
options.mexOverlayScale.value = 200
updater:OnFrame(0.01)
assert(activePlate.Width() == 36 and panel.Width() == panelWidth)
options.mexOverlayScale.value = 50
updater:OnFrame(0.01)
assert(activePlate.Width() == 9)
options.mexOverlayScale.value = 100
updater:OnFrame(0.01)
assert(not arrow(), 'the tier badge does not contain an upgrade arrow')
local x = activePlate.Left()
a.pos.x = a.pos.x + 7
updater:OnFrame(0.01)
assert(activePlate.Left() == x + 7, 'the badge follows the unit projection')
a.paused=true
advance(0.3)
assert(marker(1,'white') == activePlate, 'a paused upgrade keeps its white tier digit')
a.paused=false
advance(0.3)
env.SetVisible(env,false)
assert(panel.hidden and updater.frames and marker(1,'white') and not arrow(),
    'tier markers stay active when the panel is disabled')
options.mexOverlay:Set(false)
updater:OnFrame(0.01)
assert(marker(1,'white') == activePlate and activePlate.alpha < 1, 'disabling badges fades them out')
updater:OnFrame(0.15)
assert(panel.hidden and not updater.frames and not arrow() and not marker(1),
    'tracking stops when the panel and tier badges are disabled')
options.mexOverlay:Set(true)
updater:OnFrame(0.01)
assert(panel.hidden and updater.frames and marker(1,'white') and not arrow(),
    'enabling badges restarts tracking without showing the panel')
env.SetVisible(env,true)
activePlate=assert(marker(1,'white'))
local fill
for _, control in ipairs(controls) do
    if control.parent == activePlate and control.texture == '/mods/ClaretUI/textures/mexes/tier-progress-1.png' then fill=control end
end
assert(activePlate.Height() == 18 and fill.Height() == 7 and not fill.hidden)
assert(fill.colorMask == 'green' and fill.Depth() > activePlate.Depth())
assert(fill.alpha == activePlate.alpha, 'the mask fades together with the badge')
for _, sample in ipairs({{0, 1}, {0.01, 1}, {0.5, 9}, {1, 18}, {0.4, 7}}) do
    a.progress=sample[1]
    advance(0.3)
    assert(not fill.hidden and activePlate.colorMask == 'white', 'green progress starts immediately behind a white digit')
    assert(fill.Height() == sample[2] and fill.Bottom() == activePlate.Bottom())
    assert(fill.Left() == activePlate.Left() and fill.Width() == activePlate.Width())
    assert(fill.uv[1] == 0 and fill.uv[2] == 1 - sample[2] / 18 and fill.uv[3] == 1 and fill.uv[4] == 1)
end
options.mexOverlayScale.value=150
updater:OnFrame(0.01)
assert(activePlate.Width() == 27 and fill.Width() == 27 and fill.Height() == 10 and fill.Bottom() == activePlate.Bottom())
assert(fill.uv[2] == 1 - 10 / 27)
options.mexOverlayScale.value=100
updater:OnFrame(0.01)
panel.Left:Set(830)
panel.Top:Set(80)
scale:Set(200)
assert(panel.Width() == 680 and panel.Left() == 520 and panel.Top() == 80)
assert(cells[1].Width() == 88 and activePlate.Width() == 18)
assertPauseCentered(pauseIcon, mexIcon, 18 / 34, 18 / 40)
assertPauseCentered(pauseT2, mexT2, 18 / 36, 17 / 40)
local track, progress
for _, child in ipairs(controls) do
    if child.parent == cells[3] and not child.hidden then
        for _, fill in ipairs(controls) do
            if fill.parent == child and fill.fill == 'green' then track,progress=child,fill end
        end
    end
end
assert(track and progress and hasIcon(cells[3], 'icon_structure1_mass_rest.dds', 1))
assert(progress.Left() == track.Left() and progress.Right() - progress.Left() == 28)
assert(progress.Right() <= track.Right() and track.Right() <= cells[3].Right())
scale:Set(50)
assert(panel.Width() == 170 and panel.Left() == 520 and panel.Top() == 80)
assert(progress.Right() - progress.Left() == 7 and progress.Right() <= track.Right())

order=nil
click(4,{Left=true,Ctrl=true})
assert(#order == 1 and order[1] == c, 'an uncapped T2 mex accepts a manual upgrade')
c.mass=3
advance(0.3)
assert(marker(2,'white') and not marker(2,'red'))
click(4,{Left=true,Ctrl=true})
assert(#order == 1 and order[1] == c, 'a capped T2 mex accepts a manual upgrade')
a.focus,a.progress=nil,0.9
advance(0.3)
assert(not arrow(), 'the tier and progress remain independent of the upgrade arrow')
updater:OnFrame(0.15)
assert(marker(1,'white') == activePlate and not arrow() and fill.hidden and track.hidden)
a.focus,a.progress=target,0.9
advance(0.3)
assert(marker(1,'white') == activePlate and not fill.hidden and fill.Height() == 16)
a.dead=true
target.fraction=1
c.pos=nil
advance(1)
assert(not marker(1))
local newTier = assert(marker(2,'white'))
assert(newTier.Left() == target.pos.x - newTier.Width() / 2)
target.dead=true
c.pos=nil
advance(1)
assert(not marker(2))

-- Enter dynamic mode while the feature is live. Only the populated cells
-- stay visible, and the cells keep their own input and progress.
assert(diagnosticLogs == 0 and censuses == 0 and not layoutLog, 'Normal mode neither logs nor computes a diagnostic census')
diagnostics=true
b.dead=true
advance(1)
assert(diagnosticLogs > 0 and censuses > 0, 'Enabling the Core probe logs the next sampled census')
scale:Set(100)
local function assertLayout(visible)
    local current, currentBackdrop = {}, nil
    for _, item in ipairs(controls) do
        if not item.destroyed and item.parent == panel then
            if item.HandleEvent then table.insert(current,item) else currentBackdrop=item end
        end
    end
    table.sort(current,function(a,b) return a.Left() < b.Left() end)
    local count, slots = 0, ''
    for id = 1, 7 do
        if visible[id] then
            count = count + 1
            slots = slots .. tostring(id)
            local cell = assert(current[count])
            cells[id] = cell
            assert(not cell.hidden and cell.hitTest)
            assert(cell.Left() == panel.Left() + 4 + (count - 1) * 48)
        else
            assert(not cells[id] or cells[id].destroyed, 'Excluded cells have no controls or hit area')
            cells[id] = nil
        end
    end
    assert(#current == count and layoutLog:find('slots=' .. slots,1,true),
        'Expected panel slots ' .. slots .. ', got ' .. layoutLog)
    if count == 0 then
        assert(panel.hidden and panel.Width() == 0 and updater.frames and not currentBackdrop)
    else
        local width = 4 + count * 48
        assert(not panel.hidden and panel.Width() == width)
        assert(currentBackdrop.Width() == width and currentBackdrop.fill == 'canvas' and currentBackdrop.alpha == 0.25)
    end
end
mode:Set('dynamic')
assertLayout({[4]=true})
click(4,{Left=true})
assert(#selection == 1 and selection[1] == c)
c.dead=true
advance(1)
assertLayout({})

local newMex, newTarget = unit(6,1,'t1','t2'), unit(7,2,'t2','t3')
newTarget.fraction=0.25
newMex.focus,newMex.progress=newTarget,0.25
candidates={newMex}
advance(1)
assertLayout({[3]=true})
assert(not arrow(), 'the adaptive panel does not draw upgrade arrows on the map')
click(3,{Right=true})
assert(newMex.paused)
advance(0.2)
assertLayout({[2]=true})
click(2,{Right=true})
assert(not newMex.paused)

local t3=unit(8,3,'t3')
candidates={newMex,t3}
advance(1)
assertLayout({[3]=true,[7]=true})
newMex.focus=nil
advance(0.2)
assertLayout({[1]=true,[7]=true})
newMex.focus=newTarget
advance(0.2)
assertLayout({[3]=true,[7]=true})
newMex.dead=true
newTarget.fraction=1
advance(0.2)
assertLayout({[4]=true,[7]=true})
newTarget.dead=true
advance(0.2)
assertLayout({[7]=true})
click(7,{Left=true})
assert(#selection == 1 and selection[1] == t3)

t3.dead=true
advance(0.2)
assertLayout({})
mode:Set('static')
assertLayout({true,true,true,true,true,true,true})
mode:Set('dynamic')
assertLayout({})
env.SetVisible(env,false)
mode:Set('static')
env.SetVisible(env,true)
assertLayout({true,true,true,true,true,true,true})

diagnostics=false
local previousLogs, previousCensuses, previousLayout = diagnosticLogs, censuses, layoutLog
mode:Set('dynamic')
advance(0.2)
assert(panel.hidden and updater.frames, 'With diagnostics off, the empty adaptive panel hides and markers keep updating')
assert(diagnosticLogs == previousLogs and censuses == previousCensuses and layoutLog == previousLayout,
    'Disabling the Core probe stops diagnostics in the same live session')
env.SetVisible(env,false)
assert(panel.hidden and updater.frames, 'markers remain enabled even after all mexes disappear')
cleanup()
assert(panel.destroyed and updater.destroyed and not beat and not scale.OnChanged.callback and not mode.OnChanged.callback and not locked.OnChanged.callback and not transparency.OnChanged.callback and not options.mexOverlay.OnChanged.callback and not options.mexNumbers.OnChanged.callback)
local newPanelIndex = #controls + 1
options.mexPanelPosition = option(savedPosition)
cleanup=StartMexes()
env.SetVisible(env,true)
local restored = controls[newPanelIndex]
assert(restored.Left() == 140 and restored.Top() == 80 and position.saves == 1)
cleanup()
-- Cold start with shipped defaults: panel off, badges on, arrows off.
local cold = unit(10,1,'t1','t2')
candidates = {cold}
options.mexOverlay.value, options.mexNumbers.value = true, false
local firstColdControl = #controls + 1
cleanup=StartMexes()
local coldPanel, coldUpdater = controls[firstColdControl], nil
for _, item in ipairs(controls) do
    if not item.destroyed and item.parent == status and item.OnFrame then coldUpdater=item end
end
local beforeDiscovery = discoveryCalls
env.SetVisible(env,false)
coldUpdater:OnFrame(0.075)
assert(coldPanel.hidden and coldUpdater.frames and marker(1,'white'),
    'the default badge fades in at cold start while the panel stays hidden')
assert(marker(1,'white').alpha == 0.5, 'the tier itself uses the 150 ms fade')
assert(discoveryCalls == beforeDiscovery + 1, 'cold startup discovers only once')
local previousSelection = selection
env.RunKey('claret_mex_select_T1_idle')
assert(selection == previousSelection, 'panel hotkeys remain inactive in marker-only mode')
options.mexOverlay:Set(false)
coldUpdater:OnFrame(0.15)
assert(not coldUpdater.frames and coldPanel.hidden)
local stopped = discoveryCalls
now = now + 2
beat()
assert(discoveryCalls == stopped, 'no background discovery while panel and markers are disabled')
cleanup()
print('Mex panel visibility, restored drag location, actions and marker transitions passed')

-- Separate default marker-only runs while stock Alt owns its native cache.
-- The setter/getter above emulate the one-slot mode/modeData contract, not FAF input.
do
    local commands=modules['/lua/ui/game/commandmode.lua']
    for _,state in ipairs({{'build',{name='ueb0101'}},{'order',{name='RULEUCC_Repair'}}}) do
        options.mexOverlay.value,options.mexNumbers.value=true,false
        local first,second=unit(101,1,'t1','t2'),unit(102,1,'t1','t2')
        candidates={first,second}
        local previous={cold};selection=previous
        commandMode,modeData=state[1],state[2]
        commands.CacheAndClearCommandMode() -- stock Alt pressed, no actual click
        local checks,cacheBefore,restoreBefore=discoveryCalls,cacheCalls,restoreCalls
        cleanup=StartMexes()
        env.SetVisible(env,false)
        now=now+2; beat()
        assert(discoveryCalls>checks and selection==previous and not ignored and not commandMode,
            'the badge-only scan must still run while Alt temporarily clears the mode')
        assert(cacheCalls==cacheBefore and restoreCalls==restoreBefore and cached==state[1] and cachedData==state[2],
            'Mex badge discovery must not touch the cache owned by the native Alt gesture')
        commands.RestoreCommandMode() -- stock Alt released; no intervening click
        assert(commandMode==state[1] and modeData==state[2], 'restore exact build/repair mode data after badge scan')
        cleanup()
        commandMode,modeData,cached,cachedData=false,false,false,false
    end
    -- Explicit player action retains the former active-mode acquisition path.
    options.mexOverlay.value=true
    local first,second=unit(201,1,'t1','t2'),unit(202,1,'t1','t2')
    candidates={first,second}
    cleanup=StartMexes()
    env.SetVisible(env,true)
    local previous={cold};selection=previous
    local placement={name='ueb0101'}
    commandMode,modeData='build',placement
    order=nil
    local cb,rb=cacheCalls,restoreCalls
    env.RunKey('claret_mex_upgrade_T1_idle')
    assert(order and #order==2 and order[1]==first and order[2]==second and selection==previous,
        'manual upgrade of both T1 mexes remains available')
    assert(cacheCalls==cb+1 and restoreCalls==rb+1 and lastRestore==true
        and commandMode=='build' and modeData==placement,'the explicit active-mode lease is restored exactly once')
    cleanup()
end
print('PASS: marker-only Mex scans preserve the native Alt cache; explicit active-mode upgrades keep their lease')
