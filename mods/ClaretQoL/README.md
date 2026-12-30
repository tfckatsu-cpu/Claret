# Claret QoL 0.1.33

Client-only Claret module requiring Claret Core 0.10.50 and ReUI. Its settings
page is registered through the official Core QoL entry in the Claret menu.
It includes instant assist, startup land factory placement and a nominal 90/120/144 FPS
cap (all off by default), plus the Ctrl move-order lock (on by default).
Hotbuild 0.10.83 no longer installs the Ctrl listener.
The existing settings are under General; hover the help badges for short
explanations. In Smart Selection, assign a chord to
**Engineers** or **Factories** to enable that filter, or choose **None** to
disable it. New profiles start with both unassigned. Older profiles retain their
effective choices: previously disabled Builder choices remain off, and active
choices are inherited until individually edited. Core runs these filters with or without Hotbuild.
FAF selects normally first. Claret then drops nonmatching
new additions if a matching addition remains. Existing selections are not
removed by the builder filter. It uses the current modifier keys, not mouse
event provenance, so other unignored selections with the same modifiers may
qualify. It does not run in replays, with the detected Delis selection mod, or
when another hook bypasses the stock selection path. The correction is
deferred; it does not delay orders.

**Box selection method** defaults to **Standard**. Core runs all three methods
without Hotbuild. Drag with the left mouse button
in the main view without modifiers. You can try changes on the map while
the Claret menu stays open. Recording a key binding pauses box filtering,
assist double-click filtering and the **Select assist group** shortcut.
Splitting or restoring the primary view
rebinds the filter to the new left view and discards any unfinished gesture
from the old view. The right view keeps its native input. Hover over any
method for an animated example that reflects the current priority setting.

With land priority enabled, a land box can include completed, owned SACUs skipped by native selection. A matching left release or a held-to-up sensor transition must pair with a nonempty native selection. QoL never uses the pointer in a later frame to extend the box. A native left mouse event may carry RawKeyCode=0; a contradictory explicit release or focus change cancels the optional gesture. If an older Hotbuild lacks the recovery hooks, Claret can only narrow the native roster.

QoL checks synced units, idle engineers, and still-valid SACUs discovered earlier in the match. A previously unseen working SACU may be unavailable. Selection locks, skip-assisting options, and stock low-priority exclusions apply. Projection uses unit centers, not the native mesh outline. Synthetic tests cover the supported receipts, but the availability and ordering of those receipts during physical FAF drags still require in-game verification.

**Prioritize land units** works with all three methods. Off keeps unit types
together. On selects land units first, ships if there are no land units, or
aircraft if neither is present. This setting also applies if a requested
type is missing. A new profile starts with it off. Older profiles keep
their previous behavior, including **Land first** as **Standard** with
priority enabled.

- **Standard** applies the switch in either direction.
- **Mouse wheel** starts each box with the switch setting. Scroll up one step
  for aircraft or down one step for ships. Further scrolling in the same
  direction keeps that choice. Scroll back one step to return to the starting
  selection. The cursor badge shows your choice. Release the mouse button to zoom.
- **Direction** applies the switch when dragging right. When dragging left,
  **Right to left** gives priority to **Aircraft** (default) or **Ships**.

A new box can drop units from the previous selection. The engineer
and factory shortcuts only filter additions. Old land, air and naval shortcuts
remain in the profile for older versions but are inactive and reserve no keys.

The same Smart Selection page also offers an optional assist filter:

- **Skip units on assist** drops new additions with a reported Guard target.
  Double-click an assisting unit to select other units of the same type on
  screen that are also on assist, even if they guard different targets.
  Hold **Shift** to include units on assist. Assigned builder shortcuts still
  apply when their exact combination is held.
  **Exclude factories** and **Exclude engineers** exempt those categories from
  the filter when switched on. Both exemptions default to on, are locked while
  their parent is off, and keep their saved values. The engineer exemption
  recognizes engineers from their blueprints, including in box selections.
  Older engineer settings
  retain their effect. The previous factory filter default was stored even
  without user interaction, so old profiles also start with factories exempt.
  Standalone repair is not treated as assist.
  **Show assist** is off by default. Under it, **Assist targets** and **Assist
  helpers** can be switched independently and default to on. A gold star marks
  a target, a silver star marks a helper, and a unit in both roles gets both
  stars when both roles are enabled. Both stars have a black outline. Adjust them
  together under **UI → Indicators → Markers**, or **QoL → Marker size**
  without Claret UI. Hotbuild adds a separate slider for the selection padlock.
  Both sliders use 50–200% in steps of 5% and default to 100%. They save on
  release or track click. You can resize markers while they are off. Turning off
  **Show assist** hides the stars and preserves the nested settings. The stars
  are independent of the factory/engineer selection exemptions. In live
   games they show active Guard relationships reported by FAF for known owned
   units (from unit sync and selection); they do not display queued Guard or
   standalone Repair. Stars, links and hover group selection only include
   relationships where any structures involved are factories, shields,
   tactical missile launchers, strategic missile defenses or nuclear missile
   launchers. Cybran construction-effect bots are excluded in both roles;
   this does not change assist orders or the **Skip units on assist** filter.
   Status is read in batches of at most 128 units per
   0.2 seconds by default, so a large roster can take longer to update.
   With a compatible Claret UI build active, position the two stars separately
    in **UI → Indicators → Markers**. Stars fade in and out independently
   as assist roles change. By default, visible stars follow units every UI frame.
   When many units come into view at once, stars appear in batches of up to
   12 per type per frame until all visible units are marked.
  **Show links on hover** is off by default and works with either or both
  star types hidden. Hover an owned target or helper in the world view to see
  thin, translucent lines for that target's direct Guard group. The hovered
  helper's line is brighter.
  **Always show links** is also off by default and draws direct Guard links
  between known owned units without hovering, even when both star types are
  hidden. Its yellow warning badge explains the possible FPS impact.
  Each world view draws at most 32 base links (building pulses are accents);
  if both settings are on, the hovered group has priority. In hover mode, a
  current sampled helper keeps one of those 32 slots even if it is later in
  the group. A changed Guard target or recycled handle does not claim that
  slot. Groups are not followed through chains.
  Between two structures, links up to 20 map units apart horizontally are
  red and drawn after the blue links between structures farther apart.
  Lines end at footprint edges; a farther line shifts sideways when it
  overlaps a nearer link from the same building. A short pulse travels
  from the assisted building to its helper. Hovering a building in a group
  dims other building groups. Links involving a non-structure are unchanged.
  **Optimization** shows up to 128 target stars and 128 helper stars per view.
  It checks up to 128 units every 0.3 seconds, updates star positions up to
  30 times per second while the camera is still and animates pulses only for
  the building group under the cursor. **Select assist group** still includes
  helpers without a visible star.
  **Hide at far zoom** fades out stars and links between 55% and 65% of each
  view's zoom range, matching Engineer Indicators. Both options are off by
  default and do not change selection rules.
  A unit that is both a target and a helper shows its own
  helpers. Assign **Select assist group** under **Claret** in FAF's hotkeys
  to select the hovered group using normal game selection. There is no
  default binding. This action rechecks active Guard targets before selecting
  and does not issue orders. It requires **Show links on hover**.

Select **Engineers** or **Factories** to edit the shortcut. Only Shift-based
combinations are offered: FAF must include the units in its broad selection
before Claret can filter them. An assigned combination is unavailable for any
other action. The help badge beside the shortcuts heading explains the picker.
**None** always releases an assignment. Previously saved
non-Shift chords are inactive until replaced; the editor does not rewrite them.

These filters use the same Hotbuild service and only prune new additions.
When FAF removes low-priority units from a selection, the assist filter uses
the original additions and removes helpers from the units FAF kept. It can
remove every new addition if other units remain selected. Builder filters
still require a match among the new additions.

Mixed engineer assist is off by default. It finds the highest-tier selected
owned engineer who can build all structures or mobile experimentals tagged for
engineer placement (`NEEDMOBILEBUILD`) reported in this placement.
Selected engineers of the same or lower tier who cannot build the whole
placement assist that engineer through the build queue. For templates, QoL
uses the active template to recognize related commands, but counts only forwarded
`BuildMobile` notifications (not unissued entries). It waits one UI frame
after the first `BuildMobile` notification. This lets FAF queue the remaining
placement orders before the Guard callback clears the helpers' queues. That callback
also clears their previous orders with Shift. Guard may
persist after the queue finishes. A newer order cancels pending assist, including
when another handler issues it while processing a single build. QoL restores
its temporary helper selection only while it is still current in the same
army; a later selection is left alone. It retries an owned restore once. A persistent failure is
reported in the game log.

The yellow **!** describes the Claret Hotbuild binding requirement for opening
the build cursor with mixed engineers. Build `20261129-11` was checked in FAF
with one UEF T1, one UEF T3 and a T3 power generator without Shift. Mobile experimental placements, mixed
templates, Shift, rejected placements, and which engineer leads when several
are equally capable still require an in-game check.

Components can register separately with `ReUI.ClaretQoL.RegisterComponent`:
Core owns each feature's option subscription and lifecycle scope. Instant assist
is not registered in replays, when the standalone mod is active, or when the
active-mod list is unavailable.

Instant assist only reacts to unqueued Guard or Repair orders on unfinished
structures or factories. It selects eligible owned engineers near the target
and calls FAF's AbortNavigation once after a tick. A newer observed order
cancels the pending callback; an empty Guard notification without recipients
or an entity does not. An order can still change after UI dispatch:
the simulation callback is not bound to the original target or order. It is
therefore not an absolute guarantee against affecting a subsequent reclaim.
The user accepted this limitation. An idle factory can also be a target.
The standalone Instant Assist mod disables QoL's implementation to avoid
double dispatch. FAF moderation approval has not been independently verified.

Ctrl is unavailable when standalone Ctrl, an older or duplicate Hotbuild, or an
unavailable active-mod roster is detected. Older Hotbuild keeps its own Ctrl
listener; its behavior cannot be controlled by the QoL switch. Multiple hidden
copies that the loader does not report cannot be detected.

With Ctrl held, a visible FAF selection change can rearm an already active Move
cursor, including changes from stock and Claret bindings. A nonempty selection
must remain, and a newer command mode wins. Changes suppressed by FAF's
selection-ignore mechanism do not notify this observer. Restoration may be
deferred by one frame, and the engine does not reliably distinguish a
selection-driven end from an explicit cancel in the same interval: the cursor
can return after a cancel. Shift-queued Move can rearm when FAF ends it after
Shift is released, as long as Ctrl is still held. Ctrl alone does not start Move.

Startup placement follows the stock startup sequence and opens the unique
available T1 land factory without issuing a build order. It skips the attempt
after a detected order, an option change during startup, an ambiguous blueprint,
or a changed selection. It cannot distinguish every early player selection from
stock's own selection. UI Party's alternative startup has its own placement.

The FPS selector offers separate off, 90, 120 and 144 FPS buttons. It sets `sc_FrameTimeClamp`
to 11.111111, 8.333333 or 6.944444 milliseconds respectively. At startup,
QoL reapplies the selected limit after FAF loads its frame time setting
without changing the FAF profile. It resets the clamp to `0` on disable
or session teardown, including a value set by
another mod. This was explicitly requested; VSync and driver limits are not
reset. The inferred timing behavior is based on the recovered engine implementation
([PR 18](https://github.com/Draiget/scfa-re/pull/18)) and an earlier FAF log
([issue 3900](https://github.com/FAForever/fa/issues/3900)). Exact behavior on
FAF 3841 and all QoL UI/input behavior still require in-game verification.

## Manual diagnostic scenarios

Use a new local test match, not a multiplayer match in progress. Record FAF
version, enabled mods, faction and observed results.

1. **Startup:** with UI Party disabled, start a match, take an action or change
   selection as early as possible, and record when the normal startup sequence
   selects the commander. Repeat without early input and with UI Party's
   alternative start enabled. Record whether placement opens and which factory
   it offers. Do not infer all factions from one.
2. **FPS:** first record the existing limit and how it was set. With an FPS
   counter and a scene that can exceed 144 FPS, select each limit and record
   the result. Verify disable, including after another mod changes the clamp.
   Disabling QoL deliberately resets the shared clamp rather than restoring it.
3. **Ctrl:** with the current Hotbuild and no standalone Ctrl mod, select a
   unit, hold Ctrl, issue Move, and observe whether Move remains active.
   Repeat while changing selection, releasing Ctrl and replacing Move with a
   Hotbuild command. Repeat with standalone Ctrl and older Hotbuild enabled;
   verify QoL reports the conflict and doesn't install a second listener.
4. **Instant assist:** in a local test match with the standalone Instant Assist
   mod disabled, enable the QoL switch. Compare an engineer already in range
   assisting an unfinished structure and a factory, with the switch off/on.
   Check a direct reclaim order, a queued order, a mixed selection, an order
   replaced immediately, and selection/command mode after dispatch. Repeat with
   the standalone mod active and confirm QoL reports unavailable. Do not treat
   these observations as proof that the UI-to-simulation race cannot occur.
