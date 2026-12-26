# Structuring a standalone FAF UI mod

For lifecycle and engine calls, use the [FAF engine reference](engine.md#mod-loading-and-ui-lifecycle). Use [ReUI](reui.md) only if the target project depends on it. Verify the registration point against the installed build before wiring code.

## Mod skeleton

- Put `mod_info.lua` at the mod folder root. Use your own name and unique release UID, an integer version and `ui_only = true` for a client-only UI mod. See the [manifest example](engine.md#mod-loading-and-ui-lifecycle).
- **Native route:** for a receive-only feature, first check whether stock exposes an [additive sync subscription](engine.md#receive-only-sync-subscriptions). If a wrapper is needed, mirror a verified script path under [`hook/`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/MODS.LUA#L150-L161). Wrap the existing function, not a fresh import of the script you are extending. Do not rely on mod order.
- **ReUI route:** declare only required components, initialize settings before UI creation and register the feature on the verified phase. See [loader](reui.md#loader), [hooks](reui.md#hooks) and [options](reui.md#options).
- Keep feature code in the mod’s own folder and profile data under names the mod owns. Do not require another mod just to borrow its folder layout or design conventions.

**Native probe, FAF 3840.** Put this in `hook/lua/ui/game/gamemain.lua`. [`CreateUI(isReplay)`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/gamemain.lua#L154-L249) creates the parent. Call the captured function once, then check [`GetGameParent()`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/gamemain.lua#L865-L867). The probe writes no settings and creates no controls.

```lua
local previousCreateUI = CreateUI
function CreateUI(isReplay)
    local result = previousCreateUI(isReplay)
    if GetGameParent() then
        LOG('[ExampleOverlay] UI ready; replay=' .. tostring(isReplay))
    end
    return result
end
```

Check the log once on a normal start and once in replay. No marker? Check the active UID, folder layout, first Lua error and competing wrappers before debugging layout. This example forwards one result; match the argument and return contract of the actual function you wrap. Before adapting the probe or the included panel example, check [LuaPlus runtime traps](luaplus.md#runtime-traps), including globals such as `math.huge` that a modern test VM may provide but FAF may not.

## Feature lifecycle

1. Allocate controls only after the parent exists. Own event subscriptions, frame handlers, threads and controls together.
2. On refresh, edit existing state or destroy replaced controls. On disable or teardown, remove subscriptions, kill owned threads and destroy controls. Repeat enable/disable to expose leaked callbacks.
3. Keep UI input, logic and persistence separable enough to test. Prefer events; bound any repeated work. Do not rely on an assumed active army, selected unit, or focused control.
4. Verify actual input and rendering in the target game. Use [UI implementation](ui-code.md) and [testing](testing.md#in-game-checks).

**Partial startup:** the [3841 UI provider](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L544-L571) calls `CreateUI` directly; teardown is a separate path. If events must be observed before the captured creation function returns, register provisionally and defer rendering until startup succeeds. On a failed start (including a predecessor error), retire that generation immediately and attempt each owned cleanup even if another cleanup fails. Do not wait for normal teardown or remove another owner's callback. Preserve the predecessor's arguments, return arity and original error. In a mock, deliver an event during creation, make the predecessor throw after registration, invoke a retained old callback, then start again: no stale state or duplicate listener, and unrelated listeners survive. This tests the failure path, not how often native startup fails.
