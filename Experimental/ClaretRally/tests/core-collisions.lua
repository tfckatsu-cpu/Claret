local make=dofile('tests/core-fixture.lua')
local root=assert(arg[1])
local function n(t)local count=0; for _,_ in pairs(t) do count=count+1 end;return count end
local function run(spec)
 spec.coreRoot=root
 local f=make(spec,{own={enabled=true},old={},foreign={sentinel=77}})
 f.create(false)
 assert(not f.core.APIv1.GetModuleState('rally.overlay') and n(f.beats)==0 and n(f.sync)==0 and n(f.options.enabled.OnChanged.callbacks)==0)
 return f
end
local f=run({foreignLegacy=true})
assert(f.core.Localization.Text('claretrally.enabled')=='Foreign EN')
f.core.Localization.SetLanguage('ru')
assert(f.core.Localization.Text('claretrally.enabled')=='Foreign RU')
f.root:Destroy()
f=run({foreignPublic=true})
assert(f.core.APIv1.Localization.Text('claretrally.title')=='Foreign public EN')
assert(f.core.Localization.Text('claretrally.enabled')=='claretrally.enabled','public namespace collision should not mutate own legacy keys')
f.root:Destroy()
print('PASS public and legacy localization collisions fail closed, foreign keys untouched: '..root)
