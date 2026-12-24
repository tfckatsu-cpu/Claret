# Check the actual FAF interface

Use this for visible layout, interactive controls or animation. First define what should appear, where, and what the user should be able to do. A passing log, direct Lua call or screenshot by itself doesn't prove all three.

## Choose a test environment

- **Trusted installed FAF and UI mods:** with the owner's explicit approval, use the [Windows skirmish or replay runner](replay-runner.md) with [a scenario](replay-runner.md#one-scenario) for direct actions, assertions and tagged window captures. It stages a narrow vault, uses a disposable profile and checks selected data after shutdown. An ordinary local run does not require a VM, but trusted code still has the account's permissions. Do not use this route when the owner is using the desktop or isolation from user data is mandatory.
- **Untrusted mods or strict isolation:** use an expressly approved, disposable Windows guest with its own preferences, shader cache, Documents, ProgramData and vault. Verify the init and resolved mounts; no writable host paths, live profile, shared game instance, or networking. If the guest, source, mounts or ownership are unknown, stop at preflight.
- In either environment, match the executable, Lua build, map and dependencies. For observer UI, [check one local replay](smoke-evidence.md#is-this-replay-worth-trying). Stage only trusted UI mods and set startup, scenario and shutdown deadlines. Verify the session mode and the [target callback](smoke-evidence.md#did-the-target-callback-run-and-satisfy-its-checks) before testing. If running manually in the guest, retain the original process object. Never kill by image name or interact with a window you cannot identify.

## Reproduce, observe, fix, repeat

1. **Write one short scene.** Save the fixture, exact start state, action and expected effect. Reset to the same layout, replay time, camera, scale and locale for each run. Check the normal UI path, not a replacement panel or screenshot of a mock. For a static layout, vary resolution and scale separately so failures are attributable:

   | Configuration | Reproduce and inspect |
   |---|---|
   | Usual client size and scale (e.g. 1920×1080 at 100%) | Baseline → open/click → settled → close/reopen. Verify anchor, readable text, intended layering and action effect. |
   | Smaller supported client area (e.g. 1280×720), same UI scale | Repeat the same states at a narrower edge. Check safe bounds, overlap and a click both in the target and beside it. |
   | Usual client area, second supported UI scale | Keep the same client pixel size and locale while changing UI scale. Comparing 1280 pixels at 100% with 1600 at 125% tests the same logical width, not the narrower layout. Then inspect a long translated label separately. Check clipping versus intentional ellipsis, readable text and state contrast. |
   | When motion changed, sample one transition at baseline and the most constrained configuration | Retain before/start, two distinct intermediate samples, end and settled state; try interrupt or rapid reopen once. Check first response, intended easing, no unexpected jump or stall, and the final hidden/visible state. |

2. **Choose the available control path.** A vision/UI operator can act in the visible, owned game window and verify the resulting state. Without built-in computer control, use a small test-only Lua scenario to drive the normal creation/state transitions and sample actual controls; for true input, use an already qualified input adapter or have an operator perform that step. Before each external action, recheck the original process, owned visible foreground window and client coordinates. Stop on lost focus, a modal or a different window. [AutoHotkey ControlSend](https://github.com/AutoHotkey/AutoHotkeyDocs/blob/99e341fd14885cecceddee9ec3be975bfbaaa7a4/docs/lib/ControlSend.htm#L49-L59) posts window messages; delivery doesn't mean FAF processed input. Label direct calls, posted messages and observed routed input separately.

3. **Collect the smallest useful evidence.** In the test environment, use the configured screenshot action ([stock binding calls `Dump_Frame`](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/keymap/keyactions.lua#L1871-L1874)) or approved [capture of that visible game window](https://learn.microsoft.com/en-us/windows/apps/develop/media-authoring-processing/screen-capture). Reject stale, blank or wrong-window frames. Inspect a native-scale crop **and** its full frame with neighboring controls. Tie state, focus or selected-unit checks to that capture request; a later successful assertion cannot establish what an earlier frame showed. For motion keep ordered samples with original timestamps relative to the action. Missing or irregular capture samples are not proof of an engine hitch. Without vision, check measured rects, anchors, text extent and transition values (e.g. position/alpha at specified times), then let the user judge the labeled crops if appearance matters. Numeric state doesn't prove actual color, compositing or pixels; a good-looking capture doesn't prove a click reached the game.

   Optional: copy [`visual_layout.lua`](visual_layout.lua) into your **disposable test mod**. After the expected-visible controls resolve their layout, give the helper the actual panel and allowed frame:

   ```lua
   local geometry = import('/mods/ExampleProbe/tests/visual_layout.lua')
   local panelRect = assert(geometry.ReadRect(panel))
   local frameRect = assert(geometry.ReadRect(frame))
   assert(geometry.CheckInside(panelRect, frameRect))
   ```

   Use `CheckSeparate` only for controls that should not overlap. These are resolved bounds, not rendered visibility or hit testing.

4. **Change one suspected cause.** Repeat the failing scene from the same start state with a fresh run ID. Verify the affected configuration and the original baseline before calling it fixed. Keep one before/after crop or a few timed samples, build and display settings, and separate outcomes for state assertions, routed input, and inspected pixels. Say what is still unverified; don't turn missing evidence into a pass or report guest cadence as game FPS. Keep private run outputs out of the repository and discard disposable material after retaining the needed evidence.
