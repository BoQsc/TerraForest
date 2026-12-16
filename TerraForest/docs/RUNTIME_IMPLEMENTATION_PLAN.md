<!-- SPDX-License-Identifier: CC0-1.0 -->
# Implementation plan for stable 61 FPS

16 December 2026 · [Five milestones](RUNTIME_MILESTONES.md) · [Decision record](RUNTIME_DECISIONS.md) · [Complete step design](RUNTIME_SIMULATION_DESIGN.md)

**Research is closed.** This is the build order. Keep the existing five milestones,
the reference laptop in Legion Quiet Mode, Steam Godot 4.7.2, Forward+, Jolt,
the saved world and full quality. M1 is complete. M2 has used **one of two**
attempts. **Zero of two routes qualify.** The remaining attempt stays closed
until the [whole-step check](#before-the-last-attempt) passes. No time has been
credited to gameplay. Existing reports supply evidence and contracts.

**First component complete.** The [saved-body prototype](#result-and-decision)
reproduced the shapes and motion. It made restoration more expensive in all
five pairs. Leave it disabled. The next limiting cost is physics completion.

| Runtime responsibility | What changes |
| --- | --- |
| Simulation | Native code handles the repeated work. Each actor keeps its turn and observes the current world. |
| Physics and lifetime | Track construction, transfer, cancellation and release through the last consumer. Charge jobs and waits through handoff. |
| Rendering and streaming | Update changed ranges from one authoritative revision. Budget optional publication across the whole draw. |
| Content and sessions | Register features once, load variants as data and select authorized state for each player. |

## One simulation, one publication order

The [world context](../addons/tf_runtime/engine/world_context.gd) owns the tick
and a separate draw serial. The existing native stores own persistent identity,
typed records and active lists. Keep lifecycle and presentation in Godot.
Each record has one writer. A short-lived binding includes world epoch, stable
ID, local slot and generation, revision, due tick and sequence. Never persist
a slot. Reserve memory for incoming, active and retiring data together.

1. Open a clock at every physics signal, including catch-up. Keep the
   60 Hz simulation, 30 Hz authority and 120 Hz vehicle obligations distinct.
2. Keep the [world callback](../demo/world.gd) in order. Service saved bodies
   first in the resident host. Scan transfers and retirements in reverse.
   Preserve awareness, navigation, steering, interest, spacing and population
   order. Cross into native code once per contiguous batch of equal ownership.
3. At each due body turn revalidate eligibility. Run transitions, animation,
   intent and live collision checks against the state available **then**.
   Integrate once. Publish contacts, damage, movement and events before the
   next reader. Keep player, model and other callbacks in their existing slots.
4. Finish deferred work, transforms, frees, both physics servers, worker joins
   and handoff. Attribute a spanning job from submission through consumption
   by identity and generation. Count overlapping wall intervals once. Keep
   waits, probes and unassigned time in the step. Never sum worker CPU as wall
   time or move due work to a later draw.

Workers can prepare immutable data privately. Only the owner may attach a
resource or publish state. Cancel stale work, release its reservation and
charge the cleanup. A miss takes the current full-fidelity path. Never wait
on speculation. Preserve saves, replication, wake and interaction semantics.
New original code uses 0BSD and original assets use CC0. No new dependency
or engine fork is part of this plan.

## M2 build order

These are component boundaries within M2. Each output must stand on its own
before integration. A failed component stays local and off. Keep the existing
[spacing](RUNTIME_SPACING.md) and [decision](RUNTIME_ACTOR_DECISIONS.md) trials
available under their own switches. Do not add savings from separate captures.

| Order and owner | Build and measure | Stop or accept |
| --- | --- | --- |
| 1 · Saved bodies | [Prepare the final ordered shape resources](#first-component) for one hidden admission. Measure the live handoff, activation, next contacts and all preparation. | Require exact shape and motion output and lower live cost beyond control noise. Reject any shifted miss, stale use or unbounded load cost. |
| 2 · Physics and scene | Bound engine work on the same timeline before expanding the rollout. For each required body transition count the actual space edits, wakes, constraint changes, outstanding job, join and delivery tick. Avoid duplicate registration only for a proven unchanged owner and state. | Keep every uncovered interval charged. If required work alone cannot fit, or no owned operation can reduce the limiting interval, stop. No scheduler or wait discount. |
| 3 · Residency | Give one owner the admission, replacement and cancellation journal. Invalidate the old generation and bounds before reuse. Detach logical identity at the due tick. Retain a resettable spare only if all readers and physical participation have ended. | Exercise hold, early rejection, fully built rejection, transfer, reuse, eviction and unload. Count final frees, transforms, queue age, retained bytes and time through drain at a level roster. Any stale reader takes the ordinary release path. |
| 4 · Residents | Build a typed native host list and ordered per-body continuations. Reuse immutable clip and filter descriptions. Preserve search cursors, deadlines and live query order. | Shadow fixed inputs first, then use natural service. Match every actor turn, live guard, contact, action, pose, event, navigation result and delivery tick. Compare total host plus body dispatch cycles, including conversion and validation. |
| 5 · Integration | Join the accepted pieces into **one** correction. Replay measured operation bounds on the retained step schedules. Include fallback, first use, pressure, misses and catch-up. | Show the worst margin and first failure on every schedule. Missing bounds or any negative margin keep attempt two closed. |

## First component

The [ordinary fixed-cost measurements](RUNTIME_SIMULATION_FIXED_COSTS.md#where-the-restore-time-went)
put **33.126 and 40.029 ms** into installing shapes across six saved bodies.
These are totals across restorations. Settlement tick 1990 had 3.129 ms of
saved-body service. Its precise record was never identified. This work tests
a repeatable contributor without claiming it explains that entire tick.

**Implemented locally, disabled.** Only the test harness can create a prepared
body. It primes the same resident model, removes the unrelated pursuit roster
and restores the original six records on the existing flat supports. Each
case starts in a fresh protected headless Steam process. Both paths use
the same save, anatomy, staged configuration, pose restoration and Jolt
activation. The test substitutes the constructor for the prepared body at
admission. Admission timing cannot establish a saving.

* The hidden owner prepares a single-use packet after pose restore. It takes
  up to 64 shapes, 16,384 points, 1,023 per shape and 64 KiB of identity
  data. It binds the admission and revision to the record, anatomy, skeleton,
  pose and offsets. It checks ordered vertex bytes, groups, margins and
  solver bias again at consumption. A mismatch invalidates the remainder.
  This first implementation has no shared cache or persistent entry.
* Build real Godot resources on the caller thread. Query each once in an
  inactive, empty private space with zero mask. Free the space before live
  attachment. Never query the active space to warm a resource. Charge both
  space operations, sampling, duplicate non-hand resources, checking,
  transfer and disposal. Empty query results alone earn no credit.
* Each record occupies 96 ticks. Admit at offset 0, stage configuration by
  29, restore at 30, reserve 31 for the preparation rehearsal on B or a
  matched gap on A, start single-shape service at 32 and activate at 95.
  Keep a 32-tick tail. This puts a measurable price on doing preparation
  earlier. It **does not** authorize that burst in a 750 µs live slice.
* Verify all 81 physical bones, 246 shapes including 176 hand segments,
  32,788 points, joint types, offsets, collision filters and all six saved
  geometry hashes. Compare every tick's transforms, velocities and sleep
  flags. Charge activation, physics through the process signal, the following
  ticks and disposal. A hash of body states cannot certify the full contact
  manifold, a natural restore schedule or a gameplay route.

Two unchanged controls set the noise floor. Freeze five alternating pairs
(A/B, B/A, A/B, B/A, A/B). For all 246 live fits require each paired reduction
in caller cycles and elapsed time to exceed the larger of counter resolution
and absolute control spread in that measure. Report preparation, activation,
downstream work and memory separately. No averaging away an adverse pair.
Stop for mismatched work or motion. No FPS comparison, clock tuning or retry.

### Result and decision

**Reject the private-space warm-up.** All 12 processes matched all six
geometry hashes and the detailed shape and motion checks over 608 ticks each.
**0 of 5 pairs** cleared both thresholds. For the same six restores the median
live fit rose from **48.126 to 55.363 ms**. The median for preparation, fitting
and activation combined rose from **53.462 to 100.881 ms**. Every pair used
more caller cycles on live fits alone. All 30 experimental preparation slots
exceeded 750 µs. The worst was **10.588 ms**. These are isolated costs,
independent of FPS. [See the pairs and limits](#component-evidence).

Keep ordinary restoration active. Preserve the local packet, rejection checks
and reference fixture. The extra sampling, per-slice checks and warming were
all paid. The installation counter itself did not show a reliable reduction.
These data cannot separate an internal engine rebuild from other attachment
costs. Do not retry with a different threshold or subtract preparation.

**Next build boundary.** Use an owner-side list of physical changes to
suppress a duplicate operation only when the owner, revision, effective
state and every observable side effect are unchanged. Keep all required
operations in order. Count submitted, necessary and eliminated calls against
the original inputs, and measure through server completion, wake and
handoff. Stop if no such duplicate exists or the measured critical path still
cannot fit. The remaining correction needs an answer to tick 2360 before a
wider rewrite. No additional build or comparison is scheduled by this plan.

## Before the last attempt

Use the [retained whole-step calculation](RUNTIME_SIMULATION_DESIGN.md#return-to-the-three-original-overruns).
This table is a **conditional screen** in µs. It assumes eightfold faster
actor work, free probes, unchanged other callbacks and no improvement to
the smaller of the two remaining intervals. No component has earned those
assumptions. Restore every probe and actual cost in the final calculation.

| Route and tick | Interval still to bound | Recorded | At most under those assumptions |
| --- | --- | ---: | ---: |
| Settlement 1990 | Physics servers and handoff after saved-body service | 2,646 | 1,479 |
| Settlement 2360 | Physics servers and handoff | 3,014 | 1,390.625 |
| Apartments 3010 | Scene completion including retirement | 2,364 | 2,044 |
| Settlement 2170 | Scene completion during catch-up | 3,847 | 1,051.875 |
| Apartments 2530 | Scene completion | 3,169 | 1,816.875 |

Keep the [Steam actor witness](RUNTIME_ACTOR_DIVERGENCE.md) as the identity
check. The observer build diverged. No transfer of job times across engines,
rounding of actor state or subtraction of unproven waits. Match inputs and
outputs before using an interval. Keep the entire unexplained remainder.

**Release condition for the comparison.** Supply a measured bound on the
complete due work at each retained tick. Include first contacts, cancellation,
pressure and subsequent drainage. Resolve the 3,014 µs interval that exceeds
the budget by itself. Show an unchanged reference, a single frozen correction
and comparable conditions on AC in Quiet Mode. Hold engine, driver, native
inputs, save, quality and cache state fixed. GPU clock max/min must be ≤1.10
within each rendered run and between paired medians. A missing bound, unstable
control, stale result or backlog stops entry.

Only then enter the [last M2 round](RUNTIME_SIMULATION_STEP.md#round-one-protocol)
by explicit decision. Two unchanged controls, five alternating short pairs,
then three full-quality pairs per route for instrumented and ordinary play
separately. Check fixed and natural service, save/reload, wake and all
authority and vehicle obligations. Report p95, p99, maximum, worst margin
and misses across every step. **Zero steps over 3,000 µs on both routes.**
A valid miss or broken invariant ends the round. One invalid capture can be
replaced under the existing rules. No third attempt.

## After M2

| Milestone | Implementation and finite exit |
| --- | --- |
| M3 · Rendering and streaming | First retain native slots and changed ranges per pass. Check membership, picking, the consuming draw and two successors. Then test one street and editable shore through reversal, edits and retirement. Share the 1,000 µs optional budget per draw across owners. Keep streamed occlusion off and prepare all town names independently of the display cap. Both routes at current content need ≥100 FPS uncapped and every frame ≤10 ms. Two comparisons with at most one correction each. |
| M4 · Content and connected play | Use one native owner per family, namespaced package data and per-peer selection. Check two art sets, a data-only pack, lifecycle and solo plus host and two guests. Zero inactive work. Measure separate and combined 1×, 2× and 4× loads. At 2× require every frame to satisfy `elapsed_us * 61 <= 800000`, retaining 20% headroom. At 4× report first exhaustion and recovery. One matrix and at most one correction. |
| M5 · Qualification | Lock one release build. Recheck all scenarios, first use, catch-up, two computers and human review. Measure uncapped, cap61 and normal 60 Hz VSync separately. Require `elapsed_us * 61 <= 1000000` for every supported uncapped frame and zero game-caused presentation misses on a suitable display. One campaign, no tuning. |

The [milestone contract](RUNTIME_MILESTONES.md#how-a-round-ends) governs all
comparisons. The plan changes no gameplay defaults, resource caps or licenses.

## Component evidence

Each row sums the work on **six restores**. Times are milliseconds. Mcycles
means millions of main-thread CPU cycles. Total includes preparation,
fitting and publication. It excludes configuration, the rest of the physics
step and final release. The service wrapper differs at construction, and
the number of configuration calls varied from 24 to 28. Both paths completed
246 live fit calls and six publications at the same offsets.

<!-- shapes:controls -->
| Unchanged | Fit ms | Fit Mcycles | Prepare ms | Publish ms | Total ms |
| --- | --- | --- | --- | --- | --- |
| A1 | 44.252 | 109.579 | 0.023 | 5.441 | 49.716 |
| A2 | 51.864 | 122.989 | 0.024 | 5.129 | 57.017 |
<!-- /shapes:controls -->

The unchanged spread was **7.612 ms and 13,410,250 cycles**. Use raw counters
for the strict comparison. Pair labels give execution order. Values always
show A (unchanged) first, B (prepared) second.

<!-- shapes:comparison -->
| Pair | Fit ms A / B | Fit Mcycles A / B | Prepare ms A / B | Publish ms A / B | Total ms A / B | Fit clears both |
| --- | --- | --- | --- | --- | --- | --- |
| 1 AB | 48.285 / 55.363 | 109.828 / 133.784 | 0.022 / 39.809 | 5.155 / 5.709 | 53.462 / 100.881 | No |
| 2 BA | 57.785 / 56.410 | 121.118 / 139.256 | 0.022 / 45.005 | 6.150 / 5.399 | 63.958 / 106.814 | No |
| 3 AB | 46.783 / 54.295 | 115.823 / 132.016 | 0.030 / 41.003 | 5.932 / 4.998 | 52.745 / 100.296 | No |
| 4 BA | 48.126 / 50.175 | 115.384 / 124.201 | 0.024 / 42.324 | 5.848 / 4.625 | 53.998 / 97.124 | No |
| 5 AB | 44.998 / 62.024 | 111.784 / 138.214 | 0.021 / 45.852 | 5.279 / 5.403 | 50.298 / 113.279 | No |
<!-- /shapes:comparison -->

<!-- shapes:summary -->
| Median of five measurements per side | A | B |
| --- | --- | --- |
| Shape installation inside fit, ms | 33.606 | 34.509 |
| Hand attachment inside installation, ms | 14.798 | 15.554 |
| Live fit, ms | 48.126 | 55.363 |
| Live fit, million caller cycles | 115.384 | 133.784 |
| Prepare, fit and publish, ms | 53.462 | 100.881 |
| Prepare, fit and publish, million caller cycles | 128.365 | 246.445 |
| Slowest preparation slot per run, ms | 0.005 | 8.378 |
| Preparation over 0.750 ms, slots | 0 | 6 |
| Remainder on activation and next two ticks, ms | 8.628 | 8.080 |
| Worker pool across the 608 sampled windows, million cycles | 411.041 | 412.833 |
| Scene release call, ms | 2.690 | 2.768 |
| Net objects across the three stages | 422 | 428 |
| Net nodes across the three stages | 165 | 165 |
| Net engine memory across the three stages, KiB | 2,448.754 | 2,464.293 |
| Engine high water, MiB | 144.693 | 144.693 |
| Process peak working set sampled, MiB | 216.148 | 216.074 |
| Private bytes after two settling ticks, MiB | 200.914 | 201.344 |
<!-- /shapes:summary -->

The activation remainder covers 18 intervals from the end of the service
call to the process signal, including meter work. Its direction varied by
pair. The 12 observed workers cover wider windows, including synchronization.
Those counts cannot assign an individual engine job. The Windows CPU-time
counter is coarse. Elapsed time and caller cycles are primary. The offline
report includes CPU time, switches, worker windows and service peaks.
Headless work has no GPU pass. Object, node and engine byte deltas are net
changes. Short-lived allocations may escape them. Memory after two ticks
does not establish long-term residency.

### Reproduce

From `TerraForest/`, verify the saved measurements without launching Godot.

```text
python -B tools/analyze_pose_shape_transfer.py --check
python -B tools/analyze_pose_shape_transfer.py --json
```

The [reader](../tools/analyze_pose_shape_transfer.py) binds the 12 receipts
and console hashes to the original Steam inputs and the local
[retained prototype](DEVELOPMENT_RETENTION.md#saved-pose-transfer-2026-12-16).
The packet, harness and launch script remain uncommitted. These are the
original commands for the isolated component, given a matching local checkout.
A fresh reproduction uses its own two new control IDs. No route is launched.

```text
python -B tools/run_pose_shape_transfer.py controls
python -B tools/run_pose_shape_transfer.py pairs --controls 20261216T160521348788Z 20261216T160543757748Z
```

Four setup checks were excluded before timing. The first two lacked reference
geometry. Loading the resident model first and restoring the original
admission path recovered it. Reusing the engine process gave different
motion on activation. Replacing the world in process produced a headless
scenario error and two unchanged cases differed at tick 98. Fresh processes
removed this confound on the pinned fixture. No failed pair was replaced.

Original CC0-1.0 planning text based on the project's design records and
the local deterministic component measurements. AI-assisted.
