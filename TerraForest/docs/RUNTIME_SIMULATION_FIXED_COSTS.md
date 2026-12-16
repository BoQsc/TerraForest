<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Fixed simulation costs

16 December 2026 · [Earlier attribution](RUNTIME_SIMULATION_ATTRIBUTION.md#stop-before-the-last-attempt)
· [Stopping rules](RUNTIME_MILESTONES.md#how-a-round-ends)

## Decision

**Stop here. M2 remains blocked at 1 of 2 attempts.** Four accepted
observations covered 8,112 fixture steps under Legion Quiet Mode.
The [recorded inputs and outcomes](#measured-work) repeated closely
enough to separate several costs. The slowest steps moved between
repetitions. A full 3 ms solution still lacks a defensible estimate.

| Original tick | Reproduced mechanism | Remaining uncertainty |
|---|---|---|
| [1990](#1990-restore-and-first-contact) | CPU work installing collision shapes and restoring constraints, followed by extra first-contact work. The server interval grew on 46 of 48 publications. | The original capture has no per-body publication ID. The 3.129 ms service and 2.646 ms server spike did not recur together on a publication. |
| [2360](#2360-physics-and-handoff) | The same bare 13-actor tick spent 0.161 and 4.128 ms at the server boundary in the two direct runs. A separate 2.993 ms profiled gap had 0.023 ms summed named jobs. | The evidence cannot divide uninstrumented engine work, worker readiness, synchronization and time off CPU. |
| [3010](#3010-cleanup-with-a-level-roster) | Discarding an unpublished rig cost up to 2.189 ms in the deletion queue without reducing the 12-resident count. A hold control reached 2.623 ms before deletion. | A roster count and the original broad scene timer cannot establish the lifetime event. |

**Budget proof.** All values below are µs on the original ticks.
The corpse service is inside the host. Late scene spans the end of
the physics timer through the post-navigation marker. Job names
aggregate concurrent work. The remainder is the earlier optimistic
calculation excluding host, body callbacks, boundary probes, model
collision callbacks and scene work on decreases. All three ticks had
level rosters. The last column also gives away the entire server
interval and asks how much of 3,000 µs remains for actors.

<!-- fixed:history -->
| Tick | Host + bodies | Corpse subset | Late scene | Server | Largest job name | Remainder | Actor allowance if server free |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1990 | 5013 | 3129 | 224 | 2646 | 3197 | 3538 | 2108 |
| 2360 | 4470 | 286 | 288 | 3014 | 211 | 4062 | 1952 |
| 3010 | 2481 | 11 | 2238 | 169 | 17 | 3007 | 162 |
<!-- /fixed -->

Even the most generous allowance here leaves the measured actors
2,905, 2,518 and 2,319 µs over their respective limits. Treat these
as arithmetic from the old observations. Removing work changes the
schedule. The [complete correction](#architecture-and-return-gate)
must address real callbacks, actor lifetimes and physics together.

The later [complete-step design](RUNTIME_SIMULATION_DESIGN.md)
checks these costs against all six walking traces. It identifies
[repeat misses](RUNTIME_SIMULATION_DESIGN.md#repeatable-cost-and-variable-stalls)
within the two direct controls and keeps the final comparison in reserve.

## Scope frozen before observations

One finite follow-up for ticks 1990, 2360 and 3010. Diagnostic
controls only. No candidate, gameplay capture, GPU clock retry,
change to Windows or transition to M3. M2 remains at **one attempt
used out of two**. The second requires a concrete solution with
a defensible prediction for the **entire** 3,000 µs step and the
[existing gates](RUNTIME_SIMULATION_STEP.md#round-one-protocol).

The historical paths have no serialized snapshot of every actor,
body, job, queued deletion or scheduler decision. These tests can
reproduce mechanisms and measure their costs. Matching the length of
a historical gap alone cannot identify its cause.

### Protocol

* Use the original Steam Godot 4.7.2 debug executable, Jolt, AC and
  Legion Quiet Mode. Keep the archive read-only. Check its SHA-256
  before and after each run. Verify the actor scripts and assets,
  engine, loaded native libraries, test and meter across the set.
  Use an exclusive runtime reservation with continuous process checks,
  private desktop and headless 60 Hz simulation. Force a fixed engine
  delta and require exactly one physics tick per process iteration
  in each measured block. No rendering, generated terrain, UI,
  save writes or visual comparisons. GPU timing is inapplicable.
* Check the instrument first. Require increasing timestamps in engine
  order, CPU work in a busy interval, a dispatch switch on a known
  delay, work on the sampled pool and contiguous job coverage.
  Short calibration runs check the apparatus only and are excluded
  from results. Preserve errors. Correct instrumentation defects
  before collecting observations.
* Make two identical observations with direct counters, then two
  with the engine's Jolt job profiler added. Compare within each pair
  and expose differences across the pairs. No timing target for
  accepting evidence. Keep every observed interval including stalls.
  A valid result ends that measurement even if inconclusive. Reject
  a partial capture, changed fixture, failed invariant or competing
  launch. Resolve a technical failure before replacing affected
  evidence. No retries to improve timing.
* Use seed 1703, actual resident controllers, forced pursuit of a
  scripted target, constant readiness, a common layer-1 floor and
  a six-unit route ceiling through the existing headless replay
  hook. Count actual completed work. Check live trajectories, ordered
  slides, animation, steering, damage and service separately from
  physical-bone states. Treat output divergence as a limit on matched
  comparisons. No actor, map or service parity with the original
  route is implied.
* Record work, allocations visible at the object and rig level, net
  engine memory, process private bytes and peak working set. Retain
  per-tick QPC elapsed time, main thread cycles and coarse scheduled
  CPU, dispatch switches and processor changes. Sample cycles and
  coarse CPU across a worker group discovered in this game process,
  outside the inner server boundary. Calibrate marker and scan costs.
  Never convert cycles to time or add concurrent job durations to a
  wall span. Neither a switch count nor a short job identifies the
  wait duration.

### Workloads

| Block | Steps | Question |
|---|---:|---|
| Empty | 64 | What do headless scene and engine boundaries cost with static floors alone? |
| Fixed | 576 | With 12 residents, restore six real records in 96-tick slots. What does each publication trigger? |
| Settle | 128 | How long does physical work remain after publication? |
| Loaded | 288 | What does the server do with 13 fresh residents and the restored bodies? |
| Bare | 288 | Does the same 13-resident schedule show the same costs without the restored bodies? |
| Cleanup | 384 | Can a level 12-resident count conceal destruction? Separate a held rig, full pending rejection, active retirement and early rejection. |
| Ordinary | 300 | How do published work and costs group under the actual cooperative restore schedule? |

Use the settlement's six nearby stored records. Keep the poses and
missing parts unchanged. Support them on simple flat platforms at
three levels in the same physics space as the disjoint actor arena.
The apartment point has no nearby records. Do not equate constant
readiness with the cost of the live world query.

On the fixed schedule, admit at offset 0, allow configuration before
30, restore the saved pose at 30, call the production hull preparation
with a 1 µs yield threshold and join outstanding cooks outside the
timed interval. Require complete hulls before the regular 750 µs host
call at 95 activates the body. Account for the joins separately.
On the ordinary schedule use the existing corpse service each tick
without manual joins or staging overrides. Align events by identity
and phase, retain the actual tick numbers and require a drained
queue. Separate the first publication from later ones.

On cleanup ticks prepare a victim outside the measurement with the
actual admission API. The 12 continuing actors keep their update.
Measure the request and actual deletion separately. A queued
pre-delete marker on either side brackets retirement. A transform
notification after physics timers marks the late transform flush.
The next deferred call follows navigation. The last window includes
3D and 2D steps, synchronization and handoff to the process signal.
These probes cover the game thread. Timed subsets do not qualify a
full-game step.

## Measured work

[D1](../reports/checks/20261216T073025784488Z/run.json)
and [D2](../reports/checks/20261216T073059087559Z/run.json)
used direct counters. [P1](../reports/checks/20261216T073134143267Z/run.json)
and [P2](../reports/checks/20261216T073209700616Z/run.json)
also used the engine server profiler. Read tables in that order.
Durations are **µs** unless labeled otherwise. Distributions show
**median / p95 / maximum**, with nearest-rank p95. Values are rounded
for display only. All offsets are zero-based within their blocks.

<!-- fixed:parity -->
| Run | Steps | Body calls | Slides | Route units | Guard rays | Sweeps | Live match | Rig match | 13 matched prefix | Unequal ticks |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | 2028 | 24144 | 37099 | 1351 | 30368 | 15184 | 64 | 64 | 192 | 24 |
| D2 | 2028 | 24144 | 37099 | 1351 | 30368 | 15184 | 64 | 54 | 192 | 24 |
| P1 | 2028 | 24144 | 37099 | 1351 | 30368 | 15184 | 64 | 54 | 192 | 24 |
| P2 | 2028 | 24144 | 37099 | 1351 | 30368 | 15184 | 64 | 55 | 192 | 24 |
<!-- /fixed -->

The four runs matched all 64 live-actor blocks against D1. Each
block hashes up to 32 ordered ticks including motion, floor normals,
contact order and positions, animation, intent state, steering,
damage and completed route and movement queries. The checks cover
every continuing actor callback. Slides count returned slide
collisions. Routes count actual service, even when less than six
units were pending.

Separate hashes cover the saved bodies' transforms, linear and angular
velocity and sleep flags. **All 54 blocks outside ordinary service
matched**, including the fixed physical simulation. With ordinary
slicing, 9–10 of its 10 blocks differed from D1. All runs produced
the same shape transforms and convex point hashes per identity.
Only the fixed publication schedule establishes matching physical
trajectories. The ordinary path measures grouping and variability.

Loaded versus bare is a second question. At equal 13-actor inputs,
the first six complete blocks agreed. The first failing block
covered offsets 192–223. Of all 288 ticks, 24 had different work
counters in every run. Compare only the 192-tick prefix by exact
live outputs. Full-run costs and all disagreements remain visible.

## 1990 restore and first contact

The six stored IDs arrived in order **44, 45, 41, 43, 42, 40**.
The first has 11 retained bones, the others 14 each. The 81 bones
required 246 collision shapes with 32,788 points. The active set
was empty at the apartment point. Record order, missing parts, shape
counts, shape hashes, publication and queue drain all passed.

### Where the restore time went

Totals cover admission through publication for six records. Wall
and main-thread cycles include service calls doing that work.
Periodic polls and fixed padding are excluded from this table only.
The rig profiles measure nested stages. Hand installation belongs
to installation, which belongs to fitting. Joint restoration belongs
to activation. Setup, pose conversion, existing body checks, freezing
and publication can also cost time. Do not sum nested columns.

<!-- fixed:restore -->
| Run | Service | Calls | Wall | M cycles | Shape fit | Install | Hand install | Activate | Joint restore | Cook jobs | Join |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | fixed | 291 | 87970 | 212.0 | 60696 | 41111 | 20298 | 4348 | 3289 | 0 | 0 |
| D1 | ordinary | 86 | 70360 | 170.5 | 44799 | 33126 | 14301 | 4017 | 3099 | 0 | 0 |
| D2 | fixed | 289 | 85356 | 206.3 | 59881 | 40998 | 19783 | 4400 | 3305 | 0 | 0 |
| D2 | ordinary | 99 | 84842 | 207.4 | 55053 | 40029 | 16708 | 5563 | 4107 | 0 | 0 |
| P1 | fixed | 293 | 93524 | 229.7 | 63024 | 43457 | 21190 | 5109 | 3560 | 0 | 0 |
| P1 | ordinary | 99 | 88666 | 202.4 | 56197 | 40056 | 17549 | 6192 | 4528 | 0 | 0 |
| P2 | fixed | 295 | 100819 | 220.9 | 68065 | 46000 | 22356 | 4604 | 3518 | 0 | 0 |
| P2 | ordinary | 91 | 74830 | 184.3 | 46675 | 34487 | 15302 | 5324 | 4228 | 0 | 0 |
<!-- /fixed -->

On the ordinary direct runs, installing poses' collision shapes
took **33.126 and 40.029 ms** across six rigs, or about **135 and
163 µs per installed shape**. Hand segments alone took 14.301 and
16.708 ms. Restoring constraints took 3.099 and 4.107 ms out of
4.017 and 5.563 ms of activation. These are elapsed times on the
game thread. No asynchronous clean-hull job was submitted in this
corpus. The [existing shape path](../addons/characters/runtime/zombie.gd)
only dispatches that job for a sufficiently large individual cloud.

The [normal service](../addons/player_runtime/corpse_loot.gd)
checks its 750 µs limit between operations. The fractions give
**restore calls over 750 µs / calls**, using its internal restore
timer. A call ending in activation counts once as publication and
can include the final fitting work. Max service includes maintaining
already active rigs and the host call overhead.

<!-- fixed:ordinary -->
| Run | Publication offsets | Admit | Configure | Pose | Fit | Publish | Over 750 | Max restore | Max service |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | 11 / 44 / 75 / 108 / 137 / 170 | 0/6 | 7/26 | 0/6 | 42/42 | 5/6 | 54 | 2098 | 2110 |
| D2 | 16 / 48 / 76 / 107 / 139 / 172 | 0/6 | 12/29 | 0/6 | 52/52 | 6/6 | 70 | 2225 | 2284 |
| P1 | 12 / 46 / 78 / 108 / 139 / 175 | 0/6 | 14/30 | 1/6 | 51/51 | 6/6 | 72 | 2186 | 2220 |
| P2 | 11 / 46 / 77 / 108 / 138 / 170 | 0/6 | 9/29 | 0/6 | 44/44 | 6/6 | 59 | 1989 | 2028 |
<!-- /fixed -->

Every ordinary fitting call that stopped before publication crossed
750 µs in this workload. The direct runs finished the queue on ticks
170 and 172, then continued through tick 299. Elapsed-time slicing
changes the activation schedule and concurrent physical work.

### Costs at publication

The first four measurement columns show the first body's publication
offset, service, server interval and named collision work. The rest
identify the most expensive single service call anywhere in that
block, with main-thread cycles and switches.

<!-- fixed:peaks -->
| Run | Path | First offset | Service | Server | FindCollisions | Peak offset | Phase | ID | Peak service | Cycles | Switches |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | fixed | 95 | 686 | 378 | — | 227 | fit | 41 | 2045 | 1932405 | 0 |
| D1 | ordinary | 11 | 570 | 1168 | — | 4 | configure | 44 | 2110 | 1847761 | 1 |
| D2 | fixed | 95 | 680 | 394 | — | 127 | fit | 45 | 1188 | 1437464 | 0 |
| D2 | ordinary | 16 | 2284 | 452 | — | 16 | publish | 44 | 2284 | 4385560 | 22 |
| P1 | fixed | 95 | 826 | 396 | 173 | 320 | fit | 43 | 1476 | 3679131 | 0 |
| P1 | ordinary | 12 | 1130 | 256 | 81 | 42 | fit | 45 | 2220 | 1500191 | 4 |
| P2 | fixed | 95 | 783 | 369 | 181 | 224 | fit | 41 | 4345 | 9212837 | 0 |
| P2 | ordinary | 11 | 1006 | 307 | 186 | 170 | publish | 40 | 2028 | 5060114 | 0 |
<!-- /fixed -->

The ordinary first publication occurred at offsets 11–16. That is
consistent with the historical burst at sample 12. The earlier walk
included catch-up steps, streamed surfaces and live readiness queries.
We cannot recover the old rig's identity. A staged fitting call for
ID 41 reached 4.345 ms and 9.213 million cycles without a recorded
thread switch in P2. The ordinary path's highest service time was
2.284 ms. They are distinct workloads.

For each set of six publications, “around publication” shows the
three medians **previous tick / publication / next tick**. The first
settling tick follows the last fixed publication. “Server increased”
counts events longer than the immediately preceding server interval.
Comparisons are descriptive. A neighboring tick can have different
actor work.

<!-- fixed:activation -->
| Run | Path | Service | Server | Server around publication | FindCollisions around publication | Server increased | Max fixture step |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | fixed | 860 / 966 / 966 | 393 / 520 / 520 | 146 / 393 / 359 | — | 6 | 4274 |
| D1 | ordinary | 1267 / 1510 / 1510 | 415 / 1168 / 1168 | 272 / 415 / 357 | — | 6 | 4142 |
| D2 | fixed | 838 / 980 / 980 | 393 / 565 / 565 | 144 / 393 / 335 | — | 6 | 3925 |
| D2 | ordinary | 1586 / 2284 / 2284 | 476 / 999 / 999 | 346 / 476 / 526 | — | 6 | 7111 |
| P1 | fixed | 1026 / 1079 / 1079 | 440 / 630 / 630 | 169 / 440 / 346 | 1 / 299 / 180 | 5 | 5016 |
| P1 | ordinary | 1511 / 2111 / 2111 | 465 / 544 / 544 | 307 / 465 / 434 | 68 / 437 / 370 | 6 | 5911 |
| P2 | fixed | 883 / 980 / 980 | 349 / 378 / 378 | 138 / 349 / 360 | 5 / 258 / 185 | 6 | 3612 |
| P2 | ordinary | 1220 / 2028 / 2028 | 441 / 601 / 601 | 294 / 441 / 540 | 64 / 408 / 306 | 5 | 5378 |
<!-- /fixed -->

Fixed publication left the host's normal activation and unfreeze
work intact. The direct median server interval rose from 146 to
393 µs and from 144 to 393 µs. The named collision work rose as well
in both profiled runs. This establishes a repeatable first-contact
cost for these supports. The largest collision burst was elsewhere.

### Work after publication

“Awake” counts physical bones reporting awake at the closing sample.
The last awake offset is relative to the final publication. Fixed
includes the subsequent 128 settling ticks. The last two columns
separate ticks with any awake bone from ticks with all six rigs
present and asleep.

<!-- fixed:closure -->
| Run | Path | Last publication | Peak awake | Last awake offset | Awake body-ticks | Steps active | Server active | Server all asleep |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | fixed | 575 | 14 | 51 | 3507 | 258 | 303 / 418 / 962 | 168 / 254 / 437 |
| D1 | ordinary | 170 | 28 | 53 | 3551 | 211 | 322 / 484 / 1537 | 168 / 322 / 1428 |
| D2 | fixed | 575 | 14 | 51 | 3507 | 258 | 308 / 425 / 743 | 165 / 266 / 803 |
| D2 | ordinary | 172 | 42 | 68 | 4013 | 225 | 381 / 596 / 1167 | 180 / 342 / 816 |
| P1 | fixed | 575 | 14 | 51 | 3507 | 258 | 312 / 476 / 965 | 205 / 620 / 1093 |
| P1 | ordinary | 175 | 28 | 68 | 3719 | 229 | 362 / 925 / 2295 | 145 / 233 / 356 |
| P2 | fixed | 575 | 14 | 51 | 3507 | 258 | 303 / 587 / 13548 | 162 / 276 / 1060 |
| P2 | ordinary | 170 | 28 | 53 | 3523 | 211 | 323 / 700 / 1202 | 148 / 226 / 310 |
<!-- /fixed -->

All four fixed observations recorded 3,507 awake body-ticks and the
last awake sample 51 ticks after the final publication. The ordinary
schedule reached 28–42 awake bones at once. Finishing the pending
queue still leaves physical work to pay on later ticks.

## 2360 physics and handoff

The 13-actor condition runs the same target path in a fresh arena.
Loaded retains six settled rigs in that physics space. Bare has no
saved rigs. Both have zero awake saved bones. Prefix totals, cycles
and switches use only the first 192 live-matched ticks. The full
distributions include all 288. The fixed order and prior warm-up
differ across conditions.

<!-- fixed:pressure -->
| Run | 13 actors | Prefix | Full server | Prefix server | Prefix sum | Main M cycles | Pool M cycles | Switches | Max awake |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | bare | 192 | 147 / 220 / 351 | 151 / 219 / 256 | 28124 | 52.11 | 248.84 | 407 | 0 |
| D1 | loaded | 192 | 169 / 235 / 778 | 168 / 235 / 772 | 32856 | 62.39 | 334.47 | 455 | 0 |
| D2 | bare | 192 | 174 / 286 / 4128 | 175 / 277 / 4128 | 39323 | 64.91 | 361.03 | 515 | 0 |
| D2 | loaded | 192 | 172 / 277 / 1002 | 167 / 250 / 785 | 34994 | 62.45 | 365.04 | 507 | 0 |
| P1 | bare | 192 | 160 / 237 / 753 | 161 / 237 / 753 | 32616 | 62.27 | 312.78 | 413 | 0 |
| P1 | loaded | 192 | 187 / 301 / 1485 | 192 / 306 / 1485 | 41400 | 73.69 | 425.02 | 608 | 0 |
| P2 | bare | 192 | 148 / 220 / 889 | 140 / 220 / 358 | 28096 | 51.09 | 227.65 | 400 | 0 |
| P2 | loaded | 192 | 156 / 257 / 839 | 159 / 264 / 486 | 32753 | 55.57 | 262.42 | 485 | 0 |
<!-- /fixed -->

The loaded prefix took 4,732 µs longer than bare in D1 and 4,329 µs
less in D2. Even the sign changed. There is no useful estimate of
a saving from removing settled bodies. A long server interval needs
neither a new body nor an awake saved bone.

### Same tick, different elapsed time

Each group below has matching motion and physical state hashes,
identical actor work counts and the same commands across the four
observations. The named job columns exist only in P1 and P2.
All worker counts cover the measured pool window. They include
other work scheduled on that pool.

<!-- fixed:matched -->
| Run | Block | Offset | Slides | Sweeps | Awake | Server | Main cycles | Pool cycles | Switches | FindCollisions | Job sum |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | bare | 38 | 26 | 13 | 0 | 161 | 347830 | 1953918 | 1 | — | — |
| D2 | bare | 38 | 26 | 13 | 0 | 4128 | 313090 | 3276257 | 4 | — | — |
| P1 | bare | 38 | 26 | 13 | 0 | 149 | 371382 | 1371874 | 0 | 0 | 39 |
| P2 | bare | 38 | 26 | 13 | 0 | 114 | 283612 | 927191 | 0 | 0 | 6 |
| D1 | fixed | 23 | 24 | 12 | 0 | 268 | 383002 | 1421747 | 1 | — | — |
| D2 | fixed | 23 | 24 | 12 | 0 | 202 | 479221 | 1663593 | 4 | — | — |
| P1 | fixed | 23 | 24 | 12 | 0 | 123 | 205014 | 1198999 | 1 | 12 | 68 |
| P2 | fixed | 23 | 24 | 12 | 0 | 2993 | 552991 | 1459980 | 2 | 0 | 23 |
| D1 | fixed | 194 | 20 | 8 | 14 | 387 | 488446 | 2377012 | 3 | — | — |
| D2 | fixed | 194 | 20 | 8 | 14 | 388 | 501444 | 2278744 | 6 | — | — |
| P1 | fixed | 194 | 20 | 8 | 14 | 428 | 706933 | 2416882 | 7 | 315 | 518 |
| P2 | fixed | 194 | 20 | 8 | 14 | 13548 | 1741597 | 11072657 | 19 | 3857 | 4457 |
<!-- /fixed -->

* At bare offset 38, D2 took **4.128 ms** with 313,090 main cycles
  and four switches. D1 took 0.161 ms with 347,830 cycles and one
  switch. Pool cycles rose from 1.954 to 3.276 million. The excess
  wall time cannot be charged solely to more main-thread execution.
  D2 has no job profiler. Borrowing P1's or P2's jobs for D2 would
  conceal that uncertainty.
* Fixed offset 23 is a closer match to the small named costs at
  2360. P2 spent **2.993 ms** in the window. Its largest named
  aggregate took 14 µs and all names summed to 23 µs. No saved bone
  was awake. The Jolt names leave an unobserved part of the window.
* Fixed offset 194 is the opposite case. With 14 bones awake,
  P2 reached **13.548 ms**, with 3.857 ms under FindCollisions,
  11.073 million pool cycles and 19 switches on the game thread.
  The other three runs spent 0.387–0.428 ms at this offset. The
  pending rig was being configured three ticks after the preceding
  rig's publication. Retain the spike. Its size does not predict
  the next activation.

### Every server interval over 2 ms

“Other runs” lists the same offset in the remaining runs in order.
Only events with matching state and work can support direct
comparisons. The two ordinary examples have variable publication
histories. “Excess” is the worker sample's outer duration beyond
the inner server span. The start and end scans are outside that
span. “Moved” means the endpoint logical CPU numbers differed.

<!-- fixed:stalls -->
| Run | Block | Offset | Awake | Server | Other runs | Main cycles | Pool cycles | Excess | Switches | Moved | Max name | Job sum |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D2 | bare | 38 | 0 | 4128 | 161 / 149 / 114 | 313090 | 3276257 | 29 | 4 | 1 | — | — |
| P1 | ordinary | 71 | 14 | 2106 | 313 / 369 / 451 | 759313 | 2255532 | 21 | 7 | 1 | 200 | 388 |
| P1 | ordinary | 82 | 14 | 2295 | 273 / 355 / 373 | 1173401 | 2490272 | 45 | 2 | 1 | 297 | 804 |
| P2 | fixed | 23 | 0 | 2993 | 268 / 202 / 123 | 552991 | 1459980 | 24 | 2 | 1 | 14 | 23 |
| P2 | fixed | 135 | 0 | 2262 | 230 / 166 / 180 | 395630 | 727628 | 29 | 5 | 1 | 3 | 8 |
| P2 | fixed | 194 | 14 | 13548 | 387 / 388 / 428 | 1741597 | 11072657 | 38 | 19 | 1 | 3857 | 4457 |
<!-- /fixed -->

<!-- fixed:cpus -->
| Run | Logical CPU | Ticks | Server | Over 1 ms | Over 2 ms | Over 3 ms |
| --- | --- | --- | --- | --- | --- | --- |
| D1 | same | 960 | 152 / 352 / 962 | 0 | 0 | 0 |
| D1 | different | 1068 | 188 / 388 / 1537 | 6 | 0 | 0 |
| D2 | same | 826 | 160 / 373 / 803 | 0 | 0 | 0 |
| D2 | different | 1202 | 191 / 474 / 4128 | 6 | 1 | 1 |
| P1 | same | 800 | 159 / 390 / 1502 | 3 | 0 | 0 |
| P1 | different | 1228 | 197 / 434 / 2295 | 8 | 2 | 0 |
| P2 | same | 949 | 148 / 353 / 1822 | 3 | 0 | 0 |
| P2 | different | 1079 | 182 / 449 / 13548 | 16 | 3 | 1 |
<!-- /fixed -->

All six windows over 2 ms changed processor. The endpoints also
differed on 4,571 other steps. A change does not establish a wait
reason. Identical endpoints can hide switches away and back. The
historical server at 2360 had 2,307,649 main cycles, four switches,
a CPU change and 448 µs of summed job names. The data support a
separate investigation of dispatch and synchronization. They cannot
assign a duration to a specific scheduler or engine wait.

## 3010 cleanup with a level roster

The [population controller](../addons/characters/runtime/zombie_population.gd)
can reject a pending character before it joins the resident list.
The fixture stages the real rig outside the timed interval. Hold keeps
it for one tick and discards it on the next. Discard also includes
immediate rejection of a fully prepared pending rig. Retire adds and
then removes a published extra actor through the
[host](../addons/characters/runtime/zombie_world.gd). Early rejection
removes a single unconfigured node. Each tick still integrates the
same 12 continuing actors.

The request interval measures the decision and queue operation.
The deletion interval runs from the first to the second sentinel's
pre-delete notification. Each full victim has 78 enumerated nodes,
16 collision shape nodes and 15 physical bones. Counts exclude
internal engine children. The hold control retains the victim
through the measured deletion pass.

<!-- fixed:queue -->
| Request | Count each | D1 queue | D2 queue | P1 queue | P2 queue | Median request | Median queue cycles |
| --- | --- | --- | --- | --- | --- | --- | --- |
| hold | 24 | 9 / 15 / 18 | 10 / 15 / 22 | 9 / 15 / 16 | 10 / 20 / 25 | 2 / 2 / 3 / 3 | 21500 / 25667 / 22412 / 24971 |
| reject_early | 24 | 24 / 30 / 31 | 28 / 49 / 68 | 24 / 34 / 34 | 27 / 48 / 53 | 12 / 13 / 14 / 14 | 59860 / 69806 / 59654 / 67109 |
| discard | 48 | 370 / 420 / 596 | 406 / 597 / 656 | 377 / 531 / 702 | 395 / 926 / 2189 | 14 / 16 / 16 / 17 | 920394 / 1011310 / 940278 / 968304 |
| retire | 24 | 326 / 457 / 460 | 364 / 552 / 699 | 352 / 560 / 621 | 348 / 675 / 766 | 11 / 12 / 14 / 13 | 813453 / 901425 / 878382 / 866853 |
<!-- /fixed -->

The direct runs spent a median **14 and 16 µs** requesting the full
pending discard, then **370 and 406 µs** in the queue. The held
controls spent 9 and 10 µs in the queue. Retiring a published rig
showed a similar cost. This explains how expensive disposal can
escape the roster count and the request timer.

The following rows identify the longest late-scene interval per
request type. “To signal” runs from the physics timer to the first
transform marker. “Before queue” continues to the first deletion
marker. “After queue” includes remaining completion, navigation,
deferred work and the opening worker scan. The node delta includes
the two sentinel deletions. The final count covers the whole
384-tick block and repeats for both rows.

<!-- fixed:scene -->
| Run | Request | Offset | Nodes Δ | Late scene | To signal | Before queue | Queue | After queue | Before cycles | Queue cycles | Block >1 ms |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | hold | 65 | -2 | 350 | 7 | 314 | 12 | 17 | 647598 | 28159 | 0 |
| D1 | discard | 114 | -81 | 873 | 6 | 449 | 396 | 22 | 952731 | 985315 | 0 |
| D2 | hold | 337 | -2 | 387 | 6 | 332 | 22 | 28 | 761118 | 53245 | 1 |
| D2 | discard | 21 | -81 | 949 | 10 | 319 | 595 | 25 | 798641 | 1481524 | 1 |
| P1 | hold | 353 | -2 | 340 | 6 | 297 | 16 | 21 | 742023 | 37728 | 1 |
| P1 | discard | 325 | -81 | 1301 | 167 | 401 | 702 | 31 | 925997 | 1655512 | 1 |
| P2 | hold | 289 | -2 | 2672 | 6 | 2623 | 25 | 18 | 630592 | 58811 | 11 |
| P2 | discard | 21 | -81 | 2578 | 10 | 333 | 2189 | 47 | 829247 | 5386406 | 11 |
<!-- /fixed -->

In P2, **2.189 ms** of actual queue time with 5,386,406 main cycles
at offset 21 is compatible with a costly hidden retirement. At offset
289 the held control spent **2.623 ms before the queue** with only
630,592 main cycles there, then 25 µs in the queue. Both were
profiled outliers. The direct full-discard maxima were 596 and
656 µs. The old 3010 trace measured 5,253,695 cycles across the
broader scene window, one switch and 13 µs of population callback.
It lacks a queue entry or identity. Keep both explanations open.

## Fixture totals and uncertainty

The fixture interval starts before the service call and ends on the
next process signal. This excludes fixture construction, scripted
target placement, sentinel preparation, hashing and reporting.
Normal world streaming, the real player, doors and live readiness
queries are absent. Costs include the in-step instrumentation.
The **3,000 µs** line is a scale reference. Only a complete gameplay
step can qualify M2. No FPS conversion enters these measurements.

<!-- fixed:envelope -->
| Block | Ticks | D1 | D2 | P1 | P2 | Over 3 ms in run order |
| --- | --- | --- | --- | --- | --- | --- |
| empty | 64 | 27 / 28 / 59 | 28 / 59 / 94 | 36 / 132 / 215 | 33 / 38 / 63 | 0 / 0 / 0 / 0 |
| fixed | 576 | 2521 / 4193 / 6274 | 2421 / 3906 / 7147 | 2799 / 4041 / 5669 | 2468 / 5527 / 19873 | 149 / 129 / 202 / 121 |
| settle | 128 | 2351 / 3179 / 3842 | 2216 / 2794 / 4343 | 3679 / 7500 / 9278 | 2410 / 3672 / 6261 | 8 / 4 / 89 / 14 |
| loaded | 288 | 2504 / 3360 / 4531 | 2754 / 4194 / 9935 | 3223 / 5336 / 7879 | 2486 / 3318 / 7222 | 35 / 96 / 185 / 34 |
| bare | 288 | 2090 / 2995 / 4096 | 2859 / 4549 / 10167 | 2515 / 3312 / 4142 | 2276 / 3075 / 6050 | 14 / 128 / 31 / 17 |
| cleanup | 384 | 2164 / 3491 / 4775 | 2418 / 3428 / 5438 | 2349 / 3220 / 5273 | 2536 / 4581 / 7094 | 38 / 56 / 35 / 109 |
| ordinary | 300 | 2370 / 3814 / 5746 | 3118 / 5316 / 7457 | 3716 / 5230 / 7790 | 2606 / 4468 / 6270 | 77 / 161 / 241 / 104 |
<!-- /fixed -->

Phase totals below are **ms per 2,028 ticks**. Service is the corpse
call or staged work. Lifetime is the separate request. Host is the
resident update. Callbacks run through the last physics callback,
then the first deferred marker, timer marker, late scene and server
complete the interval. These columns partition the same elapsed
time. The tail count retains only work after the closing physics
callback. It is an optimistic bound with all earlier work free.

<!-- fixed:totals -->
| Run | Service | Lifetime | Host | Callbacks | Defer | Timers | Late scene | Server | Total | Over 3 ms | Tail over 3 ms |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | 188.9 | 7.7 | 691.3 | 2898.2 | 251.7 | 6.4 | 465.0 | 408.7 | 4918.0 | 321 | 0 |
| D2 | 206.3 | 6.1 | 769.0 | 3279.1 | 282.3 | 7.6 | 527.2 | 447.6 | 5525.3 | 574 | 1 |
| P1 | 229.1 | 8.0 | 928.7 | 3546.9 | 289.8 | 8.7 | 540.0 | 451.6 | 6002.7 | 783 | 1 |
| P2 | 210.9 | 6.6 | 863.2 | 3094.9 | 254.4 | 6.6 | 473.1 | 437.9 | 5347.5 | 399 | 4 |
<!-- /fixed -->

The next table attributes the nested live-body timers and planning.
“µs each” is summed body time divided by integrated resident calls.
Move, intent, animation and ragdoll work are subsets of the body
timer. Planning is in the host. The callback interval also contains
other active nodes. The last column counts actual host plus callback
intervals alone crossing 3 ms, with service and lifetime excluded.

<!-- fixed:owners -->
| Run | Bodies | µs each | Body ms | Move ms | Intent ms | Anim ms | Ragdoll ms | Plan ms | Host M cycles | Callbacks M cycles | Delete M cycles | Host + callbacks >3 ms |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | 24144 | 112.5 | 2716.2 | 751.9 | 919.7 | 850.4 | 19.1 | 128.2 | 1661.2 | 6977.9 | 105.4 | 73 |
| D2 | 24144 | 127.2 | 3072.2 | 847.9 | 1053.6 | 952.6 | 24.1 | 143.8 | 1865.7 | 7892.5 | 124.8 | 156 |
| P1 | 24144 | 137.0 | 3308.2 | 892.4 | 1180.5 | 969.7 | 28.9 | 142.5 | 2250.8 | 8565.1 | 121.0 | 264 |
| P2 | 24144 | 120.2 | 2901.1 | 779.0 | 1018.6 | 873.5 | 23.4 | 129.7 | 1965.6 | 7336.7 | 121.8 | 137 |
<!-- /fixed -->

The two direct runs differed by 607.3 ms in aggregate elapsed time
and 253 deadline crossings on identical live outcomes. The ordinary
restore schedule adds physical variation. Direct and profiled results
overlap. There is no stable correction factor for profiler overhead.
No outliers were removed. The count of misses in these controls
cannot predict an improvement or define an acceptable miss rate.

### CPU and memory

System load is the busy proportion across logical processors during
each monitored process, including startup and shutdown. Main and
pool CPU totals use Windows thread accounting. This machine reported
scheduled CPU in 15.625 ms increments, so only aggregate totals are
useful. Pool CPU samples enclose just the server interval plus scan
overhead. They overlap the main thread. The engine static peak,
process peak working set and sampled private commit include test
setup and instrumentation. MiB uses 1,048,576 bytes.

<!-- fixed:resources -->
| Run | System busy | Main ms | Server main ms | Pool ms | Main M cycles | Server M cycles | Pool M cycles | Engine MiB | RSS MiB | Private MiB |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | 29.1% | 4703.1 | 265.6 | 1000.0 | 11549.2 | 684.1 | 3244.8 | 140.8 | 217.3 | 207.0 |
| D2 | 39.6% | 5390.6 | 375.0 | 1640.6 | 13001.5 | 754.3 | 3760.8 | 140.8 | 217.2 | 206.9 |
| P1 | 36.4% | 5656.2 | 406.2 | 1640.6 | 14150.5 | 746.3 | 3489.0 | 157.7 | 223.5 | 228.4 |
| P2 | 29.8% | 5031.2 | 281.2 | 1093.8 | 12265.1 | 686.8 | 3120.2 | 157.7 | 223.8 | 229.0 |
<!-- /fixed -->

The table below gives explicit allocation counts for physical bones
and installed collision shapes. Points count shape input points.
Objects and nodes show the sum of in-step net changes, with the
two known marker destructions per tick added back. Static memory
is the raw sum of in-step byte changes, including probes. “Max +B”
is the largest single measured increase. Private span is the range
of process private bytes sampled after each tick. These measurements
do not count every allocator call or measure transient allocation
churn. The compiler and allocator were left unchanged.

<!-- fixed:allocations -->
| Run | Block | Bones | Shapes | Points | Peak awake | Objects Δ | Nodes Δ | Static Δ B | Max +B | Private span B |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | fixed | 81 | 246 | 32788 | 14 | 973 | 621 | 4500498 | 251076 | 10371072 |
| D1 | ordinary | 81 | 246 | 32788 | 28 | 987 | 621 | 4844398 | 174360 | 2723840 |
| D2 | fixed | 81 | 246 | 32788 | 14 | 973 | 621 | 4497770 | 251076 | 10678272 |
| D2 | ordinary | 81 | 246 | 32788 | 42 | 959 | 621 | 4833966 | 174360 | 1785856 |
| P1 | fixed | 81 | 246 | 32788 | 14 | 973 | 621 | 3274767 | 251076 | 10309632 |
| P1 | ordinary | 81 | 246 | 32788 | 28 | 973 | 621 | 4196686 | 173144 | 2048000 |
| P2 | fixed | 81 | 246 | 32788 | 14 | 973 | 621 | 3264075 | 245908 | 10018816 |
| P2 | ordinary | 81 | 246 | 32788 | 28 | 973 | 621 | 4181225 | 173480 | 6684672 |
<!-- /fixed -->

### What the probes can resolve

The 10 MHz high-resolution counter supplies elapsed time. Main and
worker cycle counts come from
[QueryThreadCycleTime](https://learn.microsoft.com/en-us/windows/win32/api/realtimeapiset/nf-realtimeapiset-querythreadcycletime)
and scheduled CPU from
[GetThreadTimes](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-getthreadtimes).
A discovery group sampled 12 distinct worker threads in each game
process before the timed sequence. It opens handles only to those
threads. The same process registered dispatch counts on its game
thread. Nothing changed system power or priorities.

<!-- fixed:probes -->
| Run | Workers | Main marker | Pool scan | Pool excess | Busy cycles | Delay cycles | Delay switches | Worker probe M cycles |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | 12 | 0.6 / 1.3 / 9.8 | 3.9 / 4.7 / 7.7 | 18 / 53 / 1456 | 7209016 | 113507 | 1 | 66.4 |
| D2 | 12 | 0.6 / 0.6 / 6.9 | 3.8 / 3.8 / 26.1 | 19 / 32 / 620 | 6837218 | 45892 | 1 | 59.9 |
| P1 | 12 | 0.8 / 1.0 / 9.7 | 4.3 / 4.5 / 39.4 | 20 / 35 / 1577 | 6720967 | 67066 | 1 | 60.4 |
| P2 | 12 | 0.6 / 0.7 / 7.5 | 3.8 / 3.9 / 19.0 | 18 / 77 / 2929 | 7470570 | 22488 | 1 | 60.6 |
<!-- /fixed -->

The first two triples give calibration readings 64, 122 and 128 of
128 sorted samples. Main is the spacing between successive counter
reads. Pool scan measures the inner query range. Pool excess shows
the wider interval actually needed for both scans, including the
sampling bridge and any stalls. It reached 2.929 ms in P2. The six
long server intervals had only 21–45 µs of excess. No estimated
overhead was subtracted. The busy, delay and worker probes are
separate calibration work. Wait indicators record dispatch evidence
and carry no per-wait duration.

The [4.7.2 scene loop](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/main/scene_tree.cpp#L596-L624)
runs timers, tweens, transform notifications, deletion and idle
callbacks. The transform list
[prepends dirty nodes](https://github.com/godotengine/godot/blob/4.7.2-stable/core/templates/self_list.h#L42-L56).
Our timer dirties the sentinel late. The interval after its
notification includes the rest of the transform flush up to the
[deletion markers](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/main/scene_tree.cpp#L1514-L1530).
It cannot isolate each transform or exclude scheduling stalls.
The [outer engine loop](https://github.com/godotengine/godot/blob/4.7.2-stable/main/main.cpp#L4649-L4691)
runs navigation and a message flush before the two physics servers
and handoff. The final window includes all intervening work.

The [Jolt debug profiler](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.cpp#L38-L54)
accumulates elapsed job execution by name. Jobs may overlap and
be interrupted. These values cannot be added to wall time or
subtracted to derive waiting. The
[next query flush](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/jolt_physics_server_3d.cpp#L1530-L1553)
reports the preceding step. The same source returns zero for the
generic process counters. The probes instead counted actual rigs,
shapes, slide collisions, awake bodies and service operations.

## Architecture and return gate

**Close this diagnostic. Preserve the final attempt.** These
controls identify where to invest without testing another version
of the simulation. Keep the existing
[ordered update and lifetime design](RUNTIME_SIMULATION_ATTRIBUTION.md#architecture-decision).
The next proposal needs to resolve four specific dependencies.

1. **Prepare the actual collision representation.** Scope immutable
   work to a validated pose, geometry revision, missing-part mask,
   scale and collision parameters. Bound the outstanding bytes and
   age. Price the main-thread shape installs, joint restoration,
   activation and subsequent contacts explicitly. A worker-only
   cloud change has no demonstrated saving for these records. Keep
   the same ready tick, transforms, contacts, joint order and loot
   visibility. An invalid entry follows the exact path.
2. **Own an actor from construction through final destruction.**
   Track the identity even when admission fails or replacement keeps
   the roster level. A reusable inactive rig would need a bounded
   inventory, reset and cancellation contract. Account for all 78
   enumerated hierarchy nodes, internal children, animation, physics,
   signal and navigation ownership and high-water memory. Preserve
   immediate logical removal and the absence of stale contacts.
   Measure actual drains. An idle-frame deletion backlog does not
   meet the deadline.
3. **Account through physics completion.** A proposal must separate
   job enqueue, worker start and finish, game-thread wait, 3D and
   2D steps and the final handoff on a common timebase. Preserve
   the actual scheduling policy and physics fidelity unless a
   separately justified design establishes parity. The present data
   do not show a bound for that remaining interval. Thread affinity,
   worker-count or power changes have no basis in these observations.
4. **Fit the ordered actor work and the rest of the tick together.**
   Name which state, intent, motion, animation, readiness, lifetime
   and engine costs disappear on each of the three original paths.
   Supply upper bounds for the remaining work, including publication,
   invalidation, synchronization, single steps and catch-up. Do not
   sum independent medians, assume a free server or transfer costs
   to another frame.

**Return only** with a credible end-to-end prediction at or below
3,000 µs, a source and hardware plan that can hold the comparison
limits under the approved policy and the unchanged
[round protocol](RUNTIME_SIMULATION_STEP.md#round-one-protocol).
Freeze the revision, workload and run counts before entering the
last attempt. Require exact fixed-work outcomes, naturally serviced
behavior, full resource and queue evidence, both gameplay routes
and separate unprofiled results. Record the attempt on entry.
A valid miss stops that comparison. No third attempt or dependent
milestone is authorized by this study.

## Reproduction and limits

The four receipts share revision `864d2a47` plus recorded local
inputs. The 384-file inventory includes runtime actors, test and
tools, native binaries and relevant imported character assets.
The combined identity is `141407937d8e`. The engine is
`12310c74bdda`, test `64a167c4cff5`, debug meter
`dcd7d8a0ae92`, Wild Forest `7ea99014b9fe` and its
`zombie_corpses_v1` section `69f8e9c26a0c`. Each
fixture has a fresh process and in-memory setup. Blocks within
a process share warm caches. The four-step dynamics warm-up is
removed before the empty control. P1 and P2 each supplied
2,030 contiguous job frames, including two unmeasured setup
steps. The reader pairs them one-to-one with the 2,028 measured
ticks and retains the two other entries in the receipt.

From `TerraForest`, these commands verify the report or inspect an
individual row without launching Godot. The reader pins both the
receipt and console bytes, including logs already in cold storage.
The `server` field is µs, `server_cpu` coarse CPU µs and
`server_cycles` a raw count. Report verification is independent
of a pass at the gameplay gate.

```powershell
py -3 -B tools/analyze_fixed_simulation.py check
py -3 -B tools/analyze_fixed_simulation.py report
py -3 -B tools/analyze_fixed_simulation.py inspect reports/checks/20261216T073059087559Z --block bare --offset 38
py -3 -B tools/analyze_fixed_simulation.py inspect reports/checks/20261216T073209700616Z --block cleanup --offset 21
py -3 -B tools/test_analyze_fixed_simulation.py
```

Historical data collection commands follow. They are for
reproducibility. The four accepted observations end this study.
The collector requires the **local, uncommitted** diagnostic
sources, the same engine, saved data and development environment.

```powershell
py -3 -B tools/build_fixed_step_meter.py
py -3 -B tools/run_fixed_simulation.py calibrate
py -3 -B tools/run_fixed_simulation.py observe
```

The local files are `tests/fixed_simulation_cost.gd`,
`addons/tf_runtime/engine/fixed_step_meter.hpp`,
`tools/build_fixed_step_meter.py` and `tools/run_fixed_simulation.py`
with local support in `tools/run_godot_check.py`,
`tools/maintain_homestead_captures.py`,
`tools/simulation_conditions.py` and `tools/simulation_job_frames.py`.
The isolated meter uses the existing pinned native SDK. Its
[storage lifecycle](DEVELOPMENT_RETENTION.md#fixed-simulation-costs-2026-12-16)
keeps two ordinary ready captures plus pins.

### Excluded evidence and checks

* [Setup rejection](../reports/checks/20261216T072135531729Z/run.json).
  Godot consumes the engine fixed-delta option during startup.
  Verify the protected command and resulting cadence directly.
* [Incomplete profiler calibration](../reports/checks/20261216T072310116507Z/run.json).
  Static startup produced no registered job names. Add a dynamic
  warm-up before the window. The [first short calibration](../reports/checks/20261216T072500332096Z/run.json)
  then passed for a single fixed slot.
* [Rejected partial sequence](../reports/checks/20261216T072654032707Z/run.json).
  Fixed padding omitted the admission countdown and the next pose
  was missing at offset 126. Restore elapsed simulation time on
  padding and single-hull ticks, require an opened pending slot
  and check all six before measuring. The
  [expanded calibration](../reports/checks/20261216T072813069802Z/run.json)
  validated 998 profiler ticks with no missing identity. No timing
  from the failed or calibration receipts enters the tables.
* The launch audit initially rejected redundant render-mode fields
  in receipt construction. The headless launcher now records the
  protected runner result. Its offline test uses a literal receipt.
  The launch audit passed after correction. The broader suite
  passed 369 tests with one skipped Windows symlink check.
  All 1,954 project scripts compiled on the private desktop.

Original AI-assisted 0BSD measurement and verification code.
CC0-1.0 report. Existing Godot, Jolt and Windows APIs were consulted
as references. No new dependency, imported code, asset, permission
exception or installed binary. No runtime, save, power, firmware,
graphics, occlusion or driver changes.
