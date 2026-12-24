# FAF 3840 UI engine facts

This reference describes stock FAF UI behavior. Start at the heading for the API you need.

Baseline: [FAF 3840](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/version.lua#L37), `d0f37b8a`. Source links checked 2026-12-16; they establish Lua call paths and annotated contracts, not live results. Match `lua/version.lua` in your target archive. 3841 differences are marked explicitly.

## Mod loading and UI lifecycle

A mod is a folder with [`mod_info.lua`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/MODS.LUA#L36-L83). This example needs no ReUI. Replace the sample identity before shipping; follow the [Vault checklist](release.md#before-release).

```lua
name = 'Example Overlay'
uid = 'replace-with-a-unique-release-uid'
version = 1                        -- integer release version
description = '...'
author = 'Your name'
selectable = true
enabled = true
exclusive = false
ui_only = true                     -- client UI only
```

- **Native:** use the [mod skeleton](architecture.md#mod-skeleton). In [`gamemain.lua`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/gamemain.lua#L537-L568), the provider calls `CreateUI(isReplay)`. On teardown it destroys `gameParent` **before** running callbacks registered by `AddOnUIDestroyedFunction(func)`.
- That registration appends to a list. Don't append another closure on each feature toggle. Stop subscriptions and threads on disable; tolerate already-destroyed controls on session teardown. See [feature lifecycle](architecture.md#feature-lifecycle).
- In [3841 `gamemain.lua`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L820-L838), `AddBeatFunction(fn, throttle, key)` appends even if the key already exists, and `RemoveBeatFunction(fn, key)` removes the first matching function **or** key, then stops. Retain the registered callback and a unique key; test two enable/disable cycles and an unrelated listener. Do not treat this like the keyed selection observable.
- **Only with ReUI:** [loader and hooks](reui.md#loader) for `Main.lua`, `ReUI.Require` and UI phases; [options](reui.md#options) for `Options.lua`. These are not stock entry points.

**A setting is saved but only takes effect after a toggle.** ReUI 1.4.1's [`CreateUI` hook](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/hook/lua/ui/game/gamemain.lua#L1) runs [`PostCreateUI` inside the wrapper](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Core/Modules/Loader.lua#L256-L266). The enclosing stock provider still calls `AdjustFrameRate` after that wrapper returns ([3840](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/gamemain.lua#L543-L549), [3841](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L544-L553)). For example, a saved `options.frametime = 16` can overwrite an earlier `SC_FrameTimeClamp` write; the [3841 stock writer](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L358-L395) exits early if `vsync == 1`. Trace the writers on fresh startup and compare with a mid-session toggle. Source order does not measure FPS or diagnose desyncs.

### Native hook order

If two mods hook the same native script, avoid relying on incidental order. If a provider must be present and apply its hook first, list its UID in both `requires` (presence) and `after` (order when active). For ordering against an optional mod, use `after` without `requires`; use `before` for the reverse relationship.

The manifest comments for [3840](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/MODS.LUA#L105-L139) conflict about whether `requires` supplies an implicit `after`. The loader does not fill that default, and the sorter reads only explicit `before` and `after` for active mods in its filtered list: [3840 loader](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/MODS.LUA#L538-L562), [3840 sorter](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/MODS.LUA#L605-L632), [3841 loader](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/MODS.LUA#L538-L562), [3841 sorter](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/MODS.LUA#L605-L632). A cycle logs `Inconsistent mod order lists, load order will be arbitrary` and falls back to the unsorted list ([3841](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/MODS.LUA#L654-L702)). Check both mods enabled in the target game: does each wrapper call the function it captured exactly once? ReUI registration phases are a separate contract.

## Globals and helpers

- `import(path)` — [module environment, load failures and lazy imports](luaplus.md#module-system).
- `LOG(msg)`, `WARN(msg)` — add a mod-specific prefix and build identity to make reports traceable.
- `GetSystemTimeSeconds()` — UI time in seconds.
- `ForkThread(fn)`, `WaitFrames(n)`, `WaitSeconds(n)` — coroutine helpers for deferred work.
- `IsDestroyed(control)` — guard before touching controls from deferred callbacks.
- `DiskGetFileInfo(path)` — existence check in the virtual filesystem (used by `lua/ui/uiutil.lua` and `lua/userInit.lua` caching).

## Perspective and player-only UI

In FAF 3841, [`GetFocusArmy()`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/engine/Core.lua#L238-L241) reports the focused army, not proof of control. The [replay army picker](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/replay.lua#L55-L64) can focus a player army. [`IsObserver()`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/engine/User.lua#L860-L863) is annotated to include the absence of an in-engine user army; the [stock chat consumer](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/chat/ChatController.lua#L374-L385) checks replay, observer and focus separately.

For player-only data or actions, require a known non-replay, non-observer context and a valid controllable army. Recheck on changes and before dispatch; a positive followed army alone is insufficient. Test positive focus with `IsObserver() == true` as well as a live player, a replay following an army, no focus and unavailable role data. These are source contracts and test cases, not a measurement of every native observer transition.

## Blueprints, categories and buildability

- Blueprint table: global `__blueprints` in UI. Key by blueprint id; read `General.UnitName`, the top-level `Description` (not `General.Description`; see [3841 `GetShortDesc`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/unitviewDetail.lua#L215-L227) and its [label caller](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/unitviewDetail.lua#L823)), `Interface.HelpText`, `Physics.SkirtSizeX/Z`, `Physics.SkirtOffsetX/Z`, `CategoriesHash`/categories as needed.
- [`GetUnitCommandData(selection)`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/engine/User.lua#L604-L617) reports the **union** for a selection. Pass its third result (an `EntityCategory`, not a Lua table) to `EntityCategoryGetUnitList` for blueprint IDs.
- “One selected unit can build X” does **not** mean “every selected unit can.” For per-unit checks use the third result of `GetUnitCommandDataOfUnit(unit)` or query a singleton list. Check the [dispatch path](#issuing-orders) separately.
- `GetCurrentTechTab()` is a [construction module function](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/construction.lua#L2875), not a bare global.
- Unit categories used in tests and code: `ENGINEER`, `MOBILE`, `FACTORY`, `STRUCTURE`, `COMMAND`, `SUBCOMMANDER`, `BUILTBY...FACTORY`.

## Economy readouts

**Why does my unit panel disagree with the army bar when storage runs out?** Separate demand, actual use and production before comparing values. For an available UI-side `UserUnit`, the [3840 `GetEconData()` contract](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/engine/User/UserUnit.lua#L146-L149) describes [requested, consumed and produced fields](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/engine/User/UserUnit.lua#L91-L97) for mass and energy. [3841 uses the same fields](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/engine/User/UserUnit.lua#L91-L97). It does not expose a per-unit debt field; blueprint maintenance alone does not measure live build or upgrade demand.

- The stock [3840 rollover](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/unitview.lua#L138-L179) computes net from its own data as production minus the larger of requested and consumed.
- The stock army bar uses aggregate actual expense above 0.5 stored, and aggregate requested expense otherwise; it multiplies by ticks per second ([3840](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/economy.lua#L418-L424), [3841](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/economy.lua#L425-L431)). Do not apply that conversion to per-unit values without checking their units in the game.

If you only have a symbol from [HardlySoftly's April 2021 Moho dump](https://gist.github.com/HardlySoftly/fc4945cf6fb99e1f8f0e1b8fbb023971), use it to find the matching UI declaration and stock caller in your build. The dump mixes simulation and UI calls and does not establish access, units or behavior for a current build. Check the same unit while idle, building and resource-starved before labeling what your panel displays.

## Read a factory queue for display

To **inspect**, start with [stock unit rollover, FAF 3841](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/unitview.lua#L642-L656). The rollover follows `GetGuardedEntity()` until there is no next target, then passes that terminal unit to `PeekCurrentFactoryForQueueDisplay`. Reading the hovered unit directly is a different question. Decide whether the display describes an individual producer or its controlling factory; do not aggregate a shared queue again for each assisting factory. The [3841 helper](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/userInit.lua#L469-L484) temporarily switches the queue, restores the previous factory or clears it on the normal return path, and returns the queue; [3840 also defines it](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/userInit.lua#L466-L481). This isn't an order or a saved template. Don't add a second switch-and-restore or change selection just to read one known factory. These source checks (2026-12-21) do not establish atomic cleanup on errors, how to discover every factory, or how often to poll. In game, select A, keep B on a different queue, and let C assist B and D assist C. Compare direct and rollover reads and count a shared queue only once. Selection A, its active queue and orders must remain unchanged.

## Issuing orders

- [Stock construction](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/construction.lua#L1395-L1473) separates upgrades, placement and production. Placement clears the active template and starts a command mode with `name = blueprintId`; entering that mode is **not** issuing the player's placement order.
- Production uses `IssueBlueprintCommand('UNITCOMMAND_BuildFactory', blueprintId, count)` against the current selection. The stock item path then refreshes the UI. For `EXTERNALFACTORY` entries it substitutes `GetCreator()`, deduplicates targets and uses the targeted helper.
- [`IssueBlueprintCommandToUnits`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/userInit.lua#L378-L392) in this build temporarily changes selection, suppresses selection handling and caches command mode. A throw can interrupt restoration. Do not treat it as an atomic operation.
- [Template handling](#templates) differs for a queue and a layout. Copy data before transforming it; do not assume the engine copies it for you.
- Never issue orders in a replay or observer context. Apply the [player-only role and focus checks](#perspective-and-player-only-ui).

## Selection

- Read `GetSelectedUnits()` outside the engine callback. `SelectUnits(list)` changes the actual selection and can trigger another notification.
- Subscribe with `gamemain.ObserveSelection:AddObserver(callback, key)` and detach with `gamemain.ObserveSelection:AddObserver(nil, key)`. Use a unique key; the [observable](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/shared/observable.lua#L12-L26) stores one callback per name.
- [3840](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/gamemain.lua#L609-L649) and [3841](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L614-L650) publish `oldSelection`, `newSelection`, `added` and `removed` before `DeselectSelens`. Copy the IDs immediately: the table is reused, `GetSelectedUnits()` can return `nil` here, and modifiers are not a gesture ID.
- **Unit identity:** in 3841, [`UserUnit:GetEntityId()`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/engine/User/UserUnit.lua#L151-L154) is annotated with [`EntityId` (a string alias)](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/engine/Sim/Entity.lua#L3-L6), and [stock `gamemain`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L577-L584) indexes `UnitData` with that result directly. An annotation is not a measurement of the native return type. Do not discard a valid string ID with a numeric-only guard or coerce IDs passed to native APIs. For your own map, normalize only when the compared producers' ID representations are known to be equivalent. Recheck the live unit handle, owner and death state; a matching ID alone does not establish that a cached unit is still valid. Test a string ID and any other representation observed in your target, an invalid ID, and a replacement handle.
- **Missing unit?** Compare the incoming `newSelection` to the final roster after stock and mod callbacks. If absent on entry, a remove-only filter cannot add it back. For Shift-add, compare the delta to the old selection. Before a deferred correction re-read the roster and reject stale work.
- **No event?** Ignored or hidden transactions can bypass the observer. [3840 `selection.Hidden`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/selection.lua#L43-L57) calls the callback unprotected; [3841](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/selection.lua#L44-L63) sets the ignore flag, protects the callback and attempts restoration before rethrowing. This is not a guarantee against errors in cleanup itself. Do not add a second `Hidden` around an already protected stock call: [3841 `ResetOrderQueues`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/construction.lua#L199-L208) owns its selection transaction, and [command mode](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/commandmode.lua#L234-L253) has a single cached mode, not a nesting stack. Compare both selected IDs and command mode before and after a call; restoring the selection alone can hide a lost build cursor.
- A target returned by `UserUnit:GetGuardedEntity()` is positive evidence of an active Guard order, not a complete detector for repair or every kind of assist.
- Do not generalise data about own units to enemies. Intelligence limits are engine-side and unverified as a general rule.

## Templates

| Template | Profile and reader | Stock consumer |
|---|---|---|
| Structure layout | `build_templates` · [`build_templates.lua:GetTemplates()`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/build_templates.lua#L69-L70) | [Placement](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/construction.lua#L1505-L1522) takes the first blueprint from `templateData[3][1]`, enters build mode, then passes `templateData` to `SetActiveBuildTemplate`. |
| Factory queue | `build_templates_factory` · [`templates_factory.lua:GetTemplates()`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/templates_factory.lua#L52-L65) | [Queue replay](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/construction.lua#L1384-L1393) reads **named** fields `entry.id` and `entry.count` from `templateData` in order. Upgrades use a different branch. |

Keep names, icons and unknown fields. Check the owner's save path before editing a profile. For layout previews, [3841 `templateUtils.lua`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/templateUtils.lua#L24-L87) accounts for footprint, skirt and offset, not just the blueprint's centre. Don't assume that helper exists on 3840.

## Profiles and preferences

- In [`lua/user/prefs.lua`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/user/prefs.lua#L81-L114), `GetFromCurrentProfile(fieldName)` builds a path. `SetToCurrentProfile(fieldName, value)` indexes a **literal** field and does nothing without a valid current profile. A dotted read like `ExamplePanel.width` is not a matching nested write. Update the parent `ExamplePanel` while retaining siblings.
- A setter returning normally does not prove a disk write. [`SavePreferences()`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/engine/User.lua#L1023-L1028) flushes preferences and is expensive; the game normally saves on exit. Follow the owner's save policy and verify after restart, not by forcing a flush on every edit.
- ReUI option values live under `UIModsOptions`. A standalone mod can use its own namespaced top-level profile field instead.
- `UserKeyMap` and `UserDebugKeyMap` are separate saved layers; `UserKeyActions` holds user actions. `keyDescriptions` is imported from `lua/keymap/keydescriptions.lua`, not stored in the profile.
- Keep reads free of writes. Validate migrations, preserve unknown fields, and handle failed saves. FAF does not implement a mod’s schema, rollback or quarantine for it.

## Key mapper

Do not confuse a **saved layer**, a **merged map**, an **action definition** and a **runtime binding**. See [3840 `keymapper.lua`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/keymap/keymapper.lua#L37-L103) and [3841](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/keymap/keymapper.lua#L37-L103).

| Question | Read first |
|---|---|
| Who owns a chord? | Read `UserKeyMap` and `UserDebugKeyMap` separately. `NormalizeKeyBinding(key)` orders modifiers for comparison. Check IDs, not display names. |
| What does `GetCurrentKeyMap()` show? | With a saved normal map, it overlays the saved debug map or the preset debug map. A matching debug key wins. Without a saved normal map it uses the preset maps. This is **not** a readback of `IN_*` changes. |
| Which shortcut can a hint display? | [`GetCurrentKeyBinding(action)`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/keymap/keymapper.lua#L95-L114) searches saved normal, saved debug and then default maps by action. It may return a default chord even after that chord is cleared or reassigned. Compare the effective merged map and action behind that chord; none of these calls reads back runtime `IN_*` changes. |
| Where did an action go? | `GetKeyActions()` overlays stock definitions on user actions and drops IDs containing a hyphen. Give `SetUserKeyAction(id, table)` a unique ID such as `ExampleOverlay_Toggle`; `nil` removes the user definition. |
| What is the action behind a chord? | `GetKeyMappings()` resolves to action tables. [`GetKeyMappingDetails()`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/keymap/keymapper.lua#L263-L279) returns `{id, name, category, key, action}` by chord. Both can omit unresolved IDs. Missing does **not** mean free. |
| Why does a chord look free but still trigger Hotbuild? | In 3841, [`GenerateHotbuildModifiers()`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/keymap/keymapper.lua#L281-L312) adds `Shift-` and `Alt-` variants for `hotbuilding`, `hotbuildingAlternative` and `hotbuildingExtra` if those keys are absent from resolved mapping details; [Hotbuild installs them in the runtime map](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/keymap/hotbuild.lua#L189-L193). Compare normalized generated chords as well as both raw saved layers. The generated list is not saved state or a runtime readback. |

**Before saving:** [`SetUserKeyMapping(key, oldKey, actionID)`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/keymap/keymapper.lua#L115-L162) calls `ClearUserKeyMapping(key)` and can also remove `oldKey`. Recheck both. [`SaveUserKeyMap()`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/keymap/keymapper.lua#L183-L192) writes the merged map into the normal field. A hidden normal owner can be lost even when editing another chord. Test with two different IDs on the same chord in the raw layers, then compare both layers after the unrelated edit and restart. Do not silently overwrite an owner.

**After F1:** [`keybindings.lua`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/dialogs/keybindings.lua#L70-L78) saves, clears and repopulates the runtime map. In session it also rebuilds Hotbuild modifiers and labels. [`CloseUI`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/dialogs/keybindings.lua#L541-L580) calls the [popup's synchronous close path](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/controls/popups/popup.lua#L58-L63). If wrapping it to restore a temporary overlay, preserve the prior call and check other close paths: not every rebuild need pass through that wrapper. `IN_AddKeyMapTable` and `IN_RemoveKeyMapTable` are not persistence APIs.

## Minimap and HUD hooks

[`ToggleMinimap`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/minimap.lua#L196-L216) exits early when `gamemain.gameUIHidden` is set. Otherwise it updates the display, calls `SetLayout` and writes `stratview`. It is not a temporary hide primitive. Compare current visibility with the saved preference; restore only state you changed.

## Simulation bridge

`ui_only` does not mean every UI call is purely visual. [`SimCallback`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/engine/User.lua#L1212-L1216) can request a named simulation callback with arguments and optional selection. [`RingWithStorages` and `RingWithFabricators`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/SimCallbacks.lua#L353-L405) check the selection and target. A matching name is not proof of success, availability on another build or permission to automate an action. Inspect both caller and receiver before attributing a [desync](testing.md#triage-a-log).

### Receive-only sync subscriptions

- In [3841 `UserSync.lua`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/UserSync.lua#L33-L52), use `AddOnSyncHashedCallback(callback, category, id)` for one delivered `Sync` category, e.g. `Ping`, rather than replacing `OnSync` or its stock display handler just to observe a notification. Register when the relevant UI owner exists; use a mod-owned ID and remove that exact `(category, id)` with `RemoveOnSyncHashedCallback(category, id)` on teardown. Re-registering the same pair replaces its callback, so avoid collisions and reject late work from a retired UI.
- Unlike the old whole-`Sync` callback API (which protects each call and removes a failing listener), [hashed dispatch](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/UserSync.lua#L144-L163) calls listeners without `pcall`. Contain failures in your own optional UI consumer so they cannot interrupt later listeners or stock processing. Pass native data through unchanged; copy only needed fields, validate current visibility and scope, and do not infer missing history. For example, [stock `Ping` dispatch](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/UserSync.lua#L369-L371) follows the listener phase. Test two register/remove cycles, an unrelated listener and a local callback failure.
- In FAF 3841, [`UserSync` invokes listeners](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/UserSync.lua#L144-L163) before it [merges `Sync.UnitData` into the UI cache and removes `ReleaseIds`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/UserSync.lua#L218-L226). A hashed listener gets its category's payload, not the updated global cache. Treat that payload as a delta; do not rely on callback iteration order or assume the payload lists every visible unit.
- **Focus-scoped UI:** [3841 `NoteFocusArmyChanged`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/SimSync.lua#L158-L173) writes `Sync.FocusArmyChanged = {new = new, old = old}`, not a history list. Invalidate old focus-scoped state on a delivered change even if the next frame sees the same army again (A → B → A). When two categories in a packet must agree, the [whole-packet callback API](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/UserSync.lua#L24-L31) lets you inspect the transition and data together (`AddOnSyncCallback(callback, id)`, `RemoveOnSyncCallback(id)`). Do not accept old-scope data on an announced departure; revalidate the current focus and [player role](#perspective-and-player-only-ui) before reading or publishing new-scope data. Listeners run before the [stock focus handlers](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/UserSync.lua#L295-L301). Test both delivered changes between frame polls and a departure packet while the getter still reports the earlier focus. The Lua source establishes packet shape and dispatch order, not the native getter timing or delivery of every transition.
- `ReleaseIds` removes entries from that cache. [A focus-army change can release still-living units](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/SimSync.lua#L158-L173), so a release must not be interpreted as a death event.
