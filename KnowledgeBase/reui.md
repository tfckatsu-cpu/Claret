# ReUI reference

> **Answers:** what ReUI provides, which versions were checked, how loader/hooks/options/layout behave, licensing. **Read when:** an API is assumed but unverified, a hook does not chain, an option does not save, layout calls behave oddly. **Next:** [stock lifecycle](engine.md#mod-loading-and-ui-lifecycle) or [entry points](architecture.md#mod-skeleton).

ReUI is optional. Loader, hook, options, scale and unit paths below were checked 2026-12-16 against [upstream `a9d9e2e6`](https://github.com/4z0t/FAF-UI-Mods/tree/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI) (Main 1.4.1, Core 1.7.0, Options 2.0.1). This does **not** establish the version installed in your session. Other notes compare the 2026-11-20 installation (Main 1.3.2, Core 1.7.0, Options 1.2.0, partly bytecode) with Main 1.4.0 / Options 2.0.0 sources.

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

- In `Main.lua` declare `Version`, then `ReUI.Require` with the components and minimum game build you actually need. Export `function Main(isReplay)` as a module global. A ReUI component version is not a package version.
- Distinguish **two returns**. [FAF `import`](luaplus.md#module-system) ignores the file's return value. The ReUI loader [reads the exported `Main`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Core/Modules/Loader.lua#L308-L331), calls it, then [copies fields from its return table](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Core/Modules/Loader.lua#L464-L482) onto the ReUI module.
- Parses `major.minor.revision` and compares with `>=`, `<=`, `>`, `<`, `=`, `==`.
- Check [the enabled UID](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Core/Modules/Loader.lua#L413-L431) against the resolved folder. A failed `Main` blocks dependent modules. For an optional component, [`ReUI.Get(name)`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Core/Modules/Loader.lua#L807-L827) can return no module, whereas indexing a missing member directly can throw. A module entry alone does not prove a successful start. Before normal loading, [`GetModule`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Core/Modules/Loader.lua#L545-L550) may return no module or a preloaded one without its runtime exports. [`ReUI.Exists`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Core/Modules/Loader.lua#L555-L587) can force `Main` for a loading module; an early probe can run it before normal dependency initialization and before the actual replay flag ([initial flag](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Core/Modules/Loader.lua#L220-L223), [Main](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Core/Modules/Loader.lua#L464-L482)). Use `Require` for necessary dependencies; read optional runtime exports after normal loading, for example in a registered pre-create callback. Check both provider orders and player/replay initialization.
- [`Wrap`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Core/Modules/Loader.lua#L256-L266) preloads modules. On UI creation it loads them, runs pre-create callbacks, calls the original, runs post-create callbacks and disposes loader state. Register hooks in `Main`; wait until the target parent exists to attach controls.
- A feature disabled inside a loaded mod needs its own lifecycle: stop timers, unsubscribe, destroy UI and clear state. A loader requirement does not do that.

## Hooks

- [`ReUI.Core.Hook`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Core/Core.lua#L15-L64) queues a factory. During pre-create it reads the **raw** field and calls the factory with `(previous, module)`. Its return value replaces that field. Verify the target field exists; a missing return can erase it.
- **Registration after UI creation is prohibited.**
- [Check the construction input provider](ui-code.md#construction-input-depends-on-the-active-provider) before wrapping a stock button handler.
- No automatic conflict resolution and no hook removal. A chain works only if every participant calls the previous function and preserves its contract. Another mod can break the chain.
- Use for: engine functions (`/lua/ui/game/minimap.lua#ToggleMinimap`), mod module fields, painting brush subclassing (ReUI passes the previous value, which may be a class — subclass it with `Class(previousBrush){...}`).

## Options

**Two entry points.** With Options 2.0.1, the [first lookup](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Options/Options.lua#L164-L226) of `ReUI.Options.Mods[modId]` can import the mod's `Options.lua`. Define the table at file scope using your manifest ID. The loader caches **that file’s** `Main` separately from the mod’s `Main.lua`. The menu runs cached callbacks only on first open. If a custom page is missing, verify that the lookup happened before then.

```lua
ReUI.Options.Mods['ExampleOverlay'] = {
    enabled = ReUI.Options.OptionValue(false),
}

-- Options.lua: no extra ReUI Options page in this example.
function Main(isReplay) end
```

- [Creating an option](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Options/Options.lua#L46-L96) checks `UIModsOptions`. If the path is missing it can write a migrated or default value. Do not assume first access is read-only.
- [`ReactiveOption`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Options/Modules/ReactiveOption.lua#L73-L114): `Set` updates the value and fires `OnChanged`. `Restore` reverts an unsaved change. `Save` writes through the option reference and fires `OnSaved`. Treat subscribers as part of the call path: keep them safe and unregister them on cleanup.
- `OnChanged` uses a regular [event](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Core/Events.lua#L109-L158), not a protected dispatch. A throwing subscriber can interrupt later listeners. `Bind(callback)` subscribes **and calls back immediately**. Keep the callback for `option.OnChanged:Remove(callback)`. Removal during dispatch does not cancel a callback already in that iteration’s list.
- [The stock ReUI window](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Options/Modules/OptionsWindow.lua#L143-L156) distinguishes Save from Cancel and handles the disk flush separately. A custom window must own its preview, cancel, save and failure paths. Verify after restart.

## Layout and controls

- `ReUI.UI` exports `Layoutable`, `BaseLayout`, `Layouter`, rounding variants. Controls extend Maui `Bitmap`/`Group`/`Text`/`Checkbox`; they are still game controls, not a new renderer.
- Layout is applied at creation and on explicit layout changes; there is no per-frame full-panel recalculation loop in the reviewed code.
- [`FloorLayoutFor` and `RoundLayoutFor`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/UI/Modules/Layouter.lua#L838-L842) are **shared instances** that store the current control. Do not retain a partial chain and do not use one instance across a yield.
- [`DynamicScrollable.GetDataSize`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/UI/Views/Modules/DynamicScrollable.lua#L26-L56) traverses all data; `CalcVisible` walks from the start to the first visible row. Test long lists near the bottom as well as the top.
- [UI 1.5.0 `Layouter`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/UI/Modules/Layouter.lua#L15-L91) uses a number by default and a callable `LazyVar` for explicit scale. Use `layout:ScaleNumber(value)` or the sizing methods; do not multiply by `layout.Scale` directly.

## Frame work in ReUI

- [`ReUI.WorldView`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/WorldView/WorldView.lua#L29-L71) enables frame updates on the main view. It calls `OnFrame` on enabled components, then the original.
- [`UI/Views/Grid/Modules/AGridItem.lua`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/UI/Views/Grid/Modules/AGridItem.lua#L78-L89) routes `OnFrame` to the active component and destroys components in `OnDestroy`.
- [`ReUI.UI.Animation` 1.1.0](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/UI/Animation/Animation.lua#L49-L115) runs frames longer than 0.05 s in `ceil(delta / 0.05)` steps. Its global animator starts updates on `Add` and stops when empty.
- One animation per control per animator. Replacing it overwrites the previous entry without calling its `OnFinish`. Destruction also skips that callback. Keep essential cleanup in the control’s teardown, not only in `OnFinish`.

## Unit service

[Units 1.1.0](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Units/Units.lua#L106-L140) exports `ReUI.Units.Get()`. It returns a weak table **keyed by entity ID**, not a dense selection array. Refresh is demand-driven: `Get` checks elapsed game ticks. The cache update threshold is 10 ticks; a full hidden `ALLUNITS` scan requires **more than** 50 ticks since reset. Changing focus army resets the table. Don't assume every call triggers a new scan.

[`ReUI.Units.HiddenSelect`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Units/Units.lua#L27-L35) calls its callback without protection. A throw can skip selection and command-mode restoration. Keep errors inside the callback; catching only outside the helper is too late. Do not confuse this with [stock `selection.Hidden`](engine.md#selection).

## LINQ

Lazy iterators, enumeration objects, sorting, and `ToArray` are available in the reviewed source. Measure the actual hot path before assuming the library chain or a plain loop is faster.

## Licensing

- The reviewed [repository notice](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/LICENSE) was MIT, copyright 2022 4z0t. Check the notice at the revision you intend to use.
- [`LINQ.lua`](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/LINQ.lua#L18-L19) says copyright 2025 4z0t, all rights reserved — a mismatch with the root MIT notice. Clarify scope before copying or forking; keeping the notice is mandatory where reuse is allowed.

## Practical cautions

- Upstream and installed ReUI versions can differ. Check the installed manifest and the relevant code or packaged bytecode for the target build; use a matching upstream revision when necessary.
- [Main 1.4.1](https://github.com/4z0t/FAF-UI-Mods/blob/a9d9e2e6ce1dcd96a5cec11fc5eb1f1cea0f781b/mods/ReUI/Main.lua#L1-L8) also requires `ReUI.UI.QoL`. Verify the dependency chain instead of assuming only Core will load.
- ReUI does not provide runtime unload, hook priority, or a scheduler for spreading full scans across frames.
