<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Physical contact requirements

17 December 2026 · [Collision gate 2 of 4](RUNTIME_M2_COLLISION_DESIGN.md#implementation-order-inside-m2)
· [Implementation plan](RUNTIME_IMPLEMENTATION_PLAN.md#collision-ownership)
· [Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap)

**Decision.** Keep the pose-fitted physical body and original ordered
registration. Precompute the recipe, reserve storage and prepare engine
operations ahead of time. Build the final shapes from the actual pose.
The next actor, solver and loaded world must see the same results.
No change to live contacts, appearance or persistence is approved.

**Gate status.** [Construction and registration implemented separately](RUNTIME_M2_CONTACT_IMPLEMENTATION.md)
in the disabled game path. Both matched the paired burst checks. The
unchanged M control exceeded 80 mm at the left ankle in the far-origin
test. The [approved experiments](RUNTIME_M2_JOINT_SAFETY.md) met the
joint limit in that case and on the cold ledge with unchanged geometry.
Boot penetration increased at ledge step 15. The elevated
pile failed the same strict rule. The subsequent
[joint solver test](RUNTIME_M2_JOINT_LOADS.md) kept the observed
gaps below 80 mm. It failed the contact and sleep requirements in
the drop and lost coverage on a partial wake in the ground pile.
The [coupled follow-up](RUNTIME_M2_JOINT_CONTACT.md) completed both
piles and survived partial wakes. The hand entered its own torso
during the ordinary ground test and the single-head test. Check
material-point motion and self contact as well as finished joint
distances. The extra pass also increased ground-pile cost.
The [articulated test](RUNTIME_M2_ARTICULATED_CONTACT.md) handled
partial wakes. The elevated wrist reached 101.585 mm and the ground
replay diverged before the push. Close the private-engine experiments.
The next design must work through [stock physics](RUNTIME_IMPLEMENTATION_PLAN.md#stock-physics-boundary).
No combined comparison or replacement qualified.
A fixed convex piece per anatomical driver fails exact construction
before any timing test. Removing masked bodies has already changed
living movement. Keep both out of play. Preserve the [verified hit
reader](RUNTIME_M2_HITS.md) locally, disabled. M2 still has one attempt
left, zero qualified routes and no complete 3 ms result.

[Ownership](#what-can-change) · [Acceptance cases](#required-cases)
· [Evidence](#what-the-records-establish) · [Decision procedure](#how-to-decide)

## What can change

**M** is the local reference with [shared model preparation](RUNTIME_M2_RIG_COSTS.md),
the original pose fit, registration, joints and solver. The host or
offline world owns one gameplay pose and one physical lifetime per
generation. The capsule moves the living actor. The anatomical reader
answers hits. Articulated members resolve contacts. A visual mesh, LOD,
impostor or camera can never grant clearance, supply a pose or wake a body.
No new limb replication or save field follows from this gate.

| Boundary | Implementation freedom | Required observation |
|---|---|---|
| Construction | Compile source indices, weights, overlap rules and ordered groups once per revision. Reserve scratch before use. Jobs may calculate from immutable inputs. | At the real pose, produce M's exact ordered local points, transforms, margins, enabled flags and shape keys. Compare before cooking and again on the bound bodies. No previous pose, rest hull or guessed finger pose. |
| Registration | Prepare descriptors and storage outside the world. The world owner alone changes physics space, bodies and constraints. | Preserve world and generation, insertion and removal order, dormant server poses, pair exceptions, masks, shape order, joint configuration and first possible reader. Count every allocation and release. A pool must reproduce cold entry and slot reuse. |
| Handoff | Pin the fatal turn and revalidate the surviving branch at the deferred call. | End the motor, actions and capsule authority on time. Start the simulator, then write **all** transforms to scene and server before restoring constraints. Inherit velocity and deliver the intended impulse once. Compare the first solve, including unchanged contacts with changed motion. |
| Recovery | Prepare while hidden against the selected store revision. | Use the [eligible-tick calendar](RUNTIME_M2_AUTHORITY.md#what-the-simulation-owns). The saved path goes directly to saved geometry. A live death cannot borrow the restore calendar. |
| Release | Reuse immutable recipe data across generations. | Keep final callbacks, loot and pending writes. Release after the last reader. No stale command, exception, physics handle or late job may affect a replacement actor or a later room. |

The [driver proposal](RUNTIME_M2_COLLISION_DESIGN.md#3-contact-mechanics)
keeps the same body topology but changes the shape inputs. Registering
only at death also changes world history. Either change needs a separate
decision before it can become a gameplay rule. Retain the original path
to read existing worlds. Select the definition at world open.

The [33-piece proposal](RUNTIME_M2_FALLEN_RIG.md) separately retains
the current pose fit and registration history. It groups adjacent
finger segments on each hand. The added solid between fingers fails
exact compatibility before a new solve. The [stock trial](RUNTIME_M2_FALLEN_TRIAL.md)
confirmed a newly blocked 4 mm object, changed grip and an 83.658 mm
ankle gap in the elevated pile. Keep the existing definition and
strict limit. Neither layout passed the drop.

### Physical definition

* Use the [original controller](../addons/characters/runtime/zombie.gd),
  59-bone R4 pose, skin, morphs and body offsets. Keep the 0.24 m radius,
  1.74 m standing capsule, feet origin and crawl transition. Preserve all
  14 damage regions independently of physical shape selection.
* An intact rig has **15 members, 14 joints and 45 convex pieces**.
  Thirteen single hulls use 3 mm margins. Each hand has a palm and
  fifteen finger pieces in first-seen order with 2 mm margins on one
  member. Keep the opening around a rung. Margins belong to the solver.
  They grant no displacement allowance.
* Preserve authored mass, inertia policy, joint axes, limits and damping.
  Check 10 kg hips, 0.75 kg hands, 1.25 kg feet, 0.20 sole friction and
  0.85 elsewhere. Attached and detached members have different damping
  and bounce. Verify both. Exclude only the linked nearest physical
  neighbours in both directions. Keep all other eligible self contacts.
* Keep [Jolt](../project.godot) at 60 physics ticks/s, gravity 20 m/s²,
  16 velocity and 8 position iterations. Keep swept collision (CCD) on
  active members and normal gravity on release. No per-limb freezing
  to suppress a bad solve.

| Reader or state | Layer | Mask or policy |
|---|---|---|
| Living resident | `A = 1 << 16` | 15 OR A |
| Its masked physical members | 0 | 0, still registered in the original order |
| Physical corpse | `D = 1 << 18` | 7 OR D |
| Detached chain | D | 7 OR D OR A |
| [Player](../addons/player_runtime/native/movement.cpp) | 2 | Includes D for collision, excludes D from moving floor platforms |
| [Hinge](../addons/structures/native/hinged_doors.cpp) | Query | 12 OR A OR D, zero margin over the whole swing plus the separate player protection check at toggle |

Compare both sides of each allowed and denied pair. Preserve the other
participant's own filter. Record stable identities for comparisons and
validate the actual engine handles locally. Process-local numbers can
differ across launches.

## Required cases

Run each case against matched M controls. Freeze the inputs and expected
outputs before the candidate. A case needs an exercised interaction and
a nearby clear or ineligible control wherever a decision can flip.
Record both signs of separation, the boundary and the adjacent
representable inputs in the decision's native precision. Replay actual
approaches on each side as well. If the intended contact, clearance or
threshold was never reached, coverage is incomplete.

### Geometry and stability

Use the [stress setup](../tests/zombie_ragdoll_stress.gd). Sample idle,
right drag, two-hand attack and crawl at 0.55 s, four actors per scene
or eight per pile. Keep original rotations, offsets and impulses.
Settle for 8 s, 12 s for piles. Require **every member asleep** at that
checkpoint, zero health, no motor or animation. Wake and push Spine2
by (10, 2, −3) for the 4 s observation. Lower all supports by 0.12 m
and observe 2 s. Every pelvis must descend **more than 0.06 m**.
Compare the sleep history too. The final withdrawal checkpoint tests
movement and may still contain active members.

Throughout, require finite transforms and velocities, intact expected
joints, active CCD and strict peaks **below** 80 mm joint anchor separation,
2.5 m anatomical radius, 120 rad/s and 12 m/s. Only initial drop-pile
settling uses `sqrt(2 × 20 × 8 × 1.8) + 4` m/s. Apply limits to raw
values. Inspect every solve including transfer and the immediate impulse
sample. A sampled historical maximum cannot prove a between-sample bound.

| Case | Contact features and decisions to compare |
|---|---|
| Flat and far origin | Same sequence at the origin and translated by (1550, 45, 1550) m. Compare each to M at that location. Record floor point, normal, first ground member, rest and drift. |
| 20° slope and 18 stairs with 0.20 m rises | Compare slipping soles, riser and tread contacts, support switches and resting side. No new snag, slide, tunnelling or floating step. |
| 20 rubble blocks and wall at x = 0.9 m | Check each selected support and opposing contact, including simultaneous wall and ground constraints. Keep narrow gaps open and prevent corner penetration changes. |
| 2 m ledge | Apply (12, 0, 0) on death. Match edge retention or release, first fall, sweep and landing impulse. |
| Elevated and ground piles | Preserve every self and cross-owner link, order, load, sleep and wake. Test a bottom support edit while another member is loaded. |
| Severed | Cut left upper arm, right thigh, head and right forearm in the four poses. Count both groups per actor, validate every surviving joint endpoint and the detached root's own support. |
| Ladder grip | Use the [real rung](../addons/characters/ZombieLab/tests/runtime_behavior_check.gd) of 0.78 × 0.036 × 0.040 m at 0.30 m pitch. Reproduce the [climb release](../addons/characters/ZombieLab/tests/capture_runtime_ladder.gd) at the first animation sample ≥0.88 s with (0.4, 0, −0.8). Check both hands, neighbouring release ticks, grip loss and a clear rung. Compare which palm and finger slots touch, the clear channel through the curl, first separation and wrist motion. Reject a filled grip or fictitious launch. |

### Interactions and lifetime

| Case | Required outcomes in addition to exact comparison |
|---|---|
| Living overlap and retirement | Replay loaded, bare and cleanup blocks through the [first changed movement](RUNTIME_IMPLEMENTATION_PLAN.md#first-changed-movement). Capture steps 190–223 in detail. Check insertion history, initial overlap sequence, zero-motion recovery, slide order, floor point and later work. Repeat with distant disjoint physical groups. |
| [Walk over](../tests/zombie_corpse_walk.gd) | Use the real player from 2 m either side of the torso in +X, +Z, −X, −Z order. Without jumping, finish each within 240 ticks with horizontal miss <0.20 m, peak height >0.10 m, actual contacts and torso speed <3 m/s. Move away for 180 ticks. Require 15 asleep and speed <0.01 m/s. |
| Step eligibility | Match obstacle, overhead, forward, landing and support probes. Active members deny the assisted step. Preserve 0.30 m ordinary and 0.55 m resting-body lift. Rise must exceed 0.001 m and stay within lift +0.001 m. Above 0.301 m require a corpse landing. Include a gap, low ceiling and moving member entering mid-step. |
| [Moving hinge](../tests/door_animation.gd) and vehicle | Block opening and closing before motion and partway through with a living actor, active or resting body, severed part and vehicle. Match reason, blocked transition, frozen elapsed time and transform, save while blocked, resume on clearance. Include a near miss, actual moving-car contact and exit clearance. A strike against a door slab covers a different query. |
| Hits and branches | Compare central and off-centre impulses, inherited velocity, torque and torso or fallback member. Cut before death, during pending transfer and after activation. Remove reciprocal exclusions at the cut. Verify inherited velocities. Apply the cut impulse times each member’s fraction of branch mass. A left hand cut first leaves 14 members, 13 joints and 29 pieces on the corpse, plus one detached hand with 16 pieces when emitted. No duplicate impulse, action, ownership or loot. |
| [Load and impact](../tests/zombie_ragdoll_reactivation.gd) | Land, pause loot under load, resume, explicitly wake three times, then independently push Spine2, head and left leg with (6, 1, 0). Sample before waiting. Each physical push needs displacement >0.001 m and peak speed >0.1 m/s. Require actual player contacts, all 14 joints and 15 asleep at the end. |
| [Support withdrawal](../tests/zombie_rest_support.gd) | Lower 0.12 m under sphere, box, capsule, rotated part and a three-owner stack. After 90 ticks require individual drop >0.08 m and absolute error <0.025 m. Check all three stacked pieces within the same error at 120 ticks. Lower another 3 m in the individual test. After 12 ticks require vertical speed <−0.5 m/s, gravity, CCD and original damping. Retire a static handle with its owner alive and require a fall >1 m in 60 ticks. Free a group. No stale floor or timeout rest. |
| Hit and view parity | Replay the [hit suite](RUNTIME_M2_HITS.md) with the reader held fixed across physics variants. Preserve all 194 hits and 346 misses, aimed regions, blocked shots, tie winners, strike timing and damage. Compare R4, Human R11, two independent views and no draws using the verified reader for hidden queries. One host outcome per action. |

### Contact and save boundaries

* **Same solve.** Test [top load and impact](../addons/world_runtime/native/zombie_rest_body.cpp)
  alone and together. A player top load needs local normal Y <−0.25
  and absolute player vertical speed <1 m/s. An eligible external,
  non-ragdoll impact above 0.1 m/s wakes immediately even under load.
  Without a top load, member speed >0.1 m/s or spin >1 rad/s also wakes.
* **Next review.** Preserve every ordered contact and duplicate, shape
  pair, vectors, peer and terrain key. Require the previous complete
  solve from the same world and generation. Require a layer in mask 7
  and normal Y ≥0.2. For static geometry without a collider object,
  raycast ±0.04 m vertically at the contact and verify the hit normal.
  Check the ±0.025 m support probe separately on a stable island.
  Select lowest world Y, then skeleton index, the 21 unsigned contact
  words and signed patch key. Retain every island link, the existing
  review cadence and the 0.9 s supported quiet threshold for group sleep.
  Reverse and permute tied input to test the reducer separately from
  engine order.
* **Loss and saturation.** Keep fewer than `min(180 × local shapes, 960)`
  points per member and fewer than 960 per rig, within 108,824 bytes.
  Test the last legal count and first saturated count. Inject a missing
  member, stale generation and clipped report. Require no partial result
  or rest grant, unchanged review cadence and recovery on the next valid
  solve. Any unforced saturation fails the design.
* **Suspend and restore.** Hold registration, velocities and the old
  record at its old tick while unavailable. Withdraw it on wake until a
  fresh solve. Recheck ownership, range, terrain and store every grant.
  Match publication at eligible offset 73 intact, 57 without a hand,
  70 without the head and elapsed offset 78 after five unavailable ticks
  on the intact path. Hold early work hidden. Reject late work, stale
  completions and canceled generations. Publish collision, selection
  and loot together. Verify the first 16 downstream solves and the
  remaining replay at 30, 60 and 120 draws/s.
* **Save.** Request a save before and after transfer, mid-fall,
  after a cut, under load, frozen and at rest. Compare the same commit
  boundary and exact serialized bytes, inventory, identity, missing mask,
  position, yaw and optional 180-float pose. Reopen in a fresh process
  against **M reopened from the same input**. Match restored contacts,
  movement, loot and release. No resurrected branch or repeated effect.
  The [current store](../addons/player_runtime/native/corpses.hpp) omits
  velocities and individual finger frames. Uninterrupted motion is a
  separate property it cannot guarantee.

### Appearance and exceptions

At identical ticks log feature ID, opposing surface, signed gap or
penetration, normal, contact location and distance to the hit surface
and visible surface. For each fixed view compare the same model, pose,
camera and detail setting against its own M images at grip, release,
first impact, maximum stretch, rest, support loss and reload. Inspect
adjacent frames. Reject new clipping, gaps, hovering, sliding, snapped
wrists, false cover or a displaced target. Hidden views have no image
requirement and must produce the same world. Missing visual evidence
leaves appearance open.

The allowed change in authoritative observations and contact cues is
**zero**. Existing gaps between skin and hull are measured relative to M.
Numerical stability ceilings never authorize drift. If different mechanics
are desired, record the affected feature and case, coordinate frame,
signed limits in millimetres and degrees, tick window, visible cue,
permitted gameplay outcome and forbidden changes **before** implementation.
Require explicit approval, a separate definition ID and hash, frozen
expected results and a [versioned recovery policy](RUNTIME_M2_COLLISION_DESIGN.md#persistent-identity)
including frozen driver frames, velocities, branch ownership and the last
applied event. Validate migration on disposable data and retain the old
reader. Undeclared differences fail. No tolerance can be fitted after
seeing candidate results.

## What the records establish

### Construction

The two retained M controls agree. Across Live, Reload, Dual A, Dual B,
Hand removed and Replacement, 45 named pieces yield 254 input clouds.
Each left-hand piece has five poses, the rest six. For each piece, Δ
is its largest minus smallest diameter. The farthest pair of input
points gives the diameter of the convex hull. Both Δ columns show the
maximum per group. Live intact excludes Reload and Hand removed. The
named witness and error bound use all available poses.

| Group | Pieces | Live intact Δ mm | All Δ mm | Largest change | Shortest → longest | Error ≥ mm |
|---|---|---|---|---|---|---|
| Hips | 1 | 16.90073 | 22.68259 | Hips | Reload → Live | 5.6706 |
| Spine2 | 1 | 10.73334 | 15.07159 | Spine2 | Reload → Dual A | 3.7678 |
| Head | 1 | 2.77893 | 27.96606 | Head | Live → Reload | 6.9915 |
| Arm | 2 | 4.44337 | 12.86420 | LeftArm | Reload → Dual B | 3.2160 |
| ForeArm | 2 | 4.45601 | 16.71053 | LeftForeArm | Reload → Replacement | 4.1776 |
| Palm | 2 | 3.15206 | 6.56296 | LeftHand Palm | Replacement → Reload | 1.6407 |
| Finger | 30 | 0.01331 | 0.01331 | LeftHand Thumb2 | Dual A → Live | 0.0033 |
| UpLeg | 2 | 56.87742 | 89.22676 | LeftUpLeg | Replacement → Reload | 22.3066 |
| Leg | 2 | 27.29963 | 27.35904 | RightLeg | Replacement → Hand removed | 6.8397 |
| Foot | 2 | 9.46329 | 10.06154 | RightFoot | Reload → Replacement | 2.5153 |

A rigid placement preserves diameter. If a fixed hull is within distance
`e` of each pose hull in both directions (Hausdorff distance), the
diameters differ by at most `2e` per pose. Hence **e ≥ Δ/4** for at least
one pose, even with the best rotation and translation. Lower bounds round
down. A fixed left thigh must miss an input envelope by at least 22.3066 mm.
Even if restoration and damage get separate recipes, the 56.87742 mm
range across intact live deaths implies at least 14.21 mm of error
for one thigh. This measures pre-solver geometry. It predicts neither
penetration depth nor damage. Small diameter changes cannot establish
matching surfaces. Keep all finger slots. [Each hand used eleven different
external contact features](RUNTIME_M2_COLLISION_DESIGN.md#what-the-existing-poses-prove).

The [fifteen-primitive trial](RUNTIME_M2_BOUNDED_COLLISION.md) changed
both motion and contacts on the first solved sample in all six cases.
Reload includes the changed save from each run. In the full encounter,
living state diverged at pursuit step 81 and damage at 226, ending at
63.0 against M's 52.8. Retain the cheaper fit locally as rejected
evidence. It cannot supply the new reference.

### Registration

The earlier [registration experiment](RUNTIME_IMPLEMENTATION_PLAN.md#ordered-rig-registration)
removed 195 masked members. Zero-based steps and slots identify the first
movement difference in each block. This history is a rejection test for
registration changes, separate from the construction comparison.

| Block | Step | Slot | Original overlaps | Masked bodies removed | Position Δ mm | Steps with changed work |
|---|---|---|---|---|---|---|
| loaded | 196 | 11 | player → 9 | 9 → player | 0.562566 | 17 |
| bare | 196 | 11 | player → 9 | 9 → player | 0.562566 | 3 |
| cleanup | 208 | 10 | player → 8 | 8 → player | 1.940705 | 136 |

A second change kept the bodies but deferred initial joint setup.
Two first-solve contacts matched while three position coordinates on
hips, head and right foot changed. Keep both the contact and state checks.
[Original joint construction recovered parity](RUNTIME_M2_INTEGRATION.md#live-first-use).

### Historical safety checks

| Retained check | Coverage | Observed result |
|---|---|---|
| 60 Hz stress | 30 phases | 73.557 mm peak joint separation |
| Support lowered | 48 actors moved | 0/120 asleep in the drop pile at the end |
| Walk | 4 crossings | 113.60 mm worst horizontal miss, 2.866 m/s peak torso speed |
| Forest | 15 phases | 0.3201 m/s smallest physical push peak, 15/15 asleep at end |
| Ladder release | 1,678 hand samples per view | 82.9037 rad/s left hand at 66.67 ms |
| Late sampling | Missing initial read | 0.0988 m/s recorded for Spine2 |
| 30 Hz physics | 3 cases | 4 failures across separation and initial sleep |

The [packaged and forest summaries](../issues/zombie-ragdoll-stability/README.md)
cover earlier builds. The stress fixture sampled joint geometry every
sixth frame. The walk summary lacks per-tick angular and post-walk data.
The [grip](../addons/characters/ZombieLab/validation/r4.ladder.grip.final.json)
and [second angle](../addons/characters/ZombieLab/validation/r4.ladder.collapse.final.json)
agree on hand motion at 240 Hz. They cannot establish 60 Hz rung contacts.
The 30 Hz physics failures are independent of testing 30 draws/s.
These controls calibrate rejection and observation timing. They do
not qualify current M or a candidate on the complete case list.

## How to decide

**Freeze the comparison.** Use the same protected Steam build, Quiet
Mode, source and asset hashes, seed, fixed inputs, ordinals, available
space, worker configuration and history. Keep cold and primed histories
separate. Hold the hit reader constant within each comparison. Use the
visible M result as the hit oracle. Never use a hidden legacy miss as
ground truth. Run unchanged controls twice first. Record the event script
and compare bytes at every boundary before relying on summary hashes.

| Cell | Construction | Registration | Stop rule |
|---|---|---|---|
| M | Original | Original | If controls disagree, isolate the first mismatch. No candidate verdict on that input. |
| C | Revised | Original | Stop at the first incorrect feature, solve or downstream result. |
| R | Original | Revised | Start at admission. Stop at changed registration history, clearance, order, motion, first solve or release. |
| C+R | Revised | Revised | Only after both independent changes pass. Compare directly with M through the last reader. No compensating differences. |

Only run cells for changes actually proposed. After the two unchanged
controls, use M, candidate, candidate, M order. For each cell and case
record the input hash, paired run IDs, expected and actual work counts,
first and last observed tick, contact and state comparison, safety
peaks and verdict. A known violation **rejects** that cell. Missing
inputs, an unexercised case or missing observations leave it
**incomplete**. Stop on either.

Keep the first divergent tick, phase, actor and generation, member,
shape pair, input, ordered candidates, selected record, expected and
actual values and affected readers. Preserve improvements locally with
the reproducer. No automatic variant sweep.

**Physical pass** requires every applicable case, both repeats, zero
unapproved differences, all safety checks and reviewed appearance.
Include the deferred handoff, first solve and scene completion on one
timeline. A correct physical component still needs the [integrated
gate](RUNTIME_M2_COLLISION_DESIGN.md#implementation-order-inside-m2).

**Integrated gate still closed.** Carry the [one-world workloads](RUNTIME_M2_WORKLOAD.md#work-the-architecture-must-support)
through the 302, 1,180 and 1,480 step cases, including cold admission,
sixteen residents, twelve waking bodies, two arrivals, two departures
and two different deaths. Charge 30 new members, 28 joints and 90
bindings before both first solves. Include masked, detached, pending and
retiring owners. Test a legal larger blast, cancellation, exhaustion,
host plus two guests, actual attacks and mixed vehicle work. Preserve
52.8 reference damage and every earlier turn. Report wall time, CPU,
applicable GPU, counts, allocations, peak memory, waits, p95, p99,
maximum and misses including downstream work. Apply the
[cost comparison](FRAME_HEADROOM.md#comparing-system-cost) before
claiming a gain.

Require **every complete step ≤3,000 µs** and **aggregate preparation
≤750 µs per draw** including catch-up. Keep settlement tick 2360's
3,014 µs server and handoff interval charged until replaced by matched
evidence. No FPS substitution, skipped work or sums of unrelated best
runs. The [last comparison](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
remains reserved. Neither this review nor a physical pass activates a
change or spends the attempt.

### Reproduce this review

Run the [offline verifier](../tools/analyze_resident_contacts.py) from
`TerraForest`. The first two commands use checked-in data. The last
also needs the retained `resident-bounded-owner-20261217` and
`m2-rig-motion-20261216` archives with their referenced receipts. It
checks both M and primitive repeats, the original movement and activation
experiments and all three tables. No game launch or performance sample.

```powershell
py -3 -B tools/test_analyze_resident_contacts.py
py -3 -B tools/analyze_resident_contacts.py --checked-in-only --check
py -3 -B tools/analyze_resident_contacts.py --check
```
