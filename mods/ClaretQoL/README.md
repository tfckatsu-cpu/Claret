# Claret QoL — test build 0.1.7

Client-only Claret module requiring Claret Core 0.10.41 and ReUI. Its settings
page is registered through Core API v1 and currently appears among extensions.
It includes instant assist, startup land factory placement and a nominal 90/120/144 FPS
cap (all off by default), plus the Ctrl move-order lock (on by default).
Hotbuild 0.10.83 no longer installs the Ctrl listener.

Mixed engineer assist is off by default. On an eligible structure-build notification it finds the
highest-tier selected owned engineer that can build the blueprint and directs
selected engineers of the same or lower tier who cannot build it to assist that engineer. It
does not search for other units. The warning badge opens a custom Claret hover
card explaining that the mixed
selection workflow depends on Claret Hotbuild bindings because standard bindings
block entering the build cursor for mixed engineers. The FAF callback clears those assistants' prior
queues even for Shift placement, as requested; Guard may persist after this
building finishes. It dispatches once per eligible BuildMobile notification;
accepted placement, duplicate notifications, and the actual builder when several
are equally capable are not confirmed by this event. UI-to-simulation ordering
and rejected placements remain unverified. Build 20261129-11 was checked in FAF only for one UEF T1, one UEF T3
and a T3 power generator without Shift; the expanded implementation and Shift
still require a local test match.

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

With Ctrl held, Claret Keyboard's standalone map-wide gunship and fighter
selectors and the on-screen fighter, gunship, and bomber selectors can rearm an
already active Move cursor. The binding must change the selection, leave at
least one unit selected, and clear the cursor. The map-wide bomber selector,
stock FAF bindings, and multifunction presets are unchanged.
Ctrl alone does not start Move, and a newer command mode wins.
Cancellation inside a third-party handler for that same selection cannot
be distinguished from the stock selector clearing the cursor.

Startup placement follows the stock startup sequence and opens the unique
available T1 land factory without issuing a build order. It skips the attempt
after a detected order, an option change during startup, an ambiguous blueprint,
or a changed selection. It cannot distinguish every early player selection from
stock's own selection. UI Party's alternative startup has its own placement.

The FPS selector cycles off, 90, 120 and 144 FPS. It sets `sc_FrameTimeClamp`
to 11.111111, 8.333333 or 6.944444 milliseconds respectively, then
resets it to `0` on disable or session teardown, including a value set by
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
