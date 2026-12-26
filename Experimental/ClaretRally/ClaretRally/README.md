# Claret Rally 0.1.13 (experimental)

A temporary, opt-in Core add-on for visible **known own-factory rally queues**.

Enable Claret Core (0.10.46+ with UID `claret-core-067`), ReUI and Claret Rally. In a new player match, open **F10 → Claret → Rally routes** and enable **Always show rally routes**. The default is off. No separate ReUI options page, orders, selection changes, simulation access, replay/observer display or minimap drawing.

- Angular points and translucent colored ribbons show the actual factory queue in its reported order. The larger segmented waypoint is its last destination. A soft moving highlight follows the links; a patrol circuit has its own continuous flow, separate from the approach. Turn the flow off independently. 0.1.5 retires only old white glow controls when the projected route/camera changes, keeping stationary animation pooled. Change the line width (1×, 1.5×, 2.25×; middle default) and opacity independently of the point geometry. The stock selected-factory mesh and Shift command graph are not modified. While Shift, the native command graph or a reported order drag is active, Rally briefly steps aside completely so native points and lines remain unobstructed. It fades back in after release and a fresh native queue sample. If the sim is paused and no stock beat arrives, one safe UI-frame read after the graph/drag exit or a delivered selection refreshes the route; there is no continuous frame-based factory scan. Ordinary enable/disable and HUD transitions use a short 150 ms fade; rapid toggles reverse the fade. Native order editing and unsafe ownership loss destroy the owned visual controls immediately, not gradually. Only genuinely visible current route controls are reused.
- Known factories come from your actual selections, idle factory handles and already delivered UnitData. They remain tracked when busy or deselected. A previously unseen, already busy factory may not appear until it is observed. No full army enumeration or hidden selection.
- Native Move, Attack, Patrol and AggressiveMove queue entries with valid positions are accepted. An empty queue clears the route; an unsupported or malformed queue hides that whole route instead of guessing links or displaying a fake last point. A moved or reordered point is reflected from the next native queue snapshot, even if its factory is unselected. No reliance on raw mouse events. Native drag-cancellation/provisional record delivery is not independently established; the overlay mirrors the queue the UI reports, with no synthetic append or saved ghost points.
- Drawn lines are **straight connectors between native order positions**, not a prediction of pathfinding. The stock unthrottled UI beat samples retained factory queues; actual map projection and rendering use every visible UI frame, independently for split primary views. HUD hide/observer/foreign focus/disabled state retires the owned display; returning to own focus seeds again. No native FPS claims.

Caps protect dense screens: 256 observed factory records, at most 64 queue entries per factory, 384 admitted markers including origins (whole routes only). A queue/route budget or discovery capacity is reported rather than silently presenting a truncated route as complete.

## Route legend

- Land = rose, air = blue, naval = teal, unknown domain = gray.
- Move follows the domain color; Attack = bright red, AggressiveMove = deeper red, Patrol = lavender. The origin stays domain-colored. Only actual delivered positions are drawn; the patrol return joins the last node to the first Patrol node (no additional waypoint or inferred attack target).
- Tech 1 = single rail, tech 2 = double rail, tech 3 = triple rail; unknown tech uses a plain line. Your width setting still applies. The screen renderer uses one body bitmap per leg; very long diagonals may make the width choices converge due to native UV clamping. The older native world-line backend approximates the rail effect.
- 0.1.6 removes the number toggle and all waypoint numbering; your old stored preference is left alone. Coverage warnings remain.
- 0.1.7 adds a short red retracting trace only for a previously displayed route when the UI can still prove its exact own factory handle is dead. No markers or flow remain on that trace. A removed handle, missing lookup, transfer, empty route or other uncertainty removes the normal route without a death effect. The trace lasts at most 320 ms and disappears immediately if the camera changes after it starts, or if the view, HUD, focus or graph ownership is lost.

## Simple in-game check

1. Enable the feature. Set a rally point for a factory, deselect it → route stays visible.
2. Hold Shift and add two rally points → only native order markers are visible while editing. Release Shift → one ordered route with a larger ring on its last point.
3. Move or delete an existing waypoint without reselecting the factory, then zoom and unzoom → only the current route updates; no static screen snapshot or old waypoint. Cancel a drag → no retained extra point once the native queue settles.
4. Change width, opacity, highlight; zoom/pan, split/restore and hide/show HUD → anchors stay attached to the map, settings apply, no overlay steals input.
5. Set rally positions for land/air/naval and tech 1/2/3 factories (including support factories) → actual domain colors and rail counts; try different widths. Only actual reported commands get order colors.
6. Destroy a visible own factory → its ordinary route disappears; a short red trace appears only when the UI positively confirms the same factory is dead, then vanishes. Transfer a factory, hide the HUD or disable the feature → no death trace.

This is a test build, not a Vault release. The 0.1.1 native log identified the visibility failure: the route was found but this client had no `UI_DrawLine` binding. 0.1.2 uses a click-through MAUI screen-space line renderer whenever native drawing/shape support is missing. Both paths use the same actual route, points, fade and settings. In 0.1.3, the first visible marker no longer uses numeric `table.concat` (the native LuaPlus library rejects numbers there); exact numeric UV fields are compared instead. 0.1.4 destroys obsolete line, point, number and status controls instead of hiding them for indefinite reuse; graph/drag transitions detach the display and recreate it from a fresh queue after release. This prevents a native recursive ancestor Show from resurrecting an old screen snapshot. The optional native color-mask binder retains the normal theme tint path when available; missing/failed tint uses baked current Core role colors. A partial failure inside a foreign/native tint setter may affect the exact color, not the route or opacity. An actual incomplete-route warning is required. Native operation errors now log bounded stage/class and recognized safe standard details, never arbitrary raw exception content. The fallback projects the endpoints each visible UI frame, clips to the view, and uses pooled transparent diagonal or solid bitmaps with initial logical widths 2/3/4.5 pixels before UI scale (not native world-line thickness); extreme spans may make the thinnest diagonal slightly wider. No inferred line when a native endpoint projection is unavailable. The game log retains bounded `[Claret Rally]` stage/count diagnostics, including the selected backend and actual screen strokes, with no unit IDs, positions or player data. Native engine input, drawing, settings persistence and performance still need real FAF confirmation.


### Camera movement check (0.1.8)

1. Give a factory a two-point patrol, release Shift, and deselect it.
2. Pan across the map and zoom in and out by a few notches. Watch the final ring, the white pulse, and the connecting lines: they should move with the ground, with no copy left at the old screen position.
3. Move or cancel a point with Shift, then release it. Only the current route should reappear. A delivered Attack should be bright red; attack-move is a darker red, while Patrol stays purple.

The renderer change was checked on host fixtures; the player's next in-game retest is the visual acceptance check.


Patrol check: give a factory an initial Move waypoint and at least three Patrol waypoints. The return goes from the last one to the first Patrol waypoint, not to the initial Move or the factory. Move or cancel a point with Shift, then release Shift: the return must follow the actual new route. A single terminal Patrol waypoint has no return line. An earlier Attack has an ambiguous native target type; that combination remains open.


### 0.1.10 visual check

Waypoints use original beveled neutral masks (tinted by the existing palette), and the wider ribbons have soft boundaries and luminous center rails. The feathered flow uses a single generated texture atlas with transparent gradients along and across the route. It returns around a confirmed patrol independently of its approach instead of cycling through the factory. The width and opacity controls retain their existing settings; no change to camera refresh frequency. The exact native visual appearance remains for in-game testing.


### 0.1.11 style

The **Route style** selector cycles between **Minimalism** (the exact previous 0.1.10 art) and **Ribbon** (native-inspired, broad translucent filled strips with soft seams and subtle tier ridges). The same points, palette, patrol loop, flow, opacity and width settings apply. Ribbon uses the textured projected renderer even when native world lines exist, because world-line calls do not expose material textures. Style is saved; changing it immediately retires the previous owned display and redraws only the current route.


### 0.1.12: calibrated ribbon material

Ribbon now has a flat center, softer side light and a broader feather calibrated from the native selected/highlighted orderline appearance. Width, transparency and the existing palette are still user-controlled. Patrol and AggressiveMove have a continuous colored field with a quieter interior; flow brightens the actual command/domain hue through a directional, feathered veil, not an isolated white spot. Move/approach and the patrol loop retain their independent timing. Minimalism, route geometry, points and saved settings are unchanged. The native game's underlying terrain, world-space spline and separate bloom pass cannot be reproduced by the projected UI bitmap alone.


### 0.1.13: native raster safety follow-up

Reports of an oversized white pulse and retained terminal glyph on the screen renderer led to a single guarded publication and retirement path for every projected bitmap. Minimalism temporarily uses the previously established short line-mask pulse instead of the large white ellipse atlas; the user's saved style, flow and other options, queue, waypoint artwork and patrol phases remain intact. Ribbon retains its calibrated material and tinted sheen under the same safety guard. Invalid actual native layout or texture state retires the owned view rather than showing an unsafe rectangle. The game itself has not yet been rerun with this build.
