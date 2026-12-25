-- Optional source-backed replacement for the fixture's OptionValue adapter.
-- Pass a local ReUI Options 2.0.1 source folder (Options.lua + Modules/OptionRef.lua
-- and Modules/ReactiveOption.lua), or a flat directory with these three files.
-- Only engine preference access, the ReUI class/event primitives and unused
-- option widgets are modeled. No upstream source is included in this repository.
return function(f,g,source)
    local function read(name)
        local handle=io.open(source..'/'..name,'rb')
        if not handle then
            handle=assert(io.open(source..'/'..string.gsub(name,'^Modules/',''),'rb'))
        end
        local body=handle:read('*a');handle:close();return body
    end
    local function event()
        local e={callbacks={}}
        function e:Add(fn) self.callbacks[fn]=true end
        function e:Remove(fn) self.callbacks[fn]=nil end
        function e:Invoke(sender,v)
            local todo={};for fn in pairs(self.callbacks) do table.insert(todo,fn) end
            for _,fn in ipairs(todo) do if self.callbacks[fn] then fn(sender,v) end end
        end
        return e
    end
    local eventMarker={}
    local function class(base)
        return function(definition)
            return setmetatable(definition,{__index=base,__call=function(proto,...)
                local instance=setmetatable({},{__index=proto})
                local c=proto
                while c do
                    for key,v in pairs(c) do if v==eventMarker then instance[key]=event() end end
                    c=rawget(getmetatable(c) or {},'__index')
                end
                instance:__init(...);return instance
            end})
        end
    end
    -- These fields emulate the source's real, separate preference namespace.
    -- Explicit writes to any unrelated key would fail the fixture immediately.
    local coreStore={language='en'}
    g.GetPreference=function(path,default)
        local owner,key=string.match(path,'^UIModsOptions%.([^%.]+)%.(.+)$')
        assert(owner=='ClaretReclaim' or owner=='ClaretCore',path)
        local value=(owner=='ClaretCore' and coreStore or f.store.own)[key]
        if value==nil then return default end
        return value
    end
    g.SetPreference=function(path,value)
        local owner,key=string.match(path,'^UIModsOptions%.([^%.]+)%.(.+)$')
        assert(owner=='ClaretReclaim' or owner=='ClaretCore',path)
        if owner=='ClaretCore' then coreStore[key]=value
        else
            assert(string.match(key,'^claret_exact_'),'foreign setting changed')
            table.insert(f.saves,key);f.store.own[key]=value
            if f.failSave then f.failSave=false;error('mock failed save') end
        end
    end
    local reui=g.ReUI
    reui.Core.Class=class; reui.Core.Property=function(spec)return spec end
    reui.Core.Events.EventProperty=function()return eventMarker end
    reui.Get=function()return nil end
    local savedImport=g.import
    local cache={}
    local env=setmetatable({}, {__index=g})
    env.import=function(path)
        if cache[path] then return cache[path] end
        if path=='/lua/lazyvar.lua' then return {Create=function(value)
            return setmetatable({v=value,Set=function(self,v)self.v=v end},{__call=function(self)return self.v end})
        end} end
        if path=='/lua/user/prefs.lua' then
            return {GetFromCurrentProfile=function(path)
                if path=='ClaretReclaim' or path=='ClaretCore' then return {} end
                return savedImport('/lua/user/prefs.lua').GetFromCurrentProfile(path)
            end}
        end
        if path=='/lua/ui/game/tabs.lua' then return {AddToMenu=function() end} end
        if string.sub(path,1,6)=='/mods/' then return savedImport(path) end
        if path=='Modules/OptionRef.lua' or path=='Modules/ReactiveOption.lua' then
            local module=setmetatable({import=env.import},{__index=env})
            assert(load(read(path),'@ReUI/'..path,'t',module))()
            cache[path]=module;return module
        end
        return {} -- unrelated ReUI options UI, never opened in this fixture
    end
    -- The only dialect adaptation: native FAF generalized table iteration.
    local body=string.gsub(read('Options.lua'),'for optName, defaultValue in values do','for optName, defaultValue in pairs(values) do')
    assert(load(body,'@ReUI/Options.lua','t',env))()
    assert(env.Version=='2.0.1','wrong ReUI Options version')
    reui.Options=env.Main(true)
end
