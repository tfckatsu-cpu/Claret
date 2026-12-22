# First Windows check

Use PowerShell **in this folder**. You need a trusted UI-only mod, retail Forged Alliance and stock **FAF 3841 x86**. No lobby, replay, mod installation or custom launcher. `--quick` means `--discover --skirmish SCMP_036 --capture`. **It never searches for replays.** If the project restricts install discovery, use [manual paths](#manual-paths) instead.

## Check, then run

1. Check Python and runner imports. This does not inspect the game.

   ```powershell
   .\faf.ps1 doctor
   ```

2. Use the UID from `mod_info.lua`, the absolute folder containing it and a separate private output directory. Choose a short ASCII output path. Repeat `--ui-mod UID DIR` for required UI dependencies.

   ```powershell
   $out = (New-Item -ItemType Directory -Force "$env:TEMP\FafQA").FullName
   $qa = @('--quick', '--output-root', $out, '--ui-mod', 'example-ui-1', 'C:\Projects\ExampleUI')
   .\faf.ps1 preflight @qa
   ```

3. Expect `status: candidate`, `replay_search: false`, the mod and probe in `expected_uids`, plus the planned hooks, checks and frames. No game has started. On `blocked`, read `reason` and `hint`. If normal shared shader cache changes are approved, add `$qa += '--allow-shared-cache'` and repeat preflight. Never delete the cache to pass a check.
4. On an authorized, exclusive interactive desktop with no match or update running, accept the [effects below](#access-by-mode) and run. Keep the game visible and unminimized.

   ```powershell
   $result = .\faf.ps1 run @qa --qualified-test-session | ConvertFrom-Json
   $result | Select-Object status, reason, active_mod_set_matches, ui_ready, assertions, private_artifact_dir
   $result.frames | Format-Table name, status, file, crop
   ```

Exit codes: `0` success, `1` failed or missing evidence, `2` blocked. Require `PASS`, open the PNG in `private_artifact_dir`, and inspect the relevant UI. The default checks activation, hooks, player session, HUD, size and scale. **It cannot know how to open your panel or what the values should be.** Add a scenario for that. [Read failures and iterate](replay-runner.md#read-the-result-and-iterate).

## Try the included mod

Use this **instead of step 2** for a complete example. No installation or edits:

```powershell
$out = (New-Item -ItemType Directory -Force "$env:TEMP\FafQA").FullName
$qa = @('--quick', '--output-root', $out, '--ui-mod', 'example-ui-1',
        (Resolve-Path .\examples\ExampleUI).Path, '--scenario', 'scenarios\panel.lua')
.\faf.ps1 preflight @qa
```

Continue at step 3. The [hook](examples/ExampleUI/hook/lua/ui/game/gamemain.lua) creates a hidden [panel](examples/ExampleUI/panel.lua). The [scenario](scenarios/panel.lua) opens it after HUD readiness, checks bounds and `Ready: Ж`, captures it, invokes Escape, observes the focus-release call and edit destruction, then captures the closed state. Direct handlers do not prove physical typing or the next hotkey. Adapt the scenario outside the mod. Use a [world fixture](replay-runner.md#prepare-a-world-from-json) only when you need specific game state.

## Python on Windows

The [helper](faf.ps1) tries `py -3`, `python.exe` and `python3.exe` on PATH, skipping WindowsApps aliases that may open the Store or deny access. It runs a version and library probe, not just a filename check. No downloads or package installs. A working Python 3.9+ with the standard library is required.

For an approved portable interpreter or a bundled runtime exposed by your agent (including Codex), use the exact executable path supplied by that environment. No system Python or PATH change is needed. An explicit path disables fallback:

```powershell
$env:FAF_PYTHON = 'C:\Approved Tools\Python\python.exe'
.\faf.ps1 doctor
```

If PowerShell scripts are restricted, call the same runner directly: `& $env:FAF_PYTHON -I -B .\faf_run.py preflight @qa`. Substitute `run @qa --qualified-test-session` for the actual check. If no approved interpreter works, report that blocker; [inspect existing evidence](smoke-evidence.md) or give a [manual game check](testing.md#in-game-checks).

## Access by mode

| Mode | Additional reads |
|---|---|
| `--quick` or `--discover --skirmish SCMP_036` | Windows known folders, FAF `.faf_build.json`, and literal `fa_path` from `fa_path.lua` if `--retail-root` is omitted. No replay or user mod search. |
| `--discover --replay FILE` | Checks the supplied native replay, optionally its specified wrapper metadata. No replay search. |
| `--discover` without a skirmish or replay | Searches native replay headers in the local FAF client cache, FAF `replays` and configured vault `replays`. Use only when those locations are in scope. |
| Manual | No client config or replay discovery. The installed files, Windows preferences location and normal checks below still apply. |

**Both preflight and run** check running game processes, install paths, FAF `bin` and `gamedata`, retail `gamedata`, `maps`, `movies`, `fonts` and `sounds`, the selected map, supplied mods and scenario, output space, preferences and shader cache. Scenario checks hash `Game.prefs` if present and the selected inputs. The preferences directory must match Windows' actual known folder. If these reads exceed project permissions, stop before preflight.

**Run only:** the runner stages a private runtime and vault with the selected mods and disposable probe. The game uses retail assets and a temporary preferences file in the real profile directory. Stock code can read ordinary `Game.prefs` and change shader caches. The runner is not a sandbox. After confirmed exit, check `stage_removed`, `disposable_prefs_removed` and `protected_inputs`. Keep the job directory private: JSON, game log, frames, local recording and possible preferences backup. [Full boundaries](replay-runner.md#installation-and-data-boundaries).

## Manual paths

Replace the example install paths. Use this **instead of** the quick arguments, then follow steps 3–4. Omit `--capture` for state-only checks. Do not add `--quick` or `--discover`.

```powershell
$out = (New-Item -ItemType Directory -Force "$env:TEMP\FafQA").FullName
$qa = @('--faf-root', 'C:\ProgramData\FAForever', '--retail-root', 'D:\Games\Forged Alliance',
        '--prefs-dir', "$env:LOCALAPPDATA\Gas Powered Games\Supreme Commander Forged Alliance",
        '--expect-build', '3841', '--expect-init-sha256', 'ee450165b1870ca596c5f0997a299e1362d9915f9de17d0bd0275bb664eb236a',
        '--skirmish', 'SCMP_036', '--capture', '--output-root', $out,
        '--ui-mod', 'example-ui-1', 'C:\Projects\ExampleUI')
.\faf.ps1 preflight @qa
```
