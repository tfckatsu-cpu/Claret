# Stage an offline FAF cinematic

Use [faf_cinematic.py](../faf_cinematic.py) only for an explicit request to stage or film a scene.
For QA, keep using [faf_run.py](../replay-runner.md). Its stock maps, fixtures, probe,
timeouts and evidence rules are unchanged. Cinematic has no diagnostic PASS, replay input,
user Lua, arbitrary mod list or multiplayer mode.

For composition, timing and review, see the [optional field notes for agents](shot-notes.md).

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

By default the stock engine plays muted in a 1600 × 900 window with the HUD hidden.
The disposable profile requests High graphics and High shadows (2048). Esc skips
the shot. The game exits at the last keyframe. Run again for a fresh world.
Use the same options for preflight and playback.

| Option | Effect |
|---|---|
| `--borderless` | Fit the window to the primary monitor, including the taskbar area. Supports capture and recording up to 3840 × 2160. Mutually exclusive with `--fullscreen`. |
| `--fullscreen` | Use the primary desktop mode and enable game effects at master volume 35. Music stays off. Cannot be combined with capture or recording. |
| `--engine draiget` | Stage a pinned local x64 engine alongside the required stock install. Request Vulkan and 4096 shadows. Near shadow cascades are disabled for overhead walks. Requires explicit shader cache consent. |
| `--claret-cinema MODS_DIR` | Also stage ReUI, ClaretCore and ClaretCinema from a trusted local mods directory. The JSON route retains camera control. |
| `--manual` | Apply the first camera key once, request a pause when action starts and leave the HUD, cursor, camera and exit controls to the player. Use a plain camera route without `cinema`, `overhead`, `--capture` or `--record`. Works with `--claret-cinema`. |
| `--cheats` | With `--manual`, enable the built-in offline debug controls in the disposable profile. Alt+F2 opens the unit menu with default bindings. The normal profile stays unchanged. |
| `--capture` | Save six PNGs of the game client, sampled by elapsed wall time. |
| `--record` | Save silent `review.avi` (MJPEG, 24 fps) from the window only. Requires an interpreter with Pillow and JPEG support. May be combined with `--capture`. |

Recording reserves 2 GiB beyond staging and limits video payload to 1.5 GiB. Missed
frames repeat the previous image to preserve wall time. Compare `readbacks` to
`frames` before judging smoothness. Simulation slowdown can lengthen the movie.
Keep the window visible and at its requested size. No desktop or audio is recorded.

In manual mode the normal startup deadline ends at `FAF-CINE manual ready`.
Unpause to start the orders. Later camera keys only bound event scheduling.
Exit the game normally to finish the private session and release its staged files.
The runner reports `manual_exit` without claiming automated playback completed.

Inspect `cinematic.json`, `game.log` and requested media in the reported private job
directory. A `played` result confirms the session, display mode, start interval and
processed event count. It cannot confirm every order succeeded or that the shot looks
right. A destroyed group or target can leave an order with no effect. A skipped shot
can leave partial PNG samples. Keep logs, paths and footage private unless approved.

## Film in a borderless window with Draiget and Claret Cinema

After approval for shader cache changes, reuse `$sceneArgs` above. Set the path to the
directory containing the three installed UI mod folders.

```powershell
$film = @('--borderless', '--engine', 'draiget', '--claret-cinema', 'C:\Mods',
          '--allow-shared-cache', '--capture')
py -3 -I -B KnowledgeBase/faf_cinematic.py preflight @sceneArgs @film
py -3 -I -B KnowledgeBase/faf_cinematic.py run @sceneArgs @film --qualified-test-session
```

The [window helper](../faf_borderless.py) follows the
[FAF Rust Client approach](https://github.com/FAForeverRustClient/FAForeverRustClient/blob/c942e414e2d8ea4d66126ef3592cf8b8d8611f68/crates/faf-app/src/infra/borderless.rs#L347-L389).
It removes the frame from the launched process's window and fits it to the primary
display without requesting focus. The adapter stays `windowed`. Keep the window
visible during startup. The player checks the client dimensions when the shot starts.

The [runtime check](../faf_cine_runtime.py) accepts the installed Draiget 2026.11.016
package (51b37d2-dirty) under `bin_x64` beside `bin`. It checks the executable,
compiler DLLs, Lua archive and engine files before and after staging. A different
package stops the run. Omit the option for stock playback. The x64 option requires
an existing Game.prefs so the runner can hold it read-only while the game runs.
The engine can write to shared graphics caches. No engine or mod is downloaded.

The optional Claret check reads the installed UIDs and requires Cinema's Core pin
to match. It checks the active set, UI hooks and Cinema drawer startup in the log.
The HUD stays hidden. This exercises Cinema startup in a player session, without
starting a second flight or testing Cinema's keyboard controls.

## Film a straight overhead walk

Use the [short calibration scene](overhead.json) with the retail terrain
`SCMP_036.scmap` in the same preflight and run commands. It needs no optional UI mods.
Select this mode by replacing the `camera` array with an `overhead` object.
Omit `cinema` so lens and shadow distance stay at engine defaults.

```json
{"overhead": {"commander": "lead", "focusY": 19, "ticks": 36, "speed": -2}}
```

* Name one `blue` UEF commander (`uel0001`) spawned at tick 0, heading 0,
  altitude 0. The whole blue army uses white paint in this mode. The named
  commander holds fire by default. Set `"holdFire": false` on its spawn to opt out.
* Give that group one `move` order along +Z, keeping X unchanged. Leave at least
  2 units plus 0.17 per remaining tick before the destination. The example uses
  53 units. The camera waits for the order tick, then follows a measured acceleration
  curve at render time. It cannot follow turns, collisions or changes in ground height.
* Set absolute `focusY` (0–512) near ground height plus one. `ticks` (20–1200)
  counts the entire shot including any delay before the move. Heading stays at 0°,
  depression at 90° and distance at 80. The player disables camera shake.
* Optional integer `speed` ranges from −6 to 0 and defaults to −2. The timeout
  and capture schedule account for it. A 36-tick shot takes about 5.7 seconds at
  −2 and 14.3 seconds at −6. The player preserves wall time in the recorded file.

Preflight reports the calculated origin, move tick, zoom and speed. Playback checks
the reported game speed and camera target zoom at the end of the shot, then records
`measured_ticks_per_second` in `cinematic.json`. Inspect the actual frames for drift
and uneven motion. See [timing and review](shot-notes.md#time-the-event) for slow captures.

## Set up the lens and shadows before playback

With `--claret-cinema`, add an optional `cinema` object beside `camera` in the
scene JSON. The following example starts wide, narrows the view over eight
simulation seconds and widens it again by the end of the Dual Gap shot.

```json
{
  "cinema": {
    "nearFov": 90, "farFov": 85,
    "nearPitch": 25, "farPitch": 70,
    "shadowLod": 800, "shadowSize": 4096,
    "timeline": [
      {"tick": 80, "nearFov": 60, "farFov": 60},
      {"tick": 140, "shadowLod": 600},
      {"tick": 210, "nearFov": 85, "farFov": 85}
    ]
  }
}
```

Use any subset of the six initial fields. Omit `timeline` for a fixed preset.
The runner applies initial values through Cinema's Director under the black frame.
It rejects the block without `--claret-cinema`. For regular camera routes without the block the original
75° FOV, shadow distance 450 and engine-specific shadow resolution remain in effect.

| Field | Integer range | Effect |
|---|---|---|
| `nearFov`, `farFov` | 10–180 | Near and far field of view in degrees. Set both equal for the same angle across zoom levels. |
| `nearPitch`, `farPitch` | 10–180 | Cinema's camera pitch settings. Use the depression in each `camera` key to set the actual angle of a scripted shot. |
| `shadowLod` | 100–1000 | Shadow render distance. |
| `shadowSize` | 100–2048 on stock or 100–4096 on Draiget | Shadow map resolution. Use 2048 for the stock engine in this example. |

Use up to 64 timeline keys in increasing order from tick 1 through the last camera tick.
Each key specifies a target for one or more fields that have an initial value.
Each field follows its own smooth curve between targets, independent of other
fields' keys. Repeat a value at a later tick to hold it until then. Resolution
changes in a single step at the target tick to avoid reallocating a shadow map
every frame. All times use the camera's simulation clock, after the settling interval.

The private report includes the requested `cinema` block. The player checks
`FAF-CINE visual` entries for initial settings and target values in the log.
These entries confirm that the controls accepted the values. Inspect captured
frames to assess the rendered view. No Cinema settings are saved to the regular profile.

## Write a scene

Only the selected `.scmap` is copied. The tool generates a private scenario, save
and battle script. Vault map scripts, markers and adjacent custom assets are omitted.
Use self-contained terrain up to 256 MiB with each dimension a power of two from
64 to 4096. Check terrain height, passability and unit clearance visually.

Use UTF-8 JSON up to 64 KiB with integer numeric values. Supply `version`, `start`, `events`
and either a `camera` route with optional [Cinema settings](#set-up-the-lens-and-shadows-before-playback)
or an [overhead walk](#film-a-straight-overhead-walk).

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
| Fire control on `spawn` | Optional boolean `holdFire`. Set it to `true` for every member of this group to hold fire, including late arrivals. Only the overhead lead defaults to `true`. |
| Formation on `spawn` | Optional `count` (1–128, default 1), `columns` (1–count, default count), signed column spacing `dx` and row spacing `dz` (−512 to 512). Use nonzero spacing on each repeated axis. Maximum 512 units across the shot. |
| `move`, `advance`, `patrol` | Existing group and destination `x`, `z`. Advance uses aggressive movement. |
| `attack` | Existing group and `target`, a previously spawned opposing group. Targets the first surviving member. |

There are ten ticks per simulation second. The opening spawns happen under a black
frame with neutral armies and weapons held. Aircraft with positive altitude get a
straight approach along their heading. After **15 ticks (1.5 simulation seconds)**
the script clears the approach orders, enables combat for unrestricted groups and
starts the camera and event clock at zero. Later spawns and orders follow file order
without an extra delay.

Preflight lists restricted groups under `hold_fire` when present. They can move,
patrol and be targeted. The player rejects `attack` or `advance` orders issued
to them. It checks their native fire state when action begins or when they spawn
later. Other groups can still shoot at them.

The example runs for 21 simulation seconds with 168 units and 64 events.
