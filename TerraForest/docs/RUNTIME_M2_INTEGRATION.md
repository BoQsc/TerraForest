<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 implementation and the 3 ms gap

17 December 2026 · [Implementation plan](RUNTIME_IMPLEMENTATION_PLAN.md) · [Five milestones](RUNTIME_MILESTONES.md) · [Evidence reader](../tools/analyze_m2_integration.py)

**M2 remains at one of two attempts.** The [world owner](RUNTIME_IMPLEMENTATION_PLAN.md#world-step)
is connected to the game's real controller and save path. It remains
local, disabled and unqualified. Neither route has passed.

**[M2.5 results](RUNTIME_M2_RECOVERY.md) follow the checks below.**
All 180 original M2.4 contact hashes were reproduced. Four of the nine
live differences involved a changed selection on the left foot. The
new ordered records agree across repeated runs. The [later M2.5
decision](RUNTIME_M2_AUTHORITY.md) establishes the first visible tick
and the actual support rule. Keep these earlier differences as migration
evidence. Complete cost still blocks adoption.

## Collision readiness in the game

**M2.4 is implemented locally. Its 3 ms condition failed.** The opt-in
[architecture](RUNTIME_IMPLEMENTATION_PLAN.md#m24-collision-readiness)
uses the real world host, controller, physical bodies, save system and
Jolt. Both controls use M2.3. Only B enables preparation. This is a
headless component check on Steam 4.7.2 and AC in Legion Quiet Mode.
There is no rendered-route result, GPU estimate or final attempt.

### What the owner now prepares

1. The host owns one recipe for the accepted anatomy revision. It reads
   the existing CPU geometry **before** the game's material pass substitutes
   draw meshes. It compiles 12,082 source vertices into 12,136 selected
   vertices including the overlapping torso and pelvis. It keeps first-seen
   hand segment order. Admission binds the actual skeleton, physical
   children, world space, generation, skin and current display resource
   identities. A source change cannot borrow the previous revision.
2. Keep the 15 registered bodies and original 14 joints in order. A seat
   holds a private set of 45 empty convex resources. Establish the initial
   collision-node properties while detached. The resident keeps its
   capsule during life. Replacing a view does no collision preparation.
3. At logical death pin the pose once. At the original deferred call,
   validate the entire rig, then use one transform and morph snapshot.
   Native jobs apply skin weights, select the exact streams and run the
   existing convex cloud rule. Only the owner writes the resource points.
   The world thread joins the group once and runs each shape query in
   sequence in a private, empty, inactive physics space. No worker reads
   a scene node or calls a physics API.
4. Install resources in authored order. Rebuild the hands with all
   32 palm and finger children. Retain the original simulator start,
   transform transfer, constraints, velocity and impulse. Only the
   gameplay bodies hold the final shapes. Release the ticket on use or
   at the canceled or retiring generation's disposal boundary. The owner
   counts every cold pose even when all preparation succeeds. There is
   no cache of future or previous deaths.

The private query uses the engine's
[shape intersection](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_physics_direct_space_state_3d.cpp#L504-L525)
and [per-shape build](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/shapes/jolt_shape_3d.cpp#L88-L109).
An empty intersection verifies neither a hit nor a timing bound. The
first implementation prepared the RIDs and still paid **10.722 ms**
on attachment. The debug engine can copy node properties on first
[assignment](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/3d/physics/collision_shape_3d.cpp#L173-L205),
[refresh the resource](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/resources/3d/shape_3d.cpp#L64-L90)
and [invalidate the hull](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/shapes/jolt_convex_polygon_shape_3d.cpp#L78-L86).
Doing that work before the build reduced attachment to **0.454 ms** in
the first staged run. That run spent 79.87 million pool cycles on first
use.

**Why the faster experiment is excluded.** Limiting the experimental
pool to three workers produced an 8.1203 ms first step and 35.58 million
pool cycles on `20261216T213256789219Z`. Both prototypes called physics
APIs from workers. Isolating a space does not establish support for this
under the [project's threading settings](https://docs.godotengine.org/en/4.7/tutorials/performance/thread_safe_apis.html#physics).
The retained game implementation checks the owner thread and uses
workers only for geometry. It limits each group to one quarter of
logical processors, clamped to one through three. No engine setting
changed. No third-party code was imported.

### Cost and correctness

These are the three matching-input receipts for this revision, in order.
The [reader](../tools/analyze_resident_collision.py) verifies the identities,
power samples, private desktops, process results, cold and fallback counts,
ordered outcomes and timing tables. A passing process means the observation
completed. Inspect the reported differences before interpreting performance.

* A1 `20261216T214206936414Z`
* A2 `20261216T214234472159Z`
* B `20261216T214246361262Z`

There were 7, 7 and 6 AC power samples in the three runs. All showed
Legion Quiet Mode. The shared input signature was
`c16021a523e9c6689ac6a4e739187429bb4836449b35e28b1d1d87f1eb2a3efe`.
The native build key was
`066b58fd49bfadab0b903ea74c0cc4684f92ed24c82399953fdb87eba39c9927`
and the fixture SHA-256 was
`d20aa606d6ba76a1f12d4e9b76faa46034aa1b4fcf058298703bae85cf104afa`.
The engine SHA-256 was
`12310c74bdda7dcd43f28e971f33047dcecadd436b68169d61ce41009006df38`.

<!-- resident-collision -->
| Work in ms | A1 | A2 | B |
|---|---:|---:|---:|
| Arena setup | 69.4925 | 63.2840 | 63.9535 |
| Admission of both actors | 20.5618 | 20.4369 | 22.8752 |
| First physical step | 13.9145 | 14.2442 | 10.2296 |
| Release | 1.5820 | 1.1858 | 1.4485 |
| All 161 live steps | 121.2896 | 122.3113 | 111.2755 |
| Natural restore sequence | 20.9774 | 21.4431 | 19.5563 |
| Arena teardown | 1.5743 | 2.2685 | 1.7394 |
| Two fresh deaths | 21.9083 | 28.2649 | 20.0842 |
| Changed rig | 9.9074 | 10.3431 | 11.9187 |
| Replacement at capacity | 15.5774 | 16.2328 | 14.6196 |

| Run | First main / pool M cycles | Live main / pool M cycles | Live main / pool CPU ms | Live net nodes / bytes / objects | Process / engine peak MiB |
|---|---:|---:|---:|---:|---:|
| A1 | 30.48 / 1.52 | 264.32 / 209.66 | 140.625 / 78.125 | 0 / 1,761,728 / 77 | 209.42 / 140.05 |
| A2 | 30.62 / 1.31 | 256.36 / 197.19 | 93.750 / 109.375 | 0 / 1,762,880 / 77 | 210.04 / 140.05 |
| B | 22.91 / 5.57 | 242.66 / 211.06 | 93.750 / 0.000 | 0 / 1,777,672 / 77 | 211.77 / 140.05 |

| Pair | Differing samples or fields |
|---|---|
| A1 / A2 | `restore_published` · `restore_pending` · `restore_contacts` 0–8 |
| A1 / B | `ordered_contacts` 134–142 · `restore_published` · `restore_pending` · `restore_contacts` 0–8 |
| A2 / B | `ordered_contacts` 134–142 · `restore_published` · `restore_pending` |
<!-- /resident-collision -->

Wall intervals run from the physics signal to the process signal at
60 Hz. Admission, first use and release are included in the live total.
Arena setup and teardown are separate. The final three timing rows each
cover the due step of a separate 12-step pressure case. Their admission
and due steps exceeded 3 ms in all three runs. A2 also missed on step
3 of the changed-rig case and at restore offset 70. All 36 pressure
steps remain in the receipts. Live misses were 0 and 112 in A1 and B,
and 0, 2 and 112 in A2. Timing includes worker waits. CPU counters
overlap and have coarse granularity. Even a zero reading can include
work, as the worker cycle count shows. The observed pool also runs
engine jobs. Net deltas are allocation proxies. Process and engine
peaks include setup and pressure. GPU and rendered behavior remain
unmeasured.

**Where 10.2296 ms went.** B spent 0.108 ms validating and sampling
transforms, 0.948 ms fitting skin and clouds, 0.096 ms setting points,
7.203 ms preparing hulls on the world thread and 0.437 ms installing
the shapes. The 0.943 ms join is inside the geometry interval. The
longest query was the 2,395-point head at **2.427 ms**. The full
controller transition took 9.508 ms including 0.668 ms of activation.
The rest of the step remains charged.

A1 and A2 spent 9.662 and 7.975 ms on installation and 13.179 and
13.439 ms in the controller. Moving construction earlier changes what
the installation timer contains. Evaluate the enclosing step. The two
controls differed by 0.3297 ms. B took 3.6849 ms less than the faster
control, with lower main cycles and higher pool cycles. **Admission
took 2.3134 ms longer than the slower control.** The changed-rig path
also took longer. One B run and mixed outcomes establish no repeatable
whole-game saving.

Admission included 0.884 ms of recipe preparation, 9.576 ms of rest
resource work and 0.344 ms binding both actors in B. It created 90
private resources and used 45, then released the other reservation.
Admission added 361 net objects and 2,808,410 bytes versus 271 and
2,701,738 in each control. First use added 31 net objects and 391,596
bytes versus 76 and 453,308. The owner performed 15 queries at rest
and 45 at death. The pressure fixture issued 105 queries including
rest. Geometry reached three concurrent jobs. All 45 body fits across
the three prepared deaths finished in three joined groups. No thread
violations, jobs or reservations remained at teardown.

* All three runs had identical pose inputs, 8,211 ordered points, 45
  shapes, margins, debug properties, joint frames and parameters, and
  the first solve. The original 40-instance view changes ran on both
  paths. All 160 live observations of actor state and physical pose,
  616 slides, the total of 1,258 contacts, death events and save bytes
  matched.
* B's ordered contact digests differ from **both** controls on ticks
  134–142 after wake. The two earlier controls `20261216T204552289618Z`
  and `20261216T204749362571Z` produced these two sequences. That shows
  existing variability. The digests cannot distinguish reordered records
  from changed contact values. There is no parity credit. The three
  save hashes and restored handoffs match the [M2.3 capture](#resident-lifecycle-in-the-game).
  Natural publication offsets were 75, 70 and 74. All 12 restored poses
  match. Restored contact digests differ on observations 0–8 against
  A1 and agree between A2 and B.
* Two other unseen poses each published on their original tick, with
  8,127 and 8,197 points. A hand removed between capture and delivery
  invalidated the reservation. The original fit delivered 14 bodies,
  29 shapes and 7,047 points. With two seats occupied, the owner
  withdrew one pending death and admitted a replacement before disposal.
  The replacement used the full reference path with 8,132 points.
  Both fallbacks, including their costs, were immediate. All pressure
  geometry, solved poses and ordered reports match. Seven admissions
  drained, with five deaths, four activations and one withdrawal.

**Streamed game check.** The protected check `20261216T214306800937Z`
started `demo/world.tscn` with a temporary world and admitted a single
resident on real terrain through `game.zombies.spawn_at`. Automatic
population was off for isolation. The real world owned this actor and
installed 45 shapes with 8,170 points, one join, zero fallbacks, zero
rejected threads and zero outstanding jobs. The inner preparation cost
14.296 ms, including 11.997 ms of shape queries and 0.813 ms of
installation. The 2,383-point head alone took **4.190 ms**. This pose
is a functional check without a paired wall-time claim. There were 44
passing assertions and zero failures. Three player pushes registered
18, 178 and 238 contacts. Settling, suspension, velocity preservation,
wake, constraint checks and return to rest passed. The temporary world
skipped saving.

**Checks outside the candidate.** The default path passed 33 residency
checks, 86 collision cloud checks and 36 reactivation assertions in
`20261216T214512090146Z`, `20261216T214522835338Z` and
`20261216T214534208882Z`. The geometry cache and bake checks also passed
30 and 19 assertions during the earlier diagnostic. Replaying two
retained schedules with the native lifecycle checks covered 876 slots
and 12 publications. It reproduced both known wake mismatches at
observation 21 in that separate fixture. None of these checks measures
the missing engine completion bound.

### Reproduction and decision

From `TerraForest/` with the [local files and receipts](DEVELOPMENT_RETENTION.md#collision-readiness-2026-12-16)
available, use the protected checks below. The third command reads the
recorded receipts and checks the tables without starting the game.
Omit `--check` to see every comparison and the direct costs.

```text
python -B tools/build_resident_world.py
python -B tools/run_resident_world_step.py collision
python -B tools/analyze_resident_collision.py 20261216T214206936414Z 20261216T214234472159Z 20261216T214246361262Z --check
python -B tools/run_godot_check.py zombie_ragdoll_reactivation --headless --timeout 180 --require "ZOMBIE_RAGDOLL_REACTIVATION failures=0" -- --lab-exclusive-runtime --lab-runtime-watch --forest --gameplay-construction --no-zombies --tf-world-residents --tf-collision-readiness
```

**Stop here.** Keep the local implementation disabled and uncommitted.
The activation step exceeds its budget by 7.2296 ms, admission by
19.8752 ms and the two-death step by 17.0842 ms. Subtracting the entire
7.203 ms hull interval leaves 3.0266 ms on this observed first step.
The 0.0266 ms excess is small relative to control variability. This
arithmetic gives no guaranteed lower bound or performance credit. The
streamed-world head query also exceeds 3 ms on its own.

Reopening M2.4 needs a design that addresses exact cold hulls, admission
and the rest of the first solve together. A wider pool, a warm pose hit
or later first contact cannot close the gap. Track wake and natural
delivery under M2.5 and engine completion under M2.6. Keep the
[final attempt](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
reserved.

## Resident lifecycle in the game

The protected Steam 4.7.2 check used a small flat scene in Quiet Mode on
AC. Both controls and one unscored development run used the same 387
source and library inputs. Two real residents pursue the same player.
The development run alone delegates their turns to the world, creates
40 replacement draw instances at tick 28, removes the view at 56 and
replaces it at 80. The original skeleton and source meshes stay resident.
This headless test cannot establish rendered appearance or GPU cost.

The host captures death at 112, suspends at 130, wakes at 133, captures
the save in memory and releases both identities at 160. It then cancels
one hidden restore by withdrawing support and offers the identical record
again. A new generation is required. Bodies must be absent from play while
pending. The test freezes the restored body, wakes it at relative sample
6 and checks 12 states through release.

* An initial live-only check matched movement and physical poses. Its
  controls differed on nine contact observations. Adding deferred joint
  setup to the save test changed the first solved pose at 112, contacts
  at 113 and the saved record. Keep the earlier setup saving isolated.
* Restoring original joint construction recovered all 160 live states
  against both controls, 616 slide reports, 1,258 physical contacts,
  exact save bytes, restored geometry and all 12 restored body poses.
  The world delivered 273 living and 46 physical turns before saving.
  Four registrations across the full sequence drained, including one
  canceled restore and one published replacement. No second death.
* Natural publication still differs. The two controls also differ on
  ordered contact reports for the restored body at samples 6–11.
  B matches the second control. Do not select one control as truth.

### Measured cost for the resident sequence

| Run | 161 live steps ms | Admission ms | First physical step ms | Live steps over 3 ms | Restore publication offset | Restore steps / total ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A1 | 115.9602 | 17.5189 | 13.8767 | 2 | 80 | 93 / 22.501 |
| A2 | 124.8163 | 19.8006 | 13.4612 | 3 | 84 | 97 / 22.890 |
| B | 130.1936 | 28.3991 | 12.9795 | 2 | 91 | 104 / 19.619 |

| Run | Main / worker M cycles | Main / worker CPU ms | Net objects / nodes / bytes | Peak process / engine MiB |
| --- | ---: | ---: | ---: | ---: |
| A1 | 254.916 / 226.838 | 109.375 / 343.750 | 77 / 0 / 1,697,824 | 200.70 / 139.18 |
| A2 | 274.754 / 229.668 | 93.750 / 46.875 | 77 / 0 / 1,696,672 | 201.12 / 139.18 |
| B | 267.054 / 220.622 | 93.750 / 125.000 | 77 / 0 / 1,764,088 | 201.16 / 139.18 |

Wall time runs from the fixture's physics signal handler through the
process signal. Admission includes both actors. First use includes the
entire interval, with the original synchronous collision fit and solver.
Main and worker counters and net allocation proxies cover the live
sequence. CPU readings have coarse granularity and overlap. Peaks include
restore. Restore lengths differ and its publication check inspects geometry.
The two tests of presentation and ordinary playback do different work.
No speedup is established. These are engineering checks on a fixture.

**Stop.** The first physical step exceeds 3 ms by 9.9795 ms. Initial
admission is also over budget. Restoration is still scheduled by elapsed
time, and the engine boundary gives no new bound at settlement 2360.
No rendered route, scored comparison, clock change or promotion.

The [offline lifecycle check](../tools/check_m2_world_step.py) uses the
[retained sources and receipts](DEVELOPMENT_RETENTION.md#resident-world-integration-2026-12-16).
From `TerraForest/`, with the `resident-world-restore-20261216` and
`m2-due-turn-20261216` archives and their capture receipts available, run

```text
python -B tools/check_m2_world_step.py
```

It verifies the pinned contract in memory using the compiler's syntax-only
mode. It writes no game binary and needs no prototype files in the checkout.
Expect 876 slots, 12 publications and nine body streams, including both
known differences at wake offset 21. This checks ordering and detection
of the differences. It gives no timing or engine completion result.

For the separate local prototype with its uncommitted sources, use

```text
python -B tools/build_resident_world.py
python -B tools/check_m2_world_step.py --local
python -B tools/run_resident_world_step.py verify
```

A process pass means the capture completed. The printed differences and
delivery offsets still govern parity.

With the development path off, the existing residency lifecycle (33
checks), collision cloud (86 checks) and ragdoll reactivation checks
passed on private desktops. The earlier trials below have different
workloads and remain separate.

## Deterministic work and exact reuse

Reopened by the maintainer after [the first integrated
calibration](#original-integrated-calibration) at `118a865a`. One protected
calibration ran on Steam 4.7.2 in Legion Quiet Mode on AC. The same 384
inputs, original worker configuration, Jolt settings, live queries and
60 Hz cadence were retained. Two unchanged controls and one unscored
candidate used **the same new operation schedule**. Controls construct
shapes normally. B combines the earlier ordered owner with the following
changes.

* **Delivery.** The hidden owner finishes configuration in four turns
  with 1, 4, 18 and 1 operations. Pose restoration follows. Fixed fitting
  installs one shape per turn. Autonomous fitting has eight units per
  turn, charging eight per torso or pelvic hull, three per other limb
  and one per hand segment. Publication is a separate turn. The owner
  checks eligibility even when no work is due. Elapsed time measures the
  cost of these grants and cannot decide which actor enters simulation.
* **Actor execution.** A native kernel covers 17,656 standing turns,
  including 14,731 approaches and 2,925 near-target or route transitions
  using the original decision logic. It reads the live target and executes
  movement at the actor's existing callback. Other behaviors use the full
  controller. Shared authored descriptions are read once and reused 148
  times. Per-player clip resolution and invalidation remain local.
* **Physics.** A bounded, process-local store keys convex resources by
  exact final point bytes and shape policy. A hash finds candidates.
  Reuse requires equality, the original margin and bias, and no other
  owner. There are no cached contacts or scene pointers. A miss, occupied
  entry or full store pays the construction cost immediately. Each pose
  still samples its actual skin. No future pose or hidden prefill.

### Delivery and deadline results

These are µs measured at 10 MHz. Every step counts. The measurement
boundaries and exclusions are the [same as before](#one-combined-calibration).
This diagnostic changes the service schedule, so the earlier 330 misses
are not a paired baseline. There were 37 offsets over the deadline in all
three captures. The worst candidate step was a gap in saved preparation.
Its callbacks took 6,676.7 µs.

<!-- turn:step -->
| Run | p95 | p99 | Maximum | Worst margin | Over | Longest streak | First miss | Worst location |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | 4227.2 | 5741.5 | 10419.4 | -7419.4 | 400 | 14 | fixed/16 | ordinary/145 |
| A2 | 4374.1 | 6175.2 | 16293.9 | -13293.9 | 316 | 8 | fixed/7 | loaded/115 |
| B | 4156.9 | 5681.6 | 7881.9 | -4881.9 | 270 | 4 | fixed/20 | fixed/206 |
<!-- /turn:step -->

<!-- turn:blocks -->
| Block | Ticks | A1 over | A2 over | B over | B p95 | B p99 | B max | All three over / aligned |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| empty | 64 | 0 | 0 | 0 | 37.1 | 174.6 | 174.6 | 0 / 64 |
| fixed | 576 | 92 | 84 | 104 | 4254.4 | 6053.5 | 7881.9 | 21 / 576 |
| settle | 128 | 13 | 15 | 13 | 4126.8 | 5003.8 | 6172.7 | 1 / 128 |
| loaded | 288 | 46 | 53 | 39 | 4325 | 5805.7 | 6293.4 | 2 / 288 |
| bare | 288 | 37 | 23 | 36 | 4102.4 | 5514.2 | 6776 | 1 / 288 |
| cleanup | 384 | 92 | 53 | 42 | 4087.6 | 5706.8 | 6759.5 | 1 / 384 |
| ordinary | 300 | 120 | 88 | 36 | 4015.7 | 5692.5 | 6471.9 | 11 / 300 |
<!-- /turn:blocks -->

All 876 recorded preparation and delivery states matched across A1, A2
and B. Every 32-tick outcome digest, including saved physics, also matched.
This covers 24,144 ordinary roster turns and the original movement and
work checks, plus 24 terminal turns. All 173 reservations drained.
The six records retained their original geometry and order. The fixed
offsets remained 95, 191, 287, 383, 479 and 575. The block called
`ordinary` now tests autonomous work grants at offsets **14, 48, 79,
110, 141 and 172**. Those offsets differ from all three [earlier timed
sequences](#restoring-saved-bodies). No ordinary gameplay parity claim.

<!-- turn:service -->
| Run | Block | Fit steps | Install µs | Restore >750 | Peak restore µs | Late of 6 | Insufficient windows | Worst spare µs |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | fixed | 246 | 40559 | 12 | 1020 | 6 | 0 | 23665.1 |
| A1 | ordinary | 63 | 36773 | 42 | 1802 | 6 | 6 | -13260.4 |
| A2 | fixed | 246 | 38412 | 14 | 2542 | 6 | 0 | 42231.7 |
| A2 | ordinary | 63 | 33081 | 31 | 1414 | 5 | 5 | -9032.4 |
| B | fixed | 246 | 46612 | 4 | 960 | 6 | 0 | 40337.4 |
| B | ordinary | 63 | 3476 | 2 | 2756 | 4 | 0 | 2817.8 |
<!-- /turn:service -->

Installation is the cumulative cost across six records. Late counts are
complete publication steps. Restore >750 counts preparation or delivery
timer readings above the retained 750 µs target. The last two columns
are an optimistic capacity test. Within each record's admission-to-
publication window, remove measured restoration work only. Sum the
remaining positive capacity under both the 750 µs slice and the 3,000 µs
step limit, then subtract that record's measured restoration demand.
Even this calculation assumes divisible work available immediately.
It never borrows from another record. All six repeated B windows had
positive capacity, yet two actual slices exceeded 750 µs and four
publication steps missed. The outstanding work is still charged.

### First use, reuse and pressure

B constructed 246 saved shapes on the first pass, reused all 246 on
the second, built 45 live shapes on first activation and reused them
twice. Of 627 requests, 336 hit and 291 built. First-pass saved
installation **increased** to 46,612 µs from 40,559 and 38,412.
Repeated installation took 3,476 µs versus 36,773 and 33,081 in the
controls. Keep this result local. An exact repeated pose is a different
workload from a new animated pose.

All 291 resources were released. Retained key bytes peaked at 491,496
against the 2 MiB limit and 291 of 512 entries. Native geometry memory
is additional. Closing B's store and description cache cost 384.6 µs
and 955,737 main cycles after the last consumer. A separate two-entry
check exercised active ownership, exact reuse, changed point and
margin, separate hand policy, invalid input and overflow. No overflow or
worker slip occurred in the primary workload.

<!-- turn:activation -->
| Run | Space | Sample | Cloud | Installation | Activation | Inner total | Without installation | Transfer |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | After service | 1449 | 1465 | 9440 | 807 | 13717 | 4277 | 1.5 |
| A1 | Fresh 1 | 1713 | 1535 | 12711 | 1306 | 18021 | 5310 | 2.0 |
| A1 | Fresh 2 | 2319 | 1860 | 17351 | 1259 | 23745 | 6394 | 1.8 |
| A2 | After service | 1102 | 966 | 7373 | 650 | 10462 | 3089 | 1.0 |
| A2 | Fresh 1 | 1134 | 985 | 7624 | 635 | 10758 | 3134 | 0.8 |
| A2 | Fresh 2 | 1161 | 904 | 9405 | 2195 | 14088 | 4683 | 1.1 |
| B | After service | 1228 | 1019 | 8172 | 560 | 11500 | 3328 | 320.6 |
| B | Fresh 1 | 1070 | 1063 | 356 | 531 | 3374 | 3018 | 283.5 |
| B | Fresh 2 | 1107 | 1581 | 398 | 535 | 4021 | 3623 | 286.5 |
<!-- /turn:activation -->

These are µs for additional live activations outside the 2,028 steps.
Sample, cloud preparation and installation are nested in fitting.
The inner total includes joint capture, fit and activation. Transfer
precedes that interval. Subtracting installation only, for diagnosis,
leaves **3,328, 3,018 and 3,623 µs** in B. Even the warm path exceeds
the entire deadline before transfer or any other actor. The engine
still needs exact current-pose preparation and a cheaper handoff.

### What changed on wake

The reader compares 15 bodies over 48 observations in each of three
spaces in each process, 6,480 observations in all. Each row compares
the same position in the sequence with A1. Comparison includes exact
transform, linear and angular velocity, flags, counts, contact positions,
normals and both shape indices. “Changed set” preserves multiplicity.
Permutations remain failures. No rounding or contact suppression.

<!-- turn:contact -->
| Run | Space | Contacts | First difference | Transforms | Velocities | Flags or count | Changed set | Order only | At four |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | After service | 1244 | — | 0 | 0 | 0 | 0 | 0 | 0 |
| A1 | Fresh 1 | 1198 | — | 0 | 0 | 0 | 0 | 0 | 0 |
| A1 | Fresh 2 | 1207 | — | 0 | 0 | 0 | 0 | 0 | 0 |
| A2 | After service | 1244 | 21 | 0 | 0 | 0 | 7 | 3 | 10 |
| A2 | Fresh 1 | 1198 | — | 0 | 0 | 0 | 0 | 0 | 0 |
| A2 | Fresh 2 | 1207 | 21 | 0 | 0 | 0 | 14 | 2 | 16 |
| B | After service | 1244 | — | 0 | 0 | 0 | 0 | 0 | 0 |
| B | Fresh 1 | 1198 | — | 0 | 0 | 0 | 0 | 0 | 0 |
| B | Fresh 2 | 1207 | — | 0 | 0 | 0 | 0 | 0 | 0 |
<!-- /turn:contact -->

B matched A1, but the controls disagree starting at wake sample 21
after suspension at 18. The first affected bone is the left upper leg.
Across both upper legs, 21 reports have different entries and five
only differ in order. All 26 already contain the four contacts allowed by
[the current owner](../addons/world_runtime/native/zombie_anatomy.cpp).
This observation cannot identify which additional contacts existed or
prove the cause. Sorting cannot recover the missing differences.

A different comparison, fresh space 1 against fresh space 2 in the same
process, finds hip transform and velocity differences at sample 3 in
every run, before the first reported contact difference at sample 4.
A fresh space does not erase all prior history. The same-position
motion match and the cross-space mismatch are separate observations.

### Complete cost and stopping decision

<!-- turn:residual -->
| Run | Host + callbacks | Scene | Servers | Combined tail | Tail max µs | Free host + callbacks | Free saved service |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | 122 | 1 | 1 | 3 | 4963.2 | 3 | 308 |
| A2 | 136 | 4 | 3 | 8 | 14747.2 | 12 | 243 |
| B | 131 | 2 | 1 | 6 | 4143.2 | 8 | 225 |
<!-- /turn:residual -->

These are independent counts over 3 ms, with the maximum combined tail
in µs. “Free” removes only the named intervals, keeping every other
cost fixed. B still has eight misses without the entire host and
callback interval. Scene completion peaked at 3,514.2 µs and servers
with handoff at 3,451.2 µs on different ticks. The combined tail alone
exceeded the deadline six times and peaked 1,143.2 µs over budget.
Keep the [ten retained schedules](#every-retained-schedule) charged,
including all 3,014 µs of the historical settlement 2360 interval.

<!-- turn:scope -->
| Scope | A1 ms / M cycles | A2 ms / M cycles | B ms / M cycles |
| --- | --- | --- | --- |
| Whole step | 5174.261 / 11976.83 | 4994.286 / 11367.23 | 4800.512 / 10865.53 |
| Saved service | 196.832 / 469.30 | 185.475 / 436.40 | 150.656 / 343.13 |
| Lifecycle | 7.043 / 15.41 | 6.391 / 15.57 | 6.047 / 14.71 |
| Host | 750.594 / 1790.44 | 730.307 / 1730.08 | 590.973 / 1357.13 |
| Body callback interval | 3028.910 / 7229.04 | 2918.165 / 6827.81 | 2958.950 / 6862.03 |
| Host + callbacks | 3779.504 / 9019.48 | 3648.472 / 8557.89 | 3549.923 / 8219.17 |
| After callbacks through scene | 742.545 / 1765.83 | 711.748 / 1691.45 | 677.017 / 1616.54 |
| Delete queue within scene | 48.118 / 116.98 | 47.708 / 108.59 | 42.202 / 99.24 |
| Servers and handoff | 448.336 / 706.81 | 442.199 / 665.92 | 416.869 / 671.99 |
| 26 admissions | 77.572 / 191.51 | 81.477 / 192.63 | 58.578 / 123.52 |
| Rig setup within admissions | 25.650 / 62.15 | 26.493 / 63.03 | 16.411 / 28.84 |
| Bone attachment within setup | 2.116 / 5.22 | 2.185 / 5.35 | 3.986 / 4.92 |
| Two roster releases | 8.708 / 21.56 | 8.073 / 20.09 | 7.293 / 18.19 |
<!-- /turn:scope -->

The units and nested scopes follow [the original measurement](#wall-time-cpu-and-memory).
Host plus callback savings versus A2 were 98.549 ms and 338.72 million
cycles over all steps, inside control variation of 131.032 ms and
461.59 million cycles. Whole-step cycles also fail the noise test.
The two controls differed by 84 misses. One B cannot qualify a gain.

<!-- turn:cpu -->
| Run | Main ms | Worker ms | Extra span ms | Worker M cycles | Engine MiB | RSS MiB | Private MiB | Setup objects Δ | Nodes Δ | Net B |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | 4875.0 | 1031.2 | 62.9 | 3344.1 | 154.51 | 239.14 | 237.99 | 2158 | 2054 | 12807022 |
| A2 | 4500.0 | 1062.5 | 51.9 | 3184.9 | 154.51 | 239.36 | 237.31 | 2158 | 2054 | 12807022 |
| B | 4484.4 | 625.0 | 52.8 | 2552.3 | 154.51 | 238.99 | 236.13 | 2184 | 2054 | 10823942 |
<!-- /turn:cpu -->

Worker and main CPU overlap. Extra span is worker observation beyond
the server window. Setup deltas cover both 13-actor groups. These
are allocation proxies and peaks, without gross allocation counts or
GPU timing. A headless diagnostic cannot qualify rendering or 61 FPS.

**Stop before scored pairs.** Repeated installation, the controller and
delivery now run together. The same scope still lacks a bound for
first use and wake, actor callbacks and engine completion. Preserve the
experiment locally and disabled. A return requires a way to fit a new
pose on its due tick, stable exact contacts across wake and a measured
bound on the entire step, with [all entry conditions](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
unchanged. No gameplay, final attempt, clock adjustment or follow-up
timing variant ran.

[Offline verification](../tools/analyze_m2_due_turn.py) also checks
the preserved input hashes, command line, per-tick grants, resource
lifecycle and every body stream against the [retained evidence](DEVELOPMENT_RETENTION.md#deterministic-simulation-2026-12-16).
Run from `TerraForest/`.

```text
python -B tools/analyze_m2_due_turn.py --check
python -B tools/analyze_m2_due_turn.py --json
```

Local reproduction under the original conditions uses the following
commands. The builds reuse matching hashes and leave the installed
runtime alone.

```text
python -B tools/build_m2_step_owner.py
python -B tools/build_m2_due_turn.py
python -B tools/run_m2_due_turn.py calibrate
```

## Original integrated calibration


**Stop before the final comparison.** The simulation prototype ran end to
end in the test arena. It missed 330 of 2,028 deadlines. The worst step
needs 5.7078 ms removed. The controls disagree on when saved bodies become
active and how later contacts evolve. No measured improvement applies to
the complete game step. M2 remains at **one of two attempts**, with
**zero of two routes qualified**. Keep the implementation local and off.

## What is built

| Responsibility | Delivered locally | Still blocking use in play |
| --- | --- | --- |
| Actor update | Native world registry, ordered spacing pass, body entry and exit checks, cached clip names and joint descriptions, standing approach and live motion guard | Much of the original behavior, animation, navigation and collision work remains. Combined host and callback cost is inside control variation. |
| Physics | Preserve all bodies in order, skip the idle joint setup and restore joint types on transfer. All four checkpoints through the first physical solve match the original. | Later contact sequences vary even in unchanged controls. Synchronous collision shape installation alone exceeds the deadline. |
| Saved state | Six real saved records, pose reconstruction with cached transforms, checked publication and cancellation | Real-time service publishes on different ticks. Full game save, reload, wake and pressure parity remain open. |
| Retirement | Remove a departing actor from the roster, allow its last scheduled callback, confirm destruction before reusing its slot | Four aligned retirement steps still miss. Two roster releases take longer in this single candidate capture. Sustained replacement pressure is unqualified. |
| Complete step | Direct cost from opening service through scene completion, engine physics and handoff, plus separate first-use tests and a replay of ten saved schedules | No bound for both rendered routes, catch-up, 30 Hz authority or 120 Hz vehicles. No full-game comparison was started. |

The only runtime gain carried forward is the **local** [50.8% median
reduction in rig setup](RUNTIME_IMPLEMENTATION_PLAN.md#ordered-rig-registration)
in the earlier five pairs. That measures construction for two groups of
13 actors. It does not establish a saving on every tick.

## One combined calibration

The two controls (A1 and A2) use ordinary operations inside the same
instrumented harness. B enables the combined implementation. Each process
used the same Steam Godot 4.7.2 executable, 384 pinned inputs including
the existing project libraries, the same saved world, 60 Hz simulation
and original Jolt settings. All ran on AC in Legion Quiet Mode on a
private desktop, headless. These are elapsed microseconds measured at
10 MHz. No graphics, display timing, FPS or rendered-route result.

<!-- combined:step -->
| Run | p95 | p99 | Maximum | Worst margin | Over | Longest streak | First miss | Worst location |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | 4436.1 | 6275.6 | 14389.6 | -11389.6 | 334 | 27 | fixed/30 | ordinary/206 |
| A2 | 4579.6 | 6592.6 | 9868.2 | -6868.2 | 396 | 15 | fixed/13 | loaded/199 |
| B | 4400.5 | 5908.9 | 8707.8 | -5707.8 | 330 | 8 | fixed/3 | ordinary/65 |
<!-- /combined:step -->

The deadline is inclusive. Every overrun counts. The whole step starts
after fixture preparation and ends at the next process signal, including
the final registry drain check. It includes probe time. Between-block
setup, roster release and separate first-use checks are reported apart
from those steps. The test creates a cleanup victim before opening its
sample and checks publication, rejection or retirement inside the sample.
The test cannot establish a full admission-to-play bound.

<!-- combined:blocks -->
| Block | Ticks | A1 over | A2 over | B over | B p95 | B p99 | B max | All three over / aligned |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| empty | 64 | 0 | 0 | 0 | 30.4 | 61.2 | 61.2 | 0 / 64 |
| fixed | 576 | 64 | 95 | 95 | 4487 | 5905.2 | 6862.9 | 13 / 566 |
| settle | 128 | 8 | 12 | 12 | 3873.8 | 5251.2 | 5760 | 0 / 128 |
| loaded | 288 | 24 | 122 | 29 | 4004 | 5968.9 | 6445.9 | 1 / 288 |
| bare | 288 | 25 | 37 | 41 | 4254.9 | 6375.9 | 6583.3 | 1 / 288 |
| cleanup | 384 | 55 | 55 | 66 | 4468.7 | 5578.1 | 6628.4 | 4 / 384 |
| ordinary | 300 | 158 | 75 | 87 | 4837.8 | 6576.3 | 8707.8 | — |
<!-- /combined:blocks -->

The last column compares the same offset, action, saved identity, awake
count, contact and navigation work, and matching progress before and
after a fixed preparation step. All 2,028 steps still count in the total.
Across the 1,718 aligned offsets, **19 missed in all three processes**.
The fixed misses include configuration, fitting and publication.
Cleanup misses at 41, 121, 201 and 329 all retire a published actor.
No single aligned offset exceeded 3 ms in the engine tail alone in
all three processes. The class of stall recurs at different offsets.

## Cost owners

These intervals are measured within B. Each last-column value removes
only that row's measured wall time from every step, holding all other
work fixed. It is an optimistic diagnostic. No removal is credited.
Intent, movement and animation are inside the callback interval. Intent
includes the live guard. The delete queue is inside scene completion.

<!-- combined:owners -->
| B interval | Total ms | Peak µs | Peak location | Whole µs | Alone over | Misses if free |
| --- | --- | --- | --- | --- | --- | --- |
| Service | 178.853 | 3084.1 | ordinary/44 | 6238 | 1 | 259 |
| Lifetime | 6.134 | 47.3 | fixed/239 | 3305.3 | 0 | 328 |
| Host | 590.047 | 3716.4 | fixed/445 | 6095.8 | 3 | 217 |
| Callbacks | 3019.280 | 6692.7 | ordinary/65 | 8707.8 | 87 | 25 |
| Intent | 934.905 | 5305 | ordinary/65 | 8707.8 | 5 | 167 |
| Movement | 777.342 | 3702 | fixed/321 | 6689.3 | 2 | 195 |
| Animation | 838.167 | 4785 | fixed/501 | 6862.9 | 6 | 180 |
| After callbacks through scene | 720.066 | 4789.2 | bare/197 | 6406.7 | 2 | 199 |
| Delete queue | 46.514 | 2162.8 | cleanup/178 | 4745.4 | 0 | 314 |
| Server | 429.151 | 3567.8 | bare/146 | 5708.7 | 3 | 237 |
<!-- /combined:owners -->

At the worst step, ordinary offset 65, record 41 was configuring.
Saved service used 800.3 µs, the host 388.6 µs and callbacks 6,692.7 µs.
Inside callbacks, the body timers reported 6,539 µs including 5,305 µs
of intent. An elapsed interval can include waiting. It does not identify
the amount recoverable by rewriting those decisions in native code.

<!-- combined:residual -->
| Run | Host + callbacks | Service | Scene | Servers | Combined tail | Without host + callbacks |
| --- | --- | --- | --- | --- | --- | --- |
| A1 | 140 | 0 | 5 | 2 | 10 | 17 |
| A2 | 154 | 1 | 8 | 3 | 12 | 13 |
| B | 124 | 1 | 2 | 3 | 9 | 13 |
<!-- /combined:residual -->

These are counts above 3 ms. Scene includes deferred work, timers,
transforms, deletion and completion. Servers include both physics
servers, worker synchronization and delivery to the process signal.
Their sum is the combined tail. In B, 13 misses survive even removing
the full host and callback intervals. No shift of work to another frame,
assumed scheduler improvement or subtraction of probes is allowed.

### Wall time, CPU and memory

Values below are elapsed milliseconds and main-thread cycles in millions
summed over the same work. The last four rows are separate from the step
totals. Setup and attachment are nested inside admissions. All phases
through handoff reconcile at the original counter resolution.

<!-- combined:scope -->
| Scope | A1 ms / M cycles | A2 ms / M cycles | B ms / M cycles |
| --- | --- | --- | --- |
| Whole step | 4942.907 / 11268.93 | 5152.891 / 11728.02 | 4943.530 / 11220.19 |
| Saved service | 194.834 / 469.98 | 190.958 / 446.73 | 178.853 / 438.10 |
| Lifecycle | 7.338 / 15.49 | 6.730 / 16.45 | 6.134 / 14.94 |
| Host | 719.521 / 1689.89 | 752.888 / 1733.59 | 590.047 / 1399.87 |
| Body callback interval | 2892.125 / 6776.54 | 3023.167 / 7090.64 | 3019.280 / 6996.40 |
| Host + callbacks | 3611.646 / 8466.44 | 3776.054 / 8824.23 | 3609.326 / 8396.28 |
| After callbacks through scene | 710.936 / 1661.15 | 740.055 / 1745.57 | 720.066 / 1685.13 |
| Delete queue within scene | 47.858 / 105.61 | 47.413 / 107.00 | 46.514 / 111.28 |
| Servers and handoff | 418.153 / 655.87 | 439.092 / 695.04 | 429.151 / 685.75 |
| 26 admissions | 77.462 / 191.60 | 92.757 / 230.72 | 70.633 / 165.15 |
| Rig setup within admissions | 25.628 / 63.45 | 29.173 / 72.55 | 13.036 / 32.24 |
| Bone attachment within setup | 2.117 / 5.27 | 2.541 / 6.32 | 2.173 / 5.39 |
| Two roster releases | 9.225 / 20.06 | 9.956 / 24.83 | 11.169 / 24.28 |
<!-- /combined:scope -->

Compared with A1, B saves 129.474 ms in the host over the full capture,
but callbacks take 127.155 ms longer. The combined difference is only
about 2.32 ms across all 2,028 steps, versus 164.408 ms between controls.
Worker CPU, extra setup objects and release costs also need review.
A single unscored B cannot establish an optimization or regression.

<!-- combined:cpu -->
| Run | Main ms | Worker ms | Extra span ms | Worker M cycles | Engine MiB | RSS MiB | Private MiB | Setup objects Δ | Nodes Δ | Net B |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | 4437.5 | 1296.9 | 46.3 | 2689.4 | 151.81 | 235.04 | 233.88 | 2158 | 2054 | 12807022 |
| A2 | 4718.8 | 1156.2 | 57.0 | 3194.8 | 151.80 | 235.54 | 224.88 | 2158 | 2054 | 12807022 |
| B | 4453.1 | 1984.4 | 47.5 | 2800.8 | 151.64 | 235.42 | 235.02 | 2184 | 2054 | 12257582 |
<!-- /combined:cpu -->

Main and worker columns use OS thread CPU counters. Worker windows
enclose the server interval, with the extra wall coverage shown above.
CPU samples overlap in time. Keep them separate from wall cost. Engine,
working set and private commit are peaks. Objects, nodes and bytes are
net changes for the two 13-actor admissions. No gross allocator trace
is available. The process resource monitor had no GPU samples and marks
its telemetry incomplete. These numbers cannot qualify graphics or
machine-wide resource use.

## State, delivery and release

Every capture matched the original Steam movement and work checks over
24,144 roster turns, 37,099 slide contacts, 1,351 route units, 15,184
scans, 30,368 rays and 15,184 sweeps. This covers the earlier
[192–223 discrepancy](RUNTIME_IMPLEMENTATION_PLAN.md#ordered-rig-registration).
The hashes include the downstream offsets. B kept all 195 bone bodies in
each 13-actor cohort in the same space and order, with 182 idle constraints
deferred. Both 13-actor groups and every cleanup victim were released.

Godot can deliver one more callback after removal from the roster.
The owner now records the generation and exact physics tick on unlink.
It lets that generation finish its last callback and verifies destruction
before recycling the slot. The 24 last updates matched in transform,
velocity, collision count and state. Together with the ordinary turns
this gives **24,168 checked entries and exits**. Six logical worlds
reserved, attached and drained 173 objects. There were 72 cancellations,
12 saved publications and three transfers to active physics. The largest
live set was 19 of 32. No live rejection, outstanding slot or owed turn
remained. Four deliberate invalid operations were refused in a separate
test. These checks cover this schedule only.

### Restoring saved bodies

Each restoration block published 44, 45, 41, 43, 42 and 40 in order
with 81 bones, 246 shapes and 32,788 points in aggregate. The geometry
matched. Fixed service pins the publication offsets and partitions fitting.
Configuration can still vary within those slots. Ordinary service uses
the real 750 µs preparation budget. Navigation still has a fixed six-unit
allowance in both conditions. This is only a partial natural-service test.

<!-- combined:progress -->
| Run | Block | Publication offsets | First change | Changed progress ticks | Changed rig hashes | Install µs | Late of 6 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | fixed | 95, 191, 287, 383, 479, 575 | — | 0 | 0 | 37089 | 3 |
| A1 | ordinary | 15, 46, 77, 108, 140, 172 | — | 0 | 0 | 41234 | 6 |
| A2 | fixed | 95, 191, 287, 383, 479, 575 | 194 | 3 | 0 | 42451 | 5 |
| A2 | ordinary | 11, 44, 76, 107, 137, 168 | 2 | 65 | 10 | 34965 | 5 |
| B | fixed | 95, 191, 287, 383, 479, 575 | 99 | 4 | 0 | 37242 | 6 |
| B | ordinary | 13, 44, 76, 106, 137, 168 | 2 | 62 | 10 | 33887 | 5 |
<!-- /combined:progress -->

First change and differing progress counts compare pending identity,
configuration stage and bone, remaining fit and hand work, record state
and active count with A1. Rig hashes cover blocks of up to 32 ticks.
Late counts refer to complete publication steps over 3 ms. Installation
is the total for six records. In ordinary service both A2 and B already
differ from A1 at offset 2. Neither identical final geometry nor an
empty queue proves that consumers saw the same bodies at the same time.

<!-- combined:allocation -->
| Run | Block | Objects Δ | Nodes Δ | Engine Δ B | Peak growth in one step B |
| --- | --- | --- | --- | --- | --- |
| A1 | fixed | 973 | 621 | 4498882 | 251076 |
| A1 | ordinary | 959 | 621 | 4834390 | 174504 |
| A2 | fixed | 973 | 621 | 4499670 | 251076 |
| A2 | ordinary | 987 | 621 | 4845142 | 174360 |
| B | fixed | 973 | 621 | 4581406 | 316612 |
| B | ordinary | 973 | 621 | 4920314 | 174360 |
<!-- /combined:allocation -->

Object and node deltas account for the two timing markers freed on
each step. Byte deltas use the engine's static memory counter.

## Live first use

The prior owner deferred all disposable joints. The repaired transfer
recreates the 14 joint types for this fixture immediately before the
normal death path clears them and fits the current pose. It then uses
the original complete joint settings at activation. The separate profiled
handoff check matched the initial, fitted, bound and solved state of all
15 bones, including the three previously different positions. Its controls
first differed at sample 7. Transfer took 2.5, 1.9 and 654.6 µs in A1,
A2 and B respectively. That extra B work belongs to first use.

The direct test repeats activation after timed service, then twice in
new physics spaces in each process. Compare the first sequence with A1
after service, and both fresh sequences with the first fresh A1 sequence.
Each has 48 observations including suspension at 18 and wake at 21.
The first solved state matched within each condition. Even the two
fresh A1 sequences differed at sample 4. The cause of later divergence
remains open. A different order of contact reports could change a hash.
There is no tolerance, reordering or choice of a more favorable control.

<!-- combined:activation -->
| Run | World | Contacts | First change | Transfer | Install | Fit | Activate | Inner total | Observed span |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | Following service | 1164 | — | 1.0 | 9726 | 12552 | 669 | 13232 | 15148.1 |
| A1 | Fresh 1 | 1183 | — | 0.9 | 7400 | 9767 | 648 | 10427 | 12812.9 |
| A1 | Fresh 2 | 1202 | 4 | 0.8 | 7843 | 10319 | 658 | 10987 | 12782.1 |
| A2 | Following service | 1201 | 4 | 1.0 | 7959 | 10434 | 658 | 11102 | 12841.2 |
| A2 | Fresh 1 | 1194 | 6 | 1.0 | 12906 | 16083 | 653 | 16749 | 18688.7 |
| A2 | Fresh 2 | 1248 | 6 | 1.0 | 7799 | 10337 | 653 | 11003 | 12860.7 |
| B | Following service | 1178 | 6 | 473.3 | 8003 | 10724 | 550 | 11283 | 13609.2 |
| B | Fresh 1 | 1202 | 4 | 328.7 | 11563 | 14111 | 575 | 14696 | 16999.7 |
| B | Fresh 2 | 1194 | 6 | 319.4 | 7878 | 10337 | 699 | 11045 | 13656.3 |
<!-- /combined:activation -->

Times are µs. A dash means exact agreement through observation 47.
Install is part of fitting. Inner total is constraint capture plus fit
plus activation from the character's own timers. Transfer precedes those
intervals. The observed outer span runs from the death request through
the process signal and includes checkpoint serialization. Keep it
separate. These activations are additional tests outside the 2,028 ticks.

The same 15 bones, 45 shapes, 8,170 points and 14 final constraints
were required in every trial. Even the fastest measured install alone
used 7,400 µs, **4,400 µs over the entire step budget** before other
work. All three B inner totals exceed 11 ms. This is a repeatable
failure of the synchronous implementation on this fixture. It supplies
no universal lower bound for a different representation. Applying a
cached or delayed pose without proving exact current geometry, contacts
and availability on the due tick would change the contract.

## What this means for the game

These six positions reproduce the operation counts of settlement tick
2360 with 13 actors, 20 slide contacts, six route units, seven scans,
14 rays and seven sweeps. Each cell gives whole step / servers in µs.
Loaded includes six settled bodies. Bare has none. B misses both
offset-170 steps. No cell recreates the rendered world or explains
the 3,014 µs interval observed there.

<!-- combined:targets -->
| Run | Loaded 12 | Loaded 96 | Loaded 170 | Bare 12 | Bare 96 | Bare 170 |
| --- | --- | --- | --- | --- | --- | --- |
| A1 | 2398.5 / 117 | 2467.3 / 92.4 | 2908 / 259.3 | 1931.2 / 94.4 | 2740.7 / 165 | 2962.7 / 251.6 |
| A2 | 4661.6 / 1899.5 | 2598.6 / 161.4 | 6836.9 / 195.8 | 2005.7 / 155.7 | 2487.5 / 152.1 | 3370.2 / 162 |
| B | 2033.8 / 151.5 | 2497.4 / 138.9 | 3137.4 / 175.2 | 2503 / 224 | 2659.9 / 158.7 | 3505.2 / 134.6 |
<!-- /combined:targets -->

### Every retained schedule

The [replay](../tools/analyze_simulation_design.py) retains all 10,831
walking and 8,112 earlier arena steps with their original clocks. Each
line is an existing capture. **These are historical costs.** With no
verified mapping from this prototype to every operation and consumer
on either rendered route, the justified credit is zero. The first six
lines include instrumentation. D1 and D2 were direct fixed tests and
P1 and P2 included the profiler.

<!-- combined:history -->
| Schedule | Ticks | Over | First miss | p95 | p99 | Peak @ tick | Worst margin | Free actors over | Tail over |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| M1 Settlement | 1806 | 1793 | 1743 | 6280 | 7128 | 14165 @ 3155 | -11165 | 1 | 0 |
| M1 Apartments | 1804 | 1782 | 2470 | 6053 | 7248 | 9685 @ 2995 | -6685 | 6 | 0 |
| R1 Settlement | 1803 | 1786 | 2718 | 7346 | 8839 | 15272 @ 4334 | -12272 | 10 | 1 |
| R1 Apartments | 1805 | 1776 | 1774 | 6852 | 8676 | 13678 @ 3342 | -10678 | 10 | 0 |
| Survey Settlement | 1807 | 1807 | 1972 | 8037 | 9388 | 11896 @ 2844 | -8896 | 82 | 3 |
| Survey Apartments | 1806 | 1806 | 2312 | 7044 | 8109 | 9748 @ 2549 | -6748 | 78 | 1 |
| D1 | 2028 | 321 | fixed/2 | 3738.4 | 4524.8 | 6274.4 @ fixed/35 | -3274.4 | — | 0 |
| D2 | 2028 | 574 | fixed/27 | 4387.1 | 5775 | 10166.7 @ bare/44 | -7166.7 | — | 1 |
| P1 | 2028 | 783 | fixed/1 | 4777.6 | 6460.9 | 9277.7 @ settle/98 | -6277.7 | — | 1 |
| P2 | 2028 | 399 | fixed/2 | 4460.9 | 6270.1 | 19873.1 @ fixed/194 | -16873.1 | — | 4 |
<!-- /combined:history -->

All times are µs. Only the two rightmost counts change the arithmetic.
“Free actors” sets the entire host and body intervals to zero, holding
models, other work, boundary probes and completion fixed. This still
leaves 82 settlement and 78 apartment misses in the detailed surveys.
The [earlier sensitivity test](RUNTIME_SIMULATION_DESIGN.md#which-costs-must-change)
removed more categories. “Tail” counts only scene and server completion
above 3 ms, including handoff. No saved cost is transferred from a
different engine, inferred from FPS or discounted as a scheduler wait.

<!-- combined:focus -->
| Route | Tick | Catch-up | Actors | Models | Other | Probes | Scene | Servers | Total | Free actors margin |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Settlement | 1990 | no | 5013 | 19 | 529 | 998 | 363 | 2646 | 9568 | -1555 |
| Settlement | 2170 | yes | 5199 | 34 | 912 | 1464 | 3847 | 382 | 11838 | -3639 |
| Settlement | 2360 | no | 4470 | 21 | 603 | 1314 | 445 | 3014 | 9867 | -2397 |
| Apartments | 2530 | no | 2711 | 26 | 667 | 905 | 3169 | 174 | 7652 | -1941 |
| Apartments | 3010 | no | 2481 | 23 | 474 | 904 | 2364 | 169 | 6415 | -934 |
<!-- /combined:focus -->

At 1990 the 3,129 µs of saved-body service is inside actors. At 2360
the server interval alone exceeds the deadline by 14 µs. At 2170 and
2530 scene completion alone exceeds it by 847 and 169 µs. Retirement
at 3010 shares the deadline with other ongoing work. Even eliminating
the actor interval leaves a 934 µs deficit there with the remaining
recorded costs fixed.

## Stopping decision

Stop the component comparison at calibration. The first solved state and
the final callbacks are repaired. A1 and A2 still disagree on service
delivery and contact history. Required shape installation alone exceeds
the deadline in every live activation. Nothing in this implementation
bounds the remaining engine, scene and callback costs together. Keep the
earlier gain and the new experiment separate and disabled. No alternating
pairs, game launch, new route or attempt two followed this result.

Reopening requires a changed design or evidence and explicit scope under
the [round rules](RUNTIME_MILESTONES.md#how-a-round-ends). The
[entry conditions](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
still apply together. In particular, demonstrate same-tick preparation
of the current pose, deterministic progression through freeze and wake,
bounded replacement and cancellation, and a single measured schedule
that fits all remaining work, including first use, misses, catch-up and
handoff. Preserve the full workload. Clock qualification on both rendered
routes, natural navigation service, full persistence and 30/120 Hz
obligations remain outstanding. M3 through M5 are still waiting.

## Reproduction and exclusions

From `TerraForest/`, verify the tables or inspect every direct overrun
from the [retained evidence](DEVELOPMENT_RETENTION.md#combined-simulation-2026-12-16).
Both commands are offline.

```text
python -B tools/analyze_m2_integration.py --check
python -B tools/analyze_m2_integration.py --json
```

The following commands describe the retained local test paths. They are
for reproduction under the original conditions. The build reuses the
existing compiler, SDK and matching native artifact. It does not rebuild
Steam or install the test extension into gameplay.

```text
python -B tools/run_m2_transition.py audit
python -B tools/build_m2_step_owner.py
python -B tools/run_m2_integrated_step.py calibrate
```

* Profiled transfer used `20261216T174654446548Z`, `20261216T174823109104Z`
  and `20261216T174839972992Z`.
* The first integrated check `20261216T175915005468Z` lacked a native
  object binding callback. Explicit registration repaired the test DLL.
* The next revision's controls `20261216T180130833741Z` and
  `20261216T180149613251Z` remain with `20261216T180209852854Z`.
  Its candidate rejected the final callback during cleanup. Neither
  rejected revision supplies timing to the tables.
* The corrected calibration used `20261216T181653762140Z`,
  `20261216T181803981069Z` and `20261216T181822783936Z` in order.
  A process pass verifies capture integrity only.

Original CC0-1.0 report based on project sources and local measurements.
AI-assisted. New original tools use 0BSD. Existing notices and dependency
terms remain in force.
