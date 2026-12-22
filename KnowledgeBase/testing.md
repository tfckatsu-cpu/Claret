# Testing and debugging FAF UI mods

## Triage a log

1. Record the FAF build, active mods with versions or UIDs, and the scenario. Read around the first failure in that scenario, including the startup identity and the stack; repeated downstream warnings are not independent causes.
2. Separate UI callbacks, imports and layout from simulation state or an actual desync. A nearby UI warning is not evidence that it caused a desync. Compare logs from the same match and time when relevant, and check matching game/mod versions before changing the install.
3. Identify the owner of the narrowest failing path. Write down what the log proves, the leading hypothesis, and one change or reproduction that would distinguish it from alternatives. Use [known diagnostics](pitfalls.md) for unfamiliar messages.

## Local checks

Use the existing runner if there is one. Otherwise, call the production function with a small stub for its engine boundary. For example, send a key handler one accepted input and one unrelated key; check both the action and what happens to the unrelated key. A stub that reimplements the mod tests the stub.

Label the runtime: parser only, standalone Lua plus stubs, game-matched LuaPlus plus stubs, or a run inside FAF. If a compatible, trusted LuaPlus harness is already available, use it for dialect-sensitive cases; a matching DLL alone is not a harness. Do not fetch/load an arbitrary native library. For loop-created callbacks, invoke them *after* the loop on at least two distinct values; name which interpreter you actually ran. A successful parser or stub cannot certify MAUI layout, hooks, selection restoration or frame cost in the engine.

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
