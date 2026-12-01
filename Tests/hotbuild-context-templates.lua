table.getn=function(t) return #t end
math.mod=function(a,b) return a%b end
local now,alt,shift,hover,world=0,false,false,'ueb1301',true
local mode={false,false}
local builder={GetEntityId=function() return 11 end}
local target={
 IsDead=function() return false end,
 IsInCategory=function(_,category) return category=='STRUCTURE' end,
 GetBlueprint=function() return {BlueprintId=hover} end,
}
local commands={GetCommandMode=function() return mode end}
local environment=setmetatable({
 import=function(path)
  if path=='/lua/ui/game/worldview.lua' then return {viewLeft={CursorOverWorld=world}} end
  if path=='/lua/ui/game/commandmode.lua' then return commands end
  error(path)
 end,
 GetRolloverInfo=function() return hover and {userUnit=target} or nil end,
 GetSystemTimeSeconds=function() return now end,
 IsKeyDown=function(key) return key=='MENU' and alt or key=='Shift' and shift end,
 WARN=function() end,
},{__index=_G})
assert(loadfile('../mods/ClaretHotbuild/modules/ContextTemplates.lua','t',environment))()
local records={
 {id='one',name='One',templateData={1,1,{'ueb1301',0,0,0}}},
 {id='two',name='Two',templateData={1,1,{'uab1301',0,0,0}}},
 {id='four',name='Four',templateData={1,1,{'ueb1301',0,0,0}}},
 {id='three',name='Other',templateData={1,1,{'ueb1101',0,0,0}}},
}
local catalog={RefreshTemplates=function() end,List=function() return records end}
local equivalent={CertainVariants=function(_,id)
 if id=='ueb1301' then return {{id='ueb1301'},{id='uab1301'}} end
 return {{id=id}}
end}
local builds={}
local adapter={
 CanBuild=function(_,id,context) assert(context.plans and not context.plans.old); return id~='three' end,
 Build=function(_,id) table.insert(builds,id); mode={'build',{claretEntry=id}}; return true end,
}
local shown,hidden,lastShown=0,0,nil
local presenter={
 Show=function(_,name,list,id,owner) shown=shown+1; lastShown={owner=owner,expected=mode[2],count=#list} end,
 HideNow=function() hidden=hidden+1 end,
 Destroy=function() end,
}
local nativeHidden=0
local cycle=environment.Create(catalog,adapter,equivalent,presenter,function()
 nativeHidden=nativeHidden+1; return true
end,function() return {hotbuild_cycle_reset_time=2000} end)
local context={selection={builder},plans={old=true}}
local handled,success=cycle:Run(context)
assert(handled and success and builds[1]=='one' and context.plans.old,'initial strict match uses isolated plans')
now=1; assert(cycle:Run(context) and builds[2]=='two','second press advances')
now=1.5; alt=true; assert(cycle:Run(context) and builds[3]=='one','Alt cycles backward')
shift=true; now=1.6; assert(cycle:Run(context) and builds[4]=='two','Shift takes precedence over Alt')
alt=false; shift=false; now=4; assert(cycle:Run(context) and builds[5]=='one','timeout restarts without cancelling placement')
mode={'build',{claretEntry='one'}}; now=4.1
assert(cycle:Run(context) and builds[6]=='one','same-id foreign mode cannot inherit cycle')
records[2]={id='five',name='Five',templateData={1,1,{'uab1301',0,0,0}}}
now=4.2; assert(cycle:Run(context) and builds[7]=='one','changed results reset even when count is unchanged')
hover='ueb1101'
assert(not cycle:Run(context),'no eligible matching template falls back')
hover=nil; local fallback=cycle:Run(context)
assert(not fallback and hidden>0 and nativeHidden==7,'missing rollover hands off without hiding native strip')
hover='ueb1301'; world=false
assert(not cycle:Run(context),'world rollover is required')
assert(shown==7,'each successful filtered action shows its strip')
assert(lastShown.owner==lastShown.expected and lastShown.count==3,'presenter receives owned mode and matching records')
cycle:Destroy()
world=true
presenter.Show=function() error('preview failure') end
local noPreview=environment.Create(catalog,adapter,equivalent,presenter,function() return true end,function() return {} end)
local previewHandled,previewResult=noPreview:Run(context)
assert(previewHandled and previewResult and mode[1]=='build','preview failure does not undo successful placement')
noPreview:Destroy()
print('PASS: filtered templates, mode ownership, timeout, reverse cycle and fallback')
