# Pitfalls, past bugs, open gaps

> Claret-specific reference. Verify version-sensitive details in the selected tree and follow the current maintainer owner page.

> **Answers:** log messages, known traps, past bugs and their fixes, unverified claims, deferred code. **Read when:** something should work but does not, or code looks unused or broken. **Next:** the owner doc named in the row for the fix itself.

## Find a failure by log text

Start with the loaded build and the **first related error** in the same session. Keep the module path, feature ID, text after the colon and the first stack frame in your code. A later missing symbol can be the result of an earlier load failure. Redact personal paths before sharing a [short log excerpt](testing.md#in-game-checks).

### FAF and LuaPlus

These are diagnostic leads, not unique causes. Distinguish a thrown import error from a successful import that did not publish the requested field.

| Fragment or symptom | First check | How to distinguish causes |
|---|---|---|
| `access to nonexistent global variable "Create"` or a missing `Start` | Follow the import path back to the provider. | Look for a syntax error **before** the caller fails. If the file loaded, check that it [exports a module global](../../KnowledgeBase/luaplus.md#module-system) rather than returning a table or assigning a local to itself. |
| `access to nonexistent global variable` naming an optional service | Check the receiver and loaded version. | Use `rawget(module, 'name')` on a loaded provider, not to trigger [lazy loading](../../KnowledgeBase/luaplus.md#module-system). Handle a missing provider first. |
| A nil ID after removing and adding items | Inspect the last removal and first insertion. | Replay remove-last → refill → iterate. If index 1 exists but `table.getn` still reads zero, check for [mixed list operations](../../KnowledgeBase/luaplus.md#recorded-table-lengths). |

### Claret messages

Search for the literal fragment, without the changing version or error suffix. These are **source paths**, not a list of failures observed in one match. Checked 2026-12-12: Core 0.10.44, UI 0.2.139 and QoL 0.1.8 (`20261212-1`), Hotbuild 0.10.90 (`20261212-2`). Paths below are relative to the named mod.

| Log fragment | What failed | Next check |
|---|---|---|
| `Core API v1 is unavailable` | QoL `Main.lua` could not confirm `module_registry_v1`. | Verify the loaded Core and its [capability check](architecture.md#new-leaf-mod) before debugging QoL controls. |
| `UI initialization failed:` | Core `Main.lua` caught a failure during UI startup and started teardown. | Read the attached error first. The registry may already be gone when you query it. |
| `welcome window failed:` | Core could not show the welcome window. | Look for `ready; replay=` afterwards. This warning alone does not mean the menu failed. |
| `feature registration failed:` | Core could not register or bind a pending feature. | Check the ID and option subscription. The failed entry is removed; a late registration instead reports failure to its caller. |
| `start failed:` | Core `modules/Lifecycle.lua` caught a failure during startup. | Inspect `start(scope)` and callbacks it invokes immediately. The feature can remain registered in [state `error`](architecture.md#diagnose-a-missing-feature). |
| `feature failed:` | An active controller failed after startup. | Find the feature ID and the event that fired. With a `[ClaretUI]` prefix, inspect that child in UI `modules/Runtime.lua` even if `claret.ui` is still running. |
| `cleanup failed:` | A cleanup raised while the scope was closing. | Read nearby startup or callback errors too: cleanup can be logged **before** the original failure. Check [reverse cleanup order](architecture.md#scope-lifecycle) and double destruction. |
| `Module event failed:` | A Core menu registration listener raised. | The callback receives no arguments. [Read a fresh snapshot](architecture.md#keep-a-module-list-current) instead of indexing its first argument. |
| `Leave check failed:` | Core `modules/Menu.lua` caught an exception in the editor's leave check. | Verify `editor.CanLeave(intent, continueCallback)` without `self`. A normal refusal to leave does not produce this warning. |
| `Inline resize failed:` or `Page language refresh failed:` | An inline editor callback raised. | Compare the [editor signatures](menu.md#sections): resize receives `self`, language refresh does not. |
| `Selection context failed:` | Hotbuild `modules/Runtime.lua` could not build the selection context. | Inspect `Adapter:Context` and the error suffix. This happens after dispatch begins; a missing assignment follows a [different path](hotbuild.md#diagnose-a-missing-shortcut). |
| `Selection lock disabled for this match:` | Hotbuild `Main.lua` stopped the lock after an error. | Check the exception and view setup. Delis v6 prevents setup without this warning. Hotbuild 0.10.122 can lock units without QoL. |
| `Selection lock filter unavailable:` or `Builder selection unavailable:` | QoL `Main.lua` failed to load one optional provider. | Only older Hotbuild builds need the QoL lock filter. A builder failure affects QoL Smart Selection with or without Hotbuild. |

## Smart Selection without Hotbuild

Core 0.10.50 logs `Smart selection active without Hotbuild` after attaching the standalone service. This confirms startup only. Check for `Smart selection registration failed`, `Smart selection unavailable` or `Box selection unavailable` if a filter is missing. Verify a physical drag separately.

## Engine traps

Use [Claret dialect rules](../ui-rules.md#luaplus-dialect) for banned syntax and [verified engine findings](../tech-findings.md) for timer, module and list behaviour. A common integration trap is `rawget(_G, 'ReUI')`: it can miss the dependency. Check the loaded module and its capabilities through [the extension contract](architecture.md#new-leaf-mod).

## UI bugs already paid for

| Symptom | Cause | Rule |
|---|---|---|
| Mex panel failed to start (0.2.50) | multiplied by `layout.Scale` directly | `Scale` is a callable `LazyVar`; use layouter sizing or `ScaleNumber` |
| `nonexistent global variable Create/Start` (UiSection, AcuHealth) | files used `local` + `return {...}` | export module globals |
| Overlay/dialog behind a raised panel | frozen depth number | live depth closure |
| Crash on hover after close | tooltip still holding a destroyed control | `DestroyMouseoverDisplay` on close |
| Close-cancel destroyed the editor | `CanLeave` destroyed state on `continuation(false)` | cancel must not destroy |
| Clicks swallowed below a shrunken panel | container taller than the panel kept its rect | resize the scroll viewport with the panel |
| Empty band under a collapsed section eats input | hit area outside the visible window | clamp hit areas |
| Controls vanish when opening a section | embedded editor built while the panel was hidden | build in `AfterParentShow` |
| Wrong English names in the order list | category table passed to `Catalog:DisplayName` | pass the full blueprint |
| Stuck pressed colour after a closing callback | button state resolved in the click callback | engine resolves after `ButtonRelease` |
| `GetBlueprint` failed in UI 0.2.9 | unknown | do not repeat the pattern; log and fall back |

## Data and compatibility

An empty legacy `key` does not mean that a preset is unused. Check the [keyboard assignments and both FAF layers](hotbuild.md#diagnose-a-missing-shortcut) before considering a repair or downgrade.

### Preset round-trip

**Symptom:** saving one record drops metadata from a different one. A validator can accept a record, then rebuild it from only the fields it understands. Tests that cover only rejected records miss this failure.

Reproduced on 2026-12-12 with Hotbuild 0.10.90 build `20261212-1` and the in-memory stubs from `Tests/hotbuild-profile-corruption.lua`:

1. Create a version 1 profile with two valid presets and a third with a malformed grid. Add distinct sentinel fields to the profile root, the first preset, its first entry and the malformed preset.
2. Rename only the second preset using `Runtime:Commit`. Reload the saved table from the stub, not from the normalized model.
3. The first three sentinels disappear. The quarantined preset retains its sentinel. `Model.lua` reconstructs accepted bindings and entries, while `Export` reuses raw quarantined records. This is a mock result, not evidence that a specific user's profile contained these fields.

**Fix in working build `20261212-2`:** `Model.lua` copies unknown fields separately on load and restores them only on export. Within each preset, entries are matched by kind and normalized ID. A blueprint ID is lowercased; an action ID keeps its case. List position is not an identity.

The matching test suite adds case A2 to `Tests/hotbuild-profile-corruption.lua`. The `20261212-1` suite lacks that case. Check grid metadata, nested tables, reload, reordering and both outcomes of a deletion: a failed save must retain the metadata, while a later addition after a successful deletion must not inherit it.

## Deferred code (do not delete, do not wire)

See [deferred functionality](../known-limitations.md#deferred-functionality) for the dormant Core HUD modules. An inactive path is a **wiring decision**, not a lazy-loading property of `import`. For active cargo behaviour, trace `AppendTransportCargo` in `ClaretCore/Main.lua` and its `ReUICargoIndicator.lua` path before touching `CargoSelection.lua`.

## Community claims still unverified

Use the [claim and evidence table](../tech-findings.md#community-claims-current-status). An unverified statement is not a project rule.
