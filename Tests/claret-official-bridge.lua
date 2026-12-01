-- Official integration is fixed per component and owned by one Core session.
local env=setmetatable({}, {__index=_G})
assert(loadfile('../mods/ClaretCore/modules/OfficialModules.lua','t',env))()
local modules,features={},{}
local token=assert(env.Bind(function(definition)
    modules[#modules+1]=definition.id
    return true
end,function(id)
    features[#features+1]=id
    return true
end))
assert(not env.Bind(function() end,function() end), 'a second owner cannot silently replace the first')
assert(env.RegisterCinema({id='claret.ui',title='Cinema'}), 'cinema registers through its fixed route')
assert(env.RegisterUI({id='claret.hotbuild',title='UI'}), 'UI registers through its fixed route')
assert(env.RegisterHotbuild({id='claret.cinema',title='Hotbuild'}), 'Hotbuild registers through its fixed route')
assert(table.concat(modules,',')=='claret.cinema,claret.ui,claret.hotbuild',
    'caller-supplied IDs cannot redirect official registrations')
assert(env.RegisterHotbuildFeature(function() end,{}))
assert(env.RegisterUIFeature(function() end,{}))
assert(table.concat(features,',')=='claret.hotbuild,claret.ui', 'official feature IDs are fixed')
env.Unbind({})
assert(env.RegisterUI({title='UI'}), 'a different owner cannot unbind the active session')
env.Unbind(token)
assert(not env.RegisterUI({title='UI'}), 'disposed session cannot register official modules')
local replacement=assert(env.Bind(function() return true end,function() return true end))
env.Unbind(token)
assert(env.RegisterCinema({title='Cinema'}), 'old owner cannot unbind a replacement session')
env.Unbind(replacement)
print('PASS: fixed official registration routes and session ownership')
