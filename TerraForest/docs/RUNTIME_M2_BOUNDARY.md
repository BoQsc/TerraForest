<!-- SPDX-License-Identifier: CC0-1.0 -->

# M2 first step · One world turn and its full cost

## Decision on 20 December 2026

**Follow-up.** The [revised world owner and collision pass](RUNTIME_M2_PUBLICATION.md)
resolved the empty host cycle regression. The complete deadline remains
open. The measurements below describe the first implementation.

**Ownership works in the tested world. The change stays off.** The
same injected second request produced two population updates on the
reference and one on the guarded scene. A 30 Hz authority-only host
also went from two deliveries to one. This reproduces a hazard at the
API boundary. It does not show two requests occur in an ordinary game.

Both sides of the five pairs met 3 ms on all 480 scene steps per side.
The guarded peak was **2,688.9 µs**, leaving **311.1 µs** at tick 80
of pair four. The reference peak was 2,303.0 µs. Extra empty-host
callbacks fell to zero compared with the
[earlier design](RUNTIME_M2_SHARED_STEP.md). The guarded clock still
used more CPU cycles than the reference on the empty world in all five
pairs. The mixed world is noisy. Keep the host trial local and disabled.
The [standalone collision check](../tests/world_collision_clock.gd)
and [offline accounting](../tools/analyze_world_boundary.py) stand alone.

**Stop here.** One timing control and one separate inspection control
each spent over 3 ms outside the host. Even an instantaneous host could
not meet those deadlines. The retained routes also have unresolved
world and engine completion costs. Do not advance to the living
population, tune individual characters, change gameplay or use the last
attempt. A return needs an owner with no empty cost regression and a
bounded completion path on the affected workloads. Keep the existing
[entry and stop rules](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt).
M2 remains at one attempt used out of two.

## Plan before changing the host

Start from the [world ownership decision](RUNTIME_DECISIONS.md#completion-cost-belongs-to-the-world)
and the [shared step control](RUNTIME_M2_SHARED_STEP.md). Keep the stock
Steam engine, Jolt, original gameplay, existing manual tools and 30 Hz
authority. Use the existing clock as the only turn gate. Reject a second
request before consuming elapsed time or dispatching domains. A skipped
turn produces nothing. Only a pending consumer needs a completion hook.
Close the prior turn before another one can consume its result. Fail closed
on a stale result or shutdown, and release the clock with its world.

Use a protected, temporary, fixed-input world on AC in Legion Quiet Mode.
Measure from the opening physics signal through the first process signal
or following physics signal. Include the real host, static publication,
scene, deferred work, both servers, handoff, waits, witnesses and probes.
Measure an empty world separately. Count overlapping worker time once.
Follow known placements by batch and stable identity, edit revision and
body lifetime. Verify against complete membership and independent snapshots.
Charge inspection where it runs. Leave unobserved internals in their
enclosing interval. Reconcile all five retained survey residuals separately.

Run two unchanged controls before implementation. Then two same-source
controls and five alternating pairs, with separate deep controls. Compare
completed work, event order, exact state, six stores, static changes and
cadence first. Reject unequal work. Check repeated requests, reader lifetime,
catch-up and idle turns separately from the cost comparison. Primary cost
measures are main-thread cycles per real host turn and elapsed time per
complete step, including the empty case. Report the two-control spread,
individual pairs, resource costs and every deadline miss. No throughput
proxy, replacement of old measurements, scored comparison or route launch.
Keep an inconclusive trial disabled and local. Stop before changing living
populations, physical rules or preparation until this boundary is understood.

## Implementation and proof

- The existing world context checks the engine frame before pruning
  demands, advancing elapsed time or dispatching a turn. In the trial the
  real scene delegates its original domains to the accepted turn. The
  authority and standalone launch paths use the same context. Manual
  tools can still advance more than once in an engine frame. No second
  actor scheduler, custom solver, visual changes or network fields.
- A configured consumer arms a pair of boundary listeners only while
  its result is pending. The first matching boundary removes both.
  The next host also closes a previous pending turn if signal order
  puts it first. Only the matching consumer's success permits publication.
  A stale result latches a failure. Shutdown during authority, before
  completion or inside a reader cannot publish the canceled turn.
- The empty case attached **zero** listeners and issued 16 due updates
  in 32 turns. Reentry, invalid deltas, bypass, pause, release, ownership
  transfer and a real test job were checked outside cost measurement.
  Six consecutive turns at 120 Hz exercised two next-physics completions
  with the driver registered first. The job owner joined its own work.
  Its cost is separate from the measured scene, which has no extra
  completion consumer. A full dedicated session and all real readers
  still need integration evidence.
- The in-memory world uses the actual scene update on a scripted floor
  with a player, pursuing resident, settlement actor, replaceable package
  actor, physical pickup, and an 850 kg body with the vehicle client's
  rate demand and exit guard. It reuses the separated lanes, 12 service
  units, edit delay and support loss from the
  [previous fixture](RUNTIME_M2_SHARED_STEP.md#what-ran). No driven
  car, streaming, writable world, save transaction, network or GPU pass.
  The nearby replacement case at tick 36 remains open.
- In every accepted run the 96 steps produced 35 authority deliveries,
  93 population updates, 518 readiness calls and 37 route units. No
  dropped authority ticks. All 24 state and event fields per tick, six
  moving subjects and six final stores matched. The requested rate
  was 120 Hz on ticks 20–67. Tick 68 still received the preceding
  draw's 1/120 s delta. Actual elapsed time was 143/120 s. Checking only
  the requested rates would have predicted 36 authority deliveries.
- Two real static batches deliberately reused the same three placement
  IDs. Each can host two compounds and build one per tick. The fixed
  watch list records batch, placement, edit revision and proxy generation
  at command and completion boundaries. A move, removal, return, two
  edits in tick 40 and focus evictions produced **38 change records**
  in 636 identity reads. Ten queries, 10 selection node visits,
  12 builds, eight evictions, six shape builds and 30 reuses matched.
  The four deep runs independently checked 192 complete memberships
  each, checked support and compared all six stores on every step.
  No raw engine handle is used for cross-process identity. This checks
  the bounded watch set. It cannot infer unobserved changes elsewhere
  in a streamed world.

## Full cost on stock Steam

Godot 4.7.2, bundled Jolt, fixed 60 Hz draw schedule, seed 1703, AC in
Legion Quiet Mode, exclusive protected headless runs. No scored routes.
The first physics signal starts the 10 MHz clock. The observer reaches
the first process signal 71 times and the following physics signal
25 times. During catch-up one step's closing counter is exactly the
next step's start. The log reserves 128 rows of 27 integers before
measurement. Tick witnesses also have reserved slots. Hashing, final
storage comparison and report formatting run after the scene. The
inspection runs include their snapshots in their own charge.

Average microseconds over the 480 paired steps per side follow.
The ten rows partition elapsed time. The span after the deferred
marker includes all later scene work, servers, waits and handoff
through the next engine signal. Stock Godot exposes no individual
server return or job join here. Do not label this whole span as solver
time. Add no overlapping CPU, job or worker time to the wall interval.

| Elapsed phase | Reference | Guard |
| --- | ---: | ---: |
| Entry sample | 5.604 | 5.335 |
| Before host | 8.669 | 9.712 |
| Host turn | 192.691 | 224.210 |
| Host to model group | 123.062 | 139.326 |
| Static model group | 7.468 | 8.475 |
| Through last marker | 1.442 | 1.477 |
| To deferred marker | 11.877 | 12.938 |
| Deferred to engine signal | 181.947 | 191.904 |
| Witnesses | 30.087 | 34.581 |
| Close sample | 13.652 | 15.244 |

<details>
<summary>All 18 runs, resource costs and deadline misses</summary>

### Individual runs

All values in µs. A is the ordinary branch, B the guarded branch.
The first two controls precede the host edit. C1 and C2 are the same
source as the pairs with the experiment off. Signal peak includes all
work to the first observable engine boundary. Charged peak includes
inspection and the close sample. Each 96-step series has p99 equal to
its maximum under nearest rank. Margin is 3,000 minus the charged peak.
All 32 empty steps per run met the deadline.

| Run | Scene mean | p95 | Signal peak | Charged peak | Margin | Late ticks | Empty mean |
| --- | ---: | ---: | ---: | ---: | ---: | --- | ---: |
| Before 1 | 655.1 | 1076.7 | 1962.0 | 2051.6 | 948.4 | — | 18.51 |
| Before 2 | 766.3 | 2093.2 | 3502.7 | 3591.9 | -591.9 | 74 | 17.48 |
| C1 | 622.7 | 1121.6 | 1890.6 | 1949.1 | 1050.9 | — | 18.52 |
| C2 | 790.3 | 1876.4 | 3293.4 | 4286.8 | -1286.8 | 43, 44, 67 | 18.75 |
| Pair 1 A | 546.4 | 740.1 | 1680.5 | 2303.0 | 697.0 | — | 18.26 |
| Pair 1 B | 608.3 | 1085.8 | 2182.9 | 2237.2 | 762.8 | — | 19.12 |
| Pair 2 B | 735.5 | 1326.7 | 2531.7 | 2597.8 | 402.2 | — | 19.43 |
| Pair 2 A | 527.4 | 746.1 | 1837.4 | 1900.5 | 1099.5 | — | 18.29 |
| Pair 3 A | 581.7 | 854.4 | 2147.5 | 2213.9 | 786.1 | — | 18.51 |
| Pair 3 B | 645.0 | 1068.6 | 2330.0 | 2373.0 | 627.0 | — | 19.25 |
| Pair 4 B | 666.4 | 1428.4 | 2638.7 | 2688.9 | 311.1 | — | 19.08 |
| Pair 4 A | 655.5 | 1454.4 | 1910.0 | 1969.2 | 1030.8 | — | 46.48 |
| Pair 5 A | 571.4 | 975.2 | 1895.5 | 1955.7 | 1044.3 | — | 18.56 |
| Pair 5 B | 560.8 | 783.6 | 1826.7 | 1876.7 | 1123.3 | — | 19.24 |
| Deep A1 | 692.9 | 1138.6 | 4123.3 | 4239.4 | -1239.4 | 11 | 18.70 |
| Deep A2 | 611.1 | 1110.7 | 1850.5 | 1922.6 | 1077.4 | — | 21.60 |
| Deep B1 | 632.5 | 1013.5 | 2126.5 | 2185.2 | 814.8 | — | 21.32 |
| Deep B2 | 599.4 | 941.5 | 1915.0 | 2033.1 | 966.9 | — | 19.16 |

Paired medians of per-run means follow. Noise is the greater of one
counter unit and the absolute C1–C2 difference. Positive savings favour
the guard. The last column counts improvements and regressions beyond
noise. Every empty host cycle comparison regressed, even the smallest
increase of 312.1 cycles. The median empty host bracket rose from
3.178 to 3.678 µs. Do not infer the much larger mixed-scene differences
come from the guard alone.

| Per turn | A | B | Noise | A minus B in pair order | Better / worse |
| --- | ---: | ---: | ---: | --- | ---: |
| scene host cycles | 456015.2 | 525926.5 | 138381.7 | -43434.7 / -187984.9 / -32009.3 / -22744.8 / -11193.2 | 0 / 1 |
| scene complete µs | 571.431 | 644.985 | 167.590 | -61.882 / -208.067 / -63.259 / -10.917 / 10.610 | 0 / 1 |
| empty host cycles | 7115.0 | 8363.9 | 96.7 | -1503.6 / -1525.0 / -1248.9 / -312.1 / -1280.4 | 0 / 5 |
| empty complete µs | 18.512 | 19.238 | 0.231 | -0.859 / -1.134 / -0.741 / 27.400 / -0.675 | 1 / 4 |

The cold first turn had a median 1,915.9 / 1,998.3 µs. Subsequent
steps averaged 556.86 / 627.17 µs at the median run. The empty
reference in pair four includes an 893.6 µs outlier. Retain it.

| Resource for 96 scene steps | A | B |
| --- | ---: | ---: |
| Median elapsed ms | 54.8574 | 61.9186 |
| Median main / sampled pool million cycles | 116.54 / 165.57 | 131.53 / 165.96 |
| Median main / sampled pool CPU ms | 46.875 / 31.250 | 62.500 / 15.625 |
| Median main thread switches | 269 | 281 |
| Median sum of positive byte / object changes | 358348 / 36 | 357196 / 36 |
| Median net bytes / objects over sampled intervals | 275540 / 35 | 274388 / 35 |
| Peak engine / resident / private MiB | 696.47 / 794.44 / 778.29 | 696.47 / 794.86 / 783.40 |
| Median resident MiB after scene / after teardown | 790.73 / 729.04 | 790.72 / 729.02 |

The meter sampled the main thread and 12 pool threads. Windows CPU
time is coarse. Pool activity overlaps the main thread and may include
other engine work. Positive deltas and live objects are pressure
indicators. Transient allocations released between samples are invisible.
The meter still returns counter arrays. No exact allocator counts,
individual wait causes, GPU timing or preparation budget proof.

### Every miss

All five misses were on controls. The following columns partition their
charged totals. The columns from host exit to the next signal include callbacks
and the whole remaining engine interval. The longest consecutive miss sequence was
two, on C2. Never remove an observer retrospectively to pass a step.

| Run and tick | Before host | Host | To deferred marker | Through signal | Inspection and close | Total µs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Before 2 · 74 | 10.1 | 2818.4 | 401.3 | 272.9 | 89.2 | 3591.9 |
| C2 · 43 | 11.2 | 885.1 | 146.3 | 2250.8 | 97.5 | 3390.9 |
| C2 · 44 | 17.0 | 778.7 | 358.2 | 1686.4 | 1446.5 | 4286.8 |
| C2 · 67 | 10.2 | 177.5 | 2419.4 | 296.6 | 102.7 | 3006.4 |
| Deep A1 · 11 | 10.8 | 163.9 | 161.1 | 3787.5 | 116.1 | 4239.4 |

C2 tick 44 spent **3,508.1 µs outside the host**, including
1,295.2 µs inspecting the completed state. Tick 67 spent 2,100.6 µs
between the host and the model group. Deep A1 tick 11 spent **4,075.5 µs
outside the host**, with 3,787.5 µs between the deferred marker and the
next signal, before inspection. The guarded scene's worst outside-host
charge was 2,184.1 µs. The controls disagree enough to block a stable
cost bound. There is no evidence that one specific solver or job caused
these spikes.

</details>

### Reconciliation of the five saved survey ticks

Use the [original survey convention](RUNTIME_DECISIONS.md#evidence-for-this-decision).
Here the actor column covers the resident host and body callbacks.
It differs from the broader scene entry bracket above. All times are µs.
Model collision, probes and other callbacks make up the residual even
if actor work and completion were free. The snapshot is inside probes.

| Route and tick | Whole | Actors | Scene + server | Models | Probes (snapshot) | Other callbacks | Residual | Builds / evictions |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Settlement 2319 | 8637 | 4757 | 840 | 633 | 1805 (1507) | 602 | 3040 | 51 / 0 |
| Settlement 2343 | 10469 | 6425 | 967 | 53 | 2261 (1847) | 763 | 3077 | 0 / 0 |
| Apartments 2327 | 6824 | 2149 | 847 | 1506 | 1569 (1266) | 753 | 3828 | 33 / 65 |
| Apartments 3705 | 8050 | 4334 | 668 | 23 | 1593 (1302) | 1432 | 3048 | 0 / 0 |
| Apartments 3819 | 9260 | 4872 | 800 | 45 | 2756 (2362) | 787 | 3588 | 0 / 0 |

The two rows with builds each issued 135 selection queries. The other
three issued zero. The bounded check shows how to follow known identities.
It supplies no cost credit to either route. The old survey completion
alone also exceeded 3 ms at Settlement 1990, 2170 and 2360, and Apartments
2530. Keep all four intervals, including Settlement 2360's 445 µs of
scene work and 3,014 µs of server and handoff time.

## Reproduction and retained evidence

From `TerraForest/` on a configured checkout, the independent collision
check requires stock Godot and the existing structures extension. Its
two committed-library checks and two local-library checks produced the
same ordered records. Only the single doorway fixture and library were
needed in the temporary compatibility check. That directory was removed.

```powershell
py -3 -B tools/run_godot_check.py world_collision_clock --headless --require "COLLISION_CLOCK passed=true steps=96 reads=636" -- --lab-exclusive-runtime --lab-runtime-watch
py -3 -B tools/test_analyze_world_boundary.py
```

Local only, the disabled host needs the uncommitted fixture, fixed
meter and existing spacing replay support. The launcher selects
`--temporary --tf-owned-step` for the guarded case. The earlier
shared-step and clock-roster switches remain off. Use the existing
meter build. Do not mix receipts across revisions or use these
commands for a scored comparison.

```powershell
py -3 -B tools/run_world_boundary.py controls
py -3 -B tools/run_world_boundary.py deep
py -3 -B tools/run_world_boundary.py pairs
```

Read the saved measurements without launching Godot. This requires
local archived receipts. The last receipt in each series lists its
predecessors. Add `--details` for every individual cost summary.

```powershell
py -3 -B tools/analyze_world_boundary.py --survey --controls 20261220T120640089244Z --pairs 20261220T121149691737Z --deep 20261220T120831165686Z
py -3 -B tools/analyze_world_boundary.py --collision 20261220T121253538468Z 20261220T121302337570Z 20261220T121310732437Z 20261220T121324313757Z
```

Retain the local sources and receipts under
`reports/retained_artifacts/world-boundary-20261220.archive.json`.
The first overlapping launch `20261220T115811519367Z` was disqualified
and the host smoke check `20261220T120726896636Z` is separate from all
pairs. The original standalone setup used draw boundaries. Its replacement
counts physics ticks, including catch-up. No power, driver, solver,
production content or scored-route setting was changed.
