# Known limitations

Current gaps that are accepted, deferred or unverified. Update this page when a limitation is fixed or a new one becomes known.

## Verification gaps

- Compare [FAF observations by build](faf-checks.md#recorded-observations) with the [next checks](faf-checks.md#next-checks). Earlier S1–S4 and numbered prototype checks are historical.
- Regression cases from 2026-11-21: Hotbuild preview after closing, tile seams, unit rows, duplicate legacy keys and Shift handling; UI input below short columns, EN/RU, scale extremes, raised-panel depth, cargo indicators, ACU Health scale persistence, both alert thresholds and their release, zero shield and dragging. Check the target build before reporting a defect.
- Fixture operation counts do not measure frame time. See [performance checks](performance-hotspots.md) for the method.

## Data and compatibility

- The storage/fabricator search and callback use FAF's boolean selection-ignore setter. If invoked inside an existing ignore transaction, they can clear its flag on exit; FAF 3841 exposes no reliable getter for that local flag, and the installed ReUI 1.4.1 getter does not read it. Nested third-party invocation and its player-visible effect are not verified. Core's ownership-aware selection-ignore adapter is not installed; enabling it globally requires a separate integration decision.
- **Preset round-trip:** Hotbuild 0.10.90 `20261212-1` (`addc2d4`) can lose unknown v1 fields when another preset is edited. Preservation on export was introduced in `20261212-2` ([PR #10](https://github.com/tfckatsu-cpu/Claret/pull/10)); see the [current data model](hotbuild-rules.md#current-data-model). It cannot restore fields already discarded by an earlier save. [Fixture and build scope](reference/pitfalls.md#preset-round-trip).
- Downgrade: new presets start with `key = ''`. Older builds relying on preset-local keys and `grid.context` may not see newer keyboard assignments.
- Quarantined records stay in the profile until the user fixes or removes them. There is no deletion/recovery UI yet (deferred); the editor only reports the count and the first reason.
- Contexts saved by versions 1–3 are read and exported as version 3; an unknown future version is read-only for that profile only.
- Preset `key`/`grid.context` are historical metadata: preserved but never updated. Do not use them for new behaviour.

## Deferred functionality

- `Construction*`, `Orders*`, `Multifunction*`, `SelectionIgnore*` and `CargoSelection` in Core are a deferred replacement for the ReUI HUD. They are preserved and tested but never loaded in game; integration and refactoring are out of scope (ADR-010).
- ReUI private APIs used by the cargo bridge (`ReUI.UI.Global.Construction`, `TransportCargo` handler fields) were not verified against the installed version; the bridge fails soft with a `WARN`.

## Engine constraints

Use [engine findings](tech-findings.md) for LuaPlus, strict module exports, timer availability and the limits of ordinary Lua parsers.

## Documentation

- `Stage/stage-1-status.md` and `stage-1-research.md` are Russian working notes, not knowledge base.
- `Context/.local/friend-notes.md`, `Context/.local/community-notes.md`, `.local/prestudy-notes.md` are unverified by definition.
- Empty-texture log noise (`GetResource: Invalid name ""`) was observed in a session and not investigated.
