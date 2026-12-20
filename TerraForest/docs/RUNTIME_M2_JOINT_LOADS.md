<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 joint load distribution in the engine

19 December 2026 · [Joint safety history](RUNTIME_M2_JOINT_SAFETY.md) · [Physical contract](RUNTIME_M2_PHYSICAL_CONTACT.md) · [Roadmap](RUNTIME_MILESTONES.md)

**Archived experiment.** The solver and the build steps below describe
the original investigation. Only the offline readers are in Git.

The [next coupled solver test](RUNTIME_M2_JOINT_CONTACT.md) completed
both piles and the partial wake. It remains disabled after hand and
torso overlap and a cost regression. The findings below are for TL1.

## Verdict

**Both tests rejected the new solver.** It kept every observed joint
under 80 mm, including the original failing knee. In the elevated pile
a foot went completely inside the floor and all 120 bodies stayed awake.
In the ground pile the solver stopped participating when a sleeping
actor woke one body at a time. Neither run establishes a safe
replacement for the original response.

| Cold case | Steam and private controls | Private tree solver TL1 | Gate decision |
|---|---|---|---|
| Elevated | 93.709 mm at step 53. Stopped. | 60.426 mm at step 41. All 722 settle steps measured. | 0/120 asleep. Right foot 455.124 mm below the plane. No push or lowering test. |
| Ground | 36.578 mm at step 27. All 1,082 steps completed. | 33.904 mm at step 14. Last active solve at step 569. | Rejected on incomplete solver coverage. Original physics continued on the changed state. |

The hard limit is strictly below 80 mm for the distance between joint
anchors at each completed physics step. It does not bound the distance
to a floor or the displacement inside an iteration. Those matter too.
The private engine is removed. All experiments stay disabled,
uncommitted and separate from construction and registration.
The complete 3 ms step remains open. **One of two M2 attempts used.**

[Step history](#measured-behavior) · [Cost](#measured-cost) · [Decision](#architecture-decision) · [Offline verification](#recorded-checks)

## Decision before testing

Test one bounded change to the reference solver in the approved private
Godot 4.7.2 build. Use original construction, registration and handoff.
Leave the ankle, ledge and H1 trials off. No GDScript correction, pose
replacement after the solve, extra world step, reduced collision model
or visual substitution. Keep the 60 Hz simulation, 16 velocity iterations,
8 position iterations, CCD, shape order, contacts, friction, masses,
joint angles and impulse requests. The contact history may change once
the new equations act. Do not mix histories across different engines.

**Mechanism.** A contact impulse on a hand changes the velocity at the
wrist. A local wrist correction changes the velocity at the elbow.
Sequential pair updates can leave residuals anywhere along this path.
In the [last recorded H1 solve](RUNTIME_M2_JOINT_SAFETY.md#h1-result-and-stopping-decision)
the hand acquired 58 new contacts from a falling actor in the same
solve that opened the wrist. The following tick was already too late.
A whole-body impulse cannot account for bending at the intervening joints.

**Owner.** The extra solve belongs inside Jolt, in the island that
already owns the dynamic bodies. Require actual contact between
separate intact articulations. A single rig stays on the original
path. This experiment is private to the protected temporary pile rooms.
It supports at most 16 intact trees of 15 dynamic members, 14 links,
eight swing/twist and six with locked translation. Treat inconsistent
topology, an unsupported link, stale state, missing telemetry or pool
overflow as failure. No player, save, broken limb or vehicle claim.

## Algorithm

Keep the original angular constraints and contact solver. Finish each
velocity iteration with one simultaneous equality solve on each
connected skeleton. Each 3D pin has a point Jacobian A mapping a
member's six velocities to v + w × r. Use a common world midpoint
for the two impulse arms to preserve both linear and angular momentum.
The correction minimizes kinetic change in the actual mass and inertia
metric subject to equal velocities at every pin. No restitution or
source of energy is added. Normal and friction rows use the redistributed
velocities on their next iteration.

For an edge from child c to parent p, eliminate the complete child
subtree. Write K for its inverse spatial mass after descendant
constraints and H = A K Aᵀ. The upward gain for the parent is
Kp Apᵀ (Hp + Hc)⁻¹. Use the same gain to update the parent's K by
a Schur complement. The downward gain is Kc Acᵀ Hc⁻¹. Cache both
per edge while orientations are fixed. Apply the upward gains to the
relative pin velocities from leaves to root. Then transmit the agreed
parent velocities to children in reverse order. This tree factorization
has linear work and storage per skeleton. No dense island inverse.

During each position iteration preserve the rotations just solved by
Jolt. Let d be the sum of child-minus-parent anchor offsets along the
path from the root, with zero at the root. The unique minimum of
Σ mᵢ |Δxᵢ|² under all the pin equalities is
Δxᵢ = (Σ mⱼ dⱼ)/(Σ mⱼ) − dᵢ. Apply these increments through
the solver's position step. This preserves the center of mass,
allows every member to carry load and leaves velocities alone.
Contacts are evaluated again on subsequent iterations. Hard pins
can trade separation for penetration. Record that risk independently.
Neither equation uses a gap threshold, fixture position, actor index,
frame number or the 80 mm acceptance value.

**Synchronization.** Small islands call the operation in the ordinary
iteration loop. On split islands the worker that retires the last
batch of the last split has acquired the contributions of all workers.
It applies the same operation before releasing the next iteration.
Skip velocity warm start. Reuse the solver's existing barriers. Finish
position work before the sleep test, bounds update and game observation.
Do not serialize the world or change which islands split.

## Frozen comparison and stop

* Reconstruct the recorded cold knee, sequential ankle and H1 wrist
  failures independently. Exercise the solver on those exact anchor
  offsets. A mathematical replay establishes feasibility only.
* Use the protected resident first-use fixture and an isolated process
  for each test. Test the elevated and ground piles independently.
  Preserve the original placements, four poses, eight actors,
  actual contacts, the push and support withdrawal. Two unchanged Steam
  controls per room describe portability. Use two unchanged controls
  on the private build before comparing M, new solver, new solver, M
  within each room. Pin the build, inputs and worker environment.
  Keep a separate source recording per engine, room and treatment.
* Compare all recorded rows within repeats, including multiplicity of
  contacts. Distinguish raw enumeration order. The first changed row
  must be downstream of the first shared island. Compare the stopped
  endpoint separately. If a baseline already passes, report regression
  coverage only. If a test fails, stop that cell at the first rejection.
  A failed elevated case cannot stand in for the independent ground case.
  No parameter sweep or new policy after a failure.
* Measure the real game through the completed world read on every step,
  plus the cost of the new work. Record operations, wall and thread
  times, peak memory, net allocation counters and first-use outliers.
  Compare identical input windows and report downstream differences.
  Headless checks have no rendered GPU workload.
* Require every raw joint distance below 0.080 m before rounding,
  the original motion and direct-state checks, 120/120 asleep after
  722 settle observations, the immediate push and 240 wake observations,
  then 120 observations after lowering the floor 120 mm. Every pelvis
  must descend over 60 mm. Preserve failures and unreviewed contacts.
  No candidate combination, normal-play change, scored route, performance
  promotion or use of the final attempt.

## Implementation and evidence boundaries

This is definition TL1 for **temporary** impact tests. The build hashes
both the tree equations (`joint_load_core.hpp`) and
the worker hook (`joint_load_jolt.hpp`). The same executable
takes either the unchanged path or the extra equations. The switch
requires a temporary contact proof, a private engine marker, a named
pile fixture and explicit selection. It cannot change a saved body or
a world running the installed engine. The probes only use current
physics bodies. No player tracking, traffic, camera, rendering or
replication work is part of the change.

The two joint frames have separate local origins relative to their
respective mass centers. For velocity, both moment arms reach the same
midpoint. For position, use the actual rotated local anchors, keeping
their exact offsets. Desired positional residual at all 14 links is
zero along all axes. There is no requested angular change in the
position correction. The next solver iteration still owns friction,
penetration and the original angular limits. This changes contact
response from the first shared solver island. Keep **all** deviations
from M visible. No tolerance for shipping has been granted. A persistent
version, migration rule, appearance checks and interaction review
would require separate work.

The body graph is recovered from the current Jolt joint endpoints.
Confirm one parent per child, a complete dynamic tree, locked
translations, the two expected joint types and actual contact
constraints connecting the trees. The topology is accepted only
within these fixtures. Production would require an explicit rig
registration and generation check. No identity survives a space update.
The worker retiring the last batch enters the calculation after the
split's atomic completion and before the release of the next pass.
It borrows the active island only for that call. The owner validates
all 16 velocity and 8 position passes per eligible tree after joining
the jobs. One shared bounded pool serves disjoint islands. No per-pass
heap allocation or additional game task is required by the equations.

The native checks (`m2_joint_load_spec.cpp`) cover
128 constructed velocity fields with anisotropic tensors, including
an off-axis term. They test equality at the pins, preservation of
linear and angular momentum, the resultant impulse at each subtree
root, kinetic orthogonality, energy, idempotence and invalid inputs.
[The independent reader](../tools/check_joint_load.py) supplies measured
offsets for the three stopped solves. The two calculations must agree
for every increment within 10⁻¹² m. The rounded results below model
float storage at the body origin. They do not reconstruct an impact.

| Recorded endpoint | Input gap mm | Largest required movement mm | Remaining gap mm |
|---|---:|---:|---:|
| Cold right knee, 53 | 93.709 | 156.763 | 0.000078 |
| Sequential left ankle, 51 | 95.692 | 162.193 | 0.000094 |
| H1 right wrist, 68 | 143.099 | 190.597 | 0.000049 |

The size of these movements rules out treating a late pose edit as
evidence of a safe impact. In the actual test measure every applied
increment and its entering and leaving residual inside the solver.
Recompute momentum and work from **actual rounded velocities**. Check
the impulse sum, moment sum around the pelvis and projection residual
against the incoming momentum magnitudes and energy, respectively.
The denominator adds one in the corresponding SI unit. Require each
normalized error below 10⁻⁵, negative aggregate kinetic work, absolute
pin velocity residual below 10⁻⁴ m/s, center drift and internal pin
residual below 10⁻⁵ m. These numerical checks are separate from the
unchanged game-facing 80 mm rule.

## Measured behavior

The protected tests ran from the main checkout at `4c90dcdc` with
local changes, seed 1703, AC power and Legion Quiet Mode. Each started
in a new process on a private desktop. No saved world or scored route
was used. The four Steam controls and six private controls reproduced
the same physical rows within each room. Steam and the private controls
matched each other on every decoded row and the separate failed pose.
Raw contact enumeration differed on up to 45 rows per elevated replay
and 4,687 per ground replay. Multiplicity and the ordered physical data
after canonicalization matched. We do not claim identical engine
timings, identical compression or portability to other content.

Both TL1 runs stopped the comparison at their first rejection. Each
has one measurement. No closing control or second TL1 run followed.
The first changed row in each room was the pelvis position of slot 0,
generation 32, at the first coupled frame. The handoff, identity and
geometry were unchanged. In the elevated room 109 of 438 aligned rows
changed beginning at step 17, engine frame 22. In the ground room
8,218 of 8,678 changed beginning at step 0, frame 5. All steps below
are zero-based.

![Maximum joint gaps in the first 100 steps and the full observations. Both control and TL1 stop early in the drop. The ground test switches back to the original solver.](evidence/joint-load-timeline.svg)

### Elevated pile

The original right knee on actor 4 opened from 65.462 mm at 51 to
75.399 mm at 52 and **93.709 mm at 53**. The first rejection interrupted
the row, so only 70 of 112 joint distances are available for that step.
The earlier sequential failure at 51 involved a different ankle and
history. This comparison uses cold starts only.

TL1 reached **60.426 mm** at the right knee of actor 2 on step 41.
At step 53 the largest of the 112 gaps was 0.00373 mm. The independent
reader reconstructed **80,864** distances through step 721. The
game rejected the phase because **0 of 120** bodies slept. No sleep
flag was set at any observation. There was no step 722 or later event.

| Step | Largest gap, mm | Actor 2 right foot, lowest to highest point in mm relative to floor | Floor contacts on that foot |
|---:|---:|---:|---:|
| 52 | 5.595 | −82.51 to +70.27 | 4 |
| 53 | 0.00373 | −105.01 to +82.30 | 3 |
| 54 | 3.712 | **−455.12 to −229.95** | 3 |
| 55 | 0.00333 | −90.21 to +116.30 | 4 |

The one-metre slab spans −1 to 0 m. The checker transformed all
157 points of the exact transferred foot at step 54. All were inside
the slab despite recorded floor contacts. The body origin was 369.30 mm
below the plane. Its reported vertical velocity was +0.025 m/s.
The lowest control point was 99.070 mm below the plane at step 36
before the control stopped. At the shared step 53 the same control
foot extended 37.59 mm below the plane. The control never reached 54.
Depth uses the supplied collision points, excluding margins. It
measures physical geometry independently of skinning and presentation.

**A bound on correcting that pose.** Fix the recorded rotations and
mass center of actor 2. First solve the 14 anchor equalities exactly.
The resulting extra vertical movement of the right foot is 0.000615 mm.
Now give every link the entire 80 mm tolerance. The relative change
in height between any two members can be at most 80 mm times the
number of edges between them. The mass-weighted mean height change is
zero. Weighting each bound by the transferred masses gives a mean path
length of 3.793262 from this foot, so the most generous lift is
**303.462 mm**. At least **151.66 mm** remains below the surface.
Even this bound ignores all other contacts and angular limits.
It applies to the recorded pose with fixed rotations and mass center.
It rules out a translation-only repair there. A floor impulse can
move the mass center during a coupled solve.

**The pile was still moving.** The final 30 observations cover
steps 692–721. Five members each had a pair of samples whose separation
exceeded 30 mm for any point inside a 1 m local radius, including the
measured shape. The strongest bound was **63.189 mm** for actor 3's
left hand between 693 and 720. For two poses, project the translation
onto an axis near their relative rotation axis. Subtract the largest
possible contribution from rotation over that radius. This gives
a conservative bound without guessing the hidden mass center.
The [sleep settings](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/modules/jolt_physics/jolt_project_settings.cpp#L46)
give a 15 mm test sphere radius over half a second. Two points this
far apart do not fit. Jolt [tests motion](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/thirdparty/jolt_physics/Jolt/Physics/Body/Body.cpp#L145)
before [sleeping the whole island](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/thirdparty/jolt_physics/Jolt/Physics/PhysicsSystem.cpp#L2490).
The diagnostic does not infer a hidden timer or force a body to sleep.

### Ground pile

All five controls passed. They reached full sleep at step 273 and held
it through 721. They also show a partial wake at 220 when one right
foot woke on another foot. A connected component can include a dynamic
member whose own joints are still inactive.

TL1 last processed a shared island on engine frame 574, step **569**.
At 570 actor 6 went from 15 sleeping members to 14. Only its head woke,
with four reported points against actor 4's left shin. Actors 7, 0
and 1 woke partially on steps 571, 572 and 573. This is the first
observed boundary consistent with preparation fault 2. Jolt
[selects active constraints](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/thirdparty/jolt_physics/Jolt/Physics/PhysicsSystem.cpp#L376)
before [contact can activate an individual body](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/thirdparty/jolt_physics/Jolt/Physics/PhysicsSystem.cpp#L1352).
The bridge (`joint_load_jolt.hpp`) built its table from
active joints and required every dynamic contact endpoint in that
table. A newly active head can have no entry. Fault 2 groups several
preparation failures. The record pins the last successful frame and
the partial wake, without identifying a specific failing instruction.

The engine then bypassed TL1 for the remainder of the run. The game
alone reported success. The solver check rejected it. The original
engine continued from the changed state, reached 120 asleep at 644,
and completed the push and floor withdrawal. The independent reader
checked **121,184** distances across that mixed run. The full-sleep
tail was 78 observations, down from 449. All eight pelvis drops
exceeded 60 mm, ranging from 113.22 to 126.75 mm in the mixed run
and 114.53 to 282.13 mm in the original. These are changed outcomes.
They cannot qualify TL1 for waking, settling or support withdrawal.

| Ground phase | Original max gap / floor depth, mm | TL1 run max gap / floor depth, mm | Original / TL1 run contact occurrences |
|---|---:|---:|---:|
| Settle | 36.578 / 67.936 | 33.904 / 109.112 | 739,766 / 782,668 |
| Push | 4.399 / 25.021 | 3.860 / 24.534 | 275,154 / 310,393 |
| Lower floor | 10.189 / 24.895 | 8.520 / 21.096 | 130,789 / 157,227 |

Floor and joint extrema can occur on different steps. The new
ground maximum depth occurred at 28, before the fault. The largest
recorded inter-actor point separation along a contact normal during
settling was 23.087 mm in the ground control and 37.175 mm in the
changed run. The elevated values were 54.798 mm before the stop and
257.570 mm in the longer TL1 run. These contact observations describe
manifold formation. They do not measure subsequent clearance. The
largest per-actor packet had 729 points across all observations,
below the 960 limit.

## Measured cost

Each elapsed interval starts at the turn and ends at the world's
completed physics read. It includes admission on the first step,
deferred work, simulation and engine waits. Comparisons and recording
follow the interval. These are isolated headless physics checks.
They have no rendered GPU workload. There is no FPS inference.

**The 3 ms requirement remains unmet.** Beyond admission, 272 of
721 elevated TL1 steps exceeded 3 ms. The post-opening p99 was
5.944 ms and the maximum was 7.522 ms. Among just the last 30 turns,
28 exceeded budget. The original stopped too soon for a matching
late comparison. Ground steps 1–569 cost 818.06 ms with TL1 against
496.97–612.39 ms on the private controls. The actor states, sleep
history and downstream contact work changed. A single rejected sample
does not measure a repeatable speed difference.

### Work inside the solver

| Counter | Elevated TL1 | Ground TL1 through last recorded work |
|---|---:|---:|
| Loaded updates / tree solves / peak trees | 685 / 5,381 / 8 | 560 / 2,230 / 6 |
| Inter-actor constraints | 57,565 | 10,272 |
| Velocity passes / position passes across trees | 86,096 / 43,048 | 35,680 / 17,840 |
| Split / all island passes | 16,056 / 16,440 | 6,240 / 20,304 |
| Preparation / velocity / position ms | 38.367 / 98.302 / 23.074 | 12.686 / 36.747 / 8.873 |
| Mean / peak summed ms per loaded update | 0.233 / 0.882 | 0.104 / 0.745 |
| Largest incoming / outgoing pin distance, mm | 307.180 / 0.000179 | 24.091 / 0.000147 |
| Largest single displacement, mm | 327.996 | 31.872 |
| Pin speed before / after, m/s | 31.979 / 1.84 × 10⁻⁶ | 10.596 / 2.72 × 10⁻⁷ |
| Maximum center drift, m | 4.14 × 10⁻⁸ | 4.04 × 10⁻⁸ |
| Normalized linear / angular / projection errors, × 10⁻⁸ | 3.40 / 3.04 / 6.24 | 3.27 / 3.17 / 6.65 |
| Cumulative kinetic work of velocity projections, J | −13,520.34 | −1,862.57 |

Internal extrema are over solver iterations on eligible trees only.
A temporary 307 mm residual here differs from a game-facing joint
measurement after all passes. Work sums include numerical checks.
Per-island wall intervals can overlap and omit bypass calls and the
failed preparation. Do not add these times to the already inclusive
turn intervals. The solver has 120,160 bytes of fixed shared state,
plus stack temporaries, and no new per-pass heap requests.

### Same input windows

The first two controls measure variability. The third private M starts
the planned comparison. The clock includes the failing step at 53.
Ground records cover the full game sequence, including the fallback.
M₁ versus M₂ differed by 10.27 ms on Steam and 6.40 ms privately for
the drop, and by 146.34 and 88.89 ms for ground. Direct CPU time from
Windows has 15.625 ms granularity here. A zero value can coexist with
nonzero cycles. Workers overlap the main thread. Net memory and live
objects measure changes during the intervals. They omit short-lived
allocations. Peak process working set includes the observer, with
the engine's own peak at most 153,592,980 bytes.

| Elevated | Check ID | Turns | Window ms | Main / workers ms | Main / workers Mcycles | p95 / p99 / max ms | >3 ms | Net bytes / objects | Peak MiB |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Steam M₁ | `20261219T231130316634Z` | 54 | 164.11 | 109.38 / 0.00 | 342.86 / 353.09 | 2.517 / 114.466 / 114.466 | 1 | 12684800 / 1493 | 222.94 |
| Steam M₂ | `20261219T231145778771Z` | 54 | 174.38 | 187.50 / 187.50 | 386.63 / 360.61 | 2.344 / 127.655 / 127.655 | 1 | 14736012 / 1493 | 220.54 |
| M₁ | `20261219T231314940448Z` | 54 | 156.59 | 156.25 / 93.75 | 354.77 / 380.26 | 1.589 / 113.013 / 113.013 | 1 | 12684800 / 1493 | 224.14 |
| M₂ | `20261219T231329923508Z` | 54 | 150.19 | 171.88 / 93.75 | 338.27 / 312.20 | 1.496 / 108.547 / 108.547 | 1 | 14736012 / 1493 | 221.67 |
| M | `20261219T231344770158Z` | 54 | 172.53 | 171.88 / 93.75 | 388.64 / 399.86 | 2.586 / 125.243 / 125.243 | 2 | 14736012 / 1493 | 221.07 |
| TL1 | `20261219T231359411421Z` | 54 | 160.93 | 156.25 / 156.25 | 339.85 / 313.50 | 2.673 / 113.667 / 113.667 | 2 | 12655424 / 1493 | 226.10 |

| Ground | Check ID | Turns | Window ms | Main / workers ms | Main / workers Mcycles | p95 / p99 / max ms | >3 ms | Net bytes / objects | Peak MiB |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Steam M₁ | `20261219T231214186967Z` | 1082 | 1270.05 | 984.38 / 2031.25 | 2450.57 / 6157.10 | 2.323 / 3.069 / 135.935 | 12 | 12895436 / 1496 | 225.44 |
| Steam M₂ | `20261219T231238494800Z` | 1082 | 1123.71 | 859.38 / 1875.00 | 2190.00 / 5046.25 | 2.033 / 2.622 / 118.005 | 4 | 14941848 / 1496 | 225.14 |
| M₁ | `20261219T231446786159Z` | 1082 | 1197.68 | 968.75 / 2562.50 | 2223.80 / 5472.16 | 2.420 / 3.553 / 115.324 | 22 | 12895852 / 1496 | 228.02 |
| M₂ | `20261219T231510278585Z` | 1082 | 1108.79 | 968.75 / 2656.25 | 2155.09 / 5429.08 | 1.942 / 2.695 / 112.028 | 7 | 14941848 / 1496 | 226.16 |
| M | `20261219T231531249222Z` | 1082 | 1043.17 | 921.88 / 1828.13 | 2000.95 / 4883.27 | 1.802 / 2.444 / 106.486 | 3 | 14941848 / 1496 | 225.49 |
| TL1 then original | `20261219T231551316323Z` | 1082 | 1364.92 | 953.13 / 2703.13 | 2509.24 / 6912.29 | 2.251 / 2.854 / 100.916 | 9 | 12766828 / 1496 | 226.41 |

**Private ground, steps 1–569 only.** This excludes admission and
everything after the last active TL1 update. The original mixture of
sleeping and active bodies remains part of each run's own cost.

| Run | Elapsed ms | Main / workers ms | Main / workers Mcycles | p99 / max ms | >3 ms | Net bytes / objects |
|---|---:|---:|---:|---:|---:|---:|
| M₁ | 612.39 | 500.00 / 1500.00 | 1054.61 / 3545.04 | 3.669 / 5.696 | 19 | 848334 / 222 |
| M₂ | 550.51 | 531.25 / 1734.38 | 1023.31 / 3174.68 | 2.863 / 3.878 | 5 | 848334 / 222 |
| M | 496.97 | 328.13 / 906.25 | 934.72 / 2716.85 | 2.224 / 2.948 | 0 | 848334 / 222 |
| TL1 | 818.06 | 531.25 / 1765.63 | 1370.46 / 5050.91 | 3.001 / 4.477 | 6 | 893838 / 222 |

In the elevated room steps 17–53 took 33.98 ms in TL1 versus 32.91,
31.28 and 35.07 ms with M. The comparison ends before the severe foot
penetration on 54. The full elevated TL1 recording includes 269,086
self contacts, 294,514 floor contacts and 359,124 inter-actor contacts.
The controls logged 10,749 occurrences before stopping. The failing
actor has its own packet outside that count. These workloads differ.

### Full private recordings

| Case | Receipt time (UTC) | Steps | Contacts | Elapsed ms | Opening ms | p99 / max ms | >3 ms | Wake ms | Lowering ms | Main / workers ms | Net bytes / objects | Peak MiB |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Elevated TL1 | `231359411421Z` | 722 | 922724 | 2191.04 | 113.67 | 6.030 / 113.667 | 273 | — | — | 1406.25 / 7187.50 | 12919792 / 1493 | 226.10 |
| Ground M | `231531249222Z` | 1082 | 1145709 | 1043.17 | 106.49 | 2.444 / 106.486 | 3 | 192.36 | 184.97 | 921.88 / 1828.13 | 14941848 / 1496 | 225.49 |
| Ground TL1 then original | `231551316323Z` | 1082 | 1250288 | 1364.92 | 100.92 | 2.854 / 100.916 | 9 | 148.50 | 137.76 | 953.13 / 2703.13 | 12766828 / 1496 | 226.41 |

Timing after the ground fault describes the changed game state running
on the original solver. Neither the push nor the floor withdrawal here
establishes a cost reduction for TL1.

## Architecture decision

Retain the tree calculation as a disabled, measurable component.
Reject its placement as a final correction after the contacts.
Solving the pins last can undo the support reaction. Further iteration
counts, extra damping or forced sleep would leave this conflict in place.

The next design must satisfy two requirements together.

1. **One solve for contact and joint motion.** Use the tree response
   when computing the effective mass an impulse sees at a contact.
   Propagate both linear and angular changes through the connected
   members while enforcing the existing limits. Include the supporting
   plane and the other actor in the same solve. Keep normal reactions
   compressive and friction bounded by the contact force. Check both
   the joint residual and remaining penetration after the last pass.
   A later skeleton translation has no authority to undo support.
2. **Own the current active graph.** Bind bodies to rig generations
   before stepping and build the solve from the links active in this
   iteration. A newly woken contact endpoint with no active link is
   a single dynamic body. It participates in the contact without
   writing to sleeping neighbours. Grow the active component as
   constraints wake. Record every active endpoint, wake transition,
   iteration and the first failure reason. Any missing coverage still
   rejects the whole comparison.

Return only with a design that demonstrates both properties, including
step 54 of the drop and the partial wakes. Repeat the two frozen rooms
through sleep, push and withdrawal with no solver fault. Recheck
penetration, changed contacts and visuals, then rerun the independent
reference suite before considering the two collision implementations
together. No permission to change physical tolerances or use the final
scored attempt follows from this test.

## Build and reproducibility

Original code is 0BSD. This report is CC0-1.0. The private development
engine uses the external tools recorded in the
[earlier build](RUNTIME_ENGINE_JOB_CLOCK.md#private-build-and-retention),
with the same release archive, SCons and LLVM inputs. The
preparation tool (`build_joint_solver.py`) inserts calls at
checked source hashes in a single disposable build tree. Neither
vendor sources nor the executable are included in the repository.

The exact [Godot release](https://github.com/godotengine/godot/commit/ed1daf0bf001b61586d9930840f2f1394092c079)
owns the [space update](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/modules/jolt_physics/jolt_physics_server_3d.cpp#L1623).
The integration points are the [Jolt iteration loops](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/thirdparty/jolt_physics/Jolt/Physics/PhysicsSystem.cpp#L1401)
and the [split completion boundary](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/thirdparty/jolt_physics/Jolt/Physics/LargeIslandSplitter.cpp#L123).
Jolt's [contact listener](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/modules/jolt_physics/spaces/jolt_contact_listener_3d.cpp#L232)
records a pair of world points at contact formation. Their difference
along the reported normal describes the reported interface. It cannot
establish clearance after the step.

Use the [retention procedure](DEVELOPMENT_RETENTION.md#same-step-joint-loads-2026-12-19).
From `TerraForest`, the independent checks below read local evidence
or constructed inputs without launching a game.

```powershell
py -3.15 -B tools/check_joint_load.py
py -3.15 -B tools/analyze_resident_ankle.py --check
py -3.15 -B -m unittest discover -s tools -p "test_joint_load.py"
py -3.15 -B -m unittest discover -s tools -p "test_*resident*.py"
py -3.15 -B -m unittest discover -s tools -p "test_godot_launch_policy.py"
```

The [offline reader](../tools/run_joint_piles.py) takes the room
`pile` or `ground_pile` and an engine group `steam` or `private`.
Use `--verify` and the saved IDs in order for offline verification.
The historical live procedure used `--run` for one group at a time,
then `tools/run_resident_contact_cases.py ROOM M --archive SOURCE_ID`
after the last reader. A new private run needs a fresh authorized
temporary build. The one-tree stages of `tools/build_joint_solver.py`
are `reserve`, `fetch`, `unpack`, `base`, `finish` in that order.
The first compile stage builds common objects. The second runs the
native proof, inserts the bridge and links the one executable. Reuse
the pinned source only. Never replace the Steam executable.

## Recorded checks

All 11 joint solver checks, 116 resident checks and 3 protected
launcher checks passed. These verify the measurements, implementation
and test infrastructure. The two gameplay rejections still stand.

The [independent reader](../tools/analyze_joint_piles.py) verifies all
twelve launch records in the timing tables, including the two
rejected solver outcomes. It reconstructs the contacts, anchors,
mass-weighted bound and sleep observations from local recordings.
This command expects both rejections and exits successfully only if
the saved findings reproduce.

```powershell
py -3.15 -B tools/analyze_joint_piles.py --check
```

For individual comparisons, the following commands deliberately
return a failure status when the physics or solver rejects the room.
They need no engine or additional simulation attempt.

```powershell
py -3.15 -B tools/analyze_joint_piles.py pile `
  --steam 20261219T231130316634Z 20261219T231145778771Z `
  --private 20261219T231314940448Z 20261219T231329923508Z 20261219T231344770158Z 20261219T231359411421Z
py -3.15 -B tools/analyze_joint_piles.py ground_pile `
  --steam 20261219T231214186967Z 20261219T231238494800Z `
  --private 20261219T231446786159Z 20261219T231510278585Z 20261219T231531249222Z 20261219T231551316323Z
```

The first restricted Steam launch `20261219T230835356378Z` also
showed the knee failure, but Windows certificate access failed.
It remains archived separately and is excluded from all comparisons.
The two clean Steam controls in each room ran on protected private
desktops with normal certificate access. A completed game room
can still have a solver failure. The original reader rejected
the unexpected sleep stop and preparation fault. The updated reader
identifies both, counts only real observations, and preserves both
rejections. No game inputs or solver settings changed between groups.

The private executable SHA-256 was
`c84c2457c1ffecc6733b305d47306fe35a73876a83169fe3066b9f27a95c763f`.
The verified build directory contained 27,734 files totaling
2,138,103,783 bytes at cleanup. It was removed after the last run.
No replacement engine is installed. Source and receipts use the local
`reports/retained_artifacts` store. The three records
`resident-joint-launch-20261219.archive.json`,
`resident-joint-engine-20261219.archive.json` and
`resident-joint-loads-20261219.archive.json` retain the original reader,
verified build metadata and final review respectively. Each source
recording is under `resident-physical-record-<source ID>.archive.json`.
No external engine binary or third-party source is included.
