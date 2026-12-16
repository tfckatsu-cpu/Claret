# FAF 3840 UI engine facts

This reference describes stock FAF UI behavior. Start at the heading for the API you need.

Baseline: FAF 3840, commit `d0f37b8a19aa1e6986edbe009a43652a25b37ab6`. Unless stated otherwise, **verified** means checked against that archive or a live session on that build. Read `lua/version.lua` inside your target archive before applying these findings: a later `lua.nx2` at the same path contained FAF 3841.

## Mod loading and UI lifecycle

A mod is a folder with `mod_info.lua`. This example needs no ReUI. Replace the sample identity before shipping; follow the [Vault checklist](release.md#before-release).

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

Native UI hooks are described in [mod skeleton](architecture.md#mod-skeleton). The hooks and entry points below belong to ReUI, if used.

- `Options.lua` runs at mod load and registers option tables before the UI exists.
- `Main.lua` defines `Main(isReplay)`; it runs once per session before game UI creation.
- `ReUI.Require{ 'ReUI.Core >= 1.7.0', ..., version = 3816, enabled = true }` at the top of `Main.lua` declares library and game-version requirements.
- UI controls may only be created after the game interface exists. ReUI phases: register hooks before UI creation, `OnPreCreateUI`, original `CreateUI`, post-create callbacks. Hook registration after UI creation is prohibited by ReUI.
- Destroy controls and remove subscriptions on disable or session end. See [feature lifecycle](architecture.md#feature-lifecycle).

## Globals and helpers

- `import(path)` — module loader, see `luaplus.md`.
- `LOG(msg)`, `WARN(msg)` — add a mod-specific prefix and build identity to make reports traceable.
- `GetSystemTimeSeconds()` — float seconds, UI-safe. No `GetSystemTimeSecondsOnlyForProfileUse` in UI.
- `ForkThread(fn)`, `WaitFrames(n)`, `WaitSeconds(n)` — coroutine helpers for deferred work (used to switch language one frame later).
- `IsDestroyed(control)` — guard before touching controls from deferred callbacks.
- `DiskGetFileInfo(path)` — existence check in the virtual filesystem (used by `lua/ui/uiutil.lua` and `lua/userInit.lua` caching).

## Blueprints, categories and buildability

- Blueprint table: global `__blueprints` in UI. Key by blueprint id; read `General.UnitName`, `General.Description`, `Interface.HelpText`, `Physics.SkirtSizeX/Z`, `Physics.SkirtOffsetX/Z`, `CategoriesHash`/categories as needed.
- `GetUnitCommandData(selection)` returns three values; the **third** is the available-blueprint category hash for that selection.
- `EntityCategoryGetUnitList(hash)` converts it to a list of blueprint ids.
- Check the selected unit’s available blueprints and the matching stock construction handler before offering placement. Blueprint availability alone does not tell you how to dispatch the action.
- `GetCurrentTechTab()` is a [construction module function](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/construction.lua#L2875), not a bare global.
- Unit categories used in tests and code: `ENGINEER`, `MOBILE`, `FACTORY`, `STRUCTURE`, `COMMAND`, `SUBCOMMANDER`, `BUILTBY...FACTORY`.

## Issuing orders

- Production: `IssueBlueprintCommand('UNITCOMMAND_BuildFactory', blueprintId, count)` against the current selection.
- `IssueBlueprintCommandToUnits` is **not** an engine primitive: it is a Lua helper that temporarily changes selection, caches command mode and restores it. An exception between the steps can skip restoration — no guard inside. Prefer direct `IssueBlueprintCommand` for the current selection; introduce extra targets deliberately.
- For attached factories (`EXTERNALFACTORY`), inspect stock `TranslateExFacUnits` and how it resolves the owning unit via `GetCreator()` before issuing production commands.
- Building placement is a **command mode**, not an order: clear any active build template, then enable build mode with `name = blueprintId`. The order is issued by the player's click, not by the mod.
- `SetActiveBuildTemplate` takes a **copy** of the geometry; the selected engineer must be able to build the whole composition. Factories and replays never execute build templates.
- After a factory order, native UI calls `construction.RefreshUI`.
- Never issue orders in a replay or observer context. Check replay mode and whether there is an active, controllable player or army; replay mode alone is not an observer check.

## Selection

- `GetSelectedUnits()` — current selection array.
- `SelectUnits(list)` — replaces selection; always restore afterwards when used as a transaction.
- `gamemain.ObserveSelection` is a FAF selection observable. Subscribe with `AddObserver(callback, key)`; remove it with `AddObserver(nil, key)`.
- FAF 3841 (`lua/ui/game/gamemain.lua:613–648`, checked 2026-12-03) reports `oldSelection`, `newSelection`, `added`, and `removed` before running the stock `DeselectSelens` filter. It provides no source tag; held modifiers do not prove a mouse gesture. `GetSelectedUnits()` is not a reliable read inside the engine callback. Copy the IDs you need rather than retaining the callback’s reused observable table.
- A post-selection filter can only remove units that FAF included. For a Shift-add workflow, preserve old selections and prune only confirmed additions. Let the stock filter finish first; it may schedule its own correction. Before a deferred write, check that a newer selection did not supersede the candidate and re-read the live roster. Keep cooperating filters behind one correction writer.
- A target returned by `UserUnit:GetGuardedEntity()` is positive evidence of an active Guard order, not a complete detector for repair or every kind of assist.
- A helper that uses hidden selection is still a selection transaction. Inspect restore order, error handling and army changes before relying on its cache.
- Do not generalise data about own units to enemies. Intelligence limits are engine-side and unverified as a general rule.

## Templates

- Construction templates: profile key `build_templates`, read through [`lua/ui/game/build_templates.lua:GetTemplates()`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/game/build_templates.lua#L69-L70) in FAF 3840. Records are data only.
- Unit (factory queue) templates: profile key `build_templates_factory`, read through [`lua/ui/templates_factory.lua:GetTemplates()`](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/ui/templates_factory.lua#L63-L64) in FAF 3840; records `{name, icon, templateData = {{id, count}, ...}}`. Creation and renaming stay in the game (construction panel Templates tab or FAF's `create_template_factory`). Preserve the game’s existing template data and verify the owner’s save path before implementing template edits.
- Preview maths for construction templates matches `lua/ui/templateUtils.lua` and ReUI `BuildTemplatePreview`: one scale for the whole composition, every building centred on its anchor and sized by `Physics.SkirtSizeX/Z` with `SkirtOffsetX/Z`, so multi-cell structures draw proportionally larger and flush.

## Profiles and preferences

- Read with `Prefs.GetFromCurrentProfile(fieldName)`. Write a single profile field with `Prefs.SetToCurrentProfile(fieldName, value)`, then persist the change with `SavePreferences()`. The reader builds a path; the writer indexes the literal field name. For nested data, update the parent field without losing siblings. Global `SetPreference` takes an absolute preference path.
- ReUI option values live under `UIModsOptions`. A standalone mod can use its own namespaced top-level profile field instead.
- `UserKeyMap` and `UserDebugKeyMap` are separate saved layers; `UserKeyActions` holds user actions. `keyDescriptions` is imported from `lua/keymap/keydescriptions.lua`, not stored in the profile.
- Keep reads free of writes. Validate migrations, preserve unknown fields, and handle failed saves. FAF does not implement a mod’s schema, rollback or quarantine for it.

## Key mapper

Profile fields and mapping details checked 2026-12-12 in FAF 3840 ([prefs.lua](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/user/prefs.lua#L89-L114), [keymapper.lua](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/keymap/keymapper.lua#L53-L103)) and installed 3841 (`f643861f`, same files). The remaining calls below describe the 3840 snapshot.

| Call | Contract |
|---|---|
| `SetUserKeyAction(id, table)` | register an action; `nil` removes it |
| `SetUserKeyMapping(key, oldKey, actionID)` | assign a combination; `oldKey` may be `nil` |
| `ClearUserKeyMapping(key)` | clear one combination |
| `GetCurrentKeyMap()` | key → actionID |
| `GetKeyMappingDetails()` | [map by chord](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/keymap/keymapper.lua#L263-L279) → `{id, name, category, key, action}`; omits unresolved actions |
| `GetKeyMappings()` | key → action table (new map) |
| `NormalizeKeyBinding(key)` | canonical modifier order |

- Use stable, unique action IDs. In this snapshot `GetKeyActions` drops IDs containing a hyphen; use an underscore instead, e.g. `ExampleOverlay_Toggle`.
- Compare owner action IDs, not table identity. Normalize the chord, then compare the runtime map and saved layers. Absence from the details view does not prove a chord is free: unresolved actions can be omitted. Do not silently overwrite a different ID. Check both the destination and an optional `oldKey` before using `SetUserKeyMapping`; the [3840 implementation](https://github.com/FAForever/fa/blob/d0f37b8a19aa1e6986edbe009a43652a25b37ab6/lua/keymap/keymapper.lua#L134-L161) can clear both assignments. Retest after the F1 dialog rebuild and after restart on a disposable profile.
- F1 dialog: `lua/ui/dialogs/keybindings.lua` — `CloseUI` is public; `OnClosed` calls the local `ConfirmNewKeyMap`, which rebuilds runtime bindings. `lua/ui/controls/popups/popup.lua` `Close` calls `OnClosed` synchronously before `Destroy`. A hook after `CloseUI` can therefore reapply a temporary overlay without a timer.
- Runtime map helpers used by other mods: `IN_ClearKeyMap`, `IN_AddKeyMapTable`, `IN_RemoveKeyMapTable`, `hotbuild.addModifiers`. Removing a key with `IN_RemoveKeyMapTable` is temporary: F1 or any rebuild restores the saved assignment.
- Do not reset the global key map and do not overwrite another mod's assignment. Reject a conflicting capture and show the owner.

## Minimap and HUD hooks

- Manual minimap visibility uses the FAF `stratview` preference. Keep temporary visibility changes separate from the player’s saved choice.
- Inspect `ToggleMinimap` and `SetLayout` in `/lua/ui/game/minimap.lua`; check the game’s `gameUIHidden` state before altering visibility.

## Simulation bridge

`SimCallback` reaches the simulation from a `ui_only` mod. `RingWithFabricators` and `RingWithStorages` live in `lua/SimCallbacks.lua` and are callable (verified).
