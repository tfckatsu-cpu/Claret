# Build a standalone FAF UI mod

> I want a FAF UI mod that ____. Give me the mod and one simple in-game check.

That's enough. No shared framework required. For the assistant:

1. Pick one observable result and one [topic](#task-routes). Don't load whole guides, catalogs or mods.
2. **Local game source:** check the target build, a stock definition and one caller. Search loose Lua or [query a local archive](source-lookup.md). Inspect hooks only if they affect that path.
3. **Link only:** follow the topic's pinned example or use the [FAF 3841 tree](https://github.com/FAForever/fa/tree/f643861f1a37c4f7d72d66582d7cd495c442a515). If the build is unknown, name your provisional revision. No accessible source? Mark the API unverified; request one build or excerpt only if blocked.
4. Implement the smallest working mod. Check licences before copying. Test the production entry, then give one [game check](testing.md#in-game-checks). Say what actually ran.

## Task routes

| Task | Start with |
|---|---|
| New mod, native hook or overlay | [Mod skeleton](architecture.md#mod-skeleton) · [teardown](engine.md#mod-loading-and-ui-lifecycle) |
| Two native hooks conflict | [Native hook order](engine.md#native-hook-order) |
| Module fails or export missing | [`import`](luaplus.md#module-system) · [exact error](pitfalls.md#faf-and-luaplus) |
| Parser disagrees with FAF; list shrinks then breaks | [Dialect](luaplus.md#syntax-to-avoid-in-faf-ui-mods) · [recorded lengths](luaplus.md#recorded-table-lengths) |
| Already using ReUI? | [Loader](reui.md#loader) · [hooks](reui.md#hooks) · [options](reui.md#options) · [animation cleanup](reui.md#frame-work-in-reui) |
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
