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

- Checks the guide and maintainer indexes, relative inline Markdown links and heading anchors, project command templates and skill references. Public guide links must stay inside `KnowledgeBase/`. The large action inventories are existence-only; external URLs are not fetched.
- Flags private paths in public prose, damaged control characters and known incorrect FAF keymap spellings. Checks direct Lua fixture references and installed runner dependencies. It cannot resolve computed paths, test skill activation or prove that a dependency is committed. Run on the exact candidate checkout before publication.
- Compares the chosen tree's README, `Main.lua`, `mod_info.lua`, UIDs and literal Claret requirements. Only the local `Рабочие версии:` line is compared with live identities. Do not update dated examples to follow an unrelated build.
- Local status: under 5,000 characters, three standing sections and at most one [handoff](../.opencode/commands/handoff.md). The last field gives one concrete next step. Without a pending task omit the handoff entirely. In a clone without local notes `status not checked` is expected.

An error gives the file and line (line 1 for file-wide checks) and a nonzero exit. These checks complement the Lua suite; neither a valid link nor a matching manifest proves the described behaviour.

## Runner

- Add `--only <substring>` to a `check-core.cjs` command for a focused run. No match or only skipped files is an error. Static checks still cover all mods in the selected tree for a runnable selection.
- Auto-discovery: regular `Tests/*.lua` files run except `*-helper.lua`. The summary separates passed, failed and skipped **files**, not scenarios or assertions. `--quiet` suppresses per-file success output, not skips, the target, build IDs, or totals.
- The runner parses the selected tree with Lua 5.1 grammar and executes selected tests in Fengari (Lua 5.3 with `math.mod` shimmed). Test fixtures keep their legacy `../mods/` paths in `loadfile` and `dofile`; in repo mode the harness redirects that prefix to `mods/`. Test-helper paths are unchanged.
- Dependencies are locked in `Tests/package-lock.json` and loaded from `Tests/node_modules/`. Do not use a working-mod pass as evidence for a Git snapshot or vice versa.

## Static checks (fail before any test runs)

- `#` operator anywhere in production Lua — LuaPlus treats it as a comment marker and the module fails to load.
- `continue` as an identifier — reserved by the project.
- Localization: parity of the collected EN/RU key sets and selected literal references in Core, Hotbuild, and Cinema; this is not coverage of every localization namespace or generated key.
- Architecture: ClaretCore must not `import('/mods/ClaretHotbuild...')`.
- Version identity: `Version` in `Main.lua` = `ReUI` value in `mod_info.lua` = README heading. The runner rejects changelog files inside mod folders.

## Anatomy of a test

```lua
table.getn = table.getn or function(t) return #t end
local modules = {}
local env = setmetatable({ ... engine stubs ... }, { __index = _G })
env.import = function(path) ... return stubs or loadfile('../mods/...'..path, 't', module)() end
assert(loadfile('../mods/ClaretHotbuild/modules/Thing.lua', 't', env))()
-- arrange, act, assert with messages
print('PASS: what this file proves')
```

- Assertions carry a message explaining the expected behaviour; a bare `assert(x)` is not acceptable in new tests.
- End with one `print('PASS: ...')` describing the coverage.
- Keep tests deterministic: own time counter instead of `os.time`, sorted iteration for output, no randomness.
- Tests must not write real profiles, call the engine or depend on the user's data. Fixtures are plain tables.

## Stubs

- Real module code, fake engine: stub `Prefs`, `Mapper`, `IN_*KeyMap`, `GetSelectedUnits`, `IsDestroyed`, MAUI controls (`Width/Height/Depth` as callable variables, `Destroy`, `OnDestroy`, `SetTexture`, `SetText`, `SetupEditStd`), `ReUI` with `ClaretCore.Localization`.
- Unit fixtures need the categories the code checks: engineers must be `ENGINEER` **and** `MOBILE`; factories `FACTORY`; presets building structures need `STRUCTURE`/`BUILTBY...FACTORY` as the code expects. A missing category is the most common stale fixture.
- Profile fixtures: presets `{version=1, bindings={...}}`, contexts `{version=3, bindings={...}}`, keyboard `{version=2, assignments={['Ctrl-A']={preset='x'}}}`. Corrupt cases use raw tables with unknown fields.
- Do not stub away the behaviour under test. If a test needs `pcall` to hide an error, the test is wrong.

## What to assert

- User-visible result (applied key, saved record, shown label) before internal state.
- Data preservation: raw invalid records keep order, IDs and unknown fields; FAF actions and key assignments of quarantined presets survive.
- Atomicity: a failed save leaves profile and engine maps unchanged.
- No accidental side effects: unassigned presets register no native action, untouched maps stay untouched.

## When a test fails

1. Read the assertion message; run `--only <name>` for the short trace.
2. Decide: stale expectation (cite the current code line) or production defect.
3. Stale expectation: update the value with a one-line justification, keep the intent.
4. Defect: fix the code, keep the test as the regression guard; never delete the assertion.
5. Never weaken a test to make it pass (no always-true checks, no removed coverage).

## Limits

Fengari is not LuaPlus and Maui is mocked. Tests prove logic and data handling, not rendering, input routing or engine orders. In-game checks stay necessary; record version, scenario, result and limitation.

For lists updated over time, exercise removal (including the last entry) and then add an entry again. Set `table = dofile('Tests/lua50-sizes-helper.lua')()` in the module's test environment to model [recorded table sizes](tech-findings.md#luaplus-dialect-verified-2026-11-18) without replacing the test runner's table library. Core cleanup, Cinema waypoints, Hardcore quotas, upgrade arrows and assist markers use this model. Compare build stamps and look for the first sampling error before treating a difference between sessions as multiplayer-specific.
