table.getn = table.getn or function(t) return #t end
local key = 'ClaretQoLBuilderGestureProbe'
local press = {Type='ButtonPress', KeyCode=1, Modifiers={Left=true, Shift=true}}
local release = {Type='ButtonRelease', KeyCode=1, Modifiers={Shift=true}}
local motion = {Type='MouseMotion', Modifiers={Left=true, Shift=true}}
local function fixture()
    local log, jobs, observers = {}, {}, {}
    local s = {log=log, observers=observers, calls=0}
    local view = {}
    local world = {viewLeft=view}
    local owner = {DisableHitTest=function() end}
    function owner:Destroy()
        if self.dead then return end
        self.dead = true
        self:OnDestroy()
    end
    s.owner, s.view, s.world = owner, view, world
    function s.selection(info)
        if observers[key] then observers[key](info or {added={1, 2}, removed={1}}) end
    end
    local function original(_, event)
        s.calls = s.calls + 1
        if s.failure then error(s.failure, 0) end
        local kind = rawget(event, 'Type')
        if (s.inside and kind == 'ButtonRelease') or (s.insideMotion and kind == 'MouseMotion') then
            s.selection()
        end
        return kind == 'ButtonRelease'
    end
    view.HandleEvent, s.original = original, original
    local env = setmetatable({
        import=function(path)
            if path == '/lua/ui/game/worldview.lua' then return world end
            if path == '/lua/ui/game/gamemain.lua' then
                return {ObserveSelection={AddObserver=function(_, callback, name) observers[name]=callback end}}
            end
            if path == '/lua/maui/group.lua' then return {Group=function() return owner end} end
            error(path)
        end,
        GetFrame=function() return {} end,
        IsDestroyed=function(node) return node.dead end,
        ForkThread=function(callback)
            local thread=coroutine.create(callback)
            local ok, marker=coroutine.resume(thread)
            assert(ok, marker)
            jobs[marker]=thread
        end,
        WaitSeconds=function(n) assert(n == 20); coroutine.yield('hard') end,
        WaitFrames=function(n) assert(n == 2); coroutine.yield('grace') end,
        LOG=function(message) table.insert(log, message) end,
    }, {__index=_G})
    assert(loadfile('../mods/ClaretQoL/modules/SelectionGestureProbe.lua', 't', env))()
    s.arm = env.Arm
    function s.run(job)
        local ok, err=coroutine.resume(jobs[job])
        assert(ok, err)
    end
    function s.has(fragment)
        return string.find(log[#log] or '', fragment, 1, true) ~= nil
    end
    return s
end

local s = fixture()
assert(s.arm() and not s.arm(), 'only an explicit single arming')
assert(s.view:HandleEvent(press) == false)
s.insideMotion = true
assert(s.view:HandleEvent(motion) == false)
s.selection()
s.inside = true
assert(s.view:HandleEvent(release) == true)
assert(s.observers[key] and s.calls == 3)
s.selection({})
s.run('grace')
assert(s.has('observed complete')
    and s.has('3:selection@held/lua +2 -1; 4:selection@held/outside +2 -1')
    and s.has('5:release-in; 6:selection@release/lua +2 -1')
    and s.has('7:release-return; 8:selection@post-release/outside +? -?'))
assert(not s.observers[key] and s.owner.dead and s.view.HandleEvent == s.original)
s.run('hard')
assert(#s.log == 2, 'deadline is inert after completion')

for _, result in ipairs({'timeout','no-visible-notification','record-cap','frame-destroyed'}) do
    local a = fixture()
    assert(a.arm())
    a.view:HandleEvent(press)
    if result == 'timeout' then a.run('hard')
    elseif result == 'frame-destroyed' then a.owner:Destroy()
    elseif result == 'no-visible-notification' then a.view:HandleEvent(release); a.run('grace')
    else for _=1,20 do a.selection() end end
    assert(a.has('inconclusive ' .. result) and not a.observers[key] and a.view.HandleEvent == a.original)
end

local unmatched = fixture()
assert(unmatched.arm())
assert(unmatched.view:HandleEvent({Type='ButtonPress', Modifiers={Shift=true}}) == false)
unmatched.selection()
assert(unmatched.view:HandleEvent({Type='ButtonRelease', Modifiers={Left=false, Shift=true}}) == true)
unmatched.run('hard')
assert(unmatched.has('inconclusive timeout') and unmatched.has('unmatched-ButtonPress@idle L=- S=1')
    and unmatched.has('selection@idle/outside +2 -1')
    and unmatched.has('unmatched-ButtonRelease@idle L=0 S=1'))

local replaced = fixture()
assert(replaced.arm())
local old = replaced.view.HandleEvent
local foreign = function(...) return old(...) end
replaced.view.HandleEvent = foreign
assert(replaced.view:HandleEvent(press) == false)
assert(replaced.view:HandleEvent(release) == true)
assert(replaced.has('inconclusive handler-replaced') and replaced.view.HandleEvent == foreign
    and not replaced.observers[key] and replaced.calls == 2)

local swapped = fixture()
assert(swapped.arm())
assert(swapped.view:HandleEvent(press) == false)
local nextHandler = function() return false end
local nextView = {HandleEvent=nextHandler}
swapped.world.viewLeft = nextView
swapped.selection()
assert(swapped.has('inconclusive view-replaced') and not swapped.has('selection@')
    and swapped.view.HandleEvent == swapped.original and not swapped.view.dead
    and nextView.HandleEvent == nextHandler and not swapped.observers[key])

local failing = fixture()
assert(failing.arm())
failing.failure = {}
local ok, err = pcall(failing.view.HandleEvent, failing.view, press)
assert(not ok and err == failing.failure and failing.calls == 1 and failing.has('handler-failure'))

local malformed = fixture()
assert(malformed.arm())
local event = setmetatable({}, {__index=function() error('bad instrumentation input') end})
assert(malformed.view:HandleEvent(event) == false)
assert(malformed.calls == 1 and malformed.has('probe-failure') and not malformed.observers[key])
print('PASS: bounded, passive mouse/selection ordering probe')
