# Test a UI mod in a local FAF skirmish or replay

**First run?** [Check Python and test your mod or the included panel](first-check.md). `--quick` and `--discover --skirmish` never search user replays. The examples below run from the **repository root**; `.\KnowledgeBase\faf.ps1` can replace `py -3 -B KnowledgeBase/faf_run.py`.

Use [faf_run.py](faf_run.py) with trusted local inputs and an owner-approved Windows desktop session. Requires Python 3.9+, retail Forged Alliance and the audited **FAF 3841 x86** install. The runner uses Python's standard library. Any command-line agent can run it without a vision model, desktop driver, VM or client login.

For an explicit request to film a battle, use the separate [Cinematic player](cinematic/README.md). It cannot produce diagnostic results. Keep using this runner for UI checks.

## Start without a replay

For player UI, use an existing private output directory and a stock skirmish map. This example starts a local sandbox, checks for a player army, captures the client and quits. Include `--allow-shared-cache` only with approval for normal shader cache changes.

```powershell
py -3 -B KnowledgeBase/faf_run.py run --discover --skirmish SCMP_036 --capture --output-root C:\QA\results --allow-shared-cache --qualified-test-session
```

The runner uses [FAF's single-player launcher](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/SinglePlayerLaunch.lua#L271-L392) with UEF, seed 42 and no bots. It checks the retail `SCMP_NNN` scenario type and map path. The game records into the private job. Check `observed_mode`, positive `focus_army` and `replay_redirected`. For observer UI omit `--skirmish` and use replay discovery or an explicit `--replay`. Keep replay arguments and custom maps out of skirmish runs.

## Two stock scenarios in one game

Use an existing private output directory. Only the disposable probe is active.

```powershell
py -3 -B KnowledgeBase/faf_run.py run --discover --skirmish SCMP_036 --predeployed `
  --scenario KnowledgeBase/scenarios/factory.lua --scenario KnowledgeBase/scenarios/chat.lua `
  --window 1280 800 --ui-scale 1 --capture --seconds 90 --output-root C:\QA\results `
  --allow-shared-cache --qualified-test-session
```

- [Factory](scenarios/factory.lua) needs `--predeployed`. The [stock launcher](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/SinglePlayerLaunch.lua#L197-L199) requests a [UEF starting base](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/aibrain.lua#L148-L182). Wait for the opening commander selection. Find a completed idle `ueb0101`, give it [normal factory orders](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/construction.lua#L1445-L1461) and pause production. Read the [engine queue](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/unitview.lua#L642-L654) twice and check the exact order and counts (2 engineers, 3 tanks, 1 scout). An idle factory may return `nil`. Resume production and restore selection. Commander construction and completed production are outside this check.
- [Chat](scenarios/chat.lua) also works alone without `--predeployed`. Open the stock window, append 30 [local system messages](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/chat/ChatController.lua#L55-L78), verify history, scroll one page, jump to the oldest and return to the newest. Release edit focus and let the [idle timer](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/chat/ChatInterface.lua#L317-L335) close the window. Keep the pointer outside chat. Hover, focus or pinning prevents auto-close. Compare history exactly. [Maui](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/maui/text.lua#L235-L262) can pad the displayed line with a trailing space.

Repeat `--scenario` in execution order. Each file has its own Lua module. The profile, clock, world, UI and deadline are shared. Use distinct check, rectangle and capture names across files. The session budget is 13 scenario checks and 32 frames. Each file needs a frame declaration when capturing. In JSON, `steps` lists checks and frames per file for a sequence. `returned` only indicates that its `Run` returned. Inspect the individual assertions and overall status. A failed assertion can leave later steps runnable. A Lua exception can stop the sequence. Start a fresh run for a clean world or history.

### Where UI control ends

Checked on Windows, FAF 3841 x86, 2026-12-22. Both orders passed in a single session per order. The factory-first run captured four frames and the reverse run used state checks alone. The stock sandbox reported `CheatsEnabled = 'true'`, yet the engine rejected a [spawn request](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/SimCallbacks.lua#L1092-L1104) and no factory appeared. [Sim checks permission](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/SimCallbacks.lua#L967-L971) independently. Verify observable results after commands.

Prefer stock start options, legal player orders and bounded waits for engine readback. When those cannot set up a state, use a temporary map as described below. A fixture is test setup, not evidence that a player can produce the same state through the UI.

## Prepare a world from JSON

`--fixture` describes the world. `--scenario` describes how to test the UI. A recipe needs at least one scenario, `--skirmish SCMP_036` and the reviewed retail map files. Do not combine it with `--predeployed`, `--map-dir` or replay arguments. Run from the checkout root, with the same desktop and cache permissions as above.

```powershell
$qa = @('--discover', '--skirmish', 'SCMP_036', '--output-root', 'C:\QA\results',
        '--allow-shared-cache', '--window', '1280', '800', '--capture', '--seconds', '115')
$one = @('--fixture', 'damaged-engineer', '--scenario', 'KnowledgeBase/scenarios/engineer.lua')
py -3 -B KnowledgeBase/faf_run.py preflight @qa @one
py -3 -B KnowledgeBase/faf_run.py run @qa @one --qualified-test-session
```

The [first recipe](fixtures/damaged-engineer.json) places a UEF T1 engineer with 50% health. The [UI check](scenarios/engineer.lua) waits for the opening selection, looks up the entity, reads its owner, blueprint, completion and HP, selects it and checks the stock `75 / 150` label. Compare the panel crop with the full frame. Hovering another unit can override the selection panel.

To keep the engineer and run a second check in **the same game**, use the [worksite recipe](fixtures/worksite.json) and repeat `--scenario`:

```powershell
py -3 -B KnowledgeBase/faf_run.py run @qa --fixture KnowledgeBase/fixtures/worksite.json `
  --scenario KnowledgeBase/scenarios/engineer.lua --scenario KnowledgeBase/scenarios/worksite.lua `
  --qualified-test-session
```

The [second check](scenarios/worksite.lua) observes a two-unit group, a hostile army, healing, stored resources, damage and construction of a generator. The hostile engineer is a civilian test actor, not a skirmish AI. Sim checks its creation and type. UI checks the relationship and the effect of damage on the player's unit. Review the left side of the `worksite` frame for the actual opponent. Neither an army index nor Sim's readiness proves visibility.

Checked on Windows, FAF 3841 x86 (`f643861`), 2026-12-22: the single engineer passed 8 checks. The worksite run passed 15 checks with four fresh captures at 1280×800 and scale 1. UI observed the engineer at 75, 120 and 90 HP, approximately 200 mass and 1,802 energy, then the same generator under construction and complete. At 1600×900 and scale 1.25, `damaged-engineer` with `engineer.lua` then `chat.lua` passed 16 checks. These runs exercised the stock UI with only the disposable probe.

### Write a recipe

Copy either JSON file and pass its path instead of a built-in name. No runner edit is needed. Use UTF-8, up to 64 KiB, `version: 1` and an `events` array. Optional `selected_info: true` enables the [single-selection panel](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/unitview.lua#L906-L921) with plain HP text in the disposable profile only. Duplicate keys, unknown fields, code, invalid references, non-integer numbers and out-of-range values are rejected.

Every event needs `op` and `tick`. Use 1–32 events, starting at tick 0, in nondecreasing order through 2800. Ticks are relative to the end of map initialization, normally 10 per game second. Events run serially; a waiting build can delay the next one. Equal ticks keep file order. Allow time for HUD startup, captures and readback before the next change. The clock does **not** wait for the UI.

| `op` | Fields and effect |
|---|---|
| `spawn` | `name`, `unit`, `x`, `z`. Optional `army` (`player` by default, or `enemy`), `health_pct` (1–100), `count` (1–32), `dx`, `dz`. For groups give a nonzero step; `crew` with count 2 creates `crew_1`, `crew_2`. |
| `health` | `target`, `health_pct`. Set HP directly, rounding down to at least 1. This is not a damage event. |
| `damage` | `source`, `target`, `amount` (1–1,000,000). Apply normal Sim damage. Check actual HP; shields and other mechanics can alter the result. |
| `resources` | `mass`, `energy` (0–1,000,000 each, within player capacity). Adjust current storage once, not income. Allow for [production and tick latency](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/SimUtils.lua#L1566-L1580). |
| `build` | `builder`, `name`, `unit`, `x`, `z`. An existing player builder must be able to [build at the site](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ScenarioFramework.lua#L2253-L2268). Wait up to 100 ticks for the matching construction to start. Check completion separately. |

Use unique names starting with a lowercase ASCII letter, then lowercase letters, digits or `_` (24 characters total before group suffixes). Refer to earlier units by name. Limit the entire recipe to 32 units, including constructions. Use lowercase stock blueprint IDs like `uel0105` from `units.nx2` and map coordinates 4–252 on both axes, including every group member. The step is added once per member after the first. Choose suitable terrain and free space; preflight checks data, not physical placement or builder capabilities.

### Read the result

The probe waits for all tick-zero events before calling the first `Run(qa)`. `qa.ids` maps **player** names to entity IDs; read live units with `GetUnitById(qa.ids.engineer)`. `qa.enemyArmy` is the hostile army index or zero. `qa.awaitEvent(5, 25)` waits up to 25 real seconds for at least five events and refreshes the snapshot. Check its return value and `qa.completed`. A later snapshot cannot prove an earlier transient state. The default wait is 10 seconds, including the final catch-up after the last scenario. Use an explicit wait for longer timelines. Keep waits outside `pcall`.

Inspect `fixture_sha256`, the generated `map`, `fixture_ready`, `fixture_completed` versus `fixture_events`, `fixture_ids`, `fixture_enemy_army`, `fixture_timeout` and each scenario assertion. Missing, stale, inconsistent or incomplete evidence cannot pass. Read the last `FAF fixture` lines on failure. The [recipe validator](faf_fixture.py) generates data for a fixed [map script](faf_fixture.lua), not arbitrary Lua from JSON. The `--scenario` files and mods are still trusted code.

The runner pins the 3841 revision and hashes of the local `.scmap` and executable `_save.lua`, copies only that pair into an unshared, uniquely named [vault map](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/init_faf.lua#L269-L339), and writes new scenario and script files. It does not publish game assets or install a Sim mod. [Map setup](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/simInit.lua#L422-L432) uses a separate Sim thread because the callbacks run under `pcall`. Readiness travels one way: [Sync resets each beat](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/SimSync.lua#L45-L62), so Sim repeats its snapshot and UI [subscribes only while waiting](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/UserSync.lua#L34-L52). No network, cheat or fog changes are needed.

## One scenario

Start with the [runnable panel scenario](scenarios/panel.lua) and [example mod](examples/ExampleUI/panel.lua). Copy the scenario outside the mod as `panel.lua`. Replace the import, actions and expected results with your target's actual entry points and [independent expectations](testing.md#check-a-displayed-value). For a private control, temporarily observe its creation in the disposable scenario and restore the observer immediately. Keep any [probe](faf_probe.lua) out of published files.

From the repository root in PowerShell, substitute the UID from `mod_info.lua`, absolute mod directory and an existing private output directory outside mod sources, guard paths and game data. Repeat `--ui-mod UID DIR` for dependencies. Use the same Lua file in either mode when the UI supports both.

```powershell
$qa = @(
  '--discover', '--skirmish', 'SCMP_036', '--output-root', 'C:\QA\results',
  '--ui-mod', 'example-ui-1', 'C:\Projects\ExampleUI',
  '--scenario', 'panel.lua', '--capture', '--allow-shared-cache',
  '--window', '1280', '800', '--ui-scale', '1.0', '--seconds', '90'
)
py -3 -B KnowledgeBase/faf_run.py preflight @qa
py -3 -B KnowledgeBase/faf_run.py run @qa --qualified-test-session
```

The second command repeats preflight and runs the entire cycle. Omit `--capture` for state-only tests. Omit both `--scenario` and `--skirmish` for the original timed replay observation. Review the selected inputs before first use.

## Read the result and iterate

One JSON object goes to stdout. Stderr reports the owned PID and each `frame_saved` event as soon as the PNG is ready. Exit 0 means the requested checks succeeded, 1 means missing or failed evidence, 2 means blocked or invalid input.

| Question | Evidence |
|---|---|
| Did the game load? | `game_loaded` requires build and map markers. Check `ui_ready`, `client`, `applied_scale` and `focus_army`. |
| Was my mod active? | `mod_activation` lists selected UIDs. Require `active_mod_set_matches`. A complete foreign UID in the session block triggers owned-process shutdown. |
| Which files loaded? | Compare `mod_hooks_seen`, `mod_hooks_unverified` and `required_hooks`. `probe_hooks_seen` and `probe_create_ui` belong to the probe. A loaded file alone cannot prove its callbacks ran. |
| What worked? | `load_verified` covers loading only. `PASS` covers the declared scenario. Read `scenario_checks`, `failed_checks` and `unverified_checks`. Unnamed effects remain untested. `scenario_driver` is Lua. Physical input remains `not_checked`. |
| What failed? | Check `stop`, `reason`, missing hooks, `lua_fault_lines` in the local log and the last probe event. Compare requested and observed locale, window and scale. `process_launch_failed` means the launch attempt raised before an owned handle was obtained; `owned_process_no_log` means the owned child stopped without producing a log. Read `process_exit_code` (even 0 is not a pass). |
| Did the inputs stay safe? | Require `process_exit_confirmed: true`, `protected_inputs: unchanged`, and the applicable cleanup flags. Read `protected_scan_complete` and `protected_inputs_observed` separately. Equal observed bytes are not final integrity while the owned exit remains unconfirmed. |

From the [first check](first-check.md#check-then-run) in `KnowledgeBase/`, save the trusted argument list once. Keep paths absolute to reuse it from another directory. To iterate, rerun just the last command after each edit. For state checks alone, remove `--capture` from manual options or replace `--quick` with `--discover --skirmish SCMP_036`. Keep `--allow-shared-cache` in `$mode` only when approved.

```powershell
$cfg = Join-Path $out 'qa.json'
$qa | ConvertTo-Json | Out-File -Encoding utf8 -NoClobber $cfg
& $py -I -B .\faf_run.py run @mode --config $cfg --locale RU --qualified-test-session
```

`--config` accepts a UTF-8 JSON string array, up to 64 KiB and 256 arguments. Discovery, cache consent, backup opt-in and session confirmation stay on the command line. Each run reloads the sources, profile and vault. Group compatible scenarios with repeated `--scenario` to share one launch. Use up to eight `--case` options for independent sessions, each overriding window, scale and optionally `--locale`. Try `preflight` first. A failed case stops the series. Press Ctrl+C to cancel the invocation: the runner finishes the current bounded operation, closes only its own process, and checks protected inputs and cleanup before returning. It never starts another case after the cancellation is observed. A cancelled series reports `status: stopped`, `cancelled: true`, and a nonzero exit; read `cases` and `skipped`. A case that had already completed can retain its original `PASS` or `load_verified` evidence. A genuine failure or unresolved cleanup keeps its own reason. If a single case completed just as cancellation arrived, its original status may likewise remain successful with `cancelled: true` and a nonzero CLI exit. Do not terminate the runner directly while it is cleaning up.

```powershell
& $py -I -B .\faf_run.py run @mode --config $cfg --case 1280x800@1:US --case 1600x900@1.25:RU --qualified-test-session
```

Keep each `private_artifact_dir`. Its `result.json` records the run ID, hashes of the staged mod trees and scenario sources, geometry, check outcomes and image hashes. Compare `copied_runtime_sha256` for the relative runtime files copied before launch (the engine, init, DLLs, selected gamedata packages and native replay, if any). These are copy-stream byte identities, not authentication, proof of loaded bytes or a fingerprint of all mounted retail data. A changed package or replay can have the same build and length. Treat absent identities as unverified, not equal. Each acknowledged full frame and crop has its own hash and row in `review.csv`. If a crop fails after its full PNG was published, the full frame alone is marked `diagnostic_only`: the capture still failed. An unacknowledged file is not evidence. A file changed since capture cannot receive a review row. Open the exact file, check [readability and placement](visual-testing.md), then fill `reviewed`, `verdict` and `notes` on that row. Review history across runs with `Get-ChildItem $out -Filter review.csv -Recurse | ForEach-Object { Import-Csv $_.FullName }`. Saving never marks an image reviewed.

## Scenario contract

- Declare 1–13 unique checks and up to 32 ordered frame names in the header comments. Use short ASCII identifiers as in [smoke evidence](smoke-evidence.md). The runner adds `profile`, `scale` and `window`. Call `qa.check(name, condition)` once per check. Missing, duplicated or unexpected assertions fail. In LuaPlus, keep waits **outside** `pcall` to avoid a yield across the C-call boundary.
- Link a state to its own checks with `-- evidence: open visible contained content`. Names must belong to that scenario and their checks must already have been observed in its step when the capture was requested. A later pass remains a final assertion but cannot retroactively validate that frame. Omitted links leave its check map empty. This records the log order, not simultaneous pixel-level proof. For rejected probe events, `first_invalid_event` records a bounded reason, step and log byte offset.
- `--locale RU` sets the disposable [language preference](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/userInit.lua#L7-L27). A missing or different observed `qa.locale` fails the run. [Panel](scenarios/panel.lua) checks the literal US and RU stock strings and both the sample edit's focus request and [current MAUI focus](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/engine/User/CMauiControl.lua#L53-L55) before calling the input handler. The [engineer scenario](scenarios/engineer.lua) observes the identity delivered to the actual [stock unit-view writer](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/unitview.lua#L906-L918); a matching HP string from a different unit is not a pass. Add your own expected translations and inspect long labels.
- Append [focus.lua](scenarios/focus.lua) immediately after closing your UI with stock chat initially closed. It observes [focus acquisition](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/chat/ChatEditInterface.lua#L453-L465), invokes the edit's Unicode handler, reads the draft, clears it and closes without sending. This exercises the next receiver through Lua. Test physical keyboard routing separately.
- Sample settled controls with `qa.rect(name, control)` using unique names. Use [qa.layout](visual_layout.lua) for bounds and separation. Pass the returned rectangle or a hand-picked pixel region to `qa.capture(name, rect, seconds)`. Omit the rectangle for the whole client. Record the old rectangle before hiding. The full PNG accompanies each crop.
- For motion, use distinct frame names and shorten the default two-second hold between states. Check the recorded game times and missing frames. These are discrete samples with capture overhead. For quick transitions vary the sample delay in separate runs. Each capture adds a temporary 16×8 marker at the upper left. A stale marker, blank frame, wrong size or missing window fails capture.
- The runner checks staged `gamemain.lua` UI hooks automatically. Repeat `--require-hook /mods/ExampleUI/hook/lua/ui/game/chat.lua` for other required loaded hooks. Hook-only mods can use their normal in-game effects as assertions.

Checked on Windows with FAF 3841 (`f643861`), 2026-12-22. The earlier ExampleUI driver (before the current first-focus check) with panel then focus passed 11 checks at 1280×800 / 1 / US and 1600×900 / 1.25 / RU. The crops showed both translations and the next typed character. In the RU run, stock command controls overlapped part of chat. The input came from a Lua handler. A separate load-only sample without `gamemain.lua` confirmed a required `ChatController.lua` hook and left the lobby hook unverified.

## Installation and data boundaries

`--discover` reads ProgramData's FAF build metadata, literal paths from `fa_path.lua`, the Windows preferences folder and, in replay mode, native replay headers. Replay discovery prefers a cached retail-map replay with an empty sim-mod block. Both modes check map files, x86 engine stamps, Lua archive and pinned init. Use `--faf-root`, `--retail-root`, `--replay` and optional `--map-dir` to override. For manual mode supply the install paths, either `--skirmish` or `--replay`, `--prefs-dir`, `--expect-build 3841` and `--expect-init-sha256 ee450165b1870ca596c5f0997a299e1362d9915f9de17d0bd0275bb664eb236a`. Generated mount paths require ASCII. With `--scratch-root`, a fresh runtime and live log use that path. After confirmed exit the runner copies the log to `--output-root` before removing the temporary copy. Read `log` together with `log_state` (present, missing or unverified), `runtime_dir_removed` and any `runtime_cleanup_error`. If the owned exit cannot be confirmed, the log still points to the retained runtime and is unverified; do not copy, remove or restore files while that process may be writing. If relocation fails, inspect the reported surviving log rather than assuming an output copy is complete.

A native `.scfareplay` carries a build number without a wrapper signature. With discovery and an explicit native file, `--replay-metadata` checks the matching `.fafreplay` header for completion, game, sim mods, map if named and `build_signature`. The caller must establish that both files represent the same payload. For a wrapper alone, [prepare a native copy](smoke-evidence.md#is-this-replay-worth-trying).

The test uses a private copy of the runtime, map overlay and selected mods, plus a fresh [preferences basename](https://github.com/FAForeverRustClient/FAForeverRustClient/blob/c942e414e2d8ea4d66126ef3592cf8b8d8611f68/crates/faf-app/src/infra/paths.rs#L53-L104). In a 3841 control run an absolute `/prefs` path was appended to the profile directory. The map loaded with an empty active-mod list and no probe hook. Check both the session list and the hook when diagnosing a missing UI. Trusted code retains account permissions. Stock 3841 [mounts preferences and clears shader caches](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/init_faf.lua#L608-L665) and [reads ordinary Game.prefs for icons](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/system/Blueprints.lua#L124-L153). Avoid concurrent play or updates.

Scenario runs back up Game.prefs if present and hash it, the map, mod sources and any selected replay. Repeat `--protect PATH` for saves, vault directories or other data (excludes descendant Git metadata). Timed observation requires `--backup-prefs` for a backup. Check `protected_inputs`, both available hashes and cleanup flags. A changed observation requires investigation even if a later read failed; a partial scan cannot establish unchanged inputs. Preserve both versions; the runner never restores them automatically. Exit uses the stock quit path with an owned-process deadline and close/terminate fallback. `process_started` and `process_launch_attempted` are distinct; `process_exit_confirmed` is false for unconfirmed owned exit, true for observed termination, null if no launch occurred. Missing fields mean not recorded. Cleanup after confirmed exit removes only the owned disposable profile and staged runtime files; an unrelated leftover is retained. An original non-cancellation failure keeps its reason, while the protection and cleanup fields report other problems. Backups, new disposable profiles, their saved copies, relocated logs, PNGs, review CSV and result JSON publish complete files under new names only. A space, permission or destination conflict fails the write instead of overwriting an earlier file. If `result.json` cannot be published, read stdout and `report_write_failed`; a leftover temporary file after an interruption is not a receipt or a backup. This is not a guarantee against power loss. Keep the remaining backup, test profile, images, JSON and log private.

## Windows foreground focus

Leave the game unminimized and avoid clicking it during automation. The runner requests a non-activating launch and asks Windows to [block programmatic foreground changes](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-locksetforegroundwindow) for the first two seconds. This temporary lock can affect other apps too. Windows may deny it to a background caller or release it early on user action. The runner never restores an old window over a user's new selection.

Check `startup_foreground_lock` and `startup_foreground_unlock` for the two API results. If the lock is unavailable, the non-activating request and monitoring still apply. The runner samples the foreground PID through shutdown. Seeing the game in front or obtaining no valid samples fails the run. `game_foreground_seen: false` covers the recorded samples only.

On Windows with FAF 3841 (`f643861`), 2026-12-22, a separate foreground edit window received deactivation and focus loss during the original startup. With protection it stayed active through the panel and focus scenarios, three captures and normal exit. The observer checked the actual foreground window, keyboard focus and deactivation messages. A foreground event naming FAF still arrived while the edit retained focus. A separate inactive Win32 desktop failed Direct3D 9 device creation on this host. For strict separation use another interactive Windows session with working GPU support or a dedicated test machine.

## Capture choice

Checked on Windows with FAF 3841 [f643861](https://github.com/FAForever/fa/tree/f643861f1a37c4f7d72d66582d7cd495c442a515), 2026-12-21 and 2026-12-22. The engine's [Dump_Frame](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/keymap/keyactions.lua#L1871-L1874) uses the game's screenshot route. [PrintWindow](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-printwindow) gives a specific client area without desktop capture. A bounded worker handles blocking calls. The runner posts WM_NULL to wake the owned window after capture. Use an interactive session. If the driver cannot return fresh frames, repeat without capture and mark visuals unverified.

[Windows Graphics Capture](https://learn.microsoft.com/en-us/windows/apps/develop/media-authoring-processing/screen-capture) offers window frame streams with more interop setup. [DXcam](https://github.com/ra1nty/DXcam) targets high-rate capture with additional packages. [Airtest](https://github.com/AirtestProject/Airtest) adds image matching and template maintenance across scales. [PyDirectInput](https://github.com/learncodebygaming/pydirectinput) sends system input that depends on focus. Direct UI actions and occasional PNGs keep this route usable without these dependencies.
