-- Synthetic one-slot cache and guarded category selector, no engine/UI input.
-- Stock source: FAF 3841 f643861f, commandmode.lua Cache/Restore and
-- ui/controls/worldview.lua OnCursorAttackAlt. Restore does not clear the cache.
local D=setmetatable({},{__index=_G})
assert(loadfile('../mods/ClaretUI/modules/SelectionDiscovery.lua','t',D))()
local function model(initialMode,initialData,oldMode,oldData)
    local h={mode=initialMode,data=initialData,cache=oldMode,cacheData=oldData,
        selection={{id=1}},candidate={{id=2}},ignored=false,cacheWrites=0,restores=0,
        scans=0,mutations=0,logs={}}
    h.commands={
        GetCommandMode=function()
            if h.readFailure then error('mode getter failed') end
            return {h.mode,h.data}
        end,
        CacheAndClearCommandMode=function()
            h.cacheWrites=h.cacheWrites+1
            h.cache,h.cacheData,h.mode,h.data=h.mode,h.data,false,false
        end,
        RestoreCommandMode=function(owned)
            h.restores=h.restores+1
            if h.cache and h.cacheData then h.mode,h.data=h.cache,h.cacheData end
            h.lastRestore=owned
        end,
    }
    function h:Scan(commands)
        return D.Run(function()
            self.scans=self.scans+1
            assert(self.ignored and not self.mode,'selection acquisition must be guarded')
            self.selection=self.candidate
            if self.fail then error('scan failed') end
            return self.selection
        end,function() return self.selection end,function(on)
            self.ignored=on;self.mutations=self.mutations+1
            if on and self.rejectSuppression then return false end
        end,function(value)
            assert(self.ignored);self.selection=value
            self.mutations=self.mutations+1
        end,function(w) self.logs[#self.logs+1]=w end,commands)
    end
    return h
end
for _,state in ipairs({{'build',{name='ueb0101'}},{'order',{name='RULEUCC_Repair'}}}) do
    local h=model(false,false,state[1],state[2])
    local original=h.selection
    assert(h:Scan(h.commands)==h.candidate and h.selection==original and not h.ignored)
    assert(h.scans==1 and h.cacheWrites==0 and h.restores==0 and not h.mode
        and h.cache==state[1] and h.cacheData==state[2], 'empty command mode must not replace any existing cache')
    h.commands.RestoreCommandMode() -- native Alt release
    assert(h.mode==state[1] and h.data==state[2], 'the owner restores the original modeData identity')
    local manual=model(state[1],state[2])
    original=manual.selection
    assert(manual:Scan(manual.commands)==manual.candidate and manual.selection==original)
    assert(manual.cacheWrites==1 and manual.restores==1 and manual.lastRestore==true
        and manual.mode==state[1] and manual.data==state[2], 'only the active-mode caller may acquire and restore a lease')
end
do
    local old={name='old'}
    local h=model(false,false,'build',old)
    local original=h.selection
    h.fail=true
    assert(not h:Scan(h.commands) and h.selection==original and not h.ignored)
    assert(h.cacheWrites==0 and h.restores==0 and h.cache=='build' and h.cacheData==old
        and #h.logs==1 and not h.mode, 'failed empty-mode scan also leaves the cache unchanged')
    h.fail=false
    h.rejectSuppression=true
    local samples=h.scans
    assert(not h:Scan(h.commands) and h.scans==samples and h.selection==original and not h.ignored)
    assert(h.cacheWrites==0 and h.restores==0 and h.cacheData==old,
        'failed selection suppression never restores an unowned native cache')
    h.rejectSuppression=false
    h.readFailure=true
    local scans,mutations=h.scans,h.mutations
    assert(not h:Scan(h.commands) and h.scans==scans and h.mutations==mutations,
        'an unreadable command mode cannot authorize selection acquisition')
    h.readFailure=false
    h.commands.GetCommandMode=function() return {'build',false} end
    assert(not h:Scan(h.commands) and h.scans==scans and h.mutations==mutations,
        'an active mode without restorable data must not acquire the cache')
    h.commands.GetCommandMode=function() return {'order',true} end
    assert(not h:Scan(h.commands) and h.scans==scans and h.mutations==mutations,
        'an active mode with malformed data cannot acquire the cache')
    h.commands.GetCommandMode=function() return nil end
    assert(not h:Scan(h.commands) and h.scans==scans and h.mutations==mutations,
        'malformed command state fails closed before touching selection')
    assert(h.cacheWrites==0 and h.restores==0)
    assert(h:Scan(nil)==h.candidate and h.selection==original and not h.ignored,
        'the existing no-command-mode API path for Engineers stays usable')
end
print('PASS: command-mode cache ownership, exact mode-data identity and guarded selection failure paths')
