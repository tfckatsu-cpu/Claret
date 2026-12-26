# Claret KnowledgeBase experiments: an exploratory report

**Result:** access to the KnowledgeBase did not show a consistent advantage in these experiments. Sometimes it helped an agent avoid a real trap; sometimes a control agent did better. Nearly perfect scores on small simulated tasks did not guarantee a successful game load, let alone a good mod. Treat this as a hobby research project, not a validated productivity system or benchmark of model vendors.

This report summarizes the available December 2026 FAF UI-mod experiments, including unfavorable and incomplete results. The practical decision is to keep the reference and tools available but make the normal route lightweight and source-first. There is no demonstrated token saving, general quality gain, or evidence that documentation is universally useless.

## What was measured

The main batches used fresh implementation contexts, identical task briefs and pinned FAF sources ([3841, f643861f](https://github.com/FAForever/fa/tree/f643861f1a37c4f7d72d66582d7cd495c442a515)), with separate working directories and the same available tools. Where specified, roles were assigned before implementation, closed behavior tests and their weights were frozen before seeing the outputs, and independent Astra reviewers received anonymous frozen artifacts. The control had stock source only; repo treatments were given a neutral sentence pointing to an available Claret snapshot, unless the batch explicitly tested directed use. They were not given a ready-made solution. A full repository offers more than the KnowledgeBase: examples, tests, code, project context and scripts were also accessible. The intervention was **not a clean KB-only comparison**.

Scores are the sum of specified modeled checks (often 100 points per task) and a separate qualitative rubric (12 points per artifact); they are not probabilities of correct native operation. Some shared test hosts omitted stock contracts. Source-backed corrections were applied to every relevant arm without changing its code or the scoring criteria; original results were retained. Ambiguous requirements and exploratory faults are distinguished from scored failures. Observed wall-clock times include launch/delivery/observation uncertainty and sometimes shared-host load; they are not model compute time. Per-agent input, cached and output token telemetry was unavailable for the cloud cohorts. No inference about billing or token savings is justified.

Evidence levels in this report:

- **Recorded study results:** retained per-task results and independent review records from the controlled Claret cohorts; not a new experimental rerun.
- **Native observation:** the final visual exercise has an actual client load failure and an observed visible result, unlike the source-model cohorts. The private log and images are not published.
- **Reported external cohort:** an additional supplied experiment summary describes independently reviewed or executable checks. The original reports and artifacts were not available to reverify for this publication. These numbers must not be pooled with the recorded study or presented as independently reproduced here.

No participant conversations, local paths, private logs, test mod source, screenshots, third-party archives or personal data are included. The report is intentionally a descriptive record rather than a fully reproducible public research dataset.

## 1. Early exploratory comparisons and Astra pilot

An earlier factory-production-queue overlay comparison examined a standalone agent with and without the reference. The earlier investigation also identified a navigation error: a request to *display* the queue was routed toward issuing orders and production templates. The original comparable timing/token receipt for that historical comparison could not be recovered for this report, so its numbers are not included. An even earlier unit-data comparison was also discussed but lacks a recoverable scored record. In particular, counts of cached versus uncached input do not by themselves establish unique documentation context, invoice charges or savings. Proposed additional test runs are not counted as completed.

The subsequent recorded **MapMarkerLedger** pilot deliberately used a different standalone, UI-only task: a passive ledger of up to five recent named allied map markers, tracking owner/ID, updates, removal, renewal, perspective and lifecycle. Two fresh GPT-6.2 Astra Max agents had the same individual 12-minute budget. The treatment had the 610-file composed Claret snapshot (then-current component drafts plus integration changes, not merely `main`), the same frozen reference later used in the ten Sol pairs. No native game was launched.

| Metric | Stock only | With Claret |
|---|---:|---:|
| Closed functional checks | 100/100 | 100/100 |
| Blind qualitative review | 10/12 | 11/12 |
| First Lua file, seconds | 141.1 | 147.6 |
| Last observed file edit, seconds | 515.7 | 468.8 |
| Observed completion | 9:06 | 8:27 |

Both passed all 23 calibrated groups. The common host needed stock CreateUI/OnFirstUpdate and Text:SetClipToWidth corrections; the scoring rubric was unchanged. The Claret arm naturally read the root entry and relevant architecture/LuaPlus/example material, but both independently found the needed stock marker protocol and subscription path. The one-point qualitative difference and observed completion difference are not a general effect from a single pair.

## 2. Ten independent Sol Max A/B pairs (recorded)

Twenty fresh GPT-6.2 Sol Max implementations; ten distinct standalone UI-only tasks, each with a 12-minute individual budget, one stock-only arm and one full-Claret arm. The 610-file reference was frozen for all ten pairs (name/byte SHA-256 `5c5fecbeaafb81f7c7c02410d9777fa43d390dc9e550b51a55c899d8811d8415`). All twenty completed; no timeouts. Neither actual FAF rendering nor engine/input behavior was exercised. The observed completion columns give the recorded ranges in seconds from task dispatch; first-edit ranges are retained because completion is not the same as coding time.

| Task | Function stock / Claret (out of 100) | Quality stock / Claret (out of 12) | Completion stock / Claret (s) | First Lua stock / Claret (s) |
|---|---:|---:|---:|---:|
| Control Group Vitality | 90 / 90 | 12 / 11 | 477–481 / 591–595 | 162–166 / 168–172 |
| Pause Interval Summary | 92 / 92 | 12 / 8 | 447–451 / 407–412 | 106–110 / 172–177 |
| Network Snapshot Digest | 90 / 90 | 11 / 12 | 438–443 / 433–438 | 160–165 / 154–159 |
| Playable Area Digest | 100 / 100 | 12 / 11 | 406–411 / 343–349 | 153–158 / 126–132 |
| Objective Summary | 93 / 93 | 12 / 11 | 404–409 / 497–503 | 153–158 / 165–171 |
| Ownership Transfer Receipts | 100 / 100 | 11 / 11 | 465–470 / 317–324 | 170–175 / 154–161 |
| Chat Channel Tally | 72 / 88 | 10 / 11 | 501–506 / 385–391 | 190–195 / 153–159 |
| Unit Cap Headroom | 88 / 88 | 10 / 11 | 393–400 / 430–436 | 158–165 / 178–184 |
| Replay Review Checkpoint | 100 / 100 | 11 / 12 | 356–361 / 349–356 | 156–161 / 140–147 |
| Recall Vote Receipt | 100 / 91 | 10 / 9 | 437–442 / 516–524 | 176–181 / 167–175 |
| **Total** | **925/1000 / 932/1000** | **111/120 / 107/120** | | |

- Functional: Claret one win, one loss, eight ties. The raw +7/1000 is 0.7 percentage points. Removing 47 identically ambiguous rubric points as a sensitivity check (not replacing the original scores) gives 925/953 stock and 932/953 Claret (97.1% and 97.8%).
- Qualitative: Claret four wins, five losses, one tie. The stock arm obtained four more rubric points overall.
- Mean observed completion: stock **434.9 s**, Claret **429.8 s** (5.1 s, about 1.2% shorter). On non-overlapping observed ranges, each arm was faster four times, with two pairs overlapping. Median paired difference Claret−stock was −5.5 s. Mean first Lua appearance was approximately 161 s for each. These are descriptive differences only.
- Actual KB use: eight of ten treatment agents consulted public KB prose; another used an example/checker without reading the relevant runtime-trap section, and one only used project Context/manifest. All twenty independently investigated the relevant native API in stock source. No completed solution was reported as copied. This is self-reported reading, not a complete tool/file trace.

Selected concrete findings (additional probes where indicated, not retroactively extra score penalties):

| Task | What the comparison exposed |
|---|---|
| Control Group Vitality | The reference arm assumed numeric entity IDs; the control survived digit-string IDs and kept raw native arguments (source-shaped probe). |
| Pause Interval Summary | The reference arm missed the existing warning about absent `math.huge`; the control did not. |
| Network Snapshot Digest | The reference arm independently checked observer state even with a positive followed army; the control did not. |
| Playable Area Digest | The control better isolated an injected `SetText` error and preserved inherited destruction; normal modeled geometry passed both. |
| Objective Summary | A fast delivered focus A→B→A could leave stale data in the reference arm's polling model; control listened for the transition. |
| Ownership Transfer Receipts | Reference avoided a duplicate arrival during a stale getter transition; control better cleaned up a separate injected getter/removal fault. |
| Chat Channel Tally | The reference avoided an absent-global startup trap and some history loss; both could miss a fresh admitted private entry before a perspective scan. |
| Unit Cap Headroom | Reference more accurately preserved own-session scope across re-creation and isolated a getter fault; control preserved inherited destruction. |
| Replay Review Checkpoint | Both separated real playhead tick from seek target/progress; the control failed an absent-`math.huge` probe. |
| Recall Vote Receipt | The reference arm left stale counts after transition to an observing role without a new packet. Control correctly hid them. Only anonymous delivered Yes/No aggregates and terminal outcomes were in scope, not individual votes (see [stock delivery filter](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/sim/Recall.lua#L256-L264), [resync](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/sim/Recall.lua#L425-L433) and [ordinary updates](https://github.com/FAForever/fa/blob/f643861f1a37c4f7d72d66582d7cd495c442a515/lua/sim/Recall.lua#L452-L472)). |

These results suggest that discoverability of a small relevant warning matters more than accumulating pages. They do not prove that the KB caused a particular success/failure, especially where a modeled timing or injected fault has not been seen in a native match.

## 3. More complex adaptive Sol A/B/C study (recorded, interrupted)

Planned design: six waves, two new complex tasks per wave, each with three fresh Sol Max implementations (36 total). A was stock-only; B was the same fixed old full-repo snapshot; C was that snapshot plus previously reviewed KB corrections, frozen within each wave and updated only between waves. B/C got the same neutral repository sentence. Astra reviewed frozen arms independently, including staggered starts as available slots freed. This adaptive C is not a single fixed treatment across waves.

Only three complete triplets (nine fully evaluated implementations) can be compared. A fourth task was started and two arms reviewed, but the third arm's final review and the final symmetric comparison were not retained when the study stopped at the preview resource limit. No recorded outcomes exist for waves 3–6. Do not treat 36 planned runs as completed, or impute missing T4 scores.

| Wave / task | Function A / B / C | Quality A / B / C | Observed completion A / B / C (s) |
|---|---:|---:|---:|
| 1 — SimDialogueStateLedger | 100 / 100 / 100 | 11 / 11 / 11 | 545–550 / 518–525 / 530–536 |
| 1 — MatchResultReconciliation | 100 / 100 / 100 | 12 / 12 / 11 | 706–712 / 654–660 / 585–592 |
| 2 — EntityCountdownLedger | 100 / 100 / 100 | 10 / 11 / 11 | 724–731 / 696–701 / 685–691 |
| 2 — TransmissionLifecycleDigest | incomplete | incomplete | not comparable |

Wave 1 totals: 200/200 each, quality 23/24, 23/24, 22/24. Observed mean completion midpoints 628.3, 589.3 and 560.8 s. Across the three completed tasks, 300/300 each and 33/36, 34/36, 33/36 quality respectively, **descriptive only**, since C changed and scheduling differed. C wave 1 used the six updated prose files from reference commit `69c12ab`; wave 2 additionally included partial-startup and relative-import clarifications from `21ec1dd`.

Important limits and negative results:

- SimDialogue: the original result for C was 10/100 (A and B 100/100) because the host lacked the real `Text:GetStringAdvance` path; the symmetric host correction brought all arms to 100 without changing code or scoring. All had a conditional partial-startup subscription leak if the predecessor threw.
- MatchResult: the missing shared module-relative import behavior initially left 90 points unassessed in one arm; fixed host and unchanged expectations then gave 100 for all three. No evidence that this adapter improved the code.
- EntityCountdown: all three shared a timing-boundary defect not covered by the original score: 64 expired-but-not-polled timers followed by a new entry could incorrectly latch an incomplete condition. Cancel-versus-expired ordering also differed by poll timing.
- TransmissionLifecycle: missing stock host behavior (relative environment access, raw Sync, borders accessor) needed common calibration; one reviewed arm also had genuine `#` dialect failures. Preliminary arm reviews are retained as incomplete evidence, not a final triplet result. No media or native game was run.

## 4. Additional reported experiments (separate supplied summary)

The following completed cohorts were described in the supplied, separate experiment summary. Their underlying individual reports were unavailable to verify here, so figures are **reported totals**, not this publication's independent reproduction. They must not be added to the earlier scores. The same near-ceiling and modeled-evidence issues apply.

### Frozen revised-method A/B/C: three waves, eighteen Sol Max implementations

New six tasks × three conditions. A stock-only; B existing KB; C a 15-line intervention across two entry/routing files, otherwise the same reference (40 other files identical) and fixed for all three waves. Independent blind Astra review was reported.

| Wave tasks | Function A / B / C | Code review A / B / C |
|---|---:|---:|
| 1: pause indicator; dynamic control-group counts | 198/200 / 200/200 / 194/200 | 22/24 / 24/24 / 23/24 |
| 2: active UI-mod roster; client FPS/simulation speed (cumulative) | 396/400 / 400/400 / 394/400 | 45/48 / 48/48 / 46/48 |
| 3: remaining replay time; preserve original unit when renaming (final cumulative) | **596/600 / 596/600 / 594/600** | **68/72 / 69/72 / 69/72** |

Modeled critical flags: A0, B1, C0. B missed the revocation of control over an original unit in the rename task; A/C handled it. All recognized the documented limitation that the requested foreign client FPS/UI-mod lists are not available. Only wave 1 timing was clean: mean 5:00 / 6:05 / 5:24 (C about 11% faster than B, slower than A). The environment was recreated during wave 2; wave 1 artifacts were lost although checked scores were retained. No reliable cross-wave speed or input-token measurement. No systematic C advantage.

### Directed use: the same KB, different instruction (six Sol Max implementations)

Two new tasks: temporary suppression of ordinary pop-up tooltips while preserving forced tooltips, and nominal mass-fabricator consumption. A stock-only, B discretionary access, C the same KB bytes as B plus an explicit instruction to start from its README and use relevant routes/tools.

| Metric | A | B | C |
|---|---:|---:|---:|
| Function | 194/200 | 200/200 | 197/200 |
| Code review | 21/24 | 24/24 | 22/24 |
| Conditional critical flags | 1 | 0 | 1 |
| Observed mean time (includes cloud interruption) | 8:47 | 8:24 | 9:03 |

Both C implementations reportedly used Claret-specific tools; both B read the KB but used ordinary commands. A/C showed data for a former army after a focus change in a model; B waited for the new perspective. Native reachability was not established. Directed use changed what agents did, not demonstrably the quality or cost of doing it.

### Reviewer reliability (the same six directed-use outputs)

Two additional independent blind Astra reviewers evaluated those same artifacts, not new implementation runs. The reported aggregate scores (out of 200 per arm) were:

| Reviewer | A | B | C |
|---|---:|---:|---:|
| Original | 194 | 200 | 197 |
| Repeat 1 | 192 | 200 | 197 |
| Repeat 2 | 195 | 198 | 197 |

All three scores matched exactly for only 3/6 artifacts; the largest per-artifact spread was five points out of 100. The original reviewer had two conditional critical flags; each repeat reviewer had zero confirmed critical flags, though all reproduced the modeled focus problem. The B–C aggregate gap of one to three points is smaller than the observed score dispersion. Subjective score differences at that scale cannot identify reliable improvements; prioritize executable predeclared tests and separately report native reachability/quality concerns.

### Smaller models: Terra Max and Luna Medium A/B

Each model performed a new four-run batch on the same pair of tasks: restrict per-sender ping-sound spam, and maintain recent army-inheritance/transfer history across perspective changes. The test bank declared 24 primary checks (11 +13) and seven extra stress checks before implementation; deliberately incorrect controls were used to check the harness.

| Model / metric | Stock only | With Claret |
|---|---:|---:|
| Terra Max: pings | 11/11 | 11/11 |
| Terra Max: army history | 13/13 | 13/13 |
| Terra Max: stress | 7/7 | 7/7 |
| Terra Max: mean elapsed | 4:15 | 5:21 |
| Luna Medium: pings | 9/11 | 10/11 |
| Luna Medium: army history | 13/13 | 1/13 |
| Luna Medium: primary total | **22/24** | **11/24** |

Both Terra ping mods selected a fragile debug/source-line interception route; they passed after a host adaptation, not a native operation check. Both Luna ping mods missed AI pings. The Luna KB army-history artifact passed its own logic test but failed to register the actual console entry point; a diagnostic bypass made its underlying logic pass, which does not change the original score. Luna completion was reported at roughly a minute, without exact per-run timings or a stress result. This tiny pair of tasks suggests a reason to test entry points, not a general causal conclusion that the KB harms smaller models.

### Real-mod blind review A/B (six review runs, not implementations)

A third-party UI mod with repeated real errors was reviewed from code only; the log was withheld as a diagnosis check. Each arm ran two Luna Medium and one Sol Max reviewer. Reported counts of independently confirmed error paths were Luna 2 / 1 and Sol 13 / 11 (stock / Claret respectively); the Sol observed times were 7:52 / 5:42. These are not recall or precision rates and should not be summed as unique bugs without a complete ground truth.

**Important correction:** the initial result of 0/3 root-cause matches in each arm referred to an assumed LazyVar recursion. Further source analysis instead located six copies of a failing faction resolver: missing or unsupported army/faction data could leave an undefined global or return a stale value during UI initialization. This explains the downstream hide/LazyVar cascade; the exact in-game faction input was not recorded. Source-shaped checks reportedly reproduced the missing/unknown cases, and the settings check had already passed. On that corrected diagnosis, the stock Sol reviewer matched the root-cause family (missing army and absent fallback for unsupported positive faction IDs; independently reproduced ID 4); the Claret Sol found the observer/missing-scope variant in the affected path but did not check the unknown positive ID and stale cached value. All Luna reviewers missed the root. The initial hypothesis is retained only as a past misdiagnosis, not the final ground truth. No broad review-quality or speed superiority follows from a single mod.

## 5. Final visual A/B: one real client load failure

Two fresh Sol Max agents implemented the same standalone Moment Type selector, a deliberately aesthetic UI-only dropdown with a shared non-Claret art brief and three sequential rounds in the same sessions, using matching round-specific prompts across both arms; long labels, scrolling, screen edges and 125% scale were requested. The chosen value only changes a label; this was not intended to be a useful gameplay mod. Both outputs passed the then-current modeled Lua 5.4 checks and underwent technical review. They were delivered as anonymized X and Y before native feedback.

| Original candidate | Native test and visual result |
|---|---|
| X — stock only | Window absent; actual FAF load failed with `too many upvalues (limit=32)`. No original visual score is valid. |
| Y — Claret access | Window displayed; a user visual score of **5/10**; three additional modeled input-edge concerns were identified in review. |

The native error is confirmed in the supplied load log; the modern host did not enforce FAF's closure limit. After revealing the arms, a small X-only correction was made without changing intended visual design. Unmodified official Lua 5.0.3 reproduced the original failure and compiled the correction, with a reported maximum of 28 upvalues per function. There is no retained verified native screenshot/result for X-fixed in this report; the user rejected both designs rather than choosing a winner. Do not replace X's original failure by the patched compiler result, claim a blinded visual comparison after revealing the arms, or attribute one successful load causally to KB access. This exposes a major **validation gap**: executing tests in a newer Lua is not even sufficient evidence of compatible module loading, much less good native UI. See the [LuaPlus limits and compiler caveat](../../KnowledgeBase/luaplus.md#limits).

## 6. What we are changing, and what we are not claiming

- Retain the existing detailed documentation, examples and tools as optional references. A short map, critical LuaPlus/runtime limitations, the target FAF source plus actual caller, and the user's observable check are the useful default route. Do not require reading the whole repo or following every KB route. Project-specific Claret permissions, cross-module contracts and actual source remain authoritative for work on Claret itself.
- Prioritize testing the actual entry point, ownership, cleanup and native availability of data. Run relevant reproducible checks and deliberately broken controls; a passing isolated function or a startup mock does not prove a feature was installed or called. Compile each installable Lua file with a compatible 5.0-family compiler when available, in addition to the project's dialect/static and behavioral tests. Official Lua 5.0.3 catches the 32-upvalue closure limit but is not a FAF LuaPlus interpreter: engine extensions, native APIs, mouse/graphics and ordering still require the appropriate target client. See [source lookup](../../KnowledgeBase/source-lookup.md), [first check](../../KnowledgeBase/first-check.md), and [testing](../../KnowledgeBase/testing.md).
- A few independently source-checked documentation improvements from the experiments remain in the project (e.g. raw ID arguments, absent globals, focus transitions, stock mailboxes, real replay tick, startup ownership and relative imports). They address concrete observations, not a claim that the updated reference wins a benchmark. No new framework, mandatory reading curriculum or more benchmark runs are justified by this report.

Across the separate cohorts, differences were generally small compared with test ceiling, task selection, model variability, review dispersion or infrastructure effects. A short optional reference and better native verification are a reasonable project choice, **not** a proven optimal design. Future work, if worthwhile, should freeze comparable tasks with independently validated executable entry-point oracles, measure native behavior on the target build and collect actual per-arm token telemetry separately. General claims about coding productivity, model rankings, token savings, or the value of other knowledge bases are outside this evidence.
