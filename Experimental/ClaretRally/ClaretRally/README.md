# Claret Rally 0.1.1 (experimental)

A temporary, opt-in Core add-on for visible **known own-factory rally queues**.

Enable Claret Core (0.10.46+ with UID `claret-core-067`), ReUI and Claret Rally. In a new player match, open **F10 → Claret → Rally routes** and enable **Always show rally routes**. The default is off. No separate ReUI options page, orders, selection changes, simulation access, replay/observer display or minimap drawing.

- Small points and a soft rose line show the actual factory queue in its reported order. The larger ring is its last destination. A subtle moving highlight follows the links; turn it off independently. Numbers are off by default. Change the line width (1×, 1.5×, 2.25×; middle default) and opacity independently of the point geometry. The stock selected-factory mesh and Shift command graph are not modified. While Shift, the native command graph or a reported order drag is active, Rally briefly steps aside completely so native points and lines remain unobstructed. It fades back in after release and a fresh native queue sample. If the sim is paused and no stock beat arrives, one safe UI-frame read after the graph/drag exit or a delivered selection refreshes the route; there is no continuous frame-based factory scan. Ordinary enable/disable and HUD transitions use a short 150 ms fade; rapid toggles reverse the fade. Native order editing and any unsafe ownership loss hide immediately, not gradually.
- Known factories come from your actual selections, idle factory handles and already delivered UnitData. They remain tracked when busy or deselected. A previously unseen, already busy factory may not appear until it is observed. No full army enumeration or hidden selection.
- Native Move, Patrol and AggressiveMove queue entries with valid positions are accepted. An empty queue clears the route; an unsupported or malformed queue hides that whole route instead of guessing links or displaying a fake last point. A moved or reordered point is reflected from the next native queue snapshot, even if its factory is unselected. No reliance on raw mouse events. Native drag-cancellation/provisional record delivery is not independently established; the overlay mirrors the queue the UI reports, with no synthetic append or saved ghost points.
- Drawn lines are **straight connectors between native order positions**, not a prediction of pathfinding. The stock unthrottled UI beat samples retained factory queues; actual map projection and rendering use every visible UI frame, independently for split primary views. Hud hide/observer/foreign focus/disabled state retires or hides the owned display; returning to own focus seeds again. No native FPS claims.

Caps protect dense screens: 256 observed factory records, at most 64 queue entries per factory, 384 admitted markers including origins (whole routes only), 96 optional number labels per view. A queue/route budget or discovery capacity is reported rather than silently presenting a truncated route as complete. Label collision may hide only a number, not its point or drawn line.

## Simple in-game check

1. Enable the feature. Set a rally point for a factory, deselect it → route stays visible.
2. Hold Shift and add two rally points → only native order markers are visible while editing. Release Shift → one ordered route with a larger ring on its last point.
3. Move or delete an existing waypoint without reselecting the factory → actual route updates, no appended ghost. Cancel a drag → no retained extra point once the native queue settles.
4. Change width, opacity, highlight and numbering; zoom/pan, split/restore and hide/show HUD → anchors stay attached to the map, settings apply, no overlay steals input.
5. Destroy/transfer a factory or disable the feature → its own lines disappear without touching stock orders or other mods.

This is a diagnostic test build, not a Vault release. The prior 0.1.0 native test reported no visible overlay despite actual enabled options and a visible stock destination in a running game. The cause is not yet established. The game log now includes bounded `[Claret Rally]` count/state summaries (startup, native graph, discovery, accepted/rejected queues, renderer attachment and actual projected markers; no unit IDs, positions or player data). Native engine input, drawing, settings persistence and performance still need real FAF confirmation.
