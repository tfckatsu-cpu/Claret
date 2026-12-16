# ReUI reference

> **Answers:** what ReUI provides, which versions are installed, how loader/hooks/options/layout behave, licensing. **Read when:** an API is assumed but unverified, a hook does not chain, an option does not save, layout calls behave oddly. **Next:** `engine.md` for the engine side; `architecture.md` for registration.

ReUI is an optional UI library. The observations below compare a 2026-11-20 installation (**Main 1.3.2, Core 1.7.0, Options 1.2.0**, partly bytecode) with readable **Main 1.4.0 / Options 2.0.0** sources. A later installation had Main 1.4.1 (manifest v9, checked 2026-12-12); that does not revalidate earlier API behavior.

## Component map

| Area | Used for | Module |
|---|---|---|
| Loader | dependency declaration, version constraints, load phases | `ReUI.Require`, `Core/Modules/Loader.lua` |
| Hooks | wrapping engine/module functions before UI creation | `ReUI.Core.Hook` |
| Options | reactive saved settings | `ReUI.Options.OptionValue`, `ReUI.Options.Mods[...]` |
| UI | layout, controls, views | `ReUI.UI` (`Layoutable`, `Layouter`, `FloorLayouter`, `Controls`) |
| Events | session events | `ReUI.Core.Events` |


## Loader

For a ReUI mod, add `ReUI = 'ExampleOverlay=0.1.0'` to the mod's `mod_info.lua`. `ExampleOverlay` is the module ID; use the same ID in `ReUI.Options.Mods` if the mod has an `Options.lua`. The ReUI module version is separate from the integer `version` in the FAF manifest and from the minimum FAF build in `ReUI.Require`. Keep the field out of a native-only manifest.

- `ReUI.Require{ 'ReUI.X >= a.b.c', ..., version = <FAF build>, enabled = true }` at the top of `Main.lua`.
- Parses `major.minor.revision` and compares with `>=`, `<=`, `>`, `<`, `=`, `==`.
- Detects a module loaded twice (possible cycle), records errors, checks dependency status. A `Main` error marks the module failed; dependent `Main` code does not run. Mod-type dependencies are matched by UID among active mods.
- `Wrap` loads modules, runs callbacks before `CreateUI`, calls the original, runs callbacks after, disposes. Pre/post callbacks run through `pcall`.
- A feature disabled inside a loaded mod needs its own lifecycle: stop timers, unsubscribe, destroy UI and clear state. A loader requirement does not do that.

## Hooks

- `ReUI.Core.Hook(modulePath, field, function(previous) return replacement end)`.
- Accumulates hooks; before UI creation it reads the current member, passes it to the callback and writes back the returned replacement.
- **Registration after UI creation is prohibited.**
- No automatic conflict resolution and no hook removal. A chain works only if every participant calls the previous function and preserves its contract. Another mod can break the chain.
- Use for: engine functions (`/lua/ui/game/minimap.lua#ToggleMinimap`), mod module fields, painting brush subclassing (ReUI passes the previous value, which may be a class — subclass it with `Class(previousBrush){...}`).

## Options

Example `Options.lua` for the ReUI route; use the module ID from your own ReUI manifest.

```lua
ReUI.Options.Mods['ExampleOverlay'] = {
    enabled = ReUI.Options.OptionValue(false),
}
```

- `OptionValue(default)` — reactive value: `Get`, `Set`, `Save`, `Restore`, events `OnChanged`, `OnSaved`.
- `OnChanged` is an ordinary `Event`, not a `SafeEvent`: a throwing subscriber interrupts dispatch. Subscribers are responsible for their own cleanup.
- Values are stored under `UIModsOptions` with composite paths; older paths are migrated by reading `Prefs.GetFromCurrentProfile` and writing the new key.
- `OptionsWindow` saves on the Save button and restores on Cancel; a custom window must recreate live preview/cancel itself.
- `OptionControl` unsubscribes itself in `OnDestroy`; `Bind` calls the callback immediately once.

## Layout and controls

- `ReUI.UI` exports `Layoutable`, `BaseLayout`, `Layouter`, rounding variants. Controls extend Maui `Bitmap`/`Group`/`Text`/`Checkbox`; they are still game controls, not a new renderer.
- Layout is applied at creation and on explicit layout changes; there is no per-frame full-panel recalculation loop in the reviewed code.
- `FloorLayoutFor` / `RoundLayoutFor` are **shared instances** that store the current control. Do not retain a partial chain and do not use one instance across a yield.
- `DynamicScrollable.GetDataSize` traverses all data; `CalcVisible` walks from the start to the first visible row. Cost depends on list size and scroll position — relevant for thousands of rows, irrelevant for a settings container.
- An explicitly scaled layouter exposes `Scale` as a callable `LazyVar`. Use the sizing methods or verify `ScaleNumber` in your target version; do not multiply by `layout.Scale` directly.

## Frame work in ReUI

- `WorldView` wraps the game worldview class, calls `OnFrame` on enabled components, then the original. Frame updates are enabled for the main view.
- `Grid/Modules/AGridItem.lua` routes `OnFrame` to the active component and destroys components in `OnDestroy`.
- `Animation.Animator` enables frame updates on `Add` and disables them when the list empties; frames longer than 0.05 s are split into `ceil(delta/0.05)` substeps with no cap. Measure before blaming it.
- `Animator` itself is created in Animation’s `Main`, before the original `CreateUI`. That does not make the game UI parents available before creation.

## Unit service

`ReUI.Units.Units` fetches a list on `Get`, refreshes on `GameTick` with `updateCacheTicks = 10` and `updateAllTicks = 50`, collects through a hidden `ALLUNITS` selection, removes dead units, adds focus objects, and resets the weak table on army change. It requires `Selection`, which requires `Options`.

Risk: `HiddenSelect` does not protect state restoration from a throwing callback — the remaining restore steps are skipped. Wrap callbacks passed through it.

## LINQ

Lazy iterators, enumeration objects, sorting, and `ToArray` are available in the reviewed source. Measure the actual hot path before assuming the library chain or a plain loop is faster.

## Licensing

- The reviewed [FAF-UI-Mods repository](https://github.com/4z0t/FAF-UI-Mods) root notice was MIT, copyright 2022 4z0t. Check the notice at the revision you intend to use.
- `LINQ.lua` header says copyright 2025 4z0t, all rights reserved — a mismatch with the root MIT notice. Clarify scope before copying or forking; keeping the notice is mandatory where reuse is allowed.

## Practical cautions

- Upstream and installed ReUI versions can differ. Check the installed manifest and the relevant code or packaged bytecode for the target build; use a matching upstream revision when necessary.
- Standard ReUI Main also loads the QoL branch (Options, UI, LINQ). Enabling ReUI is never "only a small Core".
- ReUI does not provide runtime unload, hook priority, or a scheduler for spreading full scans across frames.
