-- Exercises the same optional module as a disposable in-game scenario. No renderer.
local g = setmetatable({}, {__index = _G})
assert(loadfile('KnowledgeBase/visual_layout.lua', 't', g))()

local function rect(l, t, r, b)
    return {left = l, top = t, right = r, bottom = b}
end
local function rejects(check, expected, a, b)
    local ok, why = check(a, b)
    assert(ok == false and why == expected, expected .. ' vs ' .. tostring(why))
end
local function invalidRead(control, expected)
    local r, why = g.ReadRect(control)
    assert(r == nil and why == expected, expected .. ' vs ' .. tostring(why))
end
local function lazy(value)
    return setmetatable({}, {__call = function() return value end})
end

-- Callable LazyVars like the MAUI API; each read is a new pixel snapshot.
local c = {Left=lazy(-10.5), Top=lazy(4), Right=lazy(30), Bottom=lazy(22.5)}
local r = assert(g.ReadRect(c))
local bounds = rect(-10.5, 4, 30, 22.5)
assert(g.CheckInside(r, bounds) and r.left == -10.5 and r.bottom == 22.5)
c.Right = lazy(31)
assert(r.right == 30)
rejects(g.CheckInside, 'outside-right', assert(g.ReadRect(c)), bounds)
invalidRead(nil, 'missing-control')
invalidRead({Left=function() error('unresolved') end}, 'unresolved-control')
invalidRead({Left=lazy(1),Top=lazy(1),Right=lazy(1),Bottom=lazy(2)}, 'zero-width')

local inside = g.CheckInside
assert(inside(rect(0, 5, 1, 21), bounds))
rejects(inside, 'outside-left', rect(-11, 5, 1, 21), bounds)
rejects(inside, 'outside-top', rect(0, 3.9, 1, 21), bounds)
rejects(inside, 'outside-bottom', rect(0, 5, 1, 22.6), bounds)
rejects(inside, 'subject:missing-rect', nil, bounds)
rejects(inside, 'bounds:missing-rect', bounds, nil)
rejects(inside, 'subject:invalid-left', rect(nil, 5, 1, 6), bounds)
rejects(inside, 'subject:invalid-top', rect(0, '5', 1, 6), bounds)
rejects(inside, 'subject:invalid-right', rect(0, 5, 0/0, 6), bounds)
rejects(inside, 'subject:invalid-bottom', rect(0, 5, 1, 1/0), bounds)
rejects(inside, 'bounds:invalid-left', bounds, rect(-1/0, 0, 1, 6))
rejects(inside, 'subject:inverted-width', rect(2, 5, 1, 6), bounds)
rejects(inside, 'subject:zero-width', rect(2, 5, 2, 6), bounds)
rejects(inside, 'subject:inverted-height', rect(0, 7, 1, 6), bounds)
rejects(inside, 'bounds:zero-height', bounds, rect(0, 5, 1, 5))

local a, separate = rect(0, 0, 10, 10), g.CheckSeparate
assert(separate(a, rect(10, 3, 12, 4)))  -- shared edge
assert(separate(rect(10, 10, 11, 11), a)) -- corner
assert(separate(rect(5, -2, 8, -1), a)) -- gap on one axis
rejects(separate, 'overlap', a, rect(9.9, 9.9, 15, 11))
rejects(separate, 'overlap', rect(3, 3, 6, 6), a)
rejects(separate, 'overlap', a, a)
rejects(separate, 'first:zero-height', rect(0, 2, 1, 2), a)
rejects(separate, 'second:missing-rect', a, nil)
