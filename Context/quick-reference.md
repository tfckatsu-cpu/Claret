# Claret: product overview

Stable product conventions. Start with the [maintainer reference](README.md) to find the owner of a specific rule.

Read `Main.lua` and `mod_info.lua` in the tree you are working on for the actual mod version, build stamp where present, and UID. See the [ReUI notes](reui-notes.md) for audited version-specific APIs and local `Stage/` notes for in-game results.

## Product shape

- Ecosystem of separate UI-only mods with a shared Core. Core provides the feature registry, menu, theme, localization and selection diagnostics; it never imports Hotbuild.
- Working-tree layout and edit permissions: [AGENTS.md](../AGENTS.md#scope-and-permissions).
- Settings live in **F10 → Claret** through `ReUI.ClaretCore.RegisterSettingsSection`; there are no ReUI Options tabs for Claret.
- Hotbuild is always active: there is no toggle, and a saved `enabled=false` is ignored.
- The menu is a compact launcher plus a standard panel; the Core section is compact (552×408), Hotbuild keeps the standard size. Hotbuild has three pages: Keyboard, Hotbuild, Contexts.
- The quick-repeat window and its gear were removed in 0.10.38; the per-row `quickRepeat` field remains as legacy saved data.
- **Selection Info** appears as **Информация выделения** in the Russian settings menu. It uses Core's FAF selection feed. See the [Claret UI README](../mods/ClaretUI/README.md#selection-info) for the display and saved controls.
- **InfoShare** tracks SMD construction, experimentals, ACU upgrades and land-based strategic missile production. Work and known positions go to connected allies independently of display settings. InfoShare and TIS v11 exchange experimental and missile production progress, ETA and positions, plus missile stock. See the [Claret UI README](../mods/ClaretUI/README.md#infoshare).

## Hotbuild data model

- `ClaretHotbuildKeyboard` stores per-chord pairs (`chord → preset/composite/action`, optional double action) and is the single source of truth. FAF key maps are its engine mirror.
- `key`/`grid.context` inside presets are historical metadata from the pre-pair format: preserved, never updated, used only as a fallback when the keyboard profile cannot be read.
- Contexts are stored in `ClaretHotbuildContexts` (versions 1–3, exported as 3).
- Malformed records in any profile are quarantined per record: valid data keeps working, raw records and FAF assignments are preserved, and an unknown version blocks only its own profile.

## Behaviour decisions in force

- Context priority: land/air/navy units → empty selection → ACU/SACU/engineer → factory → silos → transport/mex/scout/other. "Under cursor" is checked first.
- Templates: only complete, unambiguous cross-faction mappings; geometry and order preserved; `claret_template_<hash>` depends on composition and geometry.
- Unit (factory queue) templates come from FAF's `build_templates_factory`; `claret_unit_template_<hash>` depends on members, order and counts. Every member must be queueable by the selected factory (engine list, with FAF's upgrade-chain exception); templates are faction-bound, and Shift never repeats a unit order.
- Double-press is configured per key on the Keyboard page and is consumed after one use; the window is 0.5 s. Quick repeat is one-shot with a 1.5 s window and never re-arms.
- Sequential engineer selection requires a mobile engineer (ENGINEER + MOBILE); ACU/SACU are excluded.
- Deleting a preset/context clears its assignments only after confirmation and never touches other slots.
- Selection ignore, transport cargo and strategic rings are Core features; Hotbuild calls them through `ReUI.ClaretCore`.

## Engineering rules

- UI work: read `ui-rules.md` and `ui-style.md`. Menu: `menu-rules.md`. Hotbuild: `hotbuild-rules.md`.
- LuaPlus: no `#`, no `continue`, no `goto`, `table.getn`, `import`; ≤32 upvalues per function; module tables are strict.
- Local test commands and what their results mean: [testing.md](testing.md).
- Version identity: `Version` in `Main.lua` = `ReUI` in `mod_info.lua` = README heading. Use `BuildStamp` to identify builds where present; keep release notes in commits and PRs.
- Release and mirror sync procedure: [release-checklist.md](release-checklist.md).

## Reference material

Other mods and versions: `mod-inventory.md`, `license-audit.md`, `dependency-map.md`. ReUI internals: `reui-notes.md`, `.local/reui-decompiled/`. Tests: `testing.md`. Release and commit: `release-checklist.md`. Decisions and rationale: `decisions.md`. Accepted gaps: `known-limitations.md`. Historical analyses: `.local/history/`. Unverified notes: `Context/.local/friend-notes.md`, `Context/.local/community-notes.md`, `.local/prestudy-notes.md` — not specifications.
