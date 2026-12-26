# First Windows check

Use PowerShell in the folder containing `faf_run.py`; Wherever you copy or distribute the guide, retain its original licence notice and applicable third-party notices. For **archive-only** work, skip the runner and [query just the supplied archive](README.md#find-one-api). Game checks require trusted UI mods, retail Forged Alliance and stock FAF 3841 x86.

## Python on Windows

Run these commands directly, even with Restricted execution policy. Set `$py` to an approved Python 3.9+ executable. Use `$env:FAF_PYTHON` for a portable or embedded Python. With the Windows Python launcher you can substitute `py -3` for `& $py` throughout.

```powershell
$py = $env:FAF_PYTHON
if (!$py) {
    $py = (Get-Command python.exe -CommandType Application -All -ErrorAction SilentlyContinue |
        Where-Object Path -NotLike '*\Microsoft\WindowsApps\*' | Select-Object -First 1).Path
}
# Optional fallback for Codex with its packaged node.exe on PATH
if (!$py) {
    $node = Get-Command node.exe -All -ErrorAction SilentlyContinue |
        Where-Object Path -Like "$env:ProgramFiles\WindowsApps\OpenAI.CodexPrimaryRuntime.*\dependencies\node\bin\node.exe" |
        Select-Object -First 1
    if ($node) { $py = (Resolve-Path (Join-Path (Split-Path $node.Path) '..\..\python\python.exe')).Path }
}
if (!$py) { throw 'Set $py to a trusted python.exe or use py -3' }
& $py -I -B .\faf_run.py doctor
& $py -I -B .\faf_run.py access --quick
```

Where scripts are allowed, `$py = (.\faf.ps1 doctor | ConvertFrom-Json).python` also checks the active venv, Conda, launcher, PATH and packaged Codex runtime. An explicit `FAF_PYTHON` disables fallback.

| Symptom | Action |
|---|---|
| `PSSecurityException` | The helper was blocked before Python started. Use direct commands without changing policy. |
| `windowsapps_alias_skipped`, Store prompt or access denied at a shortcut | Select an approved executable directly. The shortcut alone cannot establish that Python works. |
| `python_not_found` or `python_start_failed` | Check interpreter availability, path and execution permission. |
| `runner_import_failed` | Check the named import, interpreter and complete KnowledgeBase bundle. |

## Access by mode

`access` previews the requested mode without inspecting the game. With `--config` it reads that file. Stop before preflight if these effects exceed your permissions.

- `--quick` selects discovery, SCMP_036 and capture. It reads FAF `.faf_build.json` and, unless given `--retail-root`, literal paths from `fa_path.lua`. **No replay search.** [Manual paths](#manual-paths) skip both files.
- Only `--discover` without a skirmish or explicit replay searches the client cache and replay folders. [Replay details](replay-runner.md#installation-and-data-boundaries).
- Both preflight and run check processes, path ancestors, FAF `bin` and `gamedata`, retail `gamedata/*.scd`, selected map, inputs, output space, known preferences directory, `Game.prefs` and shader cache. The engine mounts retail `maps`, `movies`, `sounds` and `fonts` whole. Both modes check their trees for links and offline entries.
- Run uses a fresh runtime, private vault, disposable probe and temporary profile in the real preferences directory. Stock FAF mounts that directory, can read ordinary settings and can change shared shader caches. Keep logs, screenshots and preferences backups private. The runner is not a sandbox.

## Check, then run

Try the included [panel](examples/ExampleUI/panel.lua) and [focus handoff](scenarios/focus.lua) in one session. Before copying the example for a different feature, check [runtime traps](luaplus.md#runtime-traps) even if your Lua syntax checks pass. Choose a private per-user output directory outside your repository, mod sources and game installation. Results can include a copy of the ordinary `Game.prefs` as well as screenshots and logs; do not stage or share the directory. Share only the individual evidence files that you have inspected and are authorized to share. Use the temporary parent below only if it is private to your user and outside all inputs. Otherwise set `$qaParent` to an approved private directory. Use short ASCII paths for retail and runtime mounts. If your output path contains non-ASCII characters, add `'--scratch-root', 'C:\QA\Runtime'` to `$qa` with a separate existing private ASCII directory.

```powershell
$qaParent = [IO.Path]::GetTempPath()  # replace if unsuitable; verify privacy and location
$out = (New-Item -ItemType Directory -Path (Join-Path $qaParent ('FAF-QA-' + [guid]::NewGuid().ToString('N')))).FullName
$qa = @('--output-root', $out, '--ui-mod', 'example-ui-1',
        (Resolve-Path .\examples\ExampleUI).Path, '--scenario', (Resolve-Path .\scenarios\panel.lua).Path,
        '--scenario', (Resolve-Path .\scenarios\focus.lua).Path)
$mode = @('--quick')
& $py -I -B .\faf_run.py preflight @mode @qa
```

For your own mod replace the UID and absolute directory with the exact current mod payload, including intended uncommitted changes. If the mod is itself a Git repository, prepare a separate clean package directory with its real folder name, current manifest and all files intended for distribution. Do not copy `.git`, private outputs or unrelated project files; do not delete the original repository or use only the last committed version when testing edited files. Repeat `--ui-mod UID DIR` for dependencies. Remove the example scenarios for **load only**, then adapt [panel.lua](scenarios/panel.lua) outside the mod to check a real effect. Use `--require-hook /mods/MyUI/hook/lua/ui/game/chat.lua` for a specific lazy hook when the scenario should load it.

Expect `candidate` with the planned UIDs, hooks, checks and frames. No game has started. On `blocked` read `reason` and `hint`. If ordinary cache changes are approved, use `$mode += '--allow-shared-cache'` and retry. Never clear the cache to pass.

Use an authorized exclusive desktop with no game or update running. Keep FAF unminimized and avoid clicking it. The runner requests [temporary foreground protection](replay-runner.md#windows-foreground-focus) on startup. After an edit, repeat this `run` command; it rechecks inputs and stages fresh copies. A game-menu restart of an existing staged session still loads its old copied files. Compare the new `run_id` and `mod_sha256` in the private result.

```powershell
$result = & $py -I -B .\faf_run.py run @mode @qa --locale RU --qualified-test-session | ConvertFrom-Json
$result | Select-Object status, reason, failed_checks, unverified_checks, mod_hooks_unverified, private_artifact_dir
$result.frames | Format-Table name, status, checks, file, crop
```

`load_verified` confirms startup and required evidence only. `PASS` applies to the declared scenario checks. The example expects `Готов: Ж`, a closed panel and the next edit accepting `Ж` via a Lua handler. Open the PNGs and mark only files actually inspected in `review.csv`. [Save arguments, vary scale and diagnose failures](replay-runner.md#read-the-result-and-iterate).

## Manual paths

Replace `$mode` before preflight. Supply the actual Windows preferences folder even when an agent redirects `LOCALAPPDATA`. Omit `--capture` for state checks alone.

```powershell
$mode = @('--faf-root', 'C:\ProgramData\FAForever', '--retail-root', 'D:\Games\Forged Alliance',
          '--prefs-dir', "$HOME\AppData\Local\Gas Powered Games\Supreme Commander Forged Alliance",
          '--expect-build', '3841', '--expect-init-sha256', 'ee450165b1870ca596c5f0997a299e1362d9915f9de17d0bd0275bb664eb236a',
          '--skirmish', 'SCMP_036', '--capture')
& $py -I -B .\faf_run.py access @mode @qa
& $py -I -B .\faf_run.py preflight @mode @qa
```
