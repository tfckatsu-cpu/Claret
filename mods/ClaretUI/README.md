# Claret UI 0.2.184

Settings pages open a small, click-through preview next to the menu. **Markers** uses its own diagram and inline icons instead. It uses sample data and follows changes to the visible settings. You can try styles and sizes even when a feature is off. The scale is compressed to fit the preview. The preview closes when you collapse the page or leave the menu.

In **F10 → Claret → UI**, hover over **i** beside a setting in Spending, Engineers or All Rings for details. A **!** explains the Supreme Economy conflict. Older Core builds show these notes inline.

ACU Health and selection details appear only while you control your own army. They are hidden in replays and for observers, even when viewing a player's perspective.

**Show installed ACU upgrades** adds icons along the left edge of the ACU Health panel, normally below it and above it when there is not enough room below. An installed upgrade replaces the icons for its prerequisites. The icons disappear on commander death.

The ACU shield is shown as a dark blue strip along the bottom edge of the health bar.

Child mod of Claret Core: game-interface overlays that Core does not own. The mod fills the `UI` section of the Claret launcher; Core keeps its placeholder until Claret UI is installed.

## Rally routes

Open **F10 → Claret → UI → Map → Rally routes** to show the queued waypoints of your own factories. The overlay appears once Claret has seen a factory in the selection, idle factory list, or game updates. It hides while Shift or native waypoint editing is active and returns after a fresh queue read. It is available while playing your own army.

Choose **Minimalism** or **Ribbon** and adjust line weight, opacity, and the moving highlight independently. The default profile starts with the overlay off. If you used the experimental Claret Rally mod, disable it in the mod manager before starting the match. Claret UI uses your existing Rally settings. If the experimental mod is active, it supplies the overlay and its own menu entry.

The route starts at a fixed point beside the factory footprint, toward the first waypoint. The start marker hides when it would overlap the factory icon or the first waypoint. Lines and waypoint markers are clipped to each view as the camera moves. A leg with an inconsistent camera projection is hidden until its projection is valid. The highlight reaches each waypoint before moving along the next leg.

**Show on minimap** is on by default and can be turned off without hiding routes in the main view. The minimap uses bolder compact lines and markers at full opacity, independent of the main view's opacity and moving highlight. A factory with more than eight Patrol waypoints is omitted from both displays, including its non-Patrol legs and all its markers. This does not change any issued orders.

Ferry legs use soft-edged violet arrows that move toward the drop-off. Turn off **Moving highlight** to keep them still. The minimap always shows stationary arrows. Both styles and the minimap use the game's Ferry icon for each waypoint, with a larger icon at the destination.

A right-click on a ferry beacon sets a load order on the factory. Claret can extend that rally route when its final order's position exactly matches the pickup in a known own transport's Ferry queue. The same match is supported for a final Move, Guard, or Ferry waypoint. Nearby waypoints, ambiguous pickups and unrelated load orders do not count as matches.

## InfoShare

On returning from another focus army, InfoShare waits for FAF to finish updating visible unit data before rediscovering your own work.

The classic view is the default for new and existing profiles. It has a title, a full-height burgundy progress fill and separate lines for the player and work name.

Enable **Work list → Compact style** to put each project on one line with its icon, player, work name and a right-aligned percentage or result. A thin green line tracks progress. Long names are shortened to keep the result visible. Both styles use the same list position, size, transparency and filters.

Use F10 → Claret → UI → InfoShare to toggle the work list and labels above units independently. InfoShare tracks SMD construction, experimental construction and commander upgrades. SMD interceptor readiness remains a separate notification. The list shows up to five rows and scrolls for additional work. The list and map labels fade in and out. Progress fill remains visible at every background transparency setting. The list size, background transparency and map label size can be set independently. Drag the title or the compact handle at the top of the unlocked list to save its position. If the list is disabled or no eligible work remains, an active drag is cancelled without saving. Locking the list makes it pass clicks and wheel input through to the game. Rows for defeated or no longer allied participants are filtered on the next display update; clicking a row rechecks its current participant before moving the camera. Map labels use outlined white text, with separate optional unit icons for experimentals and SMD. Active work is listed first, and results remain for 1.5 seconds before fading out.

Turn off **Show work names in list** to keep just the icon, player and status. Map labels omit player names in both styles. Commander and HQ upgrades always show the work name and status, including when an icon is visible. While InfoShare supplies an ACU upgrade map label, the local FAF Notify ETA label for that upgrade is suppressed. Notify messages remain available to allies and to the local InfoShare fallback.

Left-click a row in the unlocked list to center the main camera on the known work position at the current zoom.

The thumbnail shows sample work even when both displays are off. Samples stay local. Drag the unlocked list in the match to change its saved position.

**General → Which work to show → Show my HQ upgrades** adds your own factory upgrades to T2 and T3 HQs to the enabled displays when **Show my work** is on. It is off by default. Support-factory upgrades and HQs built directly by engineers are excluded. Claret does not send this progress to allies. When enabled after an upgrade has started, selecting the upgrading factory lets InfoShare pick it up.

The list puts active work with the highest completion percentage first. Experimental and SMD construction with measured progress disappears from the list after ten game seconds without growth. A decrease leaves that timer running. The next increase restores the row, including when the rounded percentage on screen stays the same. Map labels continue displaying tracked construction.

Work in all three categories is shared automatically with connected allies while Claret UI is enabled, including with both displays off. The positions of shared work are included when available. The list shows unit and upgrade icons. **General** contains the shared filters. **Work list** contains the list toggle, style, names, lock, size and transparency. **Map labels and icons** contains the map toggle, label size, map icon toggles and missile production labels. Stock FAF Notify can supply experimental and commander events for allies without InfoShare. Stock experimental events are grouped by blueprint because they have no per-unit identifier. Stock Notify provides no SMD construction event. An unfinished structure that disappears is marked interrupted. Stale snapshots expire without implying cancellation.

To detect construction started after a template is issued, InfoShare watches the targets of recently selected owned builders for 60 game seconds. It checks up to eight builders per sample and watches at most 128 at once. Builders not observed through selection, those beyond the limit, or work started after the watch expires may still be missed; this does not change the selection or orders.

Experimental construction, SMD construction and missile production use compact map labels. They show progress, remaining time when available, and missile stock as `×N` where applicable. For construction, Claret estimates remaining time from recent changes in the actual build fraction and includes it in native snapshots and TIS experimental updates. The estimate clears when construction stops making progress.

If TIS omits ETA but continues sending changing progress, Claret can estimate ETA from those updates. Map labels stay within the map edge while the tracked unit position is on screen.

InfoShare exchanges experimental construction progress and positions with allies running TeamInfo Share (TIS) v11. A native Claret row normally takes precedence over a TIS row at the same position with a compatible blueprint; when native progress is missing or stalled and TIS is still advancing, the matching approximate TIS sample is shown instead. Other TIS work remains visible. Claret's TIS progress packets include position and blueprint so another Claret client can recover if it missed the initial packet. TIS v11 omits the blueprint and estimates progress from health. InfoShare keeps the `~` marker and uses the unit's name and icon when it can identify the allied entity or match a single recent FAF Notify start. Otherwise it uses the generic experimental name and icon.

InfoShare checks connected allied recipients when sending. A recipient change restarts the TIS stream with a fresh initialization for the current recipients; a change in enumeration order does not.

Completed land-based strategic missile launchers and T3 strategic missile defenses share their production percentage, ETA for the next missile, stock and position. The **Show missile production labels** option controls Claret's map labels independently of sharing through the native and TIS protocols. A TIS-only silo uses a generic label because its packet does not identify the blueprint. Native map labels at the same position take precedence. When TIS is active locally, it sends its own legacy updates and handles its own silo overlays, which the Claret option does not control. SMD construction and commander upgrades use Claret's own protocol, with stock Notify as a fallback where available.

Reference: installed TeamInfo Share v11 by 4z0t and FAF 3841 lua.nx2, checked 2026-11-21.

## Features

| Feature | Toggle | Source of the behaviour |
|---|---|---|
| ACU Health panel | `ACU Health panel`; adjustable panel size from 50% to 200% | ACU HP Monitor by NITROFIX |
| Better Minimap | Optional zoom auto-hide and border hiding; implemented in Core | ZeP_MiniMapZoom and Extra mini map as references |
| All Rings | `All Rings`; configurable preview keys and range filters | [Rings For All](https://github.com/4z0t/FAF-UI-Mods/blob/develop/Docs/Overview/RingsForAll.md) by 4z0t and Nomander, installed release 7 (2026-11-20) |
| Mass extractors | Show mex panel, map markers and numbered mode | ECO UI Tools (EUT) v11 by 4z0t, installed copy checked on 2026-11-20 |
| Selection Info | Show selection HUD | DynamicSelectionInfo v3 / ReUI module 1.2.0 by Nuggets HotCheese, installed copy checked on 2026-11-20 |
| Engineer Indicators | Tier number and idle state below own T1–T3 engineers; optional far-zoom hiding | Idle Engineers Light v12 by 4z0t, installed copy checked on 2026-11-21 |
| Reveal Positions | Show starting positions | Reveal Positions (legal) v4 by Myxir, Eternal-, Nomander and Erador; installed copy checked 2026-11-20 |
| Notifications | HQ upgrade, ACU upgrade, strategic missile ready; compact or center | FAF 3840 and Strategic Missile Construction Alerts v2 by SonofaMitch |
| Team info, eco panel, score/economy | — | planned |

In **F10 → Claret → UI**, the left column has four headings: **Panels**, **Map**, **Indicators**, and **Communication**. All features are visible without expanding a group. Each opens directly in the right column; select it again to close its settings. Each column ends below its own content, and both share a title bar. **Mex**, **Upgrades**, **Engineers**, and **Idle units** sit together under **Indicators**. **ACU Health** remains a separate panel.

Open **Indicators → Markers** and drag a marker around the sample unit on the left. If markers overlap, click a thumbnail or name on the right to bring that marker to the front. Click the gold or silver star to move it independently. **Reset position** restores only the selected marker's position. Drag a slider to preview the size both on the diagram and beside the slider. Sizes range from 50% to 200% in steps of 5% and default to 100%.

Idle markers, engineer tiers, mex tiers and upgrade arrows each have their own slider. Compatible active builds of Claret QoL and Hotbuild add the assist stars and selection padlock. The two stars have separate positions and share a size. Position and size can be set while markers are off. Without Claret UI, **QoL → Marker size** uses the same saved star and padlock sizes.

On the map, unit markers fade in and out over about 150 ms. The extractor badge and upgrade arrow fade independently, as do the two assist stars. An invalid view or a removed unit releases its markers immediately rather than leaving them on the map.

The ACU Health panel is created once per match. Its toggle preserves the saved position. The standard view shows HP, regeneration per second, and shield charge as a percentage with a blue strip below the health readout. Below 15% health, the border and health bar pulse. Below 5%, red corner brackets pulse twice per cycle. The two levels clear at 17% and 7%, respectively. A positive shield ratio is enough to show the percentage. Identifying an installed shield through its blueprint and enhancements also lets the panel show zero or unavailable charge. The 50–200% size slider updates the panel while dragging and saves the chosen size with the profile. Position is stored in logical units and restored through the UI scale. The displayed panel fits the current frame when possible; a temporary resize does not replace the preferred position. Only a deliberate change to a position axis is saved, preserving the other axis and settings. Clicks without movement and cancelled drags do not write the position. **Lock panel position** disables dragging and lets clicks pass through the HUD. **Reset panel position** restores the default location without changing the size, lock or other settings, even if the panel is hidden.

**Minimalist panel** (off by default) uses thin, unlabeled bars for health and shield. If **Show ACU veterancy** is enabled, five gold segments replace the faction emblems: each completed segment represents an earned level, and the next segment fills as XP grows. The optional upgrade icons and low-health warnings still work. In this view the panel hides on death without a message or breakup animation.

**Show ACU veterancy** (off by default) adds five faction emblems above the health bar. Earned levels light up from the left. The thin blue bar and percentage show progress toward the next level. For example, one bright emblem and 10% mean level 1 with 10% of the XP needed for level 2. At level 5 the bar stays full and reads MAX. Unrecognized factions use a numeric level. It follows the panel's size, visibility, and focused commander. It does not add a marker over the unit. Behaviour reference: DelisAcuVetBar v2 by Deli; no code or assets reused.

The panel identifies commanders through the FAF avatar category API. In the standard view it shows a search message while commander or health data is unavailable. As soon as FAF confirms the commander's death, the standard view removes the health, shield, and veterancy indicators and displays `Skill issue` for two seconds. The panel then cracks along jagged burgundy edges. The shards scatter and fade as they fall over 0.72 seconds, and the panel hides. Switching the focused army resets the tracked commander and restores the panel for the new focus.

### All Rings

Hover over a range setting or change it to see one example at a time. The thumbnail uses the in-game range colors and shows the corresponding center and shortcut. The master switch illustrates the Alt reclaim shortcut. Ring sizes are illustrative. Turning on the minimap repeats the current example there.

Enable the feature under **F10 → Claret → UI → All Rings**. Use the Shift and Ctrl buttons at the top to choose shortcuts for attack and build range independently. Both start on Shift. The attack shortcut previews weapon and intel ranges for the selection and for the unit under the cursor. Hover can show enemy ranges when FAF exposes the unit's blueprint.

The build shortcut previews the selected builders' range at the cursor. When placing a building, All Rings leaves the builder's current range to FAF. If you hold Shift after queuing a move, it shows the range at the last queued destination. With several builders, the displayed circle uses the largest eligible range and the position of that same builder. During queued placement, a builder without a queued move cannot supply either the radius or the center. Repair, reclaim and guard previews still use the chosen builder or its queued destination. Hold Alt with an engineer or factory selected to preview the 28-unit reclaim radius.

The optional **Show transport boarding radius** setting in Advanced draws a purple circle of radius 11 around a transport under the cursor while an engineer, SACU or ACU is selected. On 2026-11-28 the user reported that 11 appeared close to the boarding distance after interrupting pathfinding. This remains an approximate calibration, not a verified threshold; the circle does not indicate whether the transport has room or can accept the selected unit.

**Advanced** starts collapsed. It contains individual weapon and intel filters, the minimap switch, and an option to include footprint and target size in build range. All Rings is off by default. Its settings are saved in the Claret UI profile.

Two switches in the main All Rings settings control the Seraphim ACU's Restoration Field and Rapid Restoration Field. **Preview restoration field range** is on by default and adds a green ring to the attack preview for a selected or hovered commander with the upgrade. **Always show restoration field range** is off by default and draws the ring around the commander even without a selection or preview key. The permanent ring also appears on the minimap if the minimap option is on. The radius comes from the installed upgrade (30 or 35 in FAF 3841). FAF syncs installed upgrades for your army and allies, or all armies when observing. Behaviour reference: Regen Aura Range v1 by Ske.

The user confirmed All Rings in FAF for Claret UI 0.2.38 (build 20261120-41) on 2026-11-20. Individual scenarios and mod combinations were not reported.

Do not run the original mod next to the equivalent Claret UI feature.

## Engineer Indicators

Open **F10 → Claret → UI → Indicators → Engineers** to show tier numbers below your T1–T3 engineers on the main map. Red digits indicate idle engineers and white digits indicate active engineers. Commanders and support commanders are excluded. The indicators start off. At 100%, markers are 18 logical pixels tall. **Hide at far zoom** is enabled by default. Markers fade between 55% and 65% of the camera range as you zoom in or out. A full opacity change takes about 150 ms when the camera snaps. Disable Idle Engineers Light to avoid duplicate markers.

Claret reuses off-screen markers and updates their positions every frame while they are visible. Position and colour updates stop when the markers are fully transparent. Colour checks are spread across frames, targeting an update every 200 ms per visible engineer. The pool adds at most 24 new markers per frame. Roster discovery uses FAF's category selector every two seconds, deferring while a command mode or input capture is active. Existing unit sync data supplements discovery between scans.

**Optimize display** is off by default. Turn it on to draw at most 128 markers at once. Idle engineers have priority, and existing markers are kept first among engineers with the same status. Shown markers follow the camera every frame. Engineers without markers are scanned in batches, with a target sweep of about 200 ms at 60 FPS for 600 engineers. New markers may appear gradually after a fast pan. When the option is switched on during a match, the pool gradually frees excess controls.

**Idle engineers only** is off by default and can be used with or without display optimization. The red marker fades in when FAF reports that an engineer becomes idle and fades out when work starts. Each transition takes about 150 ms. Claret stops checking the engineer's screen position after the marker has faded and continues to sample its idle state in batches.

## Idle units

Enable **ACU** or **Factories** independently to show two yellow Zs just above and slightly to the right of their strategic icons on the main map. The letters have a black outline and no background plate. Both markers share the **Idle ACU / factories** slider under **Markers**. Both switches start off on new profiles. Unfinished or paused factories, passive buildings, and replays are excluded. Claret reads FAF's idle lists and also checks synced factories that the factory list misses; it does not change selection or issue orders.

## Notifications

The thumbnail shows up to three compact cards or one Center message. It uses example alerts when all five categories are off. Samples stay out of the match notification queue.

Experimental completion alerts skip the spawned Novax satellite (`xea0002`) and Othuy (`xsl0402`). The Novax Center and Ythotha still qualify. For a local spawn-menu command, Claret suppresses up to the requested number of matching experimental completions within 1.5 game seconds. FAF identifies these events by blueprint, so an overlapping build of the same type is distinguished only by the total number of completions. The user confirmed the overall result in FAF on 2026-11-21 for build 20261120-105.

The project owner confirmed the 0.2.86 build in FAF on 2026-11-20. Individual scenarios were not specified.

On 2026-11-20 the project owner confirmed SMD notifications in FAF, then confirmed 0.2.88 with the SMD thumbnail. Experimental completion and SMD discovery without selection remain without separate in-game confirmation.

Under **F10 → Claret → UI → Notifications**, enable each event independently. All five switches start off. **Compact** is the default display. It places up to three single-line cards above the lower HUD for four seconds each and saves a 50–200% size setting. **Center** shows one line at a time directly over the map, with a slide and fade lasting 2.6 seconds in total. Both use the FAF UI scale and pass pointer input through to the game. The card grows to fit the complete line and reduces the font size when the available width is too small.

- **HQ upgrade completed** uses the stock FAF completion signal for the player's land, air, and naval T2/T3 HQs. Russian alerts use the short labels «Лэнд», «Аир» and «Флот». The notification uses the stock construction thumbnail and button frame. The event supplies the HQ tier and factory type. The thumbnail uses the player's faction because the event omits the completed unit ID and faction. An HQ built with another faction's technology may therefore show a thumbnail for the player's faction.
- **Commander upgrade completed** uses the player's ACU completion signal and shows a short EN/RU message with the installed enhancement's game icon. Messages are keyed by enhancement ID, with ACU blueprint overrides where needed. Russian messages agree with the upgrade label in gender and number. Seraphim-specific and other unmapped upgrades use their localized game names in a neutral message. If the game lacks a matching texture, the alert shows only the message.
- **Strategic missile ready** uses increases in a known, owned launcher's strategic ammunition, such as `0 → 1` or `1 → 2`. All increases use the same brief readiness message. Launch structures use the silo icon and submarines use the icon with waves. Other launchers show text alone. First readings establish a baseline. The feature uses synced unit IDs, read-only selection observations and selected builders' targets to discover launchers. Ammo is sampled every 0.5 seconds while the switch is on. Completion and launch between samples can cancel out in the count. Coverage of launchers that never appear in those sources depends on FAF's unit sync and awaits live verification.

- **Experimental completed** uses the stock FAF completion signal for the player's experimentals. It shows the localized blueprint name and a construction thumbnail when available.
- **SMD interceptor ready** shows every observed increase in a known, owned T3 strategic defense installation's stock, including rearming after firing. The alert shows the gain, the resulting count and the installation's construction thumbnail when available. Detection uses the same discovery and sampling as strategic missiles. Coverage and net-count limitations apply to both.

The feature is active during a player's own live army view. Its FAF notification subscriptions and missile watcher are scoped to the match. Event sources feed the same display, which owns card timing and animation. Strategic Missile Construction Alerts v2 was consulted for behaviour on 2026-11-20. Claret UI uses its own code and the shared Claret theme.

## Reveal Positions

The thumbnail shows sample names, ratings and faction emblems. You can adjust size and background transparency even when live markers are disabled, dismissed or past their timer.

Enable **F10 → Claret → UI → Reveal Positions** to show fixed enemy starting locations, names, faction icons and army colors. A human player's rating is shown when the lobby provides it. Left-click a label to dismiss it for the match. Choose no automatic hiding or hide at 1, 5 or 10 minutes of game time. The marker size ranges from 50% to 200%. The rounded background is drawn as a single texture for even transparency. Its slider (20% by default for new profiles) leaves the text, icons and army color accent fully opaque. Names and ratings use bold text, and faction icons have a dark outline for contrast over the map. Faction shapes come from the shared Core artwork.

Labels move to a clearer side of the starting point when they would cover a nearby label or icon, or extend past the edge of the view. Each faction icon stays centered on its starting point. When space is tight, the layout uses the position with the least overlap.

Hidden random, balanced and balanced-flex modes mark only public lobby slots with anonymous labels. The markers do not identify occupants or distinguish empty slots from occupied slots. Maps that suppress lobby markers are skipped. A shuffled group with an unresolved friendly start is omitted; the player's own commander can resolve their own start only in the opening seconds. Reveal modes continue to use FAF's display. The feature is off by default and unavailable in replays. Do not enable the original Reveal Positions mod alongside it.

Each marker appears after its starting location first resolves to a screen position. The updated plates and anonymous markers have not been verified in FAF.

## Selection Info

Enable **F10 → Claret → UI → Selection Info → Show selection HUD**. The panel is off by default. Use **Advanced** to choose individual stats. The top line shows unit count, HP, shield and build power. Below it, **Mass/s** and **Energy/s** show net rates, **Mass** and **Energy** show costs, and **Destroyed** and **Reclaimed** show mass totals. Empty groups collapse. If only one pair remains below the summary, the two values share a line. Turn off **Show labels** for numbers only.

For ACUs, costs include installed enhancements and their prerequisites, but not the ACU hull. SACU costs include the blueprint hull price plus active enhancement chains without counting built-in preset enhancements twice. **Destroyed** uses FAF's mass-credit statistic instead of capped veterancy progress; it is the game-provided credit, not a reconstruction of battle history.

**Dynamic display** is enabled by default. Destroyed and Reclaimed appear when the selection's corresponding total is nonzero. Other applicable fields can display zero, such as an empty shield or resource flows that cancel out. With dynamic display disabled, the HUD displays all individually enabled fields, including zeros.

Drag with the left mouse button to save the HUD position. **Lock panel position** disables dragging and makes the HUD click-through. **Panel size** scales both the HUD and its text from 50% to 200% and saves the chosen size. The saved position is independent of the HUD size. **Panel background transparency** adjusts the fill alone from 0% to 100%.

The panel takes a snapshot on each visible selection event and hides when selection is cleared. Health and economy values reflect the last selection event. DPS is outside this build's stat set. Disable DynamicSelectionInfo in the FAF mod manager if using Claret's panel.

## Requirements

Claret Core 0.10.45 or newer and ReUI (Core 1.7.0, UI 1.0.0, Options 1.2.0). Client-side only.

## Spending

Open **F10 → Claret → UI → Panels → Spending**. The panel is off by default. When its player-only view opens or returns, its first visible update reads FAF’s merged unit data; it does not select or enumerate your entire army. The thumbnail uses sample data only. Resizing the game window refits the existing panel without changing your preferred position or the expanded page. A changed viewport or lost input cancels a pending gesture without saving or acting on units. Disable Supreme Economy Next and restart the match before enabling the live panel; when that mod is active only the preview is offered.

Each construction target has one row with its builders, progress, mass and energy. **Upkeep** combines recurring costs into one line. Click it to expand the list by type. Each section shows five rows per page. **Next** cycles through the pages.

**Compact layout** makes the panel narrower and the rows shorter at your current scale. Compare both layouts in the thumbnail. **Lock panel position** hides the grip and prevents dragging while keeping the rows clickable. Both settings are off by default and save independently.

**Panel background transparency** changes in 1% steps from 0% (opaque) to 100% (clear). Both the panel and preview update as you drag the slider. Text, icons and progress bars stay visible, and the rows still accept clicks.

Rates match the negative side of the FAF unit panel: take the larger of requested and consumed per second, then subtract that unit's own production. Only units with a remaining cost count in that column. An ACU using 8 mass and 70 energy while producing 1 and 20 shows **−7** and **−50**. The game reports combined demand, so a builder's own upkeep is included in its project while working. Asterisks flag incomplete data. No blueprint rates or army totals are substituted.

Within each section, shortfalls of at least 0.05/s come first. Rows rank by their larger share of either resource. **Show hover hints** displays the available mouse controls when you hover over the panel title or a row. It is on by default and changes immediately. The settings thumbnail shows a sample project hint when hover hints are on and clicks are enabled. Clicks and row highlighting work in either hint setting.

- Left-click a project to pause the builders and assistants working on that target. Left-click a controllable upkeep row to switch off the active buildings in that group. The panel checks the available commands before acting and leaves your selection alone.
- A verified paused project stays available with a **Paused** label even at zero delivered cost. Left-click again to resume just the units stopped here that still belong to that project. A different target invalidates the old pause record. If the current target cannot be verified, the participant is temporarily excluded; it can return when the same project is confirmed. Self-work with no separate target requires current work evidence. The panel never turns on units that were already off. Its pause records last while the panel is enabled in the current match. Disabling it does not resume units.
- When a project or upkeep group resumes after being paused here, its row keeps its place for up to two game seconds while FAF reports the current rates. The panel adds only reported rates to the totals.
- Right-click a row to select its contributors, Shift + right-click to add them to the selection, or double right-click to zoom in. With a compatible Core or Hotbuild selection service, this explicit roster bypasses QoL map builder/assist/box filtering while leaving native selection and selection locks in effect.
- Drag by the dotted grip or title. The live panel and its rows stay interactive while the Claret menu is open. Recording a key binding temporarily disables both. Releasing the mouse saves the position for both layouts. **Let clicks pass through** makes the entire overlay passive. A hovered group keeps its slot while it exists. If another project replaces it under the pointer, move off the card before clicking again. Active command modes, capture, hidden or nearly transparent UI, observers and replays cannot trigger a selection here.
- The roster learns from UI unit updates, selection, army avatars, idle builders and factories, observed project targets and an optional bounded assistant lookup. A busy unit that never appears in those sources can be absent, especially when enabling mid-game. Select it once to include it. There is no hidden select-all operation or full scoreboard copy.
- Sampling uses the existing FAF UI beat, no more than 128 known IDs per step and at least half a second between completed sweeps. Large armies may update more slowly. At most once per second it checks up to 128 entries per avatar/idle list and asks for assistants of up to 16 owned units, examining no more than 64 returned handles. It does not recursively query the returned units. These limits apply to Lua sampling, not the native engine, the initial roster, sync events, grouping or intentional group clicks. A release event removes an ID from the roster and any partial result; a dead, inaccessible or foreign unit is dropped when sampled. Displayed rates can lag until the next complete sweep, but clicks always recheck ownership and project identity; new work actions also recheck current demand. Switching off removes listeners, sampling and controls.

FAF 3841 (`f643861f`), checked 2026-12-17: `lua/ui/game/unitview.lua`, `units/UEL0001/UEL0001_unit.bp`, `lua/ui/game/orders.lua`, `lua/keymap/misckeyactions.lua` and `lua/sim/Unit.lua`. Construction uses `SetPaused`. Upkeep supports a single unambiguous shield, intel, production or stealth switch. `ToggleScriptBit` receives the previous state; shields have reversed polarity.

Behaviour reference: **Supreme Economy Next v5** by BlueAmulet (credits: MaCielPL, Crotalus, BlueAmulet), installed UID `53757072-656d-6545-636f-6e6f6d790005`, inspected 2026-12-17. This is a separate implementation. No reference-mod code or assets are included. The existing Mex panel and map markers are unchanged. This panel does not infer missing storage from output.

## Mass extractors

In **F10 → Claret → UI → Mex**, turn on **Show mex panel**. **Panel display** switches immediately between **Static** (all seven cells) and **Adaptive** (only cells with mexes). T1 and T2 each have separate idle, paused, and upgrading cells. T3 has only an idle cell. Adaptive mode packs the occupied cells together in their usual order and hides the panel when no cells are occupied. The backdrop exists only while the panel has cells to show. Map marker projection runs independently of the panel's layout and visibility.

Three DDS files from the installed Redux ACU Icons v1 pack by macdeffy identify the tier. The icons display at 36 logical pixels. The installed folder is named ASI Medium. Macdeffy granted reuse with credit in the [Redux Strategic Icons thread](https://forum.faforever.com/topic/2926/redux-strategic-icons). A gold arrow identifies upgrading mexes and the FAF pause mark identifies paused upgrades. Hover over a cell for its controls. Hold the left mouse button over a cell and move the pointer to drag the panel. Releasing the button after a drag saves the position in logical screen units and flushes it to disk. A click still activates the cell. **Lock panel position** disables dragging and saves the lock setting in the profile.

| Cell | Left click | Right click | Ctrl + left | Ctrl + right |
|---|---|---|---|---|
| Idle T1/T2 | Select all | Select on screen | Upgrade all | Upgrade on screen |
| Paused T1/T2 | Select all | Resume all | Select highest progress | Resume highest progress |
| Upgrading T1/T2 | Select all | Pause all | Select highest progress | Pause lowest progress |
| T3 | Select all | Select on screen | Select all | Select on screen |

Each cell shows its count above the mex icon. On paused upgrades, the opaque pause mark is aligned to the green core of the T1 or T2 mex icon. **Panel background transparency** applies to one continuous panel backdrop from 0% to 100%. Cell fills are drawn only at 0% transparency. Icons, counts, and progress tracks stay visible. The panel shows tracks for up to ten upgrades per cell, ordered by progress. Fills grow from the left edge of their own track and remain inside the cell at each panel scale. **Panel size** scales the panel from 50% to 200% in 5% increments and saves the value in the current profile. Use **Markers → Mex tier** to resize map badges independently of the panel. The **Claret UI** category in FAF's hotkey dialog contains the corresponding selection and upgrade commands, including joint T1/T2 commands for active or paused upgrades. Hotkeys dispatch while the panel is enabled. No keys are assigned by default.

**Show map markers** displays an 18-pixel tier badge scaled by the game's UI scale. The tier digit stays white. When an upgrade starts, a thin green line appears at the bottom of the black badge. The green fill rises with progress, leaving a black outline around the digit. Pausing keeps the fill at its current height. Cancelling clears the fill, completing the upgrade shows the new tier, and destroying the extractor removes the badge. The incomplete target receives no separate badge.

Tier badges are enabled by default, including when the panel is disabled; disable **Show map markers** to hide them. FAF projects markers in the primary world view. Live mexes and their upgrade targets remain cached across discovery refreshes. The panel and markers are available for the player's army in a live game. All orders require a click or assigned key press. Background discovery still defers during an active command or input capture; in an empty current command mode its guarded selection leaves the stock command-mode cache untouched. This preserves the mode temporarily cached by the native Alt force-attack cursor.

The installed **ECO UI Tools v11** by 4z0t was inspected on 2026-11-20. Its manifest has no project link or asset permission statement.

## Upgrade indicators

In **F10 → Claret → UI → Indicators → Upgrades**, enable the gold map arrow separately for factories, mass extractors, shields, radars, and sonars. The old mex arrow switch and saved marker position carry over; the other four switches start off. The arrow shares one position across all five types, editable under **Markers**. It uses the game's UI scale independently of the mex tier badges and does not require the mex panel.

The arrow marks the owned building doing the upgrade, including paused upgrades that still have a target. It does not mark a queued upgrade, the replacement under construction, or a factory's regular production. The renderer uses the primary world view in live games. While any type is enabled, it checks up to 128 known structures per 0.2-second sample. It remembers eligible buildings from the player's selection and from FAF's **Upgrade structure under cursor** action, even when the structure never enters the selection. The guarded category scan also runs every two seconds during normal play and refreshes when the switches change. The scan skips the opening 15 game seconds, command mode, and input capture. Like the mex scan, it neither clears nor restores the stock command-mode cache when the current mode is empty. A building that has not otherwise been seen can take longer to appear. A sampling error pauses the arrows until an arrow setting changes; other HUD updates continue. The indicator does not issue orders.

If all enabled arrow types disappear while the rest of the HUD still works, look for `Upgrade indicators sampling failed` in the game log. In build `20261210-8`, arrows could work at first and stop after a tracked building left the list. This was seen in both offline and multiplayer logs and addressed in build `20261211-1`.

The map arrow and mex panel cell icon share the PNG supplied for Claret on 2026-11-20.

Mex census, layout and position logging is off by default. To enable it, turn on diagnostics in **F10 → Claret → Core** with ReUI developer mode enabled. This does not change the panel or map markers.
