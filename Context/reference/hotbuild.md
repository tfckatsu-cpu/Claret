# Hotbuild semantics

> Claret-specific reference. Verify version-sensitive details in the selected tree and follow the current maintainer owner page.

> **Answers:** context priority, pair data model, dispatch rules, template ids, timing windows, saved-data policy. **Read when:** a key does nothing or orders the wrong unit, a template disappears, a saved binding is missing, profiles are damaged. **Next:** [current Hotbuild rules](../hotbuild-rules.md), [stock orders](../../KnowledgeBase/engine.md#issuing-orders) or [focused tests](../testing.md#find-the-first-regression-test).

Case study: Claret Hotbuild 0.10.90, checked 2026-12-12. For a different build read its `mod_info.lua` for the UID and `Main.lua` for the minimum Core version. Always active: no toggle, a saved `enabled=false` is ignored. The pages are **Keyboard**, **Hotbuild**, **Multifunction**.

## Data model

Checked in working build `20261212-2`, `modules/Model.lua`, `ContextModel.lua`, `KeyboardBindings.lua`, `KeyboardEditor.lua` and `Runtime.lua`. These are **separate FAF profile fields**, not a nested object in ReUI options.

| Profile field | Stored data | Read → write |
|---|---|---|
| `ClaretHotbuild` | Ordered `bindings` list of presets. Each has `id`, `name`, `key`, `entries` and optional `grid`. | 1 → 1 |
| `ClaretHotbuildContexts` | Ordered `bindings` list of multifunction sets with context rows. | 1–3 → 3 |
| `ClaretHotbuildKeyboard` | `assignments` map keyed by normalized chord. Values refer to sets or actions by ID. | 1–2 → 2 |
| `ClaretHotbuildKeyboardColors` | Optional display preference, off by default. It owns no keys. | Boolean |

For example, the following is a **keyboard fixture**, not a complete profile or a command to install a binding. The referenced preset and set must exist separately.

```lua
local keyboard = {
    version = 2,
    assignments = {
        ['Ctrl-W'] = { preset = 'b1', composite = 'c1' },
        ['Ctrl-Q'] = { action = 'stop', doubleFirst = 'stop', doubleSecond = 'soft_stop' },
    },
}
```

`preset`, `composite`, `action`, `doubleFirst` and `doubleSecond` are the recognized record fields. Present values must be nonempty strings. A build preset and an action slot can coexist. Double actions use **two fields**, not a nested `double` table. A missing half quarantines the record. Check `LoadPairs` for allowed combinations and compatibility exceptions before interpreting older transport or retired actions.

### Diagnose a missing shortcut

1. **Check the physical key.** Normalize the chord and compare [both raw layers](../tech-findings.md#profiles-and-key-maps) with the [FAF mapping details](../../KnowledgeBase/engine.md#key-mapper) before and after the edit. An unresolved action may be absent from the details. A saved pair alone is not permission to reclaim a reassigned chord.
2. **Check the profile boundary.** `GetPairError()` reports a profile or migration failure. `GetPairWarnings()` identifies individual skipped records. Preserve the raw record, both map layers and any unrelated slots. `Model:CanWrite()` and `ContextModel:CanSave()` gate each set type; new IDs and deletion also depend on readable, unambiguous keyboard references. See [capacity and identity rules](../hotbuild-rules.md#current-data-model).
3. **Resolve IDs, not display names.** Look up the preset and composite in their own lists. A new preset starts with `key = ''`; the field must be a string but need not contain the active chord. Legacy `grid.context` can be used during migration. At dispatch, `Runtime:Execute` falls back to it only without a chord and with a pair error.
4. **Check the dispatcher.** `ExecuteKeyboardPair` refuses inactive services, replays and key capture. A valid binding can still be inapplicable to the selection. Inspect [keyboard priority and timing](#keyboard) before changing any saved data.

### Quarantine and format changes

An unsupported profile version blocks writes to that field. In a readable profile, a quarantined record is retained as raw data while valid neighbours remain usable. Deleting an earlier row or a visible same-ID binding could activate a preserved overflow or duplicate row on reload, so do not equate 63 visible rows with one free slot, or a successful lookup with unique identity. Follow the [write and deletion rules](../hotbuild-rules.md#current-data-model). Check `BuildStamp` before relying on preservation of unknown fields in **accepted** v1 presets. Build `20261212-1` can lose them. Working build `20261212-2` keeps unknown profile, preset, grid and entry fields outside the editor and restores them on export. Reordering entries preserves their metadata; deleting an entry and later adding it again starts fresh. See [the round-trip case](pitfalls.md#preset-round-trip).

Do not deduplicate presets by their legacy `key`. New assignments do not synchronize their chords back into it, so a downgrade to a reader that relies on `key` can hide newer bindings.

## Contexts

Priority: land/air/navy units → empty selection → ACU/SACU/engineer → factory → silos → transport/mex/scout/other. **"Under cursor" is checked first**: a structure the selected units can upgrade is handled before the ordinary context. Chains reserve their resulting contexts in both directions.

- Removed actions stay in saved rows marked "obsolete" and are not offered for new assignments; they keep their old ids and behaviour.
- With a mixed selection, assigned **Units** take priority over Builders and building hotbuild; if the Units row is empty, "Other" applies.
- Preserve action IDs. Do not replace a third-party or native assignment without an explicit request; verify this with a round trip, not just the current label.

## Dispatch

Single choke point: `Adapter:CanBuild` in `ClaretHotbuild/modules/Adapter.lua`. Preset entries, context entries and keyboard pairs all go through `Model:Execute -> Adapter:Build`; a new caller must not issue build/factory orders directly.

- **Placement**: a unit receives a structure or template order only if the blueprint id is in the engine's buildable list **and** the unit is `COMMAND` / `SUBCOMMANDER` / `ENGINEER`. Read the third return with `local _, _, category = GetUnitCommandData({unit})`, then pass `category` to `EntityCategoryGetUnitList`. Non-builders (extractors, combat units) are rejected before any command mode starts. The rule matches the original ReUI.Hotbuild catalog check but is reimplemented here; 104 units carry the categories and cover every structure placer.
- **Factory**: a factory queues an item only when `record.kind ~= 'STRUCTURE'`; support factories are `STRUCTURE`, so a factory selection can never queue them as units. SACU keeps its own kind and stays producible.
- **Attached factories** (`EXTERNALFACTORY`: carriers, air staging, Fatboy): order goes to `GetCreator()`; the attachment must be finished (`GetFractionComplete() == 1`), the creator alive and in category `FACTORY`.
- **Mixed selections**: `Model:Execute` keeps only the factory subset (temporary `SelectUnits` transaction restored on both paths), so an engineer next to a factory never receives the queue order.
- **Priority probe parity**: the priority probe copies `factorySelection` and `factoryTechTab` from the real context, so the tech-tab filter behaves identically before and during dispatch (otherwise the key is swallowed).
- **Shift on a factory**: `ExecuteFactoryShift` falls back only to a real FAF-generated modifier when the preset applies nothing or the selection is not a factory. A free Shift chord must never synthesize execution of the unshifted Claret pair. Explicit Shift assignments retain precedence.
- **Shift never multiplies unit orders** (decision 2026-11-19): a unit preset queues one unit, a queue template queues its saved counts.
- After an order, refresh the construction panel (`construction.RefreshUI`), as native UI does.

## Keyboard

- Construction tiles show one physical key. Plain assignments take priority and modifier combinations use the corresponding theme color. The label metadata retains all matching chords.
- The build-cycle preview shows T1–T3 at the bottom center of each icon and fades in or out over 150 ms.

- A pair owns its slots. Update the affected action IDs only, preserving unrelated assignments in both FAF layers.
- Assignment happens **only** on the Keyboard page: separate "Build" and "Actions" slots; content editors show usage read-only.
- `ContextRepeat.lua` distinguishes built-in `double` continuations (**0.5 s**) from a keyboard pair's second action (**1.5 s**, same selection). Both are one-shot. An eligible builder takes priority over a standalone action paired with a building preset. When the preset is unavailable, the standalone action route applies the same timing. An ACU selector only arms a second order after selecting exactly one ACU. An applicable build or the implicit factory Shift chord clears a pending keyboard repeat. A selected transport and cargo can still trigger the configured loading action immediately.
- Composite dispatch preserves the legacy `quickRepeat` field but ignores it. The repeat settings and gear were removed in 0.10.38. See `Runtime.lua`, `ContextModel.lua` and `Tests/hotbuild-context-runtime.lua`.
- Right-clicking a key clears any visible Claret, FAF or other-mod assignment for the displayed combination; saved sets, action definitions and other combinations remain.
- Set deletion requires confirmation and clears it from keys without deleting other slots.
- Sequential engineer selection requires a mobile engineer (`ENGINEER` + `MOBILE`); command units are excluded.
- Order grid: each domain/faction tile splits into three icon sections T1/T2/T3, all visible at once without unit labels; tech is checked against `GetCurrentTechTab()` (FAF3840). Old single slots are distributed by blueprint tech; T4 and unrecognized data are preserved. LAND/AIR/NAVAL labels are centered above the grid.

## Construction templates

- Read from the game's `build_templates` (`TemplateCatalog`). Never modified, never executed if invalid.
- Id `claret_template_<hash>` depends on composition, order and geometry — never on name or index. A changed or deleted source makes the old bind unavailable; never silently substitute another template.
- Cross-faction conversion (`TemplateCatalog/Equivalents`) only on a complete, unambiguous match, without guessing prefixes; geometry, sizes, orientation and order preserved.
- Auto-equivalents change the selected cell and fill only empty cells of other factions. Companion chains handled together: `Percival–Harbinger–Brick–Othuum`, `Mongoose–Hoplite`, `xsl0205` Iashavoh among T2 flak equivalents.
- Old binds are not auto-extended: the user re-selects the template and saves.
- Catalog refresh on open, selection change or bind press — no background polling.
- `Adapter` passes a **copy** of the geometry to `SetActiveBuildTemplate`; the selected engineer must be able to build the whole composition. Factories and replays never execute templates.
- Selection lists: templates first, then usual sort by tech level, category, name. Template rows show a localized "TEMPLATE" label and the burgundy accent.

## Unit templates (factory queue)

Use [the queue owner](../hotbuild-rules.md#unit-factory-queue-templates-in-game-01042-refined-01043-2026-11-19) for format, faction rules, dispatch and preview. Diagnose the boundary before editing a binding:

| Symptom | Trace in Hotbuild |
|---|---|
| A game template is missing in the picker | Inspect the **named** `templateData` input in `UnitTemplateCatalog.lua` before checking positional `queueData`. A factory upgrade alone is not a produced unit. |
| The template exists but will not run | Compare the actual factory subset, faction/domain, tab and each queue entry in `Adapter.lua`. Test with `hotbuild-unit-templates.lua`. |
| A unit key is missing despite a valid template | Trace `Main.lua` → `ResolveTemplate` → `BuildKeyLabels`. The pseudo-ID is not a blueprint label. The first produced unit can get a **fallback** label; direct labels take precedence. Check `hotbuild-build-key-label-integration.lua` before changing dispatch. |

## Names and localization

- For English building and unit names pass the **full blueprint** to `Catalog:DisplayName`, not the category table; `LOC` depends on game language, so when Claret is set to English use the blueprint's English fallback fields. Check with Russian game locale too.
- Action labels go through `ReUI.ClaretCore.Localization`; never `rawget(_G, 'ReUI')`.
- Distinguish the saved name from its localized display label. The local `Validate` function in `Model.lua` trims preset names and checks 1–128 bytes. `Runtime:Commit` rejects preset names outside printable ASCII. This is not a rule for FAF template names.

## Tests

Start with `Tests/hotbuild-profile-corruption.lua` for quarantine and version isolation, `Tests/hotbuild-keyboard-editor.lua` for assignment conflicts, and `Tests/hotbuild-context-runtime.lua` for dispatch. Other fixtures include `Tests/hotbuild-adapter.lua`, `Tests/hotbuild-unit-templates.lua`, `Tests/hotbuild-catalog.lua`, `Tests/hotbuild-context-labels.lua`, `Tests/hotbuild-keys.lua` and `Tests/hotbuild-runtime.lua`.

## Verification gaps

Use the [FAF verification ledger](../faf-checks.md#next-checks) for pending and completed checks.
