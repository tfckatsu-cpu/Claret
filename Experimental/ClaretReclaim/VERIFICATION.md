# Claret Reclaim: verification and limits

The installable tree is `ClaretReclaim/`, not the historical `ClaretUI/` grid prototype. This is a UI-only **Claret Core add-on** (0.1.1, manifest 2), with the original experimental UID; it is not merged into a shipped mod or uploaded to the Vault. The source-level gates below do not substitute for a game or graphics run.

## Reproduce from the repository root

```sh
texlua Experimental/ClaretReclaim/tests/test.lua
texlua Experimental/ClaretReclaim/tests/core-integration.lua
texlua Experimental/ClaretReclaim/tests/index.lua
texlua Experimental/ClaretReclaim/tests/index-contract.lua
texlua Experimental/ClaretReclaim/tests/edge-bench.lua
texlua Experimental/ClaretReclaim/tests/replay-epoch.lua
texlua Experimental/ClaretReclaim/tests/view-regression.lua
texlua Experimental/ClaretReclaim/tests/view-binary-ids.lua
```

`core-integration.lua` also runs in unmodified **PUC Lua 5.0.3**; its optional argument is a compatible Core source folder with a trailing slash. The stock-source UI checks optionally take a **local** [FAF 3841 source tree](https://github.com/FAForever/fa/tree/f643861f1a37c4f7d72d66582d7cd495c442a515):

```sh
texlua Experimental/ClaretReclaim/tests/page-input-stock.lua "$FAF3841"
texlua Experimental/ClaretReclaim/tests/view-regression.lua Experimental/ClaretReclaim/ClaretReclaim/modules "$FAF3841"
```

For parser and upvalue checks use the **[official Lua 5.0.3 compiler](https://www.lua.org/ftp/lua-5.0.3.tar.gz)**, not `luac` from a modern distribution. Source tar SHA-256: `1193a61b0e08acaa6eee0eecf29709179ee49c71baebc59b682a25c3b5a45671`. Build the stock release with `make`; set `LUA50` to that build's absolute root. Parse the shipped files directly; no dialect rewrites, copied bytecode or extra runtime in the mod:

```sh
"$LUA50/bin/luac" -v
# One invocation per file, fail the whole gate if any compile fails.
list=$(mktemp)
find Experimental/ClaretReclaim/ClaretReclaim -type f -name '*.lua' | sort > "$list"
test -s "$list" || exit 1
while IFS= read -r f; do "$LUA50/bin/luac" -p -l "$f" || exit 1; done < "$list"
rm "$list"
"$LUA50/bin/lua" Experimental/ClaretReclaim/tests/core-integration.lua
"$LUA50/bin/lua" Experimental/ClaretReclaim/tests/replay-epoch.lua
"$LUA50/bin/lua" Experimental/ClaretReclaim/tests/view-binary-ids.lua
```

All 11 installable Lua files compiled. Across 156 compiled functions/chunks the largest closure captured 22 upvalues (compiler calibration: 32 accepted, 33 rejected); maximum stack listing: 49 slots. This is a 5.0-family parser/VM gate, not FAF LuaPlus or a game launch.

## What the tests establish

The reviewed candidate passed 184 integration assertions (including observer-failure boundaries) against each of Core .46/.47/.48/.49 on both PUC Lua 5.0.3 and texlua. The installable source was compiled independently; the 58 UI assertions, 26,969 differential assertions, 667 additional index contracts, 14 replay checks, six stock-slider groups, eight view groups plus one 50,000-record pressure test, and three raw-ID display/tombstone checks passed. The pinned real stock source harness separately passed 50 feed/lifecycle and 20 fault-isolation checks. These are source/model tests; the game did not run.


- **Ownership and UI:** uses the real Core `Main`, public v1 registry, launcher (`F10 → Claret → Reclaim`), localization, theme and feature lifecycle, with synthetic MAUI, ReUI options and game services. Covers cached pre-CreateUI packets, EN/RU live updates, no writes while mounting, the add-on's five keys only, native-scope masks and rollback, true/false persistence, replacement parents, late callbacks, duplicated registrations and missing/incorrect providers. When ReUI.Reclaim wins no presentation wrapper is installed. While eligible but unstarted/retired, the native functions are authoritative. An add-on observer exception must not interrupt later fields in the same stock packet; exceptions from the stock predecessor still propagate. The exact stock command-mode API has two keyed callback slots with no getters: after teardown the token-only callbacks are inert, not claimed to be unregistered. They do not accumulate on repeated starts.
- **Real stock slider and layout paths:** validated symbolic/numeric/raw left input hands only `LBUTTON` to `PostDragger`; destroying or hiding a page mid-drag cannot save or touch retired controls; right/middle or ambiguous releases cannot toggle settings. The fitted page uses the Core switch, shared theme and three first-party Claret thumb PNGs. Core menu tests are not screenshots. Stock-derived projection fixtures use numeric `[1],[2]` from `ProjectMultiple`, not fabricated `.x/.y` fields. Separate regressions cover viewport origin, fractional/live UI scale, width clipping, stable camera after a pan reversal, painted-vs-ground pointer identity, split views, raw-byte IDs, and no prop projection or control setters over 120 settled identical UI frames.
- **Data and replay:** the differential uses an independent flat oracle for unfiltered footprint count/mass plus retained raw IDs and all XYZ. It covers insertion/update, crossed-cell moves, tombstones, ID reuse, mixed type ties, cap/filter, playable-area changes and rotated/boundary footprints. Tests exercise the pre-cached [stock UserSync readers](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/UserSync.lua#L264-L275) and the [FAF prop producer](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/sim/Prop.lua#L387-L421). The optional native replay-replacement callback covers equal or forward first ticks as well as a rewind. Old overlay layers disappear immediately on detected replacement, and subsequent totals are labelled partial. No seek is issued, no missing records are fabricated.
- **Spatial index:** buckets accelerate count/sum and candidate selection. Busy buckets refine; individual records keep their own positions. A boundary crossing a dense final bucket can still visit every record. An adversarial pointer query on a 50,000-record terminal leaf performed 50,000 boundary-record tests despite zero new prop projections. The selected display is bounded, not all computation. There is no drawing at a bucket centroid. A rational oracle on 1,500 Float32 edge-heavy polygons / 60,000 input points found 129 mismatching original view queries and zero after the relative-coordinate boundary correction. On the official 5.0.3 CPU host, 7 alternating 8,192-prop sparse full-view queries improved from median 159.73 to 4.25 ms after explicit heap lengths and bounded roots; this is not a native frame benchmark.

## Matched timing: selection only, not FPS

An external, unmodified **PUC Lua 5.0.3** comparison used the same deterministic workloads, camera footprints and **256** display cap for Claret and **ReUI.Reclaim 1.2.1 exact mode** (grouping off). On all **32/32** matched workload cases the count, mass and selected XYZ agreed with the independent oracle. The comparison mod, its code, assets and bytecode are **not shipped here**. Sample medians for 50,000 known props:

| Selection workload | ReUI.Reclaim exact | Claret exact |
|---|---:|---:|
| Sparse, whole map | 66.409 ms | 6.274 ms |
| Dense, panned footprint | 65.696 ms | 8.513 ms |
| Sparse, tiny footprint | 34.640 ms | 0.047 ms |

Initial indexing of 50,000 records cost about **151–212 ms** on these hosts. The timed selection functions exclude sim delivery, rendering, UI control allocation, input, camera projection and GPU work. A static camera, a map-wide update and a boundary cutting through a pile have different costs. ReUI's optional grouping can display a single marker where Claret draws hundreds. These numbers do not promise better frame times in every scene.

**Still unverified natively:** installation/loader behavior in a real match or replay, actual visual readability, mouse/key delivery, physical scaling, backward/forward seeks on the player's engine, and frame-time benefit. Home/End split on the primary display is implemented; separate physical multi-monitor is not. Next step is the [matched player check](ClaretReclaim/README.md#native-acceptance-check). The old standalone import and its archival grid prototype remain history, not installation instructions or proof for this build.
