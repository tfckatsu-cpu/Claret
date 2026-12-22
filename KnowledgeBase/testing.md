# Testing and debugging FAF UI mods

**Have a mod folder and UID?** [Check Python, preflight and get a game frame](first-check.md) before writing a launcher. For existing evidence, start below.

## Triage a log

1. Record the FAF build, active mods with versions or UIDs, and the scenario. Read around the first failure in that scenario, including the startup identity and the stack; repeated downstream warnings are not independent causes.
2. Separate UI callbacks, imports and layout from simulation state or an actual desync. A nearby UI warning is not evidence that it caused a desync. Compare logs from the same match and time when relevant, and check matching game/mod versions before changing the install.
3. Identify the owner of the narrowest failing path. Write down what the log proves, the leading hypothesis, and one change or reproduction that would distinguish it from alternatives. Use [known diagnostics](pitfalls.md) for unfamiliar messages.

## Local checks

Use the existing runner if there is one. Otherwise, call the production function with a small stub for its engine boundary. For example, send a key handler one accepted input and one unrelated key; check both the action and what happens to the unrelated key. A stub that reimplements the mod tests the stub.

Label the runtime: parser only, standalone Lua plus stubs, game-matched LuaPlus plus stubs, or a run inside FAF. If a compatible, trusted LuaPlus harness is already available, use it for dialect-sensitive cases; a matching DLL alone is not a harness. Do not fetch/load an arbitrary native library. For loop-created callbacks, invoke them *after* the loop on at least two distinct values; name which interpreter you actually ran. A successful parser or stub cannot certify MAUI layout, hooks, selection restoration or frame cost in the engine.

## Check a displayed value

“No exceptions” checks stability. To check **correctness**, pin the build, inputs and conditions, then write one expected result before calling the production reader. Trace the stock caller on that build, compare a live value or stock label and check the final rendered text. A second call to the same helper is not independent evidence.

| Risk | Pair a normal case with a counterexample |
|---|---|
| Wrong field or units | Pick a state where two plausible fields disagree. For movement, check ground and air separately (`Physics.MaxSpeed` versus `Air.MaxAirspeed`). For construction distinguish work, rate and elapsed time under actual supply. |
| Conditional data | Test a capability before and after the prerequisite, and with an ineligible target. Apply eligibility **before** choosing a maximum or total. Separate potential, currently enabled and observed effects. |
| Rates and bursts | Count events over a complete cycle, including delays. Check alternating sources against simultaneous ones. Separate raw output from delivered effects; label unmeasured estimates. |
| Missing or exceptional values | Distinguish zero, absent, not applicable and hidden. Try a free or non-purchasable entry, no eligible action, and a missing asset. Never silently turn unknowns into advantages. |
| Rounding or budgets | Check just below, at and above a threshold. For positive cost, `whole = math.floor(budget / cost)`; verify the remainder is in `[0, cost)`. Keep proportional estimates separate from attainable totals. Round only for display. |

For example, use the [damaged engineer fixture](fixtures/damaged-engineer.json) with its [scenario](scenarios/engineer.lua): the specified fraction, live health and stock label are three distinct observations. To test your own widget, assert its displayed value too. Record **input → independent expectation → observed result → evidence**. If the source and stock display disagree, resolve the conditions or report the uncertainty.

## Review what changed

What does the change own, intercept or draw? Pick only the matching rows. Check the intended result and a nearby behavior that must stay unchanged.

| Changed surface | Try to break it this way |
|---|---|
| [Shared hook or callback](ui-code.md#controls-and-lifecycle) | Install a recording handler before yours. For an unclaimed event, expect one call with the original arguments and return. Add another wrapper after yours; disabling yours must leave both neighbors working. Test any alternate provider you claim to support. |
| Per-frame work, animations, subscriptions | Finish one, cancel another, then close with work pending. Repeat. Count live registrations and retained records: back to baseline or a stated bound. Reopen: no duplicate updates or late writes. Counts do not measure [frame time](performance.md). |
| Borrowed state or saved data | Begin with a non-default value and interrupt the change. Restore only what you still own, not a later edit. For persistence, save and reload a throwaway profile; an unrelated field must survive. |
| [Pointer or keyboard input](ui-code.md#input-and-focus) | Click the panel, then the exposed map beside it; or type, press Escape, then use a game hotkey. Direct callback calls bypass hit testing and focus. |
| [Layout or text](ui-code.md#coordinates-and-scale) | Inspect the game view with a long translation at a second scale or narrower viewport. Check for clipping, overlap and lost controls. Control bounds are not rendered pixels. |

For a different change, pick its own failure case: a read-only display might receive an empty list or a target that disappears between updates. Report **action → result (how checked)** and what remains unverified.

## In-game checks

Use a disposable session or a matching replay. Record the build and enabled dependencies. A fresh marker inside the target hook shows that code ran; a separate probe's marker doesn't. Distinguish direct Lua assertions, input routed through the game and frames actually inspected. A replay does not prove live order behavior.

On Windows, run [an offline scenario](replay-runner.md) in a local skirmish for player UI or a replay for observer UI. The [factory and chat examples](replay-runner.md#two-stock-scenarios-in-one-game) also run in sequence. For an existing local replay or a completed run, use the optional [replay and log checks](smoke-evidence.md). They do not start FAF, enable a mod or prove input or visuals.

For visible layout or motion, use the [visual test loop](visual-testing.md) to compare the same scene after a fix. If you can't inspect pixels, report the measured geometry and hand off the relevant crop. An uninspected image proves capture only; one frame cannot establish input routing or smooth motion.
