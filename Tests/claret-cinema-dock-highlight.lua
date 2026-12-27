-- Mount the real post-UI hook twice against a shared synthetic FAF profile.
local world = assert(loadfile('Tests/caster-current-native-helper.lua', 't'))()
local w = world({replay = false, animate = true})
local G, runtime = w.G, w.r
local prefs = G.import('/lua/user/prefs.lua')
local seen = 'ClaretCinemaDockHintSeen'
local ready, failSave
w.stop()
G.SavePreferences = function() if failSave then error('fixture write failed') end end
G.ReUI.Require = function() end
G.ReUI.Core = {OnPostCreateUI = function(callback) ready = callback end}
G.ReUI.ClaretCore.Localization.Register = function() return true end
G.ReUI.ClaretCore.RegisterSettingsSection = function() return true end
G.import('/mods/ClaretCore/modules/Theme.lua').Metrics.title = 22
function w.root:GetTopmostDepth() return 1100 end
assert(loadfile('../mods/ClaretCinema/Main.lua', 't', G))()

local function Start()
    w.stop = runtime.Start(false)
    G.IN_ClearKeyMap()
    G.IN_AddKeyMapTable({A = {action = 'native', category = 'test'}})
    G.Main(false)
    ready()
    local owner = w.root.children[#w.root.children]
    return owner, owner.children[1]
end
local function Find(label)
    for _, node in ipairs(w.nodes) do
        if not node.dead and node.label == label then return node end
    end
end

assert(not runtime.HighlightDock(true) and w.profileWrites == 0, 'no strip yet: do not consume the introduction')
local owner, dock = Start()
local badge = assert(Find('Cinema drawer'), table.concat(w.warnings, '; ')).parent
local marker = badge.parent
assert(prefs.GetFromCurrentProfile(seen) == true and w.profileWrites == 1
    and not prefs.GetFromCurrentProfile('ClaretCinemaDock'), 'save only the per-profile hint flag')
assert(marker.passive and badge.passive and marker.Depth() > 1100 and marker.Left() == dock.Left()
    and marker.Width() == dock.Width() and badge.Left() > dock.Right() and Find('←')
    and not Find('Home'), 'point at the strip above the menu without opening the drawer or taking input')
w:tick(60)
assert(not marker.dead)
w:tick(12)
assert(marker.dead and not marker.frames and dock.alpha == 0.55, 'remove the entire hint after seven seconds')
owner:Destroy()
w.stop()

owner, dock = Start()
assert(not Find('Cinema drawer') and w.profileWrites == 1, 'a new session must not repeat the introduction')
assert(runtime.HighlightDock() and w.profileWrites == 1)
badge = assert(Find('Cinema drawer')).parent
assert(runtime.SetDockSettings({side = 'right', scale = 50, locked = true, y = 1}))
assert(Find('→') and badge.Right() < dock.Left() and badge.Bottom() <= w.root.Bottom()
    and badge.parent.Top() == dock.Top() and badge.parent.Height() == dock.Height(),
    'track size and side changes, keeping the caption on screen at the bottom edge')
w:tick(50)
assert(runtime.HighlightDock() and badge.dead)
w:tick(30)
assert(Find('Cinema drawer'), 'repeat clicks restart the timeout without stacking hints')
dock:HandleEvent({Type = 'ButtonPress'})
assert(not Find('Cinema drawer') and Find('Home'), 'the strip still opens and immediately dismisses the hint')
assert(runtime.HighlightDock() and runtime.GetDirector().Play('spin', false))
assert(not Find('Cinema drawer'), 'dismiss the hint when filming begins even with the HUD visible')
runtime.GetDirector().Stop()
assert(runtime.HighlightDock() and runtime.Toggle() and runtime.Perform('icons'))
assert(owner.hidden and not Find('Cinema drawer') and not runtime.HighlightDock(), 'no hint over hidden HUD')
assert(runtime.Perform('icons') and not Find('Cinema drawer'), 'restoring the HUD does not replay the hint')
assert(runtime.HighlightDock())
owner:Destroy()
assert(not Find('Cinema drawer') and not runtime.HighlightDock(), 'teardown removes the active marker and listener')
w.stop()

prefs.SetToCurrentProfile(seen, nil)
local theme = G.import('/mods/ClaretCore/modules/Theme.lua')
local rounded = theme.RoundedPanel
theme.RoundedPanel = function() error('fixture panel creation failed') end
owner = Start()
assert(not Find('Cinema drawer') and prefs.GetFromCurrentProfile(seen) == nil,
    'a failed introduction must not leave a permanent overlay or consume the hint')
owner:Destroy()
w.stop()
theme.RoundedPanel = rounded
failSave = true
owner = Start()
assert(Find('Cinema drawer') and prefs.GetFromCurrentProfile(seen) == nil,
    'failed save leaves the introduction available next session')
owner:Destroy()
w.stop()
print('PASS: Cinema highlights the actual drawer once per profile and on demand')
