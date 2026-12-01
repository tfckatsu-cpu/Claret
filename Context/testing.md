# Testing

How Claret tests work and how to add one without weakening the suite.

## Run from a clean clone

With Node.js and npm, run from the project root:

```shell
npm ci --prefix Tests --ignore-scripts
node Tests/check-core.cjs --target repo --quiet
```

`--target repo` checks the five release mirrors under `mods/` using tests from the same checkout. It does not need FAF, sibling mods or `.tools/`. For a baseline, use tests and mirrors from the same committed snapshot; an in-progress checkout can have newer tests than its mirrors.

## Run against installed working mods

After the same dependency install, run `node Tests/check-core.cjs --target live --quiet`. `live` is the default for existing local workflows and requires all five working mod folders under the sibling `../mods/`. A missing target is an error, not a fallback. The additional live-mode mirror check bans changelog filenames; it does not parse or run mirror code.

## Runner

- Add `--only <substring>` to either command for a focused run; an unmatched filter is an error. Static checks still cover all five mods in the selected tree.
- Auto-discovery: regular `Tests/*.lua` files run except `*-helper.lua`. The summary counts **files**, not scenarios or assertions. `--quiet` suppresses per-file success output, not the target, build IDs, or totals.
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
