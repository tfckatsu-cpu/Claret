# Check one replay or one smoke log

Use [faf_smoke.py](faf_smoke.py) when you already have a candidate replay or a **closed** QA game log. It reads local files; it does not start FAF, install mods, change preferences, unpack replays or capture the screen. Python 3.9+, no packages. Run from this guide's folder; on Windows use `py -3` in place of `python3`.

## Is this replay worth trying?

```text
python3 -B faf_smoke.py replay "QA.scfareplay" --expect-build 3841 --maps-root "maps"
```

Replace the example build with the intended installation's version. Both flags are optional; omitted checks are `not_requested`. The native header supplies the **recorded engine build** and a virtual map path. The map check only looks for that exact loose `.scmap` under the one maps directory you supply, using host case rules. It refuses unsafe names and linked children. `candidate` is **not** loader compatibility: the replay body, mount priority, scenario scripts, dependencies and map content were not validated. Failure to find a loose file says nothing about other roots or packaged maps. [Native fields and their meaning](https://github.com/FAForeverRustClient/FAForeverRustClient/blob/c942e414e2d8ea4d66126ef3592cf8b8d8611f68/crates/faf-app/src/infra/game_updater/replay_version.rs#L18-L86).

A `.fafreplay` is a different input: only its bounded JSON header is examined. A complete flag, container version or compression declaration does **not** identify the engine build. `declared_incomplete` or `needs_native` is not a pass. Use an already available native file or prepare one with a trusted client **inside an isolated test installation**; do not rename the file, assume a build or change a player's install. [Client's wrapper handling](https://github.com/FAForeverRustClient/FAForeverRustClient/blob/c942e414e2d8ea4d66126ef3592cf8b8d8611f68/crates/faf-app/src/infra/replay/playback.rs#L435-L479). Both header readers are limited to 64 KiB.

## Did the target callback run and satisfy its checks?

1. Before a disposable run, choose a fresh nonce (`python3 -c "import secrets; print(secrets.token_hex(16))"`), the target mod's exact UID and one or more observable assertions. A separate preferences file alone does **not** isolate the game: [FAF 3841 startup also uses the OS user cache and real mounts](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/init_faf.lua#L608-L665). Don't launch against a player's profile to obtain a log.
2. Instrument only a disposable copy. The `hook` marker belongs **inside the target callback** when it actually runs, not in the helper that loads it. Emit it once. At the scenario checkpoint inspect actual post-action state, then emit `end` when all planned checks finish. Missing state is not a pass. Keep the probe out of the shipped mod.

```lua
local qa = 'FAF-SMOKE/1 REPLACE-WITH-FRESH-NONCE example-overlay-1 '
-- At first entry to the target callback:
LOG(qa .. 'hook')
-- From the scenario, after normal creation, pass the actual control here.
local function CheckPanel(panel)
    LOG(qa .. (panel and 'pass panel-exists' or 'fail panel-exists'))
    LOG(qa .. 'end')
end
```

3. Use the same nonce and UID to inspect **one run's closed game log**:

```text
python3 -B faf_smoke.py log "QA.log" --run REPLACE-WITH-FRESH-NONCE --uid example-overlay-1 --expect panel-exists
```

Repeat `--expect NAME` for each assertion (1–16 distinct). Run IDs are 32 lowercase hex characters; UIDs and assertion names are short ASCII identifiers (letters, digits, dot, underscore or hyphen; start alphanumeric). An optional `probe` marker says the QA helper ran; the stock [session UID list](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/SessionInit.lua#L12-L25) separately shows which mods were enrolled. Neither substitutes for `hook`. The verifier requires whole `info: FAF-SMOKE/1 <run> <uid> ...` lines, one `hook`, exactly one `pass NAME` or `fail NAME` per expected check after it, and a final `end`. Don't reuse an old nonce or accept markers printed by a mock. Markers are not authentication.

**Result:** one compact JSON object after argument parsing; no raw log lines or player paths. CLI usage errors can instead return a diagnostic on stderr with no JSON. Exit **0** = requested preflight checks met or expected log assertions passed; **1** = evidence incomplete, negative, out of order or the log contains an explicit error; **2** = bad arguments, unavailable/unsupported input or limit exceeded. A log over 16 MiB is refused, not silently truncated. Exact leading `warning:` and `error:` lines are counted across the whole file, not attributed to the target. An error with passing assertions gives `logged_errors` (exit 1); investigate warnings too. Other log formats, unprefixed faults and crashes are not ruled out. Control existence is not proof of visibility, a real click or a successful live match; use a separate [in-game check](testing.md#in-game-checks) for those claims.
