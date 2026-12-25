# Claret Exact Reclaim (experimental)

**A dot means one actual reclaimable prop.** Zooming out never replaces wrecks with a grid sum or moves a marker to an average location. See where the mass is, not a dot in the empty space between two wrecks.

## Try it

1. Copy **this entire folder**, named `ClaretReclaim`, into your FAF user mods directory (or extract the install ZIP there). Check that `mods/ClaretReclaim/mod_info.lua` exists: no extra nested folder. It does not replace ClaretUI, ClaretCore, or any of their files; no ReUI dependency.
2. Disable **ReUI.Reclaim** for this comparison, then enable **Claret Exact Reclaim (experimental)** in the game's Mod Manager before starting a replay or game. If both are enabled, Claret leaves ReUI's hooks and settings alone.
3. Use your existing **Toggle reclaim labels** bind (normally **Alt+R** on the default FAF keymap), hold **Ctrl+Shift**, or enter the normal reclaim-order cursor. These are alternate ways to see the same data. The mod never issues an order, changes selection or grabs mouse input.
4. Pan across a field, zoom out, then point between two nearby wrecks. **Dots** mark the supplied XYZ. **Numbers** go next to dots when they fit. In dense scenes, the HUD shows **mass in the view's ground footprint** and **drawn dots / all known props there**. The aggregate is never drawn as if it were a wreck. The pointer line identifies up to three real objects in a small box around the pointer and shows the remaining count; it also works on objects below the label filter or outside the dot budget.
5. In **Options → Interface (UI) → Claret: exact reclaim**, adjust the dot limit (32–1024, default 256 per view), minimum dot mass, font size, pointer inspector, or auto-show for reclaim orders. To restore vanilla, disable the mod before the next game. No changes to existing bind assignments.

Colors distinguish low (<100 M), medium (100–499.99 M), and high (≥500 M) wrecks; high values also get bigger dots. Values are formatted to at most two decimals, not rounded in the index. Up to 96 numeric captions per view share screen space without overlapping one another; an unlabelled dot is still an individual object. Caps select by highest mass, then lowest entity ID. Even when fewer dots fit, totals include all synced objects in the footprint and playable area **before** the filter or cap. Identical projected positions can cover each other; the inspector distinguishes them without inventing a position.

## Scope of the display

- Only mass and location already delivered by FAF's normal UI reclaim feed are used. The game generally removes UI labels when a prop's remaining mass drops under 10. This is not a scanner of all simulation props, a line-of-sight test, a team-specific economy total, or a readout of reclaim energy.
- The reported area is the ground quadrilateral beneath the four corners, clipped to the current playable area. Terrain/occlusion and projected screen pixels are not the same as the ground footprint. If the footprint cannot be measured, the overlay says so rather than showing the whole map.
- Both Home/End split views use their own viewport. A separate secondary monitor, native GPU rendering, free-camera extremes and native replay seeks are not certified. A detected backward tick discards future records; until a fresh session the HUD explicitly labels totals as **only data received since the rewind**. It cannot reconstruct records the engine has not sent again.
- Data/coverage refresh at about 10 Hz while shown. During sustained camera movement the bounded dot selection reprojects up to about 30 Hz; the HUD withholds a stale total during intermediate projections. New controls are created in small batches. Fast motion can show brief lag; this is not frame-perfect tracking or a measured FPS improvement. The pointer box is seven logical pixels either side, converted once for UI scale.
- All controls are click-through; the overlay hides with the stock HUD. Presentation is independent of the old ClaretUI grid prototype and is not a Vault release.

## Quick native acceptance check

On the **same replay, time, camera, scale and resolution**, compare this mod first, then ReUI.Reclaim in a separate run. Check a close wreck pair, a crowded field at maximum zoom, pointer detail, split/unsplit, HUD hide/restore, a pause and a backward seek. Look for wrong anchors, stale wrecks, clipped labels and hitching. A screenshot measures readability; for performance compare frame times or a profiler trace (and report settings), not label count alone.
