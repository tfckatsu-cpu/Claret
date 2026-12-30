# Claret menu, settings, and keybind rules

For appearance see [visual rules](ui-style.md); for input and lifecycle see [implementation](ui-rules.md). Examples below use the working builds checked 2026-12-12. Verify the target Core README and `modules/Menu.lua` before changing the contract.

## Shell and registration

- All settings live in **F10 → Claret**. Extensions check `HasCapability('module_registry_v1')` before using `APIv1.RegisterModule`. Existing `RegisterSettingsSection` calls remain supported. Do not use `Builder.AddOptions` tabs.
- Core 0.10.44: `RegisterModule` adds navigation, not a feature. Check `GetModuleState` and `GetFeatureState` independently. `ModuleRegistry:Title` uses v1 localization for extensions, but `Menu.lua` resolves simple row keys through legacy `Localization.Text`. See [API diagnostics](reference/architecture.md#diagnose-a-missing-feature) and [localization](reference/architecture.md#localization).
- The menu is a launcher panel plus a separate settings panel. Geometry and scale are in `Context/ui-style.md` and `Theme.Metrics`. The Hotbuild keyboard fits its controls and dialogs. Claret UI fits its navigation and selected settings.
- Do not dim the map or intercept mouse input outside the menu panels. Close the menu via a button or Escape, with draft protection.
- Keep the live Spending header and rows, box selection, assist double-click and hovered assist group shortcut usable outside the panels. `IsMenuOpen()` reports visibility. Use `IsKeyCaptureActive()` to suspend these actions while recording a binding. Preserve native input checks, panel locks and pass-through settings.

## Welcome window

- The welcome window appears until the user enables “Do not show again”. Core saves the choice in a ReUI option. Clear “Hide welcome on startup” in F10 → Claret to restore it. The window does not take keyboard focus or dim the map; its transparent outer area closes it on `ButtonPress` and passes the event to the parent. Escape uses the FAF handler stack. Always show Nunito setup, even with both files installed. Keep Game.prefs recovery separate, optional and explicit about which settings it resets.
- Since Core 0.10.40 the welcome window uses a screen-fitted rounded panel. The header pairs the Claret wordmark and welcome text with a DPG card containing GitHub and Discord buttons. A single row shows the menu shortcut and language selector. Setup cards sit above a footer with the shared dismissal switch and Close button.
- The welcome link buttons use FAF's confirmed `OpenURL` dialog with the welcome window as its parent and follow the game's HTTP opener convention. A right-click copies the HTTPS address to the clipboard.

## Official modules and extensions

- The launcher contains Core and registered modules only; Core owns the official module order (Hotbuild, UI, QoL, Cinema, Hardcore). The separately divided extension group follows, sorted by localized title and stable ID. The official order does not create placeholders. Legacy `RegisterSettingsSection` registrations remain functional as extensions, including older official mod builds. See the Core README for API v1 and the internal-integration trust boundary.

## QoL

- `claret.qol` requests a fitted panel after the host is shown. Keep its feature and localization IDs stable. See the target QoL README for the instant assist race, queue effects of mixed-engineer assist (default off), Ctrl-Move and startup placement. Disabling the FPS limit resets the clamp to zero, including other mods' writes.
- QoL groups the existing settings under General. Smart Selection nests factory and engineer exemptions under the assist filter. When an exemption is on, that category is exempt from the filter. **Show assist** is another branch: it gates the shared 50–200% live size slider and independent target/helper switches. The slider saves on release or track click. Disabled children retain their saved values.
- Only **Engineers** and **Factories** share the Shift chord picker. Each can use `none` or a combination not assigned to the other. The old land, air and naval options remain in the profile but no longer filter or reserve chords. Do not rewrite saved choices on mount or register these modifiers as binds. Core runs these filters with or without Hotbuild. See [Hotbuild selection rules](hotbuild-rules.md#selection-lock-and-qol).
- **Box selection method** (`selectionBoxMethod`) offers Standard (`off`), Mouse wheel and Direction. **Prioritize land units** (`selectionBoxLandFirst`) applies to Standard, the wheel's center, rightward drags and requests for a missing type. Off keeps all types together. On selects land units, otherwise ships, otherwise aircraft.
- New profiles start with Standard and priority off. The `legacy` default inherits priority from `priority`, `wheel` or `direction`; display the old `priority` method as Standard. Preserve the inherited value on the first method change. Save both settings together and roll both back on failure.
- **Mouse wheel** starts each box at the center. Scroll up one step for aircraft or down one step for ships. Further input at either end is consumed without wrapping or accumulating extra steps. One step back returns to the center. Only this method consumes zoom input, after a drag of at least 12 screen pixels on either axis. Show the 32-unit cursor badge after the first scroll and hide it on release.
- **Direction** uses **Right to left** (`selectionBoxLeft`) to prioritize Aircraft (`air`, default) or Ships (`naval`) on leftward drags. Disable this picker for other methods and keep its saved value.
- QoL `SelectionMethodCards.lua` opens non-interactive help above the cards after a short hover. Match the footage, captions and wheel badges to both settings. With priority off, all three methods use `box-all-demo.png`. With priority on, Standard and Mouse wheel use the wheel recording. Direction uses the aircraft recording or the land and ship passes from the wheel recording, skipping the wheel badge. Load the 2048×2048 atlas on hover and change the visible tile with `SetUV`. Missing footage falls back to text. Close the preview on exit and before hiding the page.
- QoL mounts only the active detail page. On navigation or collapse, destroy the outgoing subtree and its subscriptions instead of hiding it; in FAF, hidden descendants have remained visible. A cleared validation warning is also destroyed, not hidden.

## Launcher, drafts and closing

- On first open show the launcher. Settings close returns to the launcher; launcher close closes everything. Remember the open module by ID within the match. A missing remembered ID falls back to the launcher; late registrations update it without recreating the editor. Module presence is independent of feature switches, so users can re-enable disabled features. Headers allow independent dragging; retain positions within the match.
- Before closing or switching, call `CanLeave(intent, continuation)` if present. A cancellation must preserve the editor and draft. Use the existing Escape stack.
- Launcher title lookup and native width measurement are best-effort: on invalid titles or measurement errors the shell uses the registered title/ID and a bounded UTF-8-safe abbreviation; when shortened, the full title appears in a tooltip. Core 0.10.41 build 20261128-75 failed to open in FAF3841 at `GetStringAdvance` with “string expected but got nil”; the exact source of the error is not established.
- Build 20261128-76 opened but showed selected `?` rows with no module ID in FAF3841. The launcher now builds a fresh, counted snapshot from valid unique registry entries and logs rejected records; this is containment, not a confirmed explanation of the malformed rows. On 2026-11-28 the user reported that the updated menu works well in FAF; individual scenarios were not reported separately. Local tests also cover selection, scrolling and localized order changes, including during close.
- Separate windows connect through actions; respect `RequestClose()`/`OnDestroy` and restore focus.
- A shell-initiated transition first requests an action window to close. It continues immediately only when that request synchronously destroys the child and returns successfully. If the child confirms asynchronously, the shell stays open and the user repeats the intended transition after the child closes; no stale transition is replayed. A missing or failing `RequestClose` leaves a live child in place. Forced session teardown destroys the action child before popping the shell Escape handler.
- Simple settings save immediately through the existing OptionValue and profile; there is no “Apply” button.

## Hardcore

- Read saved preferences and the starting player roster when a match opens. Switches apply and save immediately, and are editable only if one human player started the match. AI and observers do not count as players. See the working `ClaretHardcore/README.md` and `modules/Session.lua`.

## Scale, focus and key capture

- Core's settings size offers 100%, 125%, and 150%. The original fitted size is 125%. The launcher and its settings sections use the saved value on reopen and fit the available screen. The option is local to the settings shell and its embedded pages.
- Launcher and section panels never capture keyboard focus: game hotkeys remain available. They do not handle Tab/Shift+Tab or Enter/Space navigation. FAF’s Escape stack closes the menu, with nested dialogs and active key capture handled first.
- Key-assignment capture temporarily takes keyboard focus and releases it on save, cancellation, or teardown. Text fields take focus only while focused. The Hotbuild keyboard reads physical Ctrl, Shift, and Alt while the page is visible, including when the pointer is over the map, without keyboard focus or consuming game input; on-screen modifier controls remain available.
- The menu uses the stable ID `ClaretCore_OpenMenu` in the Claret category. Core assigns Ctrl-Alt-C automatically once, only if free. [Hotbuild import](hotbuild-rules.md#keyboard-grid-and-localization) leaves the menu shortcut alone.
- The [FAF key maps](tech-findings.md#profiles-and-key-maps) own the assignment. Change or remove it via the menu; no second OptionValue.
- Keyboard capture is temporary; reject conflicts with other binds; never reset the global key map.

## Hotbuild

- Pages: Keyboard, Hotbuild, Multifunction. No repeat page, gear or enable switch. Assign **Build** and **Actions** on Keyboard only. See [paired keys](hotbuild-rules.md#paired-keys-and-continuations) for conflicts and legacy data.

## Cinema

- Cinema opens directly on the Hotbuild-style keyboard with optional NumPad and searchable commands. The compact **Drawer button** window follows the top right of the keyboard shell. When space is tight, it moves below, above or beside the expanded NumPad. Hide it while the command picker is open.
- Reuse ordinary keys inside Cinema; the Claret menu stays reserved. Turn Cinema off to rebind the shared switch. Temporary MAUI capture uses the shell Escape handler. Updating saved Ctrl+W/E and copy/paste defaults is explicit. The old Ctrl+E clear shortcut moves to Alt+E only when both keys are available for the new pair. Never overwrite another assignment.
- **Drawer button** retains side, lock, and 50–200% size settings. **Highlight** repeats the seven-second, click-through strip marker. On startup, show it once per profile and save `ClaretCinemaDockHintSeen` separately from the strip settings only after the drawer accepts the request. Clear the marker on strip press, camera motion or Cinema HUD hide.
- The narrow strip opens **Home** first. Folding does not stop playback. **Flight** snapshots A–P. Continuous playback eases over the whole route. Step mode waits without a frame loop before each leg and retains HUD ownership across waits. Ctrl+Caps Lock cancels playback and resets the camera and Cinema effects without exiting or clearing the route. See the target README for defaults.
- **Caster** has its own command category and keyboard accent. In a replay or as an observer, Alt+V arms or stops the player presentation. Finishing or stopping the presentation restores the previous layout. Retired experimental camera shortcuts stay inert in saved profiles and do not reserve keys.
- **Camera zoom** is available in replays and as an observer, independently of Cinema shortcuts. Vanilla, Standard (default), and Smooth use 100%, 80%, and 50% of both native [log-space zoom slew](https://github.com/Draiget/faf-re/blob/39b95aafda6b4f50597be1569a8de1fea5685162/src/moho/render/camera/CameraImpl.cpp#L1684-L1734) [rates](https://github.com/Draiget/faf-re/blob/39b95aafda6b4f50597be1569a8de1fea5685162/src/moho/misc/RuntimeTuningGlobals.cpp#L115-L120), respectively. Both variable names were checked in the installed executable on 2026-12-20. Exiting the UI restores stock rates without changing the profile preference; arbitrary console overrides cannot be read back. The mode also selects easing for point flights; saved routes and Caster flights keep their separate wheel handling.
- **Flight to cursor** uses the world-view tap handler for `MiddleMouse` and the Cinema keymap for other chords. Installed FAF 3841 (`f643861f`) lists `MiddleMouse` as key code `04` in `lua/keymap/keyNames.lua:8`, checked 2026-12-21. Keep the tap out of the native map so a held button reaches FAF for camera panning.
- Installed FAF 3841 (`f643861f`, 2026-12-16): `lua/keymap/defaultKeyMap.lua:188` and `hotbuildKeyMap.lua:35` assign F9 to log or network stats. Try F9 then Alt+9 before the legacy fallbacks. `lua/keymap/keyNames.lua:19,150,152` defines CapsLock, Equals and Minus. `lua/ui/game/gamemain.lua:878–923` toggles even on `HideGameUI('on')` if already hidden; check `gameUIHidden` first. Restore `strat_icons_always_on` from `lua/options/options.lua:1045–1051`. Verify actual rendering in FAF.
- For visual debug shortcuts check Cinema `modules/NativeActions.lua` for the allowlist and session restrictions. In the 2026-11-27 FAF archive check, `lua/keymap/keymapper.lua:194–217` merged `debugKeyActions.lua` into `GetKeyActions()` without enabling debug. Finding a definition does not prove the engine accepts it. The reviewed `debugKeyActions.lua` lists FPS and network stats at 40–45, frame stats and wireframe at 148–153, skeletons and bone names at 176–181 and collision at 208–209.

## Embedded sections

- Use the target Core's `Theme.Metrics`. Panel drag header width-72 × 72; binding name field 656×36; picker search 300×36.
- Dragging a panel shifts its depth by ±1000. Every overlay, dialog and tooltip must use live depth closures (see ui-rules.md), never a frozen number.
- `inline(parent, layout)` must return an editor. `Menu.lua` calls `editor.CanLeave(intent, continuation)` and `editor.OnLanguageChanged()` without `self`, but `editor:AfterParentShow()` and `editor:OnResize(w, h)` with it. See [callback contracts](reference/menu.md#sections).
- Build remembered pages in the first `AfterParentShow`, never inside `inline`: creating a hidden embedded editor can leave size-only MAUI controls with a circular Left/Top chain. Do not use the unused `accessory` hook.

## Master-detail sections (0.10.18, 2026-11-19)

- `layout.setWidth(innerWidth)` takes the inline content width. Core adds 48 logical units for the panel insets. Both width and height changes go through `SetPanelSize` so the shell, close button, drag header and scroll viewport follow the resize.
- Core calls the optional `editor:OnResize(innerWidth, innerHeight)` for an installed editor when it resizes the panel. An editor can also anchor its controls directly to the host bounds. Use `AfterParentShow` to request the initial size once the host is shown.
- Core 0.10.19 adds `layout.setSize(innerWidth, innerHeight)` for an inline-only page. Core adds 48 units horizontally and 124 vertically, and resizes the inline host with the panel.
- Core 0.10.20 added an optional third argument to `layout.setSize`: `{split = x, left = leftHeight, right = rightHeight}`. Use named fields. The split is relative to the inline content origin. The two heights set where each body ends under the common header. The empty portion of the bounding rectangle passes pointer input through to the game.
- Claret UI 0.2.7 uses a 224-unit navigation column and a 384-unit detail column separated by 16 units. Each column ends below its content. Each setting declares its control height. Clicking the selected group again collapses the detail column.
- Claret UI keeps every feature visible in the main navigation under four non-interactive, localized headings: Panels, Map, Indicators, and Communication. Mex, Upgrades, Engineers, and Idle units each open directly under Indicators; ACU Health remains under Panels.
- Claret UI pages other than **Markers** own a click-through thumbnail. It follows the menu and moves below the settings, above them or to the left when the right side is too narrow. The sample reads local options and uses illustrative data even when a feature is off. ACU Health and InfoShare share dimensions and captions with their live panels. All Rings shows one scenario on hover or change, with the matching shortcut, center and range color. Only the moving rally highlight needs frame updates. Hiding or leaving the page stops the animation. No separate preview button is required.
- **Communication → InfoShare → Work list** offers **Compact style** for the list only. The classic list remains the default. Changing style preserves the filters, size, transparency and saved position. The example follows the switch even with both displays off. Map captions always omit player names and retain the work name for commander and HQ upgrades.
- **Indicators → Markers** uses the slider rows as selectors for the position editor. The assist stars are independently selectable but share one size when a compatible QoL exports it. Resizing previews both the thumbnails and the diagram without moving marker centres. Reset applies only to the selected position. A registered marker from an older provider without a size option gets a position selector only.
- Core 0.10.21 draws each expanded column with the shared rounded frame and shadow. Decorative controls pass pointer input through.
