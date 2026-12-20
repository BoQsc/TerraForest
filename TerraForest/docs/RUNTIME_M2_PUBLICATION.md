<!-- SPDX-License-Identifier: CC0-1.0 -->

# M2 · Host admission and collision publication

## Decision on 20 December 2026

**Keep the single world owner and ordered static pass as local, disabled
work. The full step is still open.** Both changes saved time in their
primary checks. Neither the living scene nor stock engine completion
has a reliable 3 ms bound. The trial missed **8 of 960** paired steps.
The reference missed 5. All 960 trial turns and all 960 reference turns
agreed on gameplay. The largest trial step was **4,045.5 µs**.

| Question | Measured answer |
| --- | --- |
| Did the empty clock get cheaper? | Yes. Its main-thread cycles fell beyond control variation in all ten pairs. No idle listeners. |
| Did the 135 collision batches get cheaper? | Yes in this workload. Median time across all 96 steps fell from 45.10 to 33.68 µs per step. Every pair cleared variation. Individual creation bursts and setup were mixed. |
| Can a cheaper host and model pass alone fix the misses? | No. In the small case, tick 14 spent 3,330.7 µs between them. Tick 34 spent 3,279.3 µs between the deferred marker and Godot's next signal. Each interval alone exceeded the entire allowance. |
| Is engine completion bounded? | No. Five trial steps were late before inspection. The remaining three crossed 3 ms during measurement and stay charged. No individual solver or worker cause is established. |

**Stop at [step 1](RUNTIME_IMPLEMENTATION_PLAN.md#m2-build-order).**
A return needs evidence identifying the owner of the intervening scene
work and the long handoff on the same stock timeline, plus a bounded
first turn and resumption after edits. Match all outcomes and costs
through completion, including preparation and teardown, before enabling
anything. The [four saved completion overruns and five residuals](RUNTIME_M2_BOUNDARY.md#reconciliation-of-the-five-saved-survey-ticks)
remain open. Do not combine time saved in these fixtures with route
measurements. Keep the existing clock and collision rules in normal play.
One of two M2 attempts has been used. No new scored run.

## Decision and stopping conditions before testing

Reopen only the [two costs left by the first step](RUNTIME_M2_BOUNDARY.md).
Keep stock Steam Godot 4.7.2, its Jolt solver, worker count, 60/120 Hz
simulation, 30 Hz authority, Legion Quiet Mode, scene order, saves, shapes
and gameplay. No character redesign, service reduction, power adjustment,
custom engine, scored walk or final attempt.

One proposed change gives the existing clock one point of admission and
one direct domain call. Reject duplicate turns before mutations, keep
manual tools separate, and arm a consumer only while a result is pending.
For static models, place a single ordered publication pass in the same
scene slot as contiguous batches of one sealed world. Keep editor,
navigation, transform, pending builds and readiness invalidations visible
in that turn. Never budget away a due body or hide a delay in the next draw.

Use two temporary, protected 96-step cases. Repeat the small world and
its empty clock. Also add 135 real model batches. Reproduce both recorded
bursts by counts, including shape builds and reuse. Check same-tick edits,
evictions, transform changes and complete drain. This is a fixed component
workload. It cannot replace either original route.

First run two unchanged controls for each case. Then freeze sources and
run two matching controls and five alternating pairs per case. Separate
the exhaustive audit runs. Require equal actor, store, collision and work
witnesses, no late or duplicate turn, exact membership and no new backlog.
Stop on disagreement. Compare main cycles per accepted host turn and
elapsed time per model group, from the first to last marker. Report every
pair against the absolute difference of the two same-source controls or
counter resolution, whichever is larger. Include setup and drain costs,
the whole step, catch-up, empty cost, CPU and memory. Leave all unexplained
time charged. Require no cost regression and zero steps over 3,000 µs before
claiming a solution. Preserve mixed trials locally, off and uncommitted.
No automatic extension or change to the number of scored attempts.

## What changed locally

The test still uses the real world entry point, clock, authority, player,
population, pickups, vehicle demand, Godot 4.7.2 Steam and bundled Jolt
from the [first check](RUNTIME_M2_BOUNDARY.md#implementation-and-proof).

- **World clock.** Check the sole owner, live physics frame, delta,
  reentry and previous result before taking a turn. Closing the world
  invalidates the turn synchronously. Inspect only active rate demands
  by lifetime identity. Skip the empty scan and calculate due authority
  work only when its period has elapsed. Consume actual elapsed time,
  including the final 120 Hz catch-up step after the demand ends.
  Tools can still advance a manual clock several times.
- **Collision.** The first internal batch of a sealed group keeps its
  original physics slot. In sibling order it checks each live transform,
  dirty flag and pending work. Changed members use the original selection,
  geometry sharing, per-batch limits and registration path. This keeps
  same-tick parent motion visible before deferred notifications. The
  separate two-batch check and external models keep their own callbacks.
  No new worker, barrier, engine fork, solver setting or network field.
- **Lifetime.** Reject duplicate, discontiguous or incompatible members.
  The first teardown test failed when siblings moved. The corrected owner
  checks order on the parent's child-order signal. An appended unrelated
  node leaves the group intact. Interleaving, reordering or detaching a
  member restores independent dispatch. Reconfiguration and rebinding
  were checked after the measured scene. The failed receipt is retained.
  Changes to member scheduling policy after sealing, external streaming,
  live editing beyond this fixture and full-world disposal remain unproven.

## Work and parity

The two cases used one fixed schedule and the same measured binary on
both sides of each pair. Seed 1703, protected headless runs, AC in Legion
Quiet Mode. The 96 steps include 25 next-physics and 71 process boundaries,
35 authority deliveries, 93 population updates, 518 readiness calls and
37 route units. The [96-step collision check](../tests/world_collision_clock.gd)
still made 636 identity reads and observed 38 changes. No change to
24 per-step state fields, six final stores, cadence, authority order or
completed work. Duplicate domain and authority requests went from two
deliveries to one in the separate fault test. No dropped authority ticks.
The 32 empty turns delivered 16 authority updates without extra hooks.

Pressure added 135 actual static batches, with 98 tracked placements
in 15 active batches and 120 distant batches. Timing checked 980
identities at ten change points. Each separate full audit checked 9,408
identities and all 12,960 batch memberships and work counters. The
active group had 135 independent callbacks on the reference and one
publisher on the trial at entry and exit. All 266 identity changes
matched. No pending work at the audited boundaries. All bodies drained.
The two bursts reproduce selected registration counts from Settlement
2319 and Apartments 2327. Different geometry, world positions and
surrounding activity prevent timing substitution.

| Tick | Activity | Queries / visits | Bodies added / evicted | Shapes built / reused |
| --- | --- | ---: | ---: | ---: |
| 1 | Initial admission | 135 / 141 | 14 / 0 | 22 / 30 |
| 11 | Move focus | 135 / 141 | 51 / 0 | 4 / 189 |
| 26 and 27, each | Edit one placement | 1 / 2 | 1 / 1 | 0 / 4 |
| 44 | Change occupied set | 135 / 135 | 33 / 65 | 17 / 51 |
| 57 | Remove | 1 / 1 | 0 / 1 | 0 / 0 |
| 58 | Restore | 1 / 1 | 1 / 0 | 0 / 2 |
| 70 and 71, each | Move parent and return | 135 / 135 | 33 / 33 | 17 / 51 |
| 92 | Drain | 135 / 135 | 0 / 33 | 0 / 0 |
| **Total** | | **814 / 828** | **167 / 167** | **77 / 382** |

## Costs through engine completion

Two unchanged controls per case precede implementation. With the sources
then frozen, four additional audits per case compared full snapshots
twice per side, outside the timing series. Each timing series started
with two reference controls, followed by AB, BA, AB, BA, AB. A is the
reference branch and B is the trial. All step times are µs measured on
one 10 MHz clock. The complete step includes the return signal,
witnesses and closing sample. No time is credited for possible overlap.

| Paired case | Steps | Mean | Median run p95 | Peak to signal | Charged peak | Late at signal | Late charged |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Small A | 480 | 662.36 | 1,261.1 | 4,486.3 | 4,563.0 | 1 | 1 |
| Small B | 480 | 652.06 | 1,107.5 | 3,973.8 | 4,045.5 | 3 | 4 |
| Pressure A | 480 | 786.27 | 1,572.0 | 5,052.6 | 5,245.1 | 2 | 4 |
| Pressure B | 480 | 690.99 | 1,357.1 | 3,821.5 | 3,888.4 | 2 | 4 |

**The two savings are specific.** Empty host cost fell even after
the full scene was removed. At 135 batches, the 86 turns without a
scripted change improved in every pair. The ten change turns improved
beyond variation in four pairs. At tick 44 median model time actually
rose from 437.5 to 479.0 µs. Do not promise cheaper registration for
every burst. A post-scene empty step reached 905.8 µs on small B.
All empty steps were below 3 ms, but total empty latency did not
improve consistently. The mixed host includes the real domains.

<details>
<summary>Paired costs and resource measurements</summary>

Values are medians of the five per-run averages. Variation is the
absolute difference of the two frozen reference controls with a
minimum of one counter unit per run. Savings show A minus B in each
pair. Positive is cheaper. The last column counts improvements and
regressions larger than variation. The two empty series run after
their respective scenes have been torn down.

| Case and unit per turn | A | B | Variation | Savings 1 / 2 / 3 / 4 / 5 | Better / worse |
| --- | ---: | ---: | ---: | --- | ---: |
| Small empty host cycles | 6950.1 | 5099.9 | 340.3 | 8409.2 / 1934.1 / 1686.0 / 1725.1 / 1850.0 | 5 / 0 |
| Small empty host µs | 3.106 | 2.375 | 0.159 | 3.606 / 0.722 / 0.672 / 0.678 / 0.731 | 5 / 0 |
| Small empty total µs | 18.475 | 17.572 | 0.209 | 17.103 / 0.894 / 0.903 / -27.166 / 0.903 | 4 / 1 |
| Small scene host cycles | 541777.2 | 501679.1 | 33711.5 | -43120.7 / 72842.8 / 15163.2 / 29375.5 / 67693.3 | 2 / 1 |
| Small scene host µs | 224.00 | 210.17 | 3.90 | -42.09 / 33.84 / 18.32 / -29.73 / 15.06 | 3 / 2 |
| Small deferred to signal µs | 192.05 | 180.54 | 12.68 | -22.20 / -8.78 / 14.29 / 23.05 / 11.91 | 2 / 1 |
| Small complete µs | 650.30 | 679.83 | 41.26 | -44.12 / 40.67 / 33.63 / -37.89 / 59.20 | 1 / 1 |
| Pressure empty host cycles | 8831.2 | 5098.2 | 17.4 | 3105.2 / 3839.3 / 1717.5 / 5493.7 / 9291.3 | 5 / 0 |
| Pressure empty host µs | 3.903 | 2.391 | 0.013 | 1.288 / 1.591 / 0.675 / 2.266 / 4.050 | 5 / 0 |
| Pressure empty total µs | 22.688 | 17.703 | 0.050 | 4.025 / 5.206 / 0.697 / 8.084 / 21.959 | 5 / 0 |
| Pressure scene host cycles | 531803.7 | 528774.8 | 76362.8 | 191083.0 / 7649.8 / 41470.6 / 153433.5 / -40358.9 | 2 / 0 |
| Pressure scene host µs | 221.93 | 225.35 | 47.20 | 104.96 / -13.12 / 11.13 / 68.37 / -17.06 | 2 / 0 |
| Pressure models µs | 45.10 | 33.68 | 0.97 | 25.18 / 4.27 / 9.45 / 11.80 / 39.67 | 5 / 0 |
| Pressure change turns, models µs | 235.73 | 225.39 | 10.45 | 59.56 / -9.02 / 22.29 / 18.99 / 348.61 | 4 / 0 |
| Pressure other turns, models µs | 18.87 | 11.69 | 0.13 | 21.18 / 5.81 / 7.96 / 10.97 / 3.74 | 5 / 0 |
| Pressure deferred to signal µs | 213.21 | 194.51 | 11.44 | 23.88 / 18.70 / 4.85 / 19.15 / 4.06 | 3 / 0 |
| Pressure complete µs | 737.19 | 675.07 | 68.12 | 243.70 / 76.46 / 50.21 / 151.85 / -45.83 | 3 / 0 |

The 135-batch fixture setup was measured separately before the first
turn. Median A / B elapsed was 3,225.0 / 3,382.9 µs, with 349.2 µs
control variation. Main cycles were 7.58 / 8.12 million. Static live
bytes increased by 811,816 / 811,952. This includes fixture creation.
Setup cannot be treated as free on a live draw. Mandatory model work
alone peaked at 909.8 µs per draw on pressure B. It stays charged to
the steps that used it. No proof of the separate 750 µs aggregate
preparation limit, first-use streaming or exact release cost.

Per 96-step scene, medians except for maxima in the last row.

| Measure | Small A | Small B | Pressure A | Pressure B |
| --- | ---: | ---: | ---: | ---: |
| Main / pool million cycles | 130.55 / 146.79 | 124.32 / 141.29 | 146.11 / 153.86 | 142.90 / 159.33 |
| Main / pool CPU ms | 62.500 / 0 | 46.875 / 93.750 | 46.875 / 93.750 | 62.500 / 0 |
| Net / positive live-byte deltas | 275540 / 357196 | 274388 / 356520 | 275140 / 474880 | 275140 / 474880 |
| Net / positive object deltas | 35 / 36 | 35 / 35 | 35 / 36 | 35 / 35 |
| Peak engine / resident / sampled private MiB | 697.91 / 796.58 / 785.86 | 697.91 / 797.16 / 786.67 | 697.91 / 798.03 / 784.51 | 697.91 / 796.80 / 786.79 |

Windows thread-time counters are coarse. Zero sampled CPU time can
coexist with millions of measured cycles. The 12 discovered pool
threads overlap the main thread. The live deltas miss transient
allocations between samples and some native storage. No exact
allocator counts, GPU pass or individual engine wait attribution.

</details>

### Where the paired steps exceeded 3 ms

A and B refer to the same five pairs above. The middle time columns
partition each miss in µs. Other includes entry, dispatch to the host,
the callbacks between the host and model pass, and the rest of the
scene through the deferred marker. Completion covers the following
interval up to the process or next physics signal. The final column
of work includes inspection and closing the sample.

| Case and pair | Tick | Host | Models | Other | Completion | Measurement after signal | Total |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Small A1 | 60 | 221.0 | 3595.0 | 156.9 | 513.4 | 76.7 | 4563.0 |
| Small B1 | 43 | 3365.9 | 5.3 | 156.7 | 445.9 | 71.7 | 4045.5 |
| Small B2 | 34 | 231.8 | 4.4 | 147.9 | 3279.3 | 74.7 | 3738.1 |
| Small B4 | 1 | 2254.0 | 203.9 | 194.3 | 304.4 | 94.9 | 3051.5 |
| Small B4 | 14 | 180.4 | 15.6 | 3380.6 | 242.5 | 70.4 | 3889.5 |
| Pressure A1 | 44 | 1440.4 | 779.0 | 662.8 | 213.0 | 211.5 | 3306.7 |
| Pressure B1 | 60 | 1772.1 | 8.2 | 1406.2 | 158.0 | 33.6 | 3378.1 |
| Pressure B2 | 43 | 2575.7 | 17.9 | 152.3 | 219.8 | 62.2 | 3027.9 |
| Pressure A2 | 22 | 140.6 | 40.1 | 133.6 | 242.6 | 3111.8 | 3668.7 |
| Pressure B3 | 1 | 2049.8 | 452.4 | 163.1 | 254.1 | 132.1 | 3051.5 |
| Pressure A4 | 1 | 1588.9 | 573.3 | 207.8 | 399.3 | 348.2 | 3117.5 |
| Pressure A5 | 44 | 291.4 | 4135.6 | 404.7 | 220.9 | 192.5 | 5245.1 |
| Pressure B5 | 36 | 1807.7 | 30.9 | 1718.8 | 264.1 | 66.9 | 3888.4 |

Small B4 tick 14 spent 3,330.7 µs between host return and the model
marker. The median for that interval on small B tick 14 was 230.1 µs.
Small B2 tick 34 spent 3,279.3 µs after the deferred marker against a
median of 181.8 µs on that tick. Removing the host and model spans
would still leave 3,623.1 and 3,427.2 µs respectively before inspection.
Those observations do not identify a particular callback, Jolt task or
scheduling delay. Code moving a wait to the next draw would fail the
[completion rule](RUNTIME_SIMULATION_DESIGN.md#physics-server-and-handoff).

The two cases both missed on B ticks 1 and 43. Tick 43 resumes the
population after the pending terrain edit and finishes at a following
physics signal. Median trial host time there was 840.1 µs in the small
case and 816.7 µs under pressure. The expensive observations reached
3,365.9 and 2,575.7 µs respectively. On pressure B, ticks 36 and 60
also issued new movement orders. These are inspection points for a
future ownership change. No cause is inferred from coincidence alone.

<details>
<summary>Other controls, audits and setup checks</summary>

These processes are separate from the five paired comparisons. Peaks
include measurement. Each row lists the two runs in launch order.

| Case | Runs | Peaks µs | Late ticks in first / second |
| --- | --- | ---: | --- |
| Small | Original | 2722.7 / 2146.0 | — / — |
| Small | Frozen A | 3213.0 / 2571.1 | 43 / — |
| Small | Deep A | 2291.2 / 2183.4 | — / — |
| Small | Deep B | 4223.6 / 2645.4 | 1 / — |
| Pressure | Original | 2467.8 / 3873.7 | — / 59, 62, 82 |
| Pressure | Frozen A | 2906.1 / 3740.5 | — / 1, 15, 27 |
| Pressure | Deep A | 4023.9 / 3966.1 | 1, 34, 43, 44 / 1, 17, 71, 72, 77, 78 |
| Pressure | Deep B | 3866.8 / 4390.2 | 1, 43 / 1, 13, 32, 70, 71 |

Before the comparison, setup run `20261220T123808374848Z` missed
at 1 and 70. The first attempt to verify release on reorder failed
at `20261220T124943366850Z`. The repaired setup check
`20261220T125343018666Z` passed the lifecycle checks but missed the
deadline at 1 and 4. Keep them out of the paired statistics.
Two separate installed-library checks at `20261220T130633528219Z`
and `20261220T130640448060Z` returned the expected answers during
another Godot process. Exclude both. The standalone collision reader
now rejects that overlap. The isolated clock and collision checks
passed at `20261220T131259903487Z` and `20261220T131306582547Z`.
All 36 controls, audit and paired processes had qualified slots.

</details>

## Reproduction and retained evidence

The [reader](../tools/analyze_world_publication.py) and synthetic
regressions are independent of the experimental implementation. The
saved-data command needs the local retained logs. Each ID identifies the
last receipt in a series. Add `--details` for all 36 process summaries,
including full phase costs for each miss, processor switches and memory.
The reader rejects a changed workload, missing audit, fallback to
independent callbacks, wrong runtime or unmatched source pin.

```powershell
py -3 -B tools/test_analyze_world_publication.py
py -3 -B tools/analyze_world_publication.py --small 20261220T124014410022Z 20261220T125604432496Z 20261220T130110388133Z --pressure 20261220T123941829490Z 20261220T125512297856Z 20261220T125845749696Z
```

Local trials need the disabled source, fixed meter and isolated project
extension. The protected launcher selects the test descriptor under
exclusive ownership, verifies the loaded library in Godot and restores
the generated descriptor list on exit. The normal extension was never
replaced. The same test DLL (`f446c60282fc`) ran both branches.
Only B adds `--tf-owned-step --tf-world-turn` to the temporary case.
These commands reproduce the local checks. The two original controls
per case use the earlier, separately retained source and installed DLL.

```powershell
py -3 -B tools/build_world_publication.py
py -3 -B tools/run_world_publication.py deep pressure
py -3 -B tools/run_world_publication.py deep small
py -3 -B tools/run_world_publication.py pairs pressure
py -3 -B tools/run_world_publication.py pairs small
```

The local retention manifest is
`reports/retained_artifacts/world-publication-20261220.archive.json`.
It links the prior sources, failed order check and individual receipts.
No game binary, temporary build, private capture or saved world is
included with the public measurement tools.
