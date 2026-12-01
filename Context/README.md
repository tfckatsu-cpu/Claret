# Claret maintainer reference

Engineering guidance for changing Claret. For general FAF UI modding, start with the [public guide](../KnowledgeBase/README.md) instead. When a Claret document and the relevant code disagree, verify the code and update the owning document.

For versions, identify the tree first: `Main.lua` and `mod_info.lua` in the repository's `mods/` describe the mirror builds, and those under the sibling `../mods/` describe the working builds. Private `Stage/` notes record local checks and pending work.

## How to choose a file

`AGENTS.md` is read at the start of every task; it points here. This page is the map: use the table below to pick the **owner** document, read one or two files, not the whole folder.

| Your task or symptom | Read |
|---|---|
| Button/panel/label looks wrong, layout shifts, scale applied twice, dialog behind a panel, control not destroyed, tooltip stuck | `ui-rules.md` then `ui-style.md` |
| Colours, fonts, spacing, component states, visual reference | `ui-style.md` |
| Menu does not open/close, F10 entry, key capture, drag, section switching, drafts | `menu-rules.md` |
| Selection Info stats, display modes, or interaction | [Claret UI README](../mods/ClaretUI/README.md#selection-info) |
| On-screen alerts, HQ and ACU completion, strategic missile stock, display styles | [Claret UI README](../mods/ClaretUI/README.md#notifications) |
| InfoShare work list, map labels, ally exchange, and stock Notify fallback | [Claret UI README](../mods/ClaretUI/README.md#infoshare) |
| Engineer indicator tier, colour, zoom fade, or display options | [Claret UI README](../mods/ClaretUI/README.md#engineer-indicators) |
| Hotkey does nothing, preset/context assignment, double-press, templates, engineer chains, saved key data | `hotbuild-rules.md` |
| Profile fails to load, "damaged records" line, unknown version, save blocked | `hotbuild-rules.md` (data model) then `tech-findings.md` (profiles) |
| Lua error, missing global, module fails to load, `#`/`continue`, upvalue limit, `pcall` cost | `tech-findings.md` |
| ReUI API, module version, loader behaviour | `reui-notes.md` |
| Add or fix a test, runner fails, fixture categories, static checks | `testing.md` |
| Release, version bump, sync, commit, rollback | `release-checklist.md` |
| "Why is it like this?", architecture choices | `decisions.md` |
| "Does it work?", downgrade, deferred modules, unverified scenarios | `known-limitations.md` |
| Claret cross-mod dependencies | [Claret edges](dependency-map.md#claret-edges-current) |
| Other mods: current API, historical versions or licences | [Sources](#sources), `license-audit.md` |
| Performance work | `performance-hotspots.md` |
| Naming, wording, glossary | `localization-glossary.md` |

If a task spans two areas (for example a Hotbuild UI change), read the feature owner first, then the UI owner. Do not read `.local/history/` unless you need the rationale behind an old decision.

## Owners: one rule, one document

| Document | Owns |
|---|---|
| `ui-rules.md` | implementation patterns: scale, depth, lifecycle, input, dialogs, data safety, dialect |
| `ui-style.md` | visual language: colours, fonts, metrics, components, states |
| `menu-rules.md` | menu behaviour: launcher/panel, sections, drag, capture, closing |
| `hotbuild-rules.md` | Hotbuild semantics: contexts, pairs, templates, repeats, saved data |
| `tech-findings.md` | engine facts and limits: LuaPlus, import, profiles, timing, SimCallback |
| `reui-notes.md` | ReUI APIs and version differences |
| `testing.md` | runner, fixtures, stubs, static checks, test rules |
| `release-checklist.md` | version identity, checks, sync, commit, rollback |
| `decisions.md` | ADR log: what was decided, why, consequences |
| `known-limitations.md` | accepted gaps, unverified scenarios, downgrade |
| `performance-hotspots.md` | measurement method and candidate hotspots |
| `localization-glossary.md` | terms and wording rules |
| `mod-inventory.md` | dated reference inventory: versions, UIDs, archived comparisons |
| `license-audit.md` | licenses and required notices |
| `dependency-map.md` | Claret edges and a separately labelled historical third-party survey |
| `feature-catalog.md` | dated survey of *reference* mods, not current Claret features |

Rules that used to live in several files now live in one owner and are linked from the others. When adding a rule, put it in the owner and link it — do not copy paragraphs.

## Freshness

- Every document starts with a header: what it describes, against which versions it was verified, and the date.
- A document that no longer matches the code is either updated or moved to `.local/history/` — it is never left as current-looking prose.
- `.local/prestudy-notes.md` contains unverified findings from public sources. Private research notes belong under the ignored `Context/.local/` directory.

## History

`.local/history/` holds superseded analyses and target specs kept for rationale: Hotbuild keys analysis, keyboard open performance study, context plan, the 2026-11-13 context target spec. They describe older builds (0.10.15, pre-pair) and must not be used as current specs. Add new history there instead of deleting context; delete only duplicates and noise.

## Sources

- [`../KnowledgeBase/`](../KnowledgeBase/README.md) — a standalone public guide based on Claret experience, with versioned examples. Change Claret rules in their owner document here; when a change also affects public guidance, update the relevant guide page. Do not use the guide as a current Claret build inventory.

- For current third-party behavior, inspect the matching installed mod under the sibling `../mods/` read-only. Record manifest version/UID, the file or symbol, and the check date. If it is unavailable locally, use a matching upstream release or revision, not an arbitrary newer checkout.
- Historical surveys can name a dated archive path as provenance without requiring that archive. The ignored `sources/` cache is not part of normal onboarding. Open it only to reproduce a finding that actually depends on a historical snapshot.
- Keep raw engine dumps under `.local/` and search only the relevant fragment. The optional [native action index](../KnowledgeBase/native-key-actions.md) is a dated lookup, not a document to read up front.
- `.local/reui-decompiled/` is the preserved ReUI bytecode research snapshot. For a new local run and its limits, see [ReUI notes](reui-notes.md#local-research-tools).
- `claret-ui-reference.png` — visual reference.
