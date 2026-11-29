# Claret: current facts

Snapshot of decisions and versions. The map of the knowledge base is `README.md`.

Local versions as of 2026-11-21: Claret Core 0.10.41 (mod 60, build 20261121-73), Claret UI 0.2.136 (mod 138, build 20261121-139), and Claret Hotbuild 0.10.61 (mod 86, build 20261121-171). ReUI Main 1.3.2, Core 1.7.0, Options 1.2.0. The installed game is FAF 3841 (`f643861f`). See the local stage notes when available for in-game confirmation.

## Product shape

- Ecosystem of separate UI-only mods with a shared Core. Core provides the feature registry, menu, theme, localization and selection diagnostics; it never imports Hotbuild.
- Working mods: `../mods/ClaretCore`, `../mods/ClaretHotbuild`, and `../mods/ClaretUI`. Other mods, `Context/sources/` and the game folder are read-only.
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
- Tests: `node Tests/check-core.cjs --quiet` — auto-discovery and static checks. Green is required before a task is done.
- Version identity: `Version` in `Main.lua` = `ReUI` in `mod_info.lua` = README heading. Use `BuildStamp` to identify builds where present; keep release notes in commits and PRs.
- After in-game confirmation: sync only the changed paths with `Tools/Sync-ClaretMods.ps1`, review the diff, commit separately, push to `dev`.

## Reference material

Other mods and versions: `mod-inventory.md`, `license-audit.md`, `dependency-map.md`. ReUI internals: `reui-notes.md`, `.local/reui-decompiled/`. Tests: `testing.md`. Release and commit: `release-checklist.md`. Decisions and rationale: `decisions.md`. Accepted gaps: `known-limitations.md`. Historical analyses: `.local/history/`. Unverified notes: `Context/.local/friend-notes.md`, `Context/.local/community-notes.md`, `.local/prestudy-notes.md` — not specifications.
