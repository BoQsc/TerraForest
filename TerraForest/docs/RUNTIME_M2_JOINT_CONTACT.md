<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 joint forces, floor support and partial wakes

20 December 2026 · [Joint load experiment](RUNTIME_M2_JOINT_LOADS.md) · [Physical contract](RUNTIME_M2_PHYSICAL_CONTACT.md) · [Roadmap](RUNTIME_MILESTONES.md)

**Archived experiment.** Keep the original solver and native proof tools
in the local archive. The repository readers only verify existing records.

## Verdict

The [subsequent rotational test](RUNTIME_M2_ARTICULATED_CONTACT.md)
did not reproduce the large hand jumps. It failed the drop and
ordinary ground replay. The private solver work is closed.

**Both original piles and the partial-wake probe passed the numerical
room checks twice. Keep the solver disabled.** The new contact response
drove a hand into its owner's torso and produced a 431 mm jump
in the physics poses. Ground-pile cost also increased. The change is
uncommitted, the temporary engine is removed and no route was scored.
**M2.4 stays open. One of two M2 attempts has been used.**

| Eight-actor test | Original response | Coupled solver peak gap | First all asleep | Smallest pelvis drop | Steps over 3 ms after admission, two runs |
|---|---|---:|---:|---:|---:|
| Elevated pile | Knee opened 93.709 mm at step 53 | 20.002 mm | 413 | 114.238 mm | 270 / 318 |
| Ground pile | Completed at 36.578 mm | 20.000 mm | 301 | 110.505 mm | 16 / 30 |
| Single-head wake in ground pile | Wrist opened 173.243 mm at step 1,037 during withdrawal | 20.000 mm | 301 | 115.938 mm | 4 / 9 |

Each completed run has 1,082 steps including admission, 121,184 raw
joint distances, 120/120 asleep at the required checkpoint and eight
pelvis drops over 60 mm. The limit stays strictly below 80 mm.
The two original controls on Steam matched the unchanged private
response in each room. The extra one-head probe was private only.

[Hand regression](#hand-regression) · [Wake evidence](#wake-evidence) · [Cost](#measured-cost) · [Decision](#architecture-decision) · [Checks](#offline-verification)
## Decision before testing

Test a single coupled solver, JC2, in the approved temporary Godot
4.7.2 build. The [previous experiment](RUNTIME_M2_JOINT_LOADS.md#verdict)
closed the knee but drove a foot 455.124 mm below the floor, failed
to sleep and lost ownership of a waking head. A pin correction that
preserves the mass center cannot always pull a limb back above a
support. A real support can contribute an external impulse. A sleeping
joint cannot transmit a force through an inactive constraint.

The target here is safe behavior inside both original pile fixtures.
Keep the reference construction, registration and transfer. Keep the
360 shape pieces, 120 members, 112 joints, angular limits, exclusions,
friction, gravity, CCD, 60 Hz update and original 16 velocity and 8
position passes. No ankle, ledge, H1, construction or registration
trial runs alongside it. No change to normal play, presentation,
network data, saved state, power plan or Steam installation. Use no
scored run. **M2 has used one of its two attempts.**

### Ownership

* At the [engine's constraint lock](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/thirdparty/jolt_physics/Jolt/Physics/PhysicsSystem.cpp#L332)
  validate the complete registration. Identify bodies with both index
  and generation. Require eight intact trees, each with a single
  root, eight swing/twist links and six links with translation locked.
  Reject unrecognized topology, extra floors or unsupported shapes.
* At the first completed velocity pass on an island, read the engine's
  actual body, joint and manifold lists. Build a forest from **only the
  active edges**. A child can be a root for this step. A member newly
  awakened by another actor can be alone. It keeps its original
  contacts and can receive position support. No impulse crosses an
  inactive edge. No wake is requested by the solver. Rebuild on the
  next step, allowing every activated link to rejoin its parent.
* One worker owns a complete island at a time. Split islands use the
  last batch at the [existing completion barrier](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/thirdparty/jolt_physics/Jolt/Physics/LargeIslandSplitter.cpp#L156).
  The extra block keeps all the scheduled passes on participating
  islands, including cases where the original solver could exit early.
  Charge this to the candidate. At the end of the engine update,
  validate the counts and release borrowed body and link pointers.
  Keep bounded counters per step. No scene callbacks, new jobs,
  extra world steps or per-pass heap allocations in the added solver.

### Coupled equations

Keep Jolt's material, angular limit, actor contact and friction rows.
After each velocity iteration evaluate relative pin velocities at the
midpoint of the two anchor locations. If one step of mismatch would
exceed Jolt's [penetration slop](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/modules/jolt_physics/jolt_project_settings.cpp#L41)
of 20 mm, factor the active tree in its mass and inertia metric.
Project the velocities onto the pin constraints. Use that **same
factorization** for each compressive support impulse at a current
dynamic-side floor manifold point. With constrained inverse mass K,
normal row J, positive separation d and step h, the added impulse is

```text
λ = max(0, −(J v + d/h) / (J K Jᵀ))
v ← v + K Jᵀ λ
```

This is one sequential sweep on top of the original contact solve.
A separated point may close its gap. The added response never pulls
a body toward the floor. Later rows can disturb earlier rows. Check
the actual rounded velocities against the sum and moment of the
external impulses and the kinetic energy before each block. This
accounts only for the added work. See the [MIT treatment of unilateral
contact](https://underactuated.mit.edu/multibody.html) and [Erin Catto's
discussion of sequential impulses and position correction](https://box2d.org/posts/2024/02/solver2d/)
for the underlying methods. The implementation is original.

After each position iteration, query the transformed lowest hull
vertex of every active member, including each finger piece. Validate
the entire member is over the actual flat slab. Use its current top,
including after withdrawal. If a gap or depth exceeds the 20 mm
solver length, hold the new rotations fixed and correct the positions
together. Keep the tangent components of each pin residual projected
onto the admissible ball. Subtract the mass-weighted mean translation.
The remaining allowable vertical distance on edge i is

```text
wᵢ = √max(0, slop² − residual_x² − residual_z²)
```

Let tᵢ be the sum of vertical pin offsets from the active root and eᵢ
the current height of that member's lowest point above the support.
Solve the following vertical subproblem, then apply Δyᵢ = uᵢ − tᵢ.

```text
minimize  Σ mᵢ (uᵢ − tᵢ)²
subject to  uᵢ ≥ tᵢ − eᵢ − slop
            |uᵢ − u_parent| ≤ wᵢ
```

A subtree's best root value conditional on its parent is its free
optimum clamped to the parent interval. Propagate feasible lower bounds
upward, find each free optimum by a monotone derivative search bounded
to 40 iterations, then descend once. This solves the vertical problem
for the selected tangential residuals. It does not claim a global
minimum over rotations, friction and all contacts. No velocity is set
by the position pass. No branch uses 80 mm, an actor label, a test
step or a stored trajectory as a solver parameter.

The equations (`joint_contact_core.hpp`) reuse the original
tree operations (`joint_load_core.hpp`). The Jolt integration (`joint_contact_jolt.hpp`)
supports only the tested eight rigs over a single horizontal box.
It requires a private build, temporary contact mode, one of two named
pile rooms, a probe flag and explicit solver selection. This is a
physical response experiment. General terrain, ledges, severing,
moving supports, different rig sizes and normal gameplay are outside
its evidence.

## Frozen comparison and stops

1. Recheck the 128 original velocity fields, then 240 force cases (`m2_joint_contact_spec.cpp`)
   with 1–15 active members, non-diagonal inertia, external moments,
   no tensile force, no kinetic gain and an untouched sentinel.
   Independently verify corrections on eight recorded poses, including
   the 455 mm intrusion and the isolated head. A failed proof blocks
   the engine test.
2. Run two cold Steam controls per original room. In the single private
   executable run two unchanged controls, then control, JC2, JC2,
   control. Compare the Steam and private controls separately. Require
   identical pinned game inputs, exact repeat data within each cell,
   all original transfer rows and the first changed solve. Preserve
   raw-order differences separately. Stop a cell at its first genuine
   rejection. Still check the other original room independently. No
   solver revisions, parameter sweeps or combining candidates here.
3. For each original room, require the unrounded joint distance strictly
   below **80 mm** on every step, the original speed, radius, CCD and
   direct-state checks, 120/120 asleep after 722 observations, the
   immediate (10, 2, −3) Spine2 push to each actor and 240 wake steps.
   Lower the slab 120 mm for 120 steps. Every pelvis must fall more than
   60 mm. Check all 121,184 joint distances from saved poses per full
   recording and measure burial independently using transferred points.
   Track changes in self, actor and floor contacts. A different physical
   response remains subject to review even if the room completes.
4. Separately, use the same private schedule in the ground room with a
   **single** (1, 0, 0) impulse to the sleeping head of slot 6. Require
   exactly one member awake immediately, partial participation during
   the next solve and propagation through the active links. Preserve
   the rest of the checks. This probe cannot replace either standard
   push. If the identical settling prefix already fails, do not replay
   it to get a different result.
5. Reject any solver fault, missing active history, wrong pass count,
   unbalanced added impulse or energy gain. Require relative impulse,
   moment and positive kinetic errors below 10⁻⁵, maximum pin speed
   residual below 10⁻⁴ m/s in the extra block, and horizontal mass
   center drift and downward correction below 10⁻⁵ m. Check active pin
   gaps and depths after each block against engine slop plus 10⁻⁵ m
   for floating-point storage. These are numerical checks internal to
   the experiment. Keep the separate game-facing limits unchanged.
6. Measure admission through completed world read, including the cold
   step, and compare the same subsequent windows. Report wall time,
   main and sampled pool CPU counters, allocation deltas, peaks,
   solver work and downstream output differences. Durations inside
   different workers can overlap. Headless checks have no rendered
   GPU workload. Never count them as the complete 3 ms route or use
   them to claim 61 FPS. Keep the experiment disabled and uncommitted.

### Equation results

All 128 original fields, 240 new cases and eight measured inputs
passed the native and independent checks. Replaying the saved 455.124 mm
intrusion with fixed rotations needed **359.26 mm** of mass-center
lift to leave both the largest pin residual and remaining intrusion
at 20 mm. This is a static feasibility check on an already bad pose.
The live solver needs to prevent that deep an excursion. The isolated
head needed zero displacement. See the proof reader (`check_joint_contact.py`).

## Completed-step evidence

All four unchanged private observations per standard room matched
the corresponding Steam records in decoded game rows, including the
stopped knee witness. The same private engine ran with JC2 off and
on. Its two treatments per room agreed exactly in canonical game
output, solver history and operation counts. Source streams also
preserve the enumeration order. The order changes between launches,
so compare each repeated contact with multiplicity and retain the
permutation counts. No visual or network samples enter the equations.

| Room | Phase | Peak joint mm | Step, slot and member | Deepest point mm | Step, slot and member | First all asleep | Last asleep | Contacts |
|---|---|---:|---|---:|---|---:|---:|---:|
| Elevated | settle | 20.002 | 66, 6, RightUpLeg | 20.902 | 100, 2, RightArm | 413 | 120 | 1,220,620 |
| Elevated | push | 3.616 | 733, 2, RightArm | 20.718 | 796, 1, LeftHand | 805 | 120 | 457,410 |
| Elevated | withdraw | 7.010 | 973, 6, LeftHand | 20.000 | 983, 1, LeftFoot | 962 | 120 | 224,292 |
| Ground | settle | 20.000 | 16, 6, RightLeg | 20.000 | 171, 7, RightFoot | 301 | 120 | 660,205 |
| Ground | push | 20.000 | 755, 4, LeftArm | 20.000 | 798, 2, RightArm | 861 | 120 | 246,908 |
| Ground | withdraw | 10.978 | 973, 1, RightFoot | 20.000 | 1014, 3, RightFoot | 962 | 120 | 124,011 |
| Single impulse | settle | 20.000 | 16, 6, RightLeg | 20.000 | 171, 7, RightFoot | 301 | 120 | 660,205 |
| Single impulse | push | 3.239 | 722, 5, LeftFoot | 20.000 | 722, 3, RightFoot | 752 | 120 | 236,882 |
| Single impulse | withdraw | 20.000 | 1023, 4, RightArm | 20.519 | 1053, 4, LeftFoot | 962 | 30 | 122,102 |

Steps and actor slots start at zero. Physical frame is step + 5. The
first sample of the withdrawal can still be asleep. Every member was
active at step 966 in all three treatments. The withdrawal tests
movement. The single-head variant ended with 30 members asleep and
90 still active. The original ground controls first slept at 273,
28 steps earlier than the changed ground response.

* **Elevated.** The formerly failing right knee on slot 4 measured
  19.99965 mm at step 53. Slot 2's foot at step 54 had a deepest
  point 19.99999 mm below the slab, compared with 455.124 mm in the
  previous private experiment. The unchanged elevated control
  had already stopped at step 53. Its largest measured intrusion
  before the stop was 99.070 mm.
* **Ground.** The deepest original point across settling was 67.936 mm.
  Step 27's slot 0 left ankle changed from 36.578 mm to 20.000 mm.
  Joint separation after the push grew from 4.399 to 20.000 mm at
  the phase peaks. The ordinary JC2 ground run never needed partial
  ownership. An independent wake was essential to test it.
* **Single head.** The stopped slot 6 wrist measured 0.234 mm at the
  same step 1,037 with JC2. A different actor's right hand developed
  a new motion problem in this changed trajectory.

The world check reconstructs the child and parent pins from the
transferred death pose and both body transforms. For depth, transform
the original shape input points through their piece and body transforms.
The solver measures the current Jolt hull vertices. These measurements
are distinct. A 20 mm internal bound left a maximum of **20.902 mm**
on the original inputs. The measured floor is not exact clearance.
The spread between the internal, single-precision game and independently
reconstructed pin peaks is also retained.

## Wake evidence

The first single-head control stopped on an unexpected ground-room
wrist gap. The original launcher assumed ground controls would finish.
The [partial-wake check](../tools/run_joint_wake.py) revalidated
that exact reference by its hash, slot, joint, step and distance. It
kept the same protected measurement methods and original command,
then ran the remaining control, control, JC2, JC2, control. All four
controls stopped at the same wrist. The reference remains a failure.
There was no additional solver build, alternate stimulus or discarded
baseline. Both the control and treatment share all 5,787 rows with
their respective full-push ground test until the immediate wake.

Only slot 6's head received the impulse. Its velocity was 0.222222 m/s
along +X. The other members received no immediate velocity. The
entire owner was already awake at the completed step. This directly
distinguishes the single impulse from the state after physics.

| Step | Direct state after solve | Active graph before sleep |
|---:|---|---|
| 721 | All asleep | No solver work needed |
| 722 | 15 awake on slot 6 and two on slot 5 | 17 members, 14 links, a full rig and two singletons. Three cross-actor constraints touched isolated endpoints. |
| 723 | Both rigs fully awake | 30 members and 28 links. No partial component. |
| 752 | Both rigs asleep again | Ordinary sleep allowed |
| 966 | All 120 awake after lowering the slab | Full membership restored |
| 1,028 | Three rigs woke partly, with 9, 5 and 1 members active | 90 members, 70 links, 15 singletons |
| 1,034 | All 120 awake again | All eight rigs complete |

Across seven partial steps, the worker visited 32 partial components,
including 23 singletons. There were 26 actor contact constraints
with at least one such singleton. The engine finished without fault
and continued through 140 further nonpartial active steps after
the first partial one. The raw wake rows and island lists agree on
active population on 1,079 of 1,082 steps. On three steps, islands
slept after the worker sampled them. The 105 additional active member
observations before sleep are accounted for. The reader verifies
that one consistent mapping from engine roots to gameplay actors
exists throughout. Two assignments fit the single-head recording.
It does not infer a unique slot from the registration order.

## Hand regression

**Reject the response for gameplay.** A small wrist gap can coexist
with a large movement of the attached hand. This is measured in
authoritative poses, with no camera, skin, LOD or impostor.

| Slot 4 right hand | Ordinary push, steps 762–767 | Single-head test, steps 1,017–1,022 |
|---|---:|---:|
| Unchanged path length over six steps | 0 mm | 0.226 mm |
| JC2 path length over six steps | 1,750.884 mm | 1,781.438 mm |
| Net movement across the window | 442.926 mm | 488.270 mm |
| Largest origin movement | 431.109 mm at 763 | 365.441 mm at 1,021 |
| Range over all 1,121 hand points on that step | 218.934–624.606 mm | 210.781–470.770 mm |
| Reported linear speed × one step on that step | 22.814 mm | 1.228 mm |
| Hand contacts with its own Spine2 / all hand contacts | 211 / 211 | 197 / 339 |

At step 761 in the ordinary test a point on hand piece 4 was at
least **51.337 mm inside** the authored torso. The unchanged hand and
torso had at least **132.840 mm of clearance**. In the separate test
at step 1,017, the corresponding bounds were **41.935 mm inside**
and **149.114 mm clear**. These are geometric bounds on the supplied
convex shapes, independent of the contacts' pre-solve point positions.

The [reader](../tools/analyze_joint_contact.py) constructs a tetrahedron
from four of the torso's 557 transformed vertices. A positive signed
distance from the hand point to all four inward-facing planes proves
containment. Their minimum is a conservative lower bound on distance
to the outside of the convex torso. The ground witness uses hand point
216 and torso indices 418, 424, 439 and 514. The withdrawal witness
uses hand point 290 and torso indices 398, 463, 492 and 525. In the
controls a separating projection of all hand and torso vertices proves
clearance. The same point order was used in both recordings.

The origin is distinct from the mass center. At step 1,020 the hand
origin moved 301.83 mm and its final velocity implied 5.52 mm of free
drift. Even allowing every possible local offset within a 1 m radius,
the difference between actual displacement and that drift is at least
174.55 mm. For the ordinary ground run the strongest bound is 148.46 mm
at step 765. The test subtracts the drift and bounds the largest
rotational contribution along a projection direction. This captures
the whole solver, including native position work, CCD and sleep.
It cannot assign a particular correction to one internal iteration.

### Check the downstream change

| Common actor samples | Pose first differs | First contact packet change | Feature changes | Cross-actor link changes | Sleep changes |
|---|---:|---:|---:|---:|---:|
| Elevated, 428 | 9 | 10 | 117 | 70 | 0 |
| Ground, 8,656 | 4 | 5 | 8,578 | 7,479 | 1,035 |
| Single head, 8,302 | 4 | 5 | 8,224 | 6,882 | 916 |

First differences are steps. The others are counts of aligned
actor samples with different results. A feature uses both shape
indices, the local member and the opposing identity, keeping repeated
points. A cross-actor link compares the local member and opposing
actor. All first pose differences are on slot 0's hips. Dormant,
transfer and installed geometry rows remained identical. The stopped
member itself is checked separately from the common rows.

In the complete ground room, floor contacts rose from 453,435 to
479,498 and actor contacts from 208,180 to 212,688. Self contacts fell
from 484,094 to 338,938. Fewer contacts did not give equivalent
motion. The six-step ordinary push window had 211 right-hand
contacts with the same torso and no other contact partner for that
hand. Peak packet sizes stayed within the original 960-entry limit.

## Measured cost

**No 3 ms solution.** For the ground room the redesigned post-admission
mean and charged CPU cycles both exceeded the unchanged ranges. The
elevated treatment exceeded 3 ms on 270 and 318 of 1,081 subsequent
steps. Its controls stopped too early to compare the entire room.
The single-head variant was faster over the common interval and
had different contact and sleep histories. No performance credit.

The fixture brackets the real world update through the completed read.
It includes the immediate push and admission where applicable.
Use the private controls for within-engine comparisons. Treat the
unchanged pair and the bracketing controls together as four samples.
Steam runs test portability. A common time span can still contain
different work once the poses change. The table excludes the first
step to expose ongoing work. Cold admission is reported separately
and remains charged.

| Common steps | Mean ms, M | Mean ms, JC2 | p99 ms, M | p99 ms, JC2 | Main + sampled pool Mcycles per step, M | Same, JC2 |
|---|---:|---:|---:|---:|---:|---:|
| Elevated 1–53 | 0.738–0.960 | 1.029–1.067 | 1.748–3.143 | 3.226–3.360 | 6.234–10.051 | 8.503–9.367 |
| Ground 1–1,081 | 0.944–1.050 | 1.142–1.211 | 2.276–3.148 | 3.203–3.540 | 7.085–7.720 | 10.369–11.138 |
| Single head 1–1,037 | 0.835–0.939 | 0.758–0.830 | 2.429–2.900 | 2.427–2.870 | 5.716–6.817 | 4.828–5.653 |

The elevated runs averaged 1.955 and 2.067 ms after admission, with
p99 at 5.444 and 6.108 ms and maxima of 7.076 and 14.167 ms.
The ground runs had 16 and 30 overruns even after admission.
The JC2 opening step cost 101.9–129.6 ms across all three tests.
This includes the original eight simultaneous first uses and test
checkpoints. These are isolated headless physics rooms. They do
not represent a rendered frame or an integrated gameplay budget.

### Extra solver work

| Room | Active steps | Islands | Live links | Actor manifolds | Slab manifolds | Block solves | Points visited | Normal impulses | Position blocks | Hull vertices |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Elevated | 587 | 939 | 65,744 | 91,303 | 60,508 | 1,289 | 22,630 | 4,487 | 20,504 | 47,485,952 |
| Ground | 552 | 1,490 | 47,558 | 13,693 | 62,113 | 598 | 14,977 | 3,311 | 19,474 | 34,343,896 |
| Single impulse | 448 | 1,306 | 37,754 | 9,611 | 46,291 | 607 | 15,727 | 3,296 | 14,399 | 27,274,896 |

| Room and pass | Bind ms | Prepare ms | Velocity ms | Position ms | Sum ms | Largest step sum ms | Step |
|---|---:|---:|---:|---:|---:|---:|---:|
| Elevated 1 | 6.770 | 5.938 | 47.694 | 287.711 | 348.113 | 1.703 | 790 |
| Elevated 2 | 7.005 | 5.939 | 48.582 | 295.774 | 357.301 | 2.122 | 1017 |
| Ground 1 | 8.485 | 4.337 | 32.573 | 223.161 | 268.556 | 1.760 | 111 |
| Ground 2 | 6.843 | 6.057 | 36.496 | 237.685 | 287.081 | 3.013 | 50 |
| Single impulse 1 | 4.150 | 2.351 | 23.746 | 142.460 | 172.706 | 1.367 | 1062 |
| Single impulse 2 | 4.416 | 2.561 | 25.241 | 150.470 | 182.689 | 1.837 | 26 |

The counters measure time inside the new work, summed across
participating islands. The last two columns exclude binding. Worker
intervals can overlap on the same step. **Never add those numbers
to elapsed time or subtract them as guaranteed savings.** They also
exclude any longer native iteration schedule and downstream contacts.
The position block accounts for 82–83% of the measured extra time.
It visits 27.3–47.5 million hull vertices per room and performs
14,399–20,504 position projections. The count alone cannot separate
vertex work from tree solving. The solver state, including history,
uses 202,544 fixed bytes plus worker stack storage.

**How much of the overrun lies outside the timed blocks?** On each
recorded step after admission, give full credit for every nanosecond
of added preparation, velocity and position work even if workers ran
in parallel. The two elevated recordings still have **114 and 155**
steps above 3 ms. Give the entire run's registration bookkeeping
time to the smallest remaining overruns first to remove as many
as arithmetic permits. That leaves **67 and 107** above budget.
The summed excess after all credits is 68.16 and 121.81 ms.
Ground has five and eight left after the first credit, the separate
wake has zero and three. The second credit can cover those on paper.
This intentionally generous calculation fixes the recorded timeline,
including changed downstream work, hook overhead and scheduling.
It cannot predict a fresh run or establish a minimum cost for
another design. Speeding up only the added equations cannot account
for all the elevated overruns.

| Room | Peak gap entering block | Gap leaving | Depth entering | Depth leaving | Largest member shift | Largest added pin speed residual |
|---|---:|---:|---:|---:|---:|---:|
| Elevated | 226.616 mm | 20.000 mm | 59.351 mm | 20.000 mm | 153.980 mm | 1.819e-6 m/s |
| Ground | 228.101 mm | 20.000 mm | 72.597 mm | 20.000 mm | 205.457 mm | 7.439e-7 m/s |
| Single impulse | 351.069 mm | 20.000 mm | 72.597 mm | 20.000 mm | 321.266 mm | 7.439e-7 m/s |

The entering gap is the largest residual at an internal iteration
boundary. All reported game-facing checks use the completed step.
A solver may move a member by hundreds of millimeters inside a step
and still report small finished gaps. The separately measured hand
movements above show why both checks matter. Across the three
treatments the maximum normalized impulse and angular errors were
below 3.3 × 10⁻⁸, the downward and horizontal drift below 7.1 × 10⁻⁸ m
and the added velocity projection recorded no positive kinetic gain.
This calculation excludes the native solver and position changes.

### All measured windows

The following totals use the shortest available time span per group,
**including** cold admission and any failing step. Durations are
milliseconds. M is the original response. The private order is two
reference checks followed by M, JC2, JC2, M. CPU time counters are
coarse on this host. Cycles and elapsed time are reported separately.
Net engine bytes and object deltas cover the indicated window. They
cannot reveal the total number of allocation calls.
Peak working set is process-wide over the entire run. No GPU work
was requested. The source recordings follow the existing bounded
retention rules. Peak engine memory was 146.48 MiB to rounding in
the JC2 runs.

| Elevated | Check ID | Turns | Window ms | Main / workers ms | Main / workers Mcycles | p95 / p99 / max ms | >3 ms | Net bytes / objects | Peak MiB |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Steam M₁ | `20261220T002742871610Z` | 54 | 219.13 | 156.25 / 0.00 | 424.46 / 440.02 | 2.805 / 160.089 / 160.089 | 2 | 12684848 / 1493 | 222.86 |
| Steam M₂ | `20261220T002928412457Z` | 54 | 178.37 | 140.63 / 156.25 | 371.55 / 319.36 | 2.196 / 127.718 / 127.718 | 1 | 14736060 / 1493 | 220.21 |
| M₁ | `20261220T003045463008Z` | 54 | 172.24 | 140.63 / 203.13 | 384.54 / 489.28 | 2.245 / 121.387 / 121.387 | 1 | 12684848 / 1493 | 224.06 |
| M₂ | `20261220T003056470715Z` | 54 | 156.74 | 171.88 / 312.50 | 328.48 / 348.69 | 1.920 / 112.548 / 112.548 | 1 | 14736060 / 1493 | 221.36 |
| M | `20261220T003104983290Z` | 54 | 157.81 | 140.63 / 0.00 | 338.29 / 344.49 | 2.121 / 112.007 / 112.007 | 2 | 14736060 / 1493 | 221.05 |
| JC2 | `20261220T003114168185Z` | 54 | 175.97 | 203.13 / 203.13 | 375.57 / 409.89 | 2.906 / 121.458 / 121.458 | 2 | 12666344 / 1493 | 226.91 |
| JC2 | `20261220T003138913827Z` | 54 | 186.19 | 140.63 / 109.38 | 381.02 / 448.37 | 2.222 / 129.630 / 129.630 | 2 | 14718704 / 1493 | 224.65 |
| M | `20261220T003203631296Z` | 54 | 146.98 | 109.38 / 109.38 | 330.68 / 298.43 | 1.565 / 107.872 / 107.872 | 1 | 14736060 / 1493 | 220.25 |

| Ground | Check ID | Turns | Window ms | Main / workers ms | Main / workers Mcycles | p95 / p99 / max ms | >3 ms | Net bytes / objects | Peak MiB |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Steam M₁ | `20261220T002953214462Z` | 1082 | 1211.76 | 1046.88 / 1984.38 | 2416.56 / 5739.32 | 2.059 / 2.715 / 121.479 | 4 | 12895996 / 1496 | 226.12 |
| Steam M₂ | `20261220T003013228388Z` | 1082 | 1270.79 | 937.50 / 2640.63 | 2449.14 / 6067.77 | 2.407 / 3.142 / 131.358 | 14 | 14945496 / 1496 | 225.03 |
| M₁ | `20261220T003231001935Z` | 1082 | 1148.90 | 859.38 / 2156.25 | 2278.50 / 5854.92 | 1.998 / 2.838 / 128.704 | 7 | 12899500 / 1496 | 226.93 |
| M₂ | `20261220T003251306221Z` | 1082 | 1253.69 | 656.25 / 2046.88 | 2407.76 / 6101.37 | 2.374 / 3.181 / 118.638 | 19 | 14941992 / 1496 | 225.51 |
| M | `20261220T003308401866Z` | 1082 | 1171.09 | 1031.25 / 2656.25 | 2386.77 / 6299.42 | 2.012 / 2.603 / 123.882 | 2 | 14941992 / 1496 | 224.40 |
| JC2 | `20261220T003324938381Z` | 1082 | 1346.50 | 968.75 / 3531.25 | 2623.68 / 8900.79 | 2.476 / 3.293 / 112.238 | 17 | 12769324 / 1496 | 225.88 |
| JC2 | `20261220T003343931016Z` | 1082 | 1435.59 | 1078.13 / 3687.50 | 2802.44 / 9589.24 | 2.602 / 3.650 / 126.989 | 31 | 14816420 / 1496 | 225.32 |
| M | `20261220T003404970857Z` | 1082 | 1148.62 | 828.13 / 2328.13 | 2317.74 / 5667.67 | 1.926 / 2.276 / 116.620 | 1 | 14941992 / 1496 | 224.75 |

| Single impulse | Check ID | Turns | Window ms | Main / workers ms | Main / workers Mcycles | p95 / p99 / max ms | >3 ms | Net bytes / objects | Peak MiB |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| M₁ | `20261220T003439584518Z` | 1038 | 1089.53 | 890.63 / 1937.50 | 2147.89 / 4972.35 | 1.934 / 2.456 / 120.169 | 3 | 12918844 / 1496 | 227.07 |
| M₂ | `20261220T003634172464Z` | 1038 | 974.76 | 906.25 / 1531.25 | 1871.91 / 4354.00 | 1.849 / 2.506 / 108.435 | 3 | 14964840 / 1496 | 224.47 |
| M | `20261220T003651819782Z` | 1038 | 989.98 | 687.50 / 2000.00 | 1840.18 / 4518.79 | 2.047 / 2.963 / 105.630 | 10 | 14972904 / 1496 | 225.05 |
| JC2 | `20261220T003706515199Z` | 1038 | 888.15 | 609.38 / 1390.63 | 1699.55 / 3595.13 | 1.692 / 2.469 / 101.925 | 4 | 12900892 / 1496 | 226.05 |
| JC2 | `20261220T003721606220Z` | 1038 | 968.59 | 750.00 / 2140.63 | 1803.89 / 4353.93 | 2.149 / 2.979 / 107.955 | 10 | 14951492 / 1496 | 225.75 |
| M | `20261220T003736969363Z` | 1038 | 1100.38 | 828.13 / 2921.88 | 2168.43 / 5253.07 | 2.027 / 2.513 / 126.872 | 4 | 14964840 / 1496 | 226.35 |

### Full runs and stopped prefixes

These totals use the first private control and both JC2 runs in
each group. The corresponding UTC IDs above distinguish all repeats.
Elapsed totals include the opening. The phase columns give observed
totals and include a stopped prefix where applicable.

| Case | Receipt time (UTC) | Steps | Contacts | Elapsed ms | Opening ms | p99 / max ms | >3 ms | Wake ms | Lowering ms | Main / workers ms | Net bytes / objects | Peak MiB |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Elevated M | `003045463008Z` | 54 | 10749 | 172.24 | 121.39 | 121.387 / 121.387 | 1 | — | — | 140.63 / 203.13 | 12684848 / 1493 | 224.06 |
| Elevated JC2 | `003114168185Z` | 1082 | 1902322 | 2234.42 | 121.46 | 5.463 / 121.458 | 271 | 388.11 | 288.90 | 1578.13 / 7953.13 | 12765364 / 1496 | 226.91 |
| Elevated JC2 | `003138913827Z` | 1082 | 1902322 | 2364.31 | 129.63 | 6.128 / 129.630 | 319 | 368.27 | 316.32 | 1734.38 / 8156.25 | 14817724 / 1496 | 224.65 |
| Ground M | `003231001935Z` | 1082 | 1145709 | 1148.90 | 128.70 | 2.838 / 128.704 | 7 | 206.28 | 179.55 | 859.38 / 2156.25 | 12899500 / 1496 | 226.93 |
| Ground JC2 | `003324938381Z` | 1082 | 1031124 | 1346.50 | 112.24 | 3.293 / 112.238 | 17 | 298.15 | 251.17 | 968.75 / 3531.25 | 12769324 / 1496 | 225.88 |
| Ground JC2 | `003343931016Z` | 1082 | 1031124 | 1435.59 | 126.99 | 3.650 / 126.989 | 31 | 336.33 | 261.80 | 1078.13 / 3687.50 | 14816420 / 1496 | 225.32 |
| Single impulse M | `003439584518Z` | 1038 | 1092718 | 1089.53 | 120.17 | 2.456 / 120.169 | 3 | 230.13 | 109.93 | 890.63 / 1937.50 | 12918844 / 1496 | 227.07 |
| Single impulse JC2 | `003706515199Z` | 1082 | 1019189 | 978.13 | 101.92 | 2.672 / 101.925 | 5 | 107.73 | 217.55 | 687.50 / 1578.13 | 12872748 / 1496 | 226.05 |
| Single impulse JC2 | `003721606220Z` | 1082 | 1019189 | 1058.33 | 107.95 | 2.979 / 107.955 | 10 | 127.88 | 230.08 | 796.88 / 2750.00 | 14923348 / 1496 | 225.75 |

## Architecture decision

Retain the **active-component ownership** and the force-balance tests.
The evidence supports solving real active edges, preserving separate
sleepers and allowing ordinary reattachment. Retain the floor-aware
equations as a disabled comparison. Do not select JC2 for gameplay,
combine construction and registration, change the normal engine or
spend the remaining performance attempt.

The extra position pass only sees pins and the slab. It can undo
a dynamic self-contact separation on the final pass. Jolt still
owns the hand and torso collision, including rotation. The recordings
prove new self-overlap and large movement. They do not identify
which native or added row caused the first penetration.

The follow-up design gave **one island solver** responsibility for
pins, angular limits, self contacts, actor contacts and support.
Use the projected response of both active trees for a dynamic pair
and the shared tree for two parts of one actor. Include the cross
terms for two bodies in one tree. Use one accumulated normal impulse
and one friction budget per contact row with consistent warm starting.
Re-evaluate relative geometry after rotations before accepting any
final position change. Preserve the existing shape identities, raw
contact deliveries and physical events. Keep bounded work per island,
record unresolved constraints and cost, and reject an unsafe result.
The [subsequent test](RUNTIME_M2_ARTICULATED_CONTACT.md#what-failed)
rejected that design. Keep the tests as evidence, and leave solving
to the bundled engine in the game.

Use the saved hand and torso checks as an offline regression test
before another live comparison. Require independent
evidence of a feasible self-contact response and a cost model for
the entire step. Any live replacement needs the original controls,
the partial-wake test, direct contact and pose checks, retained failure
witnesses and a new review of motion and cost. The unapproved
physical differences and the [remaining contact cases](RUNTIME_M2_PHYSICAL_CONTACT.md#required-cases)
still gate production.

## Offline verification

From the project directory, these commands read the originals and
the local receipt-owned archives. They do not start an engine or
use the final attempt.

```powershell
py -3.15 -B tools/analyze_joint_contact.py --hands
py -3.15 -B tools/analyze_joint_contact.py --check
py -3.15 -B -m unittest discover -s tools -p "test_joint*.py"
py -3.15 -B -m unittest discover -s tools -p "test_*resident*.py"
py -3.15 -B -m unittest discover -s tools -p "test_godot_launch_policy.py"
```

The [full reader](../tools/analyze_joint_contact.py) checks 22 receipts
and eight source recordings. Success means the saved results,
including both unsafe reference stops and the hand regressions,
reproduced. The [counter reader](../tools/read_joint_contact.py)
rejects incomplete or unbalanced participation. The original solver
and ankle reviews remain available through
`tools/analyze_joint_piles.py --check` and
`tools/analyze_resident_ankle.py --check`. The original joint, resident and
protected-launch suites covered 26, 116 and 3 checks respectively.

The historical protected runner
used `ROOM steam --run` and `ROOM coupled --run` for `pile` and
`ground_pile`. The independent `ground_pile partial --run` stopped
on the wrist. The pinned continuation used
`tools/run_joint_wake.py --continue-reference` once while the original
source was live. Its offline `--verify` form accepts all six recorded
IDs. The first unexpected stop is included in the comparison.
No further private launch is authorized by this build allowance.

The one-time build (`build_joint_solver.py`) used the pinned
Godot 4.7.2 source ed1daf0bf001b61586d9930840f2f1394092c079 and the
existing external development tools. Stages were reserve, fetch,
unpack, base, proof and finish. The private binary SHA-256 was
`586db4ec1dec4758b9ca3f3362d98a5776e4367961d44eeb40dbf5919329e169`.
After verifying ownership, checksums and the archive twice, cleanup
removed only its 27,742 files totaling 2,138,442,924 bytes. The local
retention store keeps `resident-joint-engine-20261220.archive.json`,
`resident-joint-contact-20261220.archive.json` and
`resident-physical-record-<source ID>.archive.json`. No external
source or binary is shipped. New original code is 0BSD. No assets
or license exceptions were introduced.
