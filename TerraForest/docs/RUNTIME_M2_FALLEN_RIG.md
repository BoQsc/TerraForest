<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2.4 · Fallen character physics

20 December 2026 · [Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap) · [Contact rules](RUNTIME_M2_PHYSICAL_CONTACT.md) · [Workloads](RUNTIME_M2_WORKLOAD.md)

**Decision after testing.** The [stock trial](RUNTIME_M2_FALLEN_TRIAL.md)
changed grip and clearance, failed the elevated drop, and gave no
reliable step saving. Keep the original 45 pieces. The design below
records the hypothesis and stopping conditions for that comparison.

**Original proposal.** Keep stock Steam Godot 4.7.2 and bundled
Jolt. Give the world one physical representation for a fallen character,
independent of how many players see it. Keep 15 independently moving
parts and 14 joints. Reduce collision pieces from **45 to 33** by
grouping neighboring finger segments on each hand. Feet, wrists and
the spine still move independently.

**The gameplay decision is whether a small object should be able to
pass between the index and middle fingers, or between the ring and
little fingers.** Under the proposal, those two gaps can become solid.
They do not become new damage targets. The original interaction rule
remains in force until a separate decision on that change. Reject
any new cover, lost shot, rung snag or blocked player action.

No change to the game, engine, save reader, network or difficulty is
authorized by this design. The smaller piece count establishes no
timing gain. M2 has used one of two attempts. Keep the final comparison
reserved and the two construction and registration changes separate.

**Safety remains open.** The stock drop reached 93.709 mm at a knee.
The [strict 80 mm rule](RUNTIME_M2_PHYSICAL_CONTACT.md#geometry-and-stability)
still applies to every joint. Grouping fingers gives no reason to
expect that knee failure to disappear. Do not start a hand experiment
as a way to repair a knee, relax the test or reopen engine work.

[Player interactions](#which-interactions-need-physics) · [Stock rig](#one-stock-rig) · [Evidence for keeping joints](#why-keep-the-joints) · [Decision](#decision-and-stopping-conditions)

## Which interactions need physics?

Use a simple test. Remove every camera and animation effect. The
world must still answer the questions below, for one player or many.
Individual fingers have no separate damage, cutting, loot or movement
rule. What matters physically is whether a hand catches, supports,
pushes or blocks something, and whether the player can see why.

| Player-visible question | Decision and owner | What a view can do |
|---|---|---|
| Can I walk over it, stand up or pass a door? | Keep collision for active and resting bodies. The player motor alone decides the step and clearance. Active bodies deny assisted stepping. Retain the 0.30 m normal limit, 0.55 m resting-body exception, overhead, forward and landing checks. A rise over 0.301 m needs a corpse landing. A limb cannot act as a moving platform. | Smooth the camera or place a foot after the result. |
| Can a door close, can a car pass, can a part jam the gap? | Keep the actual swept obstruction, mask, blocked interval and resume behavior, vehicle impact and exit checks. An emitted severed part keeps its own physical lifetime. A sleeping body still occupies space. | Draw the hinge, car and debris. Never clear a blocked path. |
| What catches a fall or wakes a pile? | Jolt owns impacts, sliding, self contact, contact with other bodies, loads and independent motion. The world validates support from completed contacts. Preserve gravity, rung release, terrain loss, partial wake and attachment to the same generation. | Draw secondary jiggle, cloth and cosmetic fragments. These never enter the gameplay space. |
| What did I hit? | Keep [14 anatomical regions](RUNTIME_M2_HITS.md#what-owns-a-hit), missing parts, occlusion, closest eligible surface, action timing and ordered damage. A query needs no extra rigid body. Route an accepted impulse to the physical member at the actual point. | Show a confirmed strike, reaction or effect. A skinned hand, LOD or impostor cannot choose a target. |
| Can I cut or search it? | Sever the actual surviving branch once. The trunk keeps the single loot identity. Solo search uses the 3 m anatomy ray. Shared search rechecks the authoritative eye, chest point, 3 m range, 0.45 m aim allowance, obstruction and container permission. Detached pieces never grant another inventory. | Show a prompt and authorized contents. Visual aim assistance grants no permission. |
| What persists or reaches another player? | Save identity, membership, physical state and inventory at a coherent boundary. The host owns the physical result even for an interaction outside the first camera. | Interpolate authorized state. Fingers, cloth, scars and visual detail have no separate network bodies or contact events. |

The rules come from [navigation](NAVIGATION_STANDARD.md#profiles-and-geometry),
[door occupancy](../addons/structures/native/hinged_doors.cpp),
[world targeting](../addons/characters/runtime/zombie_world.gd),
[severing and impulses](../addons/characters/runtime/zombie.gd) and
[search](../addons/player_runtime/corpse_loot.gd). Preserve the
[existing pair filters](RUNTIME_M2_PHYSICAL_CONTACT.md#physical-definition).
In particular, an attached body and a detached part have different
masks against living actors. Sleeping, suspension, removal and a hidden
view are four different states.

## One stock rig

```text
Hips  10 kg
├─ Spine2  19 kg
│  ├─ Head  4.5 kg
│  └─ Each arm  2.2 kg → forearm  1.5 kg → hand  0.75 kg
└─ Each thigh  7 kg → shin  3.2 kg → foot  1.25 kg
```

This is the physical parent tree. The anatomical damage tree and save
order remain distinct. The intact mass is 65.3 kg. A torso hit routes
to Spine2. Hips is the fallback where the existing rules require it.
Keep one [PhysicalBone3D](https://docs.godotengine.org/en/stable/classes/class_physicalbone3d.html)
per attached member under the existing
[PhysicalBoneSimulator3D](https://docs.godotengine.org/en/stable/classes/class_physicalbonesimulator3d.html).
Keep stock rigid bodies and joints for detached chains. Preserve the
authored joint frames, eight cone joints and six 6DOF joints at
elbows, wrists and ankles, damping, 0.20 foot friction and 0.85
elsewhere. Exclude only direct physical neighbors, reciprocally,
until cut.

The engine handles collision pairs, constraint solving, worker scheduling,
sleep and completion. Keep 60 Hz, gravity 20 m/s², 16 velocity iterations,
eight position iterations and continuous collision detection. Use the
existing public registration and direct-state callbacks. No solver
patch, second integration, per-limb clamps, active-to-static replacement
or new physics world.

### Hands as contact regions

Use [multiple convex shapes on one body](https://docs.godotengine.org/en/stable/tutorials/physics/collision_shapes_3d.html).
There are already only two hand bodies. The existing 32 hand shapes
are pieces of those bodies. The new proposal uses ten pieces per hand.

| Local slots | Solid | Input from the actual pose |
|---|---|---|
| 0 | Palm | Original palm |
| 1–3 | Thumb | Separate thumb segments 1, 2 and 3 |
| 4–6 | Index and middle | One convex piece per matching level, from knuckle to tip |
| 7–9 | Ring and little | Same three levels on this pair |

Keep all 13 non-hand shapes untouched. Group by authored **name**,
since the two hands have different input orders. In the member's
local frame concatenate the paired point sets in the stated order
and give each group to one stock `ConvexPolygonShape3D`. Keep the
original 2 mm hand and 3 mm other margin inputs. [Jolt margins](https://docs.godotengine.org/en/stable/tutorials/physics/using_jolt_physics.html#collision-margins)
affect the cooked surface. They provide no clearance allowance.

Keep the palm, thumb and the three bend levels separate. Never take
a convex hull across the whole hand, palm to fingertip or along a
bent finger. Preserve the channel around the ladder rung and the
separation between the two finger pairs as explicit test cases.
Two pairs limit the width of each new surface to adjacent digits.
One band across all four fingers would also span the middle gap.
Every surviving attached or emitted hand uses the same recipe.
A camera, prop, current contact or sleep state cannot switch the rig.

### Work admitted

| Load | Bodies | Joints | Current pieces | Proposed pieces | Removed |
| --- | --- | --- | --- | --- | --- |
| Intact | 15 | 14 | 45 | 33 | 12 |
| Two new deaths | 30 | 28 | 90 | 66 | 24 |
| Pile | 120 | 112 | 360 | 264 | 96 |
| Retained | 180 | 168 | 540 | 396 | 144 |
| Turnover peak | 210 | 196 | 630 | 462 | 168 |
| 2× turnover | 420 | 392 | 1260 | 924 | 336 |
| 4× turnover | 840 | 784 | 2520 | 1848 | 672 |

Each load counts intact falling or retained bodies only. The 1× peak
includes twelve earlier bodies **plus** two deaths before retirement.
The 16 living residents, masked members, pending arrivals, releases and
detached owners still count separately. A severed hand leaves 14 bodies,
13 joints and 23 pieces attached. Its separate body has ten pieces and
no joint to the forearm. The cut conserves piece count and mass if the
part is emitted. A previously missing part must never be recreated.

This removes twelve shape bindings per intact death, **26.7% of the
pieces**. It removes zero rigid bodies, zero joints and zero input
vertices. There are fewer, larger hulls to cook. The original contact
capacity and real callback cost remain chargeable. Do not book a
proportional CPU or memory saving.

## Handoff and lifetime

1. **Living.** One motor and capsule own movement. Keep today's masked
   registration, body order and physical exceptions. Removing idle
   registrations previously [changed living movement](RUNTIME_M2_PHYSICAL_CONTACT.md#registration).
   Prepare the immutable slot map and reserve scratch without publishing
   another collider. A query or a view cannot start simulation.
2. **Fatal turn.** Pin the world, actor, generation, missing mask, exact
   pose, velocity, impulse and event order. Stop the living turn and
   capsule on schedule. Revalidate cuts at deferred activation. Start
   the simulator, restore every surviving transform in the scene and
   server, then rebind joints and deliver the impulse once. Keep the
   first possible contact and scene completion on the same timeline.
3. **Contact and cuts.** Use the actual new slot and opposing feature
   in each delivered point. Keep order, multiplicity, patch and normal.
   Never synthesize old finger IDs, average points or infer a support
   from the display. Remove both neighbor exclusions at a cut. Transfer
   each surviving subtree once with the prescribed velocities, branch
   mass shares and its own collision mask. Keep earlier cuts absent.
4. **Rest and partial wakes.** Separate immediate player load and impact
   from [support review](RUNTIME_M2_AUTHORITY.md#what-the-simulation-owns).
   Use the preceding complete solve for the right generation, including
   support probes, deterministic ties and 0.9 s of supported quiet.
   Missing or clipped evidence denies rest. Allow a head or hand to
   wake a subset. Preserve actual sleep flags, normal gravity and CCD.
   On support loss recheck the full affected group. No assumed whole-body
   wake, timeout rest or forced limb position.
5. **Suspend and recover.** Retain registration and velocities during
   unavailability. Invalidate stale support before resumption. Reserve
   the original publication appointments. The proposed intact recipe
   would take 61 operations if only the twelve installs disappear. Finish
   privately and wait until eligible tick 73. Keep 57 without one hand,
   70 without the head and 78 elapsed after five paused ticks intact.
   A live death gets no restore delay. Publish collision, selection and
   loot together. Retire only after pending commands and writes drain.

Keep the world definition immutable through save, load and reconnect.
Select the existing definition for existing worlds. Retain the reader
for its 180-float pose. A new definition needs a distinct ID and hash,
the hand map, frozen shape inputs or an exact reconstruction recipe,
pose, membership, branch owners, velocity, sleep, impulse cursor and
one inventory. Validate all records before publication. Test fresh
reopen against the same version. Never convert an old world implicitly.

Keep today's [replication contract](RUNTIME_M2_COLLISION_DESIGN.md#what-crosses-the-network)
during any comparison. The host can own all joints without streaming
every physical event. Clients need relevant identity, death, cuts,
confirmed changes and a current pose when joining or correcting.
Never send collision vertices, contact points or per-finger animation
for this rig. The existing nearby pose can still cost 224 bytes before
framing. A smaller hand collider saves no network bytes by itself.

## Why keep the joints?

| Physical design | Bodies / joints | What it would require |
|---|---|---|
| One whole-body obstacle | 1 / 0 | Give up independent limb support, a natural fall around obstructions and partial wakes. |
| Hands fixed to forearms, feet fixed to shins | 11 / 10 | Give up both ankle and wrist motion. The [body friction setting](https://docs.godotengine.org/en/stable/classes/class_physicalbone3d.html#class-physicalbone3d-property-friction) would also couple the sole to the shin. |
| Only hands fixed to forearms | 13 / 12 | Give up wrist motion, change self collision at the elbow and split a rigid body to emit a hand. |
| Independent hands and feet, paired finger surfaces | 15 / 14 | Keep articulation and cut boundaries. Decide whether the newly filled finger gaps are acceptable. |

This comparison rules out reducing joint count **under the retained
interactions**. It does not claim that every game needs 15 bodies.
The three smaller trees are design alternatives, with no new engine
trial proposed.

There are three distinct decisions here. Living movement needs a capsule.
A hit or cut needs an anatomical identity. A fallen limb that can change
support, impulse or clearance needs a physical representation. One rigid
copy already [misses an endpoint by at least 312.5 mm](RUNTIME_M2_COLLISION_DESIGN.md#what-the-existing-poses-prove).
The [single-piece-per-body trial](RUNTIME_M2_BOUNDED_COLLISION.md)
also changed targets, saves and encounter damage from 52.8 to 63.0.

For each joint, take the input vertex on each side farthest from its
anchor at handoff. Track the distance between those two material points
through subsequent fresh solves. Locking the child to its parent at
handoff would preserve the original distance. If the distance changes
by `d`, at least one endpoint must miss by `d/2` under **any** later
rigid placement of that pair. The table shows the largest witnessed
lower bound per joint family, rounded down, from two matching original
M controls. Each case uses its own initial pose. Frame offsets start
at zero and held frames supply no new solve.

| Locked child | Case | Frame offset | Error ≥ mm |
| --- | --- | --- | --- |
| Spine2 | Live | 15 | 39.44 |
| Head | Live | 39 | 36.00 |
| LeftArm | Live | 41 | 106.95 |
| LeftForeArm | Reload | 11 | 49.10 |
| LeftHand | Live | 34 | 35.24 |
| LeftUpLeg | Live | 14 | 89.05 |
| LeftLeg | Live | 11 | 170.34 |
| LeftFoot | Live | 11 | 80.82 |

This tests locking authored features together. It does not predict
a new trajectory, set a perceptual tolerance or measure joint separation.
It explains why retaining articulation matters even for parts without
a separate damage rule. Feet also need the sole material. Fusing
wrists into forearms changes which parts become collision neighbors.

### Eight-actor cross-check

The unchanged Steam ground pile covered 1,082 steps and 8,656 actor
samples. Both hands used all sixteen features against the floor or
another actor. Hands delivered 246,662 floor, 49,525 other-actor and
158,469 self points. In **1,067 hand observations** the hand touched
the slab while its forearm did not. There were 278 hand-side contact
deliveries against the same arm's upper member. Simply fusing the
wrist and retaining direct-neighbor exclusions would filter that pair.
These are directed reports, including repeated resting contacts. A
report confirms contact, which by itself cannot establish load. Two
reports may describe the same impact.

| Original Steam recording | Complete steps | Wrist error ≥ mm | Ankle error ≥ mm |
| --- | --- | --- | --- |
| Ground `20261220T090321085203Z` | 1,082 | 50.74 at slot 5, step 162 | 92.16 at slot 1, step 14 |
| Drop `20261220T090045964438Z` | 53 | 96.12 at slot 1, step 23 | 108.53 at slot 4, step 49 |

Use the same vertex calculation on the `geometry/<slot>` and
`solve/<slot>` rows in the local `resident-physical-record-<ID>`
archives. Both extrema in each row are on the right. Count a point
once on the reporting hand, treating peer −1 as slab and comparing
the peer slot with the reporting slot for other bodies. Exclude the
partial drop step 53. Its original knee reached **93.709 mm**,
already outside the safety limit. No hand change is presumed to fix it.

## What changes between fingers?

The new grouped hull contains both old point sets and preserves their
outermost projection along every direction before cooking. It may add
solid material between the two pieces. A physical contact against two
different child shapes may also become a contact against one shape.
A single palm box would additionally fill the grip. Grouping by bend
level avoids deliberately spanning that curl. Clearance is unproven.

| Case | External | Self | Shared keys | Bridge witness | Axis | Reach interval mm |
| --- | --- | --- | --- | --- | --- | --- |
| Live | 763 | 187 | 74 | RightHand Ring3+Pinky3 | 1,1,-1 | 12.128–22.807 |
| Reload | 284 | 126 | 5 | RightHand Ring3+Pinky3 | 1,1,-1 | 12.127–22.807 |
| Dual A | 0 | 0 | 0 | RightHand Ring3+Pinky3 | 1,1,-1 | 12.127–22.809 |
| Dual B | 0 | 0 | 0 | RightHand Ring3+Pinky3 | 1,1,-1 | 12.128–22.809 |
| Hand removed | 0 | 0 | 0 | RightHand Ring3+Pinky3 | 1,1,-1 | 12.127–22.570 |
| Replacement | 0 | 0 | 0 | RightHand Ring3+Pinky3 | 1,1,-1 | 12.127–22.809 |

The same [six archived cases](RUNTIME_M2_BOUNDED_COLLISION.md#reproduction-and-retained-evidence)
gave 90 fresh solves in each original control. Count one control.
External and self columns count original hand reports. Shared keys
count frame, hand, proposed slot, peer token and opposing shape
combinations that map more than one original local shape into one slot.
They flag **79 ambiguous keys**. They predict no exact reduction in
delivered points.

To witness an added point, take the two input vertices farthest along
one local axis and average them. The midpoint belongs to the new hull.
For each original convex piece a positive projection gap on a unit axis
bounds distance from below. Take the strongest such bound per piece,
then the minimum across all sixteen. Try 26 directions for the endpoints
and 98 for proof. The table reports a conservative lower bound in the
hand frame. To get an upper bound, let A and B be the two input
hulls. Bound the directed distance from A to B by the maximum over A's
vertices of the distance to the closest vertex of B. Call that bound
u and the reverse v. At fraction t along any segment from A to B the
nearest original hull is at most min(t·v, (1−t)·u) away. Its maximum
is at most u·v/(u+v). Take zero if u+v is zero.
Take the largest bound across the pairs. These intervals describe
input solids only. They predict no rung clearance or impulse.

## Decision and stopping conditions

**Keep the current rig in the game.** Exact compatibility already
fails for the grouped hand. There is no reason to spend a live trial
trying to establish exact equality. For a future gameplay revision
I recommend treating each neighboring pair as a shared contact surface
while preserving the independently bending wrist and the grip channel.
Only this interaction change is proposed. Finger motion may stay local
only while it cannot change the confirmed hit surface, support cue or
silhouette of contact.

| Gate | Evidence before passing | Stop |
|---|---|---|
| 1. Gameplay scope | Approve a distinct world definition and recovery plan. Freeze the exact slot map, signed geometric differences, timing, allowed mechanical outcomes and visual reference per case before implementation. | No approval or incomplete reference keeps the 45-piece rig. |
| 2. First use and grip | Use unchanged stock controls twice. Check the original plus neighboring release ticks at the [real rung](RUNTIME_M2_PHYSICAL_CONTACT.md#geometry-and-stability), the slope, rubble, ledge, a closing door, direct hits, a cut and the first loaded solve. Inspect the same frames in both views. | Stop on a filled channel, new snag, changed target, missing cue, blocked action or nonrepeatable pose. |
| 3. Physical and downstream behavior | Require all [contact cases](RUNTIME_M2_PHYSICAL_CONTACT.md#required-cases), both piles and the single-head test. Check all 121,184 raw gaps per full pile, sleep by 722 observations, 240 push and 120 withdrawal steps, every pelvis drop >60 mm and active subsets rejoining. Check every load, support, wake, branch, selection and save. | Stop on any joint gap ≥80 mm, failed sleep, tunnelling, new clipping, lost report or unapproved change. Preserve the first violation. |
| 4. Whole step | Only after safety, compare unchanged, proposed, proposed, unchanged in Quiet Mode on the same fixtures. Charge all initial, downstream, worker, engine and scene work. Measure wall and CPU time, counts, allocations, peak memory and applicable GPU work. | No gain if costs overlap noise or required work changed. No tuning loop or combined construction and registration trial. |

For the proposed exception the **only** added solid in the uncooked
hand geometry is the exact convex bridge between each named pair at transfer. Inward
loss is 0 mm. The outer support projection change is 0 mm in every
direction. Added material is allowed only inside the specified bridge.
There is no allowance for translating or rotating the source features
(0 mm and 0°). Re-evaluate the exact recipe after any cut, on restore
and on every relevant shape revision. The measured intervals above
are evidence, never runtime tolerances. Validate the final shape after
Jolt cooks it. The old contact contract still
allows **zero** change. Any permission to change physical trajectories,
joint angles or contacted features in a new revision needs its own
signed limits and reference window. The [exception procedure](RUNTIME_M2_PHYSICAL_CONTACT.md#appearance-and-exceptions)
is still open.

Use the same gameplay query definition for all physics comparisons.
Require 194 hits, 346 misses and six corpse selections in the fixed
query set, the same winning body and damage timeline, and 52.8 final
damage in the full encounter. Guard activation order, stable supports,
first changed contact and affected readers even if totals agree.
Retain fewer than `min(180 × pieces, 960)` points per member,
fewer than 960 per rig and the existing 108,824-byte packet limit.

**No 3 ms forecast.** In the [unchanged survey](RUNTIME_M2_WORKLOAD.md#results-from-the-unchanged-actor-build)
sixteen living actors alone missed on 194 and 199 of 288 steps. The
[earlier paired deaths](RUNTIME_M2_FIRST_COSTS.md) still leave 5.189
and 4.040 ms if every measured hull construction interval is credited
for free. These observations prevent a timing claim from a piece count.
The complete solution still needs living turns, cold admission,
12 wakes alongside two arrivals, two departures and two deaths,
support edits, tick 2360 and catch-up. Require every step ≤3 ms and
aggregate preparation ≤750 µs per draw across the retained workloads.
Keep the [last attempt](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
closed until the whole design is covered.

## Offline verification

Run the [design checks](../tools/check_fallen_rig.py) from TerraForest.
The first two commands need only the R4 source, the design and the
checks. They verify the named anatomy and effective masses, including
the hand and foot overrides in the controller. The third uses the
existing M pair in the local `resident-bounded-owner-20261217` archive.
The last also needs the local pile reader `analyze_resident_ankle.py`,
the original checks and the two Steam recordings listed above. The
reader and run records are preserved with the local
`resident-island-20261220` archive. No command starts Godot.

```powershell
py -3.15 -B tools/test_check_fallen_rig.py
py -3.15 -B tools/check_fallen_rig.py --check
py -3.15 -B tools/check_fallen_rig.py --retained --check
py -3.15 -B tools/check_fallen_rig.py --retained --piles --check
```

All 8,192 subsets of the thirteen cuttable edges split into one
attached component and one component per cut. They yield 512 unique
attached masks. This is a topology check, independent of which action
sequences are reachable. It does not validate game physics or authorize
a new shape rule.

Original project analysis and documentation are CC0-1.0. The offline
tools are original 0BSD code. Codex assisted with the design and
verification from project sources, retained captures and the linked
Godot API references. No third-party code or assets were added.
