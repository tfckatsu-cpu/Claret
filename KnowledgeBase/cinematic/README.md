# Stage an offline FAF cinematic

Use [faf_cinematic.py](../faf_cinematic.py) only for an explicit request to stage or film a scene.
For QA, keep using [faf_run.py](../replay-runner.md). Its stock maps, fixtures, probe,
timeouts and evidence rules are unchanged. Cinematic has no diagnostic PASS, replay input,
user Lua, extra mods or multiplayer mode.

## Try Dual Gap

Use the [Windows setup](../first-check.md#python-on-windows) and review the
[installation and data boundaries](../replay-runner.md#installation-and-data-boundaries).
This command requires a trusted local FAF 3841 x86 installation at the runner's pinned
fixture revision, the retail game including SCMP_036, and a trusted, unpacked terrain.
The [example](dualgap.json) uses Dual Gap Adoptive v0023 (1024 × 1024). Supply your own
local path. No map files are distributed or downloaded.

From the repository root in PowerShell, choose an existing private output directory
on a fixed local drive with a short ASCII path outside the inputs.

```powershell
$sceneArgs = @(
    '--scene', 'KnowledgeBase/cinematic/dualgap.json',
    '--terrain', 'C:\Maps\dualgap_adoptive.v0023\dualgap_adoptive.scmap',
    '--output-root', 'C:\QA\shots'
)
py -3 -I -B KnowledgeBase/faf_cinematic.py preflight @sceneArgs
```

`candidate` means the inputs passed preflight. If the stock shader cache is populated,
obtain permission for normal cache changes before adding `--allow-shared-cache` to
both commands. Never clear the cache to make preflight pass. Only use
`--qualified-test-session` on an authorized exclusive test desktop with other games closed.
The runner uses a disposable profile and a private map. Stock engine effects still apply.

```powershell
py -3 -I -B KnowledgeBase/faf_cinematic.py run @sceneArgs --qualified-test-session
```

By default the shot plays muted in a 1600 × 900 window with the HUD hidden. Esc skips
the shot. The game exits at the last keyframe. Run again for a fresh world.
Use the same options for preflight and playback.

| Option | Effect |
|---|---|
| `--fullscreen` | Use the primary desktop mode and enable game effects at master volume 35. Music stays off. Cannot be combined with capture or recording. |
| `--capture` | Save six PNGs of the game client, sampled by elapsed wall time. |
| `--record` | Save silent `review.avi` (MJPEG, 24 fps) from the window only. Requires an interpreter with Pillow and JPEG support. May be combined with `--capture`. |

Recording reserves 2 GiB beyond staging and limits video payload to 1.5 GiB. Missed
frames repeat the previous image to preserve wall time. Compare `readbacks` to
`frames` before judging smoothness. Simulation slowdown can lengthen the movie.
Keep the window visible and at its requested size. No desktop or audio is recorded.

Inspect `cinematic.json`, `game.log` and requested media in the reported private job
directory. A `played` result confirms the session, display mode, start interval and
processed event count. It cannot confirm every order succeeded or that the shot looks
right. A destroyed group or target can leave an order with no effect. A skipped shot
can leave partial PNG samples. Keep logs, paths and footage private unless approved.

## Write a scene

Only the selected `.scmap` is copied. The tool generates a private scenario, save
and battle script. Vault map scripts, markers and adjacent custom assets are omitted.
Use self-contained terrain up to 256 MiB with each dimension a power of two from
64 to 4096. Check terrain height, passability and unit clearance visually.

Use UTF-8 JSON up to 64 KiB with integer numbers and exactly these four keys.

* `version` is `1`. `start` is the player marker `[x, z]`. Keep all horizontal positions,
  including formation edges, at least four units inside the map.
* `camera` contains 2–64 keys of the form
  `[tick, focusX, focusY, focusZ, heading, depression, distance]`. Use strictly
  increasing ticks from 0 to a final tick of 20–1200. Focus Y is absolute (0–512).
  Heading spans −3600 to 3600 degrees, depression 5–90 degrees and distance 10–4096.
  The camera interpolates between keys using game time. Use continuous heading values
  across a full turn, for example 350 to 370.
* `events` contains 1–512 records in time order, starting at tick 0 and ending
  before the last camera tick. Each has `tick`, `op` and `name`. Group names start with
  a lowercase letter and use up to 24 lowercase ASCII letters, digits or underscores.

| Operation | Additional fields |
|---|---|
| `spawn` | New group with `army` (`blue` or `red`), stock blueprint ID `unit`, `x`, `z`. Optional `heading` (−360 to 360 degrees) and `altitude` (0–100 above the surface) default to zero. |
| Formation on `spawn` | Optional `count` (1–128, default 1), `columns` (1–count, default count), signed column spacing `dx` and row spacing `dz` (−512 to 512). Use nonzero spacing on each repeated axis. Maximum 512 units across the shot. |
| `move`, `advance`, `patrol` | Existing group and destination `x`, `z`. Advance uses aggressive movement. |
| `attack` | Existing group and `target`, a previously spawned opposing group. Targets the first surviving member. |

There are ten ticks per simulation second. The opening spawns happen under a black
frame with neutral armies and weapons held. Aircraft with positive altitude get a
straight approach along their heading. After **15 ticks (1.5 simulation seconds)**
the script clears the approach orders, enables combat and starts the camera and event
clock at zero. Later spawns and orders follow file order without an extra delay.
The example runs for 21 simulation seconds with 168 units and 64 events.
