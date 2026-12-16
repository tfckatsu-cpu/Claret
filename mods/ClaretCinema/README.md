# Claret Cinema 0.1.17

Claret Cinema is a UI-only mod for footage capture. It requires Claret Core and ReUI, not Claret Hotbuild.

Click the thin strip at the screen edge to open or fold the shooting drawer. In **F10 → Claret → Cinema → Drawer button**, choose the edge, lock the position, or resize the strip without resizing the drawer. Unlock it to drag it vertically. These settings are saved in the profile; the position is locked by default.

| Tab | Controls |
|---|---|
| Home | FOV, pitch, shadows, flight HUD, selection boxes, decal distance, camera reset and visual defaults. |
| Flight | Edit up to 16 points, choose continuous or step-by-step flight, adjust timing and easing, preview or play. |
| Pan | Optional saved start, X/Z speed and timed movement. |
| Spin | Optional saved start, rotation/zoom rates, a five-second preview or continuous spin. |

Completed previews return to the previous view. **Stop** keeps the current view and cancels that return. Other drawer settings and captured poses are session-local. The original tab set and docking interaction are based on **Cinematics v7** and **Dear Windowing v9**, by Jip (Willem Wijnia); no dependency on either mod is required. `Cinematics test` adds experimental keyframes, effects and negative-angle controls that are not part of this drawer.

**Flight:** Save A with Ctrl+Q, then press Ctrl+W at each new view to append B through P. Select a point to visit, replace or remove it. **Insert** saves the current view after the selected point and shifts later points along. Removing a point closes the gap. If **Start from point A** is off, the first leg starts at the current view. Play takes a snapshot; edits affect the next run.

**Continuous** and **Preview** use one curve over the whole route. Duration is the base time per leg multiplied by the number of legs. **Step by step** starts at A and waits. Press V or click **Next** to fly one leg and stop. Each leg uses its own easing and the configured time. Extra presses while moving do not queue up. The last point ends playback. Choose a curve preset or open **Edit curve** to adjust the handles. Timing uses UI system time; paused-session behaviour remains unverified.

**Home → HUD during flight** leaves the view unchanged by default. **Icons only** hides the standard FAF panels, unit bars, drawer and cursor and enables strategic icons. **Hide all** hides the HUD, icons and cursor. The view stays in effect during step waits and returns to the manual setting on completion or Stop. Step mode keeps the drawer accessible if Cinema is off or Next has no usable key. H and Shift+H toggle the two views manually. Cursor visibility cannot be read back; Cinema assumes the cursor was visible and respects FAF's input lock. Other mods may draw overlays independently.

**F10 → Claret → Cinema → Shortcuts:** click modifiers and a key, then click the shortcut beside a command. Alternatively click the command's shortcut first and press a physical combination. Right-click a key to clear its Cinema assignment. Search works across groups. Cinema can reuse normal FAF or Hotbuild keys without changing those layouts. Turn Cinema off to rebind the switch; it needs a free key in both layouts. The Claret menu shortcut is reserved.

Existing profiles receive new actions on free keys. Use **Update shortcuts → Apply changes** to move an old Ctrl+W / Ctrl+E setup to repeated Ctrl+W, move stock Ctrl+Shift+C/V to Ctrl+C/V where free and fill missing shortcuts. Custom keys and explicit clears are retained. The separate Set B action is still available.

| Default | Cinema action |
|---|---|
| Ctrl+Q / Ctrl+W | Set A / add the next point |
| Ctrl+A / Ctrl+S | Go to A / B |
| Ctrl+Z / V / Ctrl+X | Start / advance one step / stop in place |
| Ctrl+Caps Lock | Cancel motion and preview return, restore the HUD and Cinema effects and reset the camera. Keep the route, shortcuts and Cinema mode. |
| Ctrl+P / Ctrl+R | Pan / spin |
| Ctrl+F / Ctrl+Backspace / R | Free camera / reset camera / follow selection |
| H / Shift+H | Hide all / icons only |
| Pause / − / = or + / Backspace | Pause / slow down / speed up / reset game speed. NumPad − and + also work. |
| Alt+F2 / Ctrl+C / Ctrl+V | Cheat menu / copy units / paste units |

The list also includes native FAF camera, presentation, game and replay, and visual debug actions. Pause and game speed follow FAF's normal rules when invoked. Skeletons, bone names, wireframe, and the profiler are restricted to replays and offline games. The cheat menu, unit copy/paste, and simulation debug views require an offline, non-replay game with FAF debug facilities already enabled. Cinema does not enable them or alter ordinary key preferences.

The switch works in both layouts. Without a free custom switch Cinema tries `F9`, `Alt-9`, `Ctrl-Alt-F9`, `Ctrl-Alt-F8`, then `Ctrl-Alt-F7`. FAF may already use F9. Check the actual key on the mode button.

While Cinema is on, writes through the Lua key-map functions go to the ordinary layout and are replayed on exit. Cinema refuses activation before observing a clear followed by a map registration. Engine-internal input and mods using cached native functions are outside the intercepted path.

The current Claret menu shortcut is the only ordinary shortcut preserved in Cinema mode. Its actual chord is tracked, not hardcoded. The Cinema exit chord retains priority if the Claret menu is moved onto it during an active Cinema session.

On exit, Cinema undoes only its own custom toggles. The drawer switches assume the usual initial FAF state and reflect Cinema's own changes, not changes made outside Cinema. Native FAF actions behave as they do normally and may leave camera or diagnostic displays enabled until manually changed. Cinema cannot observe visual state changes made by another mod or the console in the meantime, including HUD visibility. Camera reset is an immediate command, not a toggle.

Free camera is available as a shortcut, not a drawer switch. It uses FAF's native `cam_Free` transition without reapplying a saved pose.
