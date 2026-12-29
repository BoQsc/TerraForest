<!-- SPDX-License-Identifier: CC0-1.0 -->
# Five milestones for stable 61 FPS

29 December 2026 · **M1 complete. [M2 live clock integrated](RUNTIME_IMPLEMENTATION_PLAN.md#live-world-clock). Full step blocked. Final comparison reserved. M3 shared streaming exceeds 1 ms. Qualification waits for M2. Zero of two routes qualified.**

The [runtime structure and engineering rules](RUNTIME_IMPLEMENTATION_PLAN.md#runtime-structure-and-engineering-rules)
connect the plan to the code and tests. The [decisions](RUNTIME_DECISIONS.md) close research. The
[technical reference](RUNTIME_FRAME_PLAN.md) supplies evidence and procedures.
This page fixes the delivery order and stopping rules. **One of five milestones is complete.** The seven
possible rounds in M3–M5 depend on a passing M2. No comparison is
running. No content headroom has been demonstrated.

| Milestone | State | Rounds used / limit | Evidence needed to finish |
|---|---|---:|---|
| [M1 · Architecture](#m1-architecture) | Decided | 1 / 1 | Reproducible starting measurements, owners, rejected options and a protocol for the first comparison |
| [M2 · Simulation](#m2-simulation) | [Blocked on complete step cost](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt) | 1 / 2 | Every 60 Hz step ≤3 ms on both routes, identical outcomes, no work moved past its due tick |
| [M3 · Rendering and streaming](#m3-rendering-and-streaming) | [Shared publication still over budget](#decision-log). Scoring waits for M2 | 0 / 4 | Steady views then publication. Combined with M2, every 1× route frame ≤10 ms, no late edits or lost detail |
| [M4 · Content and connected play](#m4-content-and-connected-play) | Waiting for M2 and M3 | 0 / 2 | Equivalent modules, local and connected state, 2× inside reserve and the 4× limit measured |
| [M5 · Qualification](#m5-qualification) | Waiting for M4 | 0 / 1 | One locked release candidate passes the complete workload, pacing, hardware and human checks |

**M2 timing work stopped.** Keep [shared model preparation with the
original physics](RUNTIME_IMPLEMENTATION_PLAN.md#original-content-and-stopping-decision)
as a local reference. The current content fails the cost limits.
The [alternative rig](RUNTIME_M2_RIG_COSTS.md) changed contacts and saves.
No further tuning of that rig is scheduled.

**Architecture and performance have separate checks.** The [complete step](RUNTIME_IMPLEMENTATION_PLAN.md#architecture-content-and-frame-rate)
has one authority. [Two character models and independent cameras](RUNTIME_M2_PRESENTATION.md)
matched the original gameplay histories, including restoration in the main
world. The display queue runs after simulation. The implementation stays
local and disabled. Networked clients and visual LODs are separate checks.

## Delivery roadmap

**Current direction, 20 December.** Keep encounter sizes. Select
[interactive limbs without finger physics](RUNTIME_DECISIONS.md#m2-architecture-for-interactive-limbs)
for a separate definition. The host now guards each live turn. Keep the remaining work at the
[world cost boundary](RUNTIME_IMPLEMENTATION_PLAN.md#m2-build-order).
Keep the original game and saves on their existing physics.

| Where | Architecture | Remaining decision |
|---|---|---|
| Normal play | The game, hosted world and dedicated server [admit one turn per physics frame](RUNTIME_IMPLEMENTATION_PLAN.md#live-world-clock). Separate stores, native batches and stock physics remain in place. | Keep manual clocks independent. Preserve the original gameplay and saves. |
| Verified locally | One gameplay pose for independent views, hit queries with the model hidden, restore on the eligible tick and a [shared host turn](RUNTIME_M2_SHARED_STEP.md) across actor types. | The host prevented duplicate updates. The combined cost failed. Keep the trials off. |
| Design checked | 10 bodies, 9 joints, 15 stock shapes, 14 damage regions. The [offline check](../tools/check_m2_architecture.py) covers ownership after 8,192 combinations of cuts. | Still need real motion, physical safety and the complete cost. |
| Blocked | Crowded movement equivalence, physical admission, world collision and scene and server completion. | Keep the [failed drop and walk-over](RUNTIME_M2_FALLEN_TRIAL.md) and the close replacement case. Require a complete 3 ms solution before 2.8. |

The full correction and final comparison remain closed.
These numbers identify work within the five milestones. They carry no
extra attempts or estimates of elapsed time. Only live clock admission and
rate ownership have moved out of the host trials. Collision grouping,
scene scheduling and alternative rigs remain disabled.

| ID | Deliverable | State | Evidence needed to move on |
|---|---|---|---|
| 1.1 | Starting workload | Complete | [Two routes and two instrumented traces](#starting-measurements) reconciled. |
| 1.2 | Architecture and budget | Complete | [State owners, engine boundary and qualification rules](RUNTIME_DECISIONS.md) chosen. Runtime adoption is assessed separately. |
| 2.1 | Reference behavior | Recorded | [Historical routes](RUNTIME_SIMULATION_STEP.md) and [fixture](RUNTIME_M2_INTEGRATION.md#deterministic-work-and-exact-reuse) retained. Comparable live clocks still belong to 2.8. |
| 2.2 | Physical ownership | Local only | [Ordered registration](RUNTIME_M2_FIRST_USE.md#implemented-contract) remains the reference. Fully prepared placement changed dormant server transforms. Exact activation on that placement still changed motion. |
| 2.3 | World drives each actor | Implemented locally | [Thirteen actors with six restored bodies](RUNTIME_M2_RIG_COSTS.md#crowded-steps-in-ms) ran under one world owner. The model-only candidate matched signatures but missed the steady budget. The local two-view test passed. Wider gameplay, intervening callbacks and visual review remain open. |
| 2.4 | Collision ready for first use | [Hit queries verified locally](RUNTIME_M2_HITS.md), [physical changes disabled](RUNTIME_M2_CONTACT_IMPLEMENTATION.md), safety and cost blocked | All 194 hits survived hidden views. Both changes matched the 16-actor checks. Boot clipping remains. The [articulated solver](RUNTIME_M2_ARTICULATED_CONTACT.md) handled partial wakes but failed the drop and exact ground replay. End solver work. The [33-piece trial](RUNTIME_M2_FALLEN_TRIAL.md) passed the ground pile but changed grip and failed the elevated drop. Keep the combined test closed. |
| **2.5** | **Restore, suspend and wake** | **Exact rules verified locally, cost blocked** | [The new rules](RUNTIME_M2_AUTHORITY.md) put a complete rig into play on eligible tick 73 at all three draw rates. Support and rest use the last valid solve. Immediate impacts stay in integration. Budget all preparation within 750 µs and the full step within 3 ms, including catch-up. |
| 2.6 | Shared world step and completion | [Clock integrated](RUNTIME_IMPLEMENTATION_PLAN.md#live-world-clock), full step blocked | Duplicate delivery is fixed. The [ordered map](RUNTIME_M2_ORDERED.md) still missed two steps and six draws. Resolve first use, stable planner delivery, nearby replacement and engine completion. |
| 2.7 | Complete correction | Waiting for 2.3–2.6 | One implementation must account for [all retained workloads](RUNTIME_M2_INTEGRATION.md#every-retained-schedule), including cold start, catch-up, pressure, cancellation and release. No unknown or negative margin. |
| 2.8 | Last simulation comparison | Reserved | [Comparable controls](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt) in Quiet Mode and identical outcomes. Zero steps over 3 ms on both routes. Confirm 30 Hz authority and 120 Hz vehicle service. Stop on a valid miss. |

**Workload decided.** The [R4 content survey](RUNTIME_M2_WORKLOAD.md)
keeps six ordinary or sixteen encounter residents and twelve physical
corpses. Both runs missed 3 ms in travel and on every pursuit step with
sixteen plus twelve. The [bounded collision test](RUNTIME_M2_BOUNDED_COLLISION.md)
cut the single-death fit to 0.096 / 0.089 ms but changed damage,
target selection and saves. Cold entry and simultaneous events still
missed. Keep original physics in play and leave the experiment disabled.
The [ownership rules](RUNTIME_M2_COLLISION_DESIGN.md#decision-rule) keep
hits, blocking, support, wake and loot in the world. The [measured
query savings](RUNTIME_M2_HITS.md#measured-costs) apply to the tested
queries. With the new reader, the game exceeded 3 ms on 11 of 302
steps in one run and 8 in the other.
The remaining comparison stays closed until one design covers the
[whole step](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt).

| After simulation | Dependency | Exit condition |
|---|---|---|
| 3.1 · Drawing | M2 passed | Evaluate [seamless LODs and impostors](RUNTIME_M2_WORKLOAD.md#seamless-detail-in-each-view) for characters, cars and weapons independently of simulation. Measure transitions, stationary, moving and turning views. Check visibility, shadows, picking and the next two draws. |
| 3.2 · Streaming and editing | 3.1 passed | Test street and shore arrivals, reversal, teleport, edits and release. Share 1 ms per draw for optional publication and retirement. Show feedback next draw and finish resident edits within two draws and 33.33 ms. |
| 3.3 · Current content | 3.1 and 3.2 passed | Keep M2 passing. Both full-quality routes sustain ≥100 FPS uncapped with every frame ≤10 ms. [Four rounds maximum across 3.1 and 3.2](#m3-rendering-and-streaming). |
| 4.1 · Packages and persistence | M3 passed | Built-in and packaged content agree across two art sets, a data-only addon, replacement, cancellation, save and reload. Zero inactive gameplay work. |
| 4.2 · Connected play | Same M4 matrix | Solo and host with two guests. Check rejoin, authorized state, reliable events and bounded traffic. [Measure character bytes per peer](RUNTIME_DECISIONS.md#network-boundary-for-characters) and require no stream of unchanged poses. Registry p95 ≤1 ms and p99 ≤2 ms. |
| 4.3 · Capacity | 4.1 and 4.2 together | Scale dormant data, visible content, simulation and arrival bursts independently and together. Pass 1× and 2× with [20% reserve at 2×](#what-counts-as-headroom). Record first exhaustion or tested limit and recovery at 4×. |
| 5.1 · Locked build | M4 passed | Recheck every workload on reference and additional hardware, including cold use, recovery, two computers and human review in motion. |
| 5.2 · Qualification | Same locked campaign | Separately verify uncapped capacity, 61 FPS pacing on a suitable display and normal 60 Hz VSync. Zero game-caused missed refreshes. [Any miss or missing review ends the campaign](#m5-qualification). |

### Simulation history

The [first round](RUNTIME_SIMULATION_STEP.md) matched both fixed encounters
and stopped on source and clock drift. The maintainer reopened
[diagnosis](RUNTIME_SIMULATION_ATTRIBUTION.md) under Legion Quiet Mode.
The two walks then held the same inputs throughout. GPU ranges were
32.03% and 11.18% above their minima, both outside the 10% limit.
All 3,613 instrumented steps exceeded 3 ms. Even excluding the host,
resident bodies and boundary probes leaves five settlement steps and
four apartment steps over budget. All 19 roster decreases coincided with over 1 ms
between the physics timer and the server marker. Removing that work
alone cannot fix the step. No gameplay qualification or runtime change.

The [fixed subsystem tests](RUNTIME_SIMULATION_FIXED_COSTS.md) then
isolated collision shape installation, activation, worker execution
and queued destruction under the same power policy. All live actor
outputs matched across four controls. Identical work still produced
different stalls. The two direct runs exceeded 3 ms on 321 and 574
of 2,028 fixture steps. No new route or comparison.

The [complete step design](RUNTIME_SIMULATION_DESIGN.md) tests the
budget against the saved evidence. The two direct fixtures missed
on 81 of 1,701 closely matched positions in both runs. Even an
assumed eightfold actor reduction, sevenfold engine tail reduction
and halved other measured callbacks leave five misses across the
four lighter traces with unknown callbacks and probes charged.
No evidence supports those assumed reductions.

A [bounded headless diagnostic](RUNTIME_SERVER_BOUNDS.md) then
located delays both before and after engine physics completion.
The two runs' elapsed intervals through physics end did not overlap
at 353 of 1,697 matching positions. The 4,056 measured steps do
not establish a safe maximum. No comparison or promotion.

A [joint timeline](RUNTIME_SIMULATION_TIMELINE.md) then measured
4,056 further fixture steps. With project work free, seven still
miss. Two late scene spans and two intervals through physics end
individually exceed 3 ms. Thread counter changes cannot identify
the blocking dependency. No final attempt or gameplay change.

The [engine job calibration](RUNTIME_ENGINE_JOB_CLOCK.md) separated
the job owner, task completion and main wait. Two worker controls
failed and 31 of 34 actor digest blocks differed from Steam. No
paired observations ran. Even with the measured main barrier and
task semaphore calls free, 150 of 981 steps outside the direct
controls and their outstanding tasks miss. No performance credit.

The [actor and worker investigation](RUNTIME_ACTOR_DIVERGENCE.md)
localized the first mismatch to spawn X. Equal yaw later produced
different movement. Following jobs across ticks recovers one failed
worker control. The other still lacks sufficient Waiting evidence.
The ordered design is defined. Equivalence, scheduler coverage and a
complete 3 ms bound are still open. No new comparison was used.

**One comparison remains conditional.** Require evidence of stable
clocks and a [complete correction](RUNTIME_SIMULATION_DESIGN.md#what-would-justify-the-last-attempt)
covering ordered actors, retirement, collisions, scene and server work.
No clock retry, new variant or automatic extension.

## Starting measurements

Recorded on 15 December, Wild Forest, Forward+, 1920 × 1080 at 1×. Each
route is one uncapped 30-second sprint with three retreats and returns.
The first table counts *frames*. The second counts *physics steps* on a
different instrumented build. Other time per draw includes waits. Worst 60
is the largest mean of 60 consecutive frames in milliseconds.

**Unprofiled frames** · Source `e073b85301d8` · Test `e7590a9fea2b` · Save `7ea99014b9fe` · Engine `12310c74bdda` · Debug · NVIDIA GeForce RTX 4050 Laptop GPU · 60.00 Hz

| Measure | Settlement | Apartments |
|---|---:|---:|
| Frames | 1569 | 2174 |
| Mean FPS | 52.17 | 72.34 |
| Median / p95 / p99 / max ms | 17.942 / 27.030 / 32.987 / 45.887 | 13.451 / 18.098 / 24.055 / 54.971 |
| Worst 60 mean ms | 25.6653 | 19.6307 |
| Frames over 10 ms / reserve | 1569 / 1569 | 2111 / 1244 |
| Frames late at 61 / 60 FPS | 1176 / 1103 | 242 / 201 |
| Longest consecutive misses at 61 | 199 | 21 |
| Worst 61 FPS margin ms | -29.494 | -38.578 |
| GPU MHz min / median / max | 780 / 795 / 1050 | 780 / 1012.5 / 1230 |

**Instrumented steps** · Source `dc91f4d80d4b` · Test `7d20cb21c7b3` · Save `7ea99014b9fe` · Engine `12310c74bdda` · Debug · NVIDIA GeForce RTX 4050 Laptop GPU · 144.02 Hz

| Measure | Settlement | Apartments |
|---|---:|---:|
| Steps | 1806 | 1804 |
| Steps over 3 ms | 1793 | 1782 |
| Mean step ms | 4.935 | 4.391 |
| Median / p95 / p99 / max ms | 4.795 / 6.280 / 7.128 / 14.165 | 4.218 / 6.053 / 7.248 / 9.685 |
| Mean outside steps per draw ms | 11.901 | 7.771 |
| Steps over 3 ms excluding host, bodies and probes | 1 | 1 |
| Minimum host and body allowance ms | -0.265 | -0.276 |
| GPU MHz min / median / max | 1965 / 2422.5 / 2520 | 2040 / 2257.5 / 2445 |

Both routes missed the throughput, design, reserve and 61 FPS gates.
Negative margin is the time by which the slowest frame exceeded the
deadline. On the settlement route 199 consecutive frames missed it.
The clock ranges exceed the lab's 10% limit. These runs describe stress,
with no paired controls and no basis for a speedup claim. The earlier
[76.58 and 115.52 FPS runs](RUNTIME_FRAME_EVIDENCE.md#uncapped-sprints)
used a different save and source. Never combine or rank these cohorts.
The 60 Hz display also cannot establish 61 distinct presentations.

[Settlement frames](../reports/checks/20261215T170726466397Z/run.json) ·
[Apartment frames](../reports/checks/20261215T171201357346Z/run.json) ·
[Settlement steps](../reports/checks/20261215T202752413708Z/run.json) ·
[Apartment steps](../reports/checks/20261215T202528188884Z/run.json)

From `TerraForest`, read the retained captures in place. The command
without options prints the tables. `--check` verifies the numbers in this
document and returns success even when budgets are missed. Use
`--frames SAVED FLATS` or `--steps SAVED FLATS` with two ordinary
receipt directories to print another build separately. Keep the dated
baseline here and link new results in the decision log.

```powershell
py -3 -B tools/runtime_scorecard.py
py -3 -B tools/runtime_scorecard.py --check
```

## What counts as headroom

| Load | Required uncapped measurement on each route | Budget left |
|---|---|---|
| 1× current content | ≥100 FPS over the run **and** zero frames over 10,000 µs | Up to 3.1148 ms for added work if the whole workload passes |
| 2× expanded content | Every frame satisfies `elapsed_us * 61 <= 800000` | At least 3.2787 ms held back, 20% of the deadline |
| Any supported load | Every frame satisfies `elapsed_us * 61 <= 1000000` | Zero misses over 16.3934 ms, including first use, travel, interactions and catch-up |
| 4× stress | Report all three counts, service failures, first exhausted limit and recovery | Claim support only with the same evidence as 2× |

Use exact integer comparisons. Never add savings from separate captures.
Report the smallest remaining margin on the complete run, including a
negative margin on failure. Averages and percentiles cannot excuse a miss.

## How a round ends

A round tests one frozen revision against the ordinary reference on the
listed fixtures. Set the workload, pair count, metrics and acceptable
variation **before** timing a candidate. Record the attempt when it starts.
For M2–M5, freeze the scenario list, duration and number of runs at entry.
No new scenarios or increases in run count within a round. A failed
prerequisite stops dependent milestones. One round includes multiple runs.

1. Pin source, native binaries, engine, tests, assets, save, seed, poses,
   actions, quality, driver, power and cache state. Keep cold and warm separate.
   Start on the [reference laptop](HARDWARE_BASELINE.md). Use two unchanged
   controls per condition. Stop for mismatched work, unstable controls or
   clocks outside the [lab limits](../issues/runtime-performance/WALKING_LAB.md#acceptance-contract).
2. Compare equal completed work on fixed inputs. Measure main and worker CPU,
   elapsed time, applicable GPU passes and waits, allocations, operation counts,
   peak and settled memory, queue depth, oldest age and drain. Use five valid
   alternating pairs per short [provider scenario](MODDING_PERFORMANCE_STANDARD.md#performance-comparisons).
   For an optimization, choose the primary cost per completed unit in
   advance. Require each paired saving on the fixed workload to exceed
   the larger of measurement resolution and the absolute difference
   between the two controls. For parity tests require equal outcomes.
   A repeatable regression or unresolved comparison on any affected
   path blocks advancement.
3. Before promotion use [three full-quality pairs per route](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
   in A/B, B/A, A/B order. A is the reference. Report each pair, median,
   p95, p99, max, worst rolling 60, over-budget counts and longest miss run.
   Include every frame. Verify matching output, motion, interaction and
   completed work downstream. Only ordinary unprofiled runs qualify FPS.
4. **Pass** ends work on this milestone when every listed gate holds.
   **Fail** records the first broken invariant or valid miss.
   **Inconclusive** records missing, noisy or mismatched evidence. Permit
   one replacement for an invalid capture per round, never for a valid miss.
   Stop early on a broken invariant. Only M2, each separate M3 comparison
   and M4 have a second attempt, for one named correction backed by the
   first result. Unused rounds expire.
5. On a stop, log the result here. No automatic extensions, new variants or
   reset of the count. Reopening requires a recorded change in evidence,
   design or test conditions and an explicit new scope. Preserve useful
   trials locally, disabled and uncommitted with their reproduction command.
   Mixed evidence blocks promotion, submission and commits, including opt-in
   code and binaries. A separately proven gain can stand while a milestone stays open.

## M1 Architecture

**One review, complete.** Reconcile the two routes and two step traces,
choose the owners of state, time, publication and extension, identify the
limiting costs and close or defer each competing direction with a return
condition. Deliver the [decision record and M2 comparison](RUNTIME_DECISIONS.md).
Stop at that record and a reproducible scorecard. No runtime promotion or
new game launch is required for this decision.

## M2 Simulation

**Simulation owner.** One complete step comparison and at most one correction.
Budget the host, bodies and residual work together. Even removing all
measured host, body and boundary probe time leaves one step over budget
per route when the other recorded costs are held fixed. Trace both
residuals in the same comparison before changing actor code.
First compare decisions with identical navigation results and application
ticks. Then let both versions run at their natural service rate. Require
identical tick ordering, motion, contacts, action outcomes, save/reload
and wake behavior, with zero skipped, duplicate or stale updates.
Measure the **whole** 60 Hz step, including callbacks, physics tail and
catch-up steps. Report p95, p99, maximum and count over 3,000 µs. Pass
only at zero over on both routes with the comparison above. Check 30 Hz
authority and 120 Hz vehicles separately for parity, service and frame
deadlines. Do not dilute the budget by moving work into rendering.

Stop if a repeatable residual still exceeds 3 ms without an identified
way to reduce it in this comparison. Name the remaining owner and shortfall.
Keep this work independent of individual rigs.

## M3 Rendering and streaming

**Rendering and world owners.** Two serial comparisons, each with at most
one correction. First reduce required work on unchanged, advancing and
turning views. Require a repeatable reduction through the consuming draw
and two following draws, equal visible and shadow membership, picking and
moving images. Stop that path on a mismatch or no measurable saving.

Then test one street and one editable shore through first use, reverse,
teleport, overlapping arrivals, edits and retirement. Optional publication
and retirement together get at most 1,000 µs per draw across all owners
and ticks. Require zero false-ready contacts, missing owners and overdue
required work. Drain all offered work after the burst. Resident edits need
[next-draw feedback and completion within two draws and 33.33 ms](REAL_TIME_TERRAIN_AND_WATER_EDITING.md#what-counts-as-instant).
Pass M3 only with both comparisons, M2 still passing and the complete 1×
budget on both routes. Stop if required work alone exceeds the deadline.

## M4 Content and connected play

**Package and session owners.** One fixed matrix and at most one correction
of the affected cases, followed by the combined check in the same round.
Compare built-in and packaged equivalents, absent, disabled, unselected,
active and replaced content. Include two art sets, a data-only addon,
invalid definitions, cancellation, unload, save/reload and rejoin. Require
zero inactive gameplay work, no extra full asset residency, no leaked
identities or unauthorized state and equivalent timing and output.

Run solo and one host with two guests under the [session limits](GAME_SESSION_MILESTONE.md#proposed-limits-and-measurable-acceptance).
Freeze those proposed limits before timing. Require registry p95 ≤1 ms
and p99 ≤2 ms, bounded bytes and state age, no lost reliable events or
starved control under load. Use the [four independent axes](RUNTIME_FRAME_PLAN.md#how-content-earns-its-budget)
at 1×, 2× and 4×, then combine dense travel, action, edit, autosave and
guest activity at each load. Record actual 1× counts and multiply those
counts, keeping quality and the service rate fixed. Pass 1× and 2× at
full quality. Record the first limit
or the highest tested load at 4×. Safe, measured overload at 4× ends the
stress test. Corruption, unbounded growth or missing coverage fails it.

## M5 Qualification

**Release and playtest owners.** One campaign on a locked release build.
Use the [complete execution checklist](RUNTIME_FRAME_PLAN.md#execution-and-acceptance)
on the reference and additional hardware. Repeat the two routes plus
field, forest, settlement, interior, cave, shore, zoom, driving, building,
mining, combat, joining and sustained travel. Include cold first use,
save recovery, [two-computer play](COOP_TWO_COMPUTER_VALIDATION.md) and
human review of moving full-quality views. Recheck M2–M4 and all resource
limits. Measure uncapped capacity, cap61 and normal 60 Hz VSync separately.
Check 61 FPS presentation on a suitable display above 61 Hz, record VRR,
wake and input latency, and require zero game-caused missed refreshes.
Keep normal defaults unchanged. Publish the passing workload and first
failure or untested limit. A miss or missing review ends qualification
with the responsible milestone named. No tuning inside this campaign.

## Decision log

| Date | Round | Result and evidence | Remaining work |
|---|---|---|---|
| 16 Dec 2026 | M1 · 1/1 | Decided from [four retained traces](#starting-measurements) and [system comparisons](RUNTIME_DECISIONS.md). No runtime change | M2 controls, simulation, rendering, integration and qualification remain open |
| 16 Dec 2026 | M2 · 1/2 | [Stopped at controls](RUNTIME_SIMULATION_STEP.md#walking-controls). Two fixed replays matched. Both walks missed 3 ms. Sources differed and apartment clocks exceeded the limit | No candidate or automatic retry. [Reopening conditions](RUNTIME_SIMULATION_STEP.md#decision-and-return-conditions) include comparable inputs and an identified correction for costs outside actors |
| 16 Dec 2026 | M2 · still 1/2 | [Reopened diagnosis](RUNTIME_SIMULATION_ATTRIBUTION.md). One capture invalidated by a source edit and replaced. Both observations shared the same inputs and missed the clock limit and step budget | [Reserve the final attempt](RUNTIME_SIMULATION_ATTRIBUTION.md#architecture-decision). Even excluding the host, bodies, probes, model callbacks and scene work on roster decreases leaves two settlement steps and one apartment step over budget |
| 16 Dec 2026 | M2 · still 1/2 | [Fixed subsystem costs](RUNTIME_SIMULATION_FIXED_COSTS.md). Four controls, 8,112 ticks. Measured restore, server and cleanup costs independently of FPS | [Stop](RUNTIME_SIMULATION_FIXED_COSTS.md#architecture-and-return-gate). First-contact and hidden disposal costs reproduced. Unresolved server and scene variability prevents a complete 3 ms prediction |
| 16 Dec 2026 | M2 · still 1/2 | [Complete design and feasibility](RUNTIME_SIMULATION_DESIGN.md). Offline only, six walking traces and four fixed controls | [Hold](RUNTIME_SIMULATION_DESIGN.md#what-would-justify-the-last-attempt). No bounded engine remedy, complete cost prediction or comparable clock evidence. No new attempt |
| 16 Dec 2026 | M2 · still 1/2 | [Physics completion and handoff](RUNTIME_SERVER_BOUNDS.md). One calibration, two fixed observations on the same engine under Legion Quiet Mode | [Stop](RUNTIME_SERVER_BOUNDS.md#return-condition). Elapsed intervals separate on individual ticks. Matching work cannot establish a predictive maximum. No candidate or attempt |
| 16 Dec 2026 | M2 · still 1/2 | [Engine, workers, handoff and scene](RUNTIME_SIMULATION_TIMELINE.md). One calibration, two complementary observations under Legion Quiet Mode | [Stop](RUNTIME_SIMULATION_TIMELINE.md#return-condition). Seven fixture misses with all measured project work free. Preserve the final comparison pending a complete correction |
| 16 Dec 2026 | M2 · still 1/2 | [Engine job ownership and scheduler waits](RUNTIME_ENGINE_JOB_CLOCK.md). One private build and one calibration under Legion Quiet Mode | [Stop before the pair](RUNTIME_ENGINE_JOB_CLOCK.md#return-condition). Two worker controls failed and actor digests differed. Require equivalent work and a complete correction |
| 16 Dec 2026 | M2 · still 1/2 | [First component](RUNTIME_IMPLEMENTATION_PLAN.md#result-and-decision). All 12 isolated runs matched saved geometry and motion. No pair cleared both fit thresholds. | Reject this warm-up. Keep the prototype local and the remaining attempt reserved. Resolve server completion before wider integration. |
| 16 Dec 2026 | M2 · still 1/2 | [Physics ownership](RUNTIME_IMPLEMENTATION_PLAN.md#physics-ownership). The first isolated pair reduced inactive membership from 195 to zero per cohort but changed motion in offsets 192–223. First-use controls also differed. | Stop. Preserve the local prototype. No verified wait reduction at 2360. Keep the final comparison closed. |
| 16 Dec 2026 | M2 · still 1/2 | [Ordered rig registration](RUNTIME_IMPLEMENTATION_PLAN.md#ordered-rig-registration). Steps 196 and 208 and all later movement match. Keeping the bodies and deferring joints saved rig setup time in five of five pairs. | Stop before adoption. Three positions differ at the first physical solve. No synchronization credit. The final comparison stays reserved. |
| 16 Dec 2026 | M2 · still 1/2 | [Combined calibration](RUNTIME_M2_INTEGRATION.md). Both transfer and retirement repairs ran together. The candidate peaked at 8,707.8 µs. Delivery and post-activation controls diverged. | Stop at calibration. No timing credit or promotion. Require a whole-step solution including exact first-use geometry, engine completion and handoff. |
| 16 Dec 2026 | M2 · still 1/2 | [Deterministic delivery](RUNTIME_M2_INTEGRATION.md#deterministic-work-and-exact-reuse) after the requested redesign. The same 876 service states repeat. The local candidate missed 270 of 2,028 steps. | Reject synchronous construction plus reuse as the solution. [Require one complete world step](RUNTIME_IMPLEMENTATION_PLAN.md#world-step) with exact first use, ordered wake contacts and physics completion. No scored pairs. |
| 16 Dec 2026 | M2 · still 1/2 | [Applied the world owner](RUNTIME_M2_INTEGRATION.md#resident-lifecycle-in-the-game) to real movement, physical transition, release, cancellation and save/reload. Original joints restored after a first-solve regression. | Keep local and disabled. No performance credit. First use, delivery, wake and engine costs prevent a complete correction. |
| 16 Dec 2026 | M2 · still 1/2 | [Collision readiness](RUNTIME_M2_INTEGRATION.md#collision-readiness-in-the-game) installed the complete current pose in the streamed world. The deterministic check exercised two simultaneous deaths, a changed rig and capacity fallback. | Keep local and disabled. First activation remains 7.2296 ms over budget. Admission cost rose, post-wake contact reports differ and both routes remain unqualified. |
| 17 Dec 2026 | M2 · still 1/2 | [Restore, suspend and wake](RUNTIME_M2_RECOVERY.md) reproduced the 180 historical contact hashes, repaired stale wake and active edits and handled three real terrain seams. The complete records repeat. | [Stop before adoption](RUNTIME_M2_RECOVERY.md#decision-and-return-condition). First visible ticks and raw reports disagree, the cold path exceeds budget and engine completion is unbounded. No final comparison. |
| 17 Dec 2026 | M2 · still 1/2 | [Publication and selection](RUNTIME_M2_AUTHORITY.md) now follow the simulation tick and complete contact input. Canceled generations stay hidden. The next solve recovers after an incomplete record. | The two fixed candidate runs missed the preparation target five and seven times. Keep local, disabled and unscored. Require the complete cold path before the last comparison. |
| 17 Dec 2026 | M2 · still 1/2 | [Complete first-use path](RUNTIME_M2_FIRST_USE.md) tested exact placement, immutable pose work, ordered registration and first results. Warm admission improved. | [Stop on the measured costs](RUNTIME_M2_FIRST_COSTS.md). The two candidates missed 8 and 10 of 302 fixed steps. Refill and saved preparation also exceeded 750 µs. No promotion or scored comparison. |
| 17 Dec 2026 | M2 · still 1/2 | [Reusable collision test](RUNTIME_M2_RIG_LIBRARY.md) and [measured costs](RUNTIME_M2_RIG_COSTS.md). Record the model-only setup gain separately from changed physical results. | Stop. Both rigid runs change 614 saved bytes. Crowded steps, reserve pressure and preparation exceed budget. Keep local, disabled and unscored. |
| 17 Dec 2026 | M2 · still 1/2 | [Fixed content survey](RUNTIME_M2_WORKLOAD.md#reproduction-and-retained-evidence). Two unchanged 1,480-step runs on the original physics. | Stop. 513 and 525 steps over 3 ms, worst margins −49.984 and −42.018 ms. No content or gameplay change, no scored route. |
| 20 Dec 2026 | M2 · still 1/2 | [World ownership and completion](RUNTIME_M2_BOUNDARY.md#individual-runs). Two unchanged controls, four separate snapshot runs and a frozen comparison in Legion Quiet Mode. | Stop. Guarded peak 2.6889 ms in the small scene. Empty host cycles regressed in five pairs. Timing control margin −1.2868 ms, snapshot control margin −1.2394 ms. Resolve completion and host cost before adding domains. No route attempt. |
| 20 Dec 2026 | M2 · still 1/2 | [Live clock](RUNTIME_IMPLEMENTATION_PLAN.md#live-world-clock) in 0094508f. | One game turn and one server delivery per admitted request sequence. No scored run. |
| 28 Dec 2026 | M3.2 · diagnostic only | [Water search](../addons/volumetric_water/native/water_discovery_index.hpp) saved 14–25% in six pairs. Fixed-phase images and all 588 rays and 588 sphere sweeps matched per edit. | Keep the search. 17 of 18 paired edits met both deadlines. The slowest took 35.548 ms. Stop the separate collider trial. Total CPU increased, and four draws exceeded 1 ms in the shared headless check. Retain the current registration path until both costs fall. |
| 29 Dec 2026 | M3.2 diagnostic on the same shoreline | [Water contact sampling](../addons/volumetric_water/native/water_terrain_distance.hpp) processes adjacent points together. The two builds matched every face, ray, sphere sweep, water snapshot and fixed-phase image. | All 18 paired edits finished within two draws and 33.33 ms, up from 12 of 18. Worst revised time was 23.152 ms. Keep the existing collision registration path. Optional cold publication and route qualification remain open. |
| 29 Dec 2026 | M3.2 returned terrain | [Exact buffer comparisons](../addons/volumetric_terrain/native/terrain_collision.cpp) saved 39.5-48.6% of comparison cycles in ten pairs. Median main-thread service for 12 returning tiles and two following draws fell from 828 to 536.5 us across six rendered pairs. All ray, sphere and image checks matched. | Keep the return path. Cold registration remains open. A separate shared scheduler stayed within 706 us over 220 headless draws. The two rendered controls disagreed on the returning cover draw list. Verify draw membership and order before another comparison. |
| 29 Dec 2026 | M3.2 terrain cleanup | [Retirement](../addons/volumetric_terrain/terrain_stream.gd) now releases four older bodies during 32 successive arrivals. [The planner test](../tests/terrain_planner.gd) failed on the previous code and passed all 672 checks in both builds. | Matching contacts and 1920 x 1080 images at cold load, refresh and return. Two of 220 stress batches still contained a call over 1 ms. The fix prevents starvation. It cannot interrupt work already in progress. |
| 29 Dec 2026 | M3.2 shared service diagnostic, correction used | The [queue policy](../addons/tf_runtime/engine/streaming_budget.hpp) served all 72 uploads under pressure. The separate rendered scheduler drained four bursts in 266 draws within 918 us, with exact contacts. Control GPU clocks drifted. | Stop. Street publication and retirement for terrain together peaked at 728 us during play. The shared total missed 37 of 2,985 gameplay draws. A single surface reply cost 12,859 us. Seven terrain nodes still awaited cleanup. Keep the scheduler off. Reopening requires a bound on surface and cover work. |
| 29 Dec 2026 | M3.2 cover cells and surface replies | [One interaction buffer per cell](../addons/vegetation_runtime/native/ground_picker.hpp) cut staging allocations for 1,024 roots from 1,045 to one. [Surface placement](../addons/vegetation_runtime/native/ground_scatter.hpp) saved 38.3-80.3% of calling thread cycles across 40 paired cases in both builds. Same identities, transforms, masks, picks and moving images. | Keep these two changes. The first placement design missed the control spread on reversed input. The revised [check](../tests/ground_scatter.gd) preserves source order, including mixed layers. |
| 29 Dec 2026 | M3.2 shared cover diagnostic, correction used | The fixed scene matched ray and sphere contacts and all 732 uploads. Peak service was 796 us over 360 draws. Controls took 225 and 243 draws and exceeded the GPU clock limit. On the street, 26 of 2,543 gameplay draws exceeded 1 ms. All 88 draws gaining cells fit. | Stop. 94 of 96 cells were resident at the end. On draw 3515 a single page retirement took at least 1,544 us of wall time. Keep the shared scheduler off. Reopening requires bounded cleanup and a limit on the wait for visible cells. |

For each next round update the state and counter above, then record build
and fixture hashes, commands and receipt links, measured margin, failures,
decision and the single next action or stop. Keep the original result visible.

Original CC0-1.0 planning text, AI-assisted from the maintainer's brief,
the TerraForest runtime studies and the four local measurements above.
