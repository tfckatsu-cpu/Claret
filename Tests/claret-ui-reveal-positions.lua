local created, destroyed, pending = {}, 0, nil
local now = 5
local fonts, textures = {}, {}
local function option(value)
    local listeners = {}
    local obj = {value=value, OnChanged={}}
    function obj:Get() return self.value end
    function obj:Set(v) self.value=v; for _,fn in ipairs(listeners) do fn(self, v) end end
    function obj.OnChanged:Add(fn) table.insert(listeners,fn) end
    function obj.OnChanged:Remove(fn) for i,v in ipairs(listeners) do if v==fn then table.remove(listeners,i); return end end end
    return obj
end
local function prop(value)
    return setmetatable({Set=function(self, v) self.value=v end, value=value or 0}, {
        __call=function(self)
            local value=self.value
            if type(value)=='function' or type(value)=='table' then return value() end
            return value
        end,
    })
end
local function control(parent)
    local c = {parent=parent, Left=prop(), Right=prop(), Top=prop(), Bottom=prop(), Width=prop(), Height=prop(), Depth=prop()}
    c.Left:Set(function() return c.Right()-c.Width() end)
    c.Top:Set(function() return c.Bottom()-c.Height() end)
    c.Right:Set(function() return c.Left()+c.Width() end)
    c.Bottom:Set(function() return c.Top()+c.Height() end)
    c.Width:Set(function() return c.Right()-c.Left() end)
    c.Height:Set(function() return c.Bottom()-c.Top() end)
    function c:EnableHitTest() end
    function c:DisableHitTest() end
    function c:Hide() self.hidden=true end
    function c:Show() self.hidden=false end
    function c:SetNeedsFrameUpdate(v) self.updating=v end
    function c:SetSolidColor(value) self.color=value end
    function c:SetAlpha(value) self.alpha=value end
    function c:SetColor(value) self.textColor=value end
    function c:SetDropShadow(value) self.dropShadow=value end
    function c:SetTexture(path) self.texture=path; table.insert(textures,path) end
    function c:Destroy() destroyed=destroyed+1; self.destroyed=true end
    table.insert(created,c); return c
end
local layout = setmetatable({}, {__call=function(self, control) self.current=control; return self end,
    __index={
        AtLeftTopIn=function(self, parent, x, y)
            self.current.Left:Set(function() return parent.Left()+x end)
            self.current.Top:Set(function() return parent.Top()+y end)
            return self
        end,
        Width=function(self, value) self.current.Width:Set(value); return self end,
        Height=function(self, value) self.current.Height:Set(value); return self end,
    }})
local view = control()
view.Left:Set(100); view.Top:Set(200); view.Width:Set(800); view.Height:Set(600)
local projected, projectedXs, projectedByX
function view:Project(pos)
    projectedXs[pos[1]]=true
    if projectedByX then return projectedByX[pos[1]] end
    return projected
end
local world = {viewLeft=view}
local scenario = {save='live-save', Options={TeamSpawn='random', ScenarioFile='preview-scenario',
    Ratings={['Enemy name']=1467.6, ARMY_2=999}}}
local markers = {ARMY_1={position={1,2,3}}, ARMY_2={position={4,5,6}}, ARMY_4={position={8,9,10}}}
local previewMarkers = {ARMY_1={position={11,2,3}}, ARMY_2={position={14,5,6}}, ARMY_3={position={15,8,9}},
    ARMY_4={position={18,8,9}}, ['East start']={position={17,8,9}},
    ARMY_99={position={19,8,9}}, BROKEN={position={0,0}}}
local publicMap = {save='preview-save', Configurations={standard={teams={
    {name='FFA', armies={'ARMY_1', 'ARMY_2', 'East start', 'ARMY_3', 'ARMY_4', 'ARMY_2', 'MISSING', 'BROKEN'}},
}}}}
local staticOnly, mapLoads = false, 0
local ownPosition
local language, listeners = 'en', {}
local localized = {}
assert(loadfile('../mods/ClaretUI/modules/LocalizationStrings.lua','t',localized))()
local labels = {}
local enemy = {name='ARMY_2', nickname='Enemy name', color='red', faction=1, human=true}
local secondEnemy
local env = setmetatable({
    ReUI={UI={FloorLayouter=function() return layout end}, ClaretCore={Localization={
        Text=function(key) return localized.Strings[language][key] end,
        Subscribe=function(owner, fn) listeners[owner]=fn end,
        Unsubscribe=function(owner) listeners[owner]=nil end,
    }}},
    import=function(path)
        if path == '/lua/maui/group.lua' then return {Group=control} end
        if path == '/lua/maui/bitmap.lua' then return {Bitmap=control} end
        if path == '/lua/ui/game/worldview.lua' then return world end
        if path == '/lua/ui/maputil.lua' then return {
            LoadScenarioInfoFile=function(name)
                assert(name=='preview-scenario', 'load the static map preview, not live session data')
                mapLoads=mapLoads+1
                return publicMap
            end,
            GetArmiesFromScenario=function(map) return map.Configurations.standard.teams[1].armies end,
        } end
        if path == '/lua/maui/layouthelpers.lua' then return {GetPixelScaleFactor=function() return 1 end} end
        if path == '/mods/ClaretCore/modules/Theme.lua' then
            return {Colors={text='light', hudValue='white'},
                Metrics={label=13, secondaryText=14, caption=12}}
        end
        if path == '/lua/ui/uiutil.lua' then
            return {CreateText=function(parent, text, size, font)
                table.insert(labels,text)
                table.insert(fonts,size)
                local c=control(parent)
                c.markerText=text
                c.markerFont=font
                c.Width:Set(text==enemy.nickname and 150 or #text * 6)
                c.Height:Set(12)
                return c
            end}
        end
        error(path)
    end,
    SessionGetScenarioInfo=function() return scenario end, GetFocusArmy=function() return 1 end,
    doscript=function(path,data)
        if path=='/lua/dataInit.lua' then return end
        assert(not staticOnly or path=='preview-save', 'hidden modes may only read static map positions')
        data.Scenario={MasterChain={_MASTERCHAIN_={Markers=path=='preview-save' and previewMarkers or markers}}}
    end,
    GetArmiesTable=function()
        return {armiesTable={[1]={name='ARMY_1'},[2]=enemy,[3]={name='ARMY_4', nickname='Ally'},[4]=secondEnemy}}
    end,
    GetArmyAvatars=function()
        if not ownPosition then return {} end
        return {{GetArmy=function() return 1 end, IsInCategory=function(_, category) return category=='COMMAND' end,
            GetPosition=function() return ownPosition end}}
    end,
    IsAlly=function(a,b) return b==3 end,
    GetFrame=function() return view end,
    ForkThread=function(f) pending=f; return {} end, KillThread=function() end, WaitSeconds=function() end,
    GetGameTimeSeconds=function() return now end, Vector=function(x,y,z) return {x,y,z} end, WARN=function(s) error(s) end,
}, {__index=_G})
assert(loadfile('../mods/ClaretUI/modules/features/RevealPositions.lua','t',env))()
local function start(spawn, time)
    now=time or 5; scenario.Options.TeamSpawn=spawn
    projected, projectedByX={x=20,y=30}, nil
    projectedXs={}
    labels={}; fonts={}; textures={}; created={}; destroyed=0
    local cleanup, bindings = nil, {}
    local scope={Own=function(_,c) return c end, Defer=function(_,f) cleanup=f end,
        Bind=function(_,event,fn) event:Add(fn); table.insert(bindings,{event,fn}) end}
    local options={revealPositionsDuration=option(0), revealPositionsScale=option(100), revealPositionsFillTransparency=option(20)}
    env.Start(nil,scope,false,options); env.SetVisible(nil,true); pending()
    local updater=created[1]
    local function finish() cleanup(); for _,b in ipairs(bindings) do b[1]:Remove(b[2]) end end
    return options,updater,finish
end
local opts,updater,finish
staticOnly=true
local ringPath='/textures/ui/common/game/marker/ring_nuke04.dds'
local platePath='/mods/ClaretUI/textures/spawn-plate.png'
for _, mode in ipairs({'random', 'balanced', 'balanced_flex'}) do
    opts,updater,finish=start(mode)
    assert(#labels==3 and #textures==6 and updater.updating, 'show all three valid public slots in ' .. mode)
    updater.OnFrame()
    assert(projectedXs[14] and projectedXs[15] and projectedXs[17] and not projectedXs[19]
        and not projectedXs[1] and not projectedXs[4] and not projectedXs[11] and not projectedXs[18],
        'show public enemy and empty slots, excluding own and allied slots when no shuffle applies')
    for i, label in ipairs(labels) do
        assert(label=='Spawn' and textures[2*i-1]==platePath and textures[2*i]==ringPath,
            'slots share a neutral label, plate and icon regardless of occupancy')
    end
    finish()
    assert(not next(listeners), 'remove each match localization listener at teardown')
end
scenario.Options.RandomPositionGroups={[2]={1,2,4}, [4]={3}}
opts,updater,finish=start('random')
updater.OnFrame()
assert(#labels==2 and projectedXs[15] and projectedXs[17] and not projectedXs[11]
    and not projectedXs[14] and not projectedXs[18], 'hide a mixed pool containing an unresolved friendly army')
finish()
scenario.Options.RandomPositionGroups={{1,2}, {3}, {4}}
ownPosition=previewMarkers.ARMY_2.position
opts,updater,finish=start('balanced')
updater.OnFrame()
assert(#labels==3 and projectedXs[11] and not projectedXs[14] and not projectedXs[18],
    'exclude the local commander’s actual start, not its pre-shuffle slot')
finish()
opts,updater,finish=start('balanced', 10)
updater.OnFrame()
assert(#labels==2 and not projectedXs[11] and not projectedXs[14],
    'do not use current commander position as the start when enabled late')
finish()
ownPosition=nil
scenario.Options.RandomPositionGroups=nil
opts,updater,finish=start('random')
updater.OnFrame()
local ring, plate
for _, c in ipairs(created) do
    if not ring and c.texture==ringPath then ring=c end
    if not plate and c.texture==platePath then plate=c end
    assert(c.color~='red', 'anonymous markers have no army-color accent')
end
assert(ring and ring.Width()==32 and ring.Height()==32 and ring.Left()+16==120 and ring.Top()+16==230,
    'place the larger ring directly on the projected spawn')
opts.revealPositionsFillTransparency:Set(50)
assert(plate and plate.alpha==0.5 and ring.alpha==1, 'only the nameplate follows background transparency')
assert(ring.parent:HandleEvent({Type='ButtonPress'}), 'dismiss a single anonymous marker')
language='ru'
for _, refresh in pairs(listeners) do refresh() end
assert(#labels==5 and labels[4]=='Спавн' and labels[5]=='Спавн', 'refresh language without restoring a dismissed marker')
opts.revealPositionsScale:Set(50)
assert(#labels==7 and fonts[7]==6.5, 'scaling also keeps the dismissed marker hidden')
for _, c in ipairs(created) do
    if c.texture==ringPath and not c.parent.destroyed then assert(c.Width()==16, 'ring scales with its label') end
end
opts.revealPositionsDuration:Set(60)
now=60; updater.OnFrame()
assert(not updater.updating, 'anonymous markers follow the existing game-time expiry')
finish()
language='en'
publicMap.hidePreviewMarkers=true
opts,updater,finish=start('random')
assert(#labels==0 and not updater.updating, 'respect maps that hide start markers in the lobby preview')
finish()
publicMap.hidePreviewMarkers=nil
scenario.Options.ScenarioFile=nil
opts,updater,finish=start('random')
assert(#labels==0 and not updater.updating, 'skip hidden slots if no public map definition is available')
finish()
scenario.Options.ScenarioFile='preview-scenario'
staticOnly=false
local beforeFixed=mapLoads
opts,updater,finish=start('fixed')
assert(mapLoads==beforeFixed, 'fixed starts do not need to load the separate preview definition')
assert(#labels==2 and labels[1]=='Enemy name' and labels[2]=='1468', 'round the rating for the army nickname, not slot name')
local iconPath='/mods/ClaretUI/textures/factionmarks/aeon.dds'
assert(#textures==2 and textures[1]==platePath and textures[2]==iconPath, 'use one texture for the plate and one for the emblem')
assert(fonts[1]==14 and fonts[2]==12, 'keep the name larger than the rating')
local accent, background, label, icon, rating
for _, c in ipairs(created) do
    if c.color=='red' then accent=c end
    if c.markerText=='Enemy name' then label=c end
    if c.markerText=='1468' then rating=c end
    if c.texture==iconPath then icon=c end
    if c.texture==platePath then background=c end
end
assert(background and label and icon and rating and accent, 'long names get the wide plate for both text rows')
for _, c in ipairs(created) do
    assert(c.parent~=background, 'the background is a single bitmap with no overlapping children')
    assert(type(c.Left())=='number' and type(c.Right())=='number' and type(c.Top())=='number' and type(c.Bottom())=='number',
        'MAUI must be able to read geometry before OnFrame')
end
local firstMarker=label.parent
assert(firstMarker.hidden, 'wait for the first valid projection before showing the marker')
projected=nil
updater.OnFrame()
assert(firstMarker.hidden)
projected={x=20,y=30}
updater.OnFrame()
assert(not firstMarker.hidden and icon.Left()+15==120 and icon.Top()+15==230, 'anchor the emblem on the projected start')
assert(background.Left()==firstMarker.Left() and background.Right()==firstMarker.Right(),
    'one plate covers the entire width of the marker')
assert(background.Left()<icon.Left() and icon.Right()<label.Left() and label.Right()<background.Right()
    and background.Top()<rating.Top() and label.Bottom()<background.Bottom(), 'one padded plate contains the icon and both text lines')
assert(rating.Left()==label.Left() and label.Top()-rating.Bottom()==1 and rating.textColor=='light'
    and label.textColor=='white', 'keep the rating close to the name with lower emphasis')
assert(accent.Width()==2 and accent.Height()==12 and accent.Right()<icon.Left(), 'a small vertical accent carries the army color')
assert(icon.Width()==30 and icon.Height()==30 and icon.alpha==1, 'faction icon has room for its outline and stays opaque')
assert(background.alpha==0.8, 'new badges show the whole plate by default')
opts.revealPositionsFillTransparency:Set(50)
assert(background.alpha==0.5 and icon.alpha==1 and destroyed==0,
    'transparency updates only the plate, without recreating the badge')
opts.revealPositionsFillTransparency:Set(0)
assert(background.alpha==1 and icon.alpha==1, 'opaque fills do not affect the icon')
opts.revealPositionsFillTransparency:Set(100)
assert(background.alpha==0 and icon.alpha==1, 'a saved fully transparent setting still hides the entire plate')
assert(label.markerFont=='Arial Bold' and label.dropShadow and rating.markerFont=='Arial Bold' and rating.dropShadow,
    'names and ratings use bold text with shadow on the transparent plate')
opts.revealPositionsScale:Set(150)
assert(fonts[3]==21 and fonts[4]==18 and destroyed==1, 'scale must recreate both text rows at the new size')
for _, c in ipairs(created) do if c.color=='red' then accent=c end end
assert(accent.Width()==3 and accent.Height()==18, 'accent scales with the marker')
opts.revealPositionsDuration:Set(60)
now=59; updater.OnFrame(); assert(updater.updating)
now=60; updater.OnFrame(); assert(not updater.updating and destroyed==3, 'hide at one minute')
env.SetVisible(nil,false); env.SetVisible(nil,true); assert(not updater.updating, 'expired marker must not reappear')
opts.revealPositionsDuration:Set(300); assert(updater.updating, 'longer duration restores non-dismissed markers')
now=300; updater.OnFrame(); assert(not updater.updating)
opts.revealPositionsDuration:Set(600); assert(updater.updating)
now=600; updater.OnFrame(); assert(not updater.updating)
opts.revealPositionsDuration:Set(0); assert(updater.updating, 'never restores markers')
opts.revealPositionsScale:Set(50); assert(fonts[#fonts]==6)
opts.revealPositionsScale:Set(200); assert(fonts[#fonts]==24)
opts.revealPositionsScale:Set(135)
local markerText, markerRating, markerIcon, markerLine
for _, c in ipairs(created) do
    if c.markerText=='Enemy name' then markerText=c end
    if c.markerText=='1468' then markerRating=c end
    if c.texture=='/mods/ClaretUI/textures/factionmarks/aeon.dds' then markerIcon=c end
    if c.color=='red' then markerLine=c end
end
assert(markerText and markerIcon and markerLine)
assert(markerText.Left()==math.floor(markerText.Left()) and markerText.Top()==math.floor(markerText.Top()), 'text position is pixel-aligned')
assert(markerRating.Left()==math.floor(markerRating.Left()) and markerRating.Top()==math.floor(markerRating.Top()), 'rating is pixel-aligned')
assert(markerIcon.Right()==math.floor(markerIcon.Right()) and markerIcon.Top()==math.floor(markerIcon.Top()), 'icon position is pixel-aligned')
assert(markerLine.Top()==math.floor(markerLine.Top()), 'army accent is pixel-aligned')
local marker
for _, item in ipairs(created) do if item.HandleEvent then marker=item end end
assert(marker and marker:HandleEvent({Type='ButtonPress'}))
assert(not updater.updating, 'dismissed last marker stops updates')
opts.revealPositionsScale:Set(100)
assert(not updater.updating, 'scaling does not restore dismissed markers')
finish()
opts,updater,finish=start('random_reveal'); assert(#labels==0); finish()
for _, mode in ipairs({'balanced_reveal', 'balanced_flex_reveal'}) do
    opts,updater,finish=start(mode)
    assert(#labels==0 and not updater.updating, 'built-in reveal modes do not get duplicate rated markers')
    finish()
end
enemy.human=false
opts,updater,finish=start('fixed')
updater.OnFrame()
assert(#labels==1 and labels[1]=='Enemy name' and created[2].Height()==32 and created[2].Top()==214,
    'AI does not show the lobby rating or reserve an empty row; the nameplate anchor stays in place')
finish()
enemy.human=true
for _, ratings in ipairs({{}, {['Enemy name']='1400'}, {['Enemy name']=0/0}, {['Enemy name']=math.huge}, false}) do
    scenario.Options.Ratings=ratings
    opts,updater,finish=start('fixed')
    assert(#labels==1 and labels[1]=='Enemy name', 'missing or malformed rating leaves a name-only marker')
    finish()
end
scenario.Options.Ratings={['Enemy name']=0}
opts,updater,finish=start('fixed')
assert(#labels==2 and labels[2]=='0', 'a real zero rating is displayed')
finish()

secondEnemy={name='ARMY_5', nickname='Another enemy', color='blue', faction=2, human=true}
markers.ARMY_5={position={12,0,10}}
opts,updater,finish=start('fixed')
opts.revealPositionsFillTransparency:Set(100)
local firstName, firstRating, secondName, firstIcon, secondIcon
for _, c in ipairs(created) do
    if c.markerText==enemy.nickname then firstName=c end
    if c.markerText=='0' then firstRating=c end
    if c.markerText==secondEnemy.nickname then secondName=c end
    if c.texture==iconPath then firstIcon=c end
    if c.texture=='/mods/ClaretUI/textures/factionmarks/cybran.dds' then secondIcon=c end
end
assert(firstName and firstRating and secondName and firstIcon and secondIcon)
projectedByX={[4]={x=320,y=250},[12]={x=390,y=250}}
updater.OnFrame()
assert(firstName.Right()<firstIcon.Left() and firstRating.Left()==firstName.Left(),
    'move the name and rating together to the left when the next icon occupies the default label')
assert(firstIcon.Left()+15==420 and secondIcon.Left()+15==490 and secondName.Left()>secondIcon.Right(),
    'keep both icons on their projected starts')

projectedByX={[4]={x=320,y=201},[12]={x=320,y=235}}
updater.OnFrame()
assert(firstName.Left()>firstIcon.Right() and secondName.Right()<secondIcon.Left(),
    'separate captions whose rows would touch even though they clear both icons')

projectedByX={[4]={x=24,y=25},[12]={x=85,y=25}}
updater.OnFrame()
assert(firstRating.Top()>firstIcon.Bottom() and firstName.Left()>=view.Left(),
    'try the space below the icon when the view edge prevents placing the label on the left')
assert(firstName.Top()>secondName.Bottom(), 'both enemy names stay readable in the crowded corner')

projectedByX={[4]={x=220,y=120},[12]={x=600,y=120}}
updater.OnFrame()
assert(firstName.Left()>firstIcon.Right() and firstRating.Left()==firstName.Left(),
    'return to the default placement when the starts separate')
projectedByX[4]={x=790,y=120}
projectedByX[12]={x=350,y=120}
updater.OnFrame()
assert(firstName.Right()<firstIcon.Left(), 'flip the label at the right edge even without a neighboring marker')
projectedByX[4]=nil
updater.OnFrame()
assert(firstName.parent.hidden and not secondName.parent.hidden, 'hide a marker when its projection disappears')
projectedByX[4]={x=220,y=120}
updater.OnFrame()
assert(not firstName.parent.hidden and firstName.Right()<firstIcon.Left(),
    'restore a marker and resolve its placement when it returns to view')
assert(firstName.parent:HandleEvent({Type='ButtonPress'}) and not secondName.parent.destroyed,
    'dismissing a moved label only removes its own marker')
finish()
print('PASS: anonymous public spawn slots, fixed-start ratings, projection, localization, scaling, transparency and teardown')
print('PASS: collision-aware captions, view edges, stable emblem anchors and dismissal')
