# FAF UI modding with AI

Standalone reference for client-side Forged Alliance Forever mods. Copy this folder as-is, or send one section with its source/build note. Native UI mods do not need ReUI.

## Import only what you need

1. Pick one symptom below. Open that section and your entry point, not the whole guide. Add a short redacted log or a minimal input if it helps.
2. Keep the page's build and evidence next to the excerpt. If the assistant cannot open a link, paste that section rather than guessing what it says.
3. Fill in the blanks with **your** project details:

> FAF [build]. Native UI or ReUI [components/versions]. My rules: […]. Entry point: [file:symbol]. Reproduce: […]. Expected […], got […]. Use [file#heading, source/build] to check [question]. Preserve […]. Distinguish source evidence, local tests and what still needs a game check. Do not add a dependency just to match an example.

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
| Placement vs factory queue | [Orders](engine.md#issuing-orders) · [template formats](engine.md#templates) |
| Key lost after F1 or a setting not saved | [Key mapper](engine.md#key-mapper) · [profiles](engine.md#profiles-and-preferences) |
| One stock action, e.g. `alt_builders` | [3840 catalog](native-key-actions.md): search the exact ID, not the translated label |
| Minimap visibility, hidden HUD | [HUD hooks](engine.md#minimap-and-hud-hooks) |
| UI warning or desync? | [Log triage](testing.md#triage-a-log) · [`SimCallback`](engine.md#simulation-bridge) |
| Suspected FPS drop | [Measurement](performance.md) |
| Strategic icon states or naming | [Strategic icon assets](reference-mods.md#strategic-icon-assets) |
| Asset reuse, release UID or Vault | [Sources and rights](reference-mods.md) · [release](release.md#before-release) |
| Quick lookup or terminology | [Cheatsheet](cheatsheet.md) · [glossary](glossary.md) |

## Evidence

These are snapshots, not a live API. Check `lua/version.lua` in the target archive, active mods, manifests and matching source. Neither a parser nor a stub proves rendering, input or order execution.
