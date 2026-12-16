# Testing

> Claret-specific reference. Verify version-sensitive details in the selected tree and follow the current maintainer owner page.

> **Use for:** a restart fixture, stubs, assertions and failure diagnosis. Start with [the first relevant test](../testing.md#find-the-first-regression-test). See the [release checklist](../release-checklist.md) before publication.

## Runner

Choose a [clean clone](../testing.md#run-from-a-clean-clone) or [working originals](../testing.md#run-against-installed-working-mods). The [runner contract](../testing.md#runner) owns filters, discovery and target resolution. Report files passed, failed and skipped, not a permanent quota.

## Static checks (fail before any test runs)

Check the [current coverage](../testing.md#static-checks-fail-before-any-test-runs) for the selected checkout. A parser pass does not prove a requested export exists or a fixture represents the target game.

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

For imported dependencies, cache one environment per path and return it, **not** `chunk()`'s return value. See [module semantics](../../KnowledgeBase/luaplus.md#module-system).

The `#list` shim above is for **the test VM only**. Use the [recorded-size helper](../testing.md#limits) for remove-last → empty → refill → second cleanup.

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

For a keymap conflict, assign different action IDs to the same chord in `UserKeyMap` and `UserDebugKeyMap`. Model [FAF save and merge behaviour](../tech-findings.md#profiles-and-key-maps), change an unrelated chord and compare both raw tables on reload. A no-op save stub cannot expose that failure.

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
- [Performance measurements](../performance-hotspots.md) belong to the user. Do not infer them from a single session.
