<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Who owns collision

17 December 2026 · [Implementation plan](RUNTIME_IMPLEMENTATION_PLAN.md#collision-ownership)
· [Measured trial](RUNTIME_M2_BOUNDED_COLLISION.md) · [Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap)

**Design decision.** The offline world or multiplayer host decides every
physical outcome another system can observe. Clients may predict their own
movement and draw effects. They have no authority over hits, contact,
support, loot or saves. A listen server obeys the same boundary between its
world and its local view. A dedicated server needs no camera.

**Replacement.** Give movement, anatomical queries and physical contact
different representations of one actor. Share one gameplay pose and one
ordered world step. Keep collision assets independent of visual assets.
A client can show a distant impostor while the host still resolves a hit
to a particular hand. The host can simulate that hand without streaming it
every tick.

**Status.** The [first query gate](RUNTIME_M2_HITS.md) passed for
the disabled local reader. [Physical contact requirements](RUNTIME_M2_PHYSICAL_CONTACT.md)
are defined. A rigid piece per driver cannot match the original pose
envelopes. No new construction or registration path has qualified.
Ordinary play is unchanged. M is the local reference with
shared model preparation and original physics. The [rest shapes](RUNTIME_M2_RIG_COSTS.md)
and [fifteen primitives](RUNTIME_M2_BOUNDED_COLLISION.md) failed equivalence.
Neither is the new default. M2 remains blocked, with one of two attempts
used and zero routes qualified.

[Interaction matrix](#decision-rule) · [Data and algorithms](#replacement-architecture)
· [State transitions](#publication-recovery-and-release) · [Networking](#what-crosses-the-network)
· [Evidence](#what-the-existing-poses-prove) · [Exit gates](#implementation-order-inside-m2)

## Decision rule

Trace a proposed cosmetic effect to its last reader. If removing it can
change a movement result, action, query, permission, persistent record,
AI decision, other body or future simulation input, the world owns that
part. Test by removing **all** views. The same commands and gameplay
revision must still yield the same decisions. Relevance for a peer only
determines what that peer receives.

| Interaction | Authoritative world | Local client or view |
|---|---|---|
| Walking, sprint, jump, crouch, crawl, ladder and sleep clearance | One motor per actor. Check standing room, floor, slope, sweeps, slides, support and moving obstacles. Preserve route invalidation, attack reach and ordered turns. | Predict only the controlled player against a matching collision revision. Interpolate others. Camera spring, bob and foot placement are visual. |
| Zombie attacks, doors and player melee | Resolve input at the action marker. Recheck target identity, facing, reach, missing parts, animated mouth or hand contact and solid occlusion. Preserve the authorized breakable-door rules. | Start the swing and show a provisional aim hint. Show hit, stagger and reward after host confirmation. A visual hand cannot deal damage. |
| Firearms, projectiles, explosions and edits | Own ammo and reload commits, gravity, swept paths, first legal surface, severing, impulse, damage, XP, destruction and support changes. Preserve existing per-weapon rules. | Recoil animation, muzzle flash, tracer, impact particles and camera shake. Gameplay recoil or spread uses host inputs. Reconcile previews on rejection. |
| Death, bodies, detached limbs and piles | Own the death pose, membership, physical blocking, joints, impulses, body-to-body contacts, settling, support loss, wake and cleanup. An actual detached part still collides. | Draw the fall, interpolate confirmed poses and add secondary jiggle, cloth or purely decorative fragments. These never enter the gameplay space. |
| Stepping on a body | Distinguish active from verified resting. Keep the 0.30 m ordinary limit and the 0.55 m resting-body exception with head, forward and landing checks. Preserve player loads and impacts. No limb carries a player as a platform. | Smooth only the displayed step. Local feet or settled-looking limbs grant no support. |
| Door swing, vehicle, placement, spawn and location reset | Check the relevant swept occupancy and exclusions, including foreign or dormant records where required. Preserve actual pair masks, seat permissions, chassis contacts and obstruction. | Preview a placement or door, interpolate wheels, suspension and damage art. A preview never frees an occupied volume. |
| Corpse search, pickups and inventory | Validate eye, range, line of sight, owner, permission and revision at use. Own physical pickup motion, private contents, transfer, persistence and retirement. | Highlight, prompt and display an authorized inventory. A distant model or local corpse pose cannot grant access. |
| Perception and feedback | Own gameplay noise, provocation, awareness, reactions that move hit regions and action timing. | Mix sound, screen effects and decals. A cosmetic impulse cannot wake a body or alert an actor. |
| LODs, impostors, attachments and shadows | Select one gameplay definition and revision. A different hit surface, clearance or contact rule is a gameplay change. | Select detail independently for characters, cars and weapons. Match missing parts, silhouette, muzzle and interaction cues. No permission follows from visibility. |

**Two boundary cases.** A sleeve can sway through a railing if it is only
art. A severed arm that stops the swing of a door stays physical. A
client can draw a spark before confirmation, but cannot spend a cartridge,
break a barrel or turn that spark into a confirmed hit.

The rules follow the [navigation and interaction standard](NAVIGATION_STANDARD.md),
[corpse walk-over and stability checks](../issues/zombie-ragdoll-stability/README.md),
[door contract](DOOR_CONTENT.md), [combat path](COMBAT_DESTRUCTION.md#runtime-ownership),
[item rules](ITEM_DROP_STANDARD.md) and [session ownership](GAME_SESSION_MILESTONE.md#session-movement-and-publication-contract).
They allocate responsibility. They add no new damage, blocking or traversal
permissions.

## Replacement architecture

```text
World clock → accepted commands → one ordered resident turn
                                    │
              ┌─────────────────────┼──────────────────────┐
              ▼                     ▼                      ▼
       Movement capsule       Posed hit surface      Contact bodies
       travel / clearance     ray / attack / cut     impact / support
              └─────────────────────┼──────────────────────┘
                                    ▼
                     World completes the physics tick
                       │             │              │
                   local save    peer selection    local view
                                      │
                                remote view
```

Arrows show data ownership. Queries read the current authorized phase,
including earlier effects in the same tick. They never wait for the next
render or network publication. Only the motor integrates a living actor.
Only the physics solver integrates its released physical members. A hit
surface has no mass and performs no movement.

### Native data and ownership

Extend the existing [world step](RUNTIME_IMPLEMENTATION_PLAN.md#world-step),
[anatomy](../addons/world_runtime/native/zombie_anatomy.cpp) and
[controller](../addons/characters/runtime/zombie.gd). Use one native writer
and packed, bounded records. Keep Godot scene and physics calls on the
world thread. Retain the current domain stores, route core, physics
settings and 60 Hz base, 30 Hz authority and 120 Hz vehicle obligations.
No second entity registry, solver, engine fork or network clock.

| Lifetime | Contents and first reader | Invalidation |
|---|---|---|
| Gameplay definition | Versioned parent order, rest and inverse binds, gameplay tracks, actions, original skin weights, morph rules, triangle indices, part membership, collision features, joints, masses and exclusions. Validate once before the first admission. | Change the definition revision on any gameplay edit. Reject missing drivers, invalid transforms or incompatible content before opening that revision. |
| Generation | World epoch, persistent actor key, spawn generation, definition revision, life state, posture, movement, action cursor, damage, missing mask and body ownership. Map the resident to its corpse and loot IDs explicitly. | Revoke on retirement or reset. Keep outstanding readers and old generations accounted until disposal. Reused slots never identify a lifetime. |
| Gameplay pose | The original R4 59-joint inputs, morph values and actor frame at an ordered turn. Stamp with generation, tick, sequence within tick and pose revision. | Advance on any root, action, morph, injury, member or physical transform change, even twice in a tick. A camera never advances this revision. |
| Completed solve | Member transforms, velocities, sleep flags, complete ordered contacts, support references and solver generation. Immediate impacts are handled during integration. | A topology or coverage change revokes dependent reads. Keep only the preceding valid solve for support, with the existing held-state rules. |
| Presentation | Last two committed states, ordered events and optional pose corrections. Select a compatible mesh or impostor per observer. | Drop on epoch, generation or view replacement. Reset interpolation on discontinuity. A missing view has no gameplay consequence. |

### 1. Movement and candidate selection

Keep the existing feet-origin controller, standing capsule (0.24 m radius,
1.74 m height), crawl transition, sleeper and traversal profiles. Use
[ActorRoute and its live guards](NAVIGATION_STANDARD.md#profiles-and-geometry).
Keep the host's ordered resident list, route grants, perception, cumulative
damage and same-tick changes visible to subsequent turns. Move typed
turn inputs and reusable scratch to the native owner. Preserve the final
due callback of a departing actor. A missing collision region blocks
dependent motion as unavailable.

Keep a separate filter for each use. A standing actor's movement mask
includes solid layers and its actor family. The intact corpse's collision
mask includes world, player, vehicle and other ragdoll layers. A detached
part additionally checks the living character layer. A door checks its
own swing volume. Never make one universal blocking mask from the union.
For example, the [player motor](../addons/player_runtime/native/movement.cpp)
checks resting status before granting extra step height. The
[door owner](../addons/structures/native/hinged_doors.cpp) checks
occupancy regardless of that status.

At the current population, scan the existing ordered, bounded actor set
for ray candidates. Include dying and active corpses exactly once even
when both lists contain the same actor. Select by conservative world
bounds. A bound can reject a candidate only if it includes every eligible
surface for that pose. Unknown bounds mean test the surface. Keep existing
physics broad phase for the solver. Do not introduce a spatial service
solely for sixteen actors.

### 2. Hit geometry independent of rendering

Extract pose evaluation and anatomical queries from scene visibility.
Read explicit gameplay membership, health, eligibility and suspension.
The [original picker](../addons/world_runtime/native/zombie_anatomy.cpp)
consults mesh visibility and live blend values. The [two-view
demonstration](RUNTIME_M2_PRESENTATION.md) kept the source resident.
The [comparison](RUNTIME_M2_HITS.md#what-owns-a-hit) reproduced the
original hidden-view failure. The new reader restored every tested hit
and can advance the query pose after all draws are removed. Admission
and physical construction still require the R4 scene.

Keep all fourteen damage regions and the reference skin, morph, weighting
and triangle order. Compile per-region triangle ranges and conservative
bounds from gameplay inputs. On a query, transform only candidate regions
and reuse an evaluated region within its exact pose revision. A cache
miss performs the exact evaluation immediately. A world edit, different
origin or exclusion can change the ray even if a cached vertex stays valid.
Retain existing tie rules, part order and hit normals. Direct evaluation
is the oracle. Never substitute a movement capsule or mechanics hull for
the winning damage surface.

For a conservative broad phase, precompute each region's bind-space
axis-aligned bounds per contributing bone, expanded for allowed morphs.
At query time transform each box and enclose their union. This contains
weighted positions when the weights form a convex combination. Include
the mesh-transform fallback for vertices with no weights and the
reference picker margin. Expand for proven numerical error. If weight
sums, morph ranges or rounding are unproven, skip rejection for that
region. Keep the original arithmetic for the final triangle test.

* [World picking](../addons/characters/runtime/zombie_world.gd) shortens
  the query at intervening solids after excluding the tested bodies.
  [Melee](../addons/player_runtime/world_attack.gd) also handles a physical
  hit belonging to that same actor. [Ballistics](../addons/player_runtime/combat_world.gd)
  compares the anatomical and scene hits on the actual travelled segment.
  Preserve these filters independently, including the squared-distance
  allowance. Unavailable projectile coverage terminates that projectile.
* An attacking zombie checks the current action's actual contact region,
  target shapes, 0.055 m swept allowance and obstruction from the body
  side of the stroke. Limb loss can cancel a strike, change locomotion
  or end a climb immediately.
* [Solo loot](../addons/player_runtime/corpse_loot.gd) uses the anatomical
  pick over 3 m. [Shared loot](../addons/addon_coop_gameplay/container_session.gd)
  rechecks the host eye, nearest eligible torso point within 3 m,
  0.45 m aim allowance and 0.04 m end tolerance against blockers.
  Keep both policies distinct. Public pose messages carry no contents.

### 3. Contact mechanics

**Compatibility path.** Preserve M's activation order, exact pose-fitted
geometry and registration as the control for separating readers. Earlier
experiments changed the trajectory even with identical active geometry
after a different registration history. A matching first packet alone
cannot certify the replacement.

The [fallen character design](RUNTIME_M2_FALLEN_RIG.md) keeps the
actual pose and registration history. It changes only how neighboring
finger segments form physical pieces. The [stock trial](RUNTIME_M2_FALLEN_TRIAL.md)
failed the drop and changed grip. Close that variant. Keep the
combined geometry and registration trial on hold.

**Proposed new contact definition, subject to gameplay approval.**
Compile immutable convex pieces in anatomical driver frames at content
preparation. Keep the fifteen mass-bearing members, fourteen joints,
thirteen non-hand features and sixteen ordered palm and finger features
per hand. Each piece declares an owner member, a driving joint, a rigid
local frame, margin and stable shape index. The hand owns its features.
Finger joints position those features at transfer without creating any
finger rigid bodies. Preserve the grip opening around a ladder rung.
Do not collapse a hand to a box.

Prepare one shared shape resource per feature before accepting this
definition. Keep the movement body and query data for living actors.
In the proposed revision reserve native storage and activation capacity
at admission. Register physical members only at the deferred transfer
or saved publication boundary. This changes dormant registration and
must pass the separation tests below. Do not rely on a ready spare, a
worker completing in time, an earlier death pose or a sleeping clone.

For feature `f` of member `b`, freeze the actual driving joint at handoff.
Use a rigid frame in metres after resolving definition scale.

```text
body_from_feature[f] =
    inverse(world_from_body[b]) * world_from_driver[f] * driver_from_feature[f]
```

Bind the immutable shape at that local transform. It then moves with the
member. Group order, margins, mass, inertia policy, joint frames, collision
exceptions and impulse order are versioned. Charge all real engine
allocation, shape attachment, registration, constraint and first-solve
costs. The design removes event-time skin-to-hull cooking from this
backend. It does not assume registration is free.

This differs from both fixing the hand at its rest pose and replacing
it with a single primitive. It still changes the physical envelope.
Even the hip point set changes diameter across the [recorded poses](#what-the-existing-poses-prove).
No rigid placement of one fixed piece can reproduce all those inputs.
Keep the original skinned query surface for hit selection and measure
its separation from the physical and displayed surfaces on every test.
Treat this candidate as a different gameplay definition.

### Same-tick example

A shot cuts off the left hand of a living attacker. The world immediately
invalidates attacks that need that hand. It creates a separate physical
chain at the cut pose, with its own lifetime, impulse and exclusions.
If a second shot kills the same actor before transfer, the remaining
fourteen members become the corpse. The hand cannot join it again.
The door owner tests both at its normal occupancy phase. A nearby player
sees the cut and may request loot. A distant observer can see the same
death on an impostor. Neither view creates an extra body, decides the
door result or owns the inventory.

## Publication, recovery and release

| Boundary | Required work | Failure rule |
|---|---|---|
| Before admission | Load and validate the definition once. Reserve generation, scratch, membership, contact storage and credits for its legal transitions. Check the union of all players, occupied volumes and readiness. | Reject unsupported definitions before play. Never admit an actor that cannot complete a legal death. Leave an unaccepted saved request in its store. |
| Living turn | Resolve commands and queries at the original ordinal. Advance behavior, motor and gameplay pose once. Publish movement and damage to the next authorized reader. | Reject stale entity, wrong epoch, impossible action or unavailable coverage. Never substitute a visual pose. |
| Fatal hit | Mark death immediately. Cancel incompatible actions and capsule authority. Assign the corpse identity once. Pin pose, membership, velocity and impulse. Later hits see the correct dying state. | Revalidate at the deferred boundary. A sever before delivery removes its whole branch. Reconcile or withdraw superseded work without a duplicate death or impulse. |
| Transfer and first solve | Bind surviving shapes in order. Install every body transform before constraints. Apply velocity and impulse once. Keep the first engine solve, contact receipt and required reader in the same measured step. | Never spend a second tick finishing a partly visible body. A missed first reader or depleted admitted reservation fails the design. |
| Contact and rest | Use current integration inputs for immediate impacts. Retain all ordered contacts with multiplicity and self links. Review the preceding valid solve for support. Leave resting members registered and queryable with their joints intact. | Reject an incomplete, saturated, generation-mismatched or ambiguous record. Withhold rest certification. A gentle top load is distinct from an impact. |
| Support change | On impact, movement or loss of support, revalidate the connected group and wake affected members before their due interaction. Recheck terrain via fresh coverage and queries. | Never look up expired contact handles. Invalidate old and new bounds on edit, hinge motion, vehicle movement, removal or a gap in publication. |
| Suspension | Freeze unavailable members and detached groups with their velocities and registration intact. Retain the old record at the old tick. Resume surviving members once and wait for a fresh solve. | Repeated availability changes are idempotent. No fresh-support claim from a frozen packet. A guest menu cannot pause a host. |
| Restore | Bind the saved identity hidden. Rebuild the recorded pose before binding contacts. Keep the [eligible-tick calendar](RUNTIME_M2_AUTHORITY.md#what-the-simulation-owns), including 73 grants intact and the existing damaged-body appointments. Publish collision, selection and loot atomically. | Hold early work. Do not advance grants during unavailability. Recheck store, ownership, range, geometry and world on every grant. Cancel a late or stale lease and preserve the original record. |
| Retire | Synchronize persistence, preserve open loot, invalidate commands and peer state, close the final reader, then release engine objects and generation. Charge cancellation, deferred deletion and drain. | A stale completion cannot bind a new occupant. Location reset must still reject foreign live and dormant occupancy. |

Keep the [support reducer](RUNTIME_M2_AUTHORITY.md#what-the-simulation-owns)
and the [contact storage limits](RUNTIME_M2_WORKLOAD.md#actor-complexity-at-1).
Use the lowest qualifying point, then bone index, exact contact words
and terrain key. Capacity is strictly below 960 points per rig and
`min(180 × local shape count, 960)` per member. These limits detect
truncation. They do not predict solver time. A live invariant failure
stops the trial, with no silent promotion, dropped contacts or smaller
population. Select the compatible backend at world open, never in the
middle of a fall.

### Persistent identity

The [native corpse store](../addons/player_runtime/native/corpses.hpp)
keeps the ID, resident and anchor association, position, yaw, missing
mask and optional 180-float member pose, together with the existing
inventory owner. Keep its format and [location patches](../addons/player_runtime/native/corpse_patch.cpp)
unchanged on M. The current record cannot reproduce arbitrary frozen
finger frames or guarantee a bit-identical continuation of motion.

A world using the proposed definition needs a versioned save contract.
Store the definition ID and hash, member mapping, frozen local driver
transforms and any additional gameplay-pose inputs needed to reconstruct
the queried surface. Store member pose, velocities and sleep state when
required for resuming motion. Record the ordered event cursor so an
already applied impulse cannot replay. Validate finite values, topology,
revisions, counts and ownership before mutating the store. A save request
during transfer pins the consistent commit boundary. Commit each death
once, with one inventory and one physical owner.

Capture a single immutable world revision across population, loot,
inventory and patches. Rebuild derived contacts after loading. Retain
the existing reader for old worlds. Never invent missing fields from
the current skin or silently recook old saves under a new definition.
Use a separately reviewed migration on a disposable fixture before
allowing a conversion. No disk change is part of this design decision.

## What crosses the network

Authority and replication answer different questions. Only a client
within the relevant interest set needs the result of an interaction.
The host still owes every due interaction, including one initiated by a
second player outside the first player's view.

[Today](RUNTIME_DECISIONS.md#network-boundary-for-characters) a living
actor uses 69 bytes in a periodic set with no limb array. A nearby
corpse can cause a whole 224-byte pose to be resent when any member
changes. [The sender](../addons/addon_game_session/session_creatures.gd)
currently limits this to three new or changed poses per opportunity
within 48 m and twelve visible bodies per peer. The [scheduler](../addons/addon_game_session/world_activity.gd)
scales the interval with peer count. The byte counts exclude framing,
retries and delivery latency.

| Proposed message | Contents and trigger | Delivery |
|---|---|---|
| Player command | Input sequence, allowed intent, aim and action. The host resolves current eye, tool, readiness, target, contact and consumption. | Use existing input and command lanes. Reject stale, duplicate or illegal operations. |
| Actor baseline and changes | Stable key, generation, definition, root, heading, movement, stance, action and phase, start tick and missing mask. Recipients advance repeated animation locally. | Baseline on interest or resync. Send changed motion with sequence and acknowledgement. Retain an explicit freshness and removal contract. |
| Consequential event | Ordered death with resident-to-corpse link, sever, attachment change, confirmed hit, obstruction change, rest, wake or removal. Include event sequence and effective tick. | Reliable and idempotent. Never coalesce away a transition needed by another event. Loot contents and private vitals use authorized private channels. |
| Body motion | Torso anchor and selected changed member transforms for visible correction. Start from an acknowledged pose. Prioritize a player interaction, then oldest outstanding change. | Replaceable, absolute corrections relative to a known reference. A missed intermediate packet must not move unchanged limbs to a different frame. |
| Body baseline | Complete visible pose on first close interest, late join, missing dependency or necessary final-pose correction. Include topology, generation and revision. | Recoverable and bounded. Previously accepted transport is distinct from application acknowledgement. Retransmit a missing baseline and invalidate obsolete ones. |

**Do not use a rigid copy with a few limb patches as the fall model.**
The [recorded motion](#what-the-existing-poses-prove) rules it out for
accurate contact. Start a local articulated animation from the confirmed
death pose cues, velocity, impulse and missing parts. A far view may use
only that event and the final state. A close view follows the torso and
can blend selected confirmed anchors into that animation. Apply the
authoritative search point immediately, independently of smoothing.

As a candidate for visual correction, keep the 224-byte pose layout for
a compatible baseline. A correction can use 12 bytes for the torso
point, two for the missing mask, two for the changed mask and 14 per
selected member using the existing quantization. Three selected members
give **58 payload bytes** before identity, sequence, baseline reference
and framing. This estimates message size only. Missing detail continues
to animate locally. Every correction carries absolute targets relative
to the included torso point and identifies the acknowledged generation
and baseline. It never depends on a missing intermediate correction.

A topology change or generation mismatch invalidates the old reference.
Reject stale updates and request the current baseline. A removal supersedes
all pending poses for that generation. Keep the newest pending replaceable
state per interested peer and body. If the required correction cannot
fit, send a relevant baseline under the peer budget. Do not silently drop
the interaction or resend a full array every tick. A settled unchanged
body has zero pose traffic after acknowledgement.

Near a moving body, predict movement only where the motor has matching
collision coverage. A display pose baseline alone cannot establish
that coverage. Where it is uncertain, keep sending input and use the
latest authoritative movement until a matching collision view permits
bounded replay. Never integrate a guest ragdoll into authoritative
movement. Keep physics corrections separate from visual smoothing.
A client may test decorative debris against a read-only copy of nearby
geometry. Give such effects no gameplay handle, collision layer in the
authoritative space, persistence or network ID.

The three-change example is a **design limit to test**. Repeated resync,
a stale hand near a weapon, missed collision deadlines or excess bytes
reject the protocol. Preserve the existing codec until M4 measures actual
bytes including headers and retries, age of state, replacements, client
application and visual errors over loss, reconnect and interest changes.

## What the existing poses prove

This is an offline reading of the two original M runs in the
[retained comparison](RUNTIME_M2_BOUNDED_COLLISION.md#reproduction-and-retained-evidence).
Both give the same observations. Count each result once. Six cases
contain 96 samples, including six held frames. On 90 fresh solves the
hands account for **1,047 of 2,054 external contact occurrences**.
Each hand used eleven different features. Feet supplied eight support
choices, the left hand supplied one and one review found no candidate.
A zero in this fixture grants no permission to delete a member.

| Member | External points | External shapes | Self points | Support choices |
|---|---|---|---|---|
| Head | 54 | 1 | 0 | 0 |
| Hips | 0 | 0 | 51 | 0 |
| LeftArm | 0 | 0 | 36 | 0 |
| LeftFoot | 247 | 1 | 91 | 6 |
| LeftForeArm | 36 | 1 | 56 | 0 |
| LeftHand | 515 | 11 | 226 | 1 |
| LeftLeg | 86 | 1 | 57 | 0 |
| LeftUpLeg | 54 | 1 | 363 | 0 |
| No selection | 0 | 0 | 0 | 1 |
| RightArm | 41 | 1 | 0 | 0 |
| RightFoot | 209 | 1 | 0 | 2 |
| RightForeArm | 66 | 1 | 3 | 0 |
| RightHand | 532 | 11 | 87 | 0 |
| RightLeg | 96 | 1 | 94 | 0 |
| RightUpLeg | 87 | 1 | 272 | 0 |
| Spine2 | 31 | 1 | 38 | 0 |

External means a contact outside that rig in this controlled room.
Self points retain the recorded occurrences, including both sides.
Counts establish participation. They do not measure impulse magnitude
or relative gameplay importance.

| Case | Fresh solves | Hip diameter mm | Offset | Witness pair | Error ≥ mm |
|---|---|---|---|---|---|
| Live | 45 | 556.974 | 28 | RightHand and LeftFoot | 312.5 |
| Reload | 9 | 534.292 | 11 | Spine2 and LeftHand | 36.0 |
| Dual A | 9 | 544.762 | 8 | Spine2 and LeftFoot | 108.8 |
| Dual B | 9 | 549.925 | 8 | Spine2 and LeftFoot | 107.1 |
| Hand removed | 9 | 549.868 | 8 | Spine2 and LeftFoot | 118.7 |
| Replacement | 9 | 540.073 | 8 | RightHand and RightFoot | 74.6 |

Hip diameter is the maximum distance between points in the original hip
collision input, before the solver. It varies even between live deaths.
The last column is a geometric lower bound on moving the first solved
pose as a single rigid object. For any two member centres the distance
between them cannot change under one rotation and translation. If the
observed distance changes by `d`, at least one endpoint must be wrong
by `d/2` or more. Maximize over all pairs and fresh samples in each case.
Offsets are zero-based within the case. Lower bounds round down.

At offset 28 the right hand and left foot force at least **312.5 mm**
of error at one endpoint. This rules out a rigid copy for precise
targeting. It says nothing about the error of articulated interpolation
or a particular network codec. The [measured gameplay differences](RUNTIME_M2_BOUNDED_COLLISION.md#gameplay-results)
are separate evidence. With twelve prior bodies the first living-state
difference was at 81 and damage first diverged at 226. The traces do
not establish which contact caused that outcome.

### Can three corrections reconstruct the fall?

Take the original live case at eight-sample intervals. Give a hypothetical
sender the exact start pose each time and a free rigid transform. Let it
move any three member centres perfectly, leaving twelve rigidly attached.
For each of the 455 possible choices, apply the same bound to the remaining
pairs and keep the **smallest** bound. This is deliberately favourable to
the sender. Sample offsets include held frames and are independent of
network tick rate.

| Start | End | Rigid ≥ mm | Rigid + three corrections ≥ mm |
|---|---|---|---|
| 0 | 8 | 122.6 | 43.0 |
| 8 | 16 | 139.3 | 106.7 |
| 16 | 24 | 102.9 | 39.2 |
| 24 | 32 | 66.9 | 49.5 |
| 32 | 40 | 72.8 | 53.3 |

Even the best choice at offsets 8–16 leaves at least 106.7 mm of error
at one uncorrected centre. This is a geometric result on body origins.
It does not measure rendered joints, client animation error or packets.
It explains why clients need articulated playback and why a sparse
correction cannot be trusted for gameplay.

Reproduce with the retained store from `TerraForest`. The first command
verifies the regression measurements. The second verifies the three tables
above. Both are offline.

```powershell
py -3 -B tools/analyze_resident_bounded.py --check
py -3 -B tools/analyze_resident_interactions.py --check
```

## Capacity, cost and stopping conditions

Count one world across all players. At sixteen living and twelve prior
corpses, two arrivals replace two departing generations while two
different residents die. The dying actors transfer in place.

| Demand | Accounting obligation |
|---|---|
| Identity | 16 + 12 + 2 outgoing = 30 distinct bindings during turnover. A conservative additional living request and saved request take the current 32 slots. Prove last-reader release before any further reuse. Pending and retiring work remain charged. |
| Contact | Fourteen intact bodies mean 210 members, 196 joints and 630 shape bindings. Two new deaths alone require 30 members, 28 joints and 90 feature placements before their first solve. Do not count a detached branch twice or lose its remaining lifetime. |
| Storage | At the reference 108,824-byte per-rig observation limit, fourteen intact rigs need up to 1,523,536 bytes for those records alone. Include engine objects, detached groups, private scratch and reader copies separately. |
| Larger legal strike | The two-death benchmark is no gameplay cap. The current explosion loop visits the resident roster. All sixteen dying at once with twelve prior bodies can mean 28 physical owners, 420 members, 392 joints and 1,260 bindings before retention. Reserve for legal outcomes or reject the definition. Do not drop victims. |
| Scheduling | Keep the 3,000 µs complete step and 750 µs aggregate preparation per draw. Charge all due work and both grants on a catch-up draw. Include setup, warm admission, release and the actual engine boundary. No FPS substitution. |

**Collision alone cannot close M2.** Even after the rejected P removed
hull cooking, the entry interval alone took 9.593–10.567 ms for cold
admission, 4.662–5.045 ms for a travel burst and 10.042–12.169 ms for
full return. Sixteen living actors alone missed 137 and 90 of 288
pursuit steps. The [retained 3,014 µs server and handoff interval](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
also exceeds the entire step. Do not project a pass by combining different
captures. Charge each observed wall interval once.

### Implementation order inside M2

| Gate | Finite deliverable | Reject or stop when |
|---|---|---|
| 1 · One authoritative query path · [Verified locally](RUNTIME_M2_HITS.md) | Run the numeric pose reader beside the current picker in a disabled fixture. Only the original applies damage. Hold M registration, solver and turn order fixed. Compare each ray, winning part, point, normal, blocked reason, action contact, loot and save. Replay hidden, swapped and absent views, missing limbs, ties, doors, cover, movement and two observers. | Any unexplained difference or missing positive hit. A hidden-view regression must be reproduced with identical inputs and resolved against the visible oracle. Stop after the comparison. |
| 2 · [Implemented separately, safety stop](RUNTIME_M2_CONTACT_IMPLEMENTATION.md) | Compare construction and registration independently, then together. Require exact feature geometry, registration history, clearance, contacts, first solves, wake, appearance and save behavior across the [required cases](RUNTIME_M2_PHYSICAL_CONTACT.md#required-cases). | No replacement qualified. The [articulated test](RUNTIME_M2_ARTICULATED_CONTACT.md) failed the drop and exact ground replay. Retain [stock Jolt](RUNTIME_IMPLEMENTATION_PLAN.md#stock-physics-boundary). Stop on any unapproved difference, missing case, clipped observation or joint separation ≥80 mm. Fixed driver shapes require a separate gameplay decision. |
| 3 · One integrated design | Use the [agreed workloads](RUNTIME_M2_WORKLOAD.md#work-the-architecture-must-support). Include the 302, 1,180 and 1,480-step cases, controls twice and paired candidate repeats, natural delivery, actual attack and larger blast, cancellation, depletion, host plus two guests, 30/60/120 Hz and the retained engine timelines. | At first divergence capture actor, field, query candidates, chosen member, contacts and input sequence. Preserve the 52.8 damage reference for the full encounter. Reject any unexplained difference, deadline miss, unpriced work or backlog. Preserve results and stop. |
| 4 · Qualification | Follow the unchanged [return gate](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt). Report per-step maximum, p95, p99, misses, CPU, applicable GPU, counts, allocations, peak memory, waits and downstream work on the same inputs. | No final attempt without a complete measured bound for all due work, including actor admission, scene completion and tick 2360. No implicit approval, normal activation or third round. |

For the mixed encounter, run an additional isolation check. Replay the
same living turns with distant physical groups whose swept bounds and
entire interaction graph are disjoint from the living group. Include
doors, target queries, AI noise, hazards and random streams in that
proof. A change to unrelated living state is a failure even if total
damage later matches. The old hashes locate the first changed turn.
They cannot supply this proof.

Record any proposed exception before measuring its implementation.
Under M require exact ordered contacts, first solves, timing of events
and snapshot bytes. Under a separately approved gameplay revision use
its own frozen golden cases, record every difference against M and demand
the same outcomes with all views removed. A new reference cannot relax
the time limits or excuse unrelated movement and damage changes.

No new dependency, asset admission, distribution permission or engine
change follows. Use original 0BSD code and CC0 documentation. Keep
the existing R4 source within its [recorded scope](LICENSE_INVENTORY.md)
and require intake review before packaging any new derived asset.
