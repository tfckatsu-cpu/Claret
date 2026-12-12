# Cheat sheet

> **Answers:** the 80% facts — syntax bans, skeletons, scale/depth, dispatch, commands. **Read when:** the task is routine or you need a rule, identifier or number fast. **Next:** the owning doc named at the end of the block.

Fast reference for FAF UI work. Check API details against your target FAF and ReUI builds. Sections that use `ReUI.ClaretCore`, Claret's binding model, or Claret's release tooling are examples, not requirements for your mod.

## Language (LuaPlus)

```lua
-- banned: #, continue, goto, //, varargs in expression position
local n = table.getn(list)          -- not #list
local m = math.mod(a, b)            -- not %
local M = import('/mods/Mod/modules/M.lua')   -- not require
```

- Export through module globals: `function Create() end`. `return { ... }` is ignored by `import`; the module table stays empty and the caller raises `access to nonexistent global variable`.
- `local function X` + `X = X` exports nothing (assignment hits the local).
- Module tables are strict: reading an unassigned field raises an error.
- ≤ 32 upvalues per function. `math.huge` may be absent. No `os`. `GetSystemTimeSeconds()` exists; the `...OnlyForProfileUse` variant does not.
- Maui classes are callable tables, not functions — do not test with `type(x) ~= 'function'`.
- `pcall` only at boundaries, never per frame or per item. No `error()` inside UI callbacks.
- A normal Lua compiler does not prove FAF compatibility → `luaplus.md`

## Mod skeleton

Start with the [FAF manifest](engine.md#mod-loading-and-ui-lifecycle). For a Claret extension, see the [Main.lua example](architecture.md#new-leaf-mod) and declare matching options in `Options.lua`:

```lua
-- Options.lua
ReUI.Options.Mods['ExampleOverlay'] = { enabled = ReUI.Options.OptionValue(false) }
function Main() end
```

- `mod_info.lua`: unique `uid`, integer `version`, `ui_only = true`; ReUI mods also declare `ReUI = 'Mod=<Version>'`.
- Claret keeps `Main.lua Version`, `mod_info.lua ReUI`, and the README heading aligned. A `BuildStamp` in the startup log distinguishes local builds that share a version.
- → `architecture.md`

## Feature and section registration

- Check capabilities before reading `ReUI.ClaretCore.APIv1`. `RegisterModule` adds a menu entry; `RegisterFeature` binds a lifecycle to an option. Check **both** results. [Diagnose a missing feature](architecture.md#diagnose-a-missing-feature).
- [Scope](architecture.md#scope-lifecycle): `Own(control)`, `Defer(fn)`, `Bind(event, fn)`, `Guard(fn)`, `Every(control, seconds, fn)`. Guarded callbacks receive just two arguments and return nothing.
- [Editor callbacks](menu.md#sections): `editor.CanLeave(intent, continuation)` uses a dot; `editor:AfterParentShow()` uses a colon. Build remembered pages on first show, not inside `inline`.

## Scale, geometry, depth

- Sizes from `Theme.Metrics`; layouter `FloorLayouter(scale)`; text size `scale / GetPixelScaleFactor()`.
- Apply UI scale exactly once. `layout.Scale` is a callable `LazyVar` — never multiply by it directly.
- Never persist screen coordinates; store logical values or nothing.
- Depths are live closures: `Depth:Set(function() return parent.Depth() + 80 end)`.
- Bands: content 0…+10, tooltips +60, overlays +80, dialogs +90…+100. Panel raise shifts depth ±1000.
- Verify at 0.75–1.5 UI scale, 1920×1080 and 2560×1440.
- → `ui-code.md`

## Theme quick reference

| Token | Value | Token | Value |
|---|---|---|---|
| `canvas` | `ff080c0a` | `accent` | `ff7a1f30` |
| `surface` | `ff141416` | `selected` | `ff32171f` |
| `raised` | `ff1b1b20` | `text` | `ffe8e8e6` |
| `border` | `ff343638` | `muted` | `ff929394` |
| `danger` | `fff06b7a` | `warning` | `fff0b64d` |

- Read logical sizes from the target build's `Theme.Metrics`. See [the visual examples](ui-visual.md) for versioned dimensions.
- Type: title 22, heading 18, body 16, button 15, secondary 14, label 13, caption 12, glyph 20.
- Binary settings always `Theme.SettingsSwitch`; panels `Theme.RoundedPanel` (returns `Resize(w, h)`).
- → `ui-visual.md`

## Menu

- Claret settings: **F10 → Claret**. See [module registration](architecture.md#settings-section-contract) for API v1 and legacy sections.
- The launcher and settings panel move independently; fit each section to its content.
- Menu key: action id `ClaretCore_OpenMenu`, default Ctrl+Alt+C assigned once if free; saved in the FAF key profile, never in a second option.
- Escape goes through the FAF stack (innermost first). Panels never take game keyboard focus; no global key handlers.
- → `menu.md`

## Hotbuild

- Profile keys: `ClaretHotbuildKeyboard` (pairs), `ClaretHotbuildContexts` (v1–3), `ClaretHotbuild` (presets v1). Check the actual FAF occupant before replacing a key.
- Context order: units → empty → ACU/SACU/engineer → factory → silos → transport/mex/scout/other; "under cursor" first.
- Single dispatch choke point: `Adapter:CanBuild`; never issue build orders outside `Model:Execute -> Adapter:Build`.
- Placement: blueprint in `EntityCategoryGetUnitList(GetUnitCommandData({unit})[3])` **and** unit `COMMAND`/`SUBCOMMANDER`/`ENGINEER`.
- Factory queues only `record.kind ~= 'STRUCTURE'`; `EXTERNALFACTORY` goes to `GetCreator()`.
- Built-in `double` continuation: 0.5 s. Keyboard pair: 1.5 s. Composite rows ignore legacy `quickRepeat`.
- Template ids: `claret_template_<hash>` (composition/order/geometry), `claret_unit_template_<hash>` (members/order/counts). Never substitute another template.
- Malformed records are quarantined per record, never deleted.
- → `hotbuild.md`

## Orders and engine calls

- Production: `IssueBlueprintCommand('UNITCOMMAND_BuildFactory', id, count)`.
- `IssueBlueprintCommandToUnits` is a Lua helper with a hidden selection transaction — prefer `IssueBlueprintCommand`.
- Building placement is build **command mode** (`name = blueprintId`), not an order.
- After a factory order: `construction.RefreshUI`.
- [Profile fields](engine.md#profiles-and-preferences): `Prefs.GetFromCurrentProfile`, `Prefs.SetToCurrentProfile`, `SavePreferences()`; never write on open.
- → `engine.md`

## Localization and text

- For extensions use `APIv1.Localization.Register(namespace, tables)` with local keys and `Text('namespace.key')` with a qualified key. Keep `en` and `ru` in sync. [Legacy strings use a different dictionary](architecture.md#localization).
- Game names from blueprints/`LOC`; pass the full blueprint, not a category table.
- Never `rawget(_G, 'ReUI')`. Logs in English.
- State never by colour alone. Long UTF-8 labels truncated safely with a full-text tooltip.
- → `glossary.md`, `ui-code.md` § Text

## Tests and shipping

Run logic tests against production modules with stubbed engine edges, then check changed rendering, input, and orders in FAF. Log the build you tested. These are Claret examples; see [testing](testing.md#runner) for dependency setup.

```
node Tests/check-core.cjs --target repo --quiet      # release mirrors, no FAF install
node Tests/check-core.cjs --target live --only <name> # focused on working mods
```

- [Static checks](testing.md#static-checks-fail-before-any-test-runs) cover syntax, selected exports and localization references, import boundaries and version identity.
- Tests auto-discover `Tests/*.lua`; `-helper.lua` files are skipped.
- See [testing](testing.md) and [release](release.md) for what the checks prove and how Claret finishes a release.

## Top traps

1. `#` in Lua → empty module, misleading "nonexistent global variable".
2. Frozen depth → dialogs behind a raised panel.
3. Building UI inside `inline` before show → circular `Left`/`Top` chain.
4. Tooltip outliving its control → crash on hover.
5. `CanLeave` cancel that destroys state → lost draft.
6. Container taller than a shrunken panel → clicks swallowed below the window.
7. `layout.Scale` multiplied directly → panel fails to start.
8. `rawget(_G, 'ReUI')` → labels and registration break.
9. Passing a category table instead of a blueprint → wrong localized names.
10. Tests green ≠ UI works; rendering, input and orders need a real match.
- → `pitfalls.md`

## Reuse and licences

- Check each dependency, code source, and asset separately. Keep required notices and credit. If the rights are unclear, use the behaviour as a reference and write your own code and assets.
- → `reference-mods.md`

## Where to go next

| Need | File |
|---|---|
| Exact API signature | `engine.md`, `reui.md` |
| How to wire a feature | `architecture.md` |
| Why a layout is wrong | `ui-code.md` |
| Exact colour/size | `ui-visual.md` |
| Menu behaviour | `menu.md` |
| Hotbuild rules | `hotbuild.md` |
| Prove it | `testing.md` |
| Ship it | `release.md` |
| Find a reference implementation | `reference-mods.md` |
| Native action ID only | [Optional FAF 3840 data lookup](README.md#optional-data-lookup) |
| Known breakage | `pitfalls.md` |
