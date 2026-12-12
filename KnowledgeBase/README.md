# FAF UI modding with AI

Practical reference for people building client-side UI mods (`ui_only`) for Forged Alliance Forever, and for the assistants helping them. Read it on GitHub or copy the folder into your project and point your assistant to the relevant pages. You do not need to install Claret to use the guide.

Examples draw on FAF 3840/3841 and multiple ReUI versions. Check the version in the relevant section. Claret-specific APIs and workflows are case studies, not game requirements. For changes to Claret itself, start with `AGENTS.md` in its repository.

## Answer path

1. **Routine lookup?** Use the [cheat sheet](cheatsheet.md) for syntax, layout and lifecycle reminders.
2. **Specific problem?** Go straight to the router below. Read the relevant section of one topic, two only for a cross-area change.
3. **Target build** — verify the API or hook against the FAF and ReUI builds you actually run. When no source or in-game evidence is available, mark the claim as unverified.

Do not read the folder sequentially. Skip the optional data unless a task needs a specific lookup.

## Starting an AI session

Give the assistant the affected file or entry point, a reproduction scenario, your FAF build and ReUI version (if used), and a short redacted log extract when relevant. Start with one topic, not the whole repository. For example:

> I'm building a FAF client-side UI mod on FAF [build] and ReUI [version or none]. After [steps], I expect [result] but see [actual result]. Start with the relevant section in the guide. Locate the real entry point, keep the change in scope, and tell me what the tests prove versus what still needs an in-game check.

## Standalone use

- General recipes describe the FAF client UI and ReUI. Examples that call `ReUI.ClaretCore` or `ReUI.ClaretHotbuild` require those mods if used as written; adapt the pattern rather than adding an unwanted dependency.
- Paths such as `Context/…`, `mods/…`, and `Tests/…` identify Claret source or examples. Claret's local test and release commands are not prerequisites for reading or applying the guide.
- Check the licence or permission for code and assets before reusing them. A public artefact or an attribution is not a reuse grant.

## Router

| If the task looks like… | Read |
|---|---|
| Routine work: syntax, registration, scale and depth, test commands | [Cheat sheet](cheatsheet.md) |
| Module fails to load, `access to nonexistent global variable`, `#`, `continue`, `goto`, upvalue limit, `pcall` cost, `import` returns nothing | [LuaPlus](luaplus.md) — module system, banned syntax, limits |
| Engine calls for orders, blueprints, categories, selection, templates, timing | [Engine APIs](engine.md) |
| Reading or writing profile fields, finding a key's owner | [Profiles](engine.md#profiles-and-preferences) · [Key mapper](engine.md#key-mapper) |
| A key assignment vanishes or the key map rebuilds | [Diagnose a missing shortcut](hotbuild.md#diagnose-a-missing-shortcut) · [FAF key mapper](engine.md#key-mapper) |
| ReUI API is unverified, hook does not chain, option does not save | [ReUI](reui.md) — loader, hooks, options |
| Build a Claret extension, add a switch, release resources | [Minimal example](architecture.md#new-leaf-mod) · [Scope lifecycle](architecture.md#scope-lifecycle) |
| Choose a Core call or subscribe to changes | [API v1](architecture.md#extension-api-v1) · [Direct Core calls](architecture.md#core-entry-points) · [Live module list](architecture.md#keep-a-module-list-current) |
| Section visible but feature missing, disabled or failing | [State lookup](architecture.md#diagnose-a-missing-feature) · [Menu callbacks](menu.md#sections) |
| Title translates but labels show raw keys, or the wrong language persists | [Public and legacy dictionaries](architecture.md#localization) |
| Layout shifts, scale applied twice, positions reset after a match | [UI implementation](ui-code.md) — coordinates and scale |
| Clicks fall through, a control leaks, dialog hides behind a panel, tooltip sticks | [UI implementation](ui-code.md) — depth, controls, dialogs |
| Colour, font, spacing, component state, panel surface, textures | [Visual patterns](ui-visual.md) |
| Menu won't open or close, section missing, key capture, Escape, drag, drafts | [Claret menu case study](menu.md) |
| Hotbuild key does nothing, orders the wrong unit, or uses the wrong context; templates or double press | [Hotbuild](hotbuild.md) — dispatch, keyboard, templates |
| Saved profile is damaged or has an unknown version | [Quarantine](hotbuild.md#quarantine-and-format-changes) · [Round-trip test](pitfalls.md#preset-round-trip) |
| Test fails, need a fixture, or how to check in game | [Testing](testing.md) |
| Shipping: version identity, in-game evidence, Vault, or Claret's mirrors | [Release](release.md) |
| What a reference mod does, its licence, UID, dependencies, and sources | [Reference mods](reference-mods.md) |
| "This costs FPS" / how to measure | [Performance](performance.md) |
| "Is this a known bug?" or "why is this code unused?" | [Pitfalls](pitfalls.md) |
| Word choice, labels, documentation conventions | [Glossary](glossary.md) |
| Why Claret was designed this way | [Historical Claret decisions](decisions.md) |

## Reading budget

| Situation | Budget |
|---|---|
| Routine question | `cheatsheet.md` only |
| One area | Router row + the named sections, ≤ 300 lines |
| Cross-area change (UI + Hotbuild, feature + release) | Two docs, max four sections |
| Debugging an unfamiliar failure | [FAF and LuaPlus](pitfalls.md#faf-and-luaplus) · [Claret log messages](pitfalls.md#claret-messages) · [Engine traps](pitfalls.md#engine-traps) |

If a section answers the question, stop reading. Do not load whole files to "get context".

## Optional data lookup

- [FAF 3840 native key actions](native-key-actions.md): search by action ID to find the stock description and handler. The `in_claret` entries are a historical Claret comparison, not part of FAF's data or a current list of Claret support.
- Raw engine dumps, third-party copies and decompiled Lua are not required to use this guide. For a lookup that affects behavior, confirm the answer against the build you run.

## Ground truth and evidence

1. The source and runtime of the FAF, ReUI, and mod versions under test.
2. This guide and the linked Claret examples, with their scope and versions.
3. Historical notes — rationale only, never a current specification.

- In-game observations and engine source checks apply to the build that was checked. Do not treat other claims as in-game evidence.
- Unverified community claims and pending checks are collected in `pitfalls.md`; never promote them to rules silently.
- Stubs, Lua parsing and unit tests do not prove rendering, input or orders.

## Answer rules

- Cite the owning file and section (`§`).
- Separate fact, assumption and unknown. "Should work" is not "verified".
- Do not invent an API, option key, profile key or layout token. If the guide does not establish it, check the target source or say it is unknown.
- Do not add abstractions, config or files that the task does not need.

## Not in this base

- Project status, pending in-game checks, build history — working notes, not knowledge.
- Decompiled sources and the full mod inventory beyond `reference-mods.md`.
- Assets (fonts, textures, icons): names and rules only, no binaries.

## Files

| File | Role |
|---|---|
| `cheatsheet.md` | the 80% facts, paste-friendly |
| `luaplus.md` | language and module system |
| `engine.md` | FAF 3840 runtime APIs and selected 3841 checks |
| `reui.md` | ReUI library |
| `architecture.md` | mod split, registry, contracts, skeletons |
| `ui-code.md` | implementation patterns |
| `ui-visual.md` | tokens, metrics, components |
| `menu.md` | menu shell |
| `hotbuild.md` | Hotbuild semantics |
| `testing.md` | tests and in-game checks |
| `release.md` | shipping |
| `reference-mods.md` | reference mods, licences, dependencies |
| `performance.md` | measurement |
| `glossary.md` | terms and writing rules |
| `pitfalls.md` | traps, bugs, gaps |
| `decisions.md` | ADR log |
