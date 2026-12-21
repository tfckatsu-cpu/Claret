# Run a local FAF UI smoke test on Windows

Use this route only for an owner-approved **offline replay** with a trusted game install, replay, map and UI-mod sources. It requires a working interactive Windows desktop, retail Forged Alliance, the audited stock **32-bit FAF 3841** layout and Python 3.9 or later. It does not install software, log in, update FAF or join a match. If any inputs are untrusted or stronger isolation is required, use an approved disposable guest instead.

The runner stages copies of the game runtime and selected mods into a fresh private job. It uses a new preferences basename and profile, never switches the live profile, and does not stage anything in the ordinary mod vault. **This is separation of test files, not a sandbox.** Stock FAF 3841 [mounts the preferences directory and can clear its shader cache](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/init_faf.lua#L608-L665); even a separate profile does not prevent [a stock blueprint read of ordinary Game.prefs](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/system/Blueprints.lua#L124-L153) or OS access by trusted code. The runner does not firewall the process. Do not select network modes. Avoid concurrent gameplay, update or vault writes. A successful hash comparison proves matching final contents for the listed paths, not absence of reads or transient writes.

## Resolve inputs before launch

1. Locate the installed FAF root containing bin and gamedata, the retail game root, and the actual FAF preferences folder under the Local AppData known folder. Check effective paths if an agent shell redirects environment variables. Do not edit the installed init or fa_path.lua. The launcher accepts only an audited build/init pair. For this build, compare the installed init with the linked stock source and use the exact audited SHA-256 below. A custom build, x64, or a different init is not supported by this runner.
2. Use a matching native .scfareplay with no simulation mods and a trusted, already installed map. For a .fafreplay wrapper, first unpack a scratch copy with a trusted available tool, [then check the native header](smoke-evidence.md#is-this-replay-worth-trying). Do not invoke the regular client just to prepare the replay; it may update game assets and live preferences. Confirm offline replay provenance and map trust; file-format checks do not certify either.
3. Identify each exact UI-only UID and its dependency folders from mod_info.lua. Preserve literal mounted mod folder names expected by imports. Supply only the intended test mod and necessary dependencies. For a custom loose map, pass its matching map directory with --map-dir; do not shadow a retail map. Add the normal saves, existing vault mods and replays to the protected paths. The snapshot covers file contents and presence, excluding repository .git metadata. Keep output outside the checkout, game install, preferences, and vault.
4. Choose start state, actions and expected results, one baseline window size and scale, and a time limit large enough for those actions. Let the agent resolve existing paths and build numbers; ask the owner only if trust, permission, or a required fixture cannot be established.

From the repository root in PowerShell, fill the placeholders with **verified** paths and the init digest. The same arguments drive the read-only preflight and the run:

~~~powershell
$qa = @(
  '--faf-root', '<installed FAF root>',
  '--retail-root', '<retail FA root>',
  '--replay', '<native .scfareplay>',
  '--expect-build', '3841',
  '--expect-init-sha256', 'ee450165b1870ca596c5f0997a299e1362d9915f9de17d0bd0275bb664eb236a',
  '--prefs-dir', '<actual FAF preferences directory>',
  '--output-root', '<existing private output directory>',
  '--ui-mod', '<ui-only uid>', '<mod source folder>',
  '--protect', '<ordinary saves directory>',
  '--protect', '<ordinary mods directory>',
  '--protect', '<ordinary replays directory>',
  '--window', '1280', '800',
  '--ui-scale', '1.0',
  '--seconds', '180'
)
py -3 -B KnowledgeBase/faf_run.py preflight @qa
# Only with owner approval for the desktop test and after preflight passes:
py -3 -B KnowledgeBase/faf_run.py run @qa --qualified-test-session
~~~

Repeat --ui-mod for each dependency. If the stock init uses a nonempty ordinary shader cache, the runner refuses by default; only use --allow-shared-cache when the owner accepts normal shared cache churn. Never clear or move the cache to make preflight pass. Use the runner's --help for supported bounds, --map-dir and other options. The engine requires ordinary local paths; this runner currently restricts generated init paths to ASCII.

## Verify the run

- Expect a single visible target window owned by the launched process. Confirm the actual client area before clicking; the requested size is not proof of the real size. A maximized, occluded or wrong window invalidates coordinate evidence. Re-observe rather than sending repeated blind input.
- Check that the fresh log shows replay progress, intended UIDs and the target hook. Verify the unique QA profile and applied scale separately. The [engine's relative /prefs lookup](https://github.com/FAForeverRustClient/FAForeverRustClient/blob/c942e414e2d8ea4d66126ef3592cf8b8d8611f68/crates/faf-app/src/infra/paths.rs#L53-L104) is why the sidecar is a simple basename in the known prefs directory, not an absolute path. Boot and activation are not UI assertions.
- Test real open, click or shortcut, effect, close and repeat. Follow the [visual matrix and evidence rules](visual-testing.md#reproduce-observe-fix-repeat) to vary window size and scale independently. An agent without input control can run a test-only scenario that samples real controls, but must label that as direct execution, not routed input.
- Prefer the game's ordinary quit flow. On deadline, the runner closes only its own game process, with bounded forced termination if close is not acknowledged. During a run, stderr identifies the new process and its private job folder. Read the final JSON on stdout and verify actual exit and the protected-file comparison. The observation deadline starts after staging. Each run retains a full private staged copy; after confirmed exit, retain only the evidence needed and clean that exact job directory. If protected data changed, stop, keep any versions you have and tell the owner; never restore over a newer user write.
- Keep screenshots, logs and replays private and out of Git. The default checks the primary profile hash without copying its contents; use --backup-prefs only when the owner wants a backup and the output location is private. Share only relevant, reviewed crops. Report source/build, scene, window size and applied scale, what real input and pixels verified, and what remains untested. Do not publish a replay, cache, absolute path, backup, or session log.
