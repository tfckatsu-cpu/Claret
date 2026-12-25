# Claret Reclaim: verification and limits

The installable tree is `ClaretReclaim/`, not the historical `ClaretUI/` grid prototype. This is a UI-only **Claret Core add-on** (0.1.5, manifest 6), with the original experimental UID; it is not merged into a shipped mod or uploaded to the Vault. The source-level gates below do not substitute for a game or graphics run.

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
texlua Experimental/ClaretReclaim/tests/root-events.lua "$FAF3841" - --require-fixed mods/ClaretCore/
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

All 11 installable Lua files compiled. Across 179 compiled functions/chunks the largest closure captured 23 upvalues (compiler calibration: 32 accepted, 33 rejected); maximum stack listing: 40 slots. This is a 5.0-family parser/VM gate, not FAF LuaPlus or a game launch.

## What the tests establish

The preceding reviewed candidate passed 184 integration assertions (including observer-failure boundaries) against each of Core .46/.47/.48/.49 on both PUC Lua 5.0.3 and texlua. The 0.1.2 follow-up retains those contracts and adds the source-level input and cadence checks below. The independent index differential (26,969 assertions), 667 additional index contracts, 14 replay checks and three raw-ID display/tombstone checks remain unchanged. The pinned real stock source harness separately passed 50 feed/lifecycle and 20 fault-isolation checks. These are source/model tests; the game did not run.


- **Ownership and UI:** uses the real Core `Main`, public v1 registry, launcher (`F10 → Claret → Reclaim`), localization, theme and feature lifecycle, with synthetic MAUI, ReUI options and game services. Covers cached pre-CreateUI packets, EN/RU live updates, no writes while mounting, the add-on's five keys only, native-scope masks and rollback, true/false persistence, replacement parents, late callbacks, duplicated registrations and missing/incorrect providers. When ReUI.Reclaim wins no presentation wrapper is installed. While eligible but unstarted/retired, the native functions are authoritative. An add-on observer exception must not interrupt later fields in the same stock packet; exceptions from the stock predecessor still propagate. The exact stock command-mode API has two keyed callback slots with no getters: after teardown the token-only callbacks are inert, not claimed to be unregistered. They do not accumulate on repeated starts.
- **Real stock slider and layout paths:** validated symbolic/numeric/raw left input hands only `LBUTTON` to `PostDragger`; destroying or hiding a page mid-drag cannot save or touch retired controls; right/middle or ambiguous releases cannot toggle settings. The fitted page uses the Core switch, shared theme and three first-party Claret thumb PNGs. Core menu tests are not screenshots. Historical 0.1.2 stock-derived batch fixtures use numeric `[1],[2]` from `ProjectMultiple`; the 0.1.3 fixture now exercises the stock single-vector `Project` return. Separate regressions cover viewport origin, fractional/live UI scale, width clipping, stable camera after a pan reversal, painted-vs-ground pointer identity, split views and raw-byte IDs. The 0.1.2 no-projection settled-frame check is superseded by the 0.1.3 live-projection contract below; unchanged screen positions still avoid control setters.
- **Data and replay:** the differential uses an independent flat oracle for unfiltered footprint count/mass plus retained raw IDs and all XYZ. It covers insertion/update, crossed-cell moves, tombstones, ID reuse, mixed type ties, cap/filter, playable-area changes and rotated/boundary footprints. Tests exercise the pre-cached [stock UserSync readers](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/UserSync.lua#L264-L275) and the [FAF prop producer](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/sim/Prop.lua#L387-L421). The optional native replay-replacement callback covers equal or forward first ticks as well as a rewind. Old overlay layers disappear immediately on detected replacement, and subsequent totals are labelled partial. No seek is issued, no missing records are fabricated.
- **Spatial index:** buckets accelerate count/sum and candidate selection. Busy buckets refine; individual records keep their own positions. A boundary crossing a dense final bucket can still visit every record. An adversarial pointer query on a 50,000-record terminal leaf performed 50,000 boundary-record tests; the current 0.1.3 renderer still projects exactly 32 selected props on that frame with the 32-dot cap. The selected display is bounded, not all computation. There is no drawing at a bucket centroid. A rational oracle on 1,500 Float32 edge-heavy polygons / 60,000 input points found 129 mismatching original view queries and zero after the relative-coordinate boundary correction. On the official 5.0.3 CPU host, 7 alternating 8,192-prop sparse full-view queries improved from median 159.73 to 4.25 ms after explicit heap lengths and bounded roots; this is not a native frame benchmark.

## 0.1.2: native feedback, source-level fixes

The previous 0.1.1 draft was loaded in a user FAF 3841 session (Lua build f643861f, Core .46, ReUI framework 1.4.1 / Options 2.0.1). All five options loaded but the user reported locked settings and visibly choppy updates. The supplied log did not contain the actual mouse event fields; the following is a reproducible source-shaped explanation, not a claim that the exact game event was captured.

- In the actual Core F10 launcher, a coordinate/depth hit-picker and stock FAF slider source reproduce the old input gate: a symbolic left button with secondary RawKeyCode zero changes **0/5** settings instead of 5/5; an anonymous paired release blocks both toggles. The revised path accepts documented left-button variants, uses the owned native LBUTTON dragger for matching releases, and retires it on cancel/hide/close. Four event forms × all five settings save and apply; rejected/stale/cancelled events save nothing. The optional source-backed ReUI Options test reads the local 2.0.1 OptionValue/ReactiveOption/OptionRef sources pinned to a9d9e2e6, not copies bundled here. Add the trailing ReUI source folder argument to the root-events command to use that path; model hit testing is not a native physical click.
- No timer cap in visible normal mode. Source-model stress now compares 180 consecutive 60-Hz and 144-Hz callbacks against exact anchors and updated totals, 180/180 at each rate; an independent 36-frame stress had zero stale position frames at either rate (old 19/36 and 31/36). Camera reversal, pose-only elevated projection, next-frame delta and pointer, viewport resize, and temporary missing batch result pass. The stock FAF mass icon comes from its own reclaim.lua lines 75–79 via UIFile, not from copied third-party art. Clip texture UV at the viewport edge; preserve the real anchor and individual mass.
- Same 180 modeled render callbacks and identical visible IDs/positions/dimensions/caption text/pointer summaries, cache enabled vs forced recomputation: Index.Query 187 vs 360, projected XYZ 7,808 vs 23,040, native-model text measures 335 vs 393, control writes 19,010 vs 19,010. Stable 144 callbacks add zero queries, selected projections, text measurements or control setters. This measures **same cadence**, not an artificial reduction. Four ground corners and current pose are still sampled each visible callback. A dense terminal leaf can still require 50,000 exact ground-record tests, including during pointer movement; there is no FPS promise. A fresh full-cap view may allocate its controls in the first visible frame. The old 10/30-Hz time gates are removed.

## Matched timing: selection only, not FPS

An external, unmodified **PUC Lua 5.0.3** comparison used the same deterministic workloads, camera footprints and **256** display cap for Claret and **ReUI.Reclaim 1.2.1 exact mode** (grouping off). On all **32/32** matched workload cases the count, mass and selected XYZ agreed with the independent oracle. The comparison mod, its code, assets and bytecode are **not shipped here**. Sample medians for 50,000 known props:

| Selection workload | ReUI.Reclaim exact | Claret exact |
|---|---:|---:|
| Sparse, whole map | 66.409 ms | 6.274 ms |
| Dense, panned footprint | 65.696 ms | 8.513 ms |
| Sparse, tiny footprint | 34.640 ms | 0.047 ms |

Initial indexing of 50,000 records cost about **151–212 ms** on these hosts. The timed selection functions exclude sim delivery, rendering, UI control allocation, input, camera projection and GPU work. A static camera, a map-wide update and a boundary cutting through a pile have different costs. ReUI's optional grouping can display a single marker where Claret draws hundreds. These numbers do not promise better frame times in every scene.

## 0.1.3: live projection instead of an incomplete transform key

A user test of 0.1.2 found that the markers aligned at full unzoom, but on zoom-in most icons **and** adjacent numbers retained their old positions; a high-mass red marker still moved. All color tiers share the same position/control path. The current native transform and the batch result cannot be inferred reliably from `Camera.SaveSettings` and four ground corners. The exact native cause of the one moving marker was not captured.

- Use the stock `WorldView:Project` for every cap-selected real XYZ on each visible callback. A returned pixel is observed rather than assumed; copy scalar coordinates (the engine may reuse a result object), hide invalid results individually, and restore them on the next valid frame. A single projection is view-local device pixels: the [pinned stock ping code](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/ui/controls/worldview.lua#L1120-L1122) adds its own view origin, as does this overlay exactly once. No batch extension required for the marker display. Do not trade currentness for reduced update frequency.
- Ground quadrilateral, selected index records and unchanged MAUI values remain cached. Independently sample the cursor-box quadrilateral when the inspector is active, since its shape can change while the outer corners stay the same. A local ground count is still distinct from painted-dot hits.
- Held-out model fixtures explicitly inject an unchanged observed camera/corners with a changing actual transform, or stale nonzero batch rows except the first/highest-mass marker. The previous renderer fails these cases; the new renderer updates all actual IDs/positions/labels, including mixed masses, split origins, invalid/recovered results, shared result objects, hide/reuse and the stationary pointer. An independent test used pinned stock LazyVar and layout/control source to verify the displayed coordinates, not only cached internal fields. This is a fault-injection model of the reported behavior, not a capture of the native binary failure.
- 18/18 focused view groups including the optional 50,000-record pressure case; 180/180 successive model callbacks at 60 and 144 Hz, 11,520 selected projections per rate. On the same prior 180-frame workload and identical output, cached vs forced recomputation now performs 23,040/23,040 selected native single projection calls (the intentional correctness cost), 187/360 Index.Query, 335/393 text measurements and 19,010/19,010 control setters. Unchanged visible frames still check each selected point but issue no unnecessary query/layout/setters. With a 32-dot cap, the dense 50k pointer boundary example still inspects 50k records while projecting only 32 selected objects. The previous 0.1.2 projection savings above are historical, **not** a performance claim for this build.
- Official unmodified PUC Lua 5.0.3 compiles 11 installable Lua files, 167 prototypes, maximum 22 upvalues and 43 stack slots. No native graphics run or FPS claim.

## 0.1.4: automatic display

One new persistent ReUI option owned by ClaretReclaim (`claret_exact_auto`) selects Off (default and previous behavior), Icons (only mass icons in automatic display), or Full (ordinary complete display always on). Existing manual pin, Ctrl+Shift and enabled reclaim-command triggers stay independent; they temporarily restore full details in Icons mode. Numeric captions, total header and both pointer detail rows are hidden in auto-only Icons, and the lens is refreshed when full details return. Hidden HUD/view, view replacement, replay epoch and foreign-owner/teardown checks apply in all modes. The five existing settings and legacy defaults keep their meanings; the new key is never read from the old stock profile.

The new localized choice row in the actual Core F10 launcher uses the owned native left-button dragger. Repeating the selected choice, cancel, outside/foreign release or retired page must not save; a deliberate change saves only the new option. Invalid saved values read as Off without rewriting the profile, and failure to save restores the prior value. The source-shaped stock/ReUI Options tests cover all three choices, four event forms, actual Core .46/.47/.48/.49, EN/RU and reopening; the independent UI model additionally passed 78 menu assertions. The checked-in combined State/View model passed 7/7 automatic-mode groups; a separate independent runtime model passed 8/8 (254 assertions), with an additional independent 160-frame mode/trigger matrix and ownership/menu coverage. These retain exact projection, manual transitions, hidden/recreated split views, replay resets and no writes from rendering. Icons-only skips numeric text layout/measurement and ground-lens work while continuing per-frame selected stock projection. No lower cadence or native FPS claim. All 11 installable Lua files compiled directly with the unmodified PUC Lua 5.0.3 compiler, 175 functions/chunks, max 23/32 upvalues and 44 stack slots.

## 0.1.5: stable numeric caption placement

A native 0.1.4 user comparison initially mistook the configured minimum mass of 370 M for a missing-marker regression; lowering that filter restored ordinary markers. The subsequent observation was severe numeric caption shaking during small zoom changes, independently of the visible marker positions. This motivated a separate placement correction.

- The original Lua layout re-tested the right side before the left on each paint and treated sharing a coarse tile as a collision, even where rectangles were disjoint. With pinned stock LazyVar/layout/text bodies and a modeled smoothly changing projection, 81 callbacks at 120 Hz produced four side flips and a roughly 48-pixel maximum anchor-relative jump of an ordinary caption for subpixel anchor movement. Other independent camera/fixture cases reproduced the same mechanism. This is a concrete source-level explanation, not a capture of the sole native rendering cause.
- Use spatial buckets only to narrow *exact* rectangle comparisons; keep a caption's earlier side when it remains legal, allow a necessary alternate side or immediate return when actual overlap clears, and keep the native text control with its raw entity ID through rank changes. Do not retain extra exclusion margins or introduce time hysteresis that suppresses a legal caption. Entire icons remain at their real projected XYZ; numeric captions remain adjacent, capped at 96 controls, no colliding/out-of-view captions, no change to callback rate. A vertical-edge caption may fit within the view without changing its icon location.
- The same 81 modeled callbacks display all 324 expected captions and exact marker anchors, zero side flips or rebinds, less than one pixel maximum anchor-relative variation from ordinary pixel rounding. All 21 checked-in view groups including the 50k pressure case pass. Independent controls prove true blocker removal re-admits the label on the same frame and opaque ID/ranking/hide/recycle do not reuse visible controls incorrectly. In the previous same-180-frame cache vs forced-recompute model, queries remain 187/360 and selected projections 23,040/23,040; changed caption placement means the earlier control-write counts are not an old-versus-new like-for-like comparison. There is no native frame-time claim.

**Still unverified natively for 0.1.5:** exact numeric stability while zooming through a dense field, all three auto modes and manual overrides, persistence, actual physical mouse/key delivery after the input fix, alignment throughout full unzoom/zoom-in/pan/rotation of ordinary and red markers, icon readability and rendering, scaling, backward/forward seeks on the player's engine, and frame-time benefit. The user observed earlier loading and ordinary markers in 0.1.4 after correcting the mass filter; native acceptance of the new caption behavior remains outstanding. Home/End split on the primary display is implemented; separate physical multi-monitor is not. Next step is the [matched player check](ClaretReclaim/README.md#native-acceptance-check). The old standalone import and its archival grid prototype remain history, not installation instructions or proof for this build.
