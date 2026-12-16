# FAF UI modding with AI

A standalone reference for client-side UI mods for Forged Alliance Forever. Copy this folder into your project or give your assistant this index and the topic it points to. You do not need a specific mod, its test harness, or a particular AI tool. ReUI is optional; use its page only if your mod uses it.

## Import only what you need

1. Give the assistant your own project rules, the affected entry point, expected and actual behaviour, and your FAF build and ReUI component versions (or “no ReUI”).
2. Pick the row below. Copy the linked file or just the named section. Include the relevant source or a short redacted log excerpt; do not attach the entire repository or action catalog.
3. Verify identifiers and call order against the target source. Report what source inspection or a local test established, and what still needs an in-game check.

> I’m making a standalone FAF UI mod. Target: FAF [build], ReUI [components/versions or none]. Task: [expected vs actual]. Read [one topic/section] from this guide and [my entry point]. Use my project’s rules. If you cannot open a named file or heading, ask for that section rather than guessing. Don’t introduce an unrelated mod dependency. Separate source or test evidence from in-game observations.

## Task routes

| Task | Start with |
|---|---|
| First mod, entry points or a new overlay | [architecture.md](architecture.md#mod-skeleton) |
| Module won’t load, missing global, syntax or missing export | [luaplus.md](luaplus.md#module-system), then [pitfalls.md](pitfalls.md#faf-and-luaplus) for the exact error |
| ReUI component discovery, callback or options | [Loader](reui.md#loader) · [hooks](reui.md#hooks) · [options](reui.md#options) |
| Panel scale or depth | [Coordinates and scale](ui-code.md#coordinates-and-scale) · [depth](ui-code.md#depth-and-stacking) |
| Tooltip, click-through, or controls left behind | [Hit testing](ui-code.md#hit-testing) · [lifecycle](ui-code.md#controls-and-lifecycle) |
| Typing, Escape, focus or binding capture | [Input and focus](ui-code.md#input-and-focus) |
| Orders, blueprints, selection or templates | [engine.md](engine.md), relevant heading only |
| Hotkey vanished, conflict or profile not saving | [Key mapper](engine.md#key-mapper) or [Profiles](engine.md#profiles-and-preferences) |
| Quick syntax, layout or lifecycle lookup | [cheatsheet.md](cheatsheet.md) |
| Log triage or behavior verification | [testing.md](testing.md#triage-a-log), then the changed module |
| Measure FPS or a suspected UI cost | [performance.md](performance.md) |
| Check a mod, dependency or asset before reusing it | [reference-mods.md](reference-mods.md) |
| Versioning, Vault and release evidence | [release.md](release.md) |
| Terminology and readable UI labels | [glossary.md](glossary.md) |
| Find one stock key action | [native-key-actions.md](native-key-actions.md) by exact ID; confirm the target build |

## Evidence

Examples use dated FAF 3840/3841 and ReUI snapshots. A project’s actual source, manifests, active mod list and runtime take precedence. Always record the build for behavior claims. Do not equate another build’s observation, a parser, or a stubbed test with live rendering, input or order validation. If the necessary evidence is missing, name the gap instead of inventing an API or a result.
