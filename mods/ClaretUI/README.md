# Claret UI — test build 0.2.138

**Show installed ACU upgrades** adds icons below the left edge of the ACU Health panel. An installed upgrade replaces the icons for its prerequisites. The icons disappear on commander death.

The ACU shield is shown as a dark blue strip along the bottom edge of the health bar.

Child mod of Claret Core: game-interface overlays that Core does not own. The mod fills the `UI` section of the Claret launcher; Core keeps its placeholder until Claret UI is installed.

## InfoShare

The InfoShare panel title follows the selected interface language during the match.

Use F10 → Claret → UI → InfoShare to toggle the work list and labels above units independently. InfoShare tracks SMD construction, experimental construction and commander upgrades. SMD interceptor readiness remains a separate notification. The list shows up to five rows and scrolls for additional work. The list and map labels fade in and out. Progress fill remains visible at every background transparency setting. The list size, background transparency and map label size can be set independently. Drag the header to save the list position. Locking the list makes it pass clicks and wheel input through to the game. Map labels use outlined white text, with separate optional unit icons for experimentals and SMD. Active work is listed first, and results remain for 1.5 seconds before fading out.

Turn off **Show work names in list** for a single line with the available icon, player name and progress or result. While InfoShare supplies an ACU upgrade map label, the local FAF Notify ETA label for that upgrade is suppressed. Notify messages remain available to allies and to the local InfoShare fallback.

Left-click a row in the unlocked list to center the main camera on the known work position at the current zoom.

The list puts active work with the highest completion percentage first. Experimental and SMD construction with measured progress disappears from the list after ten game seconds without growth. A decrease leaves that timer running. The next increase restores the row, including when the rounded percentage on screen stays the same. Map labels continue displaying tracked construction.

Work in all three categories is shared automatically with connected allies while Claret UI is enabled, including with both displays off. The positions of shared work are included when available. The list shows unit and upgrade icons. The display toggles, position lock and appearance sliders are in the main settings, with filters and map icon toggles under Advanced. Stock FAF Notify can supply experimental and commander events for allies without InfoShare. Stock experimental events are grouped by blueprint because they have no per-unit identifier. Stock Notify provides no SMD construction event. An unfinished structure that disappears is marked interrupted. Stale snapshots expire without implying cancellation.

To detect construction started after a template is issued, InfoShare watches the targets of recently selected owned builders for 60 game seconds. It checks up to eight builders per sample and watches at most 128 at once. Builders not observed through selection, those beyond the limit, or work started after the watch expires may still be missed; this does not change the selection or orders.

Experimental construction, SMD construction and missile production use compact map labels. They show progress, remaining time when available, and missile stock as `×N` where applicable. For construction, Claret estimates remaining time from recent changes in the actual build fraction and includes it in native snapshots and TIS experimental updates. The estimate clears when construction stops making progress.

If TIS omits ETA but continues sending changing progress, Claret can estimate ETA from those updates. Map labels stay within the map edge while the tracked unit position is on screen.

InfoShare exchanges experimental construction progress and positions with allies running TeamInfo Share (TIS) v11. A native Claret row normally takes precedence over a TIS row at the same position with a compatible blueprint; when native progress is missing or stalled and TIS is still advancing, the matching approximate TIS sample is shown instead. Other TIS work remains visible. Claret's TIS progress packets include position and blueprint so another Claret client can recover if it missed the initial packet. TIS v11 omits the blueprint and estimates progress from health. InfoShare keeps the `~` marker and uses the unit's name and icon when it can identify the allied entity or match a single recent FAF Notify start. Otherwise it uses the generic experimental name and icon.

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

In **F10 → Claret → UI**, the left column lists feature groups. Selecting a group keeps that column the same width and expands the right side to show the group's settings. Select the same group again to collapse the right side. Each column ends below its own content, and both share a title bar.

The ACU Health panel is created once per match. Its toggle preserves the saved position. The panel shows HP, regeneration per second, and shield charge as a percentage. The upper blue strip represents the charge. Below 15% health, the border and health bar pulse. Below 5%, red corner brackets pulse twice per cycle. The two levels clear at 17% and 7%, respectively. The HP readout stays visible throughout. A positive shield ratio is enough to show the percentage. Identifying an installed shield through its blueprint and enhancements also lets the panel show zero or unavailable charge. The 50–200% size slider updates the panel while dragging and saves the chosen size with the profile. Panel size is independent of the game's UI scale. Position is stored in logical units and restored through the UI scale. **Lock panel position** disables dragging and lets clicks pass through the HUD. The lock is saved in the profile.

**Show ACU veterancy** (off by default) adds a gold progress strip inside ACU Health. Each earned level adds one faction emblem inside the strip; an unrecognized faction uses a number instead. The fill shows progress to the next level and stays full at level 5. It follows the panel's size, visibility, and focused commander. It does not add a marker over the unit. Behaviour reference: DelisAcuVetBar v2 by Deli; no code or assets reused.

The panel identifies commanders through the FAF avatar category API and shows a search message while commander or health data is unavailable. As soon as FAF confirms the commander's death, the panel removes the health, shield, and veterancy indicators and displays `Skill issue` for two seconds. The panel then cracks along jagged burgundy edges. The shards scatter and fade as they fall over 0.72 seconds, and the panel hides. Switching the focused army resets the tracked commander and restores the panel for the new focus.

### All Rings

Enable the feature under **F10 → Claret → UI → All Rings**. Use the Shift and Ctrl buttons at the top to choose shortcuts for attack and build range independently. Both start on Shift. The attack shortcut previews weapon and intel ranges for the selection and for the unit under the cursor. Hover can show enemy ranges when FAF exposes the unit's blueprint.

The build preview shows the range of selected builders at the cursor. It moves to the builder or its queued destination while placing a building or issuing a repair, reclaim or guard order. Hold Alt with an engineer or factory selected to preview the 28-unit reclaim radius.

The optional **Show transport boarding radius** setting in Advanced draws a purple circle of radius 11 around a transport under the cursor while an engineer, SACU or ACU is selected. On 2026-11-28 the user reported that 11 appeared close to the boarding distance after interrupting pathfinding. This remains an approximate calibration, not a verified threshold; the circle does not indicate whether the transport has room or can accept the selected unit.

**Advanced** starts collapsed. It contains individual weapon and intel filters, the minimap switch, and an option to include footprint and target size in build range. All Rings is off by default. Its settings are saved in the Claret UI profile.

The user confirmed All Rings in FAF for Claret UI 0.2.38 (build 20261120-41) on 2026-11-20. Individual scenarios and mod combinations were not reported.

Do not run the original mod next to the equivalent Claret UI feature.

## Engineer Indicators

Open **F10 → Claret → UI → Engineer Indicators** to show tier numbers below your T1–T3 engineers on the main map. Red digits indicate idle engineers and white digits indicate active engineers. Commanders and support commanders are excluded. The indicators start off. **Indicator size** ranges from 50% to 200% and uses the game's UI scale. At 100%, markers are 18 logical pixels tall. **Hide at far zoom** is enabled by default. Markers fade between 55% and 65% of the camera range as you zoom in or out. A full opacity change takes about 150 ms when the camera snaps. Disable Idle Engineers Light to avoid duplicate markers.

Claret reuses off-screen markers and updates their positions every frame while they are visible. Position and colour updates stop when the markers are fully transparent. Colour checks are spread across frames, targeting an update every 200 ms per visible engineer. The pool adds at most 24 new markers per frame. Roster discovery uses FAF's category selector every two seconds, deferring while a command mode or input capture is active. Existing unit sync data supplements discovery between scans.

Discovery reports setup or cleanup failures and does not use a failed scan. FAF does not expose the prior selection-suppression state, so compatibility with nested selection suppression by other mods cannot be guaranteed.

**Optimize display** is off by default. Turn it on to draw at most 128 markers at once. Idle engineers have priority, and existing markers are kept first among engineers with the same status. Shown markers follow the camera every frame. Engineers without markers are scanned in batches, with a target sweep of about 200 ms at 60 FPS for 600 engineers. New markers may appear gradually after a fast pan. When the option is switched on during a match, the pool gradually frees excess controls.

**Idle engineers only** is off by default and can be used with or without display optimization. The red marker fades in when FAF reports that an engineer becomes idle and fades out when work starts. Each transition takes about 150 ms. Claret stops checking the engineer's screen position after the marker has faded and continues to sample its idle state in batches.

## Notifications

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

Enable **F10 → Claret → UI → Reveal Positions** to show enemy starting locations, names, faction icons and army colors. Left-click a label to dismiss it for the match. Choose no automatic hiding or hide at 1, 5 or 10 minutes of game time; the default is no automatic hiding. The marker size slider saves a scale from 50% to 200% and updates markers immediately. Faction marks use #2C9FC8 for UEF, #68AB4D for Aeon, #FF0000 for Cybran, and #FFBE2C for Seraphim. The shapes come from the shared Core artwork. The dark background behind the text only has an independently saved 0–100% transparency slider, defaults to 100% transparent, and changes while dragging. A thicker underline shows the army color. Labels use Nunito through the shared Claret theme; text, icon and underline positions are rounded to screen pixels at fractional scales. Text rendering at different scales still needs in-game verification. Hidden random, balanced and balanced-flex spawns produce no speculative markers; reveal variants use the game display. Disabled by default; unavailable in replays. Do not enable the original Reveal Positions mod at the same time. The user confirmed the overall result in FAF on 2026-11-20 for Claret UI 0.2.80; individual scenarios were not specified.

Each marker appears after its starting location first resolves to a screen position.

## Selection Info

Enable **F10 → Claret → UI → Selection Info → Show selection HUD**. The panel is off by default. Individual stat switches are under **Advanced**, which starts collapsed. Values are grouped into resources, costs, results and combat, with an optional unit count. The panel collapses empty groups and columns. **Show labels and headings** switches to a numbers-only display. Stat captions use the shared 14-unit text size. The HUD displays Destroyed, Reclaimed, and HP in English and Уничтожено, Собрано, and ХП in Russian. The value colors use the shared theme's bright HUD palette. Health is green, mass is light green, energy is yellow, shields are cyan, and mass destroyed is red.

**Dynamic display** is enabled by default. Destroyed and Reclaimed appear when the selection's corresponding total is nonzero. Other applicable fields can display zero, such as an empty shield or resource flows that cancel out. With dynamic display disabled, the HUD displays all individually enabled fields, including zeros.

Drag with the left mouse button to save the HUD position. **Lock panel position** disables dragging and makes the HUD click-through. **Panel size** scales both the HUD and its text from 50% to 200% and saves the chosen size. The saved position is independent of the HUD size. **Panel background transparency** adjusts the fill alone from 0% to 100%.

The panel takes a snapshot on each visible selection event and hides when selection is cleared. Health and economy values reflect the last selection event. DPS is outside this build's stat set. Disable DynamicSelectionInfo in the FAF mod manager if using Claret's panel.

## Requirements

Claret Core 0.10.42 or newer and ReUI (Core 1.7.0, UI 1.0.0, Options 1.2.0). Client-side only.

## Mass extractors

If mex discovery or its cleanup fails, the current manual action is aborted and the failure is logged. When selection or suppression state is unknown, the cached command mode is not restarted. FAF's shared command-mode cache and inaccessible prior suppression state still prevent a general guarantee for nested operations or other mods.

In **F10 → Claret → UI → Mex Overhaul**, turn on **Show mex panel**. **Panel display** switches immediately between **Static** (all seven cells) and **Adaptive** (only tiers with mexes). Adaptive mode hides the panel when no mexes are present and resizes immediately as tiers appear or disappear. Cells are created only for tiers included in the current layout. The backdrop exists only while the panel has cells to show. Map marker projection runs independently of the panel's layout and visibility in adaptive mode. T1 and T2 each show idle, paused, and upgrading cells. T3 has only an idle cell. Three DDS files from the installed Redux ACU Icons v1 pack by macdeffy identify the tier. The icons display at 36 logical pixels. The installed folder is named ASI Medium. Macdeffy granted reuse with credit in the [Redux Strategic Icons thread](https://forum.faforever.com/topic/2926/redux-strategic-icons). A gold arrow identifies upgrading mexes and the FAF pause mark identifies paused upgrades. Hover over a cell for its controls. Hold the left mouse button over a cell and move the pointer to drag the panel. Releasing the button after a drag saves the position in logical screen units and flushes it to disk. A click still activates the cell. **Lock panel position** disables dragging and saves the lock setting in the profile.

| Cell | Left click | Right click | Ctrl + left | Ctrl + right |
|---|---|---|---|---|
| Idle T1/T2 | Select all | Select on screen | Upgrade all | Upgrade on screen |
| Paused T1/T2 | Select all | Resume all | Select highest progress | Resume highest progress |
| Upgrading T1/T2 | Select all | Pause all | Select highest progress | Pause lowest progress |
| T3 | Select all | Select on screen | Select all | Select on screen |

Each cell shows its count above the mex icon. On paused upgrades, the opaque pause mark is aligned to the green core of the T1 or T2 mex icon. **Panel background transparency** applies to one continuous panel backdrop from 0% to 100%. Cell fills are drawn only at 0% transparency. Icons, counts, and progress tracks stay visible. The panel shows tracks for up to ten upgrades per cell, ordered by progress. Fills grow from the left edge of their own track and remain inside the cell at each panel scale. **Panel size** scales the panel from 50% to 200% in 5% increments and saves the value in the current profile. **Map marker size** scales the numbered overlay from 50% to 200% independently of the panel. The **Claret UI** category in FAF's hotkey dialog contains the corresponding selection and upgrade commands, including joint T1/T2 commands for active or paused upgrades. Hotkeys dispatch while the panel is enabled. No keys are assigned by default.

**Show map markers** displays the same 18-pixel tier badges as Engineer Indicators, scaled by the game's UI scale. The digit is white when the mex has no upgrade in progress and red during an upgrade, including when paused. A green line under the badge shows upgrade progress. **Show upgrade indicator** independently enables a gold arrow for active and paused upgrades. Both marker options work with the mex panel disabled; turning off the tier badges leaves an arrow-only mode. Tier badges are enabled by default, including when the panel is disabled; disable **Show map markers** to hide them. The incomplete target receives no separate badge. Completion shows the new tier in white, cancellation returns the source digit to white, and destruction removes the marker. FAF projects markers in the primary world view. Live mexes and their upgrade targets remain cached across discovery refreshes. The panel and markers are available for the player's army in a live game. All orders require a click or assigned key press.

The installed **ECO UI Tools v11** by 4z0t was inspected on 2026-11-20. Its manifest has no project link or asset permission statement. The gold upgrade arrow uses the PNG supplied for Claret on 2026-11-20. The panel and map markers share the same transparent texture.
