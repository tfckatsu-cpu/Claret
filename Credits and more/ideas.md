# Ideas

Ideas that are outside the current task. This is not a plan and nothing here is approved.

## Ranked candidates for Claret UI (2026-11-23)

Novelty was checked indirectly: the FAF Mod Vault API is OAuth-only and the site blocks scripted access, so the check used forum release threads, the integrated-mods wiki and GitHub repositories. "Not found" means not surfaced by those sources, not proven absent.

### 1. Economy forecast ("when can I afford it")

- What: a compact strip beside the eco bar, or a panel, showing mass and energy 30–60 s ahead with the current construction folded in: when the queued factory actually finishes, when the next upgrade becomes affordable, how long the store lasts at the current drain.
- Why new: ReUI.Economy and UI Party show the live rate and the drain of ongoing projects; neither projects forward.
- Build on: `GetEconomyTotals()` (income, lastUseActual, lastUseRequested, stored, maxStorage, reclaimed) and `GetSimTicksPerSecond()`, both used by stock `/lua/ui/game/economy.lua`; blueprint `Economy.BuildCostMass` / `BuildCostEnergy` and build power from the queue.
- Cost: medium — maths on the 10 Hz beat plus one panel.
- Risk: a predicted rate that jitters is worse than none; income needs averaging over several ticks.

### 2. Mass at risk ("how much did I just lose")

- What: rank own units by mass value instead of type, highlight the expensive ones while they take damage, and keep a rolling summary (−3.4k mass in 10 s) that names the units.
- Why new: Selection Cost UI and Selected Units Info total the selection; nothing ranks attention by value.
- Build on: `unit:GetBlueprint().Economy.BuildCostMass`, the own-unit lists already used by Engineer Indicators and Mexes, health sampling on the beat.
- Cost: medium.
- Risk: 10 Hz sampling misses a one-tick kill; needs a sweep that records the last known value.

### 3. Event compass at the screen edge

- What: arrows on the screen border pointing at off-screen events with distance: incoming nuke, ACU damage, T3 loss, experimental completion.
- Why new: TeamInfo Share shows nuke and SMD timers as text; nothing points at the map.
- Build on: the Notifications feature already classifies these events; add projection of the event position onto the frame border.
- Cost: low-medium; projection and clamping already exist in the overlays.
- Risk: clutter with several events at once; needs a stack limit and a fade.

### 4. Command palette (Ctrl+Space)

- What: a search overlay over build options and actions: type "t2 mex", "shield", "sacrifice", issue the match with Enter for the current selection.
- Why new: Hotbuild and ReUI cycle presets by key; there is no text search over the catalogue.
- Build on: Claret Core's construction catalogue and the Hotbuild action registry.
- Cost: high — search index, focus handling inside the game UI, an order path that does not fight command mode.
- Risk: text input in the game UI is fragile (see the Delis text-field workaround); keyboard capture must not leak into chat.

### 5. Claret profiler with a frame budget

- What: an in-game panel with milliseconds per Claret feature and an automatic degrade: the most expensive overlay is disabled or slowed when the budget is exceeded.
- Why new: FAF has an FPS counter and sim-speed readouts, no per-mod breakdown.
- Build on: six independent frame loops today (InfoShareDisplay, NotificationDisplay, AcuHealth, EngineerIndicators, Mexes, RevealPositions) plus the `AddBeatFunction` users; wrap each in a timer.
- Cost: medium; the shared scheduler is the real work.
- Risk: the measurement itself must stay cheap and must not distort what it measures.

### 6. Last-seen ghosts for enemy units (needs an API check)

- What: fading markers where enemy units were last seen, with age in seconds, so a vanished army stays on the map as memory.
- Why new: Reveal Positions shows enemy starting locations only.
- Build on: unknown. The UI reaches single units through `GetUnitById`; it is unverified which call enumerates visible enemy units.
- Cost: medium, gated on that question.

### 7. Post-match report on the score screen

- What: an extra panel on `/lua/ui/game/score.lua` with the build order timeline, losses by unit type and mass spent versus gathered.
- Why new: Supreme Score Board adds totals and ratios; the vanilla graphs show mass and kills over time, not the build sequence.
- Build on: a client-side match log collected on the beat, then the score screen hook.
- Cost: high — data volume and a second UI surface.

### Cheap wins

- Focus key: hold a key to hide every Claret overlay. Vanilla Ctrl+Alt+F1 toggles the HUD; whether mod overlays follow it is unverified.

## Provenance

- Novelty check: forum release threads, integrated-mods wiki, GitHub repositories, 2026-11-23. Closest neighbours: UI Party (eco drain), ReUI.Economy (live rate), TeamInfo Share (nuke timers), Selection Cost UI (selection mass), Supreme Score Board (post-game totals), Hotbuild (key cycling).
- Engine facts: `/lua/ui/game/economy.lua` (`GetEconomyTotals`, `AddBeatFunction`), `/lua/ui/game/score.lua` (`CreateScoreUI`), FAF `develop` branch, 2026-11-23. The installed build is 3841, so each API still needs a check in game.
