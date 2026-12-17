<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Actor and encounter budgets

17 December 2026 · [Implementation plan](RUNTIME_IMPLEMENTATION_PLAN.md#how-to-judge-a-content-set) · [Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap)

## Decision

**Current content exceeds 3 ms.** Keep R4 as the regression reference.
The model preparation improvement stays local. No actor count with combat
has earned a performance guarantee on this implementation. Keep the existing
six and sixteen limits in play. The final M2 comparison remains reserved at
one of two attempts used. Zero routes qualify.

The [bounded collision follow-up](RUNTIME_M2_BOUNDED_COLLISION.md)
tested the same encounters with fifteen shapes. It changed full-room
damage, hit selection and persistence and still exceeded both time
budgets. The following measurements describe the original definition.

* **Travel.** Six living actors usually fit while pursuing. They missed the
  deadline on 1 and 6 of 288 steps. One departure, a new arrival and a death
  together took 19.112 and 18.207 ms.
* **Encounter.** Sixteen living actors alone missed on 194 and 199 steps.
  With twelve physical corpses, all 288 steps missed in both runs, including
  the 97 where every physical member reported asleep.
* **First use.** Even one isolated death took 12.663 and 12.737 ms.
  Pose-dependent shape construction alone used 8.856 and 8.615 ms.
  The two overlap tests with sixteen living at entry peaked at 45.018 ms
  without prior corpses and 52.984 ms with returning support.
* **Conclusion.** The current actor definition **on this implementation**
  is too expensive. These observations cannot isolate a universal maximum
  actor count, prove a simpler model would fit, or predict frame rate.
  Keep detailed art eligible for [independent views](#seamless-detail-in-each-view).

## Actor complexity at 1×

The unit is one gameplay revision and one actor generation, regardless
of camera count. Use this as a reproducible reference for content authors.
The numbers describe the current R4 asset and its controller. They are
neither default limits on new assets nor a proven safe allowance.

| Work | Required inputs and outcomes |
|---|---|
| Living R4 | One controller with the original 59-bone pose source, 14 damage regions and one movement capsule, 0.24 m radius and 1.74 m standing height. Retain the crawl transition, action clock, limb loss, ordered movement, attack checks and damage. |
| Decisions and movement | Sense and pursue with the real navigation and movement guards, including support rays, sweeps and slide contacts. At most two sight probes per host step under the current policy. Up to 30 ordered neighbour pairs for six residents and 240 for sixteen. No per-view decisions. |
| Reach | Keep the 1.25 m attack setting and actual action-specific distance, arc, limb and timing tests. The five reach values in metres are bite 0.64, left 1.12, right 1.16, both 1.10 and crawl bite 0.86. |
| Collision source | Keep the original skin and morph inputs used by the simulation. The recipe selects 12,136 entries from 12,082 source vertices because regions overlap. The original ordered registration includes 15 physical bodies and 14 joints even though the living actor moves with the capsule. |
| Death and first solve | Transfer the actual pose, velocities, membership and impulse once. An intact body uses 45 pose-fitted shapes across 15 members, with 32 hand segments. Two simultaneous intact deaths require 90 shapes and two first results. Point counts depend on the pose. Missing parts keep their own recipe. |
| Physical aftermath | Twelve intact rigs mean 180 physical members, 168 joints and 540 shapes. Fourteen during turnover mean 210, 196 and 630. These are counts of the physical corpses alone. Keep each ordered contact occurrence, the previous completed solve for support, immediate impact semantics and the original wake order. |
| Contact storage | Each member must report fewer than `min(180 × local shapes, 960)` points, and the complete rig fewer than 960. The current record limit is 108,824 bytes per rig. Reject a filled input or incomplete packet. Capacity is a storage bound and supplies no timing guarantee. |
| Persistence | Preserve identity, damage, loot, transforms and save compatibility. Keep the intact recovery appointment at 73 eligible ticks after admission, one operation per eligible tick. Pauses do not consume grants. Verify damaged cases at their own appointments. Resume before the first due interaction, including a player outside the current view. |

Sources include the [controller](../addons/characters/runtime/zombie.gd),
[host](../addons/characters/runtime/zombie_world.gd),
[collision recipe](RUNTIME_M2_INTEGRATION.md#what-the-owner-now-prepares),
[contact limits](RUNTIME_M2_RECOVERY.md) and
[recovery rules](RUNTIME_M2_AUTHORITY.md). Use one immutable definition
per revision and one authoritative state per generation. A different mesh
may reuse that definition. A different hit test, physical body, contact,
attack window or wake rule requires a gameplay decision and a distinct
reference.

## Work the architecture must support

Define capacity in **one authoritative world**. Count the union of actors that
can affect players or the world. The same actor seen by two players costs one
simulation and two independently chosen views. Separate persistent records,
living residents, physical corpses, pending work and local views. Never count
an inactive record as a moving actor or a different mesh as cheaper collision.

| Load | Living at once | Physical corpses | Same-tick obligations |
|---|---:|---:|---|
| Calibration | 0 and 1 | 0, then 1 | Empty owner, isolated pursuit, one death and first solve |
| Ordinary travel | 6 | 0–12 | One outgoing and one arriving resident plus one independent death |
| Station and saved pressure | 10 station + 3 side | 0 then 6 saved | Continue pursuit during recovery, suspension, publication and retirement |
| Full encounter | 16 total | 0–12 | Two retirements, two arrivals and two deaths of other residents with both first solves |
| Full encounter with support returning | 16 total | 12 before new deaths | Resume all twelve while serving the full encounter burst. Preserve both new deaths before normal retention runs. |
| Future crowd target | 50 then 100 awake, moving | Count separately | One owner with the same due movement, combat and contact obligations. No claim from several independent groups. |

**Status of these numbers.** Six, sixteen, the station split, the twelve
retained bodies and the 50–100 ambition come from the [navigation rules](NAVIGATION_STANDARD.md#coal-mine-station-capacity--2026-11-01-prototype),
[population](../addons/characters/runtime/zombie_population.gd),
[loot service](../addons/player_runtime/corpse_loot.gd) and
[crowd target](FRAME_HEADROOM.md#active-zombie-crowds). Sixteen replaces six
where the encounter is selected. Three other residents can join the thirteen.
Forty persistent cathedral sleepers do not satisfy the crowd target.
The overlap rows are proposed minimum engineering tests. They do not measure
how often these events happen in play or cap the number of valid actions.
Serve additional hits, deaths, wake requests and mandatory work in order.
A larger real burst expands the test. Never drop, stagger or replace an
already due action to pass.

At 1× require the full existing gameplay definition, including damaged bodies,
attacks, interaction range and saved-state semantics. Include cold and prepared
entry, a pending living arrival and a pending saved recovery where allowed.
Measure each half of a turnover and their overlap. A retained corpse no longer
occupies a living slot after detachment. A dying generation is counted only
once. A pending owner and a retiring owner can still require space. Check all
transients before assuming 16 + 12 fits the local 32 binding slots.

### Entry, simultaneous events and growth

* Keep the present search and withdrawal rules. The living population
  looks within 88 m, rechecks pending publication at 94 m and retires
  beyond 96 m. Saved bodies are searched within 80 m every half second,
  generally retire beyond 96 m and preserve the open loot exception.
  View distance must never decide who can hit or be hit.
* Charge the latest allowed arrival and earliest interaction on the same
  tick. Keep identity through death. Exercise a separate new entrant after
  detachment and a saved corpse becoming ready during movement. The test
  inserts distinct new actors into vacant slots. It never respawns a
  killed resident. Twelve physical corpses can briefly become fourteen,
  with two earlier living actors also awaiting destruction. Count the
  pending generations and the final callbacks of departing actors.
* Verify cold first use, prepared entry, a depleted reserve, two attacks
  landing together, a damaged death, support loss, save during movement,
  cancellation and slot reuse. Also test a larger real strike or explosion
  when a gameplay rule allows it. The fixed survey directly invokes deaths.
  It cannot establish firearm, explosion or station-scene cost.
* For [mixed gameplay](RUNTIME_FRAME_PLAN.md#how-content-earns-its-budget),
  start with one driven car and one firing player as distinct participants
  near the full encounter. Include a shot that causes a death on an arrival
  tick, terrain edit, save and a guest entering interest. Check the
  [vehicle](VEHICLE_PACKS.md) limit of four live physics bodies and the
  [weapon](COMBAT_DESTRUCTION.md#runtime-ownership) limit of 64 travelling
  projectiles as separate saturation cases. A resident projectile count
  says nothing about how many hit together. Verify the 30 Hz session and
  120 Hz vehicle paths independently, then together with catch-up, first
  solo where applicable and with a host and two guests. These cases are
  **required follow-up coverage, unmeasured here**.
* Apply the [growth rules](RUNTIME_MILESTONES.md#what-counts-as-headroom)
  to measured counts independently, then together. The 16 / 12 / 2
  encounter inputs become 32 living, 24 corpses and four of each burst
  event at 2×, then 64, 48 and eight at 4×. The first is a capacity goal.
  The second finds limits and tests safe overload. Neither changes defaults.
  Dormant data and visible models have separate counts. Keep 50 and 100
  actually moving actors as their own future tests.
* The current navigation and awareness setup and live network message
  each cover sixteen. The experimental world binding has 32 slots and the
  collision owner six prepared workspaces. Larger loads require explicit
  capacity and interest handling under one authority. A split into several
  unrelated hosts would miss interactions. Report the first exhausted
  limit. No silent truncation, automatic budget increase or linear time
  estimate. The [existing protocol](RUNTIME_DECISIONS.md#network-boundary-for-characters)
  still sends changed nearby corpse poses. No network saving is assumed.

## Seamless detail in each view

Use projected size, visibility, camera motion and separate thresholds for
entering and leaving each tier. Keep the last valid view during preparation.
Prefer a compatible lower mesh before a directional impostor. Permit an
impostor only if it preserves the required cues. Retain the closer tier
when the cheaper one would be misleading. A player aiming at an actor and
a distant observer may see different representations of the same event.

| Content | What may change locally | What stays authoritative |
|---|---|---|
| Characters | Mesh and material detail, cosmetic tracks and distant pose or action images. Preserve silhouettes, missing parts, attacks and the fall. | Gameplay pose, hit regions, movement, action phase, limb state, body, contacts and loot. |
| Cars | Mesh parts and distant imagery for parked or moving cars when orientation, lighting and motion match. Preserve wheel motion, lights and occupancy cues. | Vehicle identity and occupancy, chassis, wheel and support queries, swept collision, damage and exit clearance. |
| Weapons | Separate held and world models. Keep sight alignment, muzzle flash and reload cues. Use a distant image only where the item remains identifiable. | Equip and ammunition state, fire and reload ticks, validated origin, projectile sweep, hit and damage. |

M3 measures both directions of every transition, including fast turns,
zoom, two views in disagreement, a near interaction during replacement,
teleport and late delivery after release. Count instances, shadow passes,
skinning, CPU, GPU time, upload bytes, overlap memory and recovery over
the next two draws. Reject a gap, distracting pop, stale silhouette,
duplicate effect, lost interaction or different gameplay result. Share
the existing 1 ms optional publication and retirement allowance across
the draw. No LOD threshold in metres, artwork, shader or view-dependent
simulation rule is introduced here. The [two-model proof](RUNTIME_M2_PRESENTATION.md)
covers the local boundary. A production transition still needs visual review.

## Fixed diagnostic design

Use the retained M implementation with original collision and registration,
shared model preparation, Steam Godot, Jolt, Legion Quiet Mode, one fixed
60 Hz update per draw and no graphics. Repeat the unchanged sequence twice.
No candidate, normal-play change or scored comparison. Use the existing
first-use and recovery controls for cold admission, damaged bodies and
persistence. Add the following controlled tests to fill the missing sizes.

* Use one moving target, flat support, fixed seed 1703, six replayed spacing
  units per step, force pursuit, and an empty in-memory corpse store. No world
  generation, terrain work, population search, disk save or rendering.
* Admit the roster before each 288-step pursuit window. Measure setup
  separately. Exercise 0, 1, 6 and 16. Charge the complete boundary from
  physics entry through callbacks, deferred work, solve and contact receipt.
* After pursuit, trigger one isolated death, the travel overlap or the full
  encounter overlap respectively. Suspend a body, wake it, fill vacancies,
  take a snapshot and release. Keep all transition steps, including zero-work
  draws and teardown, separate from pursuit.
* In the capacity case accumulate twelve intact bodies in six pairs. Admit
  sixteen in eight pairs, then run 288 more pursuit steps. Withdraw support,
  restore it with the encounter overlap, observe retention, refill vacancies,
  snapshot and release. Count physically awake members separately.
* Keep both repetitions, including any miss. Compare work counts, actor state,
  damage, ordered contacts, member motion, snapshots and retirement. Count
  every interval strictly above 3,000 µs, with preparation capped at 750 µs
  per draw across owners. Never subtract the empty case, add independent
  peaks, average away a miss or infer FPS from this test. Stop after the
  pair. A verified miss rejects the workload on this implementation. A
  clean fixture can only establish that specific observation.

## Results from the unchanged actor build

Every pair is **run 1 / run 2**. Elapsed times and margins are in ms.
Margin is 3 ms less the longest individual step. Compare before rounding.
Use the median of the middle two samples for even counts and nearest rank
for p95 and p99. All pursuit windows include their first tick. All-awake
and all-asleep rows are subsets of the 16 + 12 window, classified by
the engine after the solve. The other 96 steps have mixed sleep states.
The death and arrival pairs form the ramp before this window. One additional
step detaches the last deaths. Never sum overlapping rows.

| Window | Steps per run | Over 3 ms | Median | p95 | p99 | Maximum | Worst margin |
|---|---|---|---|---|---|---|---|
| Empty | 288 | 0 / 0 | 0.192 / 0.218 | 0.349 / 0.382 | 0.746 / 0.545 | 0.778 / 1.461 | +2.222 / +1.539 |
| One | 288 | 0 / 1 | 0.403 / 0.533 | 1.056 / 0.996 | 1.367 / 1.728 | 1.545 / 3.946 | +1.455 / -0.946 |
| Six | 288 | 1 / 6 | 1.173 / 1.385 | 2.327 / 2.509 | 2.845 / 3.458 | 3.368 / 4.046 | -0.368 / -1.046 |
| Sixteen | 288 | 194 / 199 | 3.349 / 3.560 | 5.735 / 5.836 | 7.518 / 7.448 | 9.408 / 8.228 | -6.408 / -5.228 |
| Sixteen + 12 | 288 | 288 / 288 | 5.542 / 4.643 | 8.827 / 7.348 | 11.460 / 12.638 | 12.123 / 16.777 | -9.123 / -13.777 |
| All awake | 95 | 95 / 95 | 7.027 / 5.354 | 10.567 / 9.071 | 12.123 / 16.777 | 12.123 / 16.777 | -9.123 / -13.777 |
| All asleep | 97 | 97 / 97 | 5.179 / 4.229 | 7.595 / 6.480 | 8.059 / 7.767 | 8.059 / 7.767 | -5.059 / -4.767 |
| Six death pairs | 6 | 6 / 6 | 37.594 / 29.548 | 46.848 / 38.645 | 46.848 / 38.645 | 46.848 / 38.645 | -43.848 / -35.645 |
| Eight arrival pairs | 8 | 8 / 8 | 12.329 / 9.514 | 16.707 / 12.129 | 16.707 / 12.129 | 16.707 / 12.129 | -13.707 / -9.129 |
| All five rooms | 1480 | 513 / 525 | 1.244 / 1.491 | 7.241 / 6.042 | 12.813 / 12.638 | 52.984 / 45.018 | -49.984 / -42.018 |

The empty clock passed. In the one-actor pursuit the only miss was on
the first step of run 2. That is weak evidence about a sustained limit.
Six actors missed occasionally and both medians were below half the
allocation. Sixteen actors alone exceeded it even at the median. Both
full rooms failed consistently enough to stop here. Repeats describe
variation on this machine. They are not a statistical guarantee.

### Transitions on the same timeline

| Starting load | Tick 288 | 289 | 290 | 291 | 292 | 293 |
|---|---|---|---|---|---|---|
| One | 12.663 / 12.737 | 0.358 / 0.582 | 0.431 / 0.669 | 2.494 / 3.382 | 1.958 / 1.069 | 1.919 / 1.906 |
| Six | 19.112 / 18.207 | 2.027 / 2.184 | 2.234 / 2.098 | 11.312 / 5.242 | 2.401 / 2.388 | 3.535 / 4.692 |
| Sixteen | 42.697 / 45.018 | 4.511 / 3.211 | 5.762 / 3.343 | 8.059 / 14.855 | 5.123 / 4.996 | 15.581 / 9.855 |
| Sixteen + 12 | 6.061 / 5.804 | 52.984 / 36.579 | 8.783 / 5.392 | 10.573 / 10.886 | 5.409 / 5.796 | 22.548 / 15.498 |

* With one, six and sixteen, tick 288 is respectively an isolated death,
  one departure plus one arrival and one death, and two of each. The new
  actors are distinct from the victims. Tick 289 suspends the new physical
  bodies and 290 restores support.
* With 16 + 12, tick 288 suspends all twelve. Tick 289 resumes those
  bodies and executes two departures, two arrivals and two deaths. It
  finishes with fourteen living and fourteen physical. Tick 290 returns
  the physical set to twelve through the normal retention path.
* Tick 291 admits new actors to the vacant slots, 292 captures the
  in-memory corpse snapshot and 293 releases the cohort. These figures
  are complete steps containing the events. Neither the automatic final
  turn of a departed actor nor release work earns free time. The empty
  room only has a final drain. World teardown after each loop is separate.

### Independent checks from the earlier M series

| Window | Steps per run | Over 3 ms | Median | p95 | p99 | Maximum | Worst margin |
|---|---|---|---|---|---|---|---|
| 13 living | 288 | 32 / 62 | 2.268 / 2.481 | 3.417 / 4.120 | 4.131 / 4.753 | 4.992 / 5.541 | -1.992 / -2.541 |
| 13 during recovery | 576 | 138 / 360 | 2.701 / 3.246 | 3.753 / 4.925 | 4.336 / 6.059 | 5.271 / 7.386 | -2.271 / -4.386 |
| 13 + six restored | 288 | 109 / 137 | 2.834 / 2.973 | 4.598 / 4.393 | 5.540 / 5.046 | 5.837 / 6.354 | -2.837 / -3.354 |

The [earlier paired controls](RUNTIME_IMPLEMENTATION_PLAN.md#original-content-and-stopping-decision)
supply the separate cold pair (20.156 / 26.674 ms), one death
(10.235 / 11.340 ms) and two deaths (19.330 / 19.773 ms). The recovery
series uses six damaged saved bodies with 81 physical members and 246
shapes, followed by 288 steps with those members asleep. Peak saved-body
service was 1,274 / 2,068 µs. Its actors, start conditions and source pins
are independent of the new survey. No cross-series subtraction or pooled
success rate. The [ordinary pursuit sample](RUNTIME_SIMULATION_STEP.md)
also had partial-clock misses. It cannot provide a full current-build bound.

### Work and cost attribution

| Window | Living turns | Slides | Route work | Guards | Rays | Sweeps | Damage | Fresh contact points |
|---|---|---|---|---|---|---|---|---|
| Empty | 0 | 0 | 0 | 0 | 0 | 0 | 0.0 | 0 |
| One | 288 | 400 | 17 | 124 | 248 | 124 | 0.0 | 0 |
| Six | 1728 | 2688 | 105 | 1083 | 2166 | 1083 | 20.4 | 0 |
| Sixteen | 4608 | 7067 | 335 | 3141 | 6282 | 3141 | 54.6 | 0 |
| Sixteen + 12 | 4608 | 7464 | 264 | 3191 | 6382 | 3191 | 52.8 | 340286 |

The movement guards count allowed and rejected work. Slides include
floor contacts. Damage is cumulative against the moving target at the end
of pursuit. The script forces pursuit, so the normal sight-probe workload
is absent. The full room stages its living entrants during the ramp and
does different work from the room with sixteen alone. The timings give two
workload outcomes. Their difference would be a poor estimate of corpse cost.

| Room | Admissions | No ready actor | Prepared / fallback deaths | Peak corpses | Snapshot bytes | Peak refill µs |
|---|---|---|---|---|---|---|
| Empty | 0 | 0 | 0 / 0 | 0 | 0 | 0 / 0 |
| One | 2 | 0 | 1 / 0 | 1 | 1328 | 754 / 757 |
| Six | 8 | 6 | 1 / 0 | 1 | 1328 | 442 / 551 |
| Sixteen | 20 | 18 | 1 / 1 | 2 | 2608 | 603 / 402 |
| Sixteen + 12 | 32 | 30 | 7 / 7 | 14 | 17968 | 437 / 391 |

A session opens with two unused configurations. The table counts every
admission, including setup and later turnover. Supply misses use ordinary
construction. The separate six collision workspaces can run out. The
fallback must still install the actual shapes on time. All 18 deaths in
each run delivered a first solve, including the eight fallbacks. Each
result had 45 shapes. No clipped, ambiguous or incomplete packets. Refill
alone exceeded 750 µs once per run in the one-actor room. Smaller individual
peaks cannot qualify the combined preparation budget.

| Diagnostic | Run 1 | Run 2 |
|---|---|---|
| One death, construction alone (ms) | 8.856 | 8.615 |
| 16, residual misses | 2 | 3 |
| 16, worst residual (ms) | 3.176 | 3.434 |
| 16 + 12, residual misses | 135 | 78 |
| 16 + 12, worst residual (ms) | 8.938 | 12.410 |
| Living turns with final exits | 11557 | 11557 |
| Fresh points, all rooms | 346594 | 346594 |
| Peak process / engine (MiB) | 251.14 / 166.57 | 251.84 / 166.57 |

For the residual calculation only, take the measured duration of **that
step** and remove the nested living controller intervals on that step.
The check verifies containment within the entry phase first. Leave host
planning, physical bodies, engine, waits and receipt charged. This optimistic
calculation still fails without any controller cost. It predicts no speedup
and cannot assign individual worker or scheduler time. The isolated death
also fails inside construction alone. These independent obstacles explain
why changing only presentation or one hot loop cannot establish a pass.

### CPU and memory

| Room | Run | Roster ms | Pursuit CPU | All steps CPU | Setup net | Steps net | Drain net |
|---|---|---|---|---|---|---|---|
| Empty | 1 | 0.009 | 131.629 / 367.110 / 31.250 / 31.250 | 131.923 / 368.514 / 31.250 / 31.250 | 104 / 3,386,257 / 239 | 0 / 339,836 / 2 | -104 / -1,003,394 / -155 |
| Empty | 2 | 0.008 | 149.740 / 396.267 / 62.500 / 125.000 | 150.095 / 397.770 / 62.500 / 125.000 | 104 / 3,386,257 / 239 | 0 / 339,836 / 2 | -104 / -1,003,394 / -155 |
| One | 1 | 18.519 | 317.972 / 372.024 / 140.625 / 0.000 | 361.024 / 388.602 / 171.875 / 15.625 | 136 / 2,484,086 / 235 | -78 / 154,533 / -80 | -58 / -1,116,539 / -140 |
| One | 2 | 28.016 | 382.992 / 375.131 / 140.625 / 125.000 | 430.525 / 391.154 / 171.875 / 125.000 | 136 / 2,484,086 / 235 | -78 / 154,533 / -80 | -58 / -1,116,539 / -140 |
| Six | 1 | 21.127 | 913.275 / 491.504 / 359.375 / 593.750 | 1011.623 / 507.284 / 406.250 / 593.750 | 484 / 3,558,394 / 799 | -428 / -2,302,031 / -734 | -56 / -826,523 / -76 |
| Six | 2 | 20.084 | 1051.674 / 465.458 / 437.500 / 156.250 | 1135.116 / 483.238 / 468.750 / 156.250 | 484 / 3,558,394 / 799 | -428 / -2,302,031 / -734 | -56 / -826,523 / -76 |
| Sixteen | 1 | 54.922 | 2507.718 / 560.940 / 984.375 / 31.250 | 2702.124 / 578.315 / 1078.125 / 31.250 | 1,274 / 8,099,752 / 1,639 | -1,218 / -6,679,381 / -1,600 | -56 / -832,851 / -77 |
| Sixteen | 2 | 57.630 | 2584.944 / 538.711 / 1015.625 / 296.875 | 2774.818 / 558.742 / 1093.750 / 296.875 | 1,274 / 8,099,752 / 1,639 | -1,218 / -6,679,381 / -1,600 | -56 / -832,851 / -77 |
| Sixteen + 12 | 1 | 37.378 | 3737.350 / 2093.405 / 1562.500 / 906.250 | 4741.542 / 2281.007 / 1953.125 / 1156.250 | 958 / 6,128,892 / 1,303 | -902 / -4,697,813 / -1,258 | -56 / -861,407 / -89 |
| Sixteen + 12 | 2 | 40.277 | 3316.470 / 2080.641 / 1250.000 / 468.750 | 4116.686 / 2250.934 / 1593.750 / 468.750 | 958 / 6,128,892 / 1,303 | -902 / -4,697,813 / -1,258 | -56 / -861,407 / -89 |

CPU cells are main / observed pool million cycles followed by main /
observed pool CPU ms, totaled over the named interval. Windows CPU time
is quantized. Zero can mean no counter increment. The working set peak
and engine static peak include observers and prior rooms. Net cells are
changes in nodes / engine static bytes / objects. Setup includes opening
the host and registering the initial roster. The plain sixteen and
capacity rooms start with sixteen living and twelve future victims,
respectively. The latter admits its living encounter on the clock.
Steps net uses the paired samples within each tick. Drain covers freeing
the enclosing scene. Totals exclude observations made between ticks and
cannot prove zero leaks or count transient allocations inside Jolt.
Headless work has no applicable rendering GPU cost. Clock sampling and
other in-step instrumentation remain charged.

## Acceptance and stop

1. Keep the same world inputs, gameplay revision, service rate, event order
   and output checks. Compare at least two unchanged controls before any
   proposed change. Reject missing work, changed registration, divergent
   movement, unordered contacts, missed first solve, wrong restore tick,
   lost damage or changed saved bytes. Check release and recovery as well.
2. Require **every complete 60 Hz simulation step ≤3,000 µs** and
   **all preparation together ≤750 µs per draw**, also on catch-up draws.
   A service clock nested in a step is never added twice. The budget belongs
   to the world, including other active systems. A diagnostic pass cannot
   authorize a route, a content cap or a performance claim.
3. At 1× retain the full-quality 10 ms frame goal. At 2× require the
   13.1148 ms whole-frame ceiling with the 20% reserve. At 4× report
   the first limit and safe recovery. Keep the independent 61 FPS,
   service, laptop and [route acceptance](RUNTIME_MILESTONES.md) checks.
4. **Stop this survey.** No additional density sweep or scored run. Keep
   the model preparation change disabled and the original physical rules
   intact. Reopen implementation only with one design covering living
   work, bounded admission and physical turnover, contact delivery,
   recovery, scene and engine completion together. Require nonnegative
   margins on the [existing retained schedules](RUNTIME_M2_INTEGRATION.md#every-retained-schedule)
   and the workload above before reconsidering the
   [remaining comparison](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt).

The next decision is whether to authorize a **separate gameplay definition**
for a bounded collision rig and physical aftermath. It would need explicit
hit, motion, contact, save and multiplayer rules and a new reference. Retain
the current definition for regression. The earlier reusable-shape experiment
[changed physical results](RUNTIME_M2_RIG_COSTS.md). It cannot substitute
for an approved design. No such change or reduction in density is made here.

## Reproduction and retained evidence

The protected runner used Steam Godot 4.7.2, Jolt, AC, Legion Quiet Mode,
12 observed workers and a private desktop for each process. No new build,
asset, export or saved world. The M trial and test launcher remain local
and disabled in normal play. The [offline checker](../tools/analyze_resident_workload.py)
reads the local evidence without starting the game.

```powershell
python -B tools/analyze_resident_workload.py --check
python -B tools/analyze_resident_workload.py --check --require-pass
```

The first command requires matching receipts, timelines, work, state and
tables. The second additionally returns 2 for a measured budget failure.
Neither can spend a comparison. With the pinned local trial restored,
`python -B tools/run_resident_world_step.py workload` reproduces the
unscored pair. It admits 16 MiB per check and keeps two ready reports.
Read rotated consoles with the retained artifact reader. Deduplicated
manifests under `reports/retained_artifacts/` each use a 1 MiB admission.

| Manifest | Check IDs and purpose |
|---|---|
| `resident-workload-observer-20261217.archive.json` | `20261217T124020130566Z` rejected. The observer tried to hash an empty snapshot and read animation time after death. It contributes no measurements. |
| `resident-workload-owner-20261217.archive.json` | `20261217T124257674717Z` and `20261217T124314498712Z`. Same pinned inputs. Empty room has no save. A stopped death cursor is recorded as absent. |
| `resident-rig-owner-20261217.archive.json` | [Earlier M and control series](RUNTIME_M2_RIG_COSTS.md), checked separately. |

The two new captures match tick by tick on the recorded movement and
action signatures, member transforms and velocities, sleep state, ordered
contact bytes and support decisions, damage, geometry, snapshots and
owner counts. This local result does not guarantee identity across engine
histories. Pending admission during recovery, natural perception, full
terrain, per-peer traffic, actual rendering and durable save time remain
outside the new measurements.
