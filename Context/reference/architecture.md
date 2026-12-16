# Claret architecture and extension contracts

> Claret-specific reference. Verify version-sensitive details in the selected tree and follow the current maintainer owner page.

> **Answers:** which mod owns what, how to register a feature/section, scope cleanup, cross-mod APIs, working skeletons. **Read when:** adding a mod, feature, option or section; deciding where code belongs; cleaning up on disable. **Next:** [UI rules](../ui-rules.md) for patterns; `menu.md` for the shell; `testing.md` to prove it.

## Mod split

Claret case study, 2026-12-12. Verify exact UIDs in the target `mod_info.lua` and minimum versions in `Main.lua`. Never copy a release UID from an example.

| Mod | Role |
|---|---|
| Core | Shared lifecycle, menu, theme, localization, diagnostics and selection feed |
| UI | Game overlays, selection HUD, notifications, InfoShare and indicators |
| Hotbuild | Construction presets, multifunction actions and keyboard pairs |
| QoL | Assist, selection policies and Ctrl-Move |
| Cinema | Camera routes and independent shortcuts |
| Hardcore | Challenge settings and construction limits |

Core depends on ReUI, never on a feature mod. Feature mods depend on Core and their ReUI components. Optional integrations must tolerate an absent provider. Only registered modules appear in the launcher.

Claret checks that `Version` in `Main.lua`, the `ReUI` value in `mod_info.lua`, and the README heading agree. Where used, `BuildStamp` identifies a particular local build in logs.

## Session flow

1. `Options.lua` registers `ReUI.Options.Mods['<Mod>']` values (defaults only, no UI).
2. `Main.lua` declares `ReUI.Require{...}`, defines `Main(isReplay)`.
3. `Main` imports modules, registers localization tables, installs hooks, registers features and settings sections.
4. Core initialises the keybind and registers the F10 entry inside `ReUI.Core.OnPreCreateUI`, so both exist when the interface appears; the menu object itself is created earlier.
5. In `OnPostCreateUI`, Core creates the registry, binds pending features and starts the menu key listener. Only **then** does it mark the UI ready. A feature's initial `start(scope)` can run before services such as `AppendTransportCargo` accept requests.

The contracts below were checked on 2026-12-12 against Core 0.10.44 (`20261212-1`), `Main.lua`, `modules/{Registry,Lifecycle,Menu,ModuleRegistry,PublicLocalization}.lua` and the `core-smoke` fixture. `core` means `ReUI.ClaretCore`; `api` means `core.APIv1` after the [capability check](#new-leaf-mod).

## Feature registration

```lua
local featureOk, featureError = api.RegisterFeature('example.overlay', function(scope)
    service:Start(scope)
end, options.enabled)
if not featureOk then error(featureError) end
```

- Use a unique feature ID. The v1 entry point reserves `claret.*`, `hotbuild`, `claretui` and `probe`. A menu module and a feature have **separate registries** and may share an ID. Registering one does not create the other.
- `start(scope)` runs after UI creation when the feature is enabled.
- A feature option needs `Get` and `OnChanged:Add/Remove`. Core subscribes, applies the current value and unsubscribes at teardown. A menu switch also needs `Set` and `Save`.
- Registration before UI creation is deferred; after UI creation it applies immediately.
- Resources created in `start` must be registered on `scope`.
- `true` from registration means **accepted**, not necessarily running. A binding failure unregisters the ID. A failed start cleans the scope and leaves a registered feature in `error`.

### Diagnose a missing feature

| Observation | Check next |
|---|---|
| `api.GetModuleState(id)` returns `nil` | Inspect the result of `RegisterModule`. A successful lookup returns `{id, title, group}`, not a run state. |
| `api.GetFeatureState(id)` returns `'unavailable'` | The registry does not exist yet or has been torn down. Check the Core startup log for `ready; replay=` or `UI initialization failed`. |
| `nil, message` | Unknown feature ID with a live registry. Check spelling and `feature registration failed` in the log. The older `core.GetFeatureState` can raise for an unknown ID. |
| `'disabled'` | Check `option:Get()` and whether the same option object drives the switch and feature. |
| `'error', message` | Look for `start failed` or `feature failed`. Check cleanup, then disable and re-enable to test a fresh scope. |
| `'running'` but an overlay is absent | Inspect the component's own enablement and lifecycle. A parent can stay active after one component fails. |

Use the canonical ID, e.g. `claret.ui`, when diagnosing an official feature. The short alias `claretui` can name a different legacy registration. `disposed` is a controller state; after normal session teardown the public lookup reports `unavailable`.

## Scope lifecycle

`scope` is created fresh per start; callbacks from older runs cannot leak in.

| Method | Purpose |
|---|---|
| `scope:Own(control)` | destroy the control on cleanup; returns it |
| `scope:Defer(callback)` | run `callback` on cleanup (reverse order) |
| `scope:Bind(event, callback)` | `event:Add` a guarded handler and `event:Remove` it on cleanup |
| `scope:Guard(callback)` | forward only `(sender, value)` and discard the return value; ignore calls after cleanup |
| `scope:Every(control, interval, callback)` | replace `OnFrame` on an exclusively owned control; positive interval in seconds, no catch-up after a long frame; stop updates on cleanup |

Rules:
- Register cleanup as soon as a resource is acquired. Core closes the scope before running cleanups in reverse order. A failing cleanup is reported and the rest still run.
- Do not wrap a return-sensitive input handler or a four-argument selection callback directly in `Guard` or `Bind`. The caller would lose the result or the last two arguments. Preserve the full contract at the boundary.
- `Every` exists for throttled work, not polling. Prefer events (`OnChanged`, selection feed, key press, open).
- A failing guarded callback closes its owning scope. Give independent components separate lifecycles when a single failure should not disable sibling overlays. Claret UI 0.2.139 uses this pattern (`Tests/claret-ui-isolation.lua`, 2026-12-12).

## Settings section contract

For a new extension, use `api.RegisterModule`. `RegisterSettingsSection` follows the legacy path. The following fragment assumes `api`, the localized title and `UiSection.Create` are already available.

```lua
local ok, err = api.RegisterModule {
    id = 'example.overlay',
    title = 'Example overlay',
    titleKey = 'example_overlay.title',
    inline = function(parent, layout) return UiSection.Create(parent, layout, options) end,
}
if not ok then WARN(tostring(err)) end
```

- `id` and `title` must be nonempty strings, even with `titleKey`. Duplicate IDs, `core`, `claret.*` and extension ordering fields (`priority`, `order`, `rank`) are rejected.
- `toggles`, `selectors` and `actions` are dense lists. Each selector value needs an `id`; an action needs `open`. Use `inline` for a custom editor. See [editor callbacks and geometry](menu.md#sections).
- `api.ListModules()` returns snapshots. Core orders itself first, then official modules, then extensions by folded display title and ID. `api.SubscribeModules(owner, callback)` replaces the previous callback for that owner. Read the initial list yourself, read it again on notification and call `api.UnsubscribeModules(owner)` on cleanup.

## Localization

```lua
local ok, err = api.Localization.Register('example_overlay', {
    en = { title = 'Example overlay' },
    ru = { title = 'Пример оверлея' },
})
if not ok then error(err) end
local title = api.Localization.Text('example_overlay.title')
```

- Register the namespace once. Use a lowercase letter followed by lowercase letters, digits, `_` or `-`. Built-in names such as `core` and `claretui` are reserved. Pass **unprefixed** keys to v1; it copies the strings and adds the namespace. Never register the same table twice as you combine examples.
- `api.Localization.Text` tries the active language, then English, then `nil`. It does not format arguments. Keep EN/RU keys in sync yourself: the API requires both tables but does not check parity.
- The legacy `core.Localization` stores full keys as supplied and returns the key itself when missing. Its dictionary is separate. A v1 module's `titleKey` uses v1 strings; built-in toggle and selector `labelKey` lookups still use the legacy dictionary. For custom localized content use an inline editor and refresh it on language change.
- On first use Core resolves an unset or `auto` preference from the game language and tries to save `en` or `ru`. Thereafter the saved choice wins. Changing the Claret preference takes effect after a one-frame defer.
- Game names come from blueprints/`LOC`, never from Claret tables. Never `rawget(_G, 'ReUI')`.
- Logs stay English.

## Cross-mod services in Core

Use `core = ReUI.ClaretCore` to check availability, then `api = core.APIv1`. Call these functions with **dots** and [scope methods](#scope-lifecycle) with **colons**. The signatures use the parameter names from the source so changes in argument order are visible.

### Extension API v1

`api.Version` is `1`. For an optional integration, check the capability you need: `module_registry_v1`, `settings_sections`, `features`, `localization_v1`, `theme_tokens` or `module_events`. The [minimal extension](#new-leaf-mod) checks two before it registers anything.

| Call | Result or action |
|---|---|
| `api.HasCapability(name)` | Boolean. Unknown names return `false`. |
| `api.RegisterFeature(id, start, option)` | `true` when accepted, otherwise `false, message`. Check the run state separately. |
| `api.GetFeatureState(id)` | State and optional diagnostic. See [missing features](#diagnose-a-missing-feature) for the distinction between `nil` and `unavailable`. |
| `api.RegisterModule(definition)` | Register a launcher page. Returns `true` or `false, message`. |
| `api.RegisterSettingsSection(definition)` | Legacy section registration. Use `RegisterModule` for new extensions. |
| `api.GetModuleState(id)` | Fresh `{id, title, group}` snapshot or `nil`. |
| `api.ListModules()` | Fresh snapshots in launcher order. Use the ID, not a row number, to remember a choice. |
| `api.SubscribeModules(owner, callback)` | Boolean. Replaces that owner's listener. The callback receives **no arguments**. |
| `api.UnsubscribeModules(owner)` | Remove that owner's module listener. |
| `api.Localization.Register(namespace, tables)` | Register relative EN/RU keys once. Returns `true` or `false, message`. |
| `api.Localization.Text(key)` | Look up a qualified key. Returns a translated string, English fallback or `nil`. |
| `api.Localization.GetLanguage()` | Active Claret language code. |
| `api.Localization.Subscribe(owner, callback)` | Boolean. Replaces that owner's language listener. The callback receives the new language code. |
| `api.Localization.Unsubscribe(owner)` | Remove that owner's language listener. |
| `api.GetTheme()` | Fresh copies of scalar `Colors`, `Metrics` and `Fonts`. `RoundedPanel` and `SettingsSwitch` are internal helpers in `modules/Theme.lua`. |
| `api.IsMenuOpen()` | Whether the Claret window is open. |
| `api.IsKeyCaptureActive()` | Whether the editor is capturing a shortcut. Check before handling a key. |

### Core entry points

These are direct functions on `core`. The last three have no v1 counterpart. Conditional integrations and the separate [legacy dictionary](#localization) are outside this list.

| Call | When to use it |
|---|---|
| `core.GetAPIVersion()` | Read the API generation, not the mod version. |
| `core.HasCapability(name)` | Check before looking up `APIv1` on older Core builds. |
| `core.RegisterModule(definition)` | Same module registration as v1. |
| `core.RegisterSettingsSection(definition)` | Register an older settings section. |
| `core.RegisterFeature(id, start, option)` | Legacy path accepts historical short IDs that v1 reserves. |
| `core.GetFeatureState(id)` | Legacy lookup can raise on an unknown ID. Prefer v1 for diagnostics. |
| `core.IsMenuOpen()` | Check menu visibility without a v1 reference. |
| `core.IsKeyCaptureActive()` | Check shortcut capture without a v1 reference. |
| `core.UseSelectionHud(scope, refresh)` | Claim the exclusive HUD, refresh immediately and on selection changes, release on scope cleanup. |
| `core.AppendTransportCargo(selection)` | Stage a passenger for selective unload. Check the first result for success; the direct path need not return a unit or index. |
| `core.CreateStrategicRing(includeVision)` | `true` draws only a structure's vision range. `false` selects other supported ranges. Returns `false, message` if none match (`modules/StrategicRings.lua`). |

## Data ownership

- Core: `ClaretCore` option keys (ReUI Options), Core menu keybind action `ClaretCore_OpenMenu`.
- Hotbuild owns its [saved pairs and presets](hotbuild.md#data-model). The actual key assignment can change independently in FAF.
- Claret UI: `ClaretUI` option keys only (state, no key bindings of its own except action ids it registers).
- Nobody writes another mod's keys. Nobody rewrites `UserKeyMap` wholesale.

## Recipes

### New leaf mod

This minimal Claret extension logs when its switch starts and stops a feature. Start with the [native manifest skeleton](../../KnowledgeBase/engine.md#mod-loading-and-ui-lifecycle), add `ReUI = 'ExampleOverlay=0.1.0'` as described in the [ReUI loader reference](../../KnowledgeBase/reui.md#loader), then use the matching [Options.lua](../../KnowledgeBase/reui.md#options). The single fixed label is for this diagnostic example; use the [localization contract](#localization) for a translated page.

```lua
-- Main.lua
Version = '0.1.0'
ReUI.Require { 'ClaretCore >= 0.10.44', 'ReUI.Options >= 1.2.0', enabled = true, version = 3816 }

function Main(isReplay)
    local core = ReUI.ClaretCore
    local has = rawget(core, 'HasCapability')
    if type(has) ~= 'function' or not has('module_registry_v1') or not has('features') then
        WARN('[ExampleOverlay] Claret API v1 is unavailable')
        return
    end
    local api = core.APIv1
    local enabled = ReUI.Options.Mods['ExampleOverlay'].enabled
    local id = 'example.overlay'
    local ok, err = api.RegisterModule {
        id = id, title = 'Example overlay',
        toggles = {{label = 'Log feature activity', option = enabled}},
    }
    if not ok then error(err) end
    ok, err = api.RegisterFeature(id, function(scope)
        scope:Defer(function() LOG('[ExampleOverlay] stopped') end)
        LOG('[ExampleOverlay] started; replay=' .. tostring(isReplay))
    end, enabled)
    if not ok then error(err) end
end
```

With the default off, the menu entry exists but the feature is disabled. Switching on → off → on should log two starts and one stop before session teardown. In the Claret repository, `Tests/fixtures/ClaretExampleExtension/Main.lua` shows a separate localized inline page.

### Keep a module list current

Call this helper from `start(scope)` with a function that redraws your list. Neither subscription delivers an initial snapshot. Use a distinct owner per list and attach cleanup immediately, so even a failed second subscription releases the first.

Module registration refreshes the launcher before notifying listeners. Language listeners run in no guaranteed order, so wait one frame for the menu to sort translated titles. Guard the **delayed** redraw too: the feature may have stopped in that frame.

```lua
local function WatchModules(api, scope, render)
    local owner = {}
    local refresh = scope:Guard(function()
        render(api.ListModules(), api.Localization.GetLanguage())
    end)
    assert(api.SubscribeModules(owner, refresh), 'module subscription failed')
    scope:Defer(function() api.UnsubscribeModules(owner) end)
    local function languageChanged()
        ForkThread(function()
            WaitFrames(1)
            refresh()
        end)
    end
    assert(api.Localization.Subscribe(owner, languageChanged), 'language subscription failed')
    scope:Defer(function() api.Localization.Unsubscribe(owner) end)
    refresh()
end
```

### Hooking an engine function

```lua
ReUI.Core.Hook('/lua/ui/game/minimap.lua', 'ToggleMinimap', function(original)
    return function()
        if import('/lua/ui/game/gamemain.lua').gameUIHidden then return original() end
        local result = original()
        minimap:ManualToggle()
        return result
    end
end)
```

### Reading a saved option safely

```lua
local ok, value = pcall(function() return options.selectionPosition:Get() end)
if not ok or type(value) ~= 'table' then value = {} end
```

## Adding a feature: checklist

1. Check the target project's rules and identify the owning module.
2. Option added to `Options.lua` with a safe default; no UI before the interface exists.
3. Feature registered with a stable id; all controls, events and timers on `scope`.
4. Strings registered in `en` and `ru`; numbers from `Theme.Metrics`.
5. Test added or extended (`testing.md`), full run green.
6. Version identity bumped (`release.md`).
7. Record the in-game check and follow the project's release and approval rules.
