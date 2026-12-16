# Testing

> Claret-specific reference. Verify version-sensitive details in the selected tree and follow the current maintainer owner page.

> **Answers:** how to run and add tests, static rules, stub and fixture shapes, triage, in-game check procedure. **Read when:** adding a feature (it needs a test), a check fails, a fixture looks stale, you need reload/log commands. **Next:** [release checklist](../release-checklist.md) once green.

## Runner

The portable pattern is to test logic with the smallest fake engine edge, then check the effects that only the game can establish. The runner below is **Claret's example**, not required tooling for your mod.

- In a Claret clone, install locked dependencies with `npm ci --prefix Tests --ignore-scripts`, then run `node Tests/check-core.cjs --target repo --quiet` to test `mods/` without FAF. Use `--target live` to check installed working mods in the sibling `../mods/` instead.
- `--only <substring>` filters filenames and fails if no runnable file remains, including a selection containing only skips. For a runnable selection the static checks still cover every selected mod.
- **Auto-discovery**: regular `Tests/*.lua` files run except `*-helper.lua`. Count passed, failed and skipped **files** separately. If a release mirror is optional, skip its tests explicitly when absent. Never return success from an unexecuted test.
- Phase 1 parses every mod Lua file with Lua 5.1 grammar. Phase 2 runs each test in **Fengari** (Lua 5.3 with a `math.mod` shim).
- The baseline is "all green". The count grows; never record a fixed number as a target.

## Static checks (fail before any test runs)

| Check | Rule |
|---|---|
| `#` operator | forbidden in production Lua — LuaPlus reads it as a comment marker and the module fails to load |
| `continue` | forbidden as an identifier |
| Module exports | a file ending in a top-level `return` needs a visible global export; this does not prove that the *requested* symbol exists |
| Varargs | selected mod trees and integration files have additional checks beyond the Lua 5.1 parser |
| Localization | selected EN/RU keys and literal references are checked; a pass does not cover every namespace, generated key or translation |
| Architecture | Core must not import Hotbuild; neither Core nor Hotbuild may import Claret UI |
| Version identity | `Version` in `Main.lua` = version part of `ReUI` in `mod_info.lua` = README heading. The integer Vault version is a separate value. |

## Anatomy of a test

This is a **Fengari test**, not production Lua. It loads a real Claret module into its own environment, captures a callback, disables the feature and invokes that old callback after a restart. A test that checks only the first start would miss a stale subscription.

```lua
local env = setmetatable({
    table = setmetatable({getn = function(list) return #list end}, {__index = table}),
}, {__index = _G})
local chunk, err = loadfile('../mods/ClaretCore/modules/Lifecycle.lua', 't', env)
assert(chunk, err)
chunk()
local callback, calls, failure = nil, 0, nil
local controller = env.Create(function(scope)
    callback = scope:Guard(function() calls = calls + 1 end)
end, function(message) failure = message end)
assert(controller:SetEnabled(true), 'first start')
local old = callback
old()
assert(calls == 1, 'callback works while active')
assert(controller:SetEnabled(false), 'disable')
assert(controller:SetEnabled(true), 'restart')
old()
assert(calls == 1, 'old scope stays closed after restart')
callback()
assert(calls == 2, 'new scope receives events')
controller:Destroy()
assert(not failure, failure)
print('PASS: stale callback ignored after restart')
```

In another project, substitute the module path and entry point. For modules that import dependencies, cache an environment per path and return that environment, **not** `chunk()`'s return value. The Claret runner maps the exact `../mods/` prefix to `mods/` in repo mode.

The `#list` shim above works for a dense list in **the test VM only**. It does not model [Lua 5.0 recorded lengths](../../KnowledgeBase/luaplus.md#recorded-table-lengths). For a list that changes size, test remove-last → empty → refill and a second cleanup using a size-aware fixture.

- Every assertion carries a message describing the expected behaviour. A bare `assert(x)` is not acceptable in new tests.
- End with exactly one `print('PASS: ...')` describing coverage.
- Deterministic: own time counter instead of `os.time`, sorted iteration for output, no randomness.
- Tests never write real profiles, never call the engine, never depend on the user's data. Fixtures are plain tables.

## Stubs

Real module code, fake engine. Typical set: `Prefs`, `Mapper`, `IN_*KeyMap`, `GetSelectedUnits`, `IsDestroyed`, Maui controls (`Width`/`Height`/`Depth` as callable variables, `Destroy`, `OnDestroy`, `SetTexture`, `SetText`, `SetupEditStd`), `ReUI` with `ClaretCore.Localization`.

Unit fixtures need the categories the code checks: engineers must be `ENGINEER` **and** `MOBILE`; factories `FACTORY`; presets building structures need `STRUCTURE` / `BUILTBY...FACTORY` as the code expects. A missing category is the most common stale fixture.

Profile fixtures:

| Profile | Shape |
|---|---|
| presets | `{version = 1, bindings = {...}}` |
| contexts | `{version = 3, bindings = {...}}` |
| keyboard | `{version = 2, assignments = {['Ctrl-A'] = {preset = 'x'}}}` |
| corrupt | raw tables with unknown fields, wrong types, future versions |

Do not stub away the behaviour under test. If a test needs `pcall` to hide an error, the test is wrong.

## What to assert

1. User-visible result first (applied key, saved record, shown label), internal state second.
2. Data preservation: raw invalid records keep order, IDs and unknown fields; FAF actions and key assignments of quarantined presets survive. Check [accepted records](pitfalls.md#preset-round-trip) separately.
3. Atomicity: a failed save leaves profile and engine maps unchanged.
4. Check action registration and key assignment separately. Hotbuild's `Keys.lua` registers a FAF action for each saved preset even without a key. Verify that saving a preset does not assign a key or change unrelated mappings.

## When a test fails

1. Read the assertion message; run `--only <name>` for the short trace.
2. Decide: stale expectation (cite the current code line) or production defect.
3. Stale expectation: update the value with a one-line justification, keep the intent.
4. Defect: fix the code, keep the test as the regression guard; never delete the assertion.
5. Never weaken a test to make it pass — no always-true checks, no removed coverage.

A real case: 14 red tests once hid a broken module load, and a hand-kept test list silently lost three files. Both are why discovery and static checks exist.

## In-game checks

Fengari runs the logic with mocked Maui and engine calls. Check rendering, focus, input routing, dragging, scale and orders in FAF:

- One scenario at a time; note version, map/scenario, UI scale, observed result, limitation.
- Match the startup stamp to the tested code. Two builds can share a version and UID. If a stamp is absent, record the package identity or revision and note the uncertainty.
- In a disposable local test match, use F10 → Restart game when you have permission to restart. Do not disturb live or networked games.
- Read a small fragment from the end of `game.log` and redact personal paths before sharing it.
- `ClaretHotbuild/modules/OpenPerf.lua`, gated by `probeEnabled`, logs the hotbuild open path for timing work.
- Performance measurements are run by the user (`performance.md`), not inferred from a single session.
