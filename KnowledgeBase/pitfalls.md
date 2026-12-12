# Pitfalls, past bugs, open gaps

> **Answers:** log messages, known traps, past bugs and their fixes, unverified claims, deferred code. **Read when:** something should work but does not, or code looks unused or broken. **Next:** the owner doc named in the row for the fix itself.

## Find a failure by log text

Start with the loaded build and the **first related error** in the same session. Keep the module path, feature ID, text after the colon and the first stack frame in your code. A later missing symbol can be the result of an earlier load failure. Redact personal paths before sharing a [short log excerpt](testing.md#in-game-checks).

### FAF and LuaPlus

These are diagnostic leads, not unique causes. For example, an empty module and a missing export can produce the same error.

| Fragment or symptom | First check | How to distinguish causes |
|---|---|---|
| `access to nonexistent global variable "Create"` or a missing `Start` | Follow the import path back to the provider. | Look for a syntax error **before** the caller fails. If the file loaded, check that it [exports a module global](luaplus.md#module-system) rather than returning a table or assigning a local to itself. |
| `access to nonexistent global variable` naming an optional service | Check the receiver and loaded version. | For an optional export on an existing module table, use `rawget(module, 'name')`. A missing required import or an absent module table must be handled earlier. |
| A nil ID after removing and adding items | Inspect the last removal and first insertion. | Replay remove-last → refill → iterate. If index 1 exists but `table.getn` still reads zero, check for [mixed list operations](luaplus.md#recorded-table-lengths). |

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
| `Selection lock disabled for this match:` | Hotbuild `Main.lua` stopped the lock after an error. | Check the exception and view setup. An absent QoL filter or detected Delis v6 instead takes an early return without this warning. |
| `Selection lock filter unavailable:` or `Builder selection unavailable:` | QoL `Main.lua` failed to load one optional provider. | Identify which provider failed. The lock needs the filter; the builder policy is a separate export. |

## Engine traps

| Trap | Symptom | Fix |
|---|---|---|
| `#t` in a module | module table stays empty; caller reports `access to nonexistent global variable "Create"` | `table.getn`, `table.insert` |
| `local function X` + `X = X` | nothing exported, same error | `function X()` at module level |
| trailing `return { ... }` | chunk return value ignored by `import` | export module globals |
| varargs in expression position (`f(x, ...)`) | module load aborts, empty table | fixed parameters |
| > 32 upvalues | load-time error in nested closures | hoist into a table, split functions |
| reading an unassigned module field | strict table raises `access to nonexistent global variable` | export everything; guard optional fields |
| `math.huge` | may be absent | `1/0` or a large literal |
| `GetSystemTimeSecondsOnlyForProfileUse` | strict-globals error in UI | `GetSystemTimeSeconds` |
| `type(x) ~= 'function'` on a Maui class | valid control rejected (classes are callable tables) | `x == nil` check |
| `rawget(_G, 'ReUI')` | `nil` in Claret modules; labels/feature registration break | direct `ReUI...` access inside `pcall` if needed |
| standard Lua compiler says OK | still fails in LuaPlus | run `Tests/check-core.cjs`, then check in game |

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

`ClaretCore/modules/Construction*.lua`, `Orders*.lua`, `Multifunction*.lua`, `SelectionIgnore*.lua`, `CargoSelection.lua` are a deliberate deferred replacement for the ReUI HUD (ADR-010). They are preserved and tested, and never loaded in game (`import` is lazy). Wiring them — including an ownership decision against `ReUI.Construction` — is a separate future step.

The cargo bridge uses ReUI private APIs (`ReUI.UI.Global.Construction`, `TransportCargo` handler fields) that were never verified against the installed version; it fails soft with a `WARN`.

## Verification gaps (as of 2026-11-21)

- Tests prove logic and data handling only. Rendering, input routing, drag, scale, dialogs and engine orders are unproven by the suite.
- Pending in-game checks: Hotbuild preview after closing, sizes and seams, unit-layer tiling, unit row; Claret UI input under a short column, both locales, ACU Health scale persistence, both alert thresholds and their release, shield at zero, dragging; cargo indicator builds 132/134/135/126/127; dialog depth after a panel raise; UI scale at extremes; duplicate legacy key in a real profile; Shift intercept after build 147.
- Performance has not been measured for Claret.

## Community claims still unverified

| Claim | Status |
|---|---|
| Orders can only be appended to the end of a queue | unknown — no engine API check |
| UI cannot issue reclaim orders on props/buildings | unknown |
| Enemy information is available only on hover | unknown in that absolute form |
| Allied information requires an exe patch | unknown; depends on data type and version |
| Icons cannot be changed after loading | unknown; strategic icons, button images and 3D textures are different things |
| `nil` is always safe, `GetFrame(1)` crashes | unknown for FAF 3840 |

Never promote these to rules without a check against `lua.nx2` or a live session.

## Documentation hygiene

- Treat handoff notes as a record of prior work. Confirm the build and relevant source before carrying a conclusion forward.
- Keep community claims separate from observations and verified rules.
- Empty-texture log noise `GetResource: Invalid name ""` was observed once and not investigated.
- A document that no longer matches the code is updated or moved to history; it is never left as current-looking prose.
