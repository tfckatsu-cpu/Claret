# Claret Cinema 0.1.50

Claret Cinema is a UI-only mod for footage capture. It requires Claret Core 0.10.46 or newer and ReUI. The shortcuts work without Claret Hotbuild or ReUI.Actions.

Click the thin strip at the screen edge to open or fold the shooting drawer. The first time you enter a game or replay with this feature, an arrow points to the highlighted strip for seven seconds. This happens once per FAF profile. To see it again, use **F10 → Claret → Cinema → Drawer button → Highlight**. Clicking the strip, starting camera motion or hiding the HUD in Cinema clears the hint immediately.

**F10 → Claret → Cinema** opens the keyboard and a compact **Drawer button** window together. The window follows the keyboard on the right. If space is tight, it moves below or above the keyboard, or next to the expanded NumPad. Choose the screen edge, lock the position, or resize the strip without resizing the drawer. Unlock it to drag it vertically. These settings are saved in the profile; the position is locked by default.

| Tab | Controls |
|---|---|
| Home | FOV, pitch, shadows, flight HUD, selection boxes, decal distance, camera reset and visual defaults. |
| Flight | Edit up to 16 points, choose continuous or step-by-step flight, adjust timing and easing, preview or play. |
| Pan | Optional saved start, X/Z speed and timed movement. |
| Spin | Optional saved start, rotation/zoom rates, a five-second preview or continuous spin. |
| Casters | In replays and as an observer, size and preview the broadcast graphics, check Next and Stop shortcuts and start the presentation. |

Completed previews return to the previous view. Pan and Spin preview completion uses UI system time, rather than a fixed count of frames. A successful Spin start also clears the stale stock Tracking indicator. Previews restore the camera pose, not a previously tracked unit. **Stop** keeps the current view and cancels that return. Replacing the primary WorldView (for example with the stock split/unsplit map command) cancels active Cinema movement or presentation without restoring an old camera pose; Play starts again on the current view. Other drawer settings and captured poses are session-local. The original tab set and docking interaction are based on **Cinematics v7** and **Dear Windowing v9**, by Jip (Willem Wijnia); no dependency on either mod is required. `Cinematics test` adds experimental keyframes, effects and negative-angle controls that are not part of this drawer.

**Flight:** Save A with Ctrl+Q, then press Ctrl+W at each new view to append B through P. Select a point to visit, replace or remove it. **Insert** saves the current view after the selected point and shifts later points along. Removing a point closes the gap. If **Start from point A** is off, the first leg starts at the current view. Play takes a snapshot; **Ctrl+E** removes the last point for the next run. **Alt+E** clears every point and stops a running route in place. The next Ctrl+W saves a new A.

**Continuous** and **Preview** use one curve over the whole route. Duration is the base time per leg multiplied by the number of legs. **Step by step** starts at A and waits. Press V or click **Next** to fly one leg and stop. Each leg uses its own easing and the configured time. Extra presses while moving do not queue up. The last point ends playback. Choose a curve preset or open **Edit curve** to adjust the handles. Timing uses UI system time; paused-session behaviour remains unverified.

**Casters → Panel layout and sizes.** Drag the player card and team list independently on a miniature of your screen. Set their sizes and the final matchup size below the miniature, from 100% to 400% in steps of 5 percentage points. The miniature updates as you drag the size sliders. Release a slider or panel to save the change to your FAF profile. Select a panel and click **Reset selected position** to restore its automatic placement. The player card fits the current name. The team list fits its widest name before revealing the first row. Names that would exceed the available space use smaller text.

Click **Preview** or the slider track to keep a full-size sample on screen; click the selected preview button again to hide it. The player and team samples appear together. The final matchup stays centered in the presentation; its preview uses two teams of four. Existing profiles keep the old shared player and matchup size until you change them separately.

**Casters → Camera zoom.** Choose **Vanilla** for FAF's usual camera response, **Standard** for slightly slower settling, or **Smooth** for a longer glide. Standard is the default in replays and as an observer. The modes also set how quickly zoom settles during click-to-fly. Outside flights, they keep normal wheel sensitivity, zoom-to-cursor and movement keys. The choice is saved in your FAF profile and works with Cinema shortcuts off.

**Casters → Present players.** Click to arm the introduction, or press **Alt+V** in Cinema. Press **V** (your existing Next shortcut) to fly to the first player. The camera slowly arcs around the spawn and varies the zoom while the player card is on screen. Press **V** again whenever you are ready to move on. **Ctrl+X** (Stop) or **Alt+V** cancels the presentation and restores the previous keyboard layout. A force reset during the commander survey cancels it and performs the usual camera/HUD reset immediately. Rebind Next and Stop through the existing keyboard.

As each player card disappears, a new row slides into the team list. The list grows upward from its saved position. With automatic placement, it sits above the default player card position. The counter and progress bar show how many teammates have been introduced. Between teams, one press of **V** flies a continuous arc to the first player on the next team. The camera pulls back about halfway to full-map zoom before closing in again. The old team list slides away during the first half. Each team starts with an empty list. The card transitions follow the game's animation setting.

After the last player, press **V** once more for a wide, nearly overhead view of the map. By default, the FAF emblem separates the red and blue team banners. Player names and faction icons face each other across the VS mark, with available ratings on the outer edges.

With two equal-sized teams and all starting positions confirmed, both VS styles look for a unique opponent for every start using reflection across the front or a half-turn, as on Seton's Clutch. A small allowance based on the spacing between starts handles the original Seton's offset markers. If neither match fits, the board uses the order along the front. If confirmed positions cannot determine a unique pairing (for example team sizes differ), the fallback starts from presentation order. **Casters → Mirror Team 2** reverses the second column in that fully confirmed fallback. If any start is unconfirmed, both columns retain presentation order without geometric pairing or automatic mirroring. This setting defaults to on and is saved in your profile.

In **Panel layout and sizes**, turn on **Classic VS panel** for the dark panel with a single FAF heading and ratings near the center. The choice is saved in your profile. Keep the final preview open to compare both styles at the same size.

**Label player starts in the VS finale** places each player's name by their confirmed starting position so viewers can find them on the map. Changing it opens the VS preview with the selected label setting. Turn it off if a large VS panel crowds the map. The choice is saved in your profile.

Other team counts use a list grouped by team without the VS mark. Players whose spawns cannot be labelled on screen still appear on the board. The final board stays up until you press **V** (or your rebound Next shortcut). Once it fades, the HUD and previous keyboard layout return, the drawer folds and the camera holds the same overview.

Caster groups human players by alliance and uses a separate route from A–P. The first shot goes to the available player with the lowest army ID on the first team with a known position. Each following shot goes to the nearest available player on the current or next team. A direct flight takes 2.8–4.5 seconds depending on distance, turn and zoom. A transfer between teams takes 4.3–6 seconds. Both are independent of the manual route settings. Each presentation mixes low, high and three-quarter views. The camera takes a steeper angle near map edges and detected cliffs. After the card slides out, the next flight starts from the last displayed angle.

Caster uses named markers for fixed, Penguin autobalance and mirrored lobby assignments, or the actual shuffled assignments FAF sends to the UI in reveal modes. In replays and as an observer it also records missing commander starts in the first two game seconds, using a nearby map marker when the match is unique. Early observations and live commanders are camera targets, not confirmed starting positions: neither can decide geometric opponent pairing or place final map labels. If a target is still missing, Caster looks for the player's live commander when you launch the presentation. Valid official assignments received while that survey is running are merged and take precedence over those observations without needing to start again. Players without a known position or a locatable commander still appear on the final board. The card omits missing clan tags and ratings. The presentation uses Icons only, independent of the regular flight preference. Use the normal camera for Caster. It does not activate or switch off Free Camera: the target engine skips the native strategic-icon pass while Free Camera is on, even with icons forced on. Caster samples terrain and water where available and flies higher over risky sections. This reduces terrain interference but does not bypass engine focus clamping.

With Cinema shortcuts on, **tap the middle mouse button** on the map or **left-click** the minimap to fly to that point. Rebind **Flight: fly to cursor** in **F10 → Claret → Cinema**. A middle-button binding checks for a tap on the first frame at least 150 ms after the press. Hold the button to pan in FAF. A left-click on the minimap flies immediately. These flights move the camera horizontally at its current height, zoom and angle, using the time in **Flight**. Trigger the shortcut again to redirect the flight, or scroll to adjust zoom during travel. Late wheel input can keep easing after arrival. A new scroll at the destination returns to FAF zoom and angle control. Saved routes and player shots in Caster presentations also accept wheel zoom. Caster returns to full-map zoom for the finale regardless of earlier manual adjustments; wheel input is consumed until the final board is dismissed.

**Home → Shadow distance** shows the saved FAF slider setting (200–440, in steps of 20; default 260) until Cinema successfully changes the distance. Cinema keeps its wider local range for capture. **Restore Cinema visual defaults** resets only edited controls; for shadow distance it applies 260, not the saved profile value. It does not write FAF options or read changes made directly to the renderer.

**Home → HUD during flight** leaves the view unchanged by default. **Icons only** hides the standard FAF panels, unit bars, drawer and cursor and enables strategic icons. **Hide all** hides the HUD, icons and cursor. The view stays in effect during step waits and returns to the manual setting on completion or Stop. Step mode keeps the drawer accessible if Cinema is off or Next has no usable key. If Next is cleared or the Claret menu takes its key while a manual route still has a step to advance, the flight releases its automatic HUD hide so you can use the drawer’s Next. It does not rebind the key, advance the route or undo a manual hide. H and Shift+H toggle the two views manually. Cursor visibility cannot be read back; Cinema assumes the cursor was visible and respects FAF's input lock. Other mods may draw overlays independently.

**F10 → Claret → Cinema:** hold Ctrl, Shift or Alt or click the on-screen modifiers. Hover over a key to see what it does. Click it to choose a command; you can release the modifiers now. **Color by command** shows a legend for the current layer, including the NumPad when expanded.

The picker shows the Cinema and normal assignments separately. Browse **Cinema** and **FAF** or search all commands by name or shortcut. Each list remembers its search, scroll position and collapsed sections while the picker is open. Right-click a key to clear its Cinema assignment. You can also clear it in the picker and keep browsing. To replace another Cinema command, review both commands and choose **Replace**. Esc backs out one step.

Cinema can reuse normal FAF or Hotbuild keys without changing those layouts. Turn off Cinema shortcuts to rebind the shared switch; it needs a free key in both layouts. The Claret menu shortcut is reserved.

**Toggle Cinema shortcuts** switches between the regular and Cinema keyboard layouts. Turning on Cinema shortcuts does not hide the HUD. With Cinema shortcuts on, press **H** to hide the HUD and icons or **Shift+H** to keep strategic icons visible. Press the same shortcut again to restore the HUD.

Cinema shortcuts turn on automatically in replays and for live observers. Check the switch in the drawer before pressing it. Start the optional Caster presentation with **Alt+V**.

**Cinematics – Live Camera Control v6:** Switch Cinema shortcuts off to use Jip's separate camera mod. Let Jip's queued moves finish and unlock its input before switching back; Claret cannot cancel moves or locks started by another mod.

If Ctrl+E still clears the route or adds a point, open **F10 → Claret → Cinema → Update shortcuts → Apply changes**. Where the keys are free, this moves the old clear action to Alt+E and assigns Ctrl+E to removing the last point. It also updates the old Ctrl+W/Ctrl+E Set B/Add pair and moves stock Ctrl+Shift+C/V to Ctrl+C/V where free. Custom shortcuts and explicit clears are kept. All flight actions, including the separate Set B action, can still be assigned in the keyboard editor.

Cinema saves **Alt+V** as the default Caster shortcut if the chord is free. Players keep the shortcut reserved. In replays and as a live observer, you can use it, reassign it or clear it. Cinema remembers custom shortcuts and explicit clears.

| Default | Cinema action |
|---|---|
| Ctrl+Q / Ctrl+W | Set A / add the next point |
| Ctrl+E / Alt+E | Remove the last point / clear all points and stop the current route |
| Ctrl+A / Ctrl+S | Go to A / B |
| Ctrl+Z / V / Ctrl+X | Start / advance one step / stop in place |
| Alt+V (Cinema layout, replay or live observer) | Arm / stop Caster mode; ordinary Alt+V outside Cinema is unchanged. |
| Ctrl+Caps Lock | Cancel motion and preview return, restore the HUD and Cinema effects and reset the camera. Keep the route, shortcuts and Cinema mode. |
| Ctrl+P / Ctrl+R | Pan / spin |
| Ctrl+F / Ctrl+Backspace / R | Free camera / reset camera / follow selection |
| H / Shift+H | Hide all / icons only |
| Pause / − / = or + / Backspace | Pause / slow down / speed up / reset game speed. NumPad − and + also work. |
| Alt+F2 / Ctrl+C / Ctrl+V | Cheat menu / copy units / paste units |

The list also includes native FAF camera, presentation, game and replay, and visual debug actions. Pause and game speed follow FAF's normal rules when invoked. Skeletons, bone names, wireframe, and the profiler are restricted to replays and offline games. The cheat menu, unit copy/paste, and simulation debug views require an offline, non-replay game with FAF debug facilities already enabled. Cinema does not enable them or alter ordinary key preferences.

The switch works in both layouts. Without a free custom switch Cinema tries `F9`, `Alt-9`, `Ctrl-Alt-F9`, `Ctrl-Alt-F8`, then `Ctrl-Alt-F7`. FAF may already use F9. Check the actual key on the mode button.

Main Enter is the implicit FAF chat key, even when it has no ordinary key-map entry. The keyboard shows this action and does not offer a new global Cinema switch on unmodified Enter. Cinema-only actions can still use Enter; modified chords remain eligible. An explicitly saved legacy Enter switch is preserved until you clear it or select another switch.

While Cinema is on, writes through the Lua key-map functions go to the ordinary layout and are replayed on exit. Cinema refuses activation before observing a clear followed by a map registration. Engine-internal input and mods using cached native functions are outside the intercepted path.

The current Claret menu shortcut is the only ordinary shortcut preserved in Cinema mode. Its actual chord is tracked, not hardcoded. The Cinema exit chord retains priority if the Claret menu is moved onto it during an active Cinema session.

On exit, Cinema undoes only its own custom toggles. The drawer switches assume the usual initial FAF state and reflect Cinema's own changes, not changes made outside Cinema. Native FAF actions behave as they do normally and may leave camera or diagnostic displays enabled until manually changed. Cinema cannot observe visual state changes made by another mod or the console in the meantime, including HUD visibility. Camera reset is an immediate command, not a toggle.

Free camera is available as a shortcut, not a drawer switch. It uses FAF's native `cam_Free` transition without reapplying a saved pose.
