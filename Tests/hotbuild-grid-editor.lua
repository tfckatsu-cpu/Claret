-- Editor integration with mock Maui controls; verifies interactions, not game rendering.
local testLocalization = dofile('Tests/localization-test-helper.lua')
-- Model FAF's Lua 5.0 explicit array length, which can stay stale after a
-- direct write at count+1. This catches row growth that only works via #.
local explicitLengths=setmetatable({},{__mode='k'})
table.getn = function(t) return explicitLengths[t] or #t end
table.setn = function(t,n) explicitLengths[t]=n end
math.mod = math.fmod
local objects, edits, combos, escapeHandlers = {}, {}, {}, {}
local configuredEditSizes = {}
local function variable(value)
    return setmetatable({value=value, Set=function(self,v) self.value=v end}, {__call=function(self) return self.value end})
end
local function control(parent, text)
    local c = {parent=parent, text=text, visible=true, Width=variable(1920), Height=variable(1080), Depth=variable(0),
        Left=variable(0), Top=variable(0)}
    function c:OnDestroy() end
    function c:Destroy() self:OnDestroy(); self.destroyed=true end
    function c:SetText(value) self.text=value; if self.OnTextChanged then self:OnTextChanged(value) end end
    function c:GetText() return self.text or '' end
    function c:GetStringAdvance(value) return utf8.len(value)*7 end
    function c:SetColor() end
    function c:SetNeedsFrameUpdate(v) self.needsFrameUpdate=v end
    function c:SetSolidColor(color) self.color=color end
    function c:DisableHitTest() end
    function c:SetTexture(path) self.texture=path end
    function c:Show() self.visible=true end
    function c:Hide() self.visible=false end
    objects[#objects+1]=c
    return c
end
local layout = setmetatable({ScaleNumber=function(_,value) return value end}, {__call=function(_,c)
    local l = {}
    function l:Width(w) c.Width:Set(w); return self end
    function l:Height(h) c.Height:Set(h); return self end
    function l:AtLeftTopIn(parent,x,y) c.x=x; c.y=y; return self end
    function l:AtCenterIn(parent) return self end
    return l
end})
local modules = {
    ['/lua/ui/dialogs/eschandler.lua']={
        PushEscapeHandler=function(handler) table.insert(escapeHandlers,handler) end,
        PopEscapeHandler=function() table.remove(escapeHandlers) end,
    },
    ['/lua/maui/group.lua']={Group=control},
    ['/lua/maui/bitmap.lua']={Bitmap=control},
    ['/lua/maui/edit.lua']={Edit=function(parent)
        local c=control(parent); c.Width:Set(0); c.Height:Set(0); edits[#edits+1]=c; return c
    end},
    ['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return 1 end},
    ['/lua/ui/game/tooltip.lua']={DestroyMouseoverDisplay=function() end,AddAutoUpdatedControlTooltip=function() end},
    ['/lua/ui/controls/combo.lua']={Combo=function(parent)
        local c=control(parent); combos[#combos+1]=c
        function c:AddItems(items,index) self.items=items; self.selected=index end
        function c:ClearItems() self.items={} end
        function c:SetItem(index) self.selected=index end
        return c
    end},
    ['/lua/ui/uiutil.lua']={bodyFont='Arial', SetupEditStd=function(field)
        assert(field.Width()>0 and field.Height()>0,'editor field geometry must be assigned before SetupEditStd')
        assert(field.Height()==26 and (field.Width()==644 or field.Width()==330 or field.Width()==440),
            'editor field uses its requested geometry before SetupEditStd: '..field.Width()..'x'..field.Height())
        configuredEditSizes[#configuredEditSizes+1]={width=field.Width(),height=field.Height()}
    end, CreateText=control, UIFile=function(path) return path end},
}
local equivalenceModule = {}
assert(loadfile('../mods/ClaretHotbuild/modules/Equivalents.lua','t',setmetatable(equivalenceModule,{__index=_G})))()
modules['/mods/ClaretHotbuild/modules/Equivalents.lua']=equivalenceModule
modules['/lua/keymap/unitkeygroups.lua']={unitkeygroups={}}
local themeModule=setmetatable({},{__index=_G})
themeModule.import=function(path) return assert(modules[path],path) end
assert(loadfile('../mods/ClaretCore/modules/Theme.lua','t',themeModule))()
modules['/mods/ClaretCore/modules/Theme.lua']=themeModule
dofile('Tests/hotbuild-editor-controls-helper.lua').Load(modules,control)
local env=setmetatable({IsDestroyed=function(c) return not c or c.destroyed end, ReUI={ClaretCore={Localization=testLocalization},UI={FloorLayouter=function() return layout end}},import=function(path) return assert(modules[path],path) end},{__index=_G})
local diagnostics={}
local probeEnabled=false
env._G=env
env.ReUI.Options={Mods={ClaretCore={probeEnabled={Get=function() return probeEnabled end}}}}
env.LOG=function(message) diagnostics[#diagnostics+1]=message end
local records={}
for i=1,45 do records[i]={id='unit'..i,name='Unit '..i,faction='UEF',tech='T1',kind='STRUCTURE',blueprint={},icon='icon',description='Description'} end
records[46]={id='claret_template_test',name='Template saved',faction='UEF',tech='T2',kind='STRUCTURE',blueprint={},icon='templateIcon',templateData={2,2,{'unit1',0,0,0}}}
local catalog={Get=function(self,id) for _,r in ipairs(records) do if r.id==id then return r end end end,
    List=function(self,filters)
        filters=filters or {}
        local faction=filters.faction or 'ALL'
        local search=filters.search or ''
        if faction~='ALL' and faction~='UEF' then return {} end
        local result={}
        for _,r in ipairs(records) do if search=='' or r.name:find(search,1,true) then result[#result+1]=r end end
        return result
    end}
local modelModule=setmetatable({},{__index=_G})
assert(loadfile('../mods/ClaretHotbuild/modules/Model.lua','t',modelModule))()
local model=modelModule.Create({version=1,bindings={
    {id='b1',name='First',key='',grid={context='ctxSaved',buildings={},units={LAND={},AIR={},NAVAL={}}},entries={}},
    {id='legacy',name='Old record',key='',entries={{kind='blueprint',id='unit2'}}},
}})
local compatibilityMessage,compatibilityDetails
modules['/mods/ClaretHotbuild/modules/Compatibility.lua']={
    ValidateBinding=function() if compatibilityMessage then return false,compatibilityMessage,compatibilityDetails end; return true end,
}
local contextRecords={{id='ctxSaved',name='Saved context',rows={
    {context='builder',action='move'}, {context='engineer',mode='own',action='reclaim'},
    {context='acu',mode='own',action='move'}, {context='factory',action='unit_cycle'},
    {context='empty',action='select_acu'},
}}}
local service={model=model, keyboardBindings={KeysFor=function(self,ref) assert(ref.kind=='preset'); return {'F2','Ctrl-K'} end}, Catalog=function() return catalog end,
    contextModel={List=function() return contextRecords end,Get=function(self,id)
        for _,item in ipairs(contextRecords) do if item.id==id then return item end end
    end}}
function service:NextBindingId(kind)
    assert(kind=='preset', 'preset editor requests preset IDs')
    return self.model:NextId({})
end
function service:PrepareDelete(kind,id)
    assert(kind=='preset')
    self.deleteReceipt={record=self.model:Get(id),assignments={keys=self.keyboardBindings:KeysFor({kind=kind,id=id})}}
    return self.deleteReceipt
end
function service:Commit(binding,removeId,receipt)
    if removeId then assert(receipt==self.deleteReceipt,'second click carries the exact preview receipt') end
    if compatibilityMessage then return false,compatibilityMessage end
    if self.fail then return false,'Disk error' end
    if removeId then return model:Delete(removeId) end
    local ok,err=model:Put(binding)
    if ok then self.persisted=model:Export() end
    return ok,err
end
function service:CommitContext(binding)
    if self.contextFail then return false,self.contextFail end
    for i,item in ipairs(contextRecords) do if item.id==binding.id then contextRecords[i]=binding; return true,'Saved context' end end
    return false,'Missing context'
end
assert(loadfile('../mods/ClaretHotbuild/modules/Editor.lua','t',env))()

local frame=env.Create(control(),service,nil,{bindingId='b1'})
local caps={}
for _,c in ipairs(objects) do
 if c.text=='F2' or c.text=='Ctrl-K' then caps[c.text]=c.parent end
end
assert(caps.F2 and caps['Ctrl-K'] and caps.F2.parent==caps['Ctrl-K'].parent,
    'assigned keys share the preset header')
assert(caps.F2.x+caps.F2.Width()<caps['Ctrl-K'].x and not caps.F2.HandleEvent and not caps['Ctrl-K'].HandleEvent,
    'assigned keys are separate read-only keycaps')
assert(#configuredEditSizes==1 and configuredEditSizes[1].width==330,
    'editor name field is configured only after its layout is assigned')
local viewport,visibleBuildRows
for _,c in ipairs(objects) do
 if c.x==74 and c.Width()==985 then viewport=c end
end
assert(viewport and viewport.Height()==274,'build viewport shows four rows and a partial fifth row')
visibleBuildRows=0
for _,c in ipairs(objects) do if c.parent==viewport and c.Width()==232 and c.visible then visibleBuildRows=visibleBuildRows+1 end end
assert(visibleBuildRows==20,'four full faction rows and the peek row are exposed')
local peekMask=false
for _,c in ipairs(objects) do
 if c.parent==viewport and c.x==0 and c.y==274 and c.Width()==985 and c.Height()==45 then peekMask=true end
end
assert(peekMask,'the mask leaves only the edge of the fifth row visible')
local moveUp,moveDown=false,false
for _,c in ipairs(objects) do
 if c.text=='↑' then moveUp=true end
 if c.text=='↓' then moveDown=true end
end
assert(moveUp and moveDown,'build rows expose move controls')
local function globalX(c)
 local x=c.x or 0; local p=c.parent
 while p do x=x+(p.x or 0); p=p.parent end
 return x
end
local buildColumns,unitColumns={},{}
for _,c in ipairs(objects) do
 if c.Width()==232 and c.parent==viewport then buildColumns[#buildColumns+1]=globalX(c) end
 if c.Width()==232 and c.parent==frame and c.y and c.y>=500 then unitColumns[#unitColumns+1]=globalX(c) end
end
for col=1,4 do
 assert(buildColumns[col]==unitColumns[col], 'building and unit faction columns must share x alignment: '..tostring(buildColumns[col])..' / '..tostring(unitColumns[col]))
end
local previousBottom=viewport.y+viewport.Height()
for _,title in ipairs({'Наземные','Авиация','Флот','Врата'}) do
 local heading,tile
 for _,c in ipairs(objects) do if c.text==title and c.parent.parent==frame then heading=c.parent end end
 assert(heading and heading.y>=previousBottom, title..' must clear the preceding row')
 for _,c in ipairs(objects) do
  if c.parent==frame and c.x==unitColumns[1] and c.Width()==232 and c.y>=heading.y then tile=c; break end
 end
 assert(tile and heading.y+heading.Height()<=tile.y, title..' must clear the cells below')
 previousBottom=tile.y+tile.Height()
end
assert(previousBottom<900,'unit orders leave space for the status line')
local function click(label,right)
 for _,c in ipairs(objects) do
  local parent=c.parent; local alive=true
  while parent do if parent.destroyed then alive=false; break end; parent=parent.parent end
  if alive and c.text==label and c.parent and c.parent.HandleEvent and c.parent.visible then
   c.parent:HandleEvent({Type='ButtonPress',Modifiers=right and {Right=true} or {Left=true}});return
  end
 end
 error('missing: '..label)
end
-- The picker is rebuilt on every cell click: its search field is the
-- newest live Edit, while edits[1] is the persistent binding name field.
local function pickerSearch()
 for i=#edits,1,-1 do
  local field=edits[i]; local node=field; local alive=true
  while node do if node.destroyed then alive=false; break end; node=node.parent end
  if alive and field.OnTextChanged and field~=edits[1] then return field end
 end
 error('missing picker search field')
end
click('+')
local _sizes=''; for i,s in ipairs(configuredEditSizes) do _sizes=_sizes..i..':'..s.width..'x'..s.height..' ' end
assert(#configuredEditSizes==2 and configuredEditSizes[2].width==644,
    'catalog search field is configured only after its layout is assigned: '..#configuredEditSizes..' ['.._sizes..']')
assert(#edits==2,'picker adds exactly one search field per open: '..#edits)
pickerSearch():SetText('Template saved')
local templateRow,hiddenRow
for _,c in ipairs(objects) do
 if c.parent and c.parent.Width()==662 and c.text=='Template saved' then templateRow=c.parent end
 if c.parent and c.parent.Width()==662 and c.parent.visible and c.text=='Unit 1' then hiddenRow=c.parent end
end
assert(templateRow and templateRow.visible and not hiddenRow,'the picker search narrows the catalog to the template row')
click('Template saved'); click('Сохранить')
assert(model:Get('b1').grid.buildings[1].UEF=='claret_template_test')
local compactBadge
for _,c in ipairs(objects) do if c.text=='ШАБЛОН' and c.parent and c.parent.Width()==70 then compactBadge=c.parent end end
assert(compactBadge,'template cells render a compact badge')
local templateTile
for _,c in ipairs(objects) do if c.texture=='templateIcon' and c.parent and c.parent.HandleEvent and not c.parent.destroyed then templateTile=c.parent; break end end
assert(templateTile)
templateTile:HandleEvent({Type='ButtonPress',Modifiers={Right=true}}); click('Сохранить')
click('+'); click('Unit 1'); click('Сохранить')
assert(model:Get('b1').grid.buildings[1].UEF=='unit1')
-- Filling row two must reveal row three; save/reload must retain row priority.
local secondRowTile
for _,c in ipairs(objects) do
 if c.parent==viewport and c.y==65 and c.Width()==232 and c.HandleEvent and not c.destroyed then secondRowTile=c; break end
end
assert(secondRowTile and secondRowTile.visible,'second building row must appear after row one is filled')
assert(#diagnostics==0,'building editor diagnostics are disabled by default')
probeEnabled=true
secondRowTile:HandleEvent({Type='ButtonPress',Modifiers={Left=true}})
assert(diagnostics[#diagnostics] and diagnostics[#diagnostics]:find('event=open row=2',1,true),
    'opening a building cell logs its row index')
pickerSearch():SetText('Unit 2')
click('Unit 2')
assert(diagnostics[#diagnostics] and diagnostics[#diagnostics]:find('event=chosen row=2',1,true)
    and diagnostics[#diagnostics]:find('id=unit2',1,true)
    and diagnostics[#diagnostics]:find('rows=3',1,true)
    and diagnostics[#diagnostics]:find('visible_rows=4',1,true),
    'choosing a building logs ID and post-refresh row counts')
local thirdRowTile
for _,c in ipairs(objects) do
 if c.parent==viewport and c.y==130 and c.Width()==232 and c.HandleEvent and not c.destroyed then thirdRowTile=c; break end
end
assert(thirdRowTile and thirdRowTile.visible,'filling row two must expose row three')
click('Сохранить')
local twoRow=model:Get('b1').grid.buildings
assert(twoRow[1].UEF=='unit1' and twoRow[2].UEF=='unit2' and twoRow[3]==nil,
    'saving retains the second row in order and omits the empty trailing row')
assert(modelModule.Create(service.persisted):Get('b1').grid.buildings[2].UEF=='unit2',
    'second row survives profile reload')
-- Populate beyond the four-row viewport, scrolling between rows five and six.
local function chooseVisibleRow(y,id)
 local tile
 for _,c in ipairs(objects) do
  if c.parent==viewport and c.y==y and c.x==0 and c.Width()==232 and c.visible then tile=c; break end
 end
 assert(tile,'missing visible build cell at y='..y)
 tile:HandleEvent({Type='ButtonPress',Modifiers={Left=true}})
 pickerSearch():SetText(id)
 click(id)
end
chooseVisibleRow(130,'Unit 3')
chooseVisibleRow(195,'Unit 4')
viewport:HandleEvent({Type='WheelRotation',WheelRotation=-1})
chooseVisibleRow(195,'Unit 5')
viewport:HandleEvent({Type='WheelRotation',WheelRotation=-1})
chooseVisibleRow(195,'Unit 6')
click('Сохранить')
local sixRows=model:Get('b1').grid.buildings
for i=1,6 do assert(sixRows[i] and sixRows[i].UEF=='unit'..i,'row '..i..' survives six-row save') end
assert(viewport.y==195 or viewport.Height()==260,'viewport remains present after scrolling')
for _,c in ipairs(objects) do if c.texture=='icon' and c.parent and c.parent.parent==viewport and c.parent.x==0 and c.parent.y==0 then c.parent:HandleEvent({Type='ButtonPress',Modifiers={Right=true}}); break end end
click('Сохранить')
assert(model:Get('b1').grid.buildings[1].UEF==nil and model:Get('b1').grid.buildings[2].UEF=='unit2')

-- Editing preserves the historical reference without exposing its selector.
assert(model:Get('b1').grid.context=='ctxSaved','historical reference survives editing')
assert(modelModule.Create(service.persisted):Get('b1').grid.context=='ctxSaved','historical reference survives reload')
for _,c in ipairs(objects) do
 assert(c.text~='Старый выбор составного бинда' and c.text~='+ Выбрать составной бинд'
     and c.text~='Без составного бинда','legacy assignment controls are absent')
end
assert(model:Get('legacy').grid==nil and model:Get('legacy').entries[1].id=='unit2',
    'legacy entries without grid metadata remain intact')

-- The list deletes the requested saved binding only after a second click.
click('Новый хотбилд'); edits[1]:SetText('Русское имя'); click('Сохранить')
assert(not model:Get('b2'), 'non-ASCII binding name must not be saved')
local warned=false
for _,c in ipairs(objects) do if c.text=='Только английские буквы, цифры и знаки ASCII.' then warned=true end end
assert(warned, 'missing binding name warning')
edits[1]:SetText('Second'); click('Сохранить')
assert(model:Get('b2'))
local conflictMessage='Группа Строители занята: бинд «Second draft» (клавиша F2), плитки «Строители» и «Инженер» конфликтуют со строительным пресетом.'
compatibilityMessage=conflictMessage
compatibilityDetails={kind='build_context',contexts={'acu','engineer'},ownContexts={'acu','engineer'},parent=true,tiles={'ACU','Инженер'}}
edits[1]:SetText('Second draft')
click('Сохранить')
assert(model:Get('b2').name=='Second' and edits[1]:GetText()=='Second draft',
    'compatibility rejection preserves the saved binding and draft')
local conflictTitle,clearButton
for _,c in ipairs(objects) do
 if c.text=='Нельзя совместить' and c.parent and not c.parent.destroyed then conflictTitle=c end
 if c.text=='Очистить плитку' and c.parent and not c.parent.destroyed then clearButton=c end
end
assert(conflictTitle and not clearButton,'compatibility dialog cannot alter a composite')
assert(#escapeHandlers>0,'compatibility dialog registers Escape')
escapeHandlers[#escapeHandlers]()
compatibilityMessage=nil; compatibilityDetails=nil
click('Сохранить')
assert(model:Get('b2').name=='Second draft','draft saves after resolving compatibility')
click('Second draft')
local overlay
for _,c in ipairs(objects) do if c.color=='00000000' and c.HandleEvent and not c.destroyed then overlay=c end end
assert(overlay, 'missing outside-click overlay')
overlay:HandleEvent({Type='ButtonPress',Modifiers={Left=true}})
assert(overlay.destroyed, 'outside click did not close list')
click('Second draft')
local remove,staleRemove
for _,c in ipairs(objects) do
 if c.text=='×' and c.parent and c.parent.x==314 and c.parent.y==6 then
    local owner=c.parent
    while owner and not owner.destroyed do owner=owner.parent end
    if owner then staleRemove=c.parent else remove=c.parent end
 end
end
assert(staleRemove,'fixture retains the old destroyed list callback')
staleRemove:HandleEvent({Type='ButtonPress',Modifiers={Left=true}})
assert(not service.deleteReceipt and model:Get('b1'),'a destroyed list cannot arm deletion')
assert(remove, 'missing row delete button')
remove:HandleEvent({Type='ButtonPress',Modifiers={Left=true}}); assert(model:Get('b1'))
remove:HandleEvent({Type='ButtonPress',Modifiers={Left=true}}); assert(not model:Get('b1') and model:Get('b2'))
-- Leaving a dirty draft presents an explicit save / discard / cancel choice.
edits[1]:SetText('Changed'); click('Новый хотбилд'); assert(edits[1]:GetText()=='Changed')
click('Отмена'); assert(edits[1]:GetText()=='Changed')
click('Новый хотбилд'); click('Не сохранять'); click('Новый хотбилд')
assert(edits[1]:GetText()=='New binding')
edits[1]:SetText('Continuation draft')
local continued
assert(frame.CanLeave('section:test',function(allowed) continued=allowed end)==false)
click('Не сохранять'); assert(continued==true,'discard resumes deferred navigation')
edits[1]:SetText('Cancelable draft')
local canceled
frame.CanLeave('section:test',function(allowed) canceled=allowed end)
click('Отмена'); assert(canceled==false,'cancel rejects deferred navigation: '..tostring(canceled))
edits[1]:SetText('Save continuation')
local savedContinuation
frame.CanLeave('section:test',function(allowed) savedContinuation=allowed end)
click('Сохранить и продолжить'); assert(savedContinuation==true,'successful save resumes deferred navigation')
print('PASS: grid editing, deletion confirmation and save/discard/cancel draft dialog')

-- Check the read-only overview against actual picker eligibility and saved IDs.
frame:Destroy()
local overview=setmetatable({},{__index=_G})
assert(loadfile('../mods/ClaretHotbuild/modules/AssignmentOverview.lua','t',overview))()
modules['/mods/ClaretHotbuild/modules/AssignmentOverview.lua']=overview
local catalogModule=setmetatable({},{__index=_G})
assert(loadfile('../mods/ClaretHotbuild/modules/Catalog.lua','t',catalogModule))()
local function bp(name,faction,categories)
 return {Description=name,General={FactionName=faction},Categories=categories}
end
local data={
 shared=bp('Generator','UEF',{'STRUCTURE','TECH1','BUILTBYTIER1ENGINEER'}),
 extra=bp('Radar','AEON',{'STRUCTURE','TECH1','BUILTBYTIER1ENGINEER'}),
 exp=bp('Experimental','CYBRAN',{'LAND','EXPERIMENTAL','BUILTBYTIER3ENGINEER'}),
 hq=bp('HQ','UEF',{'STRUCTURE','TECH2','RESEARCH','BUILTBYTIER2ENGINEER'}),
 jet=bp('Scout','SERAPHIM',{'AIR','TECH1','BUILTBYTIER1FACTORY'}),
 sacu=bp('Support','CYBRAN',{'SUBCOMMANDER'}),
}
for i=1,12 do data['tower'..i]=bp('Tower '..i,'UEF',{'STRUCTURE','TECH2','BUILTBYTIER2ENGINEER'}) end
catalog=catalogModule.Create(data)
local function entry(id) return {kind='blueprint',id=id} end
service.model=modelModule.Create({version=1,bindings={
 {id='first',name='Power',key='',entries={entry('shared'),entry('extra'),entry('jet')},
  grid={buildings={{UEF='shared',AEON='extra'}},units={AIR={SERAPHIM={T1='jet'}}}}},
 {id='second',name='Backup',key='',entries={entry('shared')}},
}})
service.keyboardBindings.PresetKeys=function() return {first={'Shift-W'}} end
frame=env.Create(control(),service,nil,{bindingId='first'})
local function visibleText(value,owner)
 local count=0
 for _,c in ipairs(objects) do
  if c.text==value then
   local n=c
   while n and n~=owner and not n.destroyed and n.visible do n=n.parent end
   if n==owner then count=count+1 end
  end
 end
 return count
end
local colors={}
for _,c in ipairs(objects) do
 if c.parent and c.parent.parent==frame and c.parent.Width()==985 and c.y==0 and c.Width()==232 then
  assert(not colors[c.color],'faction columns use different tile fills')
  colors[c.color]=true
  if c.x==247 then c:HandleEvent({Type='ButtonPress',Modifiers={Right=true}}) end
 end
end
click('Все постройки')
local search=pickerSearch()
local dialog=search.parent
assert(visibleText('Не в наборах · 14',dialog)==1 and visibleText('Radar',dialog)==1,
    'a draft removal frees the building, while research-only entries stay out')
local list
for _,c in ipairs(objects) do if c.parent==dialog and c.IsScrollable then list=c end end
assert(list:IsScrollable())
list:ScrollSetTop(nil,999)
assert(visibleText('Experimental',dialog)==1,'engineer-built experimentals are buildings')
click('В наборах · 1')
assert(visibleText('Generator',dialog)==2 and visibleText('Power',dialog)==1 and visibleText('Backup',dialog)==1,
    'a shared building is counted once but shown in each containing preset')
assert(visibleText('Черновик · Shift-W',dialog)==1 and visibleText('Без клавиши',dialog)==1)
search:SetText('shift-w')
assert(visibleText('Generator',dialog)==1 and visibleText('Backup',dialog)==0)
escapeHandlers[#escapeHandlers]()
assert(#escapeHandlers==0 and service.model:Get('first').grid.buildings[1].AEON=='extra','overview never saves a draft')
click('Все юниты')
dialog=pickerSearch().parent
assert(visibleText('Не в наборах · 1',dialog)==1 and visibleText('Support',dialog)==1)
click('В наборах · 1')
assert(visibleText('Scout',dialog)==1 and visibleText('Generator',dialog)==0)
frame:Destroy()
assert(#escapeHandlers==0,'teardown removes the overview Escape handler')
