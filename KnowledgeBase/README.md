# Build a standalone FAF UI mod

> I want a FAF UI mod that ____. Give me the mod and one simple in-game check.

This is an optional reference, not a required workflow. Start with the requested feature and target FAF build; use the relevant sources or references directly. No shared framework is required. There is no need to read every topic or run every tool below.

- **Source first.** For an unfamiliar stock API, check a real definition and one actual caller in the target source. Identify the loaded build and relevant hooks; if only a pinned revision is available, name that revision instead. [Find one API](#find-one-api).
- **UI boundaries.** Keep client-only features `ui_only = true`; don't add sim-side code or mutate another mod's state. Authorized stock UI actions remain subject to the actual role and ownership contracts. Establish ownership, extend the UI after controls exist, and clean up controls and subscriptions when the owner retires. Apply UI scale once. [Skeleton](architecture.md#mod-skeleton) · [lifecycle](engine.md#mod-loading-and-ui-lifecycle) · [scaling](ui-code.md#coordinates-and-scale). Check [licences](reference-mods.md) before copying.
- **LuaPlus traps.** `#` starts a comment, not a length operator: use `table.getn` for a dense list and [track length explicitly](luaplus.md#recorded-table-lengths) if needed. Use `math.mod` instead of `%`; avoid expression-style varargs (`f(x, ...)`, `return ...`, `{...}`) in favor of fixed arguments or an explicit table. [Dialect](luaplus.md#syntax-to-avoid-in-faf-ui-mods). Don't assume `math.huge` exists. Use declared locals and module exports; `import` returns a module environment, not the chunk result, and strict global lookup can fail. Budget at most 32 upvalues per closure. [Runtime traps](luaplus.md#runtime-traps) · [exports](luaplus.md#module-system) · [limits](luaplus.md#limits).
- **Check the result.** Choose a focused test that exercises the affected callback or UI behavior. The official Lua 5.0.3 compiler can catch syntax within its dialect and the 32-upvalue closure limit; it is not the FAF LuaPlus parser or game runtime. [Compiler limits](luaplus.md#what-a-normal-lua-compiler-can-check). When authorized, check one observable result in the target game. Report what passed and what is still unverified. [Game data](testing.md#check-a-displayed-value) · [visuals](visual-testing.md) · [log or replay only](smoke-evidence.md).

## Find one API

Use an editor or exact-symbol search if the source is available. For a ZIP-compatible archive or a loose tree one directory above `lua/`, the optional read-only [source lookup](faf_source.py) avoids extraction or a game launch. From this folder, replace `lua.nx2` with the actual path; on Windows use `py -3` or `& $env:FAF_PYTHON` instead of `python3`.

```text
python3 faf_source.py -s "lua.nx2" info
python3 faf_source.py -s "lua.nx2" find AddBeatFunction --path lua/ui/game/gamemain.lua --limit 3
```

Use your task's symbol. Drop `--path` if its file is unknown. The archive header alone does not establish a running build. If sources overlap, [compare exact paths and inspect the mount configuration](source-lookup.md) before assuming which one loaded.

**Link only?** Use a relevant pinned example or the [FAF 3841 tree](https://github.com/FAForever/fa/tree/f643861f1a37c4f7d72d66582d7cd495c442a515). For example, inspect the [definition](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L820) and [caller](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L337) of `AddBeatFunction` ([raw file](https://raw.githubusercontent.com/FAForever/fa/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua)). If sources and docs are inaccessible, mark the API unverified; ask for one build or source excerpt only if blocked.

## Optional Windows check

Use the [first check](first-check.md), included [example mod](examples/ExampleUI/mod_info.lua) and its [test scenario](scenarios/panel.lua), or [custom scenarios](replay-runner.md#scenario-contract) only if a native check would help and you have permission to launch. For archive-only work, skip the runner.

From this folder use `py -3` or replace it with `& $env:FAF_PYTHON` for an approved portable interpreter. [No Python on PATH? Use a bundled runtime](first-check.md#python-on-windows). Neither command needs a PowerShell script or launches the game.

```powershell
py -3 -I -B .\faf_run.py doctor
py -3 -I -B .\faf_run.py access --quick
```

`access` previews permissions; `--quick` skips replay search. Without a scenario the subsequent run verifies loading only. The runner is not a sandbox: use private output, preserve the normal game/profile data, and share only inspected, authorized evidence. [Run the panel or substitute your mod](first-check.md#check-then-run) · [manual paths](first-check.md#manual-paths) · [data boundaries](replay-runner.md#installation-and-data-boundaries) · [repeat after edits](replay-runner.md#read-the-result-and-iterate).

## Task routes

These links are optional lookup references for a specific question. Open one only if helpful; a known implementation or stock caller may already answer it.

| Task | Optional reference |
|---|---|
| New mod, native hook or overlay | [Mod skeleton](architecture.md#mod-skeleton) · [teardown](engine.md#mod-loading-and-ui-lifecycle) |
| Read-only sync event (e.g. ping or focus change) | [Receive-only sync subscriptions](engine.md#receive-only-sync-subscriptions) |
| Player-only UI, observer or followed army | [Perspective and player-only checks](engine.md#perspective-and-player-only-ui) |
| Stock score, admitted chat or replay tick | [Read-only stock state](engine.md#read-only-score-chat-and-replay-state) |
| Two native hooks conflict | [Native hook order](engine.md#native-hook-order) |
| Module fails or export missing | [`import`](luaplus.md#module-system) · [exact error](pitfalls.md#faf-and-luaplus) |
| Parser disagrees with FAF; runtime fails despite passing tests | [Dialect](luaplus.md#syntax-to-avoid-in-faf-ui-mods) · [runtime traps, including missing `math.huge`](luaplus.md#runtime-traps) · [recorded lengths](luaplus.md#recorded-table-lengths) |
| Already using ReUI? | [Loader](reui.md#loader) · [hooks](reui.md#hooks) · [options](reui.md#options) · [animation cleanup](reui.md#frame-work-in-reui) |
| New or changed appearance, placement or animation | [Visual test and iteration](visual-testing.md) |
| Collect JSON, geometry and screenshots in a local skirmish or replay | [Windows CLI](replay-runner.md) · [Factory and chat scenarios](replay-runner.md#two-stock-scenarios-in-one-game) |
| Set up units, health, economy and construction without editing a mod | [Offline JSON recipes](replay-runner.md#prepare-a-world-from-json) |
| Film an offline battle or review a take | [Cinematic player](cinematic/README.md) · [Optional field notes for agents](cinematic/shot-notes.md) |
| Panel drifts or draws behind another | [Scale](ui-code.md#coordinates-and-scale) · [depth](ui-code.md#depth-and-stacking) |
| Clicks blocked, controls left behind, Escape | [Hit testing](ui-code.md#hit-testing) · [cleanup](ui-code.md#controls-and-lifecycle) · [focus](ui-code.md#input-and-focus) |
| Mixed selection, missing units or entity ID types | [Selection and unit identity](engine.md#selection) · [buildability](engine.md#blueprints-categories-and-buildability) |
| Unit expenses disagree with the army bar | [Economy readouts](engine.md#economy-readouts) |
| Read a factory queue for display | [Stock read-only caller](engine.md#read-a-factory-queue-for-display) |
| Issue a production order or replay a saved template | [Orders](engine.md#issuing-orders) · [template formats](engine.md#templates) |
| Key lost after F1 or a setting not saved | [Key mapper](engine.md#key-mapper) · [profiles](engine.md#profiles-and-preferences) |
| One stock action, e.g. `alt_builders` | [3840 catalog](native-key-actions.md): search the exact ID, not the translated label |
| Minimap visibility, hidden HUD | [HUD hooks](engine.md#minimap-and-hud-hooks) |
| UI warning or desync? | [Log triage](testing.md#triage-a-log) · [`SimCallback`](engine.md#simulation-bridge) |
| Suspected FPS drop | [Measurement](performance.md) |
| Strategic icon states or naming | [Strategic icon assets](reference-mods.md#strategic-icon-assets) |
| Asset reuse, release UID or Vault | [Sources and rights](reference-mods.md) · [release](release.md#before-release) |
| Quick lookup or terminology | [Cheatsheet](cheatsheet.md) · [glossary](glossary.md) |
