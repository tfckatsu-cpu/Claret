# Check the actual FAF interface

Use this for visible layout, interactive controls or animation. First define what should appear, where, and what the user should be able to do. A passing log, direct Lua call or screenshot by itself doesn't prove all three.

## Start in a prepared guest

- Use an expressly approved, disposable Windows test guest with its own preferences, shader cache, Documents, ProgramData and vault. Check the init and resolved mounts; no writable host paths, live profile, shared game instance, or networking during the run. A different `Game.prefs` is not isolation: [FAF 3841 init also clears the Windows user cache and mounts preferences](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/init_faf.lua#L608-L665).
- Match the installed replay executable, Lua build, map and dependencies. [Check one local replay](smoke-evidence.md#is-this-replay-worth-trying), stage the UI mod and any test-only probe in the guest vault, and enable only the intended mods. Set startup, scenario and shutdown deadlines. If the guest, source, mounts or ownership are unknown, stop at preflight. Don't launch on the player's desktop.
- For an already prepared standard FAF replay install, from its **guest** `bin` folder, a manual PowerShell command is:

  ```powershell
  & ".\ForgedAlliance.exe" /init "<verified-guest-init.lua>" /log "<guest output>\run.log" /replay "<guest fixtures>\scene.scfareplay"
  ```

  Replace the path placeholders and use the exact init name for that guest build. The log is new for each run. These are native arguments, not a launcher or safety guarantee. [FAF development setup](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/setup/setup-english.md#L135-L181). Observe the intended replay and [target callback](smoke-evidence.md#did-the-target-callback-run-and-satisfy-its-checks) before testing. For timed automation in the prepared guest, retain the original process object with [Python `Popen`](https://docs.python.org/3/library/subprocess.html#subprocess.Popen) (argument list, explicit `cwd`, `shell=False`) or [PowerShell `Start-Process -PassThru`](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/start-process#-passthru) with fixed quoted arguments and working directory. Close only that process; if ownership is uncertain or the manual launch hangs without a retained handle, discard the guest. Never kill by image name.

## Reproduce, observe, fix, repeat

1. **Write one short scene.** Save the fixture, exact start state, action and expected effect. Reset to the same layout, replay time, camera, scale and locale for each run. Check the normal UI path, not a replacement panel or screenshot of a mock. For a static layout, vary resolution and scale separately so failures are attributable:

   | Configuration | Reproduce and inspect |
   |---|---|
   | Usual client size and scale (e.g. 1920×1080 at 100%) | Baseline → open/click → settled → close/reopen. Verify anchor, readable text, intended layering and action effect. |
   | Smaller supported client area (e.g. 1280×720), same UI scale | Repeat the same states at a narrower edge. Check safe bounds, overlap and a click both in the target and beside it. |
   | Usual client area, second supported UI scale | Repeat with the same locale first, then inspect one long translated label when text is in scope. Check clipping versus intentional ellipsis, readable text and state contrast. |
   | When motion changed, sample one transition at baseline and the most constrained configuration | Retain before/start, two distinct intermediate samples, end and settled state; try interrupt or rapid reopen once. Check first response, intended easing, no unexpected jump or stall, and the final hidden/visible state. |

2. **Choose the available control path.** A vision/UI operator can act in the visible, owned guest game window and verify the resulting state. Without built-in computer control, use a small test-only Lua scenario to drive the normal creation/state transitions and sample actual controls; for true input, use an already qualified guest-local input adapter or have an operator perform that step. Before each external action, recheck the original process, owned visible foreground window and client coordinates. Stop on lost focus, a modal or a different window. [AutoHotkey ControlSend](https://github.com/AutoHotkey/AutoHotkeyDocs/blob/99e341fd14885cecceddee9ec3be975bfbaaa7a4/docs/lib/ControlSend.htm#L49-L59) posts window messages; delivery doesn't mean FAF processed input. Label direct calls, posted messages and observed routed input separately.

3. **Collect the smallest useful evidence.** In the guest, use the configured screenshot action ([stock binding calls `Dump_Frame`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/keymap/keyactions.lua#L1871-L1874)) or approved [capture of that visible game window](https://learn.microsoft.com/en-us/windows/apps/develop/media-authoring-processing/screen-capture). Reject stale, blank or wrong-window frames. Inspect a native-scale crop; for motion keep ordered samples with original timestamps relative to the action. Missing or irregular capture samples are not proof of an engine hitch. Without vision, check measured rects, anchors, text extent and transition values (e.g. position/alpha at specified times), then let the user judge the labeled crops if appearance matters. Numeric state doesn't prove actual color, compositing or pixels; a good-looking capture doesn't prove a click reached the game.

   Optional: copy [`visual_layout.lua`](visual_layout.lua) into your **disposable test mod**. After the expected-visible controls resolve their layout, give the helper the actual panel and allowed frame:

   ```lua
   local geometry = import('/mods/ExampleProbe/tests/visual_layout.lua')
   local panelRect = assert(geometry.ReadRect(panel))
   local frameRect = assert(geometry.ReadRect(frame))
   assert(geometry.CheckInside(panelRect, frameRect))
   ```

   Use `CheckSeparate` only for controls that should not overlap. These are resolved bounds, not rendered visibility or hit testing.

4. **Change one suspected cause.** Repeat the failing scene from the same start state with a fresh run ID. Verify the affected configuration and the original baseline before calling it fixed. Keep one before/after crop or a few timed samples, build and display settings, and separate outcomes for state assertions, routed input, and inspected pixels. Say what is still unverified; don't turn missing evidence into a pass or report guest cadence as game FPS. Discard guest-only tools, logs and replays after retaining the needed evidence.
