# Structuring a standalone FAF UI mod

For lifecycle and engine calls, use the [FAF engine reference](engine.md#mod-loading-and-ui-lifecycle). Use [ReUI](reui.md) only if the target project depends on it. Verify the registration point against the installed build before wiring code.

## Mod skeleton

- Put `mod_info.lua` at the mod folder root. Use your own name and unique release UID, an integer version and `ui_only = true` for a client-only UI mod. See the [manifest example](engine.md#mod-loading-and-ui-lifecycle).
- **Native route:** mirror the path of a verified UI script under `hook/`. For example, `hook/lua/ui/game/gamemain.lua` can wrap stock [`CreateUI(isReplay)`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/gamemain.lua#L154) on FAF 3840. Call the prior function before attaching controls that depend on the created UI. Capture the function you wrap, call the prior implementation as required and preserve its result. Check where state becomes available and when the UI is destroyed; do not assume load order between competing mods.
- **ReUI route:** declare only required components, initialize settings before UI creation and register the feature on the verified phase. See [loader](reui.md#loader), [hooks](reui.md#hooks) and [options](reui.md#options).
- Keep feature code in the mod’s own folder and profile data under names the mod owns. Do not require another mod just to borrow its folder layout or design conventions.

## Feature lifecycle

1. Allocate controls only after the parent exists. Own event subscriptions, frame handlers, threads and controls together.
2. On refresh, edit existing state or destroy replaced controls. On disable or teardown, remove subscriptions, kill owned threads and destroy controls. Repeat enable/disable to expose leaked callbacks.
3. Keep UI input, logic and persistence separable enough to test. Prefer events; bound any repeated work. Do not rely on an assumed active army, selected unit, or focused control.
4. Verify actual input and rendering in the target game. Use [UI implementation](ui-code.md) and [testing](testing.md#in-game-checks).
