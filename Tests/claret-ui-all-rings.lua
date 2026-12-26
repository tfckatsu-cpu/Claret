-- Exercise the FAF cursor and native rendering entry points through small stubs.
table.getn = table.getn or function(items) return #items end
local source = '../mods/ClaretUI/modules/features/'
local data
local registered = {}
local viewApi = {
    GetWorldViews = function() return registered end,
    RegisterWorldView = function(view) registered[view._cameraName] = view end,
    UnregisterWorldView = function(view) registered[view._cameraName] = nil end,
}
local enhancements = {}
local enhancementApi = {
    GetEnhancements = function(id) return enhancements[tostring(id)] end,
    SetEnhancementTable = function(snapshot) enhancements = snapshot end,
}
local army, units = 1, {}
local command, rollover, selection, keys, draws = {}, nil, {}, {}, {}
local cursor = { 100, 0, 200 }
local styles = setmetatable({}, {
    __index = function() return { NormalColor = '00ffffff', Outer = { 0.04 }, Type = 1 } end,
})
function import(path)
    if path == '/lua/ui/game/rangeoverlayparams.lua' then return { RangeOverlayParams = styles } end
    if path == '/mods/ClaretCore/modules/Theme.lua' then return { Colors = { health = 'ff28b84a' } } end
    if path == '/lua/enhancementcommon.lua' then
        return enhancementApi
    end
    if path == '/lua/ui/game/commandmode.lua' then return { GetCommandMode = function() return command end } end
    if path == '/lua/ui/game/worldview.lua' then return viewApi end
    if path == '/mods/ClaretUI/modules/features/AllRingsData.lua' then return data end
    error('Unexpected import: ' .. path)
end

categories = { REPAIR = 1, RECLAIM = 2, xrl0403 = 4, ENGINEER = 8, FACTORY = 16, COMMAND = 32, SUBCOMMANDER = 64, TRANSPORTATION = 128 }
function EntityCategoryContains(category, unit) return unit.categories[category] end
function Vector(x, y, z) return { x, y, z } end
function GetSelectedUnits() return selection end
function GetMouseWorldPos() return cursor end
function GetRolloverInfo() return rollover end
function GetFocusArmy() return army end
function GetUnitById(id) return units[id] end
function IsAlly(first, second) return first == second end
function IsKeyDown(key) return keys[key] end
function IsDestroyed() return false end
function UI_DrawCircle(position, radius, color) table.insert(draws, { position = position, radius = radius, color = color }) end
ReUI = { Core = { Hook = function(path, key, callback)
    local module = import(path)
    module[key] = callback(module[key])
end } }

local env = setmetatable({}, { __index = _G })
assert(loadfile(source .. 'AllRingsData.lua', 't', env))()
data = env
local rings = setmetatable({}, { __index = _G })
assert(loadfile(source .. 'AllRings.lua', 't', rings))()
rings.Install()

local function NewView(name)
    local view = { _cameraName = name, CursorOverWorld = true, cursorCalls = 0 }
    function view:OnUpdateCursor() self.cursorCalls = self.cursorCalls + 1 end
    function view:IsHidden() return false end
    function view:AddShape(shape, key) self.shape, self.shapeKey = shape, key end
    function view:RemoveShape(key) assert(self.shapeKey == key); self.shape = nil end
    return view
end
local world = NewView('WorldCamera')
local baseCursor = world.OnUpdateCursor
viewApi.RegisterWorldView(world)
local callbacks = {}
local scope = {}
function scope:Defer(callback) table.insert(callbacks, callback) end
function scope:Bind(event, callback)
    event.callback = callback
    self:Defer(function() event.callback = nil end)
end

local options = {}
for _, key in ipairs({
    'ringsDirectFire', 'ringsIndirectFire', 'ringsAntiAir', 'ringsAntiNavy', 'ringsCountermeasure',
    'ringsRadar', 'ringsSonar', 'ringsOmni', 'ringsCounterIntel', 'ringsRegenAura', 'ringsActualBuild', 'ringsMinimap',
    'ringSelectionKey', 'ringBuildKey',
    'ringsTransportTest', 'ringsRegenAuraAlways',
}) do
    local option = { value = true, OnChanged = {} }
    function option:Get() return self.value end
    function option:Set(value)
        self.value = value
        self.OnChanged.callback()
    end
    options[key] = option
end
options.ringsActualBuild.value = false
options.ringsMinimap.value = false
options.ringsTransportTest.value = false
options.ringsRegenAuraAlways.value = false
options.ringSelectionKey.value = 'CONTROL'
options.ringBuildKey.value = 'SHIFT'
local bp = {
    BlueprintId = 'url0001',
    Weapon = { { RangeCategory = 'UWRC_DirectFire', Label = 'RightRipper', MaxRadius = 22 } },
    Intel = { RadarRadius = 10 },
    Enhancements = { Gun = { NewMaxRadius = 30, NewRadarRadius = 15 } },
    Economy = { MaxBuildDistance = 10 },
    Footprint = { SizeX = 2, SizeZ = 3 },
}
__blueprints = { url0001 = bp, target = { Physics = { SkirtSizeX = 4, SkirtSizeZ = 6 } } }
local builder = { categories = { [7] = true, [24] = true, [104] = true } }
function builder:GetBlueprint() return bp end
function builder:GetEntityId() return 17 end
function builder:GetInterpolatedPosition() return { 12, 0, 35 } end
function builder:GetCommandQueue() return { { type = 'Move', position = { 28.2, 0, 40.7 } } } end

local function Render(view)
    draws = {}
    view.shape:Render()
    return draws
end
local function AtRadius(items, radius)
    for _, ring in ipairs(items) do if ring.radius == radius then return ring.position end end
end

rings.Start(rings, scope, false, options)
assert(world.shape == nil, 'disabled feature must not attach a renderer')
rings.SetVisible(rings, true)
local minimap = NewView('MiniMap')
viewApi.RegisterWorldView(minimap)
keys.CONTROL = true
rollover = { blueprintId = 'url0001' }
world:OnUpdateCursor()
assert(world.cursorCalls == 1 and AtRadius(Render(world), 22) == cursor)
assert(#Render(minimap) == 0, 'minimap is disabled by default')
options.ringsMinimap:Set(true)
assert(AtRadius(Render(minimap), 10) == cursor, 'minimap shares the active preview')
options.ringsDirectFire:Set(false)
assert(not AtRadius(Render(world), 22), 'filters take effect without reopening the view')
options.ringsDirectFire:Set(true)

selection = { builder }
world:OnUpdateCursor()
assert(AtRadius(Render(world), 22) == cursor and not AtRadius(draws, 12), 'CTRL attack works independently of SHIFT build')
keys = { SHIFT = true }
world:OnUpdateCursor()
assert(AtRadius(Render(world), 12) == cursor and not AtRadius(draws, 22), 'SHIFT build works independently of CTRL attack')
options.ringSelectionKey:Set('SHIFT')

keys = { SHIFT = true }
selection = { builder, builder }
rollover = nil
enhancements['17'] = { GunSlot = 'Gun' }
world:OnUpdateCursor()
assert(#Render(world) == 3 and AtRadius(draws, 30) == cursor and AtRadius(draws, 15) == cursor)
assert(AtRadius(draws, 12) == cursor, 'simple build preview follows the cursor')
enhancements['17'] = {}
world:OnUpdateCursor()
assert(AtRadius(Render(world), 22) == cursor and not AtRadius(draws, 30), 'upgrade sync updates cached ranges')

local seraphim = {
    BlueprintId = 'xsl0001',
    Enhancements = { RegenAura = { Radius = 30 }, AdvancedRegenAura = { Radius = 35 } },
}
local commander = { categories = {}, position = { 15, 0, 25 } }
function commander:GetBlueprint() return seraphim end
function commander:GetEntityId() return 18 end
function commander:GetArmy() return 1 end
function commander:IsDead() return self.dead end
function commander:GetInterpolatedPosition() return self.position end
units[18] = commander
__blueprints.xsl0001 = seraphim
selection = { commander }
world:OnUpdateCursor()
assert(#Render(world) == 0, 'a Seraphim ACU without an installed field has no aura ring')
enhancementApi.SetEnhancementTable({ ['18'] = { Back = 'RegenAura' } })
world:OnUpdateCursor()
assert(AtRadius(Render(world), 30) == cursor and draws[1].color == 'ff28b84a',
    'the selected Seraphim ACU previews the basic aura in green')
enhancementApi.SetEnhancementTable({ ['18'] = { Back = 'AdvancedRegenAura' } })
selection = {}
rollover = { blueprintId = 'xsl0001', userUnit = commander }
world:OnUpdateCursor()
assert(AtRadius(Render(world), 35) == cursor and not AtRadius(draws, 30),
    'hover previews the advanced field in place of the basic field')
assert(AtRadius(Render(minimap), 35) == cursor, 'the optional minimap preview includes the aura')
options.ringsRegenAura:Set(false)
assert(#Render(world) == 0, 'the aura filter hides the ring immediately')
options.ringsRegenAura:Set(true)
rollover = { blueprintId = 'xsl0001' }
world:OnUpdateCursor()
assert(#Render(world) == 0, 'blueprint-only hover does not show an unconfirmed field')
rollover.userUnit = commander
enhancementApi.SetEnhancementTable({})
world:OnUpdateCursor()
assert(#Render(world) == 0, 'removing the field clears its cached ring')
selection = { builder, builder }
rollover = nil

command = { 'build', { name = 'target' } }
options.ringsActualBuild:Set(true)
world:OnUpdateCursor()
local queued = AtRadius(Render(world), 19)
assert(#draws == 1 and queued[1] == 28.5 and queued[3] == 40.5, 'build preview uses target skirt and queued position')
-- FAF 3841 f643861f, UEL0105/UEL0309 Economy.MaxBuildDistance
-- are 5/7. This checks only the preview we draw, never game orders.
do
    local low={id=51,pos={10,0,20},radius=5,orders={},categories={[7]=true}}
    local high={id=52,pos={70,0,80},radius=7,orders={},categories={[7]=true}}
    local equal={id=53,pos={90,0,99},radius=7,orders={},categories={[7]=true}}
    local function prepare(v)
        function v:GetBlueprint() return {BlueprintId='fixture'..self.id,Economy={MaxBuildDistance=self.radius},Footprint={SizeX=1,SizeZ=1}} end
        function v:GetEntityId() return self.id end
        function v:GetInterpolatedPosition() return self.pos end
        function v:GetCommandQueue() return self.orders end
        return v
    end
    prepare(low);prepare(high);prepare(equal)
    local function one(radius,x,z)
        world:OnUpdateCursor();local out=Render(world)
        if not radius then assert(#out==0,'no queued builder with a renderable center');return end
        local pos=AtRadius(out,radius)
        assert(#out==1 and pos and pos[1]==x and pos[3]==z,'radius '..radius..' must use its own builder center '..x..','..z)
    end
    options.ringsActualBuild:Set(false);options.ringSelectionKey:Set('CONTROL');rollover=nil
    for _,order in ipairs({{low,high},{high,low}}) do
        selection=order
        for _,cmd in ipairs({'RULEUCC_Guard','RULEUCC_Repair','RULEUCC_Reclaim'}) do
            command={'order',{name=cmd}};keys={};one(9,70,80)
        end
        command={};keys={SHIFT=true};one(9,100,200)
    end
    selection={equal,high};command={'order',{name='RULEUCC_Guard'}};keys={};one(9,90,99)
    selection={low,high};command={'build',{name='target'}};keys={SHIFT=true}
    one(nil)
    low.orders={{type='Move',position={12.25,0,13.75}}};one(7,12.5,13.5)
    high.orders={{type='Patrol',position={51.2,0,55.7}},{type='Build',position={80,0,90}}}
    one(9,51.5,55.5)
    options.ringsActualBuild:Set(true);one(14,51.5,55.5)
    -- Derived footprint mode can reverse the winner even when the displayed
    -- raw build-distance order is unchanged.
    function low:GetBlueprint() return {Economy={MaxBuildDistance=5},Footprint={SizeX=6,SizeZ=4}} end
    one(17,12.5,13.5)
    low.orders={};high.orders={};one(nil)
    command={'order',{name='RULEUCC_Guard'}};keys={};one(12,10,20)
    options.ringSelectionKey:Set('SHIFT')
end
selection={builder,builder}
command = {}
keys = { [18] = true }
world:OnUpdateCursor()
assert(#Render(world) == 1 and AtRadius(draws, 28) == cursor, 'Alt shows the reclaim radius')
keys = {}
local transportPosition = { 45, 0, 50 }
local transport = { categories = { [128] = true } }
function transport:GetInterpolatedPosition() return transportPosition end
rollover = { userUnit = transport }
world:OnUpdateCursor()
assert(not AtRadius(Render(world), 11), 'disabled transport circle stays hidden')
options.ringsTransportTest:Set(true)
world:OnUpdateCursor()
assert(AtRadius(Render(world), 11) == transportPosition and draws[1].color == 'ffaa55ff',
    'purple radius 11 follows hovered transport with engineer selected')
options.ringsTransportTest:Set(false)
assert(not AtRadius(Render(world), 11), 'disabling hides the transport circle immediately')
options.ringsTransportTest:Set(true)
selection = {}
world:OnUpdateCursor()
assert(not AtRadius(Render(world), 11), 'transport circle requires an eligible selection')
selection = { builder }
rollover = { userUnit = builder }
world:OnUpdateCursor()
assert(not AtRadius(Render(world), 11), 'non-transport hover does not draw a circle')
world.CursorOverWorld = false
assert(#Render(world) == 0 and #Render(minimap) == 0, 'leaving the world clears the preview')
enhancementApi.SetEnhancementTable({ ['18'] = { Back = 'RegenAura' } })
assert(#Render(world) == 0, 'permanent rings are disabled by default')
options.ringsRegenAura:Set(false)
options.ringsRegenAuraAlways:Set(true)
assert(AtRadius(Render(world), 30) == commander.position,
    'the permanent field uses the latest sync and follows the commander without cursor or preview')
options.ringsMinimap:Set(false)
assert(#Render(minimap) == 0, 'the permanent ring respects the minimap switch')
options.ringsMinimap:Set(true)
assert(AtRadius(Render(minimap), 30) == commander.position, 'the minimap can show the permanent ring')
enhancementApi.SetEnhancementTable({ ['18'] = { Back = 'AdvancedRegenAura' } })
commander.position = { 60, 0, 70 }
assert(AtRadius(Render(world), 35) == commander.position and not AtRadius(draws, 30),
    'the permanent ring follows movement and switches radius on sync')
army = 2
assert(#Render(world) == 0, 'a stale sync cannot expose an opponent after switching focus')
army = -1
assert(AtRadius(Render(world), 35) == commander.position, 'observers can see synced fields')
commander.dead = true
assert(#Render(world) == 0, 'the circle disappears on death before the next sync')
commander.dead = false
enhancementApi.SetEnhancementTable({})
assert(#Render(world) == 0, 'removing the field clears the permanent ring')
enhancementApi.SetEnhancementTable({ ['18'] = { Back = 'RegenAura' } })
options.ringsRegenAuraAlways:Set(false)
assert(#Render(world) == 0, 'the permanent toggle clears the ring immediately')
options.ringsRegenAuraAlways:Set(true)
rings.SetVisible(rings, false)
assert(#Render(world) == 0, 'disabling clears the overlay immediately')
for index = #callbacks, 1, -1 do callbacks[index]() end
assert(world.OnUpdateCursor == baseCursor and world.shape == nil and minimap.shape == nil, 'scope disposal removes hooks and shapes')
print('PASS: All Rings previews, filters, upgrades, minimap and cleanup')
