# Measuring FAF UI performance

## Method (user-run, reproducible)

1. Choose a replay that plays on the FAF build under test. Fix map, camera, resolution, UI scale, graphics, speed 1x, VSync off.
2. Choose one interval (e.g. 05:00–10:00 game time) and warm up every run the same way. Record the interval actually used.
3. Baseline A: target feature off, required libraries still enabled. Variant B: only the target feature on. Add a clean-UI baseline if library cost also matters. Save the mod list with UIDs.
4. Three runs each, alternating A/B, with restarts. Camera fixed — movement and zoom change overlay cost.
5. Same capture tool for raw frame times. Average FPS = frames / duration. 1% low = `1000 / average time of the slowest 1% of frames (ms)`. Record average frame time separately; never mix definitions from different tools.
6. Record process memory at interval start and end (working set and private bytes separately). This is not Lua-only memory and does not prove a leak without longer observation.
7. Save each run's `game.log`; count warnings/errors, group repeated stacks (one stack with repeated lines is one error). Compare median and spread of three runs; effects inside the spread are inconclusive.

## Interpreting results

A mocked operation count can show that work is bounded, not that FPS improved. Separate frame drawing from discovery, prefer events when available, and test a change with identical match conditions and active dependencies. Capture raw frame times before rewriting an API layer or attributing a bottleneck to a library.
