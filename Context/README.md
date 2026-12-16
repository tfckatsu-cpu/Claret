# Claret maintainer reference

For Claret start with [AGENTS.md](../AGENTS.md). For a different FAF mod use the [public guide](../KnowledgeBase/README.md).

## Pick the target first

`../mods/` = working originals (`live`); `mods/` = release mirrors (`repo`). Do not copy mirrors onto originals. In **one tree**, read `<mod>/Main.lua`, `mod_info.lua`, the relevant README section and the implementation. Check `BuildStamp` if present. A mirror, fixture or previous session cannot establish a live result. Private `Stage/` notes are optional.

## Where information belongs

- Use the owner below for rules, target code for behaviour and the [FAF ledger](faf-checks.md) for in-game observations.
- [Claret references](reference/README.md) hold signatures, examples and dated cases, not replacement rules.
- The [public guide](../KnowledgeBase/README.md) ships separately. Keep Claret APIs, UIDs, profile fields, colors, fixtures and pending checks here.

## How to choose a file

Pick one row. Follow the feature owner before shared UI rules. Check the named symbol in the selected tree; a missing feature in a mirror is not proof it is absent live.

| Task | Owner or entry point |
|---|---|
| Scope or priorities | [Overview](quick-reference.md) · [goals](../Credits%20and%20more/goals.md) · [edit permissions](../AGENTS.md#scope-and-permissions) |
| ClaretCore, cross-mod API, required versions | [Dependencies](dependency-map.md#claret-edges-current) · [APIv1 signatures](reference/architecture.md#cross-mod-services-in-core) |
| Launcher shows a page, feature not running | [`RegisterModule` vs `RegisterFeature`](reference/architecture.md#diagnose-a-missing-feature) · [scope cleanup](reference/architecture.md#scope-lifecycle) |
| F10 → Claret: add settings or change titles | [Official vs extension](menu-rules.md#official-modules-and-extensions) · [title vs row localization](reference/architecture.md#localization) |
| Draft lost, Escape or capture broken | [Closing](menu-rules.md#launcher-drafts-and-closing) · [`CanLeave` signature](reference/menu.md#sections) · [key capture](menu-rules.md#scale-focus-and-key-capture) |
| ClaretHotbuild: wrong template, context or paired key | [Dispatch priority](hotbuild-rules.md#context-resolution) · [missing shortcut](reference/hotbuild.md#diagnose-a-missing-shortcut) |
| Presets, migration, quarantine or key conflict | [Data model](hotbuild-rules.md#current-data-model) · [saved layers](tech-findings.md#profiles-and-key-maps) |
| ClaretQoL: box, assist, filters, Ctrl-Move | [Selection ownership](hotbuild-rules.md#selection-lock-and-qol) · [SACU missing](hotbuild-rules.md#missing-sacu-in-a-mixed-selection) · [settings](menu-rules.md#qol) |
| ClaretUI: HUD, notifications, InfoShare, indicators | `ClaretUI/README.md` → owning overlay · [ACU position vs scale](reference/architecture.md#data-ownership) |
| ClaretCinema: shortcuts, drawer, flight, HUD | [Cinema](menu-rules.md#cinema) · [saved layout](reference/architecture.md#data-ownership) · `ClaretCinema/modules/Director.lua` |
| ClaretHardcore: eligibility or quotas | [Hardcore](menu-rules.md#hardcore) · `modules/Session.lua` and `modules/DefenseQuota.lua` in Hardcore |
| Layout, scale, depth, lifecycle, styling | [UI rules](ui-rules.md) · [visual rules](ui-style.md) · Core `modules/Theme.lua` · [UI reference](claret-ui-reference.png) |
| LuaPlus, hooks, options, engine versions | [Engine findings](tech-findings.md) · [ReUI notes](reui-notes.md) |
| Log warning or optional provider missing | [Find the log text](reference/pitfalls.md#find-a-failure-by-log-text) · [conflicts](dependency-map.md#optional-features-and-conflicts) |
| Verify a change | [Clean clone](testing.md#run-from-a-clean-clone) · [first regression test](testing.md#find-the-first-regression-test) · [docs gate](testing.md#documentation-checks) |
| What ran in game? | [Observations](faf-checks.md#recorded-observations) · [next checks](faf-checks.md#next-checks) |
| Release, sync, rollback or draft PR | [Checklist](release-checklist.md) · [Vault UID](release-checklist.md#faf-mod-vault-updates) · [branch policy](release-checklist.md#branch-and-pr-policy) |
| Rationale, gaps or performance | [Decisions](decisions.md) · [limitations](known-limitations.md) · [measurement](performance-hotspots.md) |
| Wording or translation | [Glossary](localization-glossary.md) · `claret-ux-writing` for labels, `claret-humanizer` for prose |
| Mod, code or asset reuse | [Sources](#sources) · [licence audit](license-audit.md) · [historical reviews](archive/README.md) |

## Freshness

Update one owner and link to it. Cite source, version and check date; distinguish live, mock and assumed results. Generalize only reusable facts in the public guide. Run [documentation checks](testing.md#documentation-checks).

Keep superseded rationale in ignored `.local/history/` and unverified reports in `.local/`. Neither is a specification. Do not read them for routine work.

## Sources

- Inspect the matching installed third-party mod read-only or its exact upstream revision. Record author, version, UID, symbol and date. Count folders with `mod_info.lua`; count libraries separately, nested components as part of their mod.
- Historical `sources/` paths identify past snapshots. No cache, dump or decompilation is needed for routine work. For bytecode see [local research tools](reui-notes.md#local-research-tools).
- Read engine build identity from `lua/version.lua`. Search the [FAF 3840 action index](../KnowledgeBase/native-key-actions.md) by ID only and confirm behaviour on the target build.
