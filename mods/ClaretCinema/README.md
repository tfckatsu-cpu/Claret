# Claret Cinema 0.1.16

Claret Cinema is a UI-only mod for footage capture. It requires Claret Core and ReUI, not Claret Hotbuild.

Click the white **movie camera** icon at the screen edge to open or fold the shooting drawer. In **F10 → Claret → Cinema → Drawer button**, choose the edge, lock the position, or resize the button without resizing the drawer. Unlock the button to drag it vertically. These settings are saved in the profile; the position is locked by default.

| Tab | Controls |
|---|---|
| Flight | Set and visit points A and B, add up to six more points, set the base time per leg and route easing, preview or play. |
| Pan | Optional saved start, X/Z speed and timed movement. |
| Spin | Optional saved start, rotation/zoom rates, a five-second preview or continuous spin. |
| General | FOV, pitch, shadows, automatic flight HUD hiding, selection boxes, decal distance, camera reset and visual defaults. |

Completed previews return to the previous view. **Stop** keeps the current view and cancels that return. Other drawer settings and captured poses are session-local. The original tab set and docking interaction are based on **Cinematics v7** and **Dear Windowing v9**, by Jip (Willem Wijnia); no dependency on either mod is required. `Cinematics test` adds experimental keyframes, effects and negative-angle controls that are not part of this drawer.

**Flight:** Set B, then use **Add point** for C–H. Choose a point to revisit, replace or remove it. Removing a point closes the gap. If **Start from point A** is off, the current view starts the first leg. The camera follows one smooth path through the points without pausing at ordinary turns. Repeated points or exact reversals can bring movement to zero. Total time is the base time per leg multiplied by the number of legs. The easing curve applies once to the whole flight, so it can shift when the camera reaches individual points. **Linear** maps time evenly to route progress, not to distance. Play takes a snapshot; edits affect the next run. Cinema does not toggle free camera during a flight, so normal engine camera constraints can affect the view. Timing uses UI system time; paused-session behaviour remains unverified.

The curve maps elapsed time to progress along each leg, not the spatial path. Choose Smooth, Linear, Ease in or Ease out, or drag the two graph handles vertically. The optional automatic HUD and cursor hide is off by default and restores only what Cinema changed. Cursor visibility cannot be read back; Cinema assumes the cursor was visible and does not change it while FAF's world input is locked.

**F10 → Claret → Cinema → Shortcuts** lists commands by group and supports search. Click a command's shortcut, then press a new combination, or choose **Clear**. You can edit Cinema commands while the mode is on and reuse ordinary FAF or Hotbuild chords without altering the ordinary layout. Turn Cinema off to change its mode switch; that combination must be free in both layouts. The current Claret menu shortcut is reserved in both layouts.

Fresh profiles get Ctrl-Q/W to set A/B, Ctrl-E to add a point, Ctrl-A/S to go to A/B, Ctrl-Z to play and Ctrl-X to stop. H toggles HUD, R follows the selected unit, Alt-F2 opens the cheat menu, and Ctrl-Shift-C/V copy/paste units. Follow, cheats, copy/paste, manual HUD and Stop are shortcut-only. Ctrl-F toggles free camera; Ctrl-Backspace resets the camera. Ctrl-P and Ctrl-R start Pan and Spin; Pause and NumPad −/+ control pause and speed through FAF. Existing profiles get the updated staging defaults and Stop once where free; old stock Cinema T and Ctrl-Shift-U are replaced, but other custom chords and explicit clears are preserved. All these shortcuts, except the mode switch, work only in Cinema mode.

The list also includes native FAF camera, presentation, game and replay, and visual debug actions. Pause and game speed follow FAF's normal rules when invoked. Skeletons, bone names, wireframe, and the profiler are restricted to replays and offline games. The cheat menu, unit copy/paste, and simulation debug views require an offline, non-replay game with FAF debug facilities already enabled. Cinema does not enable them or alter ordinary key preferences.

The mode button and the same shortcut switch between layouts. If an ordinary action claims the chosen switch (or none was set), Cinema uses the first free chord from `Ctrl-Alt-F9`, `Ctrl-Alt-F8`, and `Ctrl-Alt-F7`. The actual chord is shown on the mode button.

While Cinema is on, writes through the Lua key-map functions go to the ordinary layout and are replayed on exit. Cinema refuses activation before observing a clear followed by a map registration. Engine-internal input and mods using cached native functions are outside the intercepted path.

The current Claret menu shortcut is the only ordinary shortcut preserved in Cinema mode. Its actual chord is tracked, not hardcoded. The Cinema exit chord retains priority if the Claret menu is moved onto it during an active Cinema session.

On exit, Cinema undoes only its own custom toggles. The drawer switches assume the usual initial FAF state and reflect Cinema's own changes, not changes made outside Cinema. Native FAF actions behave as they do normally and may leave camera or diagnostic displays enabled until manually changed. Cinema cannot observe visual state changes made by another mod or the console in the meantime, including HUD visibility. Camera reset is an immediate command, not a toggle.

Free camera is available as a shortcut, not a drawer switch. It uses FAF's native `cam_Free` transition without reapplying a saved pose.
