<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 reopening and physics attribution

16 December 2026 · [Milestones](RUNTIME_MILESTONES.md#m2-simulation) · [Round one](RUNTIME_SIMULATION_STEP.md)

**M2 remains blocked at 1 of 2 attempts.** The maintainer reopened
diagnosis and reserved the last comparison for a complete 3,000 µs
solution. The [survey](#controlled-inputs-and-clocks) stabilized the
game inputs and power policy. Both clock ranges failed. All 3,613
observed steps exceeded budget with the meter running. No qualifying
performance comparison, candidate, promotion or retry.

**Main finding.** Scene completion exceeded 1 ms after the timer
on every roster decrease. This accounts for a recurring location of
cost outside the actor callback. Even giving away all actor work,
boundary probes, model collision callbacks and the whole scene interval
on those decreases leaves **two settlement steps and one apartment
step** over 3 ms. The [architecture decision](#architecture-decision)
keeps the final attempt unused.

**Follow-up.** The [fixed subsystem study](RUNTIME_SIMULATION_FIXED_COSTS.md)
measured the three mechanisms independently of frame throughput.
The [remaining requirements](RUNTIME_SIMULATION_FIXED_COSTS.md#architecture-and-return-gate)
still apply. This page preserves the original measurements and stop.

## Scope before the last attempt

1. Calibrate the meter outside gameplay. Require 20 live physics flushes
   aligned with the engine tick, nonzero job samples, recognition of
   all 20 deliberate sleeps and a working uninterrupted control.
   Correct a broken instrument before using it. No performance inference.
2. Run one observational sweep of the existing settlement and apartment
   routes under one exclusive reservation, with the same revision,
   inputs and local meter. No optimization, no trial switch and no
   treatment. Use Wild Forest read-only, uncapped at 1920 × 1080,
   Forward+ at 1×, six legs, 30 seconds, all steps. Require AC,
   identical power plan, GPU, refresh rate and all hashes before,
   between and after, no other renderer or native build. Check the
   actual route clocks with the existing 1.10 within-run limit. Keep
   every sample. No additional walk for a valid miss. Either route
   can supply independent diagnostic evidence if clocks fail. It
   cannot qualify a comparison.
3. Identify the main sources of excess time on actual ticks. Separate
   collision batches, remaining callbacks, scene completion and the
   server boundary. Check for thread switches and inspect named 3D
   physics jobs. Preserve the full step including observer overhead.
   Do not add concurrent job durations or subtract them from wall time.
   Keep unexplained spans visible and bound any proposed reduction using
   observations from the same step.
4. Either document a single supported architectural correction to the
   whole step with preserved behavior, controlled conditions and a
   falsifiable cost prediction, or stop before spending the last attempt.
   If ready, freeze that correction and the complete [comparison protocol](RUNTIME_MILESTONES.md#how-a-round-ends)
   before starting it. Two fresh controls per condition still apply.
   The survey cannot substitute for them or license further variants.

## Measurement boundaries

The [Godot 4.7.2 scene loop](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/main/scene_tree.cpp#L596-L664)
and [main loop](https://github.com/godotengine/godot/blob/4.7.2-stable/main/main.cpp#L4618-L4697)
place the end of node callbacks before scene work, navigation and
the physics servers. Keep the [round one definition](RUNTIME_SIMULATION_STEP.md#control-commands)
of a complete step. The new intervals are nested inside it.

| Interval | Measurement and limits |
|---|---|
| Model collision | Bracket adjacent processing siblings of the same priority in the structure owner. Count selection queries, visits, body creation, eviction, shape construction and reuse. Totals are deltas since the prior sample. Other publishers can contribute to deltas earlier in the tick. |
| Other callbacks | Subtract measured model groups once from the previous unassigned interval. Leave the remainder visible. |
| After callbacks, scene | From the closing probe to a deferred marker, the physics timer, then a second deferred marker after the timer. Includes scene completion and navigation. |
| Server interval | From the second deferred marker until the next physics or process signal. This includes both physics servers, synchronization and intervening engine work. |
| 3D jobs | [Godot's Jolt job system](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.cpp#L38-L54) aggregates elapsed time by job name. At the [next query flush](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/jolt_physics_server_3d.cpp#L1530-L1545), pair the report with tick minus one, including across draws and within catch-up frames. Jobs may overlap and can include waits. |
| Scheduling | [Windows dispatch counters](https://learn.microsoft.com/en-us/windows/win32/api/winnt/ns-winnt-performance_data) record main-thread context switches, a wait reason bit set and processor samples. A zero delta narrows the diagnosis. A positive delta cannot identify time blocked or a responsible worker. Keep [thread cycles](https://learn.microsoft.com/en-us/windows/win32/api/realtimeapiset/nf-realtimeapiset-querythreadcycletime) separate from elapsed time. |
| Power | Sample AC, Legion Quiet Mode, GPU frequency, power, temperature and [NVML clock reasons](https://docs.nvidia.com/deploy/nvml-api/latest/api/group__nvmlClocksEventReasons.html) once per second. Retain all readings. Use the existing lab interval and report the full range separately. No power, driver, firmware or system timer changes. |

The opt-in Windows debug extension is isolated from the installed game
DLLs under the [storage and retention rules](DEVELOPMENT_RETENTION.md#simulation-attribution-2026-12-16).
The passive profiler accepts a single loopback connection and sends no
debugger commands. The [built-in server profiler](https://github.com/godotengine/godot/blob/4.7.2-stable/servers/debugger/servers_debugger.cpp#L260-L328)
also activates script profiling. Extra cost includes thread sampling,
marker callbacks, collision snapshots, profiler messages and script
instrumentation. The measurements can locate work. They cannot establish
ordinary frame rates, an improvement or the exact overhead-free cost.

## Instrument checks

The [first calibration](../reports/checks/20261215T230313182058Z/run.json)
loaded the meter but could not enable a custom server profiler in an
ordinary headless process. The [second](../reports/checks/20261215T230831470524Z/run.json)
caught all deliberate sleeps but received only 19 of 20 job sets.
Godot omits server data from its final summary. Allow a normal frame
to carry the last measured jobs, then stop and check the exact tick
window. The [corrected check](../reports/checks/20261215T230921770515Z/run.json)
recovered all 20.

A [later calibration](../reports/checks/20261215T231235130687Z/run.json)
timed out before the test started. [Compilation](../reports/project_script_compilation/918c8ebc25884da2a7350594b469308872db5f146107ff493c82353169d08e60/run.json)
located a missing scene reference in the new nested observer. Pass the
scene explicitly and disable breaking on debugger errors in the reader.
The [full calibration](../reports/checks/20261215T231515663673Z/run.json)
then aligned all 20 consecutive steps, 17 job names, up to seven steps
per draw, all 20 waits and 19 of 20 uninterrupted busy samples. The
[preflight](../reports/project_script_compilation/4ca5e55ddc3673544bad7231c4023430bed7302b96a2daef4ac2b99480ae2a13/run.json)
compiled 1,953 of 1,953 scripts without diagnostics. A separate
`tests/terrain_contact_cost.gd` edit caused its inventory check to
fail. The [next preflight](../reports/project_script_compilation/c0ccb36506c32d95a1a6f17549525afa4b296254a03e5174218c810b3a8f3355/run.json)
compiled all 1,953 on the private desktop with stable script inputs.
The game inventory, 2,658 authored inputs, native libraries, engine,
save and lab hashes also matched before and after compilation.

## Technical invalidation before the sweep

The [first settlement capture](../reports/checks/20261215T232326386322Z/run.json)
ran in a private desktop with no other engine or native build detected.
Its runtime inventory agreed at prelaunch. The post-exit check rejected
it. A write to `addons/world_runtime/world_generation_plan.gd` at
23:25:11 UTC on 15 December fell inside the engine interval, which
ended at 23:25:12 UTC. The launcher stopped before apartments. Preserve
this receipt separately. Neither its 1,806 ticks nor its out-of-limit
1,815–2,535 MHz readings qualify.

Allow **one technical replacement** of that invalid source capture in
this diagnostic sweep. Require at least 360 seconds without a write to
a measured game input before admission. Pin the latest write time as
well as the full content hashes. Recheck before each engine process,
between routes and after exit under a single reservation. Wait for
existing cooperative checks to exit. Do not block editors, copy the
source, change the laptop power plan or accept an inventory mismatch.
A clock miss alone never triggers replacement. Another input failure
ends the sweep. No apartment observation had yet run at that point.

## What the first round already rules out

Start with [the two fixed encounters](RUNTIME_SIMULATION_STEP.md#fixed-encounter).
They replayed the same route units, tick order, poses, damage and contacts.
Count each run independently, then intersect the actual late tick numbers.

| Fixed encounter | A1 | A2 | Both on the same tick |
|---|---:|---:|---:|
| Host + bodies over 3 ms | 113 | 70 | 27 |
| Of these, zero route units | 93 | 52 | 19 |
| Bodies alone over 3 ms | 62 | 23 | 6 |

With zero route units on tick 397 in both runs, body dispatch took
5,494 and 7,124 µs. The host added 613 and 755 µs. Zero units do not
make the rest of the navigation service free. Even so, planning throughput
alone cannot fix that tick. Only 27 matching ticks missed in both controls
out of 113 and 70 misses respectively. Identical work is essential and
does not by itself stabilize timing.

Read the original [settlement](../reports/checks/20261215T223319534311Z/run.json)
and [apartment](../reports/checks/20261215T223743277006Z/run.json) receipts
again, independently of the new survey. On each tick let the **remainder**
be complete wall time minus host, resident body timers and the two
boundary probes. First remove the interval from the end of the world
callback to the start of doors. Check that it fits within the unassigned
time. Then remove the entire tail through the next signal. Call what
is left *other work*. For every step with nonzero host and body time,
divide `3000 − other work` by that tick's host plus bodies. The
smallest fraction is the tightest constraint on a uniform speedup.

| Round one, separate from the survey | Settlement | Apartments |
|---|---:|---:|
| World end to doors median / p95 / p99 / max µs | 35 / 180 / 435 / 1,088 | 37 / 204 / 756 / 1,600 |
| Remainder over 3 ms after removing that gap | 7 | 1 |
| Tightest tick after also removing the tail | 4215 | 3342 |
| Other work held fixed µs | 1,713 | 2,225 |
| Recorded host + bodies µs | 10,268 | 9,712 |
| At most left for host + bodies µs | 1,287 | 775 |
| Required reduction on this tick | 87.47% | 92.02% |
| Peak movement + animation across route µs | 3,146 | 3,705 |
| Over 3 ms, movement + animation alone | 2 | 3 |
| Over with other work but no gap or tail | 12 | 13 |
| Over with original remainder | 166 | 148 |
| Roster decreases / also over on remainder | 12 / 5 | 7 / 1 |

Even granting zero time to all these removed spans, settlement tick
4215 needs to fit 10,268 µs of actor work into 1,287 µs. Apartment
tick 3342 needs 9,712 µs to fit into 775 µs. Giving those intervals
zero time makes the requirements optimistic.
These are conditional bounds on recorded steps. Changes to other work,
scheduling or instrumentation can change them. They are neither a
forecast nor a target for another machine.

The movement rows keep just the two non-overlapping
[resident movement and animation intervals](../addons/characters/runtime/zombie.gd)
from inside the body timers. Count their own misses, then add other work,
then instead add the original remainder. Host, intent, other body
time and probes cost zero in all three counts. In `_physics_r4` the
guard lies inside intent and is never added twice. The motion interval excludes
some early returns and the animation interval includes controller setup.
All five isolated misses had 12 body samples and 12 closing residents.
Moving just decisions, spacing, navigation or report construction
cannot recover those steps while retaining these intervals at recorded
cost. The two groups cannot be deferred past their consumers.

The earlier [remaining-work rows](RUNTIME_SIMULATION_STEP.md#remaining-physics-costs)
also explain the need for the collision meter. On apartment ticks
2372 and 2869 the gap before doors accounted for 1,491 of 1,689 µs
and 1,600 of 1,781 µs of unassigned time. On 3342 it accounted for
only 72 µs. The first two identify an interval, without identifying
the code that ran there. The latter requires a wider explanation.

## Controlled inputs and clocks

The maintainer kept Legion Quiet Mode and authorized a brief pause
in concurrent terrain edits. Both outstanding terrain checks finished.
One reservation then covered the [settlement replacement](../reports/checks/20261215T234621646302Z/run.json)
and [apartment front](../reports/checks/20261215T234850958961Z/run.json).
The source had been quiet for 662 seconds at the first launch.
Both engine checks passed on the private desktop. No competing engine
or native build appeared in 113 and 110 process samples respectively.
The pause ended after the final input check. No further walks.

| Pinned input | Setting or SHA-256 prefix |
|---|---|
| Checkout and local game inventory | `7cfed0e3` plus local work, inventory `794fdbf077e1` |
| Engine and test | Steam 4.7.2 debug `12310c74bdda`, walking test `a254b36805d2` |
| Save, native libraries and 2,658 authored inputs | `7ea99014b9fe`, `1476294bf8a6` and `09c6dfa42e69` |
| Isolated meter build and DLL | `ad5ed665bede` and `cd121a0f74d7` |
| Walking launcher, process guard, timing receiver | `b72ba202899f`, `f4fb62b1bdff`, `64fdafaedab4` |
| Machine | i5-12450H, 16 GiB, RTX 4050 Laptop, driver 617.42, 144.02 Hz |
| Power | AC and Legion Quiet Mode at every sample, 79 and 85 during the two processes |

| Condition | Settlement | Apartments |
|---|---:|---:|
| GPU MHz min / median / max | 1920 / 2295 / 2535 | 2280 / 2445 / 2535 |
| Spread above minimum | 32.03% | 11.18% |
| Within 10% | No | No |
| Full route MHz min / max | 1920 / 2535 | 2280 / 2535 |
| Readings / idle / software power cap / reliability / missing | 30 / 21 / 2 / 7 / 0 | 30 / 1 / 23 / 8 / 0 |
| Model batches / groups per tick | 141 / 2 | 141 / 2 |
| First step over 3 ms, tick / µs | 1972 / 5,589 | 2312 / 3,990 |
| First negative allowance, tick / µs remaining work | 1990 / 3,557 | 2327 / 3,106 |

The existing [lab window](../tools/performance_lab.py) omits one
second at each edge to tolerate timer offset. The full route gives the
same extremes. Both exceed the 1.10 maximum-to-minimum limit. The event
counts use the [NVIDIA bit definitions](https://github.com/NVIDIA/go-nvml/blob/main/pkg/nvml/nvml.h#L3415-L3502).
A reading may have multiple bits. The slowest settlement sample had
the idle bit. The slowest apartment sample had the software power cap
bit. Sampled temperatures were 51–58 °C and 56–61 °C respectively.
These are device observations once per second. They cannot establish
the cause of a particular tick, CPU frequency or the effect of a power
plan change. No samples trimmed to obtain a pass.

## Complete observed step

| Diagnostic workload | Settlement | Apartments |
|---|---:|---:|
| Draws / steps / authority updates | 1,359 / 1,807 / 904 | 2,291 / 1,806 / 903 |
| Body samples / closing roster sum | 22,744 / 22,757 | 21,747 / 21,805 |
| Steps with count gaps / also over on remainder | 13 / 0 | 25 / 1 |
| Route units / probes / slide collision sum | 15,710 / 3,243 / 34,559 | 5,042 / 3,104 / 33,385 |
| Rays / shapes / sweeps | 24,776 / 12,451 / 12,381 | 25,692 / 12,846 / 12,846 |
| Private / dedicated GPU peak GiB | 4.307 / 1.664 | 4.453 / 1.668 |
| Step mean µs | 6,314.51 | 5,424.07 |
| Complete step median / p95 / p99 / max µs | 6,090 / 8,037 / 9,388 / 11,896 | 5,233 / 7,044 / 8,109 / 9,748 |
| Host + bodies median / p95 / p99 / max µs | 3,937 / 5,270 / 6,047 / 9,049 | 3,036 / 4,298 / 4,921 / 6,187 |
| Remainder median / p95 / p99 / max µs | 1,170 / 1,627 / 2,219 / 5,175 | 1,163 / 1,685 / 2,186 / 4,036 |
| Worst complete margin µs | -8,896 | -6,748 |
| Worst allowance for host + bodies µs | -2,175 | -1,036 |

All physics ticks, including catch-up, map to one full step, one
set of collision markers and one job report. Up to four reports
arrived together. The 30 Hz authority sequence alternated without a
recorded drop. These are natural walks with different work and two
different routes. Both exceeded the RAM warning level, neither exceeded
the enforced resource limits. Storage admission warned at about 8.4 GiB
free. The previously recorded fixed encounter is separate.

| Step owner, mean / p99 / max µs | Settlement | Apartments |
|---|---:|---:|
| Host | 1,826.78 / 3,243 / 4,144 | 1,126.74 / 2,383 / 3,298 |
| Bodies | 2,217.78 / 3,648 / 7,265 | 2,032.52 / 3,306 / 4,265 |
| Other actors | 44.54 / 83 / 150 | 43.32 / 84 / 193 |
| Player | 221.60 / 399 / 1,154 | 235.72 / 395 / 1,072 |
| Other world | 92.80 / 144 / 289 | 94.55 / 141 / 238 |
| Doors | 26.42 / 41 / 152 | 26.38 / 40 / 149 |
| Combat | 52.79 / 77 / 151 | 53.67 / 78 / 805 |
| Model groups | 38.61 / 388 / 633 | 53.61 / 728 / 1,506 |
| Other callbacks | 103.67 / 232 / 884 | 93.79 / 204 / 794 |
| Opening + closing probes | 1,027.02 / 1,705 / 2,261 | 1,033.15 / 1,777 / 2,756 |
| Scene completion | 436.09 / 777 / 3,847 | 441.50 / 741 / 3,169 |
| Server interval | 226.41 / 624 / 3,014 | 189.12 / 345 / 974 |

Do not sum maxima or quantiles. The opening and closing probes alone
averaged over 1 ms. The collision snapshot inside the closing probe
was the largest measured observer expense. The other intervals also
contain instrumentation. All observed wall time counts. The numbers
cannot be used as ordinary gameplay timings.

| Steps over 3,000 µs | Settlement | Apartments |
|---|---:|---:|
| Complete | 1,807 | 1,806 |
| Host + bodies alone | 1,748 | 932 |
| Remainder | 5 | 4 |
| Remainder less model groups | 5 | 3 |
| Remainder less server interval | 2 | 2 |
| Remainder less model groups and server interval | 2 | 1 |

For the scope checks below, hold every other interval on that tick
fixed. Even discarding the **entire** server interval and all model
collision callbacks alongside the host, bodies and probes leaves 4,759 µs
on settlement tick 2170 and 3,836 µs on apartment tick 2530. These
are deficits of 1,759 and 836 µs before any cost for the removed work.

### Nine negative allowances

Each row adds the five wall intervals on a single tick. Other known
covers player, other actors, remaining world work, doors and combat.
Other unassigned includes uncovered callbacks and marker costs. Server
switches count main-thread context switches, in units of events.

| Route and tick | Other known | Other unassigned | Models | Scene | Server | Remainder µs | Server switches |
|---|---:|---:|---:|---:|---:|---:|---:|
| Settlement 2170 | 629 | 283 | 34 | 3847 | 382 | 5175 | 6 |
| Settlement 2360 | 491 | 112 | 21 | 445 | 3014 | 4083 | 4 |
| Settlement 2994 | 475 | 251 | 22 | 2091 | 870 | 3709 | 3 |
| Settlement 2216 | 651 | 248 | 28 | 2511 | 236 | 3674 | 5 |
| Settlement 1990 | 453 | 76 | 19 | 363 | 2646 | 3557 | 18 |
| Apartments 2530 | 461 | 206 | 26 | 3169 | 174 | 4036 | 3 |
| Apartments 2458 | 442 | 231 | 82 | 2303 | 167 | 3225 | 2 |
| Apartments 2327 | 573 | 180 | 1506 | 551 | 296 | 3106 | 3 |
| Apartments 3010 | 389 | 85 | 23 | 2364 | 169 | 3030 | 3 |

## Where the time went

### Collision and scene completion

All measured model groups fell between world end and door start.
For the three selection categories, the first number counts steps.
Timings below are mean / p99 / maximum µs. Operation counts cover the
entire walk. These are counts of batch operations, without an implied
cost per operation.

| Collision and scene work | Settlement | Apartments |
|---|---:|---:|
| Queries / index visits | 12,215 / 40,911 | 12,420 / 23,593 |
| Bodies created / evicted | 456 / 456 | 2,144 / 2,196 |
| Shapes created / reused | 58 / 1,646 | 317 / 9,322 |
| No selection or body change | 1,652 · 23.77 / 46 / 141 | 1,447 · 24.71 / 46 / 156 |
| Selection without body change | 101 · 108.14 / 318 / 439 | 146 · 37.82 / 171 / 182 |
| Body creation or eviction | 54 · 362.65 / 633 / 633 | 213 · 260.70 / 887 / 1,506 |
| World end to doors | 60.33 / 417 / 711 | 75.57 / 753 / 1,544 |
| Same gap without model groups | 21.72 / 37 / 614 | 21.96 / 37 / 126 |
| Snapshot inside closing probe | 792.32 / 1,378 / 1,847 | 802.77 / 1,425 / 2,362 |
| To first deferred callback | 144.57 / 263 / 370 | 143.26 / 266 / 926 |
| Then to physics timer | 1.72 / 4 / 36 | 1.80 / 4 / 21 |
| Then to server marker | 289.80 / 509 / 3,662 | 296.44 / 494 / 3,022 |

Apartment tick 2327 spent **1,506 of 1,544 µs** in the two model
groups between callbacks. The same tick recorded 33 static bodies
created, 65 evicted and 17 shapes built. It also had a body count gap.
The [structure owner](../addons/structures/structures_world.gd) sends
the focus to each batch. In [native collision](../addons/structures/native/static_collision.cpp),
a 4 m focus change, navigation interest or changed geometry can dirty
selection. Selection retires bodies immediately and builds nearest
first under per-batch quotas. The counters and brackets do not time
individual index operations, shape construction or RID release. This
explains one new burst and gives a mechanism for the historical gap.
It cannot assign either earlier spike retroactively.

### Resident lifetime

Classify adjacent closing roster counts. Exclude the first tick from
this classification. Each count row shows steps then minimum / median /
maximum µs **from the physics timer to the server marker**. Medians use
the same nearest-rank rule as the [walking reader](../tools/analyze_walking_performance.py).
A level count can hide replacement. The evidence records admissions
but lacks a complete list of retiring identities and causes.

| Resident changes and scene completion | Settlement | Apartments |
|---|---:|---:|
| Admissions / distinct IDs / full coverage | 13 / 5 / 13 | 7 / 3 / 7 |
| Count increased | 13 · 243 / 278 / 383 | 7 · 273 / 303 / 336 |
| Count unchanged | 1,781 · 194 / 265 / 1,158 | 1,791 · 205 / 274 / 2,238 |
| Count decreased | 12 · 1,268 / 1,473 / 3,662 | 7 · 1,362 / 1,438 / 3,022 |
| At least 1 ms with rise / level / fall | 0 / 3 / 12 | 0 / 3 / 7 |
| Decreases with zero scene switches | 11 | 6 |
| Decreases with remainder over 3 ms | 3 | 2 |
| Steps with other body count gaps | 0 | 18 |
| One spare, possible reuse / fresh / overflow | 8 / 5 / 4 | 4 / 3 / 3 |
| Two spares, possible reuse / fresh / overflow | 12 / 1 / 0 | 7 / 0 / 0 |
| Over without models and all scene time on decreases | 2 | 1 |
| Tightest tick after also removing server time | 2844 | 3010 |
| Host + bodies measured / allowed µs there | 9,049 / 1,322 | 2,481 / 162 |

All 19 decreases coincided with more than 1 ms in that interval.
Only six of 3,572 unchanged counts did. Seventeen decreases had
no recorded scene switch. On tick 2216 the interval took 2,369 µs
with no scene switch and 5,986,062 cycles across the enclosing scene
span. The two worst remainders also coincided with decreases. Their
pre-server spans after the timer were 3,662 µs and 3,022 µs, while
the server intervals took only 382 µs and 174 µs.

The [resident host](../addons/characters/runtime/zombie_world.gd)
synchronizes and removes a retiring resident, clears awareness and
navigation and normally calls `queue_free()`. A corpse transfer can
keep the node. [Pending admission](../addons/characters/runtime/zombie_population.gd)
and [corpse streaming](../addons/player_runtime/corpse_loot.gd)
also queue removals, including without a change to the live count.
[Godot processes queued deletion after the timers](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/main/scene_tree.cpp#L611-L624).
The same interval includes transforms, tweens, callbacks and navigation.
This puts resident retirement first for investigation. The timer alone
does not measure destructor time or prove which object was freed.

The original settlement tick 3151 also fell from 13 residents to 12
with a 2,428 µs tail. The original apartment tick 3126 held at 12.
See the [original landmarks](RUNTIME_DECISIONS.md#m2-first-implementation-comparison).
On the later round-one walks, five of seven settlement misses outside
the actor update and one of five apartment misses coincided with
decreases. The association recurs across distinct inventories. No
paired performance conclusion follows.

**Admission and callback coverage.** Each new count increase had
one fewer body timer than closing residents. At the apartments the
first 18 steps also had gaps of three, then two, then one. Tick 2327
had ten timers for 13 residents. A count cannot distinguish suspension,
late admission, a retiring body outside the final roster or a missed
timer. Retain all unassigned time and require individual coverage before
changing ownership.

**Sizing only.** Start with zero spare presentation rigs. For a net
decrease, retain up to the stated number and count overflow. For an
increase, consume only earlier spares and count the rest as fresh.
Assume instantaneous reset and interchangeable rigs at admission.
Two spares are the smallest capacity to absorb all observed net
decreases in both walks. The counts omit overlapping preparation,
cancellations, different rigs, corpse transfers and original allocation
order. Repeated ID alone never proves compatible state. This is an upper
bound on reuse from the counted departures under those assumptions,
with no claim about memory or elapsed savings.

### Engine work and scheduling

The first two rows split by switches. The next two split by the next
signal. Each pair covers all steps. The last row is a subset.

| Server interval, steps and mean / p99 / max µs | Settlement | Apartments |
|---|---:|---:|
| No switch recorded | 262 · 178.27 / 321 / 440 | 280 · 167.10 / 282 / 908 |
| At least one switch | 1,545 · 234.58 / 644 / 3,014 | 1,526 · 193.16 / 347 / 974 |
| Another step before drawing | 448 · 259.89 / 628 / 1,222 | 29 · 225.52 / 375 / 375 |
| Return to process | 1,359 · 215.38 / 502 / 3,014 | 1,777 · 188.53 / 345 / 974 |
| Negative actor allowance | 5 · 1,429.60 / 3,014 / 3,014 | 4 · 201.50 / 296 / 296 |

| Scheduling and step coverage | Settlement | Apartments |
|---|---:|---:|
| No switch recorded across all measured intervals | 257 | 267 |
| Of these, complete step over 3 ms | 257 | 267 |
| Of these, host + bodies over 3 ms | 255 | 143 |
| Of these, remainder over 3 ms | 0 | 0 |

Even among steps with zero recorded switch deltas, the host and bodies
alone crossed 3 ms on 255 and 143 ticks. Execution cost therefore
requires attention independently of the interrupted spans. The nine
negative allowances all had at least one server switch. So did most
other steps. That observation is too common to attribute the misses
to waiting.

| Jolt job elapsed, mean / p99 / max µs | Settlement | Apartments |
|---|---:|---:|
| DetermineActiveConstraints | 20.12 / 77 / 191 | 14.72 / 59 / 105 |
| FinalizeIslands | 10.49 / 60 / 481 | 10.73 / 68 / 106 |
| FindCollisions | 35.49 / 385 / 3,197 | 9.90 / 48 / 159 |
| SolvePositionConstraints | 20.71 / 115 / 150 | 14.17 / 33 / 612 |
| SolveVelocityConstraints | 11.86 / 136 / 840 | 3.33 / 12 / 93 |
| UpdateBroadPhasePrepare | 29.15 / 101 / 836 | 26.53 / 108 / 238 |

These are the five highest mean job names on either route, shown as a
union. Values are the sums **within each name** reported by the engine,
which may execute work concurrently. They cannot reconstruct a serial
timeline. Two settlement events illustrate why.

- **1990.** The server boundary took 2,646 µs with 18 switches.
  `FindCollisions` reported 3,197 µs. The enclosing host also spent
  3,129 µs on its separate corpse update. This identifies simultaneous
  demands within a step. It cannot say which contact or worker was last.
- **2360.** The server boundary alone took 3,014 µs with four switches
  and 2,307,649 main-thread cycles. The largest named physics job,
  `FindCollisions`, reported only 211 µs. A worker schedule, wait
  duration, engine overhead or a specific solver stage cannot be
  recovered from this gap.

Apartment tick 3010 is a separate unresolved scene event with a
level roster. The interval after the timer took 2,238 µs. The whole
scene span had one switch and 5,253,695 main-thread cycles. Model
callbacks took 23 µs, the server interval 169 µs. Keep it in the budget.

## Architecture decision

**Keep one ordered simulation step from the first callback through the
next signal.** The redesign must own resident lifetime, the active
update, collision publication and engine work together. Keep the existing
60 Hz physics rate, 30 Hz authority, 120 Hz vehicle checks, full content
and all gameplay outcomes. No new dependencies or engine fork.

### What has to fit

For sizing only, call host + resident bodies + model collision callbacks
+ scene completion + server interval the **core**. Subtract player,
other actors, other world work, doors, combat and unassigned callbacks
from 3,000 µs on *each tick*. What remains must cover the entire core
and any step probes. This is a joint allowance. No swapping costs
between frames or summing isolated improvements.

| Sensitivity on the same recorded ticks | Settlement | Apartments |
|---|---:|---:|
| Over 3 ms after removing only boundary probes | 1,801 | 1,795 |
| Smallest core allowance excluding probes µs | 1,432 | 1,518 |
| Smallest core allowance with probes µs | -24 | -543 |
| Negative core allowances with probes | 1 | 2 |

A fixed upper bound would have to be at most 1,432 µs in the settlement
and 1,518 µs at the apartments even with free boundary probes if other
recorded work held. A variable budget must fit the actual allowance on
every step. The attribution meter itself can exhaust that allowance.
Keep it diagnostic. Use [the lighter complete-step observer](RUNTIME_SIMULATION_STEP.md#control-commands)
for a future scored comparison with its actual overhead charged.
Do not score a reconstructed or probe-subtracted step.

### Design to carry forward

1. **Separate resident identity from presentation lifetime.** Keep
   [state in the existing store](RUNTIME_DECISIONS.md) and assign a
   generation to every local binding. Retire in current order. Sync
   persistent state, remove service handles and release physics at
   the same observable phase as today. Record departures, pending
   cancellations and corpse transfers separately. Death and transfer
   retain the correct physical owner. A stale signal, network reference,
   query result or queued action must never reach the next binding.
   The [existing native pool](../addons/world_runtime/native/entity_activation.cpp)
   is a precedent for bounded slots. Its proxies do not establish parity
   for these controllers.

2. **Reuse only compatible, inactive presentation state.** Size a
   design study at up to two spare rigs, bounded by the existing
   resident and memory limits. The active limit stays unchanged.
   No spare may participate in visibility, physics, queries, sound,
   animation callbacks or saving. Validate rig and content revisions.
   Clear all prior pose, blend, material, attachment, signal and
   interpolation state before rebinding. Recheck support, coverage,
   visibility and eligibility on the original tick. On uncertainty,
   pending work, capacity or memory pressure use the ordinary path
   before side effects. Include reset, eviction and fallback in the
   budget. Avoid reusing live body RIDs or changing shape registration
   order given the [prior contact mismatch](RUNTIME_TICK_TRIALS.md#separating-the-body-from-its-representation).

3. **Run active agents in one ordered update.** Reuse the
   [typed decision work](RUNTIME_ACTOR_DECISIONS.md) and
   [fixed-service comparison](RUNTIME_SPACING.md) as references.
   Bind the roster once, keep deterministic route units, and read
   current targets and contacts at the point of use. Advance actions
   and animation events, execute movement once, then publish the
   transforms and outcomes required by the next consumer. Reuse pure
   setup data across like rigs. Evaluate dirty pose channels under
   the original event, blend and interpolation rules. Keep movement
   sweeps, hit poses, wake and same-tick reads authoritative. On a
   partial fallback resume at the first unconsumed action. Retain the
   [live support fallback](RUNTIME_LIVE_SUPPORT.md) until collision
   transitions are complete. No deferred movement, reduced tick rate
   or stale query reuse.

4. **Separate static geometry preparation from live membership.**
   Retain revision-keyed bounds and immutable hull inputs by exact
   basis. Invalidate on edits, movement, hinge changes and retirement.
   Re-evaluate the exact radius, interest, distance/ID tie order,
   quota, release and nearest-first admission on their original ticks.
   Keep creation, attachment and readiness synchronized. Measure
   preparation, validation, body and shape publication and the server
   consequences together. Missing or stale input takes the existing
   exact path. Preserve the active model set and all visual defaults.

5. **Account through the engine barrier.** Match per-ID lifecycle
   events to the last eligible callback, deletion, transform flush,
   navigation, 3D and 2D steps, worker completion and the next signal.
   Separate running and waiting with a common clock, retaining
   catch-up and single steps. The present data do not establish
   safe reductions for the long server interval at 2360 or the
   level-roster scene work at 3010. Moving a wait to rendering,
   dropping work or changing worker count without parity cannot close
   those deficits.

### Stop before the last attempt

There is a specific lifetime problem to address, but the complete
correction lacks a defensible cost prediction. Even if every model
callback and all scene completion on decreases were free, **1990,
2360 and 3010** would exceed budget with zero host, body and boundary
probe cost. If the entire server interval were free too, apartment
tick 3010 still leaves only 162 µs for 2,481 µs of actor work. This
rules out spending the last comparison on a pool or a port of the
actor loop alone.

**No candidate built or timed.** One attempt has been used. The
diagnostic sweep is closed. No clock retries, variants, extra
scenarios or movement to M3. The final attempt remains conditional
on a named correction covering the full step, including the unresolved
spans, and changed evidence for comparable clocks under the approved
power policy. Freeze the cost prediction, exact revision, current
[fixtures and run counts](RUNTIME_SIMULATION_STEP.md#round-one-protocol)
and [stopping rules](RUNTIME_MILESTONES.md#how-a-round-ends) before
starting. Record the attempt at entry. Require two fresh controls per
condition. Keep fixed and natural service, parity, resource and queue
checks, alternating pairs, matching output and separate unprofiled
gameplay gates. A single valid miss stops that comparison. No third
attempt.

## Reproduction and retention

**Verified 16 December.** All 13 tables matched the retained captures.
The reader rejected the source-invalid run and returned the clock
stop for each admitted observation, including individual lookups of
2170 and 2530. The M1 scorecard and M2 round-one tables still matched.
The Python regression suite passed 357 of 358 tests. One symlink test
was skipped because this Windows environment did not permit creating
a symlink. The launch-policy checks passed.

From `TerraForest`, verify the numbers without launching a game.
The [offline reader](../tools/analyze_simulation_attribution.py)
rejects altered inputs, incomplete timing streams, mismatched physics
ticks, inconsistent sums and unqualified runtime isolation. It reads
archived data in place. `history` checks the two fixed encounters and
the two original walking controls. `report` includes the diagnostic
survey. `check` compares the generated tables against this document.
A clean check says only that the recorded numbers agree.

```powershell
py -3 -B tools/analyze_simulation_attribution.py history
py -3 -B tools/analyze_simulation_attribution.py report
py -3 -B tools/analyze_simulation_attribution.py check
py -3 -B tools/analyze_simulation_step.py check
py -3 -B tools/runtime_scorecard.py --check
py -3 -B tools/test_analyze_simulation_attribution.py
```

For another existing observation use `inspect DIRECTORY` or
`inspect DIRECTORY --tick NUMBER`. Exit 1 rejects invalid evidence.
Exit 2 in inspection mode means the run crossed the clock limit.
Neither status nor a clean exit qualifies a runtime change.

The [offline job reader](../tools/simulation_job_frames.py) pairs a
flush with the preceding physics tick. Run
`py -3 -B tools/test_simulation_meter.py` from `TerraForest/` to check
catch-up ordering, window boundaries and rejection of ambiguous groups.
The retained tables from the two successful calibrations, both routes
and [the two fixed profiler runs](RUNTIME_SIMULATION_FIXED_COSTS.md)
also round-tripped with identical hashes across 7,713 ticks. That
check rebuilt frame groups from recorded tick, draw and job columns.
It validates the saved values and grouping, without remeasuring raw
engine events, worker waits or end-to-end simulation time.

Historical diagnostic commands, shown for reproducibility. The
original controls and the local, opt-in measurement code remain
available separately. These commands do not authorize a new sweep.

```powershell
py -3 -B tools/build_simulation_meter.py
py -3 -B tools/test_simulation_meter.py
py -3 -B tools/run_godot_check.py walking_performance --headless --timeout 90 --require 'SIMULATION_PROBE passed=true' -- --lab-exclusive-runtime --lab-runtime-watch --lab-simulation-self-test
py -3 -B tools/simulation_conditions.py
```

The measured paths depend on uncommitted changes to
`tests/walking_performance.gd`, `tools/run_walking_lab.py`,
`tools/run_godot_check.py`, the isolated
`addons/tf_runtime/engine/simulation_dispatch_lab.hpp` meter,
`tools/build_simulation_meter.py`, `tools/simulation_conditions.py`
and the local listener in `tools/simulation_job_frames.py`. The two route receipts retain
the exact launcher hashes. This work left the ordinary game, installed
libraries, power scheme, firmware, driver, hardware, simulation rate,
detail level, save and occlusion defaults unchanged.

Original 0BSD measurement and analysis code and CC0-1.0 report,
AI-assisted using the project sources and local receipts. Uses
the existing pinned native SDK within its recorded scope. No new
third-party code, libraries, assets or license exceptions.
