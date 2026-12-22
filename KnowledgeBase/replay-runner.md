# Test a UI mod in a local FAF skirmish or replay

Use [faf_run.py](faf_run.py) with trusted local inputs and an owner-approved Windows desktop session. Requires Python 3.9+, retail Forged Alliance and the audited **FAF 3841 x86** install. The runner uses Python's standard library. Any command-line agent can run it without a vision model, desktop driver, VM or client login.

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

For a new test, prefer stock start options, legal player orders and bounded waits for engine readback. For a state those cannot create, a possible extension is a separate offline test map with a reviewed Sim setup script. It would create a fixed set of units at known positions and publish their IDs and readiness via Sync before the UI starts checking. Keep it out of shipped UI mods, multiplayer and replay runs. This runner currently accepts only stock retail skirmish maps and does not install Sim code.

## One scenario

Save this as `panel.lua` outside the mod. Replace the example import and methods with the target's actual entry points. For a private control, temporarily observe its creation in the disposable scenario and restore the observer immediately. Keep any [probe](faf_probe.lua) out of published files.

```lua
-- checks: visible contained closed
-- frames: open closed
function Run(qa)
    local panel = import('/mods/ExampleUI/panel.lua')
    panel.Open()
    WaitFrames(4)
    local control = panel.GetControl()
    qa.check('visible', control and not control:IsHidden() and control:GetAlpha() > 0)
    local bounds = qa.rect('panel', control)
    qa.check('contained', qa.layout.CheckInside(bounds, qa.layout.ReadRect(qa.frame)))
    qa.capture('open', bounds)
    panel.Close()
    WaitFrames(4)
    qa.check('closed', IsDestroyed(control) or control:IsHidden())
    qa.capture('closed', bounds)
end
```

From the repository root in PowerShell, substitute the UID from `mod_info.lua`, absolute mod directory and an existing private output directory outside the checkout and game data. Repeat `--ui-mod UID DIR` for dependencies. Use the same Lua file in either mode when the UI supports both.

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

1. Read the single JSON object on stdout. Stderr identifies the owned process. Exit 0 means the requested checks succeeded, 1 means missing or failed evidence, 2 means blocked or invalid input. Preflight only reports a candidate.
2. In a scenario require `PASS`, exact session UIDs, the expected `required_hooks`, `probe_create_ui`, `ui_ready`, the requested client size and applied scale. The probe wraps `CreateUI` and waits in a separate thread for the [loading overlay to release the HUD](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/game/gamemain.lua#L474-L551). A loaded hook file alone cannot prove a particular target callback ran. Check its effect explicitly.
3. Inspect `assertions`, `geometry` (left, top, right, bottom in client pixels, alpha and local hidden flag), then `frames` under `private_artifact_dir`. Open only the relevant PNG and crop. Without vision, give the user the images with measured results. `frames_saved_unreviewed` still needs [visual review](visual-testing.md). Calling a handler directly leaves `native_input` unchecked.
4. For a failure, read the indicated `lua_fault_lines` in the local `game.log` and the last `FAF-QA/1` or `FAF-SMOKE/1` event. A missing check differs from a negative assertion. Recognized Lua failures and explicit errors fail a scenario. Inspect other warnings too, including separately reported stock icon lookup failures before session start. Fix the source or fixture, rerun with identical arguments, then change one of `--window` or `--ui-scale`. Each run gets a new directory and `result.json`.

## Scenario contract

- Declare 1–13 unique checks and up to 32 ordered frame names in the header comments. Use short ASCII identifiers as in [smoke evidence](smoke-evidence.md). The runner adds `profile`, `scale` and `window`. Call `qa.check(name, condition)` once per check. Missing, duplicated or unexpected assertions fail. In LuaPlus, keep waits **outside** `pcall` to avoid a yield across the C-call boundary.
- Sample settled controls with `qa.rect(name, control)` using unique names. Use [qa.layout](visual_layout.lua) for bounds and separation. Pass the returned rectangle or a hand-picked pixel region to `qa.capture(name, rect, seconds)`. Omit the rectangle for the whole client. Record the old rectangle before hiding. The full PNG accompanies each crop.
- For motion, use distinct frame names and shorten the default two-second hold between states. Check the recorded game times and missing frames. These are discrete samples with capture overhead. For quick transitions vary the sample delay in separate runs. Each capture adds a temporary 16×8 marker at the upper left. A stale marker, blank frame, wrong size or missing window fails capture.
- The runner checks staged `gamemain.lua` UI hooks automatically. Repeat `--require-hook /mods/ExampleUI/hook/lua/ui/game/chat.lua` for other required loaded hooks. Hook-only mods can use their normal in-game effects as assertions.

## Installation and data boundaries

`--discover` reads ProgramData's FAF build metadata, literal paths from `fa_path.lua`, the Windows preferences folder and, in replay mode, native replay headers. Replay discovery prefers a cached retail-map replay with an empty sim-mod block. Both modes check map files, x86 engine stamps, Lua archive and pinned init. Use `--faf-root`, `--retail-root`, `--replay` and optional `--map-dir` to override. For manual mode supply the install paths, either `--skirmish` or `--replay`, `--prefs-dir`, `--expect-build 3841` and `--expect-init-sha256 ee450165b1870ca596c5f0997a299e1362d9915f9de17d0bd0275bb664eb236a`. Generated mount paths require ASCII.

A native `.scfareplay` carries a build number without a wrapper signature. With discovery and an explicit native file, `--replay-metadata` checks the matching `.fafreplay` header for completion, game, sim mods, map if named and `build_signature`. The caller must establish that both files represent the same payload. For a wrapper alone, [prepare a native copy](smoke-evidence.md#is-this-replay-worth-trying).

The test uses a private copy of the runtime, map overlay and selected mods, plus a fresh [preferences basename](https://github.com/FAForeverRustClient/FAForeverRustClient/blob/c942e414e2d8ea4d66126ef3592cf8b8d8611f68/crates/faf-app/src/infra/paths.rs#L53-L104). In a 3841 control run an absolute `/prefs` path was appended to the profile directory. The map loaded with an empty active-mod list and no probe hook. Check both the session list and the hook when diagnosing a missing UI. Trusted code retains account permissions. Stock 3841 [mounts preferences and clears shader caches](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/init_faf.lua#L608-L665) and [reads ordinary Game.prefs for icons](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/system/Blueprints.lua#L124-L153). Avoid concurrent play or updates.

Scenario runs back up Game.prefs if present and hash it, the map, mod sources and any selected replay. Repeat `--protect PATH` for saves, vault directories or other data (excludes descendant Git metadata). Timed observation requires `--backup-prefs` for a backup. Check `protected_inputs`, both hashes and cleanup flags. A changed snapshot requires investigation. Preserve both versions. Exit uses the stock quit path with an owned-process deadline and close/terminate fallback. After confirmed exit the runner removes the disposable preferences and runtime copies. Keep the remaining backup, test profile, images, JSON and log private.

## Capture choice

Checked on Windows with FAF 3841 [f643861](https://github.com/FAForever/fa/tree/f643861f1a37c4f7d72d66582d7cd495c442a515), 2026-12-21 and 2026-12-22. The engine's [Dump_Frame](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/keymap/keyactions.lua#L1871-L1874) uses the game's screenshot route. [PrintWindow](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-printwindow) gives a specific client area without desktop capture. A bounded worker handles blocking calls. The runner requests a non-activating launch and posts WM_NULL to wake the owned window after capture. FAF can take focus. Use a visible, unminimized window in an interactive session. If the driver cannot return fresh frames, repeat without capture and mark visuals unverified.

[Windows Graphics Capture](https://learn.microsoft.com/en-us/windows/apps/develop/media-authoring-processing/screen-capture) offers window frame streams with more interop setup. [DXcam](https://github.com/ra1nty/DXcam) targets high-rate capture with additional packages. [Airtest](https://github.com/AirtestProject/Airtest) adds image matching and template maintenance across scales. [PyDirectInput](https://github.com/learncodebygaming/pydirectinput) sends system input that depends on focus. Direct UI actions and occasional PNGs keep this route usable without these dependencies.
