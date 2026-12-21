# Testing and debugging FAF UI mods

## Triage a log

1. Record the FAF build, active mods with versions or UIDs, and the scenario. Read around the first failure in that scenario, including the startup identity and the stack; repeated downstream warnings are not independent causes.
2. Separate UI callbacks, imports and layout from simulation state or an actual desync. A nearby UI warning is not evidence that it caused a desync. Compare logs from the same match and time when relevant, and check matching game/mod versions before changing the install.
3. Identify the owner of the narrowest failing path. Write down what the log proves, the leading hypothesis, and one change or reproduction that would distinguish it from alternatives. Use [known diagnostics](pitfalls.md) for unfamiliar messages.

## Local checks

If the new mod has no runner, avoid importing an entire framework. Choose one observable invariant and exercise the real production function with a minimal stub for its engine boundary. Example: two distinct factory handles return different queues; querying or disposing one must not change the active selection or issue any orders. For a key handler, test one accepted input and one rejected input. A stub that reimplements the mod instead of calling it tests nothing about the mod.

Label the runtime: parser only, standalone Lua plus stubs, game-matched LuaPlus plus stubs, or a run inside FAF. If a compatible, trusted LuaPlus harness is already available, use it for dialect-sensitive cases; a matching DLL alone is not a harness. Do not fetch/load an arbitrary native library. For loop-created callbacks, invoke them *after* the loop on at least two distinct values; name which interpreter you actually ran. A successful parser or stub cannot certify MAUI layout, hooks, selection restoration or frame cost in the engine.

If the project already has a runner, use it. A syntax parser can flag mistakes without implementing LuaPlus. A stubbed test can run your production logic with synthetic engine calls; make the fixture represent real selection, layout or keymap behavior rather than tuning the mock to pass. For persistence, use synthetic profile data and test save, reload, unrecognized fields, conflicts and failed writes as relevant. Never use a real profile for a destructive reproduction.

## In-game checks

Use a disposable local session or a matching replay when it answers the question. Record the exact build and active dependencies. Test the changed entry point, one nearby unaffected path and, when relevant, disable/re-enable, resolution/UI scale, language, or save/restart. Replays do not prove live order behavior. Record observed and unverified outcomes separately.
