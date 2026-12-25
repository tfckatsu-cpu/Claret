# Experimental reclaim verification

**Decision:** a standalone UI-only draft beside the archived grid prototype, not a change to any shipped mirror. The competing overlay is a behavior/performance reference; this package contains no ReUI code or assets. No game executable, live graphics, mouse driver, Vault upload or PR merge was used to verify this draft.

## Reproduce from the repository root

Use Lua 5.3+ or `texlua` (the fixtures provide FAF 5.0 compatibility shims; product files target FAF LuaPlus). No dependency download for these three tests.

```sh
texlua Experimental/ClaretReclaim/tests/test.lua
texlua Experimental/ClaretReclaim/tests/index.lua
texlua Experimental/ClaretReclaim/tests/edge-bench.lua
```

- **UI fixture:** loads the installable game hooks and settings, including a handler cached before CreateUI. Checks inputs untouched, real XYZ anchoring with nonzero origin and fractional UI scale, separate points, filtering and transparent caps, overlapping inspector records, hidden/idle/split/paused behavior, settings, cleanup, rewind, and pass-through when ReUI.Reclaim is enabled. Its projection double deliberately returns **only numeric [1],[2]** from the batch API; [FAF's native extension](https://github.com/FAForever/FA-Binary-Patches/blob/b8f962b56d62271301041801eb7390f1fd582135/include/utility.h#L51-L58) does not give these results named x/y fields.
- **Index differential:** the candidate queries and a separate flat scan+sort oracle receive the same input. Includes 100/1k/10k/50k props, dense and sparse scenes, translated and rotated windows, playable-area shrink/expand, fractional masses, moves, deletion/reuse, stable ties, elevated close neighbors and caps. Expected results are exact totals, IDs and all XYZ coordinates, not arbitrary 0–100 ratings.
- **Hostile edge:** 49,999 heavy props beyond an edge and one much lighter one just inside, all in one coarse bucket. An earlier version visited 50,000 records and popped 50,000 frontier entries; the current version returns the right ID with zero boundary-record tests and one pop on that 50k fixture. Elapsed milliseconds are informational, not a test threshold.
- **Independent review:** a separate source-backed harness ran the pinned [FAF 3841 Prop producer](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/sim/Prop.lua#L387-L421), [UserSync consumer](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/UserSync.lua#L264-L275), stock option saving and the mod hooks with mocked engine/MAUI. It checked split views, observer mode, no hook ownership alongside ReUI.Reclaim and no prop projections/control setters over 120 settled identical UI frames. A seeded additional differential passed 9,060 mixed updates over 755 viewport comparisons. Neither a source harness nor an operation count establishes live-game FPS.

## Why spatial buckets don't lose the wrecks

Each entity ID has its own mass and copied XYZ. New data updates a bucket heap; a busy 32-unit bucket is refined into four-unit sub-buckets. A deletion removes the ID. Buckets accelerate queries and sum mass; **no bucket position enters the renderer**. Fully contained buckets contribute exact counts and sums without scanning individual props. Partial buckets test records against the actual polygon and playable area; a small bounded heap competes with the best entries of fully contained buckets. Ties are deterministic. Worst case, a visible edge crossing a dense terminal leaf still requires a linear pass. Memory scales with known IDs; the index still receives and buffers the normal stream while the overlay is hidden.

The geometry/selection pass (about every 100 ms while visible) is separate from cached camera projections and a limited pool of non-interactive controls. Offscreen-only updates can skip a stable view. The camera checks four ground corners even when the visible overlay is idle: “no prop scans/projections” does not mean “zero CPU”.

## Matched source-level comparison, not a frame-rate benchmark

A direct run of **4z0t's ReUI.Reclaim 1.2.1** selection paths (exact and optional distance grouping), a stock 3841 source harness, and the Claret index used the same deterministic workloads. ReUI's full-scan, exact-copy/grouping and pool sort paths were measured outside this repo; no reference mod was redistributed. The 64 ReUI configurations (100–50,000 props; sparse/dense; full view, 1%-area, small pan and one changed prop; grouping off/on) agreed on footprint mass with the flat oracle. Camera/project/render/MAUI costs are not included. Synthetic zooms used for the grouping comparison: 2048 for full, 205 for local views; default ratio 0.012. A 256-marker display limit was used in all arms, not ReUI's default.

| Input (50,000 known props) | ReUI 1.2.1 behavior | Claret exact selection |
|---|---|---|
| Sparse whole map | Exact: scanned and sorted 50,000 records (822,716 comparisons). Grouping: 70,657,985 distance comparisons, 2,918 groups before cap. | 4,096 populated spatial buckets, no boundary-record tests, 256 frontier pops; all record masses count toward 12,987,500 M. |
| Sparse, 1% view after whole map | 50,000 visits. Exact: 737,733 comparisons with the retained high-water pool. There are 484 original props totalling 126,319 M. | 49 bucket probes, 336 boundary-record tests, 152 frontier pops; up to 256 **actual** prop IDs selected, same uncapped total. |
| Dense whole field | Exact: scanned/sorted 50,000. With batching: 49,999 distance comparisons and one centroid marker for the entire 12,987,500 M. | One occupied coarse bucket, no boundary-record tests, 256 frontier pops; up to 256 real-ID markers, no fabricated centroid. |
| Pan cutting across a dense field | Exact mode visits all 50,000; 18,190 records in this view. | 12,519 boundary-record tests, 96 frontier pops (plus boundary selection). Correct 4,724,067.5 M; not constant time. |

A cell test, an edge test, a heap operation, a distance comparison and a sort comparison do **not** cost the same. In the dense grouped example, ReUI asks the UI to draw just one label while this mod can draw hundreds of dots. There is no basis to claim higher FPS in every scene. The next comparison is two actual runs of the same replay using the steps in the [player guide](ClaretReclaim/README.md#quick-native-acceptance-check).
