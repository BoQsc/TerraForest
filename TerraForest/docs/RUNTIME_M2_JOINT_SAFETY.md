<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 joint safety replay

18 December 2026 · [Contact rules](RUNTIME_M2_PHYSICAL_CONTACT.md) · [Gate 2](RUNTIME_M2_CONTACT_IMPLEMENTATION.md) · [Issue](../issues/zombie-ragdoll-stability/README.md)

**Evidence scope.** The support and impact trials remain local. The
checked-in audit reads archived poses and camera records without a new run.

**Decision.** Joint gaps stayed below 80 mm twice at the far origin
and on the independent ledge on the final diagnostic build. Boot
penetration remains, with a deeper intrusion at ledge step 15.
The heavy actor response failed
at the right wrist, **143.099 mm** in the elevated pile. Keep all
three responses disabled. Neither original collision change was combined
or enabled. No scored route ran. The final M2 attempt remains available.

The [19 December engine test](RUNTIME_M2_JOINT_LOADS.md) kept the
observed joint gaps under 80 mm in both cold piles. Penetration,
failure to sleep and incomplete solver coverage blocked acceptance.
The historical results below are unchanged.

[Results](#results-of-the-separate-reference-checks) · [Pile failure](#h1-result-and-stopping-decision) · [Costs](#measured-cost) · [Reproduction](#reproduction)

## Frozen scope of the correction

The maintainer approved a disabled test from the **first trapped ankle**.
This does not approve adoption, a new save format or a combined collision
change. The original M control stays available. Use the same Steam build,
Jolt 60 Hz, 16 velocity and 8 position iterations, gravity 20, seed 1703,
poses, placement, floor, impulse, masses, inertia, damping, friction,
geometry, joints, masks and delivery sequence. No camera, origin, clip,
actor number, test tick or safety threshold selects a response in game.

**Observed defect.** The original control in the [stopped
replay](RUNTIME_M2_CONTACT_IMPLEMENTATION.md#first-safety-failure) passed
the flat room. The two-hand attack in the translated room developed an
alternating ankle error under the floor load. At completed step 54 both
left ankle anchors were inside the floor. Reconstructing from the
transferred transforms gives approximately −11 mm at the foot and
−34 mm at the shin, signed outward along the contact normal. On step 58
the two endpoints were approximately −16 and −38 mm. The deepest
reported foot point in the step 59 manifold was 126 mm inside the floor.
The completed anchors separated by 82.121 mm. Use the current body poses
for the test. A manifold point alone can describe the preceding pose.

**Definition S1.** Only in the opt-in resident reference, a foot contact
on a stationary static support may carry load through an attached ankle.
Use the joint offsets from the actual transfer. Require a penetrating
foot contact, the existing support slope criterion, and **both** anchors
strictly behind the same plane (signed distance <0 mm). Fresh short rays
along the normal must confirm the same static body, feature and surface
at both projections before any response. An edge, moved or missing floor,
severed link, incomplete or stale packet, suspended or sleeping participant,
player or other dynamic load grants no response. Select at most one
verified plane per ankle, in the world's existing contact order.

At the next eligible turn, resolve only inward point velocity along that
normal at the two anchors. Use the rigid body's actual mass and inertia,
with zero restitution and no tangential impulse. The allowed response
stops at zero inward speed. Never add position bias, change the transform,
overwrite an observation, replay a wake, skip a solve or clamp a measured
gap. The support impulse may change the subsequent physical trajectory of
that loaded assembly and its contacts. There is no authored displacement
or rotation (0 mm and 0°). Re-evaluate the condition each tick. No carried
impulse and no additional network or saved state. Existing worlds keep
their existing reader. No promotion without a separate version and recovery
decision, full interaction coverage and visual review.

## Acceptance before comparison

* Reproduce the original failure twice. Require every authoritative row
  of the flat sequence and the translated sequence through completed step
  54 to be byte-identical to the previous controls. The earliest eligible
  response is **step 55**. Retain the first changed row. Check every
  unaffected actor for the common prefix and compare all new rows on replay.
* Measure the real turn through the world's completed physics read on the
  same clock. Separate opening, steady steps, immediate wake and support
  withdrawal. Record work, allocations, main and observed pool CPU, elapsed
  time, switches and peak memory. Keep the failed solve in cost totals.
* Check every server state and the direct pose, including the first solve.
  All joint separations must be strictly below 80 mm. Keep all other
  [motion, settle, wake and withdrawal gates](RUNTIME_M2_PHYSICAL_CONTACT.md#geometry-and-stability).
  Reject at the first violation. No variant sweep. After the two controls,
  compare M/S1/S1/M. Only a safe repeated pair may enter the broader matrix.
* Examine clipping, slide, apparent launch and visible gaps around contact,
  peak and release on a separate protected view. A headless result alone
  cannot establish appearance. Keep C, R, combined work, normal play and
  the final scored attempt out of this check.

## Rejected local response S1

The two unchanged timing controls were `20261218T053055991213Z` and
`20261218T053242827243Z`. The updated isolated build, with S1 off,
reproduced the same failure and all 3,626 records in
`20261218T053619299434Z`, `20261218T053636930308Z` and
`20261218T053702212596Z`. At step 55, S1 in
`20261218T053718481514Z` resolved 0.437 and 1.048 N·s at the two
endpoints. It intervened twice and used four support rays. Only the four
expected actor rows changed in the common prefix. It still reached
**81.807 mm** at step 59. Stop there. No second S1 or cost pass.

The local projection left the coupled motion almost unchanged. At the end
of step 58 the foot pivot was still 16.1 mm below the plane, the shin
pivot 38.0 mm below. The uncorrected depths were 16.2 and 38.2 mm.
The early diagnostic using body origins as mass centres estimates a
downward component of 0.45 m/s at the pin from motion of the assembly
at step 54. This estimate omits individual rotational inertia and is
for diagnosis only.

## Definition S2, connected support

Retain the same eligibility, ordering, unchanged prefix, stop and replay
criteria as S1. Change the effective mass calculation. The ankle carries
the connected assembly. A correction confined to the two light members is
largely redistributed by the next joint solve. Project the assembly's
downward rigid motion at the midpoint between the trapped anchors instead.
Include only the attached moving group. Keep contact eligibility on the
original foot. No extra colliders or earlier impulse.

Measure each centre relative to the midpoint, using the active engine
mass and world-space inertia tensor. Sum linear and angular momentum,
including spin. Use the parallel axis theorem at the mass centre. Solve
one zero-restitution normal impulse using the assembly's effective mass.
Distribute its translation and rotation to each attached member. This
preserves internal velocities at coincident joint points. The resulting
net force and moment must be those of a single normal impulse through the
midpoint. Require non-increasing kinetic energy and check the measured
effect before advancing. Never use a rigid lock or copy a velocity from
another member. Decline a response on missing bodies, invalid inertia,
sleep, stale contacts or outward motion. No translation or angular pose
edits. Keep the world solver responsible for separation and release.

Reproduce the failed S1 from the retained
`resident-joint-s1-20261218.archive.json` source and build receipt with
the control and comparison commands below. Read its six receipts in place.
Never replace current inputs to examine an older result.

## Exposed ledge, independent safeguard E1

The ten-room check stopped at the ledge. With S2 active there were
**zero** interventions in that room. At local step 22 the left foot
of idle actor 0 measured 489.543 mm from its shin. The previous hull
crossed the box top at y = 2 m. All 160 points were inside the slab's
horizontal footprint and above y = 1.948 m. All four new solver points
placed the support on the **bottom** face at y = 1 m with a downward
normal. This observation does not identify a particular engine routine.

Cold ledge M controls fail on step **19** with a gap of 466.266 mm.
The cold and sequential histories stay separate. Forward and reverse
overlap queries, both with zero added margin and with the engine's
speculative distance, found the correct upper surface at completed step
18. The erroneous solver result cannot be read from those queries in
advance. Retain the cold input, preceding manifold and direct state in
addition to the original matrix failure.

The maintainer approved a separate preventive test, keeping the same
80 mm rule and the same shapes. E1 covers an exposed finite support.
It cannot infer an impending bad manifold with certainty. It can change
a valid loaded contact meeting **all** the risk conditions below.

* Both ankle anchors are on or above a stationary box face. At least
  one is within the existing Jolt contact slop. The reported and current
  sole both penetrate beyond that slop. Use the actual project value,
  20 mm. Do not edit the project setting or fit a threshold to a gap.
* The foot's reach about the pivot, derived from its transferred point
  cloud, reaches a box edge. Require both projections on the top face,
  plus an open drop outside the edge. Recheck the real surface, pose,
  motion, shape, ownership and generation. Never create support in midair.
* At the next turn, remove only the common inward normal speed of the
  two actual pins and the assembly, limited by the slowest of the three.
  Use the S2 momentum distribution. Preserve geometry, the joint graph,
  external impulses, gravity, tangential motion and solver settings.
  No position edits or upward launch. Reject an energy increase.
* Compare cold M twice, then M/E1/E1/M, stopping on failure. Preserve
  every authoritative record up to the first qualifying support and the
  other actors' common rows. Require visible edge clearance and release,
  settle, push and support withdrawal. Verify E1 independently before a
  matrix with both reference corrections. Neither correction includes
  construction C or registration R.

## Retained E1 and independent support loss

Cold E1 reached the 8 s checkpoint with a peak of 36.3505 mm.
The original ankle case, slot 0, slept. Only 45 of 60 members slept.
The crawl, slot 3, was woken after real sleep at steps 161, 224, 287,
350, 413 and 476. At the final review the selected right finger contact
was on the side at x = 4 m and y = 1.97487 m. The existing ±25 mm
vertical ray ended below the top at y = 2 m. The same completed packet
still held top-face contacts under the torso and arm.

**E2 keeps E1 and corrects this false support loss.** Retain the primary
contact, its order, the existing ray and every normal wake path. Only if
that ray misses in a stable sleeping group, locate the selected member's
box-side contact in the same complete packet. A different top contact on
that **same stationary box and shape** may confirm support via a second
fresh ±25 mm ray. Use the same height, bone, contact and terrain order
over eligible top points. Require an unambiguous owner and current world.
A discarded peer, moved face, external impact, real support withdrawal
or missing current evidence cannot keep a body asleep. No velocity
suppression, delay, enlarged ray or manual sleep. The first possible
changed sleep decision in the retained E1 history is step 161. Check the
new reference against that prefix, and require the complete wake and
withdrawal phases including a real drop for slot 3.

## Heavy actor impacts H1

The maintainer approved **one** separate, disabled whole-body impact
test after the original two safeguards reached the elevated pile.
The sequential fixture stopped twice at step 51. The isolated pile
with both safeguards off stopped twice at step 53. These are different
histories. Never match the two as controls for one another. Keep the
exact original shapes, neighbour exclusions, masses, joints, damping,
gravity, tick and solver settings. The 80 mm rule remains strict.

**Frozen trigger.** Two different complete, live R4 ragdolls must share
an actual compressive contact in the preceding completed solve. Require
positive normal impulse and inward relative normal speed at least that of
a free fall through the 1.74 m standing height, sqrt(2 × 20 × 1.74)
m/s. The normal points from the peer toward the body. Preserve both
contact reports and require the reciprocal member pair. Reject stale,
missing, cut, sleeping or retired participants. A load against the
floor, the player or the same actor cannot trigger H1. Use no gap, actor
index, fixture height, global origin or test step as input to the rule.

**Response.** At the next turn form one six-degree-of-freedom mass and
momentum representation per involved actor from the live bodies, as for
S2. Solve compressive normal impulses on their loaded interface points
and directly supporting static faces using projected Gauss–Seidel.
Require a fresh surface check for every included static constraint.
Use the same 16 velocity iterations as the project. Apply equal and
opposite impulses at one common world point per dynamic contact. Resolve
pressure against a confirmed floor through its normal only. No added
friction, restitution, position bias, direct transforms, force limit
fitted to a run, carried state, saved data or presentation dependency.
Write back one rigid change of momentum per affected assembly, retaining
internal motion. Audit the actual linear and angular response and reject
a net energy gain. At most 16 resident assemblies and 960 constraints
in temporary workspace. No partial result on overflow.

**Stop.** First compare two fresh cold M controls to the stopped cold
records. Then M/H1/H1/M, stopping on the first failure. Confirm every
unchanged row through first eligibility, match all new rows on repeat,
and apply the same motion, sleep, wake and withdrawal checks. Only a
passing cold pair permits repeating the full sequence with the three
reference responses. No alternate parameter set or second response
in this trial. Neither construction C nor registration R is eligible.

## Results of the separate reference checks

**Both isolated cases passed twice.** The unchanged controls still fail.
These are trial definitions only. The physical response after the
qualifying contact is intentionally different. There is no permission
to replace a live world's reference or to change its persistence format.

| Local case | Original first rejection | Corrected result in the engine | Independent check from the stored poses |
|---|---|---|---|
| Flat | None | 35.054 mm at step 26 | 35.053 mm |
| Translated attack | 82.121 mm at 59 | 75.444 mm maximum, left ankle at 55 | 75.430 mm peak using double precision throughout. The original failing step now measures 58.267 mm using the captured pins. |
| Cold ledge | 466.266 mm at 19 | 36.350 mm ankle at 17. Maximum 70.892 mm at the left hand on the push at 524. | 36.351 and 70.892 mm |

S2 changed four of the original 3,626 common rows. They were exactly
the loaded actor's steps 55–58. All earlier rows, all flat observations
and the other actors matched. The first impulse was 14.858 N·s at
−0.419 m/s and 35.440 kg effective mass. Three responses used six
surface rays and 90 central or angular impulse calls. Kinetic energy
fell by 12.280 J across those responses. The corrected pair matched
6,764 authoritative rows, 727,385 contact occurrences and 1,684 steps.
Independently rebuilding the pins checked 94,304 joint distances.
Each of the eight pelvis drops was between 118.9 and 128.5 mm.

E2 first changed the idle actor on step 13. Only that actor changed
through step 18. Compared with E1, only the crawl changed during
settling, beginning at step 161. Forty-six secondary checks confirmed
the same box, then a real withdrawal still released the body. The eight
loaded responses used 9 edge and 18 pin rays, 240 impulse calls and
removed 41.064 J. The pair matched 3,382 rows, 325,737 contacts,
842 steps and 47,152 independent joint distances. The four drops were
138.49, 137.01, 126.46 and 118.74 mm. All 60 members were asleep at
the settle checkpoint in each room.

The [two-camera sheets](../issues/zombie-ragdoll-stability/README.md#disabled-reference-checks-2026-12-18)
matched each headless history, including both failed endpoints. A
corrected ankle can still drive part of a boot through the ground.
Joint separation and penetration measure different distances.

The offline reader projects all 160 transferred left-foot points into
the recorded body pose and checks that every point lies over the top
face. The table gives the deepest point below that face in mm. It
measures collision geometry, excluding the visual mesh and solver
margins. These values are independent of the 80 mm joint limit.

| Case and completed step | Original M | With support response |
|---|---:|---:|
| Translated attack, 58 | 125.939 | 61.431 |
| Translated attack, 62 | Stopped at 59 | 121.564 |
| Cold ledge, 15 | 41.061 | 80.340 |

The ledge response **increased** penetration on that step. Neither
correction establishes ground clearance. Rest outside the frame,
the separate crawl, reloading and player approval remain open.

## Ten-room reference stop

With S2 and E2 both selected on original M, a read-only replay matched
**27,482 prior rows** and the complete failing witness. This includes
the original release checks for all eight completed rooms. Each room
completed 482 settling steps, 240 steps following the push and 120
following withdrawal, including the severed case. All 32 measured
pelvis drops exceeded 113 mm. Stored server poses and transfer pins
also yielded 373,848 independent joint checks in those eight rooms.
That total includes 4,210 detached joint samples in the severed room.

| Room | Peak engine gap in mm | Location of peak |
|---|---:|---|
| Flat | 35.054 | Left foot, 26 |
| Far origin | 75.444 | Left foot, 55 |
| Slope | 34.034 | Left foot, 14 |
| Stairs | 44.227 | Spine, 484 |
| Rubble | 64.513 | Right foot, 72 |
| Corner | 38.321 | Left foot, 48 |
| Ledge after previous rooms | 35.153 | Left foot, 14 |
| Severed | 36.931 | Left foot, 16 |
| Elevated pile | **95.692, rejected** | Left ankle, 51 |
| Ground pile | Unreached | No claim |

In both runs the responses also affected rubble. Nine trapped supports
and five edge contacts triggered impulses there. Far origin had three
trapped supports. The sequential ledge had seven edge responses and 29
secondary support confirmations. No other room triggered a response
before the stop. Those counts describe where the policy acted. They do
not demonstrate equivalent motion in the affected rooms.

At the elevated pile stop, slot 4, generation 164, the previous left
ankle gap was 76.350 mm. The new foot and shin anchors were 815 and
724 mm **above** the floor. The foot touched its own pelvis and another
actor's head. Its shin also contacted a second actor. Neither S2 nor
E2 applied an impulse in this room. The first severe crossing came
after 6,787 complete steps. Current and direct poses agreed, while the
scene was one publication behind. No step after the violation qualified.

Cold pile M used neither response. It repeated 438 preceding rows and
a **93.709 mm right knee gap** at step 53, also slot 4. The previous
step was 75.399 mm. In both histories the first loaded pair exceeding
the H1 trigger was slots 1 and 2 at step 38. Their measured inward
speed was about 11.3 m/s. The different first violations are evidence
of two distinct histories. Comparing their peaks would mix different inputs.

## Impact delivery and the engine's own speed limit

The first H1 implementation reached step 41 with all **338 preceding
records identical**. The first eligible contact at 38 had no residual
pair pressure after resolving the supports. The next loaded pair,
slots 0 and 3, required a nonzero response. The driver rejected that
turn before completing it. A replay changed only failure diagnostics
and matched the same 338 rows. The rejected step cannot count as a
completed heavy response or as evidence for safe joints.

The right thigh of generation 131 was spinning at 36.285 rad/s.
The request would have produced 51.205 rad/s. The engine delivered
47.124 rad/s along the same axis. The angular momentum discrepancy
was 0.3711 against a 0.0157 numerical error bound. The other members
did not show this loss. The actual engine settings read by the fixture
are 500 m/s and 47.12389 rad/s. They are never overridden.

Complete H1 delivery under those same physical limits. For each member
with velocity v and proposed change d, use the largest fraction t in
[0, 1] satisfying |v + t d|² ≤ limit², separately for translation and
spin. Use the minimum over a connected set of loaded pairs, including
its support reactions. A zero fraction delivers no change. This keeps
both sides of each impulse balanced and prevents an independent engine
limit on a single member from injecting a net moment. Record the
limited and blocked counts, first fraction, energy and momentum error.
Keep the first 338 rows exact, the same contact projection, the same
engine limits and the original rejection guard. Stop on the first
failure of that bounded response. No parameter sweep.

## H1 result and stopping decision

**Rejected.** Both fresh controls and the opening M reproduced the
right knee failure at step 53. On the bounded H1 run, all 338 prior
rows matched. The first delivered response was on step 41, slots 0
and 3, at 73.1954% of the projected pressure. The original knee
crossing was absent. The largest completed distance before the new
failure was 76.087 mm, right knee at 51, from 7,672 independent checks.

On step **68**, slot 4, generation 164, the right hand and forearm
anchors measured **143.099 mm** apart. The scene and previous solve
measured 51.444 mm. The independent current and direct measurements
both give 143.0994 mm. The witness contains 211 contact occurrences
for this actor. Its right hand alone has 109, across all 16 pieces.

| Opposing actor and member | Hand contacts |
|---|---:|
| Slot 5 left hand | 51 |
| Slot 7 hips | 49 |
| Slot 7 left thigh | 9 |

The timing matters. At step 67 the hand had 37 contacts, all against
slot 5. Other members already touched slot 7, whose hips were moving
down at 17.88 m/s. The additional hand contacts are in the first
already unsafe solve. A policy based on that completed hand packet
cannot protect the same solve. This does not establish that the number
of pieces caused the failure. No piece, joint or impulse was removed
to pass the check.

The H1 run examined 20,283 points, including members beyond the one
that stopped ordered recording. It identified 316 loaded entries.
Fourteen jobs processed 20 pair occurrences and 223 constraint rows
(55 peak) with 147 floor probes. Seven responses used 480 member
impulse calls. Of 21 limited participant deliveries, 16 had no speed
capacity left. Total measured kinetic work was −8,915.8 J and peak
momentum error was 0.0000648. Passing the momentum audit did not
establish safe articulation.

**Stop at that solve.** No second H1 run, closing M, new impact rule,
ground pile, combined construction and registration test, route or
scored attempt. Preserve the two separate support improvements and
the rejected H1 evidence. The open design problem is load transfer
while the engine solves contacts and joints together. Before a new
implementation, demonstrate on this exact contact history how that
stage can bound separation on the first loaded solve. Treat a new
contact or workload policy as a separate decision. Keep this gate
closed until the whole original sequence and outstanding interaction,
visual, persistence and cost checks pass.

## Measured cost

**Cost remains inconclusive.** The first two controls differed by
28.88 ms across 902 turns for the ankle check, 1.40 ms across 20 for
the ledge and 7.32 ms across 54 for the pile. Opening and closing M
varied too. In execution order S2 took 15.56 ms longer than its
opening M and 37.64 ms less than its closing M. E2 took 4.39 and
12.70 ms longer than the corresponding M. Its first-use cost alone
varied by 15.26 ms between trials. Neither fix has established
non-regression. H1 failed safety and has only one measured rejection.
None of these observations qualifies a complete 3 ms game step.

### Same input windows

Seed 1703, original construction and registration, Steam Godot 4.7.2,
60 Hz, AC and Legion Quiet Mode, separate processes on a private
desktop. Inputs were checked before and after each run. Each elapsed
interval covers the turn through the world's completed physics read.
Admission, transfer and immediate wake checks can be inside it. Final
row comparison and recording follow the interval. No graphics pass
runs in these timings. Camera runs only establish visual evidence and
world parity.

The first two M rows measure variation. The remaining rows are in
execution order. Each window ends at the original failure, including
the failing solve. This gives **902** turns for flat plus translated,
**20** for cold ledge and **54** for cold pile. H1 stopped before its
second run and the closing M. Later contacts differ by design. A shared
input window does not imply identical downstream work.

Read each receipt as `20261218T` followed by the table suffix.
Main and sampled worker CPU come from thread counters. The Windows
timer is coarse. A displayed zero can coexist with nonzero cycle
counts. CPU totals overlap elapsed time. Net values are changes in
engine bytes and live object count inside the measured intervals.
They cannot count every temporary allocation. Peak working set includes
the observer. The engine's own peak was at most 153,547,676 bytes.

| Case | Receipt suffix | Elapsed ms | Main / workers ms | Main / workers Mcycles | p99 / max ms | >3 ms | Net bytes / objects | Peak MiB |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Ankle M₁ | `105333891693Z` | 551.30 | 625.00 / 1078.13 | 1129.76 / 1689.59 | 1.583 / 62.201 | 2 | 12739264 / 1497 | 213.80 |
| Ankle M₂ | `105352960490Z` | 580.18 | 484.38 / 703.13 | 1169.44 / 1832.44 | 1.957 / 72.786 | 4 | 12775732 / 1497 | 212.76 |
| Ankle M | `105415376564Z` | 517.37 | 406.25 / 359.38 | 1040.50 / 1563.60 | 2.320 / 70.995 | 6 | 12775732 / 1497 | 212.27 |
| Ankle S2 | `105432534601Z` | 532.93 | 484.38 / 671.88 | 1082.95 / 1574.56 | 1.816 / 75.686 | 2 | 12738904 / 1497 | 214.55 |
| Ankle S2 | `105453282802Z` | 507.13 | 375.00 / 515.63 | 1021.61 / 1492.89 | 1.975 / 66.022 | 5 | 12775372 / 1497 | 212.29 |
| Ankle M | `105511898154Z` | 544.77 | 500.00 / 687.50 | 1093.36 / 1646.91 | 2.279 / 61.153 | 8 | 12775732 / 1497 | 212.36 |
| Ledge M₁ | `105535943102Z` | 86.54 | 93.75 / 78.13 | 194.05 / 93.13 | 70.272 / 70.272 | 1 | 7044840 / 802 | 212.20 |
| Ledge M₂ | `105550628164Z` | 85.14 | 78.13 / 0.00 | 196.97 / 91.17 | 71.073 / 71.073 | 1 | 7067212 / 802 | 212.01 |
| Ledge M | `105612220886Z` | 75.59 | 78.13 / 46.88 | 176.08 / 80.54 | 62.387 / 62.387 | 1 | 7067212 / 802 | 212.88 |
| Ledge E2 | `105627713711Z` | 79.98 | 78.13 / 78.13 | 187.12 / 86.77 | 66.495 / 66.495 | 1 | 7044744 / 802 | 213.01 |
| Ledge E2 | `105645779187Z` | 94.58 | 62.50 / 0.00 | 202.29 / 88.66 | 81.757 / 81.757 | 1 | 7067116 / 802 | 212.73 |
| Ledge M | `105702109260Z` | 81.88 | 93.75 / 0.00 | 182.50 / 82.73 | 68.287 / 68.287 | 1 | 7067212 / 802 | 212.26 |
| Pile M₁ | `105016456550Z` | 177.54 | 109.38 / 93.75 | 374.31 / 442.19 | 119.209 / 119.209 | 2 | 12684800 / 1493 | 223.95 |
| Pile M₂ | `105032631155Z` | 184.85 | 140.63 / 203.13 | 385.02 / 340.52 | 138.728 / 138.728 | 1 | 14736012 / 1493 | 219.71 |
| Pile M | `105058339144Z` | 227.87 | 234.38 / 453.13 | 504.86 / 497.57 | 165.816 / 165.816 | 1 | 14736012 / 1493 | 219.97 |
| Pile H1 | `105112980055Z` | 185.69 | 140.63 / 0.00 | 387.91 / 413.78 | 131.878 / 131.878 | 1 | 12675464 / 1494 | 223.27 |

### Changed work through completion or rejection

Wake and withdrawal columns show the flat and translated times in
that order when there are two rooms. S2 and E2 probe and response
timers accumulate whole microseconds per call, so the sums are lower
bounds. They exclude the E2 sleeping review and solver work that the
outer interval includes. H1 timers include scan and projection work.
Contact tests count examined foot entries for S2 and E2, all eligible
packet entries for H1. The H1 count of 69 measured turns includes the
rejected turn. It completed 68.

| Case | Steps | Elapsed ms | µs/step | p99 / max ms | >3 ms | Wake ms | Withdrawal ms | Contact tests | Probe / response µs |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Ankle S2 | 1684 | 863.36 | 512.7 | 1.902 / 75.686 | 5 | 77.94 + 94.88 | 59.20 + 50.46 | 15941 | 948 / 133 |
| Ankle S2 | 1684 | 812.94 | 482.7 | 1.983 / 66.022 | 7 | 79.93 + 83.94 | 57.47 + 55.48 | 15941 | 870 / 120 |
| Ledge E2 | 842 | 509.47 | 605.1 | 1.916 / 66.495 | 2 | 142.76 | 56.33 | 9254 | 886 / 583 |
| Ledge E2 | 842 | 542.10 | 643.8 | 2.833 / 81.757 | 8 | 146.35 | 53.57 | 9254 | 606 / 534 |
| Pile H1 | 69 | 228.95 | 3318.1 | 131.878 / 131.878 | 7 | — | — | 20283 | 141.2 / 1920.3 |

* S2 opening turns together took 130.32 and 116.51 ms. The windows
  from translated steps 55 through 59 took 4.338 and 3.694 ms,
  compared with 3.759 and 3.658 ms for the surrounding M runs.
* E2 opening turns took 66.49 and 81.76 ms. The windows from steps
  13 through 19 took 5.162 and 5.487 ms, compared with 5.566 and
  5.119 ms for the surrounding M runs. All failed controls stop before
  withdrawal. Their cost after the failure is unknown.
* H1 admission took 131.88 ms. Steps 41 through 53 took 18.419 ms,
  compared with 25.349 ms in the opening M. H1 changed trajectories,
  contacts and the failed endpoint. Its 19,613 recorded contact
  occurrences compare with 10,749 before the earlier M rejection.
* Each active rig owns one contact array. A filled 960-entry packet
  was already illegal. Reserving 959 legal entries and compacting
  bounded indices leaves the observer at 108,808 bytes per rig,
  below the original 108,824-byte bound. The two foot records occupy
  208 inline bytes. The single H1 scratch frame occupies 73,160 bytes
  on the stack, only on qualifying work. Additional rays, engine
  collections and contact processing still cost time and allocations.
  No gross allocator or GPU performance claim follows.

## Reproduction

From `TerraForest` with the local Python 3.15 toolchain, verify the
recordings **offline**. No saved game, window, change to power policy
or simulation launch is required. The check fails if either success
or rejection is missing. A successful audit means the recorded outcomes
are reproducible. It cannot turn a failed physical case into a pass.

```powershell
py -3.15 -B tools/analyze_resident_ankle.py --check
py -3.15 -B tools/analyze_resident_ankle.py --reconstruct 20261218T105432534601Z 20261218T105627713711Z 20261218T060633837496Z 20261218T105112980055Z
py -3.15 -B -m unittest discover -s tools -p "test_*resident*.py"
py -3.15 -B -m unittest discover -s tools -p "test_godot_launch_policy.py"
py -3.15 -B tools/analyze_resident_contacts.py --check
```

[Receipt checks](../tools/run_resident_ankle.py) ·
[Offline reader](../tools/analyze_resident_ankle.py) ·
Contact fixture (`resident_contact_cases.gd`) ·
Isolated cameras (`resident_ankle_views.gd`) ·
Support response (`resident_ankle_support.hpp`) ·
Impact response (`resident_actor_impact.hpp`) ·
World owner (`resident_world_binding.hpp`)

### Receipt ledger

All IDs below are UTC on 18 December 2026. The receipt, command,
source hashes and power samples live at `reports/checks/<ID>/run.json`.
Raw failures stay failures. The source of a replay is its receipt's
`reference` field. The reader checks the digest and reads archived
recordings in place.

| Evidence | IDs or table above |
|---|---|
| Final S2 and E2 | Six rows each in the same-input table, two M controls followed by M / trial / trial / M |
| Original matrix with S2 only, stopped on the ledge | `20261218T054243697428Z` |
| Earlier E1, failed settling | `20261218T055522288977Z` |
| S2 and E2 in sequence, first pile stop and exact repeat | `20261218T060633837496Z`, `20261218T060807105052Z` |
| Cold M pile, controls before H1 | `20261218T060926342336Z`, `20261218T060940555994Z` |
| First H1, rejected delivery and measurement-only replay | `20261218T104539167819Z`, `20261218T104744187648Z` |
| Bounded H1 | Four pile rows in the same-input table, two controls followed by M / H1 and stop |
| Isolated far M / S2 | `20261218T061019995479Z`, `20261218T061040626841Z` |
| Isolated ledge M / E2 | `20261218T061146148595Z`, `20261218T061204364771Z` |
| Invalid early ledge diagnostic | `20261218T054542184597Z`, script error and timeout. No physics conclusion. |

The engine may enumerate direct contacts in different order. Each
completed direct point is matched to its full authoritative record
including the opposing member, shape indices and multiplicity. Keep
the reversible ordering evidence. Raw order differed in 2,631 solve
rows on the final S2 repeat, 490 on E2 and 5,609 in the sequential
repeat. The game-facing records still matched byte for byte. Across
the final library and the older camera captures all 6,764 and 3,382
game-facing rows also matched. The comparison cannot certify image
equality across other builds.

### Archived launch conditions

The original runner required a matching engine, private library,
meter, saved input hashes, idle runtime slot and AC in Quiet Mode.
The [storage ledger](DEVELOPMENT_RETENTION.md#joint-safety-replay-2026-12-18)
records the output bounds. Both pile comparisons stopped. Keep them
closed. No combined candidate or H1 route is approved.

Keep the verified
`resident-physical-record-<ID>.archive.json` manifests, the
`resident-joint-*-20261218.archive.json` stage manifests and their
chunks under `reports/retained_artifacts`. The final record
`resident-joint-review-20261219.archive.json` preserves the implementation,
the camera sheets and the comparison receipts together. All evidence is
local. The original physics and installed libraries remain unchanged.
