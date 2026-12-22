# Build a standalone FAF UI mod

> I want a FAF UI mod that ____. Give me the mod and one simple in-game check.

That's enough. No shared framework required. For the assistant:

1. Pick one observable result and one [topic](#task-routes). Don't load whole guides, catalogs or mods.
2. **Have local game source?** From this guide's folder, run the [source lookup](faf_source.py) on the target archive or loose tree above `lua/`. Replace `lua.nx2` with that path; on Windows use `py -3` instead of `python3`. Start with the build and one stock declaration/caller, for example:

   ```text
   python3 faf_source.py -s "lua.nx2" info
   python3 faf_source.py -s "lua.nx2" find AddBeatFunction --path lua/ui/game/gamemain.lua --limit 3
   ```

   Use your task's symbol. Drop `--path` if its file is unknown. If sources overlap, [compare exact paths and read a short excerpt](source-lookup.md) before assuming which one loaded.
3. **Link only?** Follow the topic's pinned example or use the [FAF 3841 tree](https://github.com/FAForever/fa/tree/f643861f1a37c4f7d72d66582d7cd495c442a515). Use GitHub's Raw view if needed. Name the revision you could read. If both code and docs are inaccessible, mark the API unverified; ask for one build or source excerpt only if blocked.
4. Implement the smallest working mod; check licences before copying. Exercise its production entry, [review only what changed](testing.md#review-what-changed), and give one [in-game check](testing.md#in-game-checks). Say what actually ran. For a real Windows run, [test a local skirmish or replay](replay-runner.md) and inspect the JSON and crops. [Replay and log checks](smoke-evidence.md) also work offline on existing files.

## Task routes

| Task | Start with |
|---|---|
| New mod, native hook or overlay | [Mod skeleton](architecture.md#mod-skeleton) · [teardown](engine.md#mod-loading-and-ui-lifecycle) |
| Two native hooks conflict | [Native hook order](engine.md#native-hook-order) |
| Module fails or export missing | [`import`](luaplus.md#module-system) · [exact error](pitfalls.md#faf-and-luaplus) |
| Parser disagrees with FAF; list shrinks then breaks | [Dialect](luaplus.md#syntax-to-avoid-in-faf-ui-mods) · [recorded lengths](luaplus.md#recorded-table-lengths) |
| Already using ReUI? | [Loader](reui.md#loader) · [hooks](reui.md#hooks) · [options](reui.md#options) · [animation cleanup](reui.md#frame-work-in-reui) |
| New or changed appearance, placement or animation | [Visual test and iteration](visual-testing.md) |
| Collect JSON, geometry and screenshots in a local skirmish or replay | [Windows CLI](replay-runner.md) · [Factory and chat scenarios](replay-runner.md#two-stock-scenarios-in-one-game) |
| Set up units, health, economy and construction without editing a mod | [Offline JSON recipes](replay-runner.md#prepare-a-world-from-json) |
| Panel drifts or draws behind another | [Scale](ui-code.md#coordinates-and-scale) · [depth](ui-code.md#depth-and-stacking) |
| Clicks blocked, controls left behind, Escape | [Hit testing](ui-code.md#hit-testing) · [cleanup](ui-code.md#controls-and-lifecycle) · [focus](ui-code.md#input-and-focus) |
| Mixed selection or missing units | [Selection events](engine.md#selection) · [buildability](engine.md#blueprints-categories-and-buildability) |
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
