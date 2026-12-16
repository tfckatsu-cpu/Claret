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

After dependency setup, run `node Tests/check-docs.cjs` from the checkout root. The default `--target repo` checks only this checkout. `--target live` instead checks the working manifests and, when present, the private status. Neither command starts FAF or writes files.

- Checks linked routes in the guide, maintainer, [reference](reference/README.md), and [archive](archive/README.md) indexes, relative inline Markdown links and heading anchors, project command templates and skill references. Public guide links must stay inside `KnowledgeBase/`, and project names and internal paths must stay out. The [action index](../KnowledgeBase/native-key-actions.md) is checked for presence and project-scope leaks without traversing it as prose. External URLs are not fetched.
- Parses fenced `lua` examples in scanned documents with the runner's pinned Lua 5.1 parser. Errors point to the source line; the parser's bracketed location is relative to the example. Use a comment for omitted steps, and `text` for intentionally invalid syntax. Parsing does not execute examples or reproduce LuaPlus.
- Checks the Core signature tables and direct example calls in `Context/reference/architecture.md` against the selected mod tree. See [Core API checks](#core-api-checks) for coverage and conventions.
- Flags private paths in public prose, damaged control characters and known incorrect FAF keymap spellings. Checks direct Lua fixture references and installed runner dependencies. It cannot resolve computed paths, test skill activation or prove that a dependency is committed. Run on the exact candidate checkout before publication.
- Compares the selected tree's README, `Main.lua`, `mod_info.lua` and UIDs. Checks literal `Claret… >= x.y.z` entries in `ReUI.Require` against that tree and requires a Core minimum for each feature mod. External ReUI versions are not checked. Only the local `Рабочие версии:` line is compared with live identities.
- Local status: under 5,000 characters, three standing sections and at most one [handoff](../.opencode/commands/handoff.md). The last field gives one concrete next step. Without a pending task omit the handoff entirely. In a clone without local notes `status not checked` is expected.

An error gives the file and line (line 1 for file-wide checks) and a nonzero exit. These checks complement the Lua suite; neither a valid link nor a matching manifest proves the described behaviour.

### Core API checks

`Tests/check-doc-api.cjs` reads the Lua syntax tree for Core `Main.lua`, `modules/Localization.lua`, `modules/PublicLocalization.lua` and `modules/Lifecycle.lua`. It follows the table returned by `Main`, its `APIv1` reference and the localization providers. It also reads the methods on the object returned by `NewScope`. No game code runs.

1. Give each [direct Core or v1 function](reference/architecture.md#cross-mod-services-in-core) and [scope method](reference/architecture.md#scope-lifecycle) one row. The first cell must contain just the signature in backticks. Use source parameter names in order, even when a parameter is optional. A local parameter rename prompts review; it does not necessarily break a Lua caller.
2. A missing row points to Lua. A stale or duplicate row points to Markdown. If an export moves behind a new factory or conditional, check the actual public surface before changing the reader. The checker does not follow arbitrary Lua expressions, legacy dictionary methods or conditional integration hooks.
3. In this guide, reserve `api`, `core` and `scope` for these receivers. Direct calls in its Lua fences are checked for spelling, dot versus colon and explicit argument count. Table-call syntax counts as one argument. Aliases, computed keys, callback signatures, argument types, return values and free-form prose require review.
4. For behaviour use `core-smoke.lua` and `core-lifecycle-isolation.lua`. A clean signature check cannot verify listener timing, menu order or cleanup in FAF.

## Runner

- Add `--only <substring>` to a `check-core.cjs` command for a focused run. No match or only skipped files is an error. Static checks still cover all mods in the selected tree for a runnable selection.
- Auto-discovery: regular `Tests/*.lua` files run except `*-helper.lua`. The summary separates passed, failed and skipped **files**, not scenarios or assertions. `--quiet` suppresses per-file success output, not skips, the target, build IDs, or totals.
- The runner parses the selected tree with Lua 5.1 grammar and executes selected tests in Fengari (Lua 5.3 with `math.mod` shimmed). Test fixtures keep their legacy `../mods/` paths in `loadfile` and `dofile`; in repo mode the harness redirects that prefix to `mods/`. Test-helper paths are unchanged.
- Dependencies are locked in `Tests/package-lock.json` and loaded from `Tests/node_modules/`. Do not use a working-mod pass as evidence for a Git snapshot or vice versa.

## Find the first regression test

Start with `node Tests/check-core.cjs --target live --only core-smoke.lua` and replace the filename with **one** entry below. These are case-sensitive filename filters from the six-mod snapshot `addc2d4` (2026-12-12). For a release, run `--target repo` in the matching checkout. A missing file in an earlier snapshot is not a passing regression check.

| Symptom | Start in the target mod | Focused test in `Tests/` |
|---|---|---|
| An extension registers but never starts | Core `Main.lua`, `modules/Registry.lua` | `core-smoke.lua` |
| Missing or duplicate launcher row; draft lost on cancel | Core `modules/ModuleRegistry.lua`, `Menu.lua` | `claret-module-registry.lua`, `claret-menu.lua` |
| A callback survives a restart or one overlay takes down others | Core `modules/Lifecycle.lua`; UI `modules/Runtime.lua` | `core-lifecycle-isolation.lua`, `claret-ui-isolation.lua` |
| Broken profile row or wrong key replaced | Hotbuild `modules/KeyboardBindings.lua`, `KeyboardMaps.lua` | `hotbuild-profile-corruption.lua`, `hotbuild-keyboard-editor.lua` |
| Selection changes twice or old units disappear | Core `modules/SelectionHandoff.lua`; Hotbuild `modules/SelectionLock.lua`; QoL `modules/SmartSelectionEngine.lua` | `core-selection-handoff-lock.lua`, `claret-qol-smart-pipeline.lua` |
| Ctrl-Move starts twice or in a replay | QoL `Main.lua`, `modules/CtrlInput.lua` | `claret-qol-ownership.lua` |
| Assist stars disappear or a structure's upgrade marker sticks | QoL `modules/AssistStars.lua`; UI `modules/features/UpgradeIndicators.lua` | `claret-qol-assist-stars.lua`, `claret-ui-upgrade-indicators.lua` |
| Camera path or controls fail after stopping | Cinema `modules/Director.lua` | `claret-cinema-director.lua` |
| Challenge unavailable or quota wrong after completion | Hardcore `modules/Session.lua`, `DefenseQuota.lua` | `claret-hardcore.lua` |
| A dependent mod stops loading after a Core UID change | Core, Cinema and Hardcore `mod_info.lua` | `claret-release-dependencies.lua` |

Use the [verification gaps](known-limitations.md#verification-gaps) to choose the next in-game scenario. Keep tests for selection logic separate from evidence of actual engine callback timing.

## Static checks (fail before any test runs)

- `#` operator anywhere in production Lua — LuaPlus treats it as a comment marker and the module fails to load.
- `continue` as an identifier — reserved by the project.
- `checkModuleExports` catches a final file-level `return` without a visible global export. It does not check the name or type a caller expects.
- In the six-mod runner, the AST vararg check covers UI, Cinema, QoL and Hardcore. Hotbuild `Main.lua` and Core `modules/ReUICargoIndicator.lua` also reject the literal `...` anywhere. Other files still need LuaPlus review.
- Localization: EN/RU parity is checked across the **union** of Core, Hotbuild, UI and Cinema dictionaries. Literal reference scans cover Core, Hotbuild and Cinema only. This cannot prove per-file parity, QoL/Hardcore coverage or runtime key construction.
- Architecture: Core must not import Hotbuild; Core and Hotbuild must not import UI. The checks look for literal import paths.
- Version identity: `Version` in `Main.lua` = version part of `ReUI` in `mod_info.lua` = README heading. The integer Vault `version` and `BuildStamp` are separate. The runner rejects changelog files inside mod folders.

## Writing a regression test

Start with the [restart fixture](reference/testing.md#anatomy-of-a-test) or `Tests/core-smoke.lua` for multiple modules. See [stubs and profile shapes](reference/testing.md#stubs), [assertions](reference/testing.md#what-to-assert) and [failure diagnosis](reference/testing.md#when-a-test-fails). For lists that change size, use the [recorded-size helper](#limits).

## Limits

Fengari is not LuaPlus and Maui is mocked. Tests prove logic and data handling, not rendering, input routing or engine orders. Record actual matches in the [FAF verification register](faf-checks.md#recording-a-result).

For lists updated over time, exercise removal (including the last entry) and then add an entry again. Set `table = dofile('Tests/lua50-sizes-helper.lua')()` in the module's test environment to model [recorded table sizes](tech-findings.md#luaplus-dialect-verified-2026-11-18) without replacing the test runner's table library. Core cleanup, Cinema waypoints, Hardcore quotas, upgrade arrows and assist markers use this model. Compare build stamps and look for the first sampling error before treating a difference between sessions as multiplayer-specific.

## Check context routing after a docs refactor

Start with only the standalone guide index or the maintainer map, depending on the task. Try these in fresh sessions when changing the routes:

| Prompt | Expected first stop and outcome |
|---|---|
| A standalone MAUI panel blocks clicks outside its window | Public hit-testing section; check actual hit areas in FAF, no Core dependency |
| My standalone hotkey disappears after the F1 dialog closes | Stock key mapper section; distinguish saved and runtime assignments, preserve another owner's chord |
| A Claret Hotbuild preset loses an unknown field after saving its neighbor | Maintainer Hotbuild data model and `hotbuild-profile-corruption.lua`; use the correct tree and a synthetic profile |
| A build log and a mocked suite are green; did the change work in a match? | FAF ledger and testing definitions; identify the build without claiming an in-game result |

Score the correct owner, tree and evidence claim first. Record relevant sections read and context size only if comparing the same prompts, model, tools and revision across runs. These are navigation smoke tests, not a model benchmark.
