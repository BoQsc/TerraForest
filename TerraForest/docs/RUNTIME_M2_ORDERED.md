<!-- SPDX-License-Identifier: CC0-1.0 -->

# M2 · Ordered avoidance and consecutive physics turns

## Result

**The recorded turn-36 divergence has a reproducible fix in the isolated
world. The turn-25 engine delay remains unbounded.** The new guest uses
the answer computed on 35. A single reversal of update order recreates
the entire earlier failure. Stable map order preserves the original
result. An independent variable remains on longer routes. A planning
deadline can still change the turn when a path becomes available.

The ordered map shortened work through the last avoidance callback in
all ten paired runs. The following interval did not reliably improve.
Neither side repeated the earlier 3.507 ms delay on 25. Two of 1,200
ordered turns exceeded 3 ms, both on first use, and six of 960 draws
exceeded 750 µs. Keep the candidate local and disabled. No normal
gameplay change, engine fork, power change or final attempt.

## Decision and stop rule set before implementation

Start from the [disabled resource owner](RUNTIME_M2_RESOURCES.md).
Keep the actual game, independent physics membership, stock Steam
Godot 4.7.2, stock Jolt, AC, Legion Quiet Mode, worker count and
default physics and gameplay settings. No full-route attempt.

* Preserve the four new unchanged controls. Test one owner for
  nearby movement. Give one world map one ordered stock avoidance
  update. Select that map's policy during synchronous construction
  in this private headless process only. Keep the process setting
  unchanged outside creation. No detached shapes or alternate solver.
  Keep both agents, existing routes, layers, priorities, contact rules
  and due turns. No synthetic steering, guessed velocity or extra step.
* Trace per-population identity, handles, submitted, returned and
  consumed velocity, position and release around turns 32–39. Require
  the original nearby reference on recorded service. Exercise the
  same commands without the service override and also the original
  long orders. Check actual service independently of matching motion.
  Reject stale owners. Never replace the reference with the failure.
* In a separate correctness control only, change the order for the
  two agents on turn 35, then restore it. Compare the entire movement,
  velocity, storage and edited-floor hashes with both saved references.
  Check the first differing field instead of relying on callback order.
* On consecutive turns, use a passive marker on the existing vehicle
  at the next Jolt query flush. Require the actual server tick and
  original signal. Include the marker, worker pool, complete scene,
  setup and disposal. No sleeping change, added physics body or step.
  The ordered map removes the preceding parallel navigation group
  from the worker pool used by Jolt. Measure the effect through the
  next signal, including any shift from navigation to the server.
  A faster early callback or one quiet turn 25 cannot qualify the fix.
* Use two controls per condition. Pin a working measurement revision
  before the independent standard A/A/B/B checks and one A/A plus
  five alternating pairs per load. Stop the affected comparison on
  isolation loss, service or output mismatch. Preserve every failed
  check. No repeat to improve timings. A changed input, unresolved
  cost, regression or any late draw or turn blocks promotion.
  Keep the 750 µs, 3 ms and [original return conditions](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt).

## What the two boundaries mean

Stock Steam Godot 4.7.2, stock Jolt, 12 workers, headless, exclusive
protected runs on AC in Legion Quiet Mode. The shared scene still
delivers 96 main turns, 24 edited-floor turns and the independent 32
empty checks. A and B both use the same local resource owner. Neither
uses the detached registration experiment. B gives the world's own
avoidance map a stable sequence. It performs the same neighbor search,
response, movement, storage and contact work.

Godot [reads the policy when building a map](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/navigation_3d/nav_map_3d.cpp#L787-L791).
In the isolated process only, B checks that there are no maps yet and
the default is threaded. It selects serial avoidance for the synchronous
creation of that one map and restores the in-process setting immediately.
There is no yield or saved project change. This technique depends on
exclusive creation and stable membership. It is unsafe to assume that
another world can never construct a map concurrently in normal play.
Admission pays the cost even if no optional helper fits.

In [stock avoidance](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/navigation_3d/nav_map_3d.cpp#L550-L577)
each update reads [another agent's position and velocity](https://github.com/godotengine/godot/blob/4.7.2-stable/thirdparty/rvo2/rvo2_2d/Agent2d.cpp#L267-L272)
and [writes the agent's new state](https://github.com/godotengine/godot/blob/4.7.2-stable/thirdparty/rvo2/rvo2_2d/Agent2d.cpp#L397-L401).
The parallel group does not impose a stable order between those updates.
Callback dispatch order alone cannot identify the order of the computations.
The serial branch also removes a high-priority group and its wait immediately
before physics. [Jolt submits work to the same worker pool](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.cpp#L92-L103).
The group already joins before the callbacks. Any effect on later scheduling
has to appear in the measured interval after them.

### Nearby replacement

Deep checks capture two rows per turn, tagged by pool, persistent actor
ID, store generation, binding, movement frame and callback frame. The
native sample records the velocity actually consumed. At the return signal
we compare the exact float32 bits of intent, answer, consumption, origin,
stored result and navigation position. The reader independently reproduces
the original digest from all 240 signal vectors. A suspended agent cannot
consume or return an old answer. The first pilot sampled the main path too
early and is excluded from all evidence below.

The previous [failed control](RUNTIME_M2_RESOURCES.md#work-and-determinism)
is retained as a negative example. The guest leaves on 32 and 33. Its
replacement enters on 34 with a new handle. The settlement agent now
precedes it. In one correctness process only, the harness removes and
immediately rejoins the settlement agent after 34, then does the same for
the guest after 35. This uses [pause and rejoin](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/navigation_3d/nav_agent_3d.cpp#L365-L380)
with the stock [map list](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/navigation_3d/nav_map_3d.cpp#L280-L305).
No simulation turn is paused. Only turn 35 reverses. This establishes
that order alone is sufficient to recreate the failure. There was no
per-agent worker history in the earlier capture.

| Guest, horizontal (x, z) | Original order | Reversed on 35 |
|---|---:|---:|
| Intent on 35, m/s | (2.5, 0) | (2.5, 0) |
| Answer on 35, used on 36, m/s | (2.24250746, −0.11884278) | (2.23589873, −0.12248152) |
| Stored on 35, m | (12, 11) | (12, 11) |
| Stored on 36, m | (12.01868725, 10.99901009) | (12.01863289, 10.99897957) |

* Only the guest answer changes on 35. Only its applied velocity and the
  two readings of its new position change on 36. Both sides still request
  (−2.5, 0) on 36. The settlement rows agree throughout. The reversed
  process reproduces the saved failure in **every** main hash, all six
  stores, movement, velocity digest, deep snapshot and both edited-floor
  hashes. The historical difference starts at 36 and persists through 96.
* Both ordinary controls and both ordered processes on recorded short
  service reproduce the original success. All 240 rows agree in each.
  Each run has 167 consumptions of the immediately previous answer,
  46 turns without a route to follow, 14 parked observations, seven new
  bindings and six coverage holds across the two pools.
* The first live harness failed a separate single-edge test after gameplay.
  Its receipt stays rejected. The corrected harness supplies fixed grants
  only to those standalone probes. During live gameplay no route receives
  a replay grant. The 750 µs cooperative clock remains active. All four
  live short cases match the same actor rows, velocity digest and snapshot.
  One control performed 1 then 12 resident units instead of 12 then 1,
  recorded 517 readiness calls instead of 518 and had a different edit digest.
  It also exhausted opening time before preparing shapes.
* On the original longer orders, all four processes completed 47, 69 and
  103 route units in the three pools. In one reference the guest received
  **12, 4, 2** units on 34–36. In the other three it received **12, 6, 0**.
  In the 12, 4, 2 case the route was still pending at 35. The actor settled
  vertically and submitted zero. The other three had a route, submitted
  (2.5, 0) and agreed on every actor row. The two ordered processes still
  had different per-turn service elsewhere. Both live comparisons stop
  before timing. A matching total cannot establish matching availability.

### Consecutive physics turns

Retain the original marker queued by the last avoidance callback. On
turns **21, 23, 25, 27 and 29** a passive integration callback on the
existing awake car samples the following [Jolt query flush](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/objects/jolt_body_3d.cpp#L1007-L1027)
before the vehicle's normal state sync. A and B both use it. It makes no
state writes and adds no body, custom integrator, wake request or step.
Require the very next physics frame and the same draw. Keep both reads
inside their intervals.

1. From the navigation marker to the vehicle callback, count the remaining
   queue drain, [both physics servers and the iteration boundary](https://github.com/godotengine/godot/blob/4.7.2-stable/main/main.cpp#L4624-L4679),
   including the next 3D sync and queries up to the car.
2. From callback entry to the physics signal, count the query marker
   itself, synchronization still to come and scene entry.
3. Keep the entire turn through inspection, including the original
   callback, setup and disposal in their respective windows. The 19
   other consecutive turns per process keep the original measurement.
   Worker counters cover the whole pool. Caller switches and processor
   changes cannot determine who waited, why or for how long.

The previous small pair spent **137.0 / 3,507.0 µs** from the original
marker to the signal. Full turns were **907.5 / 4,109.1 µs**. That pair
has no marker inside the query flush. It cannot be split retrospectively
or pooled with the new results.

## Timed comparison

Use only the original separate lanes for timing. Before changing the
fixture we checked the previous resource owner twice per load.
Marker-to-signal times on 25 were **81.0 / 135.4 µs** on small and
**95.4 / 108.1 µs** under pressure. These are separate observations
without the vehicle marker. Each load then passed independent A/A/B/B
deep checks on the new revision. A retains the normal map. B selects
ordered avoidance. The two sides have identical instrumentation.

Both actors together occupied 226 selected body-turns in each deep
check. The settlement and guest had 243 and 267 support samples with
13 and 14 corresponding tests. The main sequence used 24 navigation
rays, 18 volume tests and 716 cross-checks. The edited floor used
11 rays and 184 cross-checks. Each main run included 35 authority
ticks, 93 population updates, 518 readiness calls and 37 resident route
units. Pressure reached 179 model bodies with 495 attached parts,
with 373 hits on 1,960 verification rays. Separately, ten downward
rays across two pools of four selected actors found 0 then 8 intended
hits at first selection, 0 then 0 during withdrawal and 8 then 8 on
wake. Both sides matched on each signal.

Each timing series starts with two A controls for variability, then
A/B, B/A, A/B, B/A, A/B. The table shows medians of the five process
values per side, in µs unless specified. For groups of turns the value
is a per-process mean first. Numbers in parentheses count paired
reductions/increases larger than the absolute control difference,
with a floor of one raw counter unit. Compare each row separately.
Medians of components need not add to a median total. All raw pairs
and every missed deadline remain in the offline result.

| Measurement | Small A → B | Pressure A → B |
|---|---:|---:|
| Deferred boundary to last answer, 114 per run | 78.5 → 28.5 (5/0) | 103.2 → 36.5 (5/0) |
| Marker to signal, 114 | 131.2 → 144.0 (2/2) | 166.5 → 156.5 (0/0) |
| Marker to next physics signal, 24 | 140.2 → 153.8 (0/0) | 149.4 → 151.2 (0/1) |
| Marker to vehicle, 5 | 136.5 → 124.4 (1/1) | 123.8 → 137.8 (0/1) |
| Vehicle to signal, 5 | 23.7 → 21.9 (3/0) | 19.5 → 22.2 (0/1) |
| Full turn, those same 5 | 670.1 → 577.4 (3/1) | 732.8 → 819.2 (0/0) |
| Full turn, 120 | 666.3 → 630.4 (1/0) | 831.1 → 684.7 (0/0) |
| Empty turn, 32 | 17.75 → 17.59 (0/1) | 18.51 → 17.49 (0/0) |
| Admission plus first draw | 1,139.0 → 1,241.2 (0/0) | 1,170.8 → 1,432.0 (0/1) |
| World disposal | 5,991.8 → 5,788.2 (0/0) | 6,285.5 → 6,831.0 (1/1) |

The difference between the two controls through the last callback
was 19.9 / 39.6 µs on small / pressure. Individual savings were
72.9, 42.6, 48.6, 25.3, 55.4 µs and 53.8, 58.9, 83.5, 79.5, 62.3 µs.
Do not infer a general speedup from this one consistent reduction.

### Turn 25

| Measurement | Small A → B | Pressure A → B |
|---|---:|---:|
| Through last answer | 104.3 → 23.2 | 46.5 → 26.8 |
| Answer to marker | 2.2 → 1.8 | 2.2 → 1.9 |
| Marker to vehicle | 125.0 → 77.3 (3/2) | 119.7 → 133.3 (2/3) |
| Vehicle to signal | 32.2 → 18.6 (3/0) | 17.3 → 19.2 (0/0) |
| Included vehicle read | 7.0 → 7.0 | 5.4 → 6.8 |
| Marker to signal | 163.0 → 93.9 (3/1) | 140.9 → 152.2 (1/2) |
| Marker to signal caller cycles | 355,828 → 235,816 | 267,656 → 307,546 |
| Marker to signal worker cycles | 1,169,430 → 737,688 | 1,469,769 → 1,237,723 |
| Full engine interval | 264.0 → 119.8 (4/0) | 207.9 → 181.0 (1/0) |
| Whole turn through signal | 707.3 → 487.4 | 671.3 → 612.3 |
| Whole turn through inspection | 784.0 → 528.3 (3/0) | 717.3 → 661.0 (0/1) |

In each of the ten ordered observations on 25, more time elapsed
before the vehicle callback than afterward. The pressure caller used
more cycles before it in four pairs beyond 22,335 cycles of variation.
The control spreads for the full turn were **150.4 / 603.9 µs**.
The largest ordered turn 25 took **2,517.6 µs** under pressure. Its
marker-to-signal portion was just **148.7 µs**. Across the wider set
of vehicle samples, the largest ordered remainder was 755.8 µs on
pressure turn 29. It included 545.9 µs inside the new clock read.
No deduction or replacement sample is used.

The small controls had one opening with no prepared shapes and one
with prepared shapes. Both pressure controls exhausted opening time.
The small comparison had five prepared pairs. The pressure comparison
had one pair without prepared shapes, followed by four prepared pairs.
The reader rejects a pair crossing that boundary. Control spreads are
descriptive, especially for first use. They cannot exclude a material
regression. On pressure, the first pair spent 114.3 → 148.7 µs from
marker to signal on 25 and 739.0 → 2,517.6 µs overall. The other four
had medians of 149.8 → 154.3 µs and 683.5 → 620.7 µs respectively.
Both groups retain the same direction of change after the marker.

### Every deadline still counts

| Load and group | Late turns / total | Peak turn µs | Late draws / total |
|---|---:|---:|---:|
| Small A/A controls | 2 / 240 | 16,574.9 | 3 / 192 |
| Small A | 2 / 600 | 26,617.7 | 2 / 480 |
| Small B | 1 / 600 | 8,004.1 | 2 / 480 |
| Pressure A/A controls | 5 / 240 | 21,725.0 | 7 / 192 |
| Pressure A | 4 / 600 | 14,917.3 | 4 / 480 |
| Pressure B | 1 / 600 | 12,023.7 | 4 / 480 |

The small reference missed on 38 and 62. On 62 the marker-to-process
signal alone took 26,036.1 µs. That was a different boundary from
25. The pressure reference missed on 1, 31, 92 and 13 in chronological
order across pairs. All six ordered preparation misses follow.

| Load | Pair | Turns | Draw µs | Main contributor µs |
|---|---:|---|---:|---|
| Small | 4 | 1 | 1,254.2 | Resident 715 |
| Small | 5 | 1 | 764.1 | Resident 396 |
| Pressure | 1 | Admission | 1,899.2 | Map creation 1,609 |
| Pressure | 1 | 1 | 5,946.4 | Guest 4,772 |
| Pressure | 1 | 70–71 | 2,321.3 | Collision 2,271.3 |
| Pressure | 2 | 1 | 1,255.2 | Resident 549 |

One internal ledger read exactly 750 µs while the enclosing charge
was 764.1 µs. The independent measurement governs. On the late first
turns the small and pressure host windows were 7,237.2 / 8,491.0 µs
with 16 / 18 caller switches. Engine completion took 299.5 / 2,628.6 µs.
Even a diagnostic that removes all preparation and all completion
leaves **6,940.5 / 3,448.7 µs** through inspection. The pressure guest
charge alone includes 4,674 µs outside its activation and search meters.
That residual is not a measurement of one function or wait.

### CPU and memory

Per-process medians. Live covers 120 turns except for the Windows time
counters, which cover the 96 main turns. Lifetime sums measured setup,
admission, independent construction, live turns and disposal once. It
excludes empty controls and gaps between windows.

| Measurement | Small A → B | Pressure A → B |
|---|---:|---:|
| Live ms | 79.951 → 75.648 | 99.731 → 82.169 |
| Lifetime ms | 410.531 → 423.451 | 380.590 → 346.808 |
| Lifetime caller cycles, millions | 838.00 → 810.68 | 861.88 → 832.40 |
| Lifetime worker cycles, millions | 219.08 → 146.90 | 211.52 → 159.44 |
| Caller CPU ms | 46.875 → 46.875 | 62.5 → 62.5 |
| Pool CPU ms | 78.125 → 62.5 | 15.625 → 78.125 |
| Sum of positive live byte changes | 301,088 → 234,340 | 390,628 → 322,728 |
| Sum of positive live object changes | 11 → 11 | 11 → 11 |
| Lifetime net bytes | 3,066,994 → 3,068,102 | 3,091,354 → 3,092,462 |
| Engine peak bytes | 733,572,942 → 733,573,298 | 733,573,362 → 733,573,494 |
| Process peak private bytes | 820,609,024 → 819,429,376 | 825,225,216 → 819,990,528 |
| Peak working set bytes | 837,914,624 → 836,976,640 | 837,541,888 → 837,885,952 |

Thread times advance in coarse increments. Pool CPU variation was
109.375 / 78.125 ms. Cycles cannot be converted into wait duration.
Byte and object deltas miss transient allocations within a window.
Engine peak bytes increased in every pair. On small, the caller used
407,071 → 549,935 cycles after the markers on 43–44. On pressure, pool
cycles on 57 after the marker rose from 813,372 to 1,779,008. Both
increases exceeded the control difference in all five pairs. These
are downstream regressions for the decision, without individual job
attribution. No rendering, GPU pass or frame-rate claim is involved.

## Decision for M2

Keep the recorded replacement fix available locally. Treat availability
and avoidance as different decisions. Once a path is ready the world
must preserve the agent order, generation and one-turn delivery. A
future change to when a long route becomes usable needs a reference
for the exact service calendar. Do not silently drop a movement,
force extra work after the cooperative cutoff or grant an early route.

The engine cost after the navigation marker remains
[unbounded under the stock-engine rules](RUNTIME_SIMULATION_DESIGN.md#physics-server-and-handoff).
The old miss did not recur on 25. Removing one group before physics
cannot guarantee completion of later jobs. A quiet comparison cannot
identify a particular Jolt job or prove a worst case. Keep the 3.507 ms
event in the evidence. Reopen this part only with a supported trace
of work and waits across the actual late interval or a concrete
change to work inside it. No worker tuning or solver replacement.

The independent host blocker is first use. Both ordered misses were
already late **before inspection**, even excluding all preparation
and engine completion in a diagnostic calculation (6,871.5 / 3,310.4 µs).
Account for first-use host work outside the existing meters, including
the guest selection and binding path, before another timing proposal.
Keep admission, both turns of a catch-up draw, floor recovery and
release on the same ledger. A change to collision alone cannot cover
this evidence. Retain the original [last-attempt requirements](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt),
physical acceptance and both original routes. No route attempt spent.

## Reproduce the checks

From `TerraForest`, run the [offline tests](../tools/test_analyze_ordered_map.py)
with the standard library. The [reader](../tools/analyze_ordered_map.py)
also needs the [local retained evidence](DEVELOPMENT_RETENTION.md).
Add `--details` to see the service records, controls, cold and prepared
pairs, operation counts, counter splits, deadlines and matching turns.
Raw wall and thread times are in 100 ns units. Shape and planning
timers originate in whole µs. A successful replay confirms the
measurements including the failures.

```powershell
py -3 -B -m unittest discover -s tools -p test_analyze_ordered_map.py
py -3 -B tools/analyze_ordered_map.py --small 20261220T183131171406Z 20261220T183150551199Z 20261220T185304682063Z 20261220T185837509112Z --pressure 20261220T182953688370Z 20261220T183108382813Z 20261220T185424834253Z 20261220T190238033131Z --nearby 20261220T180533366976Z 20261220T184200252880Z 20261220T184216270238Z 20261220T184535579458Z 20261220T184850471698Z 20261220T184938777924Z 20261220T185049576472Z 20261220T185136125479Z --previous 20261220T181110532845Z
```

Local trial commands below use the original protected launcher. The
first three are the recorded short checks on revision
`129d6580fdcffb4b1dfef4811006ded2957590d02540811df2cdda0adbac0422`.
The remaining checks use
`ac56d3c19faaa69436225bd1601e00e5e32c2883d7482a150a4950e6c1d501db`.
The only changed input groups were the shared fixture and its launcher
to isolate post-game probe grants. The two revisions share the same
engine, native libraries and ordered-map implementation. Run only on
the matching local input set. The launcher stops a comparison when
work differs. Live outcomes are separate correctness observations.
The second live short ordered process exited successfully. Its verified
archive was used to finish an interrupted log retirement and replay
its checks offline without a replacement run.

```powershell
py -3 -B tools/run_world_publication.py --order close survey small
py -3 -B tools/run_world_publication.py --order reverse proof small
py -3 -B tools/run_world_publication.py --order close result small
py -3 -B tools/run_world_publication.py --order live survey small
py -3 -B tools/run_world_publication.py --order live result small
py -3 -B tools/run_world_publication.py --order long survey small
py -3 -B tools/run_world_publication.py --order long result small
py -3 -B tools/run_world_publication.py --order separate deep small
py -3 -B tools/run_world_publication.py --order separate deep pressure
py -3 -B tools/run_world_publication.py --order separate pairs small
py -3 -B tools/run_world_publication.py --order separate pairs pressure
```

The launcher, game changes, build products and captures stay local.
The public checks contain only offline validation and synthetic inputs.
