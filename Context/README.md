# Claret maintainer reference

For Claret start with [AGENTS.md](../AGENTS.md). For a different FAF mod use the [public guide](../KnowledgeBase/README.md).

## Pick the target first

From the project root, `../mods/` contains the working originals (`live`); `mods/` contains release mirrors (`repo`). For the selected mod read its `Main.lua`, `mod_info.lua` and the relevant README section **in that tree**. Check `BuildStamp` when present. Do not infer live behaviour from a mirror or a past test. Private `Stage/` notes are optional.

## Where information belongs

- **Working rules:** retain one editable owner per subject below. Use the target source for behavior and the [FAF ledger](faf-checks.md) for what was actually observed.
- **Claret-only reference:** use [reference/README.md](reference/README.md) for Core signatures, internal examples, dated cases and comparisons. Follow its owner link if a historical example conflicts with current guidance.
- **Standalone FAF knowledge:** [KnowledgeBase](../KnowledgeBase/README.md) is shipped separately. Do not put Claret APIs, UIDs, profile fields, colors, fixtures or pending checks there. Generalize the lesson without adding a Claret dependency.

## How to choose a file

Start with one matching row. For cross-area work follow the feature rule first, then the relevant UI or shared contract. Search by heading or symbol rather than loading whole files.

| Task | Owner or entry point |
|---|---|
| Overview, product goals, edit permissions | [Overview](quick-reference.md), [goals](../Credits%20and%20more/goals.md), [permissions](../AGENTS.md#scope-and-permissions) |
| ClaretCore: registry, lifecycle, localization, public API | target Core README and `Main.lua` · [checked signatures](reference/architecture.md#cross-mod-services-in-core) · [scope](reference/architecture.md#scope-lifecycle) · [dependencies](dependency-map.md#claret-edges-current) |
| ClaretHotbuild: presets, templates, dispatch, context priority | [Hotbuild rules](hotbuild-rules.md); start at the matching heading |
| Key conflicts, migration, quarantine, profiles | [Data model](hotbuild-rules.md#current-data-model) → [FAF profiles](tech-findings.md#profiles-and-key-maps) |
| ClaretUI: Selection Info, Notifications, InfoShare, Engineer Indicators, Upgrade indicators, Idle units | Matching heading in the target `ClaretUI/README.md`; if absent, verify that feature in the target modules |
| ClaretQoL: assist, filters, Ctrl-Move, builder selection | Target QoL README and [selection ownership](hotbuild-rules.md#selection-lock-and-qol) |
| ClaretCinema: shortcuts, drawer, flight, HUD | [Cinema controls](menu-rules.md#cinema) and target `ClaretCinema/modules/Director.lua` |
| ClaretHardcore: challenge settings, player eligibility, quota | [Hardcore settings](menu-rules.md#hardcore), target `ClaretHardcore/README.md`, `Session.lua` and `DefenseQuota.lua` |
| UI layout, input, depth, lifecycle, scaling, components | [Implementation](ui-rules.md) → [visual rules](ui-style.md); target Core `modules/Theme.lua`, `claret-ui-reference.png` |
| F10, launcher, settings, capture, drafts, Escape | [Menu rules](menu-rules.md) |
| LuaPlus, module loading, profiles, timing, SimCallback | [Engine findings](tech-findings.md) |
| ReUI loader, hooks, options, bytecode, versions | [ReUI notes](reui-notes.md) |
| A log warning or a missing optional feature | [Find the log text](reference/pitfalls.md#find-a-failure-by-log-text) · [Compatibility and conflicts](dependency-map.md#optional-features-and-conflicts) |
| Reproduce a bug or check a fix | [Symptom → module → focused test](testing.md#find-the-first-regression-test) |
| Which build was checked in FAF? | [Recorded observations](faf-checks.md#recorded-observations) · [Next checks](faf-checks.md#next-checks) |
| Test setup, fixtures, docs checker | [Testing](testing.md) · [Documentation checks](testing.md#documentation-checks) |
| Version bump, dependencies, sync, Git, rollback | [Release checklist](release-checklist.md) |
| Rationale, gaps or performance | [Decisions](decisions.md), [limitations](known-limitations.md), [measurement](performance-hotspots.md) |
| Wording or translation | [Glossary](localization-glossary.md); `claret-ux-writing` for labels, `claret-humanizer` for prose |
| Other mods, code or assets | [Sources](#sources), [licence audit](license-audit.md) |
| Compare older mod versions, hooks or library choices | [November 2026 source reviews](archive/README.md) |

## Freshness

One rule, one owner. Update the owner with changed behaviour and link to it from summaries. Record version, source and date for build-specific findings. Separate in-game observations, mock results and assumptions. Update the standalone guide when the underlying lesson applies outside Claret. Run [documentation checks](testing.md#documentation-checks).

Keep superseded rationale in ignored `.local/history/` and unverified reports in `.local/`. Neither is a specification. Do not read them for routine work.

## Sources

- Inspect the matching installed third-party mod read-only or its exact upstream revision. Record author, version, UID, symbol and date. Count folders with `mod_info.lua`; count libraries separately, nested components as part of their mod.
- Historical `sources/` paths identify past snapshots. No cache, dump or decompilation is needed for routine work. For bytecode see [local research tools](reui-notes.md#local-research-tools).
- Read engine build identity from `lua/version.lua`. Search the [FAF 3840 action index](../KnowledgeBase/native-key-actions.md) by ID only and confirm behaviour on the target build.
