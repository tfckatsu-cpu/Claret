# FAF engine findings

Initial review: 2026-11-10. Evidence is scoped to the build and date in each section. For the target build read `lua/version.lua` inside `lua.nx2` (read-only); the filename survives updates. Website documentation is not a build snapshot.

## LuaPlus dialect (verified 2026-11-18)

- **`#` is not a length operator.** The official syntax page treats it as a comment marker, and a real crash confirmed it: `ContextModel.lua` with `result[#result+1]` failed to load, the caller lacked the export, and `Runtime.Create` failed with `access to nonexistent global variable "Create"`. Use `table.getn` / `table.insert`. The runner rejects the `#` **length operator** statically.
- **Do not mix table-library sizing with direct appends or removals.** In [Lua 5.0.3 `ltablib.c`](https://www.lua.org/source/5.0/ltablib.c.html), `table.insert` and `table.remove` update recorded sizes, while `table.getn` reads them. Removing the last entry records zero: a direct write to slot 1 does not restore the length. Use the library for both operations, replace an existing slot directly, or maintain an explicit count for swap-removal. To empty a private cleanup stack, detach the old table and start a fresh one. In FAF 3841, Claret UI build `20261210-8` read a nil ID after pruning its upgrade roster (`game-28249312-1796934041397620500-7.log:4020`, confirmed 2026-12-11). Local recorded-size tests also reproduce the former Core cleanup, Hardcore quota and Cinema waypoint failures (2026-12-12).
- `continue` is banned by the project and the runner, even though the syntax page lists it; do not rely on it.
- No `goto`, no `//`; Lua 5.0-style `math.mod`.
- Upvalue limit per function: **32**. This includes locals passed through to nested callbacks. In FAF 3841 (`f643861f`), Hotbuild `20261213-2` failed to load `KeyboardEditor.lua` because the temporary setup function passed to `pcall` captured 33 values (`offline-1797195918622735200-1.log:5106,6926`, checked 2026-12-14). Inspecting surviving callbacks misses the setup function. The [static check](testing.md#static-checks-fail-before-any-test-runs) examines all compiled functions.
- Module tables are strict: reading a missing field raises `access to nonexistent global variable <name>`. Export every public function explicitly.
- `math.huge` may be absent (the menu test stub documents this) — use large literals or `1/0`.
- Strict lookup falls through to `_G` first. A name already defined there may resolve to the wrong symbol instead of raising. For optional exports, use `rawget` on an already loaded provider.
- [Ordinary `import`](../KnowledgeBase/luaplus.md#module-system) executes on a cache miss. Defer heavy imports by choosing the call site; keep `Runtime` imports at file scope where hooks need them. Claret UI `UiSection.lua`/`AcuHealth.lua` (2026-11-19) used `local` + `return`, leaving `Create`/`Start` unexported. Use module globals with fixed parameters. A thrown load error and a successful import with no public field are different diagnoses.

## Confirmed

- **Cinema free-camera flight investigation (2026-11-27):** Before Cinema 0.1.10, Move To started a timed `WorldCamera:MoveTo` even when the saved origin was disabled. The public reverse-engineered [CameraImpl.cpp at `39b95aaf`](https://github.com/Draiget/faf-re/blob/39b95aafda6b4f50597be1569a8de1fea5685162/src/moho/render/camera/CameraImpl.cpp#L1989-L1998) dispatches timed frames to `InterpolateBasis`; [its terrain intersection](https://github.com/Draiget/faf-re/blob/39b95aafda6b4f50597be1569a8de1fea5685162/src/moho/render/camera/CameraImpl.cpp#L2188-L2206) overwrites the interpolated focus on a hit without testing `cam_Free`. [UpdateCoords](https://github.com/Draiget/faf-re/blob/39b95aafda6b4f50597be1569a8de1fea5685162/src/moho/render/camera/CameraImpl.cpp#L2468-L2478) derives eye distance from zoom/FOV, and [uses the focus in the eye position](https://github.com/Draiget/faf-re/blob/39b95aafda6b4f50597be1569a8de1fea5685162/src/moho/render/camera/CameraImpl.cpp#L2521-L2531). By contrast, FAF Binary Patches [`TrueFreeCam` at `b8f962b`](https://github.com/FAForever/FA-Binary-Patches/blob/b8f962b56d62271301041801eb7390f1fd582135/section/TrueFreeCam.cpp) bypasses `ClampFocusPos` only.
  - Static comparison with installed `C:/ProgramData/FAForever/bin/ForgedAlliance.exe`, SHA-256 `DFF5E25EA82053DBBACF27ED20542FEC3693B48006377581DCF7FAF4EA9EC286`: PE image base `0x400000`; `0x7a90c1` calls `0x7a9ba0`, and `0x7aa2bc` calls `0x577bc0`, followed by a conditional write to three camera fields at offsets `0x360/364/368`. The `ClampFocusPos` entry `0x7a9470` jumps to `0x128f83b`, whose first instruction compares the `cam_Free` byte at `0x010a645f`. These observations match the reconstructed paths; they do not prove runtime execution or the user's exact cause.
  - The reconstructed [`SnapTo` path](https://github.com/Draiget/faf-re/blob/39b95aafda6b4f50597be1569a8de1fea5685162/src/moho/render/camera/CameraImpl.cpp#L2991-L3020) calls [`TargetManual` with duration zero](https://github.com/Draiget/faf-re/blob/39b95aafda6b4f50597be1569a8de1fea5685162/src/moho/render/camera/CameraImpl.cpp#L2849-L2879), unlike timed `MoveTo`. In the same installed exe `TargetManual` at `0x7a8d40` contains a direct call at `0x7a8e56` to the patched `ClampFocusPos` entry `0x7a9470`, consistent with that zero-duration path. The user tested Cinema moving probes in FAF on 2026-11-27: the linear, frame-driven `SnapTo` flight had no jump but lacked easing; native `MoveTo` jumped and its final view changed around terrain. Cinema 0.1.10 now uses eased frame-driven `SnapTo` for Move To, and the user confirmed that flight works in FAF. This supports the suspected terrain re-anchor, not the exact native instruction as the confirmed cause. Stop, preview, paused sessions and all camera angles remain unverified in game.
- For menu integration, inspect `lua/ui/game/tabs.lua` on the target build and [ReUI's menu registration](reui-notes.md#settings). Add a menu item rather than replacing the menu.
- The [November hook survey](archive/third-party-dependencies.md#gamemainlua-hooks) found 14 `gamemain.lua` hooks. File count does not determine order or prove conflict. Check the specific functions, calls to previous handlers, return values and cleanup.

FAF 3840 (checked 2026-11-14): `DiskGetFileInfo(path)` checks the virtual filesystem. See `lua/ui/uiutil.lua` (`UIFile`) and `lua/userInit.lua`. **Not a font diagnostic:** in Core 0.10.44 and 0.10.45 `modules/Welcome.lua:12–14,296`, `ShouldShowFontBlock()` returns true unconditionally (source checked 2026-12-16). Seeing [Nunito instructions](menu-rules.md#welcome-window) does not show that a font is missing or that FAF rendered it.

## Corrections to Reference Claims

Fact: the official [FAF syntax documentation](https://faforever.github.io/fa/development/start-here/lua-syntax) describes LuaPlus 5.01, `continue`, `!=`, bitwise `&`, `|`, and shifts; `^` means XOR, and exponentiation uses `math.pow`. A third-party repository's coding rules are not evidence of engine syntax. Claret can prohibit valid engine syntax for tooling compatibility. `#` is described as the start of a comment, not a length operator.

Source on available library differences: the [official documentation](https://faforever.github.io/fa/development), section “Specifics to the Lua environment.” `io`/`os` are restricted to initialization; do not design ordinary UI file configuration as in desktop Lua.

## Community Claims: Current Status

| Claim | Status | Why |
|---|---|---|
| Orders can only be appended to the end of the queue | Unknown | Reading GetCommandQueue and factory-queue actions does not prove limits on a unit's order queue; need the engine API for the specific version |
| UI cannot issue reclaim orders on props/buildings | Unknown | AOE can enter reclaim mode, but that does not prove programmatic issuance of an object-targeted order |
| Enemy information is available only on hover | Unknown in this absolute form | Need to check API, Sync, and visibility rules; do not generalize data about own units to enemies |
| Allied information requires an exe patch | Unknown | Capabilities depend on data type and engine version; Mouse/TeamMouse transmit some information themselves |
| Icons cannot be changed after loading | Unknown | Distinguish strategic icons, UI button images, and 3D unit textures; this claim has not been verified |
| nil is safe and GetFrame(1) crashes | Unknown for FAF 3840 | A report does not replace verification on the target engine |

## Shared-Scan Recommendations

A shared cache is justified only for the same data scope and acceptable staleness. Track consumers, stop scanning when none need it, reset on army change, bound per-frame work, and remove dead objects. Measure list retrieval separately from each consumer's work. Do not combine network cursors, hovered unit, and the full list of own units into one frequent poll.

Count scans at the provider, not once per consumer. See the [UMT v13 example](archive/third-party-dependencies.md#shared-unit-cache).

## Timing and callbacks

- FAF UI Lua (FAF3840, checked 2026-11-13): `GetSystemTimeSeconds()` is available for timing; `GetSystemTimeSecondsOnlyForProfileUse` does not exist in UI context (strict-globals error); `os` is unavailable. In Claret modules, `rawget(_G, ...)` may not see engine globals — use normal access guarded by `pcall`. Performance probes: `ClaretHotbuild/modules/OpenPerf.lua`, gated by `probeEnabled`.
- `SimCallback` reaches the simulation: `RingWithFabricators` and `RingWithStorages` are implemented in `lua/SimCallbacks.lua` (verified 2026-11-18). A `ui_only` mod may call them; the earlier "missing sim callbacks" finding was wrong.

## Profiles and key maps

Checked 2026-12-12 against FAF 3840 (`d0f37b8a`) and installed FAF 3841 (`f643861f`) at the same source locations:

- [lua/user/prefs.lua:89–114](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/user/prefs.lua#L89-L114): read with `Prefs.GetFromCurrentProfile(fieldName)` and write a **single field** with `Prefs.SetToCurrentProfile(fieldName, data)`. The reader builds a path; the writer indexes the literal field name. Global `SetPreference` takes a preference path and is not the profile setter.
- [lua/keymap/keymapper.lua:53–103](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/keymap/keymapper.lua#L53-L103): saved layers are `UserKeyMap` and `UserDebugKeyMap`. `UserKeyActions` holds user actions. `keyDescriptions` is an imported table from `lua/keymap/keydescriptions.lua`, not a profile field.
- [GetKeyMappingDetails](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/keymap/keymapper.lua#L263-L279) takes no arguments. Index its result by chord for `id`, `name`, `category`, `key` and `action`. It omits unresolved actions. Use the saved maps when checking ownership.
- [FAF 3841 `SaveUserKeyMap`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/keymap/keymapper.lua#L183-L192) can write the merged debug overlay into the normal field. Hotbuild `modules/KeyboardMaps.lua:47–55` writes the two edited maps again after that call (checked 2026-12-16 on 0.10.91 and 0.10.100). Verify this path was actually used: migration, a rebuild or another writer can run separately.
- To isolate a lost binding, capture both **raw** layers before the edit, after the save, after closing F1 and after restart on a synthetic or disposable profile. Find the first change. Check [ownership, migration and quarantine](hotbuild-rules.md#current-data-model) before proposing a repair.
- ReUI options use `UIModsOptions` in the reviewed builds. See [settings and first access](reui-notes.md#settings) before changing storage.
