-- Active Hardcore mouse restriction, with bounded stock/ReUI route adapters.
-- FAF 3841 f643861f, construction.lua:1394–1439 handles an upgrade
-- (including a selected unit's next tier matching the target's prior tier);
-- :1507–1525 treats every non-right building-template click as placement.
-- No native input/command mode or actual game process is used by this test.
local path = '../mods/ClaretHardcore/modules/Construction.lua'
local function World(useReUI)
    local w = {enabled = true, selection = {}, events = {}}
    local function Blueprint(id, structure, from, base, to)
        return {BlueprintId = id, CategoriesHash = {STRUCTURE = structure},
            General = {UpgradesFrom = from, UpgradesFromBase = base, UpgradesTo = to}}
    end
    local b = {
        ueb3101 = Blueprint('ueb3101', true, 'none', 'none', 'ueb3201'),
        ueb3201 = Blueprint('ueb3201', true, 'ueb3101', 'none', 'ueb3104'),
        ueb3104 = Blueprint('ueb3104', true, 'ueb3201', 'none'),
        ueb1103 = Blueprint('ueb1103', true, 'none', 'none', 'ueb1202'),
        ueb1202 = Blueprint('ueb1202', true, 'ueb1103', 'ueb1103', 'ueb1302'),
        ueb1302 = Blueprint('ueb1302', true, 'ueb1202', 'ueb1103'),
        ordinary = Blueprint('ordinary', true, 'none', 'none'),
        missing = Blueprint('missing', true),
        unrelated = Blueprint('unrelated', true, 'unrelated-base', 'unrelated-base'),
        disallowedBase = Blueprint('disallowedBase', true, 'none', 'ueb3101'),
        engineer = Blueprint('engineer', false, 'none', 'none'),
        mobile = Blueprint('mobile', false, 'none', 'none'),
    }
    function w:Select(...)
        self.selection = {}
        for _,id in ipairs({...}) do
            local bp = assert(b[id])
            table.insert(self.selection, {GetBlueprint = function() return bp end})
        end
    end
    local function Record(kind, id)
        table.insert(w.events, {kind, id})
        return kind
    end
    -- These are the known legal routes for the pinned example blueprints,
    -- not a second copy of the proposed Hardcore predicate.
    local upgrades = {
        ueb3101 = {ueb3201 = true, ueb3104 = true},
        ueb3201 = {ueb3104 = true},
        ueb1103 = {ueb1202 = true, ueb1302 = true},
        ueb1202 = {ueb1302 = true},
    }
    local stock = {}
    stock.OnClickHandler = function(button, mods)
        local item = button.Data
        if item.type == 'templates' then
            if mods.Right then return Record('menu') end
            if type(item.template.templateData[1]) == 'number' then return Record('placement-template') end
            return Record('factory-template')
        end
        if item.type == 'queuestack' then return Record('queue', item.id) end
        if mods.Left then
            for _,unit in ipairs(w.selection) do
                local actual = upgrades[unit:GetBlueprint().BlueprintId]
                if actual and actual[item.id] then return Record('upgrade',item.id) end
            end
            if b[item.id].CategoriesHash.STRUCTURE then return Record('placement',item.id) end
            return Record('mobile',item.id)
        end
        return Record('non-placement item',item.id)
    end
    local originalClick = stock.OnClickHandler
    local template = {Data = {type = 'templates', template = {templateData = {2,2,{'ordinary'}}}}}
    stock.BuildTemplate = function(key, mods)
        if key == 'fail' then error('fixture keyboard failure') end
        return stock.OnClickHandler(template, mods)
    end
    local originalKey = stock.BuildTemplate
    local panel = {PrimaryHandlers = {}, SecondaryHandlers = {}}
    local reui = {}
    for _,name in ipairs({'BuildOptions','BuildTemplates','BuildOptionsFactory','FactoryTemplates','UpgradeChain',
        'FactoryQueue','CarrierCargo','TransportCargo'}) do
        local component = {HandleEvent = function(_,_,event) return Record(name,event.Type) end}
        table.insert(panel.PrimaryHandlers,{name = name, handler = {ComponentClass=component}})
        reui[name] = component
    end
    local env = setmetatable({__blueprints = b, GetSelectedUnits = function() return w.selection end,
        LOG = function() end, ReUI = {Exists = function() return useReUI end, Construction = {Panel = panel}},
        import = function(name) assert(name == '/lua/ui/game/construction.lua'); return stock end}, {__index = _G})
    assert(loadfile(path,'t',env))()
    function w:Install()
        return env.Install(function()
            if self.retiredRead then error('retired option owner must not be read') end
            return self.enabled
        end)
    end
    w.close = w:Install()
    w.stock,w.blueprints,w.originalClick,w.originalKey,w.reui = stock,b,originalClick,originalKey,reui
    function w:Item(id, mods) return self.stock.OnClickHandler({Data={type='item',id=id}},mods) end
    function w:Template(mods) return self.stock.OnClickHandler(template,mods) end
    function w:FactoryTemplate(mods)
        return self.stock.OnClickHandler({Data={type='templates',template={templateData={{id='mobile',count=1}}}}},mods)
    end
    function w:ReUI(name, event, mods, id)
        return self.reui[name].HandleEvent({data={id=id}},nil,{Type=event,Modifiers=mods})
    end
    return w
end

local left,right,middle = {Left=true},{Right=true},{Middle=true}
local passed, failed = 0, {}
local function Case(label,fn)
    local ok,err = pcall(fn)
    if ok then passed=passed+1;print('HC CONSTRUCTION PASS '..label)
    else failed[#failed+1]=label..': '..tostring(err);print('HC CONSTRUCTION FAIL '..failed[#failed]) end
end
Case('stock legal radar chain with no explicit base',function()
    local w=World(false)
    w:Select('ueb3101');w.blueprints.ueb3104.General.UpgradesFromBase=nil
    assert(w:Item('ueb3104',left)=='upgrade','T1 to T3 radar must reach stock chain handler')
    assert(#w.events==1 and w.events[1][2]=='ueb3104')
    w.blueprints.ueb3104.General.UpgradesFromBase='none'
    assert(w:Item('ueb3104',left)=='upgrade','explicit none base does not erase the next-tier relation')
    assert(#w.events==2)
    w:Select('engineer','ueb3101')
    assert(w:Item('ueb3104',left)=='upgrade' and #w.events==3,
        'upgrade decision is still delegated to stock for the whole selection')
    w.close()
end)
Case('stock direct radar and mex upgrades still work',function()
    local w=World(false)
    w:Select('ueb3101');assert(w:Item('ueb3201',left)=='upgrade')
    w:Select('ueb3201');assert(w:Item('ueb3104',left)=='upgrade')
    w:Select('ueb1103');assert(w:Item('ueb1302',left)=='upgrade')
    w:Select('ueb1202');assert(w:Item('ueb1302',left)=='upgrade')
    assert(#w.events==4)
    w.close()
end)
Case('no upgrade is invented for unrelated and absent fields',function()
    local w=World(false)
    w:Select('engineer')
    for _,id in ipairs({'ordinary','missing','unrelated','ueb3104'}) do assert(w:Item(id,left)==true) end
    w:Select('ueb3101');assert(w:Item('unrelated',left)==true)
    assert(w:Item('disallowedBase',left)==true,'stock explicitly disables upgrade when predecessor is none')
    assert(#w.events==0,'ordinary placement stays blocked, including unknown metadata')
    w.enabled=false
    assert(w:Item('ordinary',left)=='placement' and #w.events==1)
    w.close()
end)
Case('stock middle template click cannot open construction',function()
    local w=World(false);w:Select('engineer')
    assert(w:Template(left)==true and #w.events==0)
    assert(w:Template(middle)==true and #w.events==0,'non-right middle click also enters stock placement')
    assert(w:Template({Ctrl=true})==true and #w.events==0,'stock non-right branch is placement')
    assert(w:Template(right)=='menu' and #w.events==1)
    w.enabled=false
    assert(w:Template(middle)=='placement-template' and #w.events==2)
    w.close()
end)
Case('stock native RMB editor, factory queue, mobile and keyboard remain available',function()
    local w=World(false);w:Select('engineer')
    assert(w:Template(right)=='menu')
    assert(w:FactoryTemplate(left)=='factory-template' and w:FactoryTemplate(middle)=='factory-template')
    assert(w:FactoryTemplate(right)=='menu')
    assert(w:Item('mobile',left)=='mobile')
    assert(w.stock.OnClickHandler({Data={type='queuestack',id='ordinary'}},right)=='queue')
    assert(w.stock.BuildTemplate('ok',left)=='placement-template')
    assert(not pcall(w.stock.BuildTemplate,'fail',left),'real keyboard error remains visible')
    local n=#w.events
    assert(w:Template(left)==true and #w.events==n,'failed keyboard call must not leak its bypass')
    w.close()
    assert(w.stock.OnClickHandler==w.originalClick and w.stock.BuildTemplate==w.originalKey)
end)
Case('ReUI separate UpgradeChain, template and factory routes are unchanged',function()
    local w=World(true)
    for _,event in ipairs({'ButtonPress','ButtonDClick'}) do
        local n=#w.events
        assert(w:ReUI('BuildOptions',event,left,'ordinary')==true)
        assert(w:ReUI('BuildOptions',event,right,'ordinary')==true)
        assert(w:ReUI('BuildTemplates',event,left)==true and #w.events==n)
        assert(w:ReUI('BuildOptions',event,left,'mobile')=='BuildOptions')
        assert(w:ReUI('BuildTemplates',event,right)=='BuildTemplates')
        assert(w:ReUI('BuildTemplates',event,middle)=='BuildTemplates','ReUI keeps its own template input semantics')
        assert(w:ReUI('UpgradeChain',event,left,'ueb3104')=='UpgradeChain')
        for _,name in ipairs({'BuildOptionsFactory','FactoryTemplates','FactoryQueue','CarrierCargo','TransportCargo'}) do
            assert(w:ReUI(name,event,left,'ordinary')==name)
        end
        assert(#w.events==n+9)
    end
    assert(w:ReUI('BuildOptions','MouseEnter',left,'ordinary')=='BuildOptions')
    assert(w:ReUI('BuildTemplates','ButtonRelease',left)=='BuildTemplates')
    w.enabled=false
    assert(w:ReUI('BuildOptions','ButtonPress',left,'ordinary')=='BuildOptions')
    assert(w:ReUI('BuildTemplates','ButtonPress',left)=='BuildTemplates')
    w.close()
end)
Case('retired stock forwarding callbacks no longer block construction or read disposed state',function()
    local w=World(false);w:Select('engineer')
    local click,key=w.stock.OnClickHandler,w.stock.BuildTemplate
    local nextClick=function(button,mods) return click(button,mods) end
    local nextKey=function(shortcut,mods) return key(shortcut,mods) end
    w.stock.OnClickHandler,w.stock.BuildTemplate=nextClick,nextKey
    assert(w:Item('ordinary',left)==true and w:Template(middle)==true)
    w.close()
    assert(w.stock.OnClickHandler==nextClick and w.stock.BuildTemplate==nextKey,'do not replace newer owners')
    assert(w:Item('ordinary',left)=='placement','saved enabled flag must not keep retired guard effective')
    w.retiredRead=true
    assert(w:Item('ordinary',left)=='placement' and w:Template(middle)=='placement-template'
        and w.stock.BuildTemplate('ok',left)=='placement-template',
        'retired forwarded click and keyboard paths must not use the old enabled flag')
    w.retiredRead=false
    local second=w:Install()
    assert(w:Item('ordinary',left)==true)
    w.close()
    assert(w:Item('ordinary',left)==true,'old cleanup cannot retire a fresh different generation')
    second()
    assert(w.stock.OnClickHandler==nextClick and w:Item('ordinary',left)=='placement')
end)
Case('retired ReUI forwarding callbacks no longer block and preserve new generation',function()
    local w=World(true)
    local build,template=w.reui.BuildOptions,w.reui.BuildTemplates
    local first=build.HandleEvent
    local firstTemplate=template.HandleEvent
    local bridge=function(self,item,event) return first(self,item,event) end
    build.HandleEvent=bridge
    assert(w:ReUI('BuildOptions','ButtonPress',left,'ordinary')==true
        and w:ReUI('BuildTemplates','ButtonDClick',left)==true)
    w.close()
    assert(build.HandleEvent==bridge and template.HandleEvent~=firstTemplate,
        'preserve foreign bridge while restoring the exact owned component')
    assert(w:ReUI('BuildOptions','ButtonPress',left,'ordinary')=='BuildOptions','saved enabled flag must not keep retired ReUI guard effective')
    w.retiredRead=true
    assert(w:ReUI('BuildOptions','ButtonPress',left,'ordinary')=='BuildOptions')
    assert(firstTemplate({},nil,{Type='ButtonDClick',Modifiers=left})=='BuildTemplates',
        'a captured handler must also forward after direct teardown')
    w.retiredRead=false
    local second=w:Install()
    assert(w:ReUI('BuildOptions','ButtonPress',left,'ordinary')==true)
    w.close()
    assert(w:ReUI('BuildOptions','ButtonPress',left,'ordinary')==true)
    second()
    assert(build.HandleEvent==bridge and w:ReUI('BuildOptions','ButtonPress',left,'ordinary')=='BuildOptions')
end)
print('HC CONSTRUCTION GROUPS',passed,#failed)
assert(#failed==0,table.concat(failed,'; '))
