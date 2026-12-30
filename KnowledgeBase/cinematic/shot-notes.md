# Optional field notes for agents filming FAF

Use this page when planning or reviewing shots. The [player](README.md) runs
independently. These observations come from a ten-shot overhead edit on FAF 3841,
Draiget 2026.11.016, 2560 × 1440 at 60 fps. Adapt the choices to the current brief.

## Plan the cut first

Watch the reference in motion. Write down what stays fixed across the cut and
what the viewer should notice in the next 0.75 seconds. For this edit the white
UEF commander walking up the frame, scale and pace carried across every cut.
Everything around that walk could change.

Give each scene a different verb. A second convoy on different terrain still
reads as a convoy. The first convoy worked because a few Fatboys turned at
different times, small escorts threaded between them and tracks recorded the turns.
Carry that variation in movement into the next idea.

| What the viewer notices | How to stage it |
|---|---|
| An army comes ashore | Run the waterline diagonally across the frame. Let a few units reach land before the rest. |
| Lasers cross the path | Put two shielded targets off centre and aim fire at them. Leave the commander visible between the beams. |
| Engineers assemble a structure | Offset the build sites and vary the number of engineers. Cut while the beams converge. |
| Units arrive in flashes | Stagger the arrivals across the frame so the eye can follow the sequence. |
| Missiles lift off | Start the launch early. Frame the smoke and rising trails around the walker. |
| A city gives way to a giant structure | Break the street grid with missing blocks and crop the largest silhouette at the edge. |
| A walker passes stranded ships | Use ice, dark hulls at different angles and tiny moving units for scale. |
| Aircraft meet anti-air fire | Bring aircraft in from outside the frame. Keep the brightest bursts off the commander's silhouette. |
| A chain reaction spreads | Send the collapse diagonally through the generators. Check camera shake on each blast. |
| A shockwave sweeps past | Keep a patch of ground visible before and after the wave so its direction reads. |

These are examples from prior takes. Some used custom offline staging. The
[scene format](README.md#write-a-scene) supports spawn, move, advance, patrol
and attack. Group names have no special effects. Check the available actions
before promising a particular effect.

## Compose from overhead

* Start with the [calibration scene](overhead.json). On this setup ten outward
  wheel steps from minimum distance 5 gave 80. Heading 0°, depression 90° and
  native field of view showed roughly 78 × 44 map units. +Z went up, +X left.
  Compare the commander's size against the reference at the same aspect ratio.
* Pick level ground and check the sun direction first. A small subject can
  disappear into another unit's shadow even when the path is clear. White team
  paint still picks up the terrain lighting.
* Start with two or three unequal clusters. Mix large silhouettes, medium units
  and small fast movers. Let some enter from the edges. Give each cluster a
  direction, then vary headings, spacing and start times within it. Keep a seed
  so a reshoot can change one thing at a time.
* Leave roughly 4–6 units on each side of the short walking path, more for
  experimentals (try 8–9). Let traffic cross ahead or trail behind. A straight
  empty strip across the whole picture looks staged. Static structures can
  overlap at the margins if the silhouette stays readable. Check for shimmer.
* The camera predicts an unobstructed walk. If the commander turns, gets
  shoved or slips sideways, move the obstacle or the crossing order and reshoot.
  Locking the view to the unit's last simulation position produced visible steps.
* Check the commander's weapon as soon as the first enemy enters range.
  One take was spoiled by a shot from the lead. The overhead lead now holds
  fire automatically. Give passing extras `"holdFire": true` on their spawns
  and check the `hold_fire` list in preflight. Flag both sides for a peaceful
  crossing. For crossfire, leave only the intended shooters armed.

## Time the event

Opening spawns settle for 15 simulation ticks under black. Count cues from
`FAF-CINE action`, after that interval. Let the background action begin before
the walking order when it needs time to develop.

The launch test looked empty at ticks 0–36. Smoke appeared around 50–72 and
trails read well around 80–100. Moving the walk to tick 65 and ending at 101
put the best part of the launch behind a commander already at cruising speed.
Measure this again for a different weapon or map.

* For direct playback at −2 expect about 6.31 ticks per wall second. For extra
  source frames the slow takes used −6 and measured 2.508–2.514. Check
  `measured_ticks_per_second` against the requested rate before editing.
* At those nominal rates, play a −6 capture **2.511886× faster** for −2 delivery.
  Leave a direct −2 capture at 1×. The player does no retiming. Variable slowdown
  or freezes merit a new take. A single global speed change cannot repair them.
* For this edit, OBS captured only the game client at 1440p60, cursor hidden,
  audio off, with a separate recording setup. The built-in 24 fps AVI is useful
  for review. Keep normal recording settings and existing media intact.
* When the source repeats frames, group consecutive near-identical images.
  For each output time choose the closest group midpoint and use one actual
  frame from that group. Advance strictly through distinct groups. Check timing
  drift and reshoot if there are too few. Avoid blending fine tracks or shadows.

## Review every take against the reference

1. Compare the opening, middle and end at matched scale. Hide the filename.
   Can you see what changed from the last shot in the first 45 frames? Can
   you follow the white commander through the busiest part? Reject weak takes.
2. Play the exported cut at delivery speed. Then step through it on a textured
   patch of ground. A stall followed by a jump across the whole frame points
   to capture cadence or shake. A bright flash with steady ground can be fine.
   Adjacent grayscale differences flag possible repeats. Phase correlation on
   the ground helps separate camera movement from changing light.
3. Check long shadows at full resolution across adjacent frames and both
   halves of the picture. A straight moving line clipping unrelated shadows
   disappeared here with Draiget cascades at 0 and 4096 shadows. The overhead
   preset also keeps the native lens and disables explosion shake.
4. Grade per terrain. Compare white armour, dark machinery and surface detail
   side by side. Keep the cold cast of snow or the warm light of a city where it
   helps the cut. Protect bright beams and avoid crushing tracks into black.
5. Verify the final files for resolution, frame rate, frame count, hidden UI,
   clean start and end, and expected audio tracks. In this edit each 3-second
   select had 180 frames. Mark a strong 45-frame window with zero-based inclusive
   bounds, for example 60–104, and leave the rest for trimming.
