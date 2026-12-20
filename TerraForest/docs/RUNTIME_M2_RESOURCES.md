<!-- SPDX-License-Identifier: CC0-1.0 -->

# M2 · Population resources and engine completion

**20 December 2026 · M2 step 1 stays open.** The new population owner
kept four selectable slots per pool while using one physical actor per
pool in the measured encounter. It reduced first-draw work under
pressure. The combined cost of admission and first use did not improve
consistently. An unchanged pair also disagreed when actors were close.

| Redesigned workload | Draws over 750 µs | Worst preparation | Turns over 3 ms | Worst complete turn |
|---|---:|---:|---:|---:|
| Small | 2 / 480 | 1,578.8 µs | 1 / 600 | 4.1091 ms |
| Pressure | 6 / 480 | 1,642.5 µs | 0 / 600 | 2.7169 ms |

On small turn 25, **3.507 ms elapsed after the navigation flush marker**
before the next physics signal in the same draw. Even the interval
from the end of the marker read to that signal exceeded 3 ms.
Retain the disabled implementation and [offline checks](#reproduce-the-checks).
Leave normal play, the installed extensions and the last attempt alone.

## Design and stop rule set before implementation

Keep the [previous shared world](RUNTIME_M2_PREPARATION.md), the stock
avoidance policy, the original collision publisher and its immutable
shape definitions. Keep the four logical slots per population. Test
one change of ownership in the real game code.

* The population owns selection records, a capsule and a bounded pool
  of reusable actor nodes. The existing active count bounds optional
  preparation. Only a selected identity can have a proxy in the space.
  Create on a miss inside the original turn. Reuse resources after a
  replacement or wake. Release identity, collision membership, velocity
  and avoidance on withdrawal. Tear down the pool with its world.
* Keep all movement, support, clearance, edit, contact and save rules.
  Use the isolated floor proof for the two pools and the resident
  planner. Preserve every active actor, visible collider, body shape,
  readiness call and deadline. Slot capacity controls ranking and
  fairness independently of the number of allocated nodes.
* In stock Jolt, admit only selected proxies to the active space. Test
  whether removing unowned kinematics from the simulation reduces
  actual completion cost. Do not pause a server, change workers, use
  a modified engine, change solver settings or skip a physics step.
  Keep Legion Quiet Mode on AC. Keep normal play unchanged.
* Put a marker in the engine's message flush after navigation, before
  the two physics steps. Count the last answer, delivery of this marker,
  completion to the next real signal, and inspection on one timeline.
  Keep caller and pool cycles distinct from elapsed time. No invented
  callback on suspended turns. Charge observer work on both sides.
  The final interval includes both servers, scheduling and handoff.
* Require two original controls per workload, detailed A/A/B/B checks
  including replacement, suspension, reuse, exhaustion and cleanup,
  and a separate close-neighbor check. Exercise both pools up to the
  full logical capacity. Use one A/A plus five interleaved pairs
  per load. First-use, edited floor, overlap, translation, idle,
  disposal, allocations and memory peaks remain visible.
* Stop the affected comparison on mismatch or lost isolation.
  Retain every failure. No retest for better timings. Require exact
  game service and state, a cost reduction beyond control variation
  without regression, no preparation draw over 750 µs and no complete
  turn over 3 ms. No credit for moving work outside a turn.
  The [final attempt](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
  remains reserved. No full-route runs or FPS qualification here.

## What changed in the game

The two versions share the world clock, original actor and model
calendars, collision publisher, required shapes and placements,
stock navigation policy and solver. A uses the previous shared
preparation policy with all physical slots allocated. B keeps the
[measured planner](RUNTIME_M2_FIRST_TURN.md) and changes how the
population owns its resources. Neither version requests the earlier
serial map or prebuilds groups of detached static bodies. Measure the
package together. Timings cannot isolate the planner from ownership.

| Owner | Acquire | Release or reuse |
|---|---|---|
| World | Grant preparation from one 750 µs allowance per draw. Give the next consumer only the remainder. | Do not reset the allowance between physics turns in one draw. Keep the due selection and publication even on exhaustion. |
| Population | Keep the stable selection order, interest rules, four logical slots and a shared capsule for movement and route checks. | Allocation follows demand up to capacity. Retain the high water mark until the population closes. |
| Physical actor | Construct a disabled body and shape on a reservation or live miss. Bind the store, generation, position, filters and movement state. Enable the selected body and its avoidance helper. | On withdrawal disable avoidance, clear the handle, store, filters and velocity, then remove space membership through the node's disabled mode. Reset the route on binding. |
| Engine | Advance the real world and deliver actual avoidance answers and physics signals. | No manual step, worker limit, server pause, hidden space or new engine component. |

The local implementation uses `NativeEntityActivation` and
`NativeEntityActor` in the isolated admission extension, plus the
existing native planner. The records cross-check the actual physics
space, shape, masks, store and active handles at the same instant.
Registration alone cannot show whether a particular body was active
inside the solver.

In each detailed A run, eight actor bodies remained in the space on
all 120 turns. B allocated two in this encounter. Across the 120
observations, membership fell from 960 to **226**, exactly matching
the selected count. The settlement actor entered three times and
withdrew twice. The guest entered four times and withdrew three times.
The guest left on turns 32–33. Both populations withdrew on 40–42
and 97–99. Both woke on time.

A separate pressure check exhausted the initial reservation, selected
four of five candidates in each of two populations, suspended both,
replaced a despawned identity, reused all eight nodes, rejected foreign
stores and checked destruction. Ten downward queries found 0 then 8
intended hits at initial selection, 0 then 0 during withdrawal, and
8 then 8 on wake. These are the first physics signal after selection
and the following signal after the kinematic step. Both sides gave
the same hit masks at both instants. This check is outside timing.

## Work and determinism

Stock Steam Godot 4.7.2, Jolt, AC and Legion Quiet Mode, protected
headless run, 12 observed worker threads. Keep 60 / 120 / 60 Hz
delivery and 30 Hz authority. The [world boundary](RUNTIME_M2_BOUNDARY.md)
covers 96 main turns, 24 changed-floor turns and 32 empty turns.
Every main run served 35 authority ticks, 93 population updates, 518
readiness calls and 37 resident route units. The edited floor kept
three pauses, 21 updates, the 101 mm fall and grounded recovery.
The six stores, movement, geometry, events, callbacks, edit and
persistence matched on the standard workloads.

* In the detailed runs B used 62 direct support rays across the
  planners and floor recovery, against 625 for A. Recasting reused
  samples found no differences. This retains the earlier planner gain.
* Both independent batches matched on 144 rays and 46 hits. The
  pressure catalogue matched on 266 changes, 1,960 rays, 373 hits
  and the geometry and membership digests. Both versions registered
  16 bodies with 58 parts on turn 1 and reached 179 bodies with 495
  parts under pressure. The small case used two with six parts on
  turn 1 and reached 12 with 36 parts.
* The [separate nearby replacement](RUNTIME_M2_SHARED_STEP.md#failed-controls)
  **failed on the two unchanged references**. Stop there. No B run
  or timing comparison for this case. Delivery order, service and slot
  records agree. The digest of returned velocities differs. Movement
  hashes agree through turn 35, then differ on 36–96. Only the guest
  differs in the six final stores. Both edited-floor hashes differ too.
  The maximum guest travel differs by about 0.0515 mm. No tolerance
  was added. The velocity digest spans the entire run, so the first
  different velocity cannot be dated from this record.

The stock [navigation map](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/navigation_3d/nav_map_3d.cpp#L550-L577)
can compute and update each agent in a worker group. The planar
solver reads [neighbor position and velocity](https://github.com/godotengine/godot/blob/4.7.2-stable/thirdparty/rvo2/rvo2_2d/Agent2d.cpp#L267-L272)
and [updates those fields](https://github.com/godotengine/godot/blob/4.7.2-stable/thirdparty/rvo2/rvo2_2d/Agent2d.cpp#L397-L401).
The evidence allows an order-dependent answer. It cannot establish
the worker interleaving or prove the cause. The earlier nearby pass
stays on record. A separated workload cannot clear this failure.

## Measurements

Two unchanged runs per load preceded implementation. The instrumented
revision then ran A/A/B/B for detailed checks, two noise controls
and five pairs in A/B, B/A, A/B, B/A, A/B order per standard load.
No detailed checks enter the paired costs. Each set of two controls
has 192 draws and 240 turns. Each paired side has 480 draws and 600
turns. Count one preparation budget per draw across all turns.
A complete turn runs through inspection. No idle sample missed.

| Workload and group | Late draws | Peak preparation µs | Late turns | Peak through signal µs | Peak complete µs |
|---|---:|---:|---:|---:|---:|
| Small before implementation | 2 | 868.3 | 1 | 5,121.5 | 5,196.9 |
| Small controls | 1 | 769.0 | 2 | 3,724.6 | 3,778.4 |
| Small A | 3 | 3,023.0 | 2 | 3,516.2 | 3,565.1 |
| Small B | 2 | 1,578.8 | 1 | 4,024.4 | 4,109.1 |
| Pressure before implementation | 5 | 12,619.6 | 2 | 23,579.3 | 23,767.0 |
| Pressure controls | 4 | 1,409.5 | 0 | 2,130.7 | 2,496.4 |
| Pressure A | 8 | 4,225.0 | 4 | 5,203.7 | 5,332.6 |
| Pressure B | 6 | 1,642.5 | 0 | 2,644.4 | 2,716.9 |

The second original pressure control exhausted preparation before
the hulls were ready. It still delivered the full workload. Keep its
23.767 ms first turn. Only the same-build controls set pair noise.

### First use and transfer

Cells below show A → B medians in µs. Parentheses give the number
of pairs lower / higher beyond the absolute difference between the
two same-build controls, with a minimum threshold of one raw unit.
Use each run's own subtotal before taking the median.

| Cost | Small | Pressure |
|---|---:|---:|
| Admission | 348.6 → 385.6 (1/4) | 375.4 → 447.9 (0/1) |
| Guest pool enable | 16 → 4 (5/0) | 16 → 4 (5/0) |
| Guest selection after enable | 94 → 106 (0/2) | 104 → 110 (1/4) |
| Guest route search | 66 → 54 (5/0) | 70 → 55 (5/0) |
| All guest preparation on turn 1 | 179 → 160 (3/0) | 189 → 169 (5/0) |
| First draw including all planning and publication | 681.4 → 589.0 (2/0) | 823.9 → 729.0 (5/0) |
| Admission plus first draw | 1,016.9 → 1,024.2 (1/0) | 1,218.5 → 1,197.0 (1/1) |
| First complete turn | 1,679.8 → 1,508.8 (3/1) | 1,961.0 → 2,055.9 (3/1) |
| Terrain and population overlap, 43–44 | 315.4 → 254.9 (4/0) | 535.4 → 547.6 (2/2) |
| Translation, 70–71 | 87.9 → 103.9 (0/4) | 464.1 → 452.4 (1/1) |
| Wake after the floor edit, 100 | 291.4 → 209.1 (1/1) | 284.7 → 221.0 (0/0) |
| All live turns, mean per turn | 717.87 → 669.37 (0/0) | 784.29 → 770.78 (2/0) |
| Empty turn | 17.61 → 17.79 (1/0) | 17.65 → 17.70 (1/1) |
| World disposal | 6,584.7 → 6,207.4 (2/0) | 6,119.9 → 6,663.2 (0/5) |

The pressure first draw improved in all five pairs beyond 22.2 µs
of noise. Admission plus the first draw cleared 118.3 µs of noise
once in each direction. One B opening cost 841.6 µs followed by
672.0 µs. Even perfect redistribution would leave 13.6 µs over the
combined 1,500 µs. Keep both individual limits. The pressure disposal
regression cleared 126.7 µs of noise in every pair.

### All redesigned preparation misses

Use the independent elapsed intervals. The internal receipt captures
only part of the overhead. On pressure it detected four of six late
draws. The paired run number below follows chronological order on B.

| Load | Run | Turns | Draw µs | Main contributor µs |
|---|---:|---|---:|---|
| Small | 1 | 100 | 1,212.8 | Resident planning 1,120 |
| Small | 3 | 45–46 | 1,578.8 | Guest preparation 1,513 |
| Pressure | 1 | 2 | 1,106.8 | Resident planning 992 |
| Pressure | 2 | 1 | 795.3 | All planning 542 and publication 253.3 |
| Pressure | 2 | 43–44 | 1,642.5 | Publication 1,401.5 |
| Pressure | 2 | 70–71 | 935.9 | Publication 874.9 |
| Pressure | 3 | Admission | 841.6 | Full opening, internal receipt 643 |
| Pressure | 5 | 1 | 791.7 | All planning 531 and publication 260.7 |

## Completion after the last answer

Godot 4.7.2 runs navigation, [flushes deferred messages and steps
both physics servers](https://github.com/godotengine/godot/blob/4.7.2-stable/main/main.cpp#L4649-L4677).
One deferred observer from the first avoidance answer timestamps that
flush. Check that the last actual answer finished before the marker
and that the marker belongs to this physics turn. End at the first
subsequent process or physics signal and charge the rest of inspection
to the same turn. On a consecutive turn the first closing boundary
is also the next opening boundary.

[Stock Jolt advances each active space](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/jolt_physics_server_3d.cpp#L1509-L1519).
Its [preparation](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_space_3d.cpp#L60-L77)
processes pending objects and active bodies, including
[kinematic movement](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/objects/jolt_body_3d.cpp#L1034-L1058).
B removes unselected proxies from the space before this work. The
new marker includes its own read, the rest of the flush, both servers,
scheduling and return to the scene. The next physics signal can also
include synchronization at the start of the following turn.

Per run, 114 turns had an answer. Of these, 24 ended at the next
physics signal, 69 at a process signal and 21 in the edited-floor
sequence. The other six turns had no answer. Count all six in full
without inventing a marker. Each paired side has 570 answered turns
and 30 unsplit turns. Values are medians of per-run means.

| Interval in µs unless specified | Small A → B | Pressure A → B |
|---|---:|---:|
| Scene deferred callback to last answer | 79.26 → 77.51 | 91.52 → 97.74 |
| Last answer to marker | 2.89 → 2.93 | 2.88 → 2.79 |
| Marker to signal | 156.30 → 138.64 | 153.87 → 155.36 |
| Of which, marker read | 20.44 → 16.85 | 23.15 → 19.29 |
| Marker to next physics signal | 142.05 → 137.08 | 151.27 → 158.63 |
| Marker to process signal | 132.96 → 137.49 | 150.57 → 153.52 |
| Marker to signal after floor edit | 143.18 → 124.12 | 141.28 → 133.49 |
| Caller cycles from marker | 230,356 → 230,271 | 266,890 → 246,344 |
| Pool cycles from marker | 1,306,353 → 1,240,330 | 1,319,466 → 1,357,116 |
| All completion, including suspension | 236.70 → 215.18 | 240.87 → 245.33 |
| Suspended completion alone | 120.73 → 120.00 | 110.85 → 133.28 |

The marker-to-signal time cleared control variation in one favorable
pair per workload, with one adverse pair on small. Its control
differences were 27.79 and 39.41 µs respectively. Reducing the
number of registered actors did not prove a faster return to the scene.

### The same small turn 25

The first pair shows the only complete miss in B. Both versions
had a second physics turn in the same draw. No intervening draw or
presentation cost is needed to reproduce this interval in the records.

| Measurement | A | B |
|---|---:|---:|
| Through last answer from deferred callback | 106.0 µs | 82.5 µs |
| Answer to flush marker | 5.8 µs | 5.6 µs |
| Marker to physics signal | 137.0 µs | 3,507.0 µs |
| Included marker read | 6.8 µs | 16.0 µs |
| Caller cycles from marker | 285,983 | 283,398 |
| Worker cycles from marker | 684,861 | 1,986,050 |
| Caller context switches from marker | 2 | 5 |
| Complete engine interval | 248.8 µs | 3,595.1 µs |
| Whole turn through signal | 828.9 µs | 4,024.4 µs |
| Whole turn through inspection | 907.5 µs | 4,109.1 µs |

The marker read ended **3,491.0 µs before the signal**. Preparation
on B took only 40.9 µs. Even a screen removing that entire charge and
all completion through the marker leaves 3,895.4 µs before inspection.
No such deduction counts toward acceptance.

Caller cycles were similar, workers did more work and the caller
changed processor. Worker counters include concurrent jobs. The
clock samples bracket thread counter collection, so cycle endpoints
can differ from wall endpoints by the read duration. Both Windows
thread-time deltas read zero for this short interval. Neither thread
cycles nor a context switch measures the duration of a wait. These
observations cannot apportion the delay between Jolt, other engine
work and the operating system.

### CPU, allocations and lifetime

Figures are medians except the last three rows, which are maxima
over the five processes on each side. The opening includes fixture,
actor preparation, independent batches and full model setup. Count
catalogue binding once inside setup. The subtotal adds all 120 live
turns and disposal. It excludes the separate idle control and gaps
between measured windows. No GPU work was tested.

| Measure | Small A → B | Pressure A → B |
|---|---:|---:|
| Caller cycles per live turn | 1,525,893 → 1,463,562 | 1,738,229 → 1,670,126 |
| Worker cycles per live turn | 1,804,411 → 1,706,699 | 1,924,946 → 1,894,618 |
| Caller CPU over 96 main turns, ms | 62.500 → 46.875 | 78.125 → 78.125 |
| Pool CPU over 96 main turns, ms | 62.500 → 93.750 | 78.125 → 0 |
| Opening, live turns and disposal, ms | 357.2151 → 347.6037 | 368.5305 → 367.1385 |
| Actor preparation, net bytes | 109,576 → 101,536 | 109,576 → 101,536 |
| Actor preparation, net objects | 26 → 25 | 26 → 25 |
| Admission with model setup plus live turns, net bytes | 300,604 → 292,476 | 1,120,412 → 1,111,084 |
| Sum of positive live byte changes | 301,008 → 300,920 | 390,548 → 389,308 |
| Sum of positive live object changes | 11 → 11 | 11 → 11 |
| Engine bytes before live work | 676,631,860 → 676,599,584 | 677,446,188 → 677,413,864 |
| Engine peak bytes | 733,458,663 → 733,458,811 | 733,458,859 → 733,459,007 |
| Process peak private bytes | 820,154,368 → 826,372,096 | 825,942,016 → 829,145,088 |
| Process peak working set bytes | 837,943,296 → 837,869,568 | 838,115,328 → 837,742,592 |

The time counters advanced in coarse increments. In particular,
the zero pool median coexists with measured worker cycles. Byte and
object deltas miss allocation and release within one interval. The
physical counts supply a separate allocation check. The smaller
opening footprint gave no peak memory win. The measured subtotal
cleared control variation in one small pair and no pressure pair.

## Decision for the next implementation

Stop this comparison at [M2 step 1](RUNTIME_IMPLEMENTATION_PLAN.md#m2-build-order).
No more pool size or collision shape variants for this result.

1. Keep separate selection records and physical resources as a local
   candidate. Measure reservation, binding and release together. Any
   successor must pay for its setup, cut actual work on the overlap
   draw and preserve direct contact and availability on both signals.
   Publication alone exceeded 750 µs on two pressure draws, so
   earlier selection would still leave both over budget.
2. Keep completion at the next real signal, with caller and worker
   counters. A new performance proposal must first explain how it can
   change work or blocking **after** the marker in a consecutive turn.
   Actor registration counts alone do not predict this interval. Do
   not change global avoidance or Jolt settings to fit these samples.
3. Before comparing nearby performance again, establish an ordered
   reference for guest replacement. Preserve per-identity submitted
   and returned velocities on each turn around 32–39 and the next
   movement they feed. Check the original interaction under natural
   and recorded service. Any new gameplay response requires a separate
   decision. Controls must first agree with each other.

Both original routes, physical acceptance, the full workload and
the [last-attempt conditions](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
remain open. This isolated result makes no frame-rate claim.

## Reproduce the checks

From `TerraForest`, the [offline reader](../tools/analyze_world_resources.py)
and its [synthetic tests](../tools/test_analyze_world_resources.py) use
the Python standard library. Synthetic tests need no game or private data.
The replay requires the local [retained evidence](DEVELOPMENT_RETENTION.md).
Exit success means the recorded result reproduced, including the
rejected nearby comparison. Add `--details` for charges, pairs,
intervals, operation counts, every miss and matched late turns.
Raw wall intervals and thread times use 100 ns units. Native planning
and registration counters start in whole microseconds.

```powershell
py -3 -B -m unittest discover -s tools -p test_analyze_world_resources.py
py -3 -B tools/analyze_world_resources.py --small 20261220T174529803729Z 20261220T174600385724Z 20261220T180450762483Z 20261220T181110532845Z --pressure 20261220T174357009644Z 20261220T174505530586Z 20261220T180336781266Z 20261220T180849904570Z --nearby-failure 20261220T180533366976Z
```

The previous inputs are pinned by the [first-use reader](../tools/analyze_first_turn.py).
The local instrumented game revision has input digest
`c3634f0a203f81ccfb786c333e09d21b18aa75b0fe3ffa954c1d8345fc84ada6`.
The stock engine and installed extension list were verified after the
checks. The actor and navigator libraries are isolated project builds.
No game sources, binaries or captured worlds accompany this report.

The following is the local reproduction order for the recorded
revision. Each launcher stops the affected series on changed work or
lost isolation. The nearby command stopped during its second control.
The independent standard series have matching A/A/B/B checks.

```powershell
py -3 -B tools/run_world_publication.py --resources proof pressure
py -3 -B tools/run_world_publication.py --resources deep pressure
py -3 -B tools/run_world_publication.py --resources deep small
py -3 -B tools/run_world_publication.py --resources deep small --nearby
py -3 -B tools/run_world_publication.py --resources pairs pressure
py -3 -B tools/run_world_publication.py --resources pairs small
```

Keep the earlier failed growth probe. It expected a hit on the first
signal before the kinematic step. The revised probe keeps both results
and requires the same immediate and subsequent masks. The first
two-reference sequence then lost isolation when another game started.
Keep both records outside the comparison. The corrected launcher
routes resource checks through the existing draw archive path.
The frozen revision used an exclusive slot and verified the process
watch for every accepted run. No timing pair was replaced.
