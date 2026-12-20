<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Exact collision construction and ordered registration

18 December 2026 · [Physical contract](RUNTIME_M2_PHYSICAL_CONTACT.md) · [Roadmap](RUNTIME_IMPLEMENTATION_PLAN.md#collision-ownership)

**Evidence scope.** The checks in Git read retained data. The game code,
fixtures and launchers described here belong to the local experiment.

**Gate 2 stopped.** The local game held both opt-in implementations.
The unchanged reference exceeded the strict 80 mm joint limit in the
far-origin case. Replaying the same prefix reproduced **82.121 mm**
at the left ankle. In the [disabled reference checks](RUNTIME_M2_JOINT_SAFETY.md)
the translated room and the independent ledge met the joint limit
twice. The ledge correction increased boot penetration at step 15. The
elevated pile exposed a separate failure under actor impacts.
The [private engine solver](RUNTIME_M2_JOINT_LOADS.md) held the
observed joints below 80 mm but let a foot sink 455 mm into the
floor. The elevated pile did not sleep and a partial wake stopped
the new solver on the ground. The [coupled follow-up](RUNTIME_M2_JOINT_CONTACT.md)
completed both original rooms and a one-head wake twice, with a
20.002 mm peak. It still drove a hand into its own torso. In the
elevated pile, 270 and 318 steps exceeded 3 ms after admission.
The [articulated follow-up](RUNTIME_M2_ARTICULATED_CONTACT.md) lost
the wrist limit on the drop and failed exact ground replay. Preserve
the wake evidence. End engine changes and use the original stock
response for future game-side design.
Both collision changes remain disabled and uncommitted. The combined
test and integrated gate stay closed. No route ran. M2 remains at
**one of two attempts used**.

[Design](#implementation-decision) · [Safety stop](#first-safety-failure) · [Results](#matched-work) · [Evidence](#reproduction)

## Implementation decision

**M** is the [model-preparation reference](RUNTIME_M2_RIG_COSTS.md)
with the original pose fit and ordered registration. **C** replaces
only construction. **R** replaces only registration. The
game world (`resident_driver.gd`) selects
the path before admitting actors. Its private debug extension rejects
both switches together, a conflicting shape definition or missing
model preparation. The installed library, assets, save format, network
protocol and normal gameplay settings are unchanged.

| Stage | Owner and invariant |
|---|---|
| Prepare once | The construction program (`resident_contact_program.hpp`) compiles 12,136 selected rows from 12,082 source vertices. Overlapping groups are deliberate. It retains 25,222 ordered influences and 10,466 morph entries. The program reports 785,432 bytes including its vector capacities. |
| Admit | Collision ownership (`resident_collision.hpp`) reserves 45 point arrays, 145,632 bytes of point payload per C ticket. Follow the actual world grant up to 16. Never overwrite a held ticket. The limit can grow after opening for six residents. |
| Attach | The registration plan (`resident_registration.hpp`) checks the source, skeleton, rest shapes, space and parent chain. R takes the original 15 insertion turns, applies 268 ordered joint properties, then links 14 reciprocal pairs. Saved actors skip live admission. |
| Deliver | The controller pins the fatal pose. C rechecks the world, actor, generation and pose before delivery. Each surviving child must retain its parent. A removed left hand leaves 14 bodies, 13 joints and 29 pieces. Start the simulator and transfer every pose to both the scene and physics server before restoring constraints. Apply the original velocity and impulse. |
| Release | Join live or canceled work before freeing its packet. Published shapes belong to the actor. Release registration with the scene. The next actor receives fresh bodies, even on slot reuse. |

C calls the same synchronous Jolt cook on the owner for every required
piece. R retains those same calls. The preceding [shape experiment](RUNTIME_M2_BOUNDED_COLLISION.md)
does not supply a shortcut here.

For the original 254 input clouds, the 254 keys formed from member,
slot and ordered bytes are distinct. A cache of past cooked pieces
has no demonstrated reuse there. The worker evaluates selected rows
in their original order, including repeated seam vertices, waist
overlap and palm and finger slots. Keep M's arithmetic, cleaner, margins
and owner-only server calls. Incompatible models or insufficient seats
retain the original path. No speculative pose or physics handle reuse.

## First safety failure

The stress input (`resident_contact_cases.gd`) follows the
[existing setup](../tests/zombie_ragdoll_stress.gd) through the resident
world owner. Four R4 poses at 0.55 s, 60 Hz and the original impulse
(1, 0, 0.5). The flat room completed 842 steps. All 60 members slept
at the settle checkpoint. All four pelvis drops exceeded 60 mm after
a 120 mm lowering. The largest joint gap during settling was
35.054 mm. The ground sequence counted 331,607 contact occurrences.

The second room translates the setup by (1550, 45, 1550) m.
At zero-based step 59, engine frame 911, slot 2, generation 98,
`Zombie_Attack_Both`, the left foot (bone 4) and left leg (bone 3)
exceeded the limit. The second control read back all 3,626 preceding
records through the same endpoint. Its only source change captured
the failure after detection. Both reported 82.12082088 mm.

| Measurement | Left ankle separation |
|---|---:|
| Initial pose, independently reconstructed | 0.112 mm |
| Step 55 | 76.239 mm |
| Step 58 | 25.951 mm |
| Step 59, scene nodes | 25.951 mm |
| Step 59, physics server and direct state | 82.137 mm |

The table recomputes endpoints from the stored float32 poses using
double precision. The in-game comparison uses the unrounded engine
value. All 15 scene transforms at that callback matched the previous
server transforms bit for bit. All 15 current server and direct poses
matched. The failing actor had 49 points. Leg and foot each had four
floor contacts. This isolates a real solved-state violation. The
older scene checks sampled every sixth frame and covered a different
build. Their maxima cannot establish an all-solve bound here.

**Return condition.** Keep the record as a failing control. First
establish an approved safe reference at the failing solve with
all earlier observations accounted for. A changed physical outcome
requires the [definition decision](RUNTIME_M2_PHYSICAL_CONTACT.md#appearance-and-exceptions).
Do not relax 80 mm or use the previous scene pose as evidence of safety.
Neither candidate ran on this input. The later
[reference series](RUNTIME_M2_JOINT_SAFETY.md#ten-room-reference-stop)
tracked every solve through the first eight rooms. The full sequence,
complete interaction matrix, expiry and saturation cases, fresh
reopens, paired hit and view checks and appearance review remain open.
Resume with two unchanged controls before any further comparison.

## Matched work

The protected runner used Steam Godot 4.7.2 on AC in Legion Quiet Mode,
a private desktop and temporary in-memory worlds. All captures used
60 Hz simulation and the same R4 assets, hit reader, world commands,
draw cadence and worker settings within each comparison. Two unchanged
controls preceded each series. The independent orders were M/C/C/M
and M/R/R/M. The tests ran headless. GPU time and visible appearance
were outside those measurements.

| Check | Work per capture | Result |
|---|---|---|
| Actor lifetime | 302 steps across three worlds. Capture, two deaths, changed membership during handoff, exhaustion, cancellation, replacement, suspend, wake, saved admission and teardown. | 150 live member entries and exits. All 209 live pre-cook clouds matched their bound shapes. The six records include another 45 saved shapes. The 96 observations matched poses, velocities, sleep, contact packets and support decisions. Same 1,328 serialized bytes. |
| Crowd | 302 steps without saved bodies and 878 with six restored. Thirteen live actors in each room. | 390 live member entries and exits. Matched movement, work signatures, publication schedule and the complete follow-through including 3,885 restored actor observations. In the expanded world C bound 13 of 13 instead of six. R read 15 joint definitions instead of 195 per roster, while executing 3,484 property writes and 182 reciprocal links. |
| Sixteen simultaneous deaths | One world opens for 16 actors, one opens for six and grows to 16. Four clip samples repeated at fixed positions. Each room covers the first 18 solves and release. | 32 actors, 480 members, 448 joints, 1,440 live features and 14,651 contact occurrences. C prepared every piece in both rooms. In the growing room M and R prepared 270 pieces and used the original fallback for ten deaths. All 616 records matched. This correctness stress uses extra observation work and gives no timing credit. |

The trace (`resident_rig_trace.gd`) follows tree entry and exit,
dormant bodies, reciprocal exclusions, joint types, filters, scene and
server transforms and the worker-to-body handoff. The failed initial
observer had required swept collision even for the temporarily static
hips. The correction checks the actual static mode against suspension
and keeps the requirement on every active member.

The lifetime clock covers engine frames 2–303. It includes 1,415
active swept checks and 90 held observations. Its measured peaks were
3.834 m/s, 23.695 rad/s, 0.874 m radius and 25.963 mm joint gap.
The crowd clock covers 2–1181. Its restored bodies produced 626,906
contact occurrences. That comparison uses per-step movement and
contact digests. It lacks per-joint safety peaks and a raw record for
every crowd member. In the 16-actor rooms the measured solves are
0–17 per room. Peaks across both rooms were 5.464 m/s, 47.124 rad/s,
0.909 m and 37.786 mm. Each actor has one physical authority. All
evidence stays local to the test.

### Which order is authoritative

The first two 16-actor controls initially disagreed at engine frame 5,
slot 1, generation 65. The right hand (39) listed its ninth raw point
against hips (1), shape 11 to 0, in one process. The other listed the
right thigh (6), shape 10 to 0. Both members had 24 points. Only raw
enumeration changed. The 4,320-byte world packet, ordered peers, motion,
sleep and selected support were identical. Retain the failed controls.

The existing [world rule](RUNTIME_M2_AUTHORITY.md#what-the-simulation-owns)
defines order before gameplay reads the result. The revised observer
compares that packet **unchanged** across launches. It also checks each
direct point against one occurrence in the packet, by peer, both shape
indices and all six vectors. The reference keeps the reversible raw
permutation. Readers report the number of differing enumerations and
the first such pair. The two new unchanged controls differed in raw order
on 20 actor observations. This check makes no claim about repeatability
of callback order. No contact is discarded or averaged.

## Measured costs

* **C removes one fallback.** With the hand cut after capture,
  M3/C1/C2/M4 took 11.906 / 9.598 / 9.852 / 16.225 ms for the whole
  step. The initial controls differed by 0.536 ms. The nested fit took
  9.771 / 7.053 / 8.052 / 14.174 ms. The measured cut interval used
  28.26 / 20.27 / 21.51 / 38.41 million main-thread cycles and retained
  633,564 / 469,492 / 469,492 / 633,564 engine bytes. Keep this local
  result. Intact and simultaneous deliveries remain mixed.
* **C spends more at admission.** In the second 13-actor room, C required
  1,929,396 more net engine bytes and 315 more objects than M. The
  allocation included seven extra sets of 45 resources. The number of
  new scene nodes stayed at 933. The earlier six-slot version is preserved
  separately. It could not prepare the whole roster when the limit grew.
* **R reduces the measured cut rebind.** Restoring the surviving
  constraints took 400 / 292 / 294 / 399 µs for M5/R1/R2/M6.
  The initial controls differed by 20 µs. Full-step results and crowd
  admissions varied in both directions. R added 14,460 net engine bytes
  in the second room. No general registration speedup is established.
* **Both miss the complete step.** For a single intact death, subtract
  the nested owner cook once from its own complete interval. C still
  leaves 3.210 / 4.713 ms and R 3.756 / 3.428 ms. This arithmetic screen
  includes the observer and any waits. It predicts no attainable saving.
  Neither implementation qualifies for promotion or the remaining trial.

### Actor lifetime

M1 and M2 measure noise. M3 and M4 bracket C. M5 and M6 bracket R.
All event costs below are ms except the last column. Cold pair, one
death, two deaths and hand cut are whole steps. Cook and join are the
nested Jolt preparation queries and worker wait for one intact death.
Rebind covers joint restoration on the hand cut.

| Run | Cold pair | 1 death | Cook | Join | 2 deaths | Hand cut | Rebind µs |
|---|---|---|---|---|---|---|---|
| M1 | 21.0591 | 11.6435 | 8.0830 | 0.6470 | 20.7461 | 12.3127 | 402 |
| M2 | 19.8470 | 10.3777 | 7.3190 | 0.6100 | 20.4212 | 11.7763 | 382 |
| M3 | 25.4327 | 12.1421 | 7.6480 | 0.6670 | 21.7380 | 11.9058 | 561 |
| C1 | 19.1906 | 10.4215 | 7.2120 | 0.5160 | 18.8703 | 9.5979 | 1351 |
| C2 | 17.7678 | 11.9807 | 7.2680 | 0.5660 | 24.7015 | 9.8523 | 408 |
| M4 | 20.9403 | 12.8379 | 8.9820 | 0.6680 | 24.2431 | 16.2253 | 584 |
| M5 | 19.0970 | 11.2377 | 7.6350 | 0.6730 | 20.5234 | 11.2963 | 400 |
| R1 | 19.6513 | 12.5926 | 8.8370 | 0.8350 | 19.7226 | 10.9460 | 292 |
| R2 | 21.0505 | 11.1367 | 7.7090 | 0.7240 | 20.4614 | 12.7304 | 294 |
| M6 | 18.6440 | 11.1954 | 7.4280 | 0.6790 | 19.6064 | 11.5462 | 399 |

### Crowd

Room 1 and Room 2 include the complete 13-actor admissions in ms.
The second room also reports main-thread million cycles and net
engine bytes during admission. The rig pair covers only the two
supplied actors in that room. The last column counts individual
restore operations over 750 µs. Aggregate preparation must also fit.

| Run | Room 1 | Room 2 | Room 2 Mcy | Net bytes | Rig pair µs | Restore >750 µs |
|---|---|---|---|---|---|---|
| M1 | 60.4941 | 29.9894 | 74.4519 | 5532157 | 1979 | 20 |
| M2 | 52.2675 | 29.9495 | 72.9057 | 5532157 | 2202 | 27 |
| M3 | 43.2350 | 30.6199 | 70.8218 | 5532157 | 1982 | 21 |
| C1 | 61.9959 | 45.6956 | 112.8694 | 7461553 | 4587 | 21 |
| C2 | 51.0836 | 33.2076 | 79.0610 | 7461553 | 1988 | 25 |
| M4 | 44.2165 | 35.1665 | 87.3151 | 5532157 | 2043 | 24 |
| M5 | 49.4610 | 32.4776 | 80.6187 | 5532157 | 1930 | 22 |
| R1 | 41.3367 | 28.3813 | 70.1913 | 5546617 | 1794 | 22 |
| R2 | 59.5282 | 42.1208 | 103.7188 | 5546617 | 2122 | 25 |
| M6 | 70.5957 | 35.4336 | 88.2293 | 5532157 | 2021 | 20 |

### Whole workloads

Total includes opening, the measured steps, separate crowd admissions
and teardown. CPU reports main thread / observed worker pool in ms.
Windows CPU time has coarse resolution. Peak MiB gives sampled process
working set / engine high-water mark. The probes include observation
overhead. Net object and byte deltas include the effect of frees.
They cannot establish gross allocator traffic. The native counters identify
resources and operations. No per-allocation or scheduler trace was taken.

Step p95, p99 and maximum use nearest ranks in ms. Count every step over
3 ms before rounding. Refill peak covers the actor supply service.
The full clock includes deferred handoff, timers, engine work and the
completed scene read. Overlapping intervals are never added to it.

**Lifetime, 302 steps**

| Run | Total ms | CPU ms | p95 | p99 | Max | Misses | Refill peak µs | Peak MiB |
|---|---|---|---|---|---|---|---|---|
| M1 | 494.16 | 500.0 / 109.4 | 1.278 | 12.313 | 21.059 | 9 | 646 | 220.18 / 167.43 |
| M2 | 465.71 | 406.3 / 78.1 | 1.348 | 11.776 | 20.421 | 8 | 706 | 220.27 / 167.43 |
| M3 | 607.31 | 500.0 / 140.6 | 2.047 | 12.142 | 25.433 | 9 | 561 | 220.98 / 167.43 |
| C1 | 477.83 | 437.5 / 125.0 | 1.174 | 10.421 | 19.191 | 8 | 399 | 222.43 / 167.44 |
| C2 | 524.84 | 531.3 / 234.4 | 1.607 | 11.981 | 24.701 | 8 | 1608 | 221.56 / 167.44 |
| M4 | 509.21 | 484.4 / 62.5 | 2.058 | 16.108 | 24.243 | 8 | 573 | 220.27 / 167.43 |
| M5 | 496.29 | 437.5 / 109.4 | 1.452 | 11.296 | 20.523 | 8 | 438 | 219.82 / 167.43 |
| R1 | 510.61 | 515.6 / 93.8 | 1.278 | 12.593 | 19.723 | 8 | 443 | 220.39 / 167.44 |
| R2 | 569.44 | 515.6 / 109.4 | 1.638 | 12.730 | 21.050 | 9 | 1039 | 220.96 / 167.44 |
| M6 | 511.39 | 531.3 / 250.0 | 1.340 | 11.546 | 19.606 | 8 | 726 | 220.15 / 167.43 |

**Crowd, 1,180 steps**

| Run | Total ms | CPU ms | p95 | p99 | Max | Misses | Refill peak µs | Peak MiB |
|---|---|---|---|---|---|---|---|---|
| M1 | 3695.45 | 3578.1 / 1531.3 | 4.292 | 5.788 | 8.131 | 519 | 652 | 236.72 / 155.46 |
| M2 | 3895.99 | 3781.3 / 1125.0 | 4.855 | 5.801 | 9.313 | 642 | 958 | 237.03 / 155.46 |
| M3 | 3460.56 | 3046.9 / 625.0 | 4.528 | 5.373 | 7.798 | 362 | 464 | 236.42 / 155.46 |
| C1 | 3795.78 | 3531.3 / 921.9 | 4.699 | 6.077 | 7.187 | 483 | 780 | 241.42 / 157.86 |
| C2 | 3550.48 | 3359.4 / 812.5 | 4.519 | 5.732 | 7.848 | 387 | 1253 | 239.80 / 157.86 |
| M4 | 3553.60 | 3281.3 / 843.8 | 4.666 | 6.026 | 10.447 | 391 | 433 | 237.02 / 155.46 |
| M5 | 3505.31 | 3187.5 / 437.5 | 4.461 | 5.991 | 8.175 | 367 | 1118 | 237.42 / 155.46 |
| R1 | 3324.60 | 3265.6 / 453.1 | 4.217 | 5.361 | 6.760 | 305 | 501 | 237.56 / 155.55 |
| R2 | 4003.91 | 3875.0 / 968.8 | 4.797 | 6.152 | 9.142 | 631 | 950 | 237.14 / 155.55 |
| M6 | 3904.33 | 3859.4 / 843.8 | 4.608 | 5.421 | 16.002 | 616 | 575 | 236.52 / 155.46 |

## Reproduction

The retained captures below use native build
`cf8291320cc7f8ac5f10fc41f7323e71e5f6308094a148d48af9f18414ea3b53`.
The pinned input SHA-256 for lifetime and crowd is
`b07307fcc894e87d4fce8245de2bf9926b19b1fcbfa2aab5edd33fe91ce329c1`.
The 16-actor and initial stress input is
`cc02df8f918676696352859916830c44b5f0e94daba7dfe6d4f38390ca5e901e`.
The stopped replay adds the failure observer and uses
`669692ba3abe907f33f2f03ed910ea696f13ae715daf00bed31bcaabf66c2fd8`.
The two later timing fixtures compress large log lines after the work.

| Run | Actor lifetime | Crowd | 16 actors |
|---|---|---|---|
| M1 | 20261217T201524458504Z | 20261217T201152270883Z | 20261217T200315048162Z |
| M2 | 20261217T201539899164Z | 20261217T201211853173Z | 20261217T200424485483Z |
| M3 | 20261217T201606377061Z | 20261217T201241822711Z | 20261217T200449997395Z |
| C1 | 20261217T201621423815Z | 20261217T201300829754Z | 20261217T200506142414Z |
| C2 | 20261217T201635032783Z | 20261217T201318013782Z | 20261217T200520650701Z |
| M4 | 20261217T201648422472Z | 20261217T201335295637Z | 20261217T200534817789Z |
| M5 | 20261217T201711434715Z | 20261217T201406937576Z | 20261217T200557286573Z |
| R1 | 20261217T201727996379Z | 20261217T201424925954Z | 20261217T200612412797Z |
| R2 | 20261217T201742169673Z | 20261217T201441185455Z | 20261217T200625872128Z |
| M6 | 20261217T201756349180Z | 20261217T201459534003Z | 20261217T200641109299Z |

From `TerraForest`, verify the saved runs without launching the game.
The stopped diagnostic needs Python 3.14 or newer for standard-library
Zstandard support. It confirms the rejection. It cannot authorize a pair.

```powershell
py -3 -B tools/test_check_resident_physics.py
py -3 -B tools/check_resident_physics.py lifetime C --controls 20261217T201524458504Z 20261217T201539899164Z --verify 20261217T201606377061Z 20261217T201621423815Z 20261217T201635032783Z 20261217T201648422472Z
py -3 -B tools/check_resident_physics.py lifetime R --controls 20261217T201524458504Z 20261217T201539899164Z --verify 20261217T201711434715Z 20261217T201727996379Z 20261217T201742169673Z 20261217T201756349180Z
py -3 -B tools/check_resident_physics.py crowd C --controls 20261217T201152270883Z 20261217T201211853173Z --verify 20261217T201241822711Z 20261217T201300829754Z 20261217T201318013782Z 20261217T201335295637Z
py -3 -B tools/check_resident_physics.py crowd R --controls 20261217T201152270883Z 20261217T201211853173Z --verify 20261217T201406937576Z 20261217T201424925954Z 20261217T201441185455Z 20261217T201459534003Z
py -3 -B tools/run_resident_contact_cases.py encounter C --controls 20261217T200315048162Z 20261217T200424485483Z --verify 20261217T200449997395Z 20261217T200506142414Z 20261217T200520650701Z 20261217T200534817789Z
py -3 -B tools/run_resident_contact_cases.py encounter R --controls 20261217T200315048162Z 20261217T200424485483Z --verify 20261217T200557286573Z 20261217T200612412797Z 20261217T200625872128Z 20261217T200641109299Z
py -3 -B tools/run_resident_contact_cases.py stress M --verify-stop 20261217T200751534417Z 20261217T200933049336Z
```

Local tools and sources are retained with the
[development records](DEVELOPMENT_RETENTION.md#resident-physical-contact-2026-12-17).
Under `reports/retained_artifacts/resident-physical-<stage>-20261217.archive.json`,
`component` owns the timing inputs and `encounter` owns the 16-actor
comparison. `stress` and `ankle` retain the failing controls. `observer`,
`pairs` and `raw-order` preserve the earlier baselines, six-slot build
and diagnostic disagreements. The three
`resident-physical-record-<first-id>.archive.json` files own the raw
references. Check receipts contain the exact commands, pins and power
observations. The pre-change lifetime and crowd controls also matched the
final M gameplay outputs. Their timings belong to different builds.
The separate `resident-physical-review-20261218.archive.json` retains
the updated offline readers, tests and decision records. Its provenance
identifies the capture manifests by SHA-256.

The checked-in readers accept the recorded IDs above. The original
launch and build options remain in the local archive. Neither candidate
is authorized for a combined test or another stress comparison.
