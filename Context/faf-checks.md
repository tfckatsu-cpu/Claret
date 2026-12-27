# FAF verification by build

Compare the session's `[Claret][build]` line with `Version` and `BuildStamp` in the [selected tree](README.md#pick-the-target-first). A matching mod version or Vault UID alone is insufficient. A newer build does not inherit a pass or a failure.

## Recorded observations

The sessions below ran FAF 3841 (`f643861f`) and ReUI 1.4.1. The date is when the evidence was checked. `Player` means a reported result; `Log` means the game recorded an event. Neither a startup line nor a passing local test establishes that a control worked.

| Checked | Mod and version | BuildStamp | Scenario | Result and evidence | What remains unknown |
|---|---|---|---|---|---|
| 2026-12-26 | Hotbuild 0.10.115 | `20261226-4` | Restart the offline x64 match and repeat Tab, including a selection starting with T2 `uaa0104`. | **Failed · Player + Log.** `offline-1798299279701576200-13.log:1812,1926,2395,2420,2628–2661` shows 16 `chord=nil` first presses and only Transport cursors. The player reported recovery without another restart. Lines 2666–2668 show keymap and template refresh activity. | The trace reached its limit before recovery. The log does not identify which code last installed the map. See the [ReUI reload path](hotbuild-rules.md#transports-and-map-communication-01050-2026-11-21). |
| 2026-12-26 | Hotbuild 0.10.115 | `20261226-3` | Offline x64 `51b37d2-dirty`, scale 185. Press Tab twice for Transport → Ferry route. | **Observed · Player + Log.** The player confirmed both worked. `offline-1798299279701576200-13.log:1,837,952,961,1430,1680–1715` shows six pairs with explicit Tab and matching world cursor identifiers two frames later. The first units included `xsa0104` (T2). | Earlier failure not established. No chord recovery was used. This observation does not verify the subsequent trace cleanup in `20261226-4`. |
| 2026-12-16 | Hotbuild 0.10.100 | `20261216-3` | Preset editor, building and unit overviews, and green Aeon tiles. | **Observed · Player.** The player confirmed the changes after reporting the incorrect Aeon tint. Offline log `offline-1797380228272537500-1.log:9070` identifies the corrected build. | Individual scales and languages were not reported. |
| 2026-12-14 | Hotbuild 0.10.97 | `20261214-5` | Keyboard: Claret/FAF tabs, dynamic color legend and assignment header. | **Observed · Player.** The player confirmed all three worked in FAF. Log `offline-1797216809834979200-4.log` records this build at line 2998. | Exact chords, languages, scales and persistence were not reported. |
| 2026-12-14 | Hotbuild 0.10.95 + Core 0.10.45 | `20261214-3` / `20261214-1` | FAF layout and the FAF / Technical keyboard pickers. | **Observed · Player.** The player confirmed the layout and both pickers worked. Log `offline-1797213885458080700-3.log` records Hotbuild `20261214-3` at line 868. | Individual commands, persistence, languages, scales and exact tested inputs were not reported. |
| 2026-12-13 | QoL 0.1.16 | `20261213-11` | Turn off land priority and hover over all three methods. | **Observed · Player.** Standard showed the whole group, Mouse wheel showed all types, aircraft and ships, and Direction showed all types to the right and the chosen type to the left. Session N confirms the build. | Other languages and UI scales. |
| 2026-12-13 | QoL 0.1.15 | `20261213-10` | Scroll up and back one step over a mixed group with land priority off, then on. | **Observed · Player.** Mouse wheel stayed selected. The center badge and selection returned to all types with priority off and land with it on. Session M confirms the build. | Persistence after restart and missing types. |
| 2026-12-13 | QoL 0.1.14 | `20261213-9` | Hover over Direction with Aircraft, then with Ships. | **Observed · Player.** Both settings showed the corresponding animated example. Session L confirms the build. | Other languages and UI scales. |
| 2026-12-13 | QoL 0.1.13 | `20261213-8` | Hover over Mouse wheel for a full loop. | **Observed · Player.** The player confirmed the wheel preview was visible but reported missing Direction footage. Session K confirms the build. | The active leftward preference was not logged. This build only provided Direction footage for Aircraft. |
| 2026-12-13 | QoL 0.1.12 + Hotbuild 0.10.91 | `20261213-7` / `20261213-1` | Try both wheel directions while dragging a mixed box. | **Observed · Player.** The player accepted the new controls and icons. Their recording shows the aircraft and ship badges and separate air, naval and land results. Session J confirms the builds. | Exact input counts at the stops are not visible in the recording. |
| 2026-12-13 | QoL 0.1.11 + Hotbuild 0.10.91 | `20261213-6` / `20261213-1` | Set Direction → Right to left → Ships and box a mixed land and naval group from both sides. | **Observed · Player.** Leftward drags selected ships and rightward drags selected land units. Session I confirms the builds. | A box without ships and persistence after a restart. |
| 2026-12-13 | QoL 0.1.10 | `20261213-5` | Hover over Direction for a full loop, then leave the card. | **Observed · Player.** The cards were readable, both drag directions played with changing captions and the popup closed on exit. Session H confirms the build. | Other languages and UI scales. |
| 2026-12-13 | QoL 0.1.9 + Hotbuild 0.10.91 | `20261213-4` / `20261213-1` | Alternate drag directions over the same mixed group. | **Observed · Player.** Every left-to-right box selected land and every right-to-left box selected air. Session G confirms the builds. | Near-vertical drags and split view. |
| 2026-12-13 | QoL 0.1.9 + Hotbuild 0.10.91 | `20261213-4` / `20261213-1` | In Wheel mode, drag three boxes: no scroll, one step up, no scroll. | **Observed · Player.** Land → air → land. The cursor icon appeared when scrolling. Session G confirms the builds. | Naval selection and reverse cycling on this build. |
| 2026-12-13 | QoL 0.1.9 + Hotbuild 0.10.91 | `20261213-3` / `20261213-1` | Alternate drag directions without scrolling. | **Failed · Log F.** Three right-to-left boxes kept all 52 units instead of 12 aircraft. All seven mixed boxes reported zero horizontal cursor movement, but projected positions showed the direction. | The log does not establish why the cursor query stayed at the press. |
| 2026-12-12 | QoL 0.1.8 | `20261212-1` | Display assist stars and links | **Observed · Player.** Both were visible. Session A confirms the build. | Individual display modes, helper counts, camera movement and FPS. |
| 2026-12-12 | Hotbuild 0.10.90 | `20261212-1` | Use Claret bindings | **Partial · Player.** Bindings worked generally. Session A confirms the build. | Exact chords, capture, double presses and preset persistence on `20261212-2`. |
| 2026-12-12 | Hardcore 0.1.15 | `20261212-4` | Queue several T1 structures together | **Observed · Log A.** Orders at 122.2 s, completions at 148.1 and 278.2 s; `builtT1` advanced from 0 to 1 to 2. | No separate order issued after the first completion. The counter alone does not prove what the overlay showed. |
| 2026-12-12 | Hardcore 0.1.15 | `20261212-3` | Issue two T1 orders close together | **Partial · Log B.** Second order at 35.1 s, first completion at 35.3 s, second completion at 43.6 s. | Both orders overlapped. This cannot establish that an empty tracking list accepts a new order. |
| 2026-12-11 | UI 0.2.138 | `20261210-8` | Refresh upgrade indicators in a network match | **Failed · Log C.** `Upgrade indicators sampling failed` with `table index is nil` in `UpgradeIndicators.lua:153`. | [Recorded length analysis](tech-findings.md#luaplus-dialect-verified-2026-11-18) and a local regression test do not verify recovery in a newer match. |
| 2026-12-11 | Hotbuild 0.10.89 | `20261211-3` | Open and use the Hotbuild interface | **Partial · Player.** The interface was confirmed generally. Session D confirms the build. | Particular editor paths and later 0.10.90 builds. |

### Evidence references

These are source locations for the observations, not files needed by a clean checkout. Each identity comes from the same session as the observation. Log line numbers refer to the unfiltered file.

| Session | Log basename | Identity lines | Event lines |
|---|---|---|---|
| A | `offline-1797056160925730100-10.log` | 844–901 | 2755–2765, 2791 (quota); visibility and bindings were player reports |
| B | `offline-1797027772316467400-9.log` | 10725–10782 | 12560–12568 (quota) |
| C | `game-28249312-1796934041397620500-7.log` | 2163–2208 | 4020–4022 (sampling error) |
| D | `offline-1796973857511264400-1.log` | 9067–9124 | Interface result reported by the player |
| F | `offline-1797127523931696000-7.log` | 18749, 18760 | 20573–20605 (press positions, projected offsets and settled counts) |
| G | `offline-1797127523931696000-7.log` | 20752, 20763 | Player confirmed both the Direction series and Wheel reset after restart |
| H | `offline-1797148025901082200-1.log` | 9, 2798, 2859–2870 | Direction preview and dismissal reported by the player after restart |
| I | `offline-1797148025901082200-1.log` | 4969, 4980 | 5061 (option loaded); the player confirmed selection in both directions |
| J | `offline-1797148025901082200-1.log` | 6956, 6967 | Player recording `main_x64_Cmr5EvtFxv.gif`, frames 21–28, 59–60 and 74–75 (zero-based) |
| K | `offline-1797148025901082200-1.log` | 8955, 8966 | Wheel preview and missing Direction example reported by the player |
| L | `offline-1797148025901082200-1.log` | 10926, 10937 | Both Direction examples confirmed by the player |
| M | `offline-1797148025901082200-1.log` | 13107, 13118 | 13187: land priority option loaded; wheel results confirmed by the player |
| N | `offline-1797148025901082200-1.log` | 15127, 15138 | 15207: land priority option loaded; the player confirmed the new previews |

## Next checks

These are proposed checks, **not results**. Run one at a time. If the loaded build differs, record the actual build in a new observation. The [focused tests](testing.md#find-the-first-regression-test) cover the corresponding logic outside FAF.

| Target | One scenario | What to record |
|---|---|---|
| Hotbuild 0.10.115 `20261226-6` | In a disposable offline match with ReUI.Actions, restart via F10 and double-tap Tab on a transport before opening a key editor or the Claret menu. | Confirm `chord=Tab` for both presses, `first` → `repeat`, Transport → Ferry world cursor, and the player's visible result. |
| UI 0.2.139 `20261212-1` | In an offline match, watch an upgrading structure as it is replaced. Then start a second upgrade. | Whether the old arrow disappears, the next arrow updates and any sampling error recurs. Record a network retest separately. |
| Hotbuild 0.10.90 `20261212-2` | In a disposable test profile, rename one of two presets, save and restart. | Whether both presets and their assignments reload. Check hidden fields with the [round-trip fixture](reference/pitfalls.md#preset-round-trip). |
| Hardcore 0.1.15 `20261212-4` | Start with no other queued orders. Wait for the first T1 completion before issuing a second order. | Two distinct order times, first completion **before** the second order, and the counter after each completion. |
| Core 0.10.44 `20261212-1` | Enter key capture, press Escape once, then close the menu. | Whether the first Escape cancels capture, the next closes the menu and the previous binding survives. |
| QoL 0.1.8 `20261212-1` | With assist links enabled, pan away and back to the same selection. | Which links and stars disappear and return, display mode and zoom. Measure FPS separately. |
| Cinema 0.1.17 | Save A with Ctrl+Q, append B and C with Ctrl+W. Choose step mode and icons only. Start, advance once, then reset with Ctrl+Caps Lock. | Check waiting at A and B, strategic icons during the hold, restored HUD, retained route and active Cinema. Record the actual switch and loader version line. |
| Cinema Caster (live candidate) | In a replay, open **Casters → Panel layout and sizes**, resize and drag both panels, reopen the editor and start **Present players**. Advance to the VS panel, leave it up for at least 10 seconds, then press Next. Repeat and cancel with Stop. | Check live miniature sizing, independent positions in the presentation, reset, and a profile reload. The final board should have no timeout. After dismissal the HUD and keyboard layout should return while the camera holds the angled overview. |
| Cinema route shortcuts (live candidate) | With Cinema shortcuts on, save A with Ctrl+Q, then B, C and D with Ctrl+W. Start a stepped route, press Ctrl+E, and press Ctrl+W again. If Ctrl+W still sets B with the old defaults, apply **Update shortcuts** before repeating. | B should stay unchanged when adding C and D. Ctrl+E should stop the route, restore its HUD, and empty all slots. The next Ctrl+W should save A. |
| Cinema camera zoom | In a replay, turn Cinema shortcuts off and compare **Casters → Camera zoom** in Vanilla, Standard and Smooth. Leave Smooth selected, change **Casters → Middle-click zoom**, then exit and reopen a replay. | Check the three settling speeds, unchanged zoom-to-cursor and unchanged edge/key panning. Stock rates should return on exit, while the two choices should reload in the next replay. With Cinema shortcuts on, middle-click to test the saved target, then scroll near arrival and again after landing: the new notch should immediately use native zoom. Local tests cover preference reload, command dispatch and handoff, not rendered motion. |
| Cinema middle mouse (live candidate) | With Cinema shortcuts on, tap the middle mouse button over the world view, then hold it and drag for longer than 150 ms. Finally left-click the minimap. | A tap should start one flight; holding should pan natively and releasing after the threshold should not fly. Minimap left-click should still start a flight immediately. Local tests cover the single delayed sample and event forwarding, not native camera motion. |

## Recording a result

1. Capture the date, FAF patch and commit, ReUI package version, session mode and relevant mod versions. For each stamped mod use `[Claret][build]` from the correct startup segment. If a stamp is missing, record the identity available and the uncertainty.
2. Record the reproducing action and observed result separately. Include UI scale, language, active integrations or timing only where they affect the check. Cite a player report or a short redacted log reference. Keep local paths and raw logs out of the repository.
3. Use **Observed** for the narrow result seen, **Failed** for a reproduced failure, **Partial** for a related but incomplete scenario. Leave unrun cases in the queue. Add a row for a retest rather than replacing older evidence. Give a different FAF/ReUI combination its own heading.
4. Link a remaining problem from [known limitations](known-limitations.md#verification-gaps). Keep mock results in [testing](testing.md#limits) and frame measurements in [performance checks](performance-hotspots.md).
