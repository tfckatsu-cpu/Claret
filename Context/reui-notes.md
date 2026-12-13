# ReUI 1.4.1: loader, hooks and settings

Local check, 2026-12-12: `../mods/ReUI/mod_info.lua` reports v9, UID `reui-1.4.1`; `Main.lua` reports 1.4.1 and requires Core >= 1.7.0 and UI.QoL >= 1.1.0. These are minimums, not the versions of the installed components. Verify each API in the target component.

ReUI source paths are relative to that installation. These are source checks. For the older v7/v8 comparison see the [November review](archive/reui-review.md).

## Loading and dependencies

- `Core/Modules/Loader.lua:147–159` compares major, minor and revision numerically (`>=`, `<=`, `>`, `<`, `=`, `==`). In `ReUI.Require`, `version` sets a minimum game version and `enabled = true` checks the declaring mod's UID against active mods (`:591–625`). See [Claret dependencies](dependency-map.md#claret-edges-current) for the separate manifest pins.
- If a folder exists but the mod fails to load, compare its `mod_info.lua` UID with the active entry. `CheckPreloadedModule` rejects a mismatch (`:427`). Check the first load error before debugging a dependent feature.
- `Wrap` preloads modules, then runs `Load`, pre-create callbacks, the original `CreateUI`, post-create callbacks and loader cleanup (`:256–266`). The loader protects callbacks with `pcall` (`:506,523`). A caught error does not undo a callback's earlier work.

Use a [Claret scope](../KnowledgeBase/architecture.md#scope-lifecycle) to stop timers, unsubscribe and destroy controls when a feature is disabled. Loader cleanup does not manage those resources.

## Hooks

`Core/Core.lua:16–64` queues hooks and applies them before UI creation. Each callback receives the current field and module; its return value replaces that field. Register early: after UI creation `ReUI.Core.Hook` raises an error. For a conflict, check whether each wrapper calls the previous handler and preserves the expected return values. Hook count alone cannot establish a conflict.

## Settings

`Options/Options.lua:206–207` registers ReUI's menu item with `tabs.AddToMenu` during `OnPreCreateUI`. Claret sections belong in the [Claret menu](menu-rules.md).

For preference issues, distinguish the profile read in `Options/Options.lua:55`, the `GetPreference` and `SetPreference` calls in `Options/Modules/OptionRef.lua:50–57` and `SavePreferences()` in `Options/Modules/OptionsWindow.lua:149`. Check the [Claret profile APIs](tech-findings.md#profiles-and-key-maps) separately.

## Local research tools

The existing `.local/reui-decompiled/` snapshot, its notice and the old normalized outputs are historical. The local helpers under `.tools/` work in the separate ignored `Context/.local/reui-work/` directory, including its `.normalized/` intermediates. They read installed ReUI mods without editing them:

1. `node .tools/reui-decompile.cjs` creates an inventory in a fresh work directory; it refuses to replace an existing manifest.
2. `node .tools/reui-decompile.cjs --verify` checks the current working inventory's source hashes. `--decompile` is an explicit write operation on the work directory, requiring the locally configured Java/unluac tools.
3. `node .tools/reui-index.cjs` indexes files successfully recovered in the same inventory, checking the source marker and verified disassembly hash. It uses the preserved `LICENSE.reference.txt` from the historical snapshot, not the cached mod copies. The notice is provenance, not a grant for every file.

These are maintainer-only helpers, not prerequisites for modders using the public guide. Inspect dated artifacts as evidence; neither a round trip nor Lua 5.1 parsing demonstrates equivalent behavior in FAF.
