<!-- SPDX-License-Identifier: CC0-1.0 -->

# M2 · First turn and engine completion

## Decision after the comparison

**Keep the last attempt reserved. Stay on M2, world ownership and
completion.** The redesign preserved the gameplay witnesses. It missed
the preparation limit on 11 of 960 draws and the full-step limit on
5 of 1,200 active turns. The reference missed on 9 draws and 3 turns.
Keep all game changes local and disabled. Publish only verified offline
checks and findings.

| Decision | Evidence from the five pressure pairs |
| --- | --- |
| Keep the common support proof locally | Settlement route planning on turn 1 fell from 40 to 21 µs. All five improvements exceeded the 5 µs control difference. The small case had mixed costs. |
| Keep ordinary stock registration as the baseline | Across all 179 bodies, registration including detached preparation rose from 830 to 1,015 µs. All five pairs regressed beyond 25 µs of control variation. |
| Keep the default avoidance policy | The interval to the last answer shortened. Caller cycles after that answer increased beyond control variation in every pair on both workloads. The whole completion interval had mixed results. |
| Reject a scheduling-only fix | Four pressure starts and one small start needed more than 1,500 µs across admission and first use together. No redistribution of the same cost over the two available draws can fit. |
| Keep the complete deadline | At pressure turn 93 the elapsed time **before inspection** would still be 3,234.2 µs even with free preparation and free completion up to the last avoidance answer. |

The decisions apply to the tested combination. An isolated speedup
cannot be attributed to one API call or carried into a different build.
Nothing here qualifies ordinary gameplay, the retained encounters, the
fallen-character rules or the 61 FPS goal. The workload and clocks
remain those in the [M2 implementation plan](RUNTIME_IMPLEMENTATION_PLAN.md#m2-build-order).

## Decision before implementation

Start from the disabled [shared preparation](RUNTIME_M2_PREPARATION.md)
path. Preserve its 750 µs limit per process frame and the 3,000 µs
limit for each complete physics turn. This is one component experiment on
stock Steam Godot 4.7.2 with Jolt. Keep default workers, solver iterations,
AC and Legion Quiet Mode. Keep the final comparison reserved.

* The world admits a navigation map on the calling thread. Test Godot's
  stock serial avoidance for the small actor populations. Change that
  map's construction policy only inside the test process and restore
  the in-memory setting immediately. No worker, affinity or power edits.
  Keep actor selection and velocity submission on the original turn.
* Share the same conservative support test among the resident,
  settlement and guest route owners. A single isolated, axis-aligned
  static floor and a stock volume test must cover each ray used.
  Preserve every 2.5 cm sample, capsule clearance, motion sweep,
  readiness call and route deadline. Discard local evidence between
  owners, callbacks and turns. Recast all substituted answers in audits.
* Use remaining admission time to prepare a bounded set of unassigned
  static collision resources. They have no physics space or instance.
  Consume one only on an exact authored compound match. Keep the
  original identity, selection, filter, registration order, placement
  and readiness. A miss takes the ordinary path immediately. Exercise
  exhaustion, cancellation, geometry change and cleanup.
* The stock avoidance callback is an observable division in engine
  completion. Charge through the last actual result and onward to
  the next physics or process signal, then inspection. When there is
  no result, keep the full interval unsplit. The tail can include
  navigation dispatch, both physics servers, synchronization and scene
  work. Keep it all. Never call it Jolt CPU time.

### Comparison and stop

Freeze both program inputs and work. Keep the original 60 / 120 / 60 Hz
sequence and 30 Hz authority. Run each unchanged load twice. Check the
96 main, 24 changed-floor and 32 idle turns, the three planners,
six stores, all deliveries, movement and membership, and contact and
lifetime proofs. Verify velocity answers and the exact callback calendar.
Retain nearby replacement as a distinct check, outside timing.

Run two detailed processes per side and workload. Measure once with
two same-build reference processes and five interleaved pairs in
A/B, B/A, A/B, B/A, A/B order per workload. Keep separate first-use,
admission, overlap and complete-step charges. Count operations, caller
and worker cycles, CPU, changes in engine bytes and objects, and peaks.
Only savings beyond the same-build control difference count.
No GPU pass in the isolated headless scene.

Keep every failure. Stop the affected comparison on mismatched work,
isolation or service. No retest for a better time. A timing miss,
unmeasured transfer, changed gameplay or inconclusive cost evidence
blocks enabling or submitting the experiment. Keep ordinary play
unchanged. The full routes and [M2 entry conditions](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
still apply.

## What changed in the game trial

A world has **one mandatory admission** and **optional preparation**.
Admission chooses the map policy and installs the planner and publication
owners. Elapsed time can limit how many helpers or bodies they prepare.
It must never decide which navigation rules a character uses. At selection
the current identity, world query, movement and required collider are due
even when the reserve is empty. The book records overruns. It cannot
cancel a due action, insert an extra preparation frame or lower the
encounter count.

1. **Planning.** `demo/world.gd` binds the resident, settlement and guest
   owners to the world. The native routes check one isolated, unscaled,
   axis-aligned static box with a stock shape query. For each eligible
   edge the first stock ray supplies the hit. A later support ray can use
   that answer only if both endpoints stay inside the tested volume
   and cross that same face. This includes the first height adjustment
   after landing. A new owner or callback invalidates the proof. Complex
   support, ambiguous geometry, stairs and motion keep their direct
   checks. The auditor casts every substituted ray again, including
   after lowering the floor. Clearance and movement sweeps stay live.
2. **Registration.** `NativeWorldPreparation` can hold at most 16
   detached static bodies with at most four ordered shapes each. An
   authored entry can use at most four slots, further limited by its
   existing demand and construction bounds. They have no space, instance
   or authority over movement. The real publisher matches all ordered
   shape handles from the full basis and box key. It assigns instance,
   masks and transform and calls `body_set_space` on the due turn. Any
   mismatch builds normally. Unused bodies are released before their
   shapes. Inspect admission and turns 1, 2, 11, 44, 70, 71, 96 and 120.
   The registration clock includes live configuration and entry into
   space. Its entry subclock is nested. Include detached construction
   once when comparing the cost of the whole lifecycle.
3. **Engine completion.** The isolated process selects serial avoidance
   only while its sole world creates the map. A pre-existing map rejects
   the experiment. No setting is saved. The stock
   [World3D getter](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/resources/3d/world_3d.cpp#L62-L74)
   creates the map on demand. The
   [map constructor](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/navigation_3d/nav_map_3d.cpp#L787-L789)
   reads the policy. The experiment keeps the same
   [avoidance computation and callbacks](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/navigation_3d/nav_map_3d.cpp#L564-L599).
   Compare the real callback order and a digest over both agents'
   velocity answers. The last callback is a marker inside
   [the engine loop](https://github.com/godotengine/godot/blob/4.7.2-stable/main/main.cpp#L4653-L4679).
   The first interval includes other work before that callback.
   The remainder ends at the next actual signal and includes the cost
   of observing the callback. Keep inspection as the final part of the
   3 ms step. On six turns with no answer there is only one completion
   interval. None of these intervals isolates the solver or proves a
   particular worker was waiting.

All three changes use stock APIs in a local, disabled game experiment.
The stock engine, installed extensions, ordinary player settings, actor
counts, movement, collision shapes and physics clock stay as before.
The trial uses the isolated extension slots and requires the explicit
first-turn check. There is no new network representation, graphics
setting, LOD decision or engine fork.

## Physical work

The 96 main turns kept all 35 deliveries, 93 actor updates, 518
readiness calls, 636 watched reads and 38 independent changes. The
pressure case adds 135 collections with 98 tracked placements and
266 changes. Across the 96 main and 24 lowered-floor turns, every
run kept the original service calendar for 47 resident, 24 settlement
and 25 guest planning units. All six stores, snapshots, movement,
activation, collision membership, attached geometry and edit responses
matched. The 32 idle turns retained no extra hooks.

| Per detailed process | Shared reference | Redesign |
| --- | ---: | ---: |
| Logical planning support samples | 1,445 | 1,445 |
| Resident direct support rays, main + lowered floor | 84 + 31 | 24 + 11 |
| Settlement + guest direct support rays | 243 + 267 | 13 + 14 |
| Additional box tests for support | 23 | 50 |
| Substituted answers recast in audit / different | 820 / 0 | 1,383 / 0 |
| Capsule overlap tests / motion sweeps | 80 / 77 | 80 / 77 |
| Small registrations / parts | 12 / 36 | 12 / 36 |
| Pressure registrations / parts, including independent bodies | 179 / 495 | 179 / 495 |
| Independent verification rays / hits | 144 / 46 | 144 / 46 |
| Pressure group verification rays / hits | 1,960 / 373 | 1,960 / 373 |
| Actual avoidance callbacks / turns with answers | 226 / 114 | 226 / 114 |

In a fully prepared pressure run, the 16 detached bodies had 62
parts. Turn 1 used 12 of these bodies with 46 parts, registered all
16 due bodies with 58 parts and left four detached. Turn 11 had used
all reserves. The small case used both reserves with six parts on
turn 1. No spare belonged to a space or object before selection.
A separate cancellation and geometry-change check claimed just one
of three prepared bodies, registered both required placements and
released both unused resources. Exhaustion and unused actor helpers
also passed the lifetime checks.

The guest leaves at turn 32 and returns at 34. Only one answer is
due on each of 32 and 33. The answer order reverses on 34–39.
Turns 40–42 and 97–99 have no answer. All 120 slots and the digest
of both velocities matched per workload. Two references and two
redesigns also matched in a separate fixture with
nearby actors. This gives a separate, different velocity
and movement witness. Those four checks never enter timing.

### Reading the evidence

The earlier checker expected two prepared helpers and all four pressure
hulls before activation. In a separate preparation probe, a cold actor
opening used 4,549.3 µs and left one helper. In the first detailed
pressure **reference**, actor opening alone used 931.2 µs and left no
helpers. The runner stopped after recording that reference. It remained
the first sample. The offline check now recognizes a separate, exhausted
case, with zero definition visits and hulls, the original cold construction
counts and digest, and the same required physical outputs. Only the
remaining three checks were launched. The earlier preparation check
keeps its strict defaults.

Keep the cost of each miss on the original draw. Where no hulls were
prepared, the two independent batches build six shapes and the pressure
catalogue builds eleven live. When definitions are ready, the world owns
three distinct shapes on the small workload or four on pressure. All
live attachments and service deadlines are identical. These different
allocation counts are part of the measured cost. They preclude treating
a difference across processes as the isolated cost of a single resource.
The compare operation still rejects any change to required delivery,
membership, contact evidence, attached parts, saves or movement.

## Timed results

These are isolated component runs on AC in Legion Quiet Mode, with
12 stock workers. Each process contributes 96 preparation draws and
120 active physics turns. A draw can contain multiple turns. The
750 µs charge includes the measured opening, both actor pools, the
resident planner, publication commands and collision passes. Outer
elapsed spans replace the corresponding inner timers. The 3 ms clock
includes scene callbacks, engine completion and inspection. The
two clocks overlap and are never added.

| Workload and sample | Late draws / total | Peak draw µs | Late turns / total | Peak turn µs |
| --- | ---: | ---: | ---: | ---: |
| Small, two unchanged before edits | 0 / 192 | 730.7 | 0 / 240 | 2,595.3 |
| Small, two instrumented controls | 2 / 192 | 894.8 | 1 / 240 | 3,079.5 |
| Small, five reference | 2 / 480 | 793.1 | 2 / 600 | 3,809.3 |
| Small, five redesign | 1 / 480 | 984.6 | 0 / 600 | 2,671.8 |
| Pressure, two unchanged before edits | 4 / 192 | 1,420.2 | 0 / 240 | 2,859.0 |
| Pressure, two instrumented controls | 2 / 192 | 1,081.3 | 0 / 240 | 2,272.4 |
| Pressure, five reference | 7 / 480 | 896.5 | 1 / 600 | 4,079.2 |
| Pressure, five redesign | 10 / 480 | 2,121.8 | 5 / 600 | 3,635.7 |

No idle misses in the paired runs. The earlier uninstrumented comparison
cannot substitute for same-build controls. The large control differences
and late reference turns are real limits on interpretation. No run was
replaced to improve its result.

### Cost by owner

Cells show the medians of the five process values in µs, reference
→ redesign, then pairs faster / slower under the
project rule. A pair counts only if its absolute difference exceeds
the difference between the two identical-build controls. This is a
noise screen, with no statistical confidence claim. Rows can overlap.
Registration includes all required live placements and the indicated
detached work. The last three rows use the mean per process over
answered turns or all active turns as labeled.

| Scope | Small µs and pairs | Pressure µs and pairs |
| --- | ---: | ---: |
| Admission | 353.6 → 524.6 · 0 / 3 | 406.4 → 588.4 · 0 / 4 |
| First draw | 716.9 → 663.8 · 2 / 1 | 810.1 → 1,101.5 · 0 / 2 |
| First resident planning | 270.0 → 214.0 · 1 / 1 | 257.0 → 242.0 · 0 / 0 |
| First settlement planning | 41.0 → 21.0 · 3 / 2 | 40.0 → 21.0 · 5 / 0 |
| First guest route search | 74.0 → 71.0 · 0 / 1 | 75.0 → 89.0 · 0 / 2 |
| First collision publication | 127.0 → 125.8 · 2 / 2 | 228.1 → 335.5 · 0 / 3 |
| Admission plus first draw | 1,083.5 → 1,223.6 · 0 / 1 | 1,273.6 → 2,004.6 · 0 / 4 |
| First live configuration | 30.0 → 18.0 · 5 / 0 | 51.0 → 63.0 · 1 / 2 |
| First space entry | 57.0 → 67.0 · 1 / 3 | 100.0 → 151.0 · 0 / 5 |
| First registration including all detached work | 88.0 → 114.0 · 2 / 3 | 148.0 → 241.0 · 0 / 5 |
| All registration including all detached work | 246.0 → 308.0 · 1 / 3 | 830.0 → 1,015.0 · 0 / 5 |
| Terrain and population overlap, turns 43/44 | 312.6 → 271.4 · 3 / 0 | 578.5 → 623.7 · 2 / 3 |
| Resumption, turns 57/58 | 211.2 → 178.2 · 3 / 2 | 337.4 → 313.7 · 2 / 2 |
| Translation, turns 70/71 | 108.2 → 133.0 · 0 / 1 | 488.0 → 438.6 · 1 / 2 |
| Lowered-floor wake, turn 100 | 306.4 → 233.3 · 3 / 1 | 330.6 → 266.1 · 4 / 1 |
| Through last answer, 114 turns | 73.1 → 31.3 · 0 / 0 | 75.6 → 34.9 · 4 / 0 |
| Last answer to signal, 114 turns | 133.7 → 138.5 · 0 / 0 | 142.9 → 154.3 · 2 / 3 |
| All completion, 120 turns | 206.3 → 169.0 · 0 / 0 | 213.7 → 184.6 · 3 / 2 |

The small configuration saving of 30 → 18 µs cleared 2 µs of noise
on all five pairs. The full registration cost still increased. On
pressure, **space entry alone** increased from 100 to 151 µs on first
use, with all five pairs above 9 µs of noise. Preparing an unregistered
body cannot establish when the engine will finish its later space entry.

### All redesigned misses

The process column gives UTC hours, minutes and seconds on 2026-12-20.
Full receipt keys are in the replay. Each row represents **one draw**.
The admission rows use a separate draw and include all charged opening
work. Other rows show the three actor owners combined and collision
publication. All times are µs.

| Workload | Process | Due turns | Actors | Collision | Total |
| --- | --- | --- | ---: | ---: | ---: |
| Small | 173119 | 1 | 802 | 182.6 | 984.6 |
| Pressure | 172817 | 1 | 789 | 1,332.8 | 2,121.8 |
| Pressure | 172828 | admission | — | — | 1,232.6 |
| Pressure | 172828 | 1 | 536 | 296.4 | 832.4 |
| Pressure | 172920 | 1 | 766 | 335.5 | 1,101.5 |
| Pressure | 172958 | admission | — | — | 893.7 |
| Pressure | 172958 | 1 | 741 | 369.9 | 1,110.9 |
| Pressure | 172958 | 11 | 91 | 1,453.3 | 1,544.3 |
| Pressure | 172958 | 43/44 | 511 | 1,113.9 | 1,624.9 |
| Pressure | 172958 | 57/58 | 557 | 324.2 | 881.2 |
| Pressure | 172958 | 70/71 | 133 | 982.7 | 1,115.7 |

Pressure used 16, 0, 16, 16 and 0 detached bodies respectively.
Admission plus first draw exceeded 1,500 µs by 1,139.3, 565.0, 0,
189.9 and 504.6 µs. Small exceeded the combined allowance once by
26.4 µs. A zero excess gives no permission to borrow time between
draws. It only means the sum does not by itself rule out a fit.

Each row below represents **one complete pressure turn**. The first
three cost columns sit inside the time to signal. That elapsed time
also includes the rest of the world and host. Only inspection is
added to it for the complete step.

| Process | Turn | Charged preparation µs | Through answer µs | Answer to signal µs | To signal µs | Inspection µs | Total µs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 172817 | 1 | 2,121.8 | 136.5 | 204.5 | 3,454.2 | 181.5 | 3,635.7 |
| 172958 | 11 | 1,544.3 | 97.3 | 200.6 | 2,860.3 | 325.0 | 3,185.3 |
| 172958 | 44 | 1,128.8 | 97.5 | 575.3 | 2,681.7 | 539.7 | 3,221.4 |
| 172958 | 71 | 670.9 | 834.9 | 316.6 | 2,945.0 | 524.5 | 3,469.5 |
| 172958 | 93 | 57.0 | 36.9 | 2,773.0 | 3,328.1 | 130.9 | 3,459.0 |

On turn 93 the final 2,773 µs contained 441,696 caller cycles and
three observed caller switches. A pressure reference also took
3,041.2 µs in that interval on turn 70. This marks a boundary for
the next design. It does not identify a job or prove a cause. No
time from the slow process or its surrounding turns was discarded.

The detailed runs recast support and inspect additional geometry.
Those separate processes also missed deadlines. In A/A/B/B order,
small had 3/2/3/3 late draws and 1/0/1/2 late turns. Pressure had
6/4/3/4 late draws and 11/12/6/2 late turns. These never enter the
five-pair timing comparison.

### CPU and memory

Values are medians of the five process values for each side. The
96-turn CPU clock is coarse. A zero worker increment is inconclusive.
Cycles cover overlapping work and cannot be summed into wall time.
Engine bytes and object counts show net changes. The test does
not count individual allocator calls. Peak process memory and the engine peak are distinct.

| Scope | Small reference → trial | Pressure reference → trial |
| --- | ---: | ---: |
| Main CPU ms, 96 main turns | 78.125 → 62.500 | 62.500 → 78.125 |
| Worker CPU ms, 96 main turns | 15.625 → 31.250 | 15.625 → 0 |
| Caller cycles per active turn | 1,552,486 → 1,583,887 | 1,735,549 → 1,638,965 |
| Worker cycles per active turn | 1,646,010 → 1,332,037 | 1,836,364 → 1,611,753 |
| Caller cycles through last answer per answered turn | 133,028 → 77,681 | 150,565 → 85,793 |
| Caller cycles from answer to signal per answered turn | 222,970 → 263,636 | 234,068 → 307,741 |
| Preparation and catalogue setup bytes | 110,776 → 184,068 | 924,860 → 1,017,916 |
| Active net bytes, 120 turns | 188,116 → 118,444 | 192,688 → 103,252 |
| Setup and active net bytes, measured together | 298,892 → 302,512 | 1,117,548 → 1,120,200 |
| Active net objects, 120 turns | 11 → 11 | 11 → 11 |
| Peak engine bytes | 733,392,111 → 733,392,239 | 733,392,307 → 733,392,435 |
| Peak working set MiB | 799.17 → 799.64 | 798.83 → 799.21 |
| Peak private commit MiB | 782.01 → 782.80 | 786.31 → 788.14 |
| Fixture creation ms | 264.86 → 267.34 | 279.57 → 291.05 |
| Model catalogue setup ms | — | 3.26 → 3.56 |
| Disposal ms | 6.15 → 6.28 | 6.65 → 6.71 |

Adding setup and active bytes **per run** before taking the median
shows a regression beyond control variation in all five pairs on
both workloads. Lower live allocations shifted work to opening.
The process also reported more page faults in actor admission, with
medians of 26 → 48 on both loads. These counts include soft faults.
They cannot establish paging time or explain a particular overrun.
The fixture is a separate test setup. It cannot be treated as free
live work. There is no GPU timing claim for a headless check.

## Return condition

Keep stock registration at the original membership boundary. Preserve
the same physical rules and the useful local support proof. The
next proposal must identify how to **remove** first-use work or make
a resource genuinely persistent across real uses, show who owns its
creation, invalidation and release, and price the entire lifecycle.
Reject a proposal that simply moves the same work to the previous
draw or adds a hidden warm-up. For completion, require evidence of
a change downstream of the final avoidance answer on the same stock
engine. Dividing a busy interval into more timers alone cannot close
this gate.

Stop this comparison here. Leave the solver, engine, workload and
admission schedule unchanged. Keep every miss in the evidence. Before promotion require all service and contact proofs,
zero late draws and complete steps on both loads, a reproducible net
cost reduction without regression and the original M2 workload and
route checks. No FPS comparison was run.

## Reproduce the checks

The [reader](../tools/analyze_first_turn.py) and [offline tests](../tools/test_analyze_first_turn.py)
have no engine launch or restore step. The tests use synthetic
records. The replay needs the retained local receipts. Add `--details`
to inspect individual turns, allocations, high water marks and
control differences.

```powershell
py -3 -B tools/test_analyze_first_turn.py
py -3 -B tools/analyze_first_turn.py --small 20261220T170026840525Z 20261220T170042328060Z 20261220T172251381846Z 20261220T173249583042Z --pressure 20261220T165920564063Z 20261220T170006075429Z 20261220T172708226152Z 20261220T172958806014Z --nearby 20261220T172518918240Z
```

The following commands describe the disabled local trial. They require
the local sources and matching isolated project extensions. They are
provided for reproduction. Use the protected headless runner
on the private desktop. The two unchanged controls per load used
`--budget owned` before editing the inputs. The instrumented reference
keeps the existing shared budget and adds `--first-turn-check`. The
redesign additionally requires `--tf-first-turn`. The nearby check
uses `--first-turn-nearby` instead of separate lanes.

```powershell
py -3 -B tools/run_world_publication.py --first-turn deep small
py -3 -B tools/run_world_publication.py --first-turn deep pressure
py -3 -B tools/run_world_publication.py --first-turn deep small --nearby
py -3 -B tools/run_world_publication.py --first-turn pairs pressure
py -3 -B tools/run_world_publication.py --first-turn pairs small
```

The [retention record](DEVELOPMENT_RETENTION.md) covers 44 process
manifests. Four setup probes stay outside the comparison. The first
two stopped at a full-reservation assertion and a bad edited-floor
recorder index. The third completed with one helper and exposed a
timing-dependent policy choice. The fourth verified the corrected
policy before the series. Retain all four including their original
failures. The archive also preserves the original reference, isolated
libraries and build receipts. The shared input fingerprint for the
final checks is `13d15c9bd5ad714a5d78f678cf021add9b226eee404b4e15521247dc22031143`.
