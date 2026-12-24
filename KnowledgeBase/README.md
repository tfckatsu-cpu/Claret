# Build a standalone FAF UI mod

> I want a FAF UI mod that ____. Give me the mod and one simple in-game check.

No shared framework required. Pick one observable result and start here:

- **Build:** [mod skeleton](architecture.md#mod-skeleton) → [LuaPlus traps](luaplus.md#runtime-traps) → [one stock caller](#find-one-api). Check licences before copying.
- **Test a mod on Windows:** [first check](first-check.md) → [example mod](examples/ExampleUI/mod_info.lua) and its [test scenario](scenarios/panel.lua) → [custom scenarios](replay-runner.md#scenario-contract).
- **Verify a result:** [game data](testing.md#check-a-displayed-value) · [visuals](visual-testing.md) · [log or replay only](smoke-evidence.md). Report what ran and what still needs a player.

**Windows, from this folder.** Use `py -3` or replace it with `& $env:FAF_PYTHON` for an approved portable interpreter. [No Python on PATH? Use a bundled runtime](first-check.md#python-on-windows). Neither command needs a PowerShell script or touches the installation.

```powershell
py -3 -I -B .\faf_run.py doctor
py -3 -I -B .\faf_run.py access --quick
```

[Run the panel or substitute your mod](first-check.md#check-then-run) · [manual paths](first-check.md#manual-paths) · [repeat after edits](replay-runner.md#read-the-result-and-iterate). `--quick` skips replay search. Without a scenario it verifies loading only.

## Find one API

**Archive only or game launch forbidden?** From this folder, run the [source lookup](faf_source.py) on the target archive or loose tree above `lua/`. Replace `lua.nx2` with that path; on Windows use `py -3` or `& $env:FAF_PYTHON` instead of `python3`. Start with the build and one stock declaration/caller:

```text
python3 faf_source.py -s "lua.nx2" info
python3 faf_source.py -s "lua.nx2" find AddBeatFunction --path lua/ui/game/gamemain.lua --limit 3
```

Use your task's symbol. Drop `--path` if its file is unknown. If sources overlap, [compare exact paths and read a short excerpt](source-lookup.md) before assuming which one loaded.

**Link only?** Follow the topic's pinned example or use the [FAF 3841 tree](https://github.com/FAForever/fa/tree/f643861f1a37c4f7d72d66582d7cd495c442a515). Use GitHub's Raw view if needed. Name the revision you could read. If both code and docs are inaccessible, mark the API unverified; ask for one build or source excerpt only if blocked.

## Task routes

| Task | Start with |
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
