<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2.5 Restore, suspend and wake

17 December 2026 · [Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap) ·
[Implementation contract](RUNTIME_IMPLEMENTATION_PLAN.md#m25-restore-suspend-and-wake) ·
[Local evidence](DEVELOPMENT_RETENTION.md#resident-recovery-2026-12-16)

**Historical reference.** The [subsequent M2.5 decision](RUNTIME_M2_AUTHORITY.md)
supersedes the process-frame clock and first-reported support choice
for the new opt-in implementation. The controls and measurements below
remain the original evidence.

**Adoption blocked.** A single world now owns the saved actor, suspension
state and completed contact record in the local game. The two fixed runs
repeat the same preparation work, publication step and ordered records.
The previous controls disagree with one another. The fixed schedule
changes when the actor can first be seen and searched. The old raw
contact reports also differ. Preparation still exceeds its allowance.

Keep the local switch off. **M2 remains at one of two attempts used.**
This component cannot qualify a 3 ms step. It earns no time against the
[upper bounds on due work](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt).

## Ownership in the game

```text
native save store ── identity, missing parts, exact pose
       │
       ▼
hidden request ── configure ── restore pose ── fit shapes ── validate
       │              │             │              │            │
       └──────────────┴─────────────┴──────────────┴────────────┤
                    invalid → cancel → dispose                  │ valid
                                                                ▼
                                             one physical transfer
                                                  │
                              suspend             ▼       physics finishes
                  frozen ◀──────────────────── active ─────▶ ordered record
                     │                           ▲           world, actor,
                     └── wake surviving bodies ──┘           generation, tick

              retirement → stop readers → confirm disposal → release
```

The [store host](../addons/player_runtime/corpse_loot.gd) keeps the
existing half-second poll, 80 m entry, 96 m exit, terrain check, one
pending request and 12 active bodies. Each admitted request reserves
one generation from the world. The native table has 32 slots shared
with live and retiring actors. If a slot is unavailable the original
controller owns that entire admission. There were no misses in the
measured owner. A released slot cannot make an earlier token valid.

* **Prepare.** Keep the pending actor invisible, unsearchable and unable
  to move or collide. Check eligibility even after spending the current
  draw's work. Advance by one operation per process frame, with the
  original 750 µs target. Preserve the existing controller's skinning,
  hand segments, collision points, margins and deferred pose capture.
  The head's engine resource construction runs on the world thread as
  a distinct operation. Time a slow call in full. A completed worker
  or a stopwatch reading cannot choose the publication frame.
* **Publish.** Match the exact source fields and store, actor, world,
  space and generation. Verify the restored pose, velocity, anatomy,
  surviving body identities, shape bindings and inactive simulator.
  The controller installs the transforms before restoring the joints.
  Adopt that transfer, wake once, expose to loot and show. No second
  logical death, first impulse or intermediate solve. Invalidation
  discards hidden work and requires a fresh admission.
* **Suspend.** Resolve the whole rig before changing any mode. Capture
  the server's mode and linear and angular velocity for every member
  before the first body becomes static. Retain the bodies and joints.
  The script metadata is a compatibility view. The native record is
  authoritative. Keep the existing separate owner for detached groups.
* **Wake.** Validate the remaining members and space before writing.
  Skip a removed limb. Reject a replacement under the old identity.
  A repeated availability notification has no effect. During suspension
  the previous record keeps its old tick and a frozen flag. Wake makes
  it unreadable until the next completed result. An edit during active
  simulation changes membership in that next result without dropping it.
* **Finish.** The world receives the result on the process or following
  physics boundary. The last callback cannot certify engine completion.
  Verify actual disposal before recycling the generation. The [world
  step](RUNTIME_IMPLEMENTATION_PLAN.md#world-step) still charges the
  entire enclosing interval.

The local files are `addons/characters/runtime/resident_recovery.gd`,
`resident_recovery.hpp`, `resident_driver.gd`, `resident_world_binding.hpp`,
the [controller](../addons/characters/runtime/zombie.gd) and the store
host. The [retained owner](DEVELOPMENT_RETENTION.md#resident-recovery-2026-12-16)
includes the sources and isolated build. The archive is local. The switch
requires the debug resident path. No new dependency, engine patch, save
format or network message was introduced. The [character network
boundary](RUNTIME_DECISIONS.md#network-boundary-for-characters) keeps
these contact records, handles and velocities local.

## Which contacts differed

The [M2.4 captures](RUNTIME_M2_INTEGRATION.md#cost-and-correctness) have
hashes for position, normal and the two shape indices in original order.
The new check records the actual values. The [offline reader](../tools/analyze_resident_recovery.py)
encodes those four fields in the original two formats and checks every
new sample against its independent game hash.

For the old captures, the first pre-change observation reproduces both old
live controls and two of the three old restored sequences. For the other
samples, testing ordered selections from the wider observation gave the
following matches. The reader keeps those indices as evidence. It
reconstructs **all 180 old hashes** across three processes and also
checks the recorded actor poses, save hashes and handoff hashes. No selection
indices enter the game. The hashes cannot prove which additional
contacts existed in an earlier solve, a collider identity they never
included or the order of underlying jobs.

| Original discrepancy | Member | Verified difference in the original fields |
|---|---|---|
| Live ticks 134 and 137–139 | Left foot, bone 4 | One point differs on each tick. |
| Live ticks 135–136 and 140–142 | Left foot, bone 4 | Same points in another order. |
| Restored observations 0–5 | Left hand, bone 16 and right thigh, bone 6 | Three entries differ on the hand and one on the thigh per observation. |
| Restored observations 6–8 | Left thigh, bone 2 | One different entry per observation. |

Every affected member reported four points, the limit set in
[the original anatomy](../addons/world_runtime/native/zombie_anatomy.cpp).
In Godot 4.7.2, [Jolt submits contacts per shape pair](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_contact_listener_3d.cpp#L411-L432)
and [the receiving body selects entries within its report capacity](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/objects/jolt_body_3d.cpp#L759-L817).
A four-entry consumer cannot recover a discarded entry by sorting.
Retain the original failed checks even when the new protocol is stable.

### Ordered results and limits

Keep contact reporting positive throughout. A single-shape member now
reserves 180 engine entries. Each 16-shape hand reserves 960. The rule
is four times 45 potential opposing shapes per local shape, capped by
the whole record. This reserves 4,260 engine entries for a complete rig.
It is a measured capacity policy, with no universal guarantee for
terrain, overlapping bodies or future rigs. Each physical actor shares **960
entries across all members** in a separate native array.

Each occurrence retains the local collider handle, relative peer class
or member, both shape indices, both positions, normal, both point
velocities and impulse. The game preserves member order and sorts each
member's complete list lexicographically by the 21 unsigned 32-bit words.
All six vectors preserve their exact bit patterns. Keep duplicate entries.
The comparison excludes process-local handles. The test checks each
handle in its own world before comparing runs. If two otherwise equal
points come from different terrain bodies, order them by the existing
[terrain patch key](../addons/volumetric_terrain/terrain_stream.gd).
A filled report, a filled shared array or an indistinguishable pair of
different owners marks the entire record incomplete. No partial
delivery, extra solve or silent truncation is permitted.

The controller's support, rest and impact consumers still read the
[direct state](../addons/world_runtime/native/zombie_rest_body.cpp) at
their existing points, now with the wider input. The world exposes the
ordered copy at completion. Those are different consumers. Equality of
the new records does not establish equivalence of the old gameplay
decisions. Capture the old raw fingerprints, original order of the
wide observations and the new game records separately.

## Streamed game and failure checks

The protected forest scene starts a temporary game, disables automatic
population and drives the real player and one body. It exercises three
walks, landing, a pause under the player, explicit wakes, three physical
pushes and return to rest. The extended check takes the 1,328-byte native
snapshot, retires the first generation, reloads through the normal loot
host, checks searchability and repeats suspension, wake and disposal.
The harness supplies the updates. It exercises no normal save writes.

| Check | Observation | Decision |
|---|---|---|
| First owner | 64 entries per body covered the flat fixture. Real terrain filled the report. 3,270 incomplete records and four failed assertions. | Reject. Retain the failure. |
| Independent input, 4,650 observations | The right hand needed 131, pelvis 96 and whole rig 317 at peak. No body filled the separate 2,880-entry diagnostic limit. | Size input separately from the shared result. |
| Wake and edit | Reading immediately after wake exposed an old result. An active removal invalidated one new result. | Invalidate at wake and rebuild from the next validated membership. Both failures reproduced before correction and passed afterward. |
| Shared result | No clipping or capacity failures. Three otherwise identical points came from distinct colliders. | Reject ambiguous order. Use the existing spatial identity at a terrain seam. |
| Corrected world | 52 checks passed. All 4,640 active results complete, 15 paused observations, 783,159 points. Three ties resolved between patches `(784,1312,16)` and `(800,1312,16)`. | Two generations released. No unresolved tie, overflow or stale read. |

All 15 interaction summaries matched the independent wider input and the
intermediate shared array. All 14 joints survived. The maximum measured
anchor error was 0.05214 m and all 15 bodies settled. The three push
counts were 20, 125 and 231. The earlier M2.4 game check reported 18,
178 and 238. None of its 15 summaries matched exactly. These real-world
runs use the ordinary process schedule and a temporary scene. Treat them
as functional checks. Timing and the wider input both differ, so the
evidence cannot assign causality or establish original-world parity.

The world's 73 work grants included nine over 750 µs and a maximum of
2.816 ms **inside preparation alone**. Native collection took 311.402 ms
summed over the 4,640 active observations, about 67.1 µs per active
rig observation, with a 741 µs maximum. Its three freezes and three wakes used
317 and 264 µs in total respectively. The counter covers one simultaneous
rig. The native rig and reserved point array use 101,000 bytes per full
physical actor, excluding engine storage, dynamic strings, allocation
overhead and on-demand copies. Peak process private commit was 1,479,192,576
bytes. No rendered pass, GPU interval or full-roster bound was measured.

## Fixed workload and results

Use the original 60 Hz headless resident workload and the same Steam
Godot 4.7.2 engine, Jolt, AC and Legion Quiet Mode. The fixed series
records the power plan during every process. No rendered run, change
to the laptop or performance round. The protected runner checks the
engine, native build, script, runtime inputs and commands before and
after each run. Each process uses a private desktop and temporary state.

* A1 and A2 run the M2.4 path without recovery.
* W1 and W2 run the control with wider positive reporting before the
  first solve. This isolates what reaching the old contact limit hides.
* B1 and B2 enable the new owner with the same wider reporting. The
  harness checks the game's ordered record against a separate direct
  read of that same step, including every local collider handle.

Each process covers 160 live observations and release, 273 living turns,
616 slides, replacement of 40 draw instances, death at 112, suspend at
130, wake at 133, cancellation, replacement and 12 restored observations.
All six match on motion, solver poses, events, identity, exact save
bytes, shape handoff and release. The save hash begins `5aebded754ee`
and handoff begins `3270fd29de6b`. The two corrected runs also exercise
loss of support after sampling, a changed source just before publication,
an edited hidden pose, an absent hand at admission, another hand removed
while frozen, an active edit, repeated availability calls and stale
generations. Each ended with eight admissions and releases, four
cancellations and two restored actors. No reader or pending request remained.

**Contact results.** The final two A runs reproduce the two historical
live sequences independently. They differ in nine live and thirteen
restored member reports. Every original point in those controls is
present in each wider observation on the corresponding sample, including
duplicates. W and B agree on all point values and multiplicities across
900 member observations per run. Engine order still varies. The two
B runs have 15 restored reports in different raw order, yet all 60
ordered results including their tick and frozen state match. Of these,
54 are fresh and six carry a previous observation through suspension.

**Delivery.** Offset 0 admits the first request, 1 withdraws support and
2 offers the same bytes again. A1 and A2 publish at 59 and 71. They
have 42 and 51 repeated pending-hull states with no visible progress.
Their slices also group different amounts of work based on elapsed time.
B uses 24 configuration operations, one pose restore, 13 regular installs,
32 hand segment installs, one head sample, one head build and one
publication. Both publish at 75, later than A1 by 16 steps and A2 by
four. No waiting for a particular offset is coded into the game.
The number of process opportunities is deterministic for this input.
Catch-up frames still check safety on each eligible physics tick and
spend at most one grant per process frame. At a different cadence those
opportunities can land on different physics ticks.

### Reading the tables

Offsets start at zero. Service covers the host call and its readiness,
validation and other work. Count the calls over 750 µs from offset 3
through publication. This interval encloses the grant. It cannot
attribute every overrun to the inner work. Hull pending counts states
after service, including sample and build on B. Peak points refers to
a single body. Live and saved totals include repeated suspended reads.

Event times are milliseconds. Request measures the host call at 2.
Other event columns span the corresponding physics-to-process interval,
including measurement work inside it. The live interval includes
admission, and reload includes inspection of the handoff at publication.
Never add the nested host or native timers to those windows. The
on-demand evidence encoding after a window is excluded. Worker CPU
covers the observed pool. Windows CPU accounting can record zero
for a short sample even with nonzero cycles. Node, static memory and
object deltas are net changes. Allocation churn and total Jolt storage
are unresolved. Peaks include the diagnostic buffers and both stages.
The functional challenges follow the main series.

Each raw comparison lists **identical / reordered only / strict
superset / changed with loss**. These columns count member observations.
The live columns sum to 720 and the restored columns to 180.
The last column compares the actual typed records only where both
runs produced them. A dash means no such comparison exists.

<!-- resident-recovery -->
| Run | Publish | Service calls 3 to publish | Hull pending | Live / saved / peak points | Over 750 µs | Max service ms | At offset |
|---|---|---|---|---|---|---|---|
| A1 | 59 | 57 | 43 | 1258 / 532 / 4 | 11 | 1.8565 | 8 |
| A2 | 71 | 69 | 52 | 1258 / 532 / 4 | 15 | 1.8917 | 8 |
| W1 | 59 | 57 | 42 | 2310 / 1189 / 43 | 11 | 1.6063 | 8 |
| W2 | 26 | 24 | 8 | 2310 / 1189 / 43 | 13 | 1.3508 | 20 |
| B1 | 75 | 73 | 2 | 2310 / 1189 / 43 | 5 | 2.0336 | 31 |
| B2 | 75 | 73 | 2 | 2310 / 1189 / 43 | 7 | 2.8412 | 31 |

| Run | Admit live | Die | Suspend | Wake | Cancel | Request | Publish | Freeze save | Wake save | Release |
|---|---|---|---|---|---|---|---|---|---|---|
| A1 | 24.9694 | 12.7816 | 0.4266 | 0.6003 | 0.0778 | 0.0955 | 2.1318 | 0.1507 | 0.4938 | 0.5474 |
| A2 | 29.7536 | 13.0685 | 0.5173 | 0.6175 | 0.0627 | 0.0708 | 2.4702 | 0.1768 | 2.4474 | 0.8225 |
| W1 | 28.5683 | 11.3419 | 0.4528 | 0.6574 | 0.0555 | 0.0629 | 1.7710 | 0.1436 | 0.4257 | 0.5011 |
| W2 | 21.9668 | 14.0124 | 0.5171 | 0.5436 | 0.0778 | 0.0883 | 2.2118 | 0.8247 | 0.5416 | 2.7533 |
| B1 | 20.0386 | 10.8237 | 0.4759 | 0.6686 | 0.1061 | 0.1534 | 2.4671 | 0.2049 | 0.5988 | 0.5730 |
| B2 | 20.5077 | 10.4801 | 0.6046 | 0.7139 | 0.0834 | 0.1380 | 1.9416 | 0.1445 | 0.4738 | 0.7909 |

| Run | Live ms | Reload ms | Within reload, host ms | Live / reload max ms | Over 3 ms, live / reload |
|---|---|---|---|---|---|
| A1 | 137.7186 | 21.4209 | 15.3669 | 24.9694 / 2.1318 | 2 / 0 |
| A2 | 145.2462 | 29.7722 | 19.1625 | 29.7536 / 2.4702 | 2 / 0 |
| W1 | 124.9717 | 20.4188 | 14.8282 | 28.5683 / 1.7710 | 2 / 0 |
| W2 | 144.9849 | 26.5537 | 17.8265 | 21.9668 / 2.7533 | 4 / 0 |
| B1 | 119.7922 | 29.3605 | 21.1656 | 20.0386 / 2.4671 | 2 / 0 |
| B2 | 114.4298 | 30.5379 | 22.9330 | 20.5077 / 2.9237 | 2 / 0 |

| Run | Interval | Main / worker Mcycles | Main / worker CPU ms | Net nodes / bytes / objects | Process / engine peak MiB |
|---|---|---|---|---|---|
| A1 | live | 309.730 / 305.134 | 140.625 / 0.000 | 0 / 1,777,728 / 77 | 210.10 / 141.93 |
| A1 | restore | 51.016 / 25.392 | 31.250 / 0.000 | — | — |
| A1 | service | 38.318 / 2.508 | 15.625 / 0.000 | 110 / 758,731 / 158 | — |
| A2 | live | 334.217 / 303.368 | 156.250 / 296.875 | 0 / 1,778,880 / 77 | 210.11 / 141.93 |
| A2 | restore | 63.356 / 25.927 | 31.250 / 0.000 | — | — |
| A2 | service | 45.975 / 3.428 | 15.625 / 0.000 | 110 / 1,472,475 / 158 | — |
| W1 | live | 273.471 / 267.561 | 140.625 / 156.250 | 0 / 1,778,880 / 77 | 210.52 / 141.93 |
| W1 | restore | 49.116 / 21.623 | 15.625 / 0.000 | — | — |
| W1 | service | 36.931 / 2.312 | 15.625 / 0.000 | 110 / -97,069 / 158 | — |
| W2 | live | 312.701 / 320.175 | 125.000 / 0.000 | 0 / 1,777,728 / 77 | 210.96 / 141.93 |
| W2 | restore | 56.805 / 26.188 | 15.625 / 0.000 | — | — |
| W2 | service | 43.031 / 2.420 | 15.625 / 0.000 | 110 / 1,371,107 / 159 | — |
| B1 | live | 281.472 / 435.781 | 125.000 / 125.000 | 0 / 1,790,832 / 92 | 212.33 / 141.93 |
| B1 | restore | 70.227 / 25.116 | 31.250 / 0.000 | — | — |
| B1 | service | 52.705 / 0.000 | 31.250 / 0.000 | 110 / 1,347,939 / 159 | — |
| B2 | live | 265.454 / 249.758 | 93.750 / 0.000 | 0 / 1,782,768 / 92 | 211.91 / 141.93 |
| B2 | restore | 73.000 / 17.295 | 46.875 / 46.875 | — | — |
| B2 | service | 57.004 / 0.000 | 15.625 / 0.000 | 110 / 1,347,939 / 159 | — |

| Run | Fresh frames / points | Peak per rig | Contact total / peak µs | Freeze / wake total µs | Head build µs | Additional functional steps | Working memory per rig B |
|---|---|---|---|---|---|---|---|
| B1 | 54 / 3,148 | 147 | 1,542 / 107 | 185 / 120 | 1,975 | 233 | 101,000 |
| B2 | 54 / 3,148 | 147 | 1,303 / 55 | 248 / 104 | 2,717 | 233 | 101,000 |

| Pair | Raw live | Raw restored | First visible | Service phases | Ordered game packets |
|---|---|---|---|---|---|
| A1 / A2 | 711 / 5 / 0 / 4 | 167 / 3 / 0 / 10 | Differ | Differ | — |
| A1 / W1 | 587 / 0 / 133 / 0 | 103 / 0 / 77 / 0 | Same | Differ | — |
| A1 / W2 | 584 / 3 / 133 / 0 | 103 / 0 / 77 / 0 | Differ | Differ | — |
| A1 / B1 | 587 / 0 / 133 / 0 | 103 / 0 / 77 / 0 | Differ | Differ | — |
| A1 / B2 | 587 / 0 / 133 / 0 | 103 / 0 / 77 / 0 | Differ | Differ | — |
| A2 / W1 | 584 / 3 / 133 / 0 | 100 / 3 / 77 / 0 | Differ | Differ | — |
| A2 / W2 | 587 / 0 / 133 / 0 | 100 / 3 / 77 / 0 | Differ | Differ | — |
| A2 / B1 | 584 / 3 / 133 / 0 | 100 / 3 / 77 / 0 | Differ | Differ | — |
| A2 / B2 | 584 / 3 / 133 / 0 | 100 / 3 / 77 / 0 | Differ | Differ | — |
| W1 / W2 | 711 / 9 / 0 / 0 | 168 / 12 / 0 / 0 | Differ | Differ | — |
| W1 / B1 | 720 / 0 / 0 / 0 | 180 / 0 / 0 / 0 | Differ | Differ | — |
| W1 / B2 | 720 / 0 / 0 / 0 | 165 / 15 / 0 / 0 | Differ | Differ | — |
| W2 / B1 | 711 / 9 / 0 / 0 | 168 / 12 / 0 / 0 | Differ | Differ | — |
| W2 / B2 | 711 / 9 / 0 / 0 | 177 / 3 / 0 / 0 | Differ | Differ | — |
| B1 / B2 | 720 / 0 / 0 / 0 | 165 / 15 / 0 / 0 | Same | Same | Same |
<!-- /resident-recovery -->

### What the cost permits

* The main reload sequences, including cancellation and release, each
  stayed below 3 ms per step. B1's maximum was 2.4671 ms at publication.
  B2's maximum was 2.9237 ms at the head build. In the **separate**
  233-step functional challenges the maxima were 3.1950 and 2.1517 ms.
  The first had one miss at offset 131. Those steps include extra test
  work and deliberate invalidations. Keep the miss visible.
* Service at offsets 3 through publication averaged 252.7 and 261.0 µs
  per call on A, 272.9 and 301.8 µs on B. Each B performed 73 calls.
  Both exceeded 750 µs on animation setup, shape installation, head
  construction and publication. Even the inner head build alone exceeded
  this target by 1.225 and 1.967 ms. Its result is needed before
  publication. Waiting for the old worker again would reintroduce
  variable delivery.
* The two A reload totals differ by 8.3513 ms and 12,340,221 main-thread
  cycles. For host work the differences are 3.7956 ms and 7,656,738
  cycles. Both B host totals exceed the larger A total. The workloads
  have different lengths and output. Those spreads show the resolution
  of this check, with no credible claim of a speedup or cost neutrality.
  The live totals also include different contact coverage.
* Live admission and the death step both exceeded 3 ms in each B.
  Even removing the full **maximum** one-rig contact interval from each
  death on paper would leave 10.7167 and 10.4251 ms. The real deadline
  also includes scene work and handoff. No combination of these component
  timings qualifies either route.

## Decision and return condition

The new owner removes the worker race from publication and delivers
repeatable full records in the fixed scene. **Legacy equivalence remains
open.** One deterministic result cannot equal two different control
timelines or two different ordered selections for the same input.
Keep the existing gate. Never pick a favorable control or count an
extra preparation frame as free.

Return to M2.5 only with a design that establishes the due tick from
authoritative input, establishes the original consumer's contact
selection before truncation, and fits the entire cold transition and
its preparation allowance. Any proposed change to observable behavior
needs a separate decision and a new reference. Until then keep this
version local and opt-in. The [remaining comparison](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
still requires equivalent outcomes on all retained schedules, bounded
completion on both routes and no overdue work. No M2.6 implementation
or scored attempt was started.

## Reproduce

From `TerraForest/` with the [local files and receipts](DEVELOPMENT_RETENTION.md#resident-recovery-2026-12-16)
in place, the first two commands only read retained evidence. The other
commands use the isolated build and protected runner. The world commands
require a temporary private desktop on Windows.

```text
python -B tools/analyze_resident_recovery.py --check
python -B tools/analyze_resident_recovery.py --stage controls --tables
python -B tools/build_resident_world.py
python -B tools/run_resident_world_step.py recovery
python -B tools/run_godot_check.py zombie_ragdoll_reactivation --headless --timeout 225 --require "ZOMBIE_RAGDOLL_REACTIVATION failures=0" -- --lab-exclusive-runtime --lab-runtime-watch --forest --gameplay-construction --no-zombies --tf-world-residents --tf-collision-readiness --tf-resident-recovery
```

The resident launcher also supports `observe-recovery` for two controls
and two wider observations, or `check-recovery` for one functional run.
For the streamed input count replace the last switch in the world
command with `--witness-recovery`. Use the original build hashes in the
archives to inspect earlier failures. Fresh executions get new receipts
and do not replace the evidence used by `--check`.

* A1 `20261216T224240096668Z`
* A2 `20261216T224342300179Z`
* W1 `20261216T224355265950Z`
* W2 `20261216T224408037528Z`
* B1 `20261216T224417619737Z`
* B2 `20261216T224431883311Z`
* Corrected streamed world `20261216T224005422154Z`

The four ordinary protected checks also passed without the recovery
switch. They covered residency (33 checks), collision clouds (86),
restore with missing parts and physical reactivation. The native
state contract verified 876 saved slots and 12 publications, including
detection of the two known mismatches at wake 21. The earlier integrated
checks still report 330 and 270 misses in their respective schedules.
They describe other workloads and cannot be combined with this one.
