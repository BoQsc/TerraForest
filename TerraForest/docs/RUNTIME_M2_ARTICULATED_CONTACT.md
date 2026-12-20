<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 articulated contact solver

20 December 2026 · [Game contract](RUNTIME_M2_PHYSICAL_CONTACT.md) · [Previous solver](RUNTIME_M2_JOINT_CONTACT.md) · [Fixed-rotation counterexample](RUNTIME_M2_JOINT_ROTATION.md)

**Archived experiment.** Only the offline evidence checks are in Git.
The private build, solver sources and local recordings stay outside the game.

## Outcome

**Reject the solver. Close the private-engine investigation.** The
eight-actor drop failed earlier than the original. The ordinary ground
pile failed exact replay. The one-head test completed twice and exercised
partial wakes. The two ground variants already had different positions
before the impulse. Neither safety nor the 3 ms budget is established.

| Check | Original response | Articulated response | Decision |
|---|---|---|---|
| Elevated pile | Right knee 93.709 mm at step 53 | Right wrist **101.585 mm at step 41** | Failed the strict 80 mm limit. Stopped the cell. |
| Ground pile | Completed, peak 36.578 mm | First run 64.186 mm. Repeat differed at step 51. | Failed exact replay. No closing control or retry. |
| Single-head wake | Right wrist 173.243 mm at step 1,037 | Two complete runs, peak 64.186 mm. Six partially active steps. | Wake and rejoin verified within this test. Earlier divergence prevents a paired wake attribution. |

Use [stock Godot and bundled Jolt](RUNTIME_IMPLEMENTATION_PLAN.md#stock-physics-boundary).
No custom solver, private runtime, fallback registration or new collision
rule enters the game. Keep the offline work for diagnosis. The temporary
engine and compiler were removed. Normal play, the Steam installation
and Legion Quiet Mode are unchanged. This was an unscored safety
experiment. M2 has used **one of two attempts**, with zero routes
qualified. The combined collision test and last attempt stay closed.

[What failed](#what-failed) · [Wakes](#partial-wakes) · [Geometry](#independent-geometry) · [Timing](#measured-cost) · [Checks](#offline-verification)

## Decision before running

Use one bounded, disabled solver in one private build. The goal is to
remove the two kinds of failure observed in recorded poses. In the
elevated reference the knee gradually opened from 21 to 94 mm during
contact with the actor underneath. During support withdrawal in the
single-head reference, a wrist opened from 0.2 to 173 mm in one step
at low speed. The previous solver kept the pins close but allowed
a 431 mm hand jump and deep overlap with the torso.

1. Keep the original shapes, mass and inertia, physical joints,
   exceptions, contact callbacks, 60 Hz update, CCD and sleep policy.
   Use the existing active forest. The island owns all active edges
   including contacts on a newly woken singleton. No propagation
   across a sleeping joint. Use the existing worker completion barrier.
2. Keep the engine's simultaneous iterative velocity solve, with one
   warm start, accumulated normal impulse, friction budget and angular
   limit response per applicable constraint. Validate the direction of
   deep contacts against the opposing support of the same two pieces
   before using those rows. Keep original contact deliveries. Invalidate
   incompatible warm impulses. No extra velocity pass or impulse.
3. Keep the 16 velocity and 8 position iteration budget. Use a native
   first position pass and switch strained islands to an articulated
   solve within the remaining passes. Compute both translations and
   rotations. Reuse the pin factorization for the angular limits,
   self contact, actor pairs and actual slab support. Apply one common
   step length per island and re-evaluate geometry after rotation.
   Never apply a final translation-only patch, tune by scene or body,
   or use the game's 80 mm rejection limit as a solver parameter.
4. Work on the recorded failures and synthetic equations first. Check
   pin closure, one and two active trees, both self-contact cross
   terms, mass and inertia, non-tensile reactions, no duplicate
   response, angular displacement, contact direction, partial
   components and the collision geometry that made a fixed-angle
   hand correction impossible. Failure blocks the live trial.

## Fixed comparisons and stops

* Run two fresh unchanged Steam controls for each standard pile.
  In the same private engine run two unchanged controls, then one
  unchanged control, two identical treatments and a closing control.
  Repeat that private schedule for the independent single-head impulse.
  Preserve the known reference knee and wrist stops. The ordinary
  ground control must still complete. Check raw and canonical row
  differences separately, handoff, first change and engine identity.
* Keep the original direct-state, generation, motion, contact, sleep,
  wake, withdrawal and per-step joint checks. All 120 bodies must sleep
  by the checkpoint at 722 observations. Push every Spine2 once,
  then lower the slab after 240 steps and observe 120 more. Every
  pelvis must descend over 60 mm. The independent single-head stimulus
  must wake exactly the intended member immediately and exercise
  partial and rejoined components. Check all 121,184 raw gaps on each
  full recording, the floor, hand motion, overlap, angular limits and
  changed downstream contacts. Reject any gap at or above 80 mm.
* Stop a comparison on its first genuine treatment failure. Continue
  independent rooms, skipping a duplicate failing settle prefix.
  Never rerun to get a kinder history. An engine error or unmatched
  repeat blocks acceptance. Keep the build and solver fixed. No
  construction or registration changes, fallback model, visible
  session, scored run, commit or normal enablement.
* Measure complete steps and solver work separately under Legion Quiet
  Mode on AC. Report opening, ongoing distribution and overruns, CPU,
  work counts, memory and allocation evidence. A headless room has no
  rendered GPU work. The previous [time accounting](RUNTIME_M2_JOINT_CONTACT.md#extra-solver-work)
  still leaves 67 and 107 elevated steps over 3 ms after crediting
  every measured added interval. This test cannot clear the integrated
  budget. Preserve the final M2 attempt.

## Implementation

Only the private engine ran the new code. The build recipe (`build_joint_solver.py`)
added instrumentation and hooks to seven Jolt files and the Godot Jolt
server adapter in that disposable copy. It required an internal iteration
barrier. It could not ship through the existing game API.

* Active graph (`joint_active_jolt.hpp`) reconstructs the awake
  parent edges and accounts for free ends and singletons. Each component
  has one root. A joint to a sleeping member does no work.
* Joint equations (`joint_island_core.hpp`) factor the linearized
  pin constraints with inverse mass and world inertia. A constraint
  on two endpoints in one tree includes both cross terms. Two trees
  receive equal and opposite reactions. Internal loads preserve the
  centre of mass. Only real support can lift the island.
* Contact direction (`joint_island_support.hpp`) checks deep
  manifolds against opposite supports on the same pieces, before the
  native velocity solve. A reversal would invalidate the incompatible
  warm impulse. The live trials never selected a reversal.
* Island solve (`joint_island_jolt.hpp`) uses Jolt's own cone,
  pyramid and twist clamps. It keeps all 16 velocity iterations. After
  the first native position iteration, a gap, angular correction times
  radius, or penetration beyond slop can trigger a coupled solve.
  The trigger is the engine's 20 mm slop. Each of the remaining seven
  slots can evaluate a bounded rotation and translation, then halve
  the proposed correction at most twice. A trial must reduce summed squared
  residuals without increasing the largest. Rejected trials write
  nothing. A stall skips further corrections in that position solve.

Before launch, 928 equation checks (`m2_joint_island_spec.cpp`)
covered 240 floor, 240 two-tree, 224 self-contact and 224 angular
cases. The saved-pose check (`check_joint_island.py`) found
opposite supports at 4.639 mm for the historical wrist contact
reported at 447.954–448.477 mm. The corresponding knee witness was
692.651 mm opposite a 42.543–42.650 mm contact. A static 74° shoulder
swing in the old torso frames left at least 106.488 and 83.622 mm of
hand clearance with the arm above the slab. This demonstrates room
for a pose with those constraints. It proves no dynamic path through
other actors. Neither the witness nor the pose entered the game.

## What failed

Nineteen protected headless processes ran on AC in Legion Quiet Mode.
The four Steam runs and fifteen private runs used the same game inputs.
Both Steam controls in each ordinary room and all three unchanged
private controls agreed on decoded results, including the failed knee
witness. Raw contact enumeration differed on 37 drop and 4,082 ground
records between the Steam and private source streams. The comparison
retains every occurrence and checks ordering separately. The one-head
test had four private controls, including the closing control.

**Drop.** The first change was the pelvis of actor 0 on step 9.
The first contact packet changed on step 10. Actor links changed on
step 38. On steps 40 and 41 the right forearm of actor 3 had three
points against the head of actor 1. Its right hand had no direct
points. The wrist gap rose from 0.00046 mm to 101.58478 mm in one step.
The game measured 101.58522 mm from its own anchors. Both reject.
The failed wrist exceeded its swing and twist limits by 36.37° and
8.91°. Exactly one island was selected in the last step. It stalled
without accepting a correction. The peak gap was already present
after the first position pass and remained at exit. The solver found no
common step that passed both acceptance tests within its bounds. The deepest
floor intrusion was 140.931 mm at the left foot of actor 1 on step 31.

**Ground.** The first run completed and all 120 members slept by step
378. The repeat matched 425 canonical records before the pelvis X
coordinate of actor 7 changed at byte 84 of the step 51 record.
There were 19 earlier enumeration changes, starting at step 19.
All of those records still matched after sorting. The stored failing row changed 228 bytes. Velocity, activation
flags, contact packet, operation counts and recorded residual peaks
still matched. Pelvis displacement differed by 1.937 µm, and the
largest origin difference was 11.143 µm at the left foot. This is a
real pose mismatch. The evidence cannot identify a worker or specific
arithmetic operation as its cause. Replaying until success would hide it.

The independent single-head comparison remained meaningful because
the first ground trajectory had passed the sleep checkpoint. Its input
differs only at step 722. The two unchanged source runs shared 5,787
records before that change. The two **treatment source streams** already
differed at step 51, actor 7, pelvis Y, byte 88. This second difference
was 0.160 µm at the pelvis and 2.441 µm at the right foot. Even though
the peak gap was identical, first full sleep changed from step 378 to
329. Treat their later differences as separate observations.

| Common actor records | Compared | Different poses | Changed packets | Changed contact feature multisets | Changed actor links | Changed sleep flags |
|---|---:|---:|---:|---:|---:|---:|
| Drop | 331 | 66 | 64 | 62 | 9 | 0 |
| Ground | 8,656 | 8,586 | 8,578 | 8,567 | 8,034 | 1,200 |
| Single head | 8,302 | 8,232 | 8,224 | 8,213 | 7,686 | 663 |

Counts compare each original private source with the first treatment.
Handoff matched. In both ground variants, the first pose changed at step
7, actor 1. The first changed contact arrived one step later. In the
complete ordinary ground comparison, deliveries rose from 1,145,709 to
1,237,935. Actor-to-actor deliveries rose from 208,180 to 388,058,
self contacts fell from 484,094 to 414,190 and floor contacts fell
from 453,435 to 435,687. No claim of equivalent gameplay follows.

## Partial wakes

All three completed treatments checked all 121,184 joint distances
per run. At the end of 722 observations all 120 members were asleep.
The ordinary push woke all 120. The separate impulse was exactly
1 N·s along X to the head of slot 6. The immediate velocity check
covered all members. No other member received that initial impulse.

| Step | Awake members per actor, slots 0 through 7 | Active pins | Components | Singletons |
|---:|---|---:|---:|---:|
| 722 | 0 0 0 0 0 10 15 2 | 14 | 13 | 12 |
| 723 | 2 0 0 0 0 14 15 6 | 30 | 7 | 4 |
| 724 | 4 0 0 0 0 15 15 8 | 37 | 5 | 1 |
| 725 | 6 0 0 0 0 15 15 12 | 43 | 5 | 1 |
| 726 | 13 4 0 0 0 15 15 14 | 48 | 13 | 9 |
| 727 | 15 6 0 0 0 15 15 15 | 60 | 6 | 0 |
| 728 | 15 15 0 0 0 15 15 15 | 70 | 5 | 0 |

All active components were complete at 728. Everyone slept again
at 784. Both treatments agreed on canonical output, traversal, 27
singleton occurrences and 32 contacts on free ends. Occupancy counts
agreed on all 1,082 steps. Registration order is a separate index and
six slot assignments were consistent with the activity counts alone.
The per-slot table uses the game's direct state. After lowering the
support by 120 mm at 962, all 120 were active at 966. Every pelvis
descended over 60 mm. Minimum drops were 115.708 mm in ordinary ground
and 116.504 mm in the one-head test. At the reference wrist failure
the new gap was 0.775 mm. The earlier trajectory had changed and the
support safeguard never reversed a live normal, so this cannot be
credited to the direction check.

## Independent geometry

The geometry reader (`check_joint_surface.py`) used the
recorded convex pieces (`m2_joint_surface_spec.cpp`)
independently of delivered contacts. It screened 7,028 non-neighbour
body pairs per complete step, including every actor pair, with 360
convex pieces per room. It covered 61,551,224 body pairs across eight
fresh and three earlier source streams. The sweep excludes incomplete
steps. The explicit stopped witness above covers the failed actor.

These are intervals in millimetres for the greatest required
separating translation of an individual convex piece pair in each
category. A support projection bounds it above. An inner hull of actual
point differences bounds it below. An interval near zero gives no
positive clearance guarantee. The motion column uses the maximum
one-step travel of any authored hand vertex. A vertex can travel
farther than the body's origin when it rotates.

| Recording | Complete steps | Other self | Between actors | Hand and hips | Hand and torso | Max hand travel |
|---|---:|---:|---:|---:|---:|---:|
| Original drop | 53 | 52.565–52.566 | 54.800–54.804 | 0 | 1.969–1.970 | 326.724 |
| Trial drop | 41 | 61.702–61.703 | 29.875–29.876 | 0 | 0 | 227.293 |
| Original ground | 1,082 | 39.025–39.026 | 23.116–23.117 | 20.774–20.775 | 0.721–0.722 | 133.265 |
| Previous ground | 1,082 | 246.074–246.086 | 30.064–30.079 | 96.090–96.091 | 154.773–154.774 | 624.606 |
| Trial ground | 1,082 | 47.362–47.384 | 24.794–24.795 | 20.870–20.871 | 3.440–3.441 | 162.222 |
| Original head | 1,037 | 39.025–39.026 | 24.750–24.751 | 20.774–20.775 | 0.060–0.061 | 133.265 |
| Previous head | 1,082 | 240.273–240.274 | 31.386–31.414 | 90.890–90.891 | 160.223–160.234 | 470.770 |
| Trial head | 1,082 | 33.956–33.957 | 23.607–23.608 | 20.829–20.830 | 2.820–2.821 | 162.222 |

In the old hand windows, steps 762–767 and 1,017–1,022, actor 4's
right hand origin travelled 0.056 and 0.845 mm in total in the new
recordings. The largest single vertex movement within the windows was
0.056 and 0.934 mm. The prior deep hand overlap and jump did not recur
in these runs. The new ordinary ground result still shows more hand
overlap and motion than the original. It took a different path.
Appearance, boot clipping and visual acceptance remain open.

Reconstruct the parent and child joint frames from the recorded
transfer and the two body poses at every complete step. Compare cone
swing or independent pyramid components and local X twist with the
[authored spans](../addons/characters/runtime/zombie.gd). Count a
sample once per channel above one degree of excess for diagnosis.
This threshold grants no new allowance.

| Recording | Angles checked per channel | Swing excess peak ° | Twist excess peak ° | Swing over 1° | Twist over 1° |
|---|---:|---:|---:|---:|---:|
| Original drop | 5,936 | 32.26 | 21.63 | 725 | 446 |
| Trial drop | 4,592 | 36.94 | 28.51 | 338 | 261 |
| Original ground | 121,184 | 18.30 | 22.92 | 3,508 | 2,184 |
| Trial ground | 121,184 | 22.89 | 20.30 | 5,919 | 4,056 |
| Original head | 116,144 | 18.30 | 22.92 | 3,635 | 2,386 |
| Trial head | 121,184 | 22.89 | 20.30 | 5,960 | 4,080 |

## Measured cost

The trial does not qualify as a speedup or a correctness fix. On
ordinary ground the unchanged private runs averaged 0.964–0.995 ms
per step after admission. The complete trial averaged 1.156 ms with
37 steps above 3 ms. Post-admission p99 was 3.911 ms, within the
noisy reference range. The changed trajectory and rejected repeat
preclude a like-for-like speed estimate. Both single-head trials
missed the budget too. Opening alone took 101.902–165.807 ms across
all processes. These cold room times include work beyond the solver.
They are diagnostic measurements of the fixture. They cannot qualify
the whole game.

### Solver work

Counts are cumulative for the first treatment per room, including a
stopped solve. A stall occurs when all three bounded candidates fail.
A selected island can accept earlier steps and later stall. Unresolved
means a last-pass residual above the 20 mm selection threshold.
Rotations count angular corrections, and point and vertex counts
include repeated visits.

| Case | Active frames | Island visits | Selected | Accepted steps | Stalls | Unresolved | Rotations | Contact points visited | Vertices visited | Deep manifolds checked |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Drop | 42 | 329 | 58 | 65 | 54 | 53 | 870 | 12939 | 84443 | 153 |
| Ground | 580 | 1389 | 659 | 351 | 625 | 602 | 16999 | 599772 | 13756400 | 7729 |
| Head | 468 | 1187 | 677 | 341 | 643 | 631 | 17943 | 540022 | 12445080 | 5947 |

Observed interval totals are milliseconds over each available trace.
The final duration column is the largest per-step sum for preparation,
screening and solving. Worker intervals can overlap. They cannot be
subtracted from elapsed time as observed savings. The last column
shows post-opening misses, then a deliberately generous calculation
crediting every aligned solver interval, then crediting the sum of all
binding and guard intervals to the smallest remaining excesses first.
The latter gives away even opening work. Zero remaining misses in that
calculation promises no real savings. Both full head runs retained at
least one miss even with this credit.

| Case | Run | Steps after opening | Bind | Prepare | Screen | Solve | Direction guard | Peak summed | Misses, aligned credit, all credit |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| Drop | Trial | 41 | 0.355 | 0.218 | 1.346 | 2.502 | 0.105 | 0.191 | 0 / 0 / 0 |
| Ground | Trial | 1081 | 6.194 | 4.150 | 77.479 | 72.597 | 17.424 | 3.471 | 37 / 24 / 0 |
| Ground | Stopped repeat | 51 | 0.433 | 0.350 | 4.417 | 10.978 | 0.461 | 0.564 | 1 / 0 / 0 |
| Head | Trial | 1081 | 4.131 | 2.982 | 56.550 | 65.510 | 11.467 | 3.842 | 36 / 22 / 1 |
| Head | Trial | 1081 | 4.045 | 3.110 | 57.407 | 61.968 | 11.205 | 1.888 | 31 / 25 / 1 |

### Process evidence

Prefix each ID with `20261220`. Steam rows are unchanged. Original
rows use the same private executable as the trial with treatment off.
The comparison covers post-opening steps 1 to N, including an
interrupted solve when present. The stopped repeat is shown separately.
The original head stops at 1,037. Its treatments continue to 1,081
with no extra misses. Source recordings have no replay permutations
by construction. Repeat rows count changed enumeration trailers
against the source of the same kind.

Elapsed, CPU and peak values use the protected fixture clocks.
Cycles combine main and sampled pool totals divided by N. CPU totals
are coarse enough to return zero for a short window. Net engine bytes
and objects cover the same N steps. Gross allocation calls remain unknown. The engine memory high water mark was 146.43–146.48
MiB. The process column covers the whole run. The probe reported
249,832 bytes of fixed storage and 84,528 bytes of named work arrays
per executing worker, excluding compiler stack overhead. No rendered
GPU work was requested.

| Case | Engine | ID suffix | N | Opening ms | Mean ms | p99 ms | Peak ms | Over 3 | Mcycles/step | Main / pool CPU ms | Net bytes / objects | Process MiB | Permutations |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---|---|---:|---:|
| Drop | Steam | `T090045964438Z` | 41 | 119.225 | 0.928 | 4.451 | 4.451 | 1 | 6.41 | 31.25 / 109.38 | 806430 / 222 | 222.88 | 0 |
| Drop | Steam | `T090238970372Z` | 41 | 115.041 | 0.661 | 0.986 | 0.986 | 0 | 5.04 | 0.00 / 62.50 | 806430 / 222 | 220.86 | 41 |
| Drop | Original | `T090415231522Z` | 41 | 113.332 | 0.625 | 2.319 | 2.319 | 0 | 4.81 | 0.00 / 15.63 | 806430 / 222 | 224.18 | 0 |
| Drop | Original | `T090426164922Z` | 41 | 108.243 | 0.666 | 2.399 | 2.399 | 0 | 4.45 | 15.63 / 62.50 | 806430 / 222 | 220.80 | 21 |
| Drop | Original | `T090434616955Z` | 41 | 110.754 | 0.692 | 2.311 | 2.311 | 0 | 4.60 | 0.00 / 78.13 | 806430 / 222 | 221.28 | 30 |
| Drop | Trial | `T090442953659Z` | 41 | 110.174 | 0.765 | 2.843 | 2.843 | 0 | 4.72 | 46.88 / 187.50 | 799014 / 222 | 223.79 | 0 |
| Ground | Steam | `T090321085203Z` | 1081 | 126.927 | 1.058 | 3.784 | 10.059 | 27 | 7.57 | 750.00 / 2187.50 | 1053554 / 224 | 225.71 | 0 |
| Ground | Steam | `T090340383049Z` | 1081 | 113.473 | 1.031 | 3.991 | 6.977 | 46 | 6.57 | 593.75 / 2265.63 | 1053554 / 224 | 224.98 | 3610 |
| Ground | Original | `T090518935636Z` | 1081 | 104.557 | 0.988 | 4.032 | 5.778 | 37 | 6.19 | 828.13 / 2343.75 | 1053554 / 224 | 226.25 | 0 |
| Ground | Original | `T090537360751Z` | 1081 | 112.376 | 0.995 | 3.994 | 35.564 | 29 | 7.91 | 843.75 / 4500.00 | 1053554 / 224 | 226.07 | 4353 |
| Ground | Original | `T090553132258Z` | 1081 | 105.943 | 0.964 | 3.740 | 5.046 | 40 | 6.02 | 734.38 / 1703.13 | 1053554 / 224 | 226.20 | 3689 |
| Ground | Trial | `T090607820060Z` | 1081 | 112.261 | 1.156 | 3.911 | 6.123 | 37 | 8.90 | 1031.25 / 4187.50 | 923378 / 224 | 227.67 | 0 |
| Ground | Stopped repeat | `T090626219851Z` | 51 | 103.124 | 1.249 | 3.401 | 3.401 | 1 | 8.63 | 46.88 / 93.75 | 851182 / 222 | 223.08 | 19 |
| Head | Original | `T090711343954Z` | 1037 | 117.243 | 0.939 | 3.735 | 5.506 | 33 | 5.94 | 671.88 / 1875.00 | 1077554 / 224 | 226.90 | 0 |
| Head | Original | `T090729944820Z` | 1037 | 165.807 | 1.125 | 4.286 | 6.754 | 37 | 7.42 | 906.25 / 2125.00 | 1076402 / 224 | 225.26 | 3700 |
| Head | Original | `T090749357597Z` | 1037 | 117.072 | 0.869 | 3.082 | 4.708 | 14 | 5.42 | 640.63 / 1734.38 | 1076402 / 224 | 225.01 | 3349 |
| Head | Trial | `T090804132348Z` | 1037 | 107.423 | 1.003 | 4.033 | 34.169 | 36 | 7.69 | 750.00 / 2578.13 | 977618 / 224 | 227.87 | 0 |
| Head | Trial | `T090819963733Z` | 1037 | 101.902 | 0.969 | 3.812 | 6.317 | 31 | 7.46 | 656.25 / 2562.50 | 977618 / 224 | 224.48 | 3210 |
| Head | Original | `T090838237864Z` | 1037 | 107.190 | 0.901 | 3.769 | 13.342 | 31 | 6.02 | 421.88 / 2171.88 | 1076402 / 224 | 225.38 | 3183 |

## Offline verification

The native equation and surface checks belong to the archived build.
From TerraForest, these commands read the sealed records and never
launch a game or build an engine. A successful review confirms the
recorded failures.

```powershell
py -3.15 -B tools/analyze_joint_island.py --check
py -3.15 -B -m unittest discover -s tools -p "test_joint*.py"
py -3.15 -B -m unittest discover -s tools -p "test_*resident*.py"
py -3.15 -B -m unittest discover -s tools -p "test_godot_launch_policy.py"
```

The original local joint, resident and launch-policy suites passed 41, 116 and 3
checks respectively. The archived launcher used the
`steam` and `island` schedules for each pile, and `island_wake` for
the independent ground impulse. No live retry, private build or
scored comparison is scheduled. The private 4.7.2 source revision was
`ed1daf0bf001b61586d9930840f2f1394092c079`. Engine SHA-256 was
`38edbf7226ae975325c6f74a391f7236111432a059562cb967e94f93835a7aef`.
The [retention record](DEVELOPMENT_RETENTION.md#rotational-island-solver-2026-12-20)
covers the 21 build and proof receipts, eight source manifests and
implementation archive. After verifying the owner and all paths, the
temporary 27,766 files totalling 2,139,299,286 bytes were removed.
No external source tree or engine binary is distributed. New original code
is 0BSD and the documentation is CC0. No asset or license exception
was added.
