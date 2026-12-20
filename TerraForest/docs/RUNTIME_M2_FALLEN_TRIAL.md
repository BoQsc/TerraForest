<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2.4 · Stock fallen-character comparison

20 December 2026 · [Design](RUNTIME_M2_FALLEN_RIG.md) · [Physical requirements](RUNTIME_M2_PHYSICAL_CONTACT.md)

## Decision

**Close the 33-piece experiment. Keep the 45-piece rig in play.**
Both failed the 80 mm limit during the drop. The smaller rig blocked
a previously clear path through the fingers and changed ladder grip.
Fewer shapes saved some memory but did not make the complete step
reliably cheaper. The original safety defects remain open.

| Check | 45 pieces | 33 pieces | Decision |
|---|---|---|---|
| Ground pile, maximum of all gaps | 36.578 mm | 36.384 mm | Both passed twice |
| Elevated pile, first violation | 93.709 mm right knee | 83.658 mm left ankle | Stop both |
| First tick without right-hand rung contact | Tick 24 | Tick 20 | Grip changed |
| 4 mm finger clearance | Clear | Blocked | Obstruction changed |
| Door opening and closing | Blocked, paused, resumed | Same | Passed in both poses |
| Player crossing | Third approach stopped | Third approach stopped | Unsafe in both |
| Two deaths, mean wall time | 20.568 ms | 22.016 ms | Both over 3 ms on every sample |

### What carries forward

Keep one world owner for decisions and publication, stock Godot and
Jolt for motion and contact, and independent presentation for each
observer. Keep the gameplay hit definition separate from visual
meshes. A change to the appearance, LOD or impostor may only affect
the view. Use the same rule for every actor type.

The next shared deliverable is the [complete step boundary](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt).
Account once for admission, due work, physics and waits, publication
and release. Charge preparation separately across all consumers.
Use the retained mixed workload, including an ordinary living turn
and the first-use burst. Preserve due events and reject stale work
after identities are reused. Keep character-specific safety failures
as regression cases. Reopen this shape choice only if a gameplay
requirement changes. End tuning of individual fingers and engine solvers.

This was a bounded diagnostic in Legion Quiet Mode. No change to
normal play, saves, networking, the engine or the scoring conditions.
The last M2 attempt remains reserved. It still requires a complete
solution within 3 ms per step and 750 µs aggregate preparation per
draw, with all correctness checks satisfied.

## Implementation and evidence

The disabled local implementation uses a single ordered mapping for
the native recipe and the character controller. Each palm and all
three thumb segments stay separate. At each bend, combine index with
middle and ring with little finger in that order. Both paths use
the actual pose. The native path groups vertex indices at admission.
The controller groups points when building a hand directly, including
a detached hand. The world rejects a mismatched definition. The
runner permits the trial only in a temporary debug comparison with
the other collision, registration and solver experiments off.

### Pile checks

| Eight actors | Original 45 | Paired 33 |
|---|---|---|
| Ground, twice each | 36.578 mm at 27, slot 0 left ankle | 36.384 mm at 28, slot 0 left ankle |
| Elevated | 93.709 mm at 53, slot 4 right knee, twice | 83.658 mm at 59, slot 5 left ankle, stopped on first violation |
| Safe gaps before elevated failure | 5,992 gaps checked | 6,678 gaps checked |
| Ground contact reports | 1,145,709 | 989,512 |

All four ground runs completed 1,082 steps. Independent projection
of all 121,184 joint gaps per complete recording agreed with the safety observer.
The repeats matched the corresponding complete recordings,
including withdrawal. After support was removed the minimum pelvis
drop was 114.526 mm for the original and 106.553 mm for the paired rig.
The comparison excludes no outlying joint.
The original and paired drops failed on different actors at different
steps. A smaller first violating value gives no bound on a later peak.

Before editing the game, two original processes reproduced each pile.
The instrumented 45-piece control then matched all 438 original
elevated records and 8,678 ground records, allowing for the reversible
raw contact enumeration index. Offline inspection verified exact death
poses, source point order, all non-hand clouds, physical masks, joint
rows, opening velocities and initial registration across the two rigs.
At handoff Jolt already returned right-hand origins differing by
up to 0.000060 mm. Both scenes first differed on the hips of slot 0
at solve 0. Even mapping old hand indices into the new slots, slot 1
reported 50 points versus 42 in the first solve. The timings of later
contact work therefore cover changed gameplay.

### Ladder grip

The local camera comparison uses two hand-following views of one
actor. Each visual replay matched its headless release. Both entered
the same climb. At 0.88333 s, left and right hands first touched
rungs 6 and 7 respectively. The 33-piece shape did not seal the
entire grip. The right hand first lost contact four ticks earlier.
Later contact can recur on the same or another rung. The clear controls
moved only the nine rungs 0.50 m along Z. They reported no rung contact.

A 4 mm **diameter** sphere at the preselected Ring3 and Pinky3 midpoint
was clear of the original hand and overlapped the paired solid in
all four transfers. The nearby clear position remained clear. These are direct
queries against the cooked hand in Godot. This establishes a changed
obstruction independently of a later change in trajectory.

Each row below gives the first tick with no rung contact, last tick
with contact, delivered points and sum of impulse magnitudes in N·s.
The two sides of each release use the same common prefix. The stop
column uses each process's own first raw violation. Every headless
result repeated exactly, including the release on either side of the
selected tick. A completed 121-step window establishes only that
window.

| Release | Rig | Common steps | L off | L last | L pts | L N·s | R off | R last | R pts | R N·s | First stop / member / mm |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| release0 | 45 | 52 | 13 | 42 | 131 | 7.312 | 24 | 49 | 575 | 22.060 | 51 / LeftLeg / 86.672 |
| release0 | 33 | 52 | 13 | 21 | 124 | 6.971 | 20 | 45 | 341 | 11.131 | 95 / LeftFoot / 135.586 |
| release-1 | 45 | 56 | 15 | 24 | 117 | 4.082 | 23 | 28 | 512 | 21.788 | 55 / RightFoot / 132.819 |
| release-1 | 33 | 56 | 15 | 22 | 118 | 4.399 | 24 | 29 | 449 | 13.365 | 121 complete |
| release1 | 45 | 93 | 13 | 21 | 125 | 6.804 | 22 | 27 | 447 | 17.792 | 92 / LeftFoot / 155.568 |
| release1 | 33 | 93 | 12 | 21 | 132 | 8.123 | 21 | 48 | 381 | 14.054 | 121 complete |
| clear | 45 | 121 | 0 | – | 0 | 0.000 | 0 | – | 0 | 0.000 | 121 complete |
| clear | 33 | 121 | 0 | – | 0 | 0.000 | 0 | – | 0 | 0.000 | 121 complete |

At the reference release the original's first reported joint was
the left knee at 86.672 mm. Independent reconstruction of the same
solve also found a **149.072 mm left ankle**. The first failing
member in traversal order need not be the largest gap. The right
hand's summed impulse magnitude fell from 22.060 to 11.131 N·s
over 52 common samples. The isolated views showed different hand
orientation at +15 and different motion at +30. Some fingers leave
the framing. The original has no +60 image because it stopped at 51.
These captures have no player visual approval.

### Obstruction and detachment

The game's hinge rejected the initial blocked swing in both directions
during the fall and at rest. In a clear location the door moved.
Placing the sweep across the body at 0.4 s preserved both the motion
clock and the saved door state. Moving it clear let the swing finish.
These are real hinge queries at fixed poses. They do not test vehicles
or a moving pedestrian entering a live doorway.

The player motor drove a 0.34 m radius, 1.8 m capsule toward a goal
4 m away across the chest. Each completed approach had to touch the
body, rise over 0.1 m, miss the goal by less than 0.2 m and leave
all 15 members quiet after 180 steps. Both exceeded the separate
3 m/s torso speed check on +X. Both stopped at the first raw gap
on −X. The final −Z approach was never run. Times in this table
are move ticks for completed approaches and scenario tick for stops.
Both processes for each rig repeated exactly.

| Rig | Walk | Move ticks | Slides | Rise mm | Miss mm | Torso m/s | Quiet | Result |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 45 | +X | 43 | 14 | 435.1 | 72.8 | 4.0003 | yes | speed |
| 45 | +Z | 49 | 20 | 186.2 | 77.2 | 0.4184 | yes | complete |
| 45 | −X | – | – | – | – | – | – | 1135 / RightFoot / 204.277 mm |
| 33 | +X | 43 | 9 | 407.3 | 59.5 | 3.4049 | yes | speed |
| 33 | +Z | 43 | 26 | 396.5 | 134.2 | 0.5042 | yes | complete |
| 33 | −X | – | – | – | – | – | – | 1120 / Head / 185.898 mm |

The narrow object check also repeated on this transfer. In a separate
cut the left hand owned its own 0.75 kg body with 16 or 10 shapes.
The 14 remaining members owned 29 or 23 shapes respectively.
This confirms ownership at the cut. No paired-rig restore, full hit
suite or wider gameplay qualification is claimed.

## Cost of two simultaneous deaths

Two unchanged controls ran first. Then four fresh processes ran
45, 33, 33, 45. Each admitted two actors per burst and measured a
first burst followed by three warm bursts. The comparison below
averages eight bursts per rig, excluding the two noise controls.
This window starts at the physics signal before both deaths and
ends at the corresponding process signal after the solve. It includes
both actors and engine completion in the fixture. Admission and
removal have separate measured intervals. This does not measure
a full world or qualify a scored route.

| Rig | Cook ms | Install ms | Builder ms | Death ms | M cycles | Net B | Death range ms |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 45 | 15.622 | 0.958 | 17.636 | 20.568 | 58.688 | 1677392 | 17.954–26.905 |
| 33 | 16.893 | 0.784 | 18.706 | 22.016 | 62.447 | 1567480 | 18.856–27.094 |

* Each burst used 30 members and 16,338 input points. New convex
  resources fell from 90 to 66, hand nodes from 64 to 40 and shape
  queries from 105 to 81. Net retained memory during the death
  interval fell by 109,912 bytes. The paired hulls contain more
  points apiece. Installation averaged 0.174 ms less per
  burst. Hull construction alone averaged 1.271 ms more.
* Original control first bursts took 22.725 and 20.586 ms.
  Warm means were 21.171 and 19.275 ms. The two layouts' timings
  overlap. The data support no consistent step saving or precise
  slowdown estimate. Every admission interval also exceeded 3 ms.
* Both inputs and poses at transfer matched after grouping the
  original points for inspection. Poses differed in the first
  completed solve of every burst. Contact reports there fell from
  52 to 44. Including 56 common following steps and the four
  openings gave 2,993 versus 2,895 reports per process.
* In the third burst every original process stopped at step 9
  with a 167.961 mm right ankle gap. Both paired processes completed
  their short windows. Compare 16, 16, 8 and 16 safe follow-up steps
  and three normal releases. The failing step, the eight extra
  paired steps and the extra release are shown separately below.
  No credit for missing work or changed physical outcomes.

### Eight-actor cost

Both layouts still processed **65,528 input points**. In the complete
ground runs, mean builder time went from 61.542 to 64.053 ms.
Subsequent 1,081-step p99 went from 3.700 and 3.699 ms to 3.030
and 3.403 ms. Work and poses differed. All four runs exceeded
the target outside the opening too.

| UTC | Rig | Complete | Reports | Hulls | Hand nodes | Queries | Cook ms | Install ms | Builder ms |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 095415 | 45 | 53 | 10,749 | 360 | 256 | 375 | 65.970 | 3.356 | 70.721 |
| 095513 | 45 | 53 | 10,749 | 360 | 256 | 375 | 73.732 | 4.600 | 80.330 |
| 095532 | 33 | 59 | 12,547 | 264 | 160 | 279 | 63.496 | 2.629 | 67.482 |
| 095554 | 45 | 1082 | 1,145,709 | 360 | 256 | 375 | 56.684 | 3.256 | 61.274 |
| 095615 | 45 | 1082 | 1,145,709 | 360 | 256 | 375 | 57.457 | 3.067 | 61.810 |
| 095640 | 33 | 1082 | 989,512 | 264 | 160 | 279 | 59.041 | 2.781 | 63.208 |
| 095701 | 33 | 1082 | 989,512 | 264 | 160 | 279 | 59.191 | 2.583 | 64.897 |

### Measurement details

All costs are from protected headless runs. No GPU work belongs to
this comparison. Camera replays are separate. Wall times are in
milliseconds. Cook, point assignment (Set), install and activation
are nested or overlapping measurements. Never add them to the
builder or end-to-end interval. The pile opening includes fixture
admission and setup. Its contact counts include the retained prefix
up to a failure, with only fully completed steps in the Complete
column.

Cycles and CPU time sum the measured main and sampled worker
counters. Windows CPU time is coarse and may read zero. Counts
of shape resources and hand nodes are explicit. Net B and net
objects are endpoint differences, so temporary allocations can
be invisible. Stock Godot exposes no complete allocation trace
here. Engine and process peaks apply to the entire run. The same
peaks repeat for each reported window. UTC is HHMMSS on 20 December.

<details>
<summary>Two-death bursts, per-burst means and maximum step</summary>

| UTC | Rig | Start | Cook | Set | Install | Builder | Activate | Death mean | Death max | M cycles | CPU ms | Net B | Net objects |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 100714 | 45 | First | 17.327 | 0.181 | 0.990 | 19.373 | 1.960 | 22.725 | 22.725 | 59.15 | 15.62 | 1679404 | 90 |
| 100714 | 45 | Warm | 16.142 | 0.196 | 1.039 | 18.326 | 1.901 | 21.171 | 23.729 | 59.08 | 46.88 | 1676721 | 90 |
| 100741 | 45 | First | 15.456 | 0.174 | 0.952 | 17.460 | 1.876 | 20.586 | 20.586 | 59.63 | 15.62 | 1679404 | 90 |
| 100741 | 45 | Warm | 14.648 | 0.196 | 0.847 | 16.757 | 1.701 | 19.275 | 19.914 | 54.90 | 15.62 | 1676721 | 90 |
| 100750 | 45 | First | 14.716 | 0.212 | 0.988 | 16.593 | 1.823 | 19.540 | 19.540 | 55.92 | 15.62 | 1679404 | 90 |
| 100750 | 45 | Warm | 18.021 | 0.226 | 1.120 | 20.333 | 2.333 | 23.689 | 26.905 | 67.76 | 41.67 | 1676721 | 90 |
| 100758 | 33 | First | 15.943 | 0.173 | 0.819 | 17.744 | 2.770 | 21.661 | 21.661 | 61.85 | 15.62 | 1569492 | 66 |
| 100758 | 33 | Warm | 15.679 | 0.166 | 0.696 | 17.318 | 1.837 | 20.065 | 20.707 | 54.91 | 26.04 | 1566809 | 66 |
| 100807 | 33 | First | 20.830 | 0.278 | 0.958 | 23.230 | 2.377 | 27.094 | 27.094 | 79.94 | 15.62 | 1569492 | 66 |
| 100807 | 33 | Warm | 17.112 | 0.217 | 0.802 | 18.905 | 2.177 | 22.393 | 25.442 | 64.35 | 31.25 | 1566809 | 66 |
| 100905 | 45 | First | 13.866 | 0.172 | 0.897 | 15.785 | 1.963 | 18.970 | 18.970 | 54.20 | 15.62 | 1679404 | 90 |
| 100905 | 45 | Warm | 14.110 | 0.170 | 0.806 | 15.904 | 1.620 | 18.323 | 18.656 | 52.04 | 15.62 | 1676721 | 90 |

</details>

<details>
<summary>Admission, shared follow-up, unmatched tail and release totals</summary>

| UTC | Window | Steps | Total ms | p99 ms | >3 ms | M cycles | CPU ms | Net B | Net objects | Engine MiB | Process MiB |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 100714 | admit | 4 | 36.005 | 19.308 | 4 | 89.58 | 46.88 | 3180408 | 245 | 166.94 | 239.57 |
| 100714 | shared | 56 | 39.413 | 1.294 | 0 | 203.46 | 109.38 | 2585001 | 777 | 166.94 | 239.57 |
| 100714 | tail | 1 | 0.415 | 0.415 | 0 | 2.91 | 0.00 | 15788 | 2 | 166.94 | 239.57 |
| 100714 | release | 3 | 3.469 | 1.220 | 0 | 8.54 | 0.00 | -7831046 | -1032 | 166.94 | 239.57 |
| 100741 | admit | 4 | 31.957 | 17.666 | 4 | 80.84 | 78.12 | 3180408 | 245 | 166.94 | 240.23 |
| 100741 | shared | 56 | 33.711 | 1.799 | 0 | 194.35 | 0.00 | 2585001 | 777 | 166.94 | 240.23 |
| 100741 | tail | 1 | 0.381 | 0.381 | 0 | 3.54 | 0.00 | 15788 | 2 | 166.94 | 240.23 |
| 100741 | release | 3 | 3.082 | 1.061 | 0 | 7.71 | 0.00 | -7831046 | -1032 | 166.94 | 240.23 |
| 100750 | admit | 4 | 34.422 | 16.952 | 4 | 93.14 | 31.25 | 3180408 | 245 | 166.94 | 239.93 |
| 100750 | shared | 56 | 37.826 | 1.575 | 0 | 230.02 | 93.75 | 2585001 | 777 | 166.94 | 239.93 |
| 100750 | tail | 1 | 0.426 | 0.426 | 0 | 3.78 | 0.00 | 15788 | 2 | 166.94 | 239.93 |
| 100750 | release | 3 | 4.015 | 1.622 | 0 | 9.97 | 0.00 | -7831046 | -1032 | 166.94 | 239.93 |
| 100758 | admit | 4 | 32.954 | 16.765 | 4 | 84.78 | 31.25 | 3154920 | 221 | 166.94 | 240.51 |
| 100758 | shared | 56 | 32.109 | 1.235 | 0 | 179.52 | 46.88 | 2508497 | 693 | 166.94 | 240.51 |
| 100758 | tail | 8 | 5.024 | 1.131 | 0 | 28.65 | 0.00 | 352999 | 99 | 166.94 | 240.51 |
| 100758 | release | 3 | 3.109 | 1.203 | 0 | 7.74 | 0.00 | -7441022 | -888 | 166.94 | 240.51 |
| 100758 | extra release | 1 | 1.066 | 1.066 | 0 | 2.61 | 0.00 | -2479662 | -296 | 166.94 | 240.51 |
| 100807 | admit | 4 | 62.225 | 39.383 | 4 | 151.72 | 78.12 | 3154920 | 221 | 166.94 | 240.12 |
| 100807 | shared | 56 | 45.358 | 1.725 | 0 | 238.55 | 15.62 | 2509649 | 693 | 166.94 | 240.12 |
| 100807 | tail | 8 | 5.644 | 1.239 | 0 | 33.86 | 15.62 | 352999 | 99 | 166.94 | 240.12 |
| 100807 | release | 3 | 5.083 | 2.338 | 0 | 12.54 | 31.25 | -7441022 | -888 | 166.94 | 240.12 |
| 100807 | extra release | 1 | 1.025 | 1.025 | 0 | 2.55 | 0.00 | -2479662 | -296 | 166.94 | 240.12 |
| 100905 | admit | 4 | 33.157 | 17.988 | 4 | 84.39 | 15.62 | 3180408 | 245 | 166.94 | 240.32 |
| 100905 | shared | 56 | 30.843 | 0.937 | 0 | 181.75 | 46.88 | 2585001 | 777 | 166.94 | 240.32 |
| 100905 | tail | 1 | 0.538 | 0.538 | 0 | 2.48 | 0.00 | 15788 | 2 | 166.94 | 240.32 |
| 100905 | release | 3 | 3.092 | 1.101 | 0 | 7.75 | 15.62 | -7831046 | -1032 | 166.94 | 240.32 |

</details>

<details>
<summary>Pile intervals, including every measured step through the stop</summary>

Shared covers the 52 fully completed follow-up steps before the
earlier drop violation or all 1,081 ground follow-ups. To stop
includes every later observation through the failed solve.

| UTC | Window | Steps | Total ms | p99 ms | >3 ms | M cycles | CPU ms | Net B | Net objects | Engine MiB | Process MiB |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 095415 | Opening | 1 | 130.656 | 130.656 | 1 | 300.67 | 109.38 | 11842298 | 1271 | 146.66 | 223.92 |
| 095415 | Shared | 52 | 47.950 | 2.907 | 0 | 346.17 | 15.62 | 839966 | 222 | 146.66 | 223.92 |
| 095415 | To stop | 1 | 1.376 | 1.376 | 0 | 16.15 | 0.00 | 2584 | 0 | 146.66 | 223.92 |
| 095513 | Opening | 1 | 132.308 | 132.308 | 1 | 347.31 | 140.62 | 13893510 | 1271 | 146.66 | 221.47 |
| 095513 | Shared | 52 | 53.662 | 5.064 | 3 | 400.11 | 265.62 | 839966 | 222 | 146.66 | 221.47 |
| 095513 | To stop | 1 | 1.407 | 1.407 | 0 | 21.56 | 0.00 | 2584 | 0 | 146.66 | 221.47 |
| 095532 | Opening | 1 | 113.425 | 113.425 | 1 | 307.90 | 78.12 | 11313378 | 1079 | 146.66 | 222.83 |
| 095532 | Shared | 52 | 41.310 | 2.981 | 0 | 312.47 | 218.75 | 805518 | 198 | 146.66 | 222.83 |
| 095532 | To stop | 7 | 12.018 | 2.236 | 0 | 122.40 | 140.62 | 18736 | 0 | 146.66 | 222.83 |
| 095554 | Opening | 1 | 112.554 | 112.554 | 1 | 304.82 | 109.38 | 11842442 | 1272 | 146.66 | 226.13 |
| 095554 | Shared | 1081 | 1010.243 | 3.700 | 33 | 6402.54 | 2296.88 | 1053554 | 224 | 146.66 | 226.13 |
| 095615 | Opening | 1 | 138.101 | 138.101 | 1 | 845.45 | 328.12 | 13888438 | 1272 | 146.66 | 224.18 |
| 095615 | Shared | 1081 | 984.029 | 3.699 | 22 | 6472.51 | 2734.38 | 1053554 | 224 | 146.66 | 224.18 |
| 095640 | Opening | 1 | 107.401 | 107.401 | 1 | 307.18 | 156.25 | 11313522 | 1080 | 146.66 | 224.74 |
| 095640 | Shared | 1081 | 1009.577 | 3.030 | 11 | 8084.63 | 3656.25 | 915906 | 200 | 146.66 | 224.74 |
| 095701 | Opening | 1 | 112.434 | 112.434 | 1 | 296.77 | 140.62 | 13359070 | 1080 | 146.66 | 223.98 |
| 095701 | Shared | 1081 | 1086.984 | 3.403 | 25 | 7982.28 | 3000.00 | 915906 | 200 | 146.66 | 223.98 |

</details>

## Decisions before the runs

The requested experiment covers the [specified ten hand slots](RUNTIME_M2_FALLEN_RIG.md#hands-as-contact-regions).
Use the current shared-model control with 45 pieces (A) and a single
33-piece definition (B). Both use Steam 4.7.2, its bundled Jolt, 60 Hz
and the existing registration and collision construction path. Keep
the other trials off. One definition per temporary world. No persistent
world, shipping change, modified solver or scored route.

* The only authorized difference in source solids is the convex bridge
  between each named pair at the same bend level in the hand frame.
  Concatenate original points in the named order. Translation 0 mm,
  rotation 0°, inward loss 0 mm, outward support change 0 mm. Keep
  the unpaired points, masks, materials, masses, joint frames and
  activation order. Record any new contact, movement or clearance
  difference. No new permission to change a result follows from a
  successful launch.
* Exercise the R4 climb on the real nine rungs and the same platform.
  Release at the first animation sample ≥0.88 s, one tick either side,
  and with a clear control. Use (0.4, 0, −0.8) m·kg/s. Inspect both
  hands, geometric clearance and delivered contacts, including first
  touch and separation. Check that the release actually engages the
  rung. Check the real hinge blocked and clear, the response to an
  obstruction entering during motion, and the player's walk over a
  resting body. Compare at the same inputs, including a narrow probe
  at the newly solid region. A new snag, lost grip, blocked action,
  missing interaction, false cover or visible clipping prevents adoption.
* Independently replay the elevated and ground piles of eight in the
  existing safety fixture. Include the immediate impulse sample. Stop
  the affected cell at the first raw gap ≥80 mm, invalid state,
  incomplete contacts or missed checkpoint. A complete run requires
  722 settle observations, all 120 bodies asleep, 240 push and 120
  withdrawal steps, 121,184 independently reconstructed joint gaps
  and every pelvis descending more than 60 mm. Preserve the failed
  prefix. Neither a shorter run nor its earlier stop earns a saving.
* Measure the fixed two-death burst independently of the piles.
  Two unchanged controls establish noise before the A B B A comparison.
  Record operations, measured hull work, the complete simulation
  interval through scene completion, main and worker CPU, memory
  and object counts. Include release. Compare the same completed work
  before interpreting time. No frame rate inference. Isolated views
  supply visual evidence only.
* A failed safety case stops adoption. Finish only the independent
  diagnostics requested above. Do not iterate the shape rule, loosen
  a tolerance, combine construction and registration changes or use
  the final M2 attempt.


## Reproduction and limits

The [design](RUNTIME_M2_FALLEN_RIG.md#offline-verification) and its
topology checks are in the repository. The rejected implementation,
its test tools, recordings and original camera captures stay in the
local development archive. The following commands apply to that
checkout from TerraForest. The check reads existing receipts and
compares the tables without launching Godot. A verified rejection
is still a failed gameplay check.

```powershell
py -3.15 -B tools/analyze_fallen_rig.py --check
```

For reproduction with that local implementation, build its debug
extension with `tools/build_resident_world.py` and run
`py -3.15 -B tools/run_fallen_rig.py grip --run`. Substitute
`views`, `obstruction`, `pile`, `ground_pile` or `cost` for the
other bounded series. Only the camera test uses isolated rendering.
Use `--verify` followed by the printed run identities to read an
existing series. Each series pins its inputs. The observer evolved
between series, so no wall-time comparison crosses series.

The retained comparison includes 23 protected processes plus four
pre-change pile controls. Earlier diagnostic launches and two
supplementary original-only restore checks were excluded. Both restore
controls passed in Godot. One exceeded its log reservation and the
other could not reserve space for archiving the earlier logs. There is no paired restore result.
No storage or power limits were raised.

Original Codex-assisted analysis and documentation are CC0-1.0.
The experiment uses original 0BSD code and existing project resources.
No external assets, libraries or modified engine were added.
