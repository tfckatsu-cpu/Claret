table.getn = table.getn or function(t) return #t end

local function Load(path, env)
    assert(loadfile('../mods/' .. path, 't', env), 'load ' .. path)()
    return env
end
local function Env(fields) return setmetatable(fields or {}, {__index=_G}) end
local store = { future={x=12,y=18}, corrupt={x='raw',y=0} }
local setCount, flushCount, fail = 0, 0, false
local option = {
    Get=function() return store end,
    Set=function(_, value) store = value; setCount = setCount + 1 end,
    Save=function() end,
}
local layout = Load('ClaretCore/modules/MarkerLayout.lua', Env()).Create(option, function()
    flushCount = flushCount + 1
    if fail then fail = false; error('test flush failed') end
end)
layout.Register('ui.engineer')
layout.Register('hotbuild:lock')
layout.Register('corrupt')
assert(not layout.Has('qol.assist_target') and not layout.Set('other', 0, 0), 'unregistered contributors are not editable')
assert(not layout.Set('ui.engineer', 0, 57) and not layout.Set('ui.engineer', 0/0, 0), 'out-of-range offsets are rejected')
assert(layout.Get('corrupt') == nil and not layout.Set('corrupt') and setCount == 0, 'malformed data is not overwritten')
assert(layout.Set('hotbuild:lock', 0, -13), 'saving coordinates accepts zero on one axis')
local x, y = layout.Get('hotbuild:lock')
assert(x == 0 and y == -13 and store.future.x == 12, 'world position is a logical centre, and unrelated keys survive')
assert(layout.Set('hotbuild:lock', 0, -13) and setCount == 1, 'saving the same position is a no-op')
fail = true
assert(not layout.Set('hotbuild:lock', 1, 2) and store['hotbuild:lock'].y == -13, 'a failed flush restores the previous position')
assert(layout.Set('hotbuild:lock') and not layout.Get('hotbuild:lock') and flushCount == 4, 'reset resumes the renderer default')

local controls, drag = {}, nil
local scale = 0.75
local function Noop() end
local function Control(parent)
    local c = { parent=parent, Depth={Set=Noop}, Height={Set=Noop} }
    c.Width = setmetatable({Set=Noop}, {__call=function() return c.width * scale end})
    c.DisableHitTest, c.SetColorMask, c.SetSolidColor, c.SetColor = Noop, Noop, Noop, Noop
    function c:SetAlpha(alpha) self.alpha = alpha end
    function c:SetText(text) self.text = text end
    function c:SetTexture(texture) self.texture = texture end
    function c:GetRootFrame() return self.parent end
    table.insert(controls, c)
    return c
end
local function Layouter(_, c)
    local chain = {}
    function chain:AtLeftTopIn(_, x, y) c.x, c.y = x, y; return self end
    function chain:AtCenterIn() return self end
    function chain:Width(value) c.width = value; return self end
    function chain:Height(value) c.height = value; return self end
    return chain
end
local L = setmetatable({ScaleNumber=function(_, n) return math.floor(n * scale) end}, {__call=Layouter})
local theme = Load('ClaretCore/modules/Theme.lua', Env())
theme.Outline = function() return Noop, Noop end
local strings = Load('ClaretUI/modules/LocalizationStrings.lua', Env()).Strings
local deps = {
    ['/lua/maui/group.lua']={Group=Control},
    ['/lua/maui/bitmap.lua']={Bitmap=Control},
    ['/lua/maui/dragger.lua']={Dragger=function() return {Destroy=function() drag = nil end} end},
    ['/lua/ui/uiutil.lua']={CreateText=Control},
    ['/mods/ClaretCore/modules/Theme.lua']=theme,
}
local editor = Load('ClaretUI/modules/MarkerLayoutEditor.lua', Env({
    import=function(path) return deps[path] end,
    PostDragger=function(_, _, value) drag = value end,
}))
local language = 'en'
local before = setCount
local host = Control()
local refresh, cancel, positions = editor.Create(host, L, 1, theme.Metrics.markerLayoutBoard, layout, function(key)
    return assert(strings[language][key], 'translation exists: ' .. key)
end)
assert(setCount == before, 'opening the editor never saves')
local function Find(field, value)
    for _, c in ipairs(controls) do if c[field] == value then return c end end
end
local icon = assert(Find('texture', '/mods/ClaretHotbuild/textures/selection-lock.png'), 'padlock preview shows the actual texture').parent
assert(not Find('text', 'Assist target'), 'unavailable optional icons are hidden')
local originalX, originalY = icon.x, icon.y
local press = {Type='ButtonPress', MouseX=100, MouseY=100, KeyCode=1, Modifiers={Left=true}}
assert(positions.engineer.active and not positions.lock.active and positions.lock.icon.alpha < 1)
icon:HandleEvent(press)
assert(positions.lock.active and positions.lock.icon.alpha == 1 and not positions.engineer.active,
    'direct board drag raises the padlock even if it shares the engineer position')
drag:OnMove(200, 80)
assert(icon.x ~= originalX and icon.y ~= originalY and setCount == before, 'drag previews without writing preferences')
cancel()
assert(not drag and icon.x == originalX and icon.y == originalY, 'closing or switching cancels the draft')
icon:HandleEvent(press)
drag:OnMove(121, 100)
drag:OnRelease()
x, y = layout.Get('hotbuild:lock')
assert(x == 11 and y == 11 and not drag and setCount == before + 1,
    'mouse movement saves one logical offset at a fractional menu scale')
local center = icon.x + icon.width / 2
positions.lock.resize(200)
assert(icon.x + icon.width / 2 == center and setCount == before + 1,
    'enlarging the handle preserves its centre and never rewrites the position')
positions.lock.resize(100)
language = 'ru'
refresh()
assert(Find('text', 'Замок выделения'), 'the selected marker relocalizes in place')
Find('text', 'Сбросить позицию').parent:HandleEvent(press)
assert(not layout.Get('hotbuild:lock') and icon.x == originalX and icon.y == originalY,
    'reset only restores the selected marker and redraws its preview')
icon:HandleEvent(press)
drag:OnMove(500, 500)
host:OnDestroy()
assert(not drag and not layout.Get('hotbuild:lock'), 'destroy releases pointer capture without committing')

print('PASS: marker layout profile safety, optional padlock, scaled drag, reset, and cleanup')
