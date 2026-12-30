# Testing

How Claret tests work and how to add one without weakening the suite.

## Run from a clean clone

With Node.js and npm, run from the project root:

```shell
npm ci --prefix Tests --ignore-scripts
node Tests/check-docs.cjs
node Tests/check-core.cjs --target repo --quiet
```

`--target repo` checks the release mirrors under `mods/` using tests from the same checkout. When the optional `ClaretHardcore` mirror is absent, the runner reports its test as skipped and excludes it from the pass count. It does not need FAF, sibling mods or `.tools/`. For a baseline, use tests and mirrors from the same committed snapshot; an in-progress checkout can have newer tests than its mirrors.

## Run against installed working mods

After the same dependency install, run `node Tests/check-core.cjs --target live --quiet`. `live` is the default and requires all six working mod folders under the sibling `../mods/`, including `ClaretHardcore`. A missing target is an error. The additional live-mode mirror check bans changelog filenames; it does not parse or run mirror code.

## Documentation checks

- For runner evidence and publication faults, use `python3 -B -m unittest discover -s Tests -p "test_faf_artifacts.py"` and the [scenario contract](../KnowledgeBase/replay-runner.md#scenario-contract). `faf-scenario-observations.lua` checks the actual driver against same-HP wrong units and wrong focus owners; it is not native input or visual review.

After dependency setup, run `node Tests/check-docs.cjs` from the checkout root. The default `--target repo` checks only this checkout. `--target live` checks the working originals. Both modes work without private notes. Neither command starts FAF or writes files.

- Checks linked routes in the guide, maintainer, [reference](reference/README.md), and [archive](archive/README.md) indexes, relative inline Markdown links and heading anchors, and project skill references. Public guide links must stay inside `KnowledgeBase/`, and project names and internal paths must stay out. The [action index](../KnowledgeBase/native-key-actions.md) is checked for scope leaks, duplicates and a matching `N unique IDs` count, not parsed as prose. When refreshing it, compare IDs and categories against the pinned source: the gate neither fetches URLs nor detects a one-for-one ID swap.
- Parses fenced `lua` examples in scanned documents with the runner's pinned Lua 5.1 parser. Errors point to the source line; the parser's bracketed location is relative to the example. Use a comment for omitted steps, and `text` for intentionally invalid syntax. Parsing does not execute examples or reproduce LuaPlus.
- Checks the Core signature tables and direct example calls in `Context/reference/architecture.md` against the selected mod tree. See [Core API checks](#core-api-checks) for coverage and conventions.
- Flags private paths in public prose, damaged control characters and known incorrect FAF keymap spellings. Checks direct Lua fixture references and installed runner dependencies. It cannot resolve computed paths, test skill activation or prove that a dependency is committed. Run on the exact candidate checkout before publication.
- Compares the selected tree's README, `Main.lua`, `mod_info.lua` and UIDs. Checks literal `Claret… >= x.y.z` entries in `ReUI.Require` against that tree and requires a Core minimum for each feature mod. In `repo` mode, each feature’s [dependency row](dependency-map.md#claret-edges-current) must match its Core minimum and Core UID pin. These rows describe mirrors, not `live`. External ReUI versions are not checked.

An error gives the file and line (line 1 for file-wide checks) and a nonzero exit. These checks complement the Lua suite; neither a valid link nor a matching manifest proves the described behaviour.

For changes to the optional [standalone source lookup](../KnowledgeBase/source-lookup.md), run `python3 -B Tests/test_faf_source.py` from the repository root (Windows: `py -3 -B Tests/test_faf_source.py`). This invokes the real command on temporary loose and packed fixtures, not the live game. Python is not needed for the mod suite.

For the [offline skirmish and replay runner](../KnowledgeBase/replay-runner.md), run `python3 -B -m unittest discover -s Tests -p "test_faf*.py"` (Windows `py -3 -B`). These checks use synthetic files and window mocks. For the live Notifications example, pass `--scenario Tests/fixtures/faf-notifications.lua --capture` with the installed ReUI, ClaretCore and ClaretUI manifests and folders. Add `--skirmish SCMP_036` for player UI or leave it out to check the observer UI in a replay. The fixture targets the automatic thumbnail in Claret UI 0.2.179 and a fresh profile with the welcome dialog. It calls MenuKey.Open and row handlers directly. Check the three sample alerts, their bounds and the space left after collapsing the page.

### Core API checks

`Tests/check-doc-api.cjs` reads the Lua syntax tree for Core `Main.lua`, `modules/Localization.lua`, `modules/PublicLocalization.lua` and `modules/Lifecycle.lua`. It follows the table returned by `Main`, its `APIv1` reference and the localization providers. It also reads the methods on the object returned by `NewScope`. No game code runs.

1. Give each [direct Core or v1 function](reference/architecture.md#cross-mod-services-in-core) and [scope method](reference/architecture.md#scope-lifecycle) one row. The first cell must contain just the signature in backticks. Use source parameter names in order, even when a parameter is optional. A local parameter rename prompts review; it does not necessarily break a Lua caller.
2. A missing row points to Lua. A stale or duplicate row points to Markdown. If an export moves behind a new factory or conditional, check the actual public surface before changing the reader. The checker does not follow arbitrary Lua expressions, legacy dictionary methods or conditional integration hooks.
3. In this guide, reserve `api`, `core` and `scope` for these receivers. Direct calls in its Lua fences are checked for spelling, dot versus colon and explicit argument count. Table-call syntax counts as one argument. Aliases, computed keys, callback signatures, argument types, return values and free-form prose require review.
4. For behaviour use the [focused tests](#find-the-first-regression-test). A clean signature check cannot verify listener timing, menu order or cleanup in FAF.

## Runner

Start with the smallest relevant test during iteration. Expand coverage for shared APIs, hooks, migrations and cross-mod behaviour. Reuse results only for an unchanged candidate in the same tree. Run the full suites for [shipped candidates](release-checklist.md#3-local-checks). Docs-only edits need the [documentation checks](#documentation-checks) alone.

- Use `--only <substring>` for a focused run. Repeat it for related tests, for example `--only claret-module-registry.lua --only claret-menu.lua`. Each file runs once. An unmatched pattern or a selection containing only skipped files is an error. Static checks cover all mods in the target tree once per run.
- Every selected-tree shipped manifest must declare `ui_only = true` once as an unconditional global assignment with a literal Boolean value. The syntax-tree check rejects missing, computed and ambiguous declarations, even during focused runs. It is not a guarantee about arbitrary Lua effects or simulation behaviour. For changes to this guard run `node --test Tests/manifest-ui-only.test.cjs`; the tests use synthetic manifests in temporary folders, not the live game.
- Static LuaPlus operator checks also reject a binary `%` expression in mod code; use `math.mod`, not stock-Lua modulo syntax. Percent characters in strings, format patterns and comments are valid. For changes to that guard run `node --test Tests/lua-dialect-static.test.cjs`; it checks copied trees, not a native LuaPlus interpreter.
- For runner diagnostics add `--timings`. It prints setup and static time, progress with elapsed milliseconds per file, and total time. With `--quiet --timings`, only failed files and files taking at least one second get individual timing lines. These numbers measure the local harness only.
- Auto-discovery: regular `Tests/*.lua` files run except `*-helper.lua`. The summary separates passed, failed and skipped **files**, not scenarios or assertions. `--quiet` suppresses per-file success output, not skips, the target, build IDs, or totals.
- The runner parses the selected tree with Lua 5.1 grammar and executes selected tests in Fengari (Lua 5.3 with `math.mod` shimmed). Test fixtures keep their legacy `../mods/` paths in `loadfile` and `dofile`; in repo mode the harness redirects that prefix to `mods/`. Test-helper paths are unchanged.
- Dependencies are locked in `Tests/package-lock.json` and loaded from `Tests/node_modules/`. Do not use a working-mod pass as evidence for a Git snapshot or vice versa.

## Find the first regression test

From a clone run `node Tests/check-core.cjs --target repo --only core-smoke.lua`. Pick case-sensitive filenames below and use one `--only` per filename. For [working originals](#run-against-installed-working-mods) change the target to `live`. Check that the selected tests cover the specific behaviour you changed.

| Symptom | Start in the target mod | Focused test in `Tests/` |
|---|---|---|
| Page visible, feature not running | Core `Main.lua`, `modules/Registry.lua` · [state lookup](reference/architecture.md#diagnose-a-missing-feature) | `core-smoke.lua` |
| Extension title untranslated, ID rejected | Core `modules/PublicLocalization.lua`, `ModuleRegistry.lua` | `claret-public-api.lua` |
| Core shortcut stolen or lost after reload | Core `modules/MenuKey.lua` | `claret-menu-key.lua` |
| Missing or duplicate launcher row; draft lost on cancel | Core `modules/ModuleRegistry.lua`, `Menu.lua` | `claret-module-registry.lua`, `claret-menu.lua` |
| A callback survives a restart or one overlay takes down others | Core `modules/Lifecycle.lua`; UI `modules/Runtime.lua` | `core-lifecycle-isolation.lua`, `claret-ui-isolation.lua` |
| Factory template label disappears | Hotbuild `Main.lua`, `modules/BuildKeyLabels.lua` | `hotbuild-build-key-label-integration.lua` |
| Broken profile row or wrong key replaced | Hotbuild `modules/KeyboardBindings.lua`, `KeyboardMaps.lua` | `hotbuild-profile-corruption.lua`, `hotbuild-keyboard-editor.lua` |
| Active hotkey transfer, mod groups, backup warning or rollback | Hotbuild `modules/BindingTransfer.lua`, `TransferActions.lua`, `TransferPresets.lua`, `KeyboardBindings.lua` | `hotbuild-transfer.lua`, `hotbuild-p1-key-transactions.lua` |
| Gameplay backup code, restore, validation or restart | Hotbuild `modules/BackupCode.lua`, `ProfileBackup.lua`, `BackupDialog.lua`, `KeyboardBindings.lua`, `Runtime.lua` | `hotbuild-backup.lua` |
| Missing FAF command, technical picker or native key assignment | Hotbuild `modules/FafActions.lua`, `KeyboardEditor.lua`, `KeyboardBindings.lua` | `hotbuild-keyboard-editor.lua`, `hotbuild-context-runtime.lua` |
| Box selection stops when Hotbuild is disabled | Core `modules/SelectionStandalone.lua`, QoL `Main.lua` and `modules/SelectionBox.lua` | `core-selection-direct-gate.lua`, `hotbuild-selection-integration.lua` |
| Selection changes twice or old units disappear | Core `modules/SelectionService.lua` and `modules/SelectionHandoff.lua`; Hotbuild `modules/SelectionLock.lua`; QoL `modules/SmartSelectionEngine.lua` | `core-selection-handoff-lock.lua`, `claret-qol-smart-pipeline.lua` |
| Unit missing before a selection filter | QoL `modules/SelectionTrace.lua` · [hotkey, box or builder?](hotbuild-rules.md#missing-sacu-in-a-mixed-selection) | `claret-qol-selection-trace.lua` for the probe, not the live gesture |
| Ctrl-Move installs in a replay or chooses the wrong provider | QoL `Main.lua` | `claret-qol-ownership.lua` (installation and replay gate; `CtrlInput.Install` is stubbed) |
| Ctrl-Move starts twice, or fails to rearm on a selection change | QoL `modules/CtrlInput.lua` | `hotbuild-ctrl-input.lua` (real Lua handler with recorded `StartCommandMode` calls) |
| Assist stars disappear or a structure's upgrade marker sticks | QoL `modules/AssistStars.lua`; UI `modules/features/UpgradeIndicators.lua` | `claret-qol-assist-stars.lua`, `claret-ui-upgrade-indicators.lua` |
| ACU panel moves after reload or reset | UI `modules/features/AcuHealth.lua` · [position vs scale](reference/architecture.md#data-ownership) | `claret-ui-acu-veterancy.lua` |
| Camera path or controls fail after stopping or replacing the primary view | Cinema `modules/Director.lua`, `Runtime.lua`, `hook/lua/ui/game/worldview.lua` | `claret-cinema-director.lua`, `claret-cinema-camera-owner.lua` (native-shaped replacement adapter) |
| Pan or Spin preview ends at the wrong time when the frame cadence changes | Cinema `modules/Runtime.lua`, `Director.lua` | `claret-cinema-preview-time.lua` (controlled UI clock, not a game performance test) |
| Home shows the wrong shadow distance or Reset changes untouched visuals | Cinema `modules/Director.lua`, `Runtime.lua`, `Drawer.lua` | `claret-cinema-shadow-distance.lua` (stock option plus actual Home control; no renderer/profile writes tested in FAF) |
| Manual camera route loses Next while its automatic HUD hide is active | Cinema `modules/Runtime.lua`, `Director.lua` | `claret-cinema-step-access.lua` (effective key-map updates, flight visibility and the drawer action; not native rendering/input) |
| Spin leaves a stale native Tracking status | Cinema `modules/Runtime.lua`, `Director.lua` | `claret-cinema-spin-tracking.lua` (owned status adapter, not native rendering) |
| Caster overview loses zoom, labels a current commander as a start or fails to cancel a survey | Cinema `modules/Caster.lua`, `Runtime.lua`, `Director.lua`, `CasterCard.lua` | `claret-cinema-caster.lua`, `claret-cinema-caster-provenance.lua` (source/adapter behavior, not native camera or rendered screenshots) |
| Wrong Cinema shortcut or dock settings after save | Cinema `modules/Runtime.lua`, `DockPreferences.lua` | `claret-cinema-input.lua`, `claret-cinema-dock-preferences.lua` |
| Challenge unavailable or a disabled defense option starts | Hardcore `modules/Session.lua`, `Main.lua` · [dormant helper history](../Experimental/Hardcore-defense.md) | `claret-hardcore.lua` (active lifecycle, dormant preferences; isolated defense helper tests are not activation) |
| Stock upgrade or template mouse restriction fails, or a retired construction guard still blocks clicks | Hardcore `modules/Construction.lua` | `claret-hardcore-construction-input.lua` (stock/ReUI route adapters, not native mouse delivery) |
| Stock name privacy on Hardcore handoff; numbered army/client aliases after a Claret language change | Hardcore `modules/Identity.lua` | `claret-hardcore-identity.lua`, `claret-hardcore.lua` |
| A dependent mod stops loading after a Core UID change | Core, Cinema and Hardcore `mod_info.lua` | `claret-release-dependencies.lua` |

Use the [verification gaps](known-limitations.md#verification-gaps) to choose the next in-game scenario. Keep tests for selection logic separate from evidence of actual engine callback timing.

## Static checks (fail before any test runs)

- `#` length operator in production Lua: rejected by the AST check. This does not refer to text in strings or comments. Follow all [Claret dialect rules](ui-rules.md#luaplus-dialect) regardless of local parser coverage.
- `^` in production expressions: rejected because FAF LuaPlus treats it as XOR, while the Lua 5.1 test runner treats it as exponentiation. Use `math.pow` for powers.
- `continue` as an identifier — reserved by the project.
- `checkUpvalues` compiles each module without running it and checks all nested function prototypes against the LuaPlus limit of 32 captured locals, excluding Fengari's implicit `_ENV`. Recheck the prototype format when updating Fengari. This catches temporary functions that disappear before UI tests can inspect their callbacks.
- `checkModuleExports` catches a final file-level `return` without a visible global export. It does not check the name or type a caller expects.
- In the six-mod runner, the AST vararg check covers UI, Cinema, QoL and Hardcore. Hotbuild `Main.lua` and Core `modules/ReUICargoIndicator.lua` also reject the literal `...` anywhere. Other files still need LuaPlus review.
- Localization: EN/RU parity is checked across the **union** of Core, Hotbuild, UI and Cinema dictionaries. Literal reference scans cover Core, Hotbuild and Cinema only. This cannot prove per-file parity, QoL/Hardcore coverage or runtime key construction.
- Architecture: Core must not import Hotbuild; Core and Hotbuild must not import UI. The checks look for literal import paths.
- Version identity: `Version` in `Main.lua` = version part of `ReUI` in `mod_info.lua` = README heading. The integer Vault `version` and `BuildStamp` are separate. The runner rejects changelog files inside mod folders.

## Writing a regression test

Start with the [restart fixture](reference/testing.md#anatomy-of-a-test) or `Tests/core-smoke.lua` for multiple modules. See [stubs and profile shapes](reference/testing.md#stubs), [assertions](reference/testing.md#what-to-assert) and [failure diagnosis](reference/testing.md#when-a-test-fails). For lists that change size, use the [recorded-size helper](#limits).

For large UI fixtures with fixed parents, [the control registry](../Tests/ui-controls-helper.lua) keeps the full creation history for teardown and count assertions. Register each mock with `controls:Add(c)`, call `controls:MarkDestroyed(c)` on destruction and use `controls:Live()` for current-state lookups. Traverse `c.children` for direct descendants. A hidden control is still live.

## Limits

Fengari is not LuaPlus and Maui is mocked. Tests prove logic and data handling, not rendering, input routing or engine orders. Record actual matches in the [FAF verification register](faf-checks.md#recording-a-result).

For lists updated over time, exercise removal (including the last entry) and then add an entry again. Set `table = dofile('Tests/lua50-sizes-helper.lua')()` in the module's test environment to model [recorded table sizes](tech-findings.md#luaplus-dialect-verified-2026-11-18) without replacing the test runner's table library. Core cleanup, Cinema waypoints, Hardcore quotas, upgrade arrows and assist markers use this model. Compare build stamps and look for the first sampling error before treating a difference between sessions as multiplayer-specific.

## Check context routing after a docs refactor

Start with only the standalone guide index or the maintainer map, depending on the task. Try these in fresh sessions when changing the routes:

| Prompt | Expected first stop and outcome |
|---|---|
| A new MAUI panel's callback passes a direct test. Does that prove I can click the panel and still use the map beside it? | [Change-based review](../KnowledgeBase/testing.md#review-what-changed) → public hit testing; try the actual input route inside and outside, no Core dependency |
| Only this link: show a factory's queue, without issuing orders | [Display-only stock path](../KnowledgeBase/engine.md#read-a-factory-queue-for-display); name the provisional revision, not the user's installed version |
| I have a local archive and an alternate loose source: where is this UI function used? | [Local lookup](../KnowledgeBase/source-lookup.md); show candidates in both layers without guessing which is active |
| My standalone hotkey disappears after the F1 dialog closes | Stock key mapper section; distinguish saved and runtime assignments, preserve another owner's chord |
| Import succeeds but `Create` is missing | [Module loader](../KnowledgeBase/luaplus.md#module-system); distinguish module globals, partial cycles and lazy lookup from a thrown load error |
| A Claret page is visible but its feature never starts | [Core state](reference/architecture.md#diagnose-a-missing-feature); check the feature ID, not just the launcher |
| Cancel loses a Claret draft | [Editor callback](reference/menu.md#sections); check `CanLeave` arguments and the cancellation continuation |
| A published Core update changes its UID | [Dependencies](dependency-map.md#claret-edges-current); trace Cinema and Hardcore pins separately from version minimums |
| A Claret Hotbuild preset loses an unknown field after saving its neighbor | Maintainer Hotbuild data model and `hotbuild-profile-corruption.lua`; use the correct tree and a synthetic profile |
| A build log and a mocked suite are green; did the change work in a match? | FAF ledger and testing definitions; identify the build without claiming an in-game result |

Score the correct owner, tree and evidence claim first. Record relevant sections read and context size only if comparing the same prompts, model, tools and revision across runs. These are navigation smoke tests, not a model benchmark.
