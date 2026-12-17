<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Bounded collision experiment

17 December 2026 · [Workload](RUNTIME_M2_WORKLOAD.md) · [Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap)

**Reject P for normal play.** P uses fifteen fixed shapes for an intact
body. M uses the original 45 pose-fitted shapes with shared model
preparation. Keep P in the local development fixture and M as the R4
comparison. One of two M2 attempts has been used, zero routes qualify
and the final attempt stays reserved. Paired values below give the first
and second runs of each model.

| Question | Paired answer |
|---|---|
| Can we remove pose-specific shape construction from death? | Yes. On the fixed single death the fit interval went from 8.275 / 8.814 ms to 0.096 / 0.089 ms. P checks and accepts existing shapes. No hull work ran. Main-thread work for the whole death step fell from 23.88 / 26.36 to 4.76 / 4.44 million cycles. |
| Is the result gameplay-equivalent? | No. With sixteen living and twelve corpses, the first living-state difference was at pursuit step 81. Damage diverged at 226 and ended at **52.8 versus 63.0** in both pairs. Fixed rays selected different targets after death. Stored poses changed. |
| Does the complete step fit? | No. The two fixed deaths together took 1.824 / 2.000 ms with P, but cold entry still took 10.770 / 9.804 ms. Travel turnover took 6.604 / 7.047 ms and full turnover with support returning took 16.246 / 15.301 ms. Recovery alone exceeded 750 µs on 11 draws in the first run and 13 in the second. |
| What does this settle? | A bounded shape set can remove a large construction cost. Preserving fifteen active members and fourteen joints still leaves expensive entry, movement, completion and release. Changing physical geometry can affect combat. |

### Architecture decision

Keep three roles explicit. The **living controller** owns movement,
attack windows, damage and queries. The **physical representation**
determines obstruction, support, wake and persisted poses. **Presentation**
reads the result per view. A camera, mesh LOD or impostor may only select
the last of these. Until an explicit new gameplay rule is accepted, keep
the original collision, registration and save behavior for regression.

Stop here. Do not iterate capsule dimensions or promote P. The useful
design constraint is to make the maximum collision work knowable when
admitting a gameplay revision. Before reopening implementation, account
for *which* physical objects must affect movement, targeting, loot and
wake, and for the cost of the same-tick arrival, death and retirement
combination. A new rule would need its own gameplay reference and save
compatibility policy. Changing visual detail cannot authorize that rule.
The [full return gate](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
still applies, including the remaining controller and engine costs.

The [replacement design](RUNTIME_M2_COLLISION_DESIGN.md) defines the
interactions that stay authoritative. It uses this comparison as evidence
and leaves P disabled.

## Experiment design

Test one separate gameplay definition in the opt-in resident world. M is
the original model preparation path with pose-fitted collision. P is a
bounded physical representation for the same R4 anatomy. No score, power
change, normal-play activation or new art. This is a feasibility test.
The original reference remains available even if a faster profile changes
gameplay.

* Keep one living movement capsule, all 14 damage regions, actual skinned
  hit testing, action timing, bone poses, body order, mass, joint rules,
  death velocity and impulse. Keep the existing member origins and
  parent exclusions. Preserve authority, identity and save layout.
* Define one rest-frame primitive per physical member. Use a box for the
  pelvis, torso, each hand and foot. Use a longitudinal capsule for head,
  arms and legs. Use the existing immutable anatomy bounds, independently
  of what a camera displays. Retain the same 15 members and 14 joints for
  intact actors. Missing members lose their own proxy. The controller must
  never replace a missing primitive with a per-pose convex fit.
* Compile one profile per world and source revision. Bind its shared,
  immutable resources in the original body order. Keep an individual
  physics body per member and the actual animated pose at transfer.
  No shape cooking, hand segmentation, collision job or ticket at death.
  Check the hidden saved members before the original publication tick.
  No early publication, skipped wake or truncated contacts.
* Bound the change to the death and corpse geometry. A materially different
  physical result requires gameplay review, even if the actor remains
  selectable and the save format still decodes. Keep all existing clocks,
  including the 750 µs aggregate service allowance and the complete 3 ms
  simulation step. A fixed operation count cannot guarantee either duration.

## Measurement plan

Use the three existing protected 60 Hz headless fixtures on AC in Legion
Quiet Mode. Run unchanged controls twice before implementing P. Run the
same build in M, P, P, M order per fixture afterwards. Inspect every
completion. Compare matching cases within each pair. A changed downstream
workload is reported separately. No subtracting unrelated clocks.

1. The 302-step first-use fixture includes cold admission, pursuit, view
   replacement, one death, contact, withdrawal, wake, native save and
   reload, two deaths, a missing hand, a canceled generation and deferred
   admission. Compare the same live hit queries and the physical results.
2. The 1,180-step crowd fixture includes 13 living actors, the original
   six damaged saves, their actual recovery appointments, contact
   collection, a settled window and release.
3. The 1,480-step encounter survey covers empty, one, six, sixteen, and
   sixteen with twelve physical corpses. Keep the ramp, same-tick arrivals,
   exits, deaths, simultaneous support return, snapshots and retirement.

Stop at the paired result. Check controller, collision and engine outcomes
before interpreting timings. Include CPU, allocation indicators, peak
memory, p95, p99, worst step, misses, service and work counts. Evaluate
shape count, ordered packets, support decisions, motion, sleep, save bytes,
damage, admission and release. Preserve the final attempt until one design
covers the complete step under all [return conditions](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt).

### What P bounds

The experimental profile reads the existing R4 rest bounds once per
world revision. Its six boxes cover hips, torso, hands and feet. Hips
use the authored 0.28 × 0.21 × 0.22 m fallback. The other boxes use
local Y length and cap X and Z at twice the authored radius. The nine
capsules use the smaller of the authored radius and half the smaller
transverse extent. Length is at least one diameter plus 5 mm. All
margins are 3 mm. Each member keeps its own body, rest offset and joint.
Shapes use identity transforms inside the body. A geometry edit or
source mismatch invalidates the profile.

| Delivered physical work | M | P |
|---|---:|---:|
| Shapes per intact body | 45 | 15 |
| Shapes after removing one hand | 29 | 14 |
| Shapes across the six damaged saves | 246 | 81 |
| Shapes for twelve intact bodies | 540 | 180 |
| Shapes during fourteen-body overlap | 630 | 210 |
| Bodies / joints during overlap | 210 / 196 | 210 / 196 |

P shares fifteen resources across actors in a nonempty world. It still
pays for the original anatomy, skinned damage queries, living capsule,
member registration, positioning, joint rules and actual solve. The
15-shape bound covers an intact R4 body. It says nothing about total
contacts, the cost of the engine, or the number of bodies that may be
admitted in one tick. Fourteen actors died in the full room. M used
seven prepared fits and seven fallbacks. P issued no fit requests,
dispatched no hull workers and used no hull tickets or fallbacks.

A saved body validates existing shapes under the same grants and holds
until the original due tick. The six damaged arrivals publish on local
steps 52, 123, 194, 265, 336 and 407. The fixed reload still publishes
at 75. Each activation delivered its first completed solve before
the required reader. The elapsed time still exceeded the budget. No
observed contact packet was clipped, stale, incomplete or ambiguous.

## Gameplay results

The two repetitions of each model matched on their recorded gameplay
results. Original M also matched the earlier controls on the common
observations. The matched inputs include the fixed death pose, impulse
rule, joint order and loss of the left hand. The twelve-body encounter
was the exception to matching **living outcomes across models**.

| Room | Steps | Live Δ | First live Δ | Pose Δ | Contact Δ | First damage Δ | Damage M / P | Save Δ |
|---|---|---|---|---|---|---|---|---|
| Empty | 289 | 0 | – | 0 | 0 | – | 0.0 / 0.0 | 0 |
| One | 294 | 0 | – | 5 | 5 | – | 0.0 / 0.0 | 1 |
| Six | 294 | 0 | – | 5 | 5 | – | 20.4 / 20.4 | 1 |
| Sixteen | 294 | 0 | – | 5 | 5 | – | 54.6 / 54.6 | 1 |
| Sixteen + 12 | 309 | 212 | 81 | 308 | 308 | 226 | 52.8 / 63.0 | 1 |

Δ counts records with different values. First differences use zero-based
pursuit steps after the ramp. The living signature covers movement,
navigation, slides, animation, action, probes, target damage and player
position. It does not identify a specific bone or cause of the first
difference. Damage was equal through step 225. P added 10.2 at 226 and
another 10.2 at 242. M added 10.2 at 248. Both started that interval at
42.6. Membership, suspension, first-solve delivery, retention and queued
exits matched. All four nonempty snapshots had different hashes at equal
length. The 1,328-byte native snapshot changed in 614 byte positions. Its own reload worked for each model.
This does not certify cross-version saves.

### Target selection

Use the same rays after the measured boundary. The first channel uses
the game's skinned surface selector. The second casts at the physical
layer. One actor uses 24 horizontal rays at steps 0, 112 and 287 and
again at 288 and 290 from the final living origin. The full room uses
45 vertical rays over the first body's original position at 0, 60,
180, 287, 289 and 292. The last sample includes retention. These are
selection probes, without applying damage. The attack damage above
comes from the live encounter.

| Grid | Channel | Rays | M hits | P hits | Lost | New | Switched | Changed | Max same mm |
|---|---|---|---|---|---|---|---|---|---|
| Living | Surface | 72 | 28 | 28 | 0 | 0 | 0 | 0 | 0.0 |
| Living | Physical | 72 | 0 | 0 | 0 | 0 | 0 | 0 | 0.0 |
| After death | Surface | 48 | 22 | 22 | 1 | 1 | 0 | 2 | 2.0 |
| After death | Physical | 48 | 23 | 21 | 4 | 2 | 3 | 9 | 120.2 |
| 12 on floor | Surface | 270 | 39 | 37 | 28 | 26 | 5 | 59 | 80.9 |
| 12 on floor | Physical | 270 | 39 | 28 | 33 | 22 | 2 | 57 | 75.4 |

A switch means a new owner or part on a hit in both versions. Physical
identity uses the member and ignores a different child index. Max same
is the largest point displacement with unchanged identity. In the full
room, 59 of 270 surface results changed even though total hits differed
by only two. The 72 living tests include 28 positive hits. A separate
older fixed fixture hides the source model on a view change. Its first
24 rays had seven hits and every subsequent grid was empty on both
profiles, including living steps 56 and 111. Its later grids cannot
demonstrate view independence. Check that fixture and the visibility
filter before using it as evidence for hidden views.

### Motion, contact and persistence

| Case | Steps | First points | Fresh points | Motion Δ | Sleep Δ | Packet Δ | Review Δ | Choice Δ | mm | m/s | rad/s |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Live | 48 | 12 / 6 | 2232 / 695 | 48 | 0 | 48 | 5 | 4 | 300.0 | 2.98 | 34.04 |
| Reload | 12 | 91 / 20 | 916 / 244 | 12 | 0 | 12 | 1 | 1 | 261.6 | 1.43 | 12.54 |
| Dual A | 9 | 6 / 4 | 93 / 60 | 9 | 0 | 9 | 1 | 0 | 80.9 | 1.52 | 20.31 |
| Dual B | 9 | 2 / 2 | 61 / 37 | 9 | 0 | 9 | 1 | 0 | 76.9 | 1.85 | 15.14 |
| Hand removed | 9 | 2 / 2 | 72 / 36 | 9 | 0 | 9 | 1 | 1 | 80.0 | 1.83 | 18.07 |
| Replacement | 9 | 2 / 10 | 54 / 98 | 9 | 0 | 9 | 1 | 1 | 64.4 | 1.06 | 28.91 |

M / P point totals exclude held repeats. Other counts include all frames.
A review includes its geometric evidence. A choice compares the member,
patch, peer, shape keys and resting, movement and load flags. All 96
ordered packets changed, including the cases with equal first counts.
Seven of ten support choices changed. The last three columns give maximum
paired member-centre, linear velocity and angular velocity differences.
The reload reflects each model's own changed save. The six saved cases
below independently start with identical damaged inputs.

| Window | Points | Packet peak | Awake count Δ | Pose Δ | Contacts Δ |
|---|---|---|---|---|---|
| Saved six | 626906 / 168365 | 219 / 50 | 103 | 825 | 825 |
| Twelve and turnover | 346455 / 99355 | 144 / 37 | 75 | 308 | 308 |

The next table gives the largest distance between corresponding member
origins of the same corpse IDs. A large difference can follow from a
different fall direction. It does not measure penetration depth.

| Step | Bodies | Hips mm | Spine mm | Head mm |
|---|---|---|---|---|
| 0 | 12 | 79.3 | 56.0 | 67.9 |
| 60 | 12 | 1271.9 | 1933.7 | 2390.6 |
| 180 | 12 | 1390.3 | 2071.3 | 2555.4 |
| 287 | 12 | 1390.3 | 2071.3 | 2555.4 |
| 289 | 14 | 1390.6 | 2071.9 | 2555.8 |
| 292 | 12 | 1391.2 | 2073.4 | 2556.8 |

### Work during the 288 pursuit steps

| Room | Mode | Turns | Slides | Route | Moves | Rays | Sweeps | Points | Awake member-steps | All 180 asleep |
|---|---|---|---|---|---|---|---|---|---|---|
| Empty | M | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Empty | P | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| One | M | 288 | 400 | 17 | 124 | 248 | 124 | 0 | 0 | 0 |
| One | P | 288 | 400 | 17 | 124 | 248 | 124 | 0 | 0 | 0 |
| Six | M | 1728 | 2688 | 105 | 1083 | 2166 | 1083 | 0 | 0 | 0 |
| Six | P | 1728 | 2688 | 105 | 1083 | 2166 | 1083 | 0 | 0 | 0 |
| Sixteen | M | 4608 | 7067 | 335 | 3141 | 6282 | 3141 | 0 | 0 | 0 |
| Sixteen | P | 4608 | 7067 | 335 | 3141 | 6282 | 3141 | 0 | 0 | 0 |
| Sixteen + 12 | M | 4608 | 7464 | 264 | 3191 | 6382 | 3191 | 340286 | 22155 | 97 |
| Sixteen + 12 | P | 4608 | 7348 | 254 | 3214 | 6428 | 3214 | 97263 | 23880 | 116 |

With twelve corpses the stream of reported contacts shrank, but total
awake member-steps increased. Living slides, route work and probe counts
also differed. Whole-room time measures each model's actual downstream
work. It cannot isolate cost per contact or prove an unchanged combat
workload. The thirteen living actors retained the same work and movement
signatures while the six damaged corpses changed motion and contacts.

## Measured times

Read the two pairs as M1 against P1 and M2 against P2. Execution order
within each fixture was M1, P1, P2, M2. C1 and C2 are the unchanged
controls recorded before implementing P. T1 and T2 repeat the original
survey after adding the target grid. Compare costs across M and P on
the same final build. Use controls for variability. No run was dropped
for being slow. Each process used the same engine, fixed inputs, 60 Hz
headless execution, protected desktop, 12 observed workers and sampled
AC power under Legion Quiet Mode. These are unscored subsystem tests.

All times are in ms unless labelled otherwise. The complete interval
starts at physics entry and ends after the solve and first contact
receipt. It includes deferred work and waits. Over 3 counts intervals
strictly longer than 3 ms before rounding. Use nearest-rank tails and the
mean of the middle two samples for even medians. No FPS inference.

### First use

| Run | Cold | Death | Publish | Retire | Warm | Dual | Edited | Replace | Fit µs | Activate µs |
|---|---|---|---|---|---|---|---|---|---|---|
| C1 | 17.704 | 10.776 | 3.627 | 1.496 | 4.518 | 19.380 | 15.651 | 16.169 | 8520 | 1134 |
| C2 | 20.047 | 15.382 | 2.254 | 2.346 | 5.140 | 18.603 | 10.614 | 23.816 | 12702 | 762 |
| M1 | 18.764 | 10.226 | 2.389 | 1.446 | 4.619 | 18.374 | 13.909 | 14.557 | 8275 | 726 |
| P1 | 10.770 | 3.551 | 1.292 | 1.326 | 4.384 | 1.824 | 1.241 | 3.943 | 96 | 787 |
| P2 | 9.804 | 1.920 | 1.409 | 1.217 | 4.527 | 2.000 | 1.303 | 4.242 | 89 | 793 |
| M2 | 19.121 | 11.439 | 1.967 | 1.445 | 5.419 | 17.784 | 10.705 | 16.638 | 8814 | 1290 |

The single death interval includes the nested fit and activation clocks.
P's fit clock includes validation. The two P fits took about 99% less
time. That saving survived measurement of complete death steps and CPU
cycles. The scheduled death, edited hand, cancellation and reserve
shortage keep their distinct obligations. Cold and warm each admit two
actors. The fixed reload has one lost grant before publication.

### Encounter transitions

| Room | Run | Initial bind | 288 | 289 | 290 | 291 | 292 | 293 |
|---|---|---|---|---|---|---|---|---|
| One | M1 | 23.441 | 15.574 | 0.520 | 0.691 | 4.978 | 1.275 | 1.780 |
| One | P1 | 10.658 | 2.731 | 0.590 | 0.469 | 2.962 | 1.010 | 1.771 |
| One | P2 | 6.281 | 1.601 | 0.395 | 0.362 | 2.667 | 0.967 | 1.342 |
| One | M2 | 15.839 | 10.684 | 0.598 | 0.478 | 4.255 | 1.080 | 1.819 |
| Six | M1 | 20.352 | 20.674 | 3.992 | 4.019 | 5.476 | 1.920 | 5.574 |
| Six | P1 | 15.491 | 6.604 | 1.632 | 1.956 | 6.336 | 2.359 | 4.179 |
| Six | P2 | 11.625 | 7.047 | 1.529 | 2.129 | 4.611 | 1.613 | 4.763 |
| Six | M2 | 14.910 | 14.892 | 2.243 | 2.468 | 5.104 | 1.382 | 2.908 |
| Sixteen | M1 | 48.968 | 39.594 | 3.096 | 4.256 | 8.000 | 2.659 | 8.148 |
| Sixteen | P1 | 50.441 | 17.634 | 4.452 | 4.693 | 9.933 | 4.023 | 10.150 |
| Sixteen | P2 | 38.124 | 14.778 | 2.782 | 4.327 | 8.706 | 2.990 | 6.911 |
| Sixteen | M2 | 41.160 | 33.147 | 2.907 | 3.848 | 8.940 | 4.319 | 7.691 |
| Sixteen + 12 | M1 | 29.228 | 6.048 | 39.348 | 5.398 | 11.328 | 4.374 | 20.854 |
| Sixteen + 12 | P1 | 48.367 | 4.665 | 16.246 | 6.368 | 18.244 | 4.215 | 11.690 |
| Sixteen + 12 | P2 | 25.362 | 4.267 | 15.301 | 9.270 | 8.893 | 5.282 | 13.418 |
| Sixteen + 12 | M2 | 25.827 | 4.120 | 42.156 | 6.985 | 13.049 | 4.216 | 12.477 |

The initial bind precedes the timed room and includes all starting
residents. In the last room it creates the twelve future victims.
At 288 apply the death or turnover burst. At 289 withdraw support and
at 290 restore it. With twelve prior bodies, withdraw at 288 and return
support **with** the burst at 289. At 291 fill new vacancies, at 292
take the native snapshot and at 293 release. Both P isolated deaths in
this survey fit. The fixed single-death case above missed once. Both P
travel overlaps missed. Refill measures another arrival alongside the
ongoing simulation.

### Active windows

| Window | Run | Steps | Over 3 | Median | p95 | p99 | Max |
|---|---|---|---|---|---|---|---|
| 13 + six restored | M1 | 288 | 115 | 2.856 | 5.088 | 8.540 | 12.587 |
| 13 + six restored | P1 | 288 | 92 | 2.712 | 4.985 | 6.710 | 7.993 |
| 13 + six restored | P2 | 288 | 93 | 2.720 | 4.809 | 5.749 | 7.286 |
| 13 + six restored | M2 | 288 | 144 | 2.999 | 4.950 | 6.661 | 7.872 |
| 13 during recovery | M1 | 576 | 265 | 2.913 | 5.580 | 7.439 | 14.368 |
| 13 during recovery | P1 | 576 | 131 | 2.515 | 4.274 | 5.438 | 18.016 |
| 13 during recovery | P2 | 576 | 246 | 2.881 | 4.929 | 6.524 | 9.153 |
| 13 during recovery | M2 | 576 | 284 | 2.994 | 4.670 | 6.186 | 7.709 |
| 13 living | M1 | 288 | 45 | 2.170 | 4.334 | 5.773 | 6.979 |
| 13 living | P1 | 288 | 70 | 2.387 | 4.115 | 5.420 | 32.396 |
| 13 living | P2 | 288 | 102 | 2.714 | 4.449 | 6.201 | 6.568 |
| 13 living | M2 | 288 | 94 | 2.535 | 4.591 | 6.060 | 7.331 |
| Eight arrival pairs | M1 | 8 | 8 | 11.199 | 15.340 | 15.340 | 15.340 |
| Eight arrival pairs | P1 | 8 | 8 | 7.785 | 10.008 | 10.008 | 10.008 |
| Eight arrival pairs | P2 | 8 | 8 | 7.583 | 9.079 | 9.079 | 9.079 |
| Eight arrival pairs | M2 | 8 | 8 | 9.304 | 12.665 | 12.665 | 12.665 |
| Empty | M1 | 288 | 0 | 0.222 | 0.363 | 0.521 | 0.893 |
| Empty | P1 | 288 | 0 | 0.195 | 0.310 | 0.367 | 0.637 |
| Empty | P2 | 288 | 0 | 0.194 | 0.289 | 0.375 | 0.412 |
| Empty | M2 | 288 | 0 | 0.181 | 0.356 | 0.869 | 1.118 |
| One | M1 | 288 | 0 | 0.415 | 0.839 | 1.276 | 2.618 |
| One | P1 | 288 | 0 | 0.421 | 0.693 | 1.054 | 2.016 |
| One | P2 | 288 | 0 | 0.366 | 0.570 | 0.959 | 1.130 |
| One | M2 | 288 | 0 | 0.379 | 0.828 | 1.699 | 2.139 |
| Six | M1 | 288 | 10 | 1.400 | 2.699 | 3.816 | 6.492 |
| Six | P1 | 288 | 0 | 1.305 | 2.021 | 2.403 | 2.881 |
| Six | P2 | 288 | 0 | 1.050 | 1.658 | 1.986 | 2.252 |
| Six | M2 | 288 | 4 | 1.196 | 2.314 | 3.136 | 4.809 |
| Six death pairs | M1 | 6 | 6 | 27.205 | 49.386 | 49.386 | 49.386 |
| Six death pairs | P1 | 6 | 5 | 3.403 | 4.991 | 4.991 | 4.991 |
| Six death pairs | P2 | 6 | 5 | 3.290 | 4.737 | 4.737 | 4.737 |
| Six death pairs | M2 | 6 | 6 | 24.201 | 26.316 | 26.316 | 26.316 |
| Sixteen | M1 | 288 | 180 | 3.209 | 4.891 | 5.659 | 6.770 |
| Sixteen | P1 | 288 | 137 | 2.938 | 5.135 | 7.816 | 8.252 |
| Sixteen | P2 | 288 | 90 | 2.699 | 4.764 | 6.179 | 6.971 |
| Sixteen | M2 | 288 | 116 | 2.835 | 5.057 | 7.768 | 9.790 |
| Sixteen + 12 | M1 | 288 | 288 | 4.508 | 6.685 | 7.983 | 10.080 |
| Sixteen + 12 | P1 | 288 | 265 | 3.616 | 6.566 | 9.378 | 16.217 |
| Sixteen + 12 | P2 | 288 | 285 | 4.956 | 9.699 | 12.909 | 15.915 |
| Sixteen + 12 | M2 | 288 | 288 | 4.051 | 5.989 | 7.046 | 7.839 |

P cleared both six-actor pursuit windows, though control variance and
observed misses prevent a general guarantee. Sixteen living actors
before any death still missed 137 / 90 times. Adding twelve corpses
yielded 265 / 285 misses and a **worse p99 than M in both pairs**. Every
P arrival pair on the ramp went over. The original model's crowd controls
differed by 85 misses and the P crowd runs by 145. Two repeats establish
reproducible output here, with limited precision for timing estimates.

### Every step including release

| Fixture | Run | Steps | Over 3 | Median | p95 | p99 | Max |
|---|---|---|---|---|---|---|---|
| First | C1 | 302 | 11 | 0.525 | 1.841 | 15.651 | 19.380 |
| First | C2 | 302 | 10 | 0.467 | 2.254 | 15.382 | 23.816 |
| First | M1 | 302 | 9 | 0.489 | 2.116 | 13.909 | 18.764 |
| First | P1 | 302 | 6 | 0.446 | 1.241 | 4.383 | 10.770 |
| First | P2 | 302 | 5 | 0.439 | 1.260 | 4.527 | 9.804 |
| First | M2 | 302 | 8 | 0.493 | 1.254 | 11.439 | 19.121 |
| Crowd | C1 | 1180 | 365 | 2.617 | 4.995 | 6.955 | 12.354 |
| Crowd | C2 | 1180 | 280 | 2.547 | 4.532 | 5.937 | 10.865 |
| Crowd | M1 | 1180 | 428 | 2.755 | 5.110 | 7.105 | 14.368 |
| Crowd | P1 | 1180 | 298 | 2.542 | 4.314 | 6.120 | 32.396 |
| Crowd | P2 | 1180 | 443 | 2.788 | 4.851 | 6.201 | 9.153 |
| Crowd | M2 | 1180 | 527 | 2.900 | 4.722 | 6.186 | 7.872 |
| Survey | C1 | 1480 | 386 | 0.967 | 5.397 | 8.739 | 37.591 |
| Survey | C2 | 1480 | 358 | 1.011 | 5.175 | 8.529 | 43.816 |
| Survey | T1 | 1480 | 440 | 1.222 | 5.564 | 11.637 | 41.510 |
| Survey | T2 | 1480 | 388 | 1.014 | 5.000 | 9.929 | 34.587 |
| Survey | M1 | 1480 | 510 | 1.479 | 5.735 | 12.500 | 49.386 |
| Survey | P1 | 1480 | 430 | 1.360 | 5.046 | 7.945 | 18.244 |
| Survey | P2 | 1480 | 401 | 1.072 | 6.553 | 9.950 | 15.915 |
| Survey | M2 | 1480 | 437 | 1.276 | 5.172 | 10.684 | 42.156 |

### Where the time went

| Event | Run | Total | Entry | Deferred | Timers | Late | Engine | Receipt | CPU |
|---|---|---|---|---|---|---|---|---|---|
| Cold | M1 | 18.764 | 18.523 | 0.027 | 0.002 | 0.036 | 0.157 | 0.018 | 46.499 / 1.486 / 15.625 / 0.000 |
| Death | M1 | 10.226 | 0.660 | 9.072 | 0.008 | 0.041 | 0.351 | 0.094 | 23.879 / 6.044 / 15.625 / 0.000 |
| Six burst | M1 | 20.674 | 4.676 | 14.764 | 0.011 | 0.812 | 0.306 | 0.105 | 50.425 / 9.057 / 15.625 / 0.000 |
| Full return | M1 | 39.348 | 9.171 | 27.227 | 0.009 | 1.558 | 0.926 | 0.457 | 95.749 / 19.824 / 31.250 / 0.000 |
| Crowd 1/260 | M1 | 14.368 | 13.246 | 0.219 | 0.005 | 0.331 | 0.242 | 0.326 | 12.309 / 2.405 / 0.000 / 0.000 |
| Cold | P1 | 10.770 | 10.567 | 0.028 | 0.002 | 0.038 | 0.118 | 0.016 | 25.822 / 0.643 / 15.625 / 0.000 |
| Death | P1 | 3.551 | 0.554 | 0.947 | 0.005 | 1.610 | 0.325 | 0.111 | 4.759 / 1.603 / 0.000 / 0.000 |
| Six burst | P1 | 6.604 | 4.662 | 0.967 | 0.006 | 0.660 | 0.245 | 0.064 | 16.372 / 2.167 / 0.000 / 0.000 |
| Full return | P1 | 16.246 | 12.169 | 1.750 | 0.007 | 1.496 | 0.541 | 0.283 | 40.267 / 6.399 / 15.625 / 0.000 |
| Crowd 0/38 | P1 | 32.396 | 1.701 | 0.132 | 0.003 | 0.177 | 30.336 | 0.047 | 5.427 / 375.401 / 0.000 / 156.250 |
| Cold | P2 | 9.804 | 9.593 | 0.035 | 0.002 | 0.040 | 0.117 | 0.016 | 24.399 / 0.939 / 15.625 / 0.000 |
| Death | P2 | 1.920 | 0.558 | 0.951 | 0.006 | 0.036 | 0.278 | 0.092 | 4.435 / 1.274 / 0.000 / 0.000 |
| Six burst | P2 | 7.047 | 5.045 | 1.115 | 0.007 | 0.615 | 0.216 | 0.050 | 17.526 / 2.248 / 15.625 / 0.000 |
| Full return | P2 | 15.301 | 10.042 | 2.672 | 0.008 | 1.535 | 0.599 | 0.445 | 37.104 / 7.774 / 15.625 / 0.000 |
| Crowd 1/336 | P2 | 9.153 | 7.821 | 0.241 | 0.006 | 0.445 | 0.351 | 0.290 | 20.754 / 2.718 / 15.625 / 0.000 |
| Cold | M2 | 19.121 | 18.895 | 0.028 | 0.002 | 0.038 | 0.136 | 0.022 | 46.930 / 1.012 / 31.250 / 0.000 |
| Death | M2 | 11.439 | 0.675 | 10.178 | 0.009 | 0.047 | 0.450 | 0.080 | 26.355 / 7.147 / 15.625 / 0.000 |
| Six burst | M2 | 14.892 | 4.461 | 9.303 | 0.009 | 0.705 | 0.322 | 0.091 | 36.899 / 7.418 / 15.625 / 0.000 |
| Full return | M2 | 42.156 | 11.375 | 25.324 | 0.010 | 1.598 | 2.947 | 0.902 | 99.260 / 20.964 / 46.875 / 0.000 |
| Crowd 1/824 | M2 | 7.872 | 6.666 | 0.200 | 0.004 | 0.284 | 0.311 | 0.406 | 18.761 / 1.819 / 0.000 / 0.000 |

These contiguous intervals use the [first-use boundaries](RUNTIME_M2_FIRST_COSTS.md).
Entry includes the host and actor work. Engine includes synchronization
and waits. It cannot be attributed entirely to the physics solver.
Crowd gives the worst recorded step per process with room / local step
using zero-based indices. The 32.396 ms P1 interval occurred at step 38
with thirteen living actors and **no corpses**. It includes 30.336 ms
in the engine interval. The trace establishes the location of that delay
without assigning a cause to the model. In both P runs the entry
interval alone exceeded 3 ms on cold admission and both encounter bursts.

### Preparation and contact service in µs

| Fixture | Run | Reserve misses | Over 750 | Peak | Lease over 750 | Lease peak | Contact read | Compile |
|---|---|---|---|---|---|---|---|---|
| First | M1 | 5 | 0 | 572 | 0 | – | 1699 | 0 |
| First | P1 | 5 | 0 | 456 | 0 | – | 1164 | 349 |
| First | P2 | 5 | 0 | 626 | 0 | – | 1278 | 330 |
| First | M2 | 5 | 0 | 593 | 0 | – | 1867 | 0 |
| Crowd | M1 | 22 | 1 | 899 | 26 | 2099 | 186793 | 0 |
| Crowd | P1 | 22 | 0 | 540 | 11 | 1174 | 87047 | 275 |
| Crowd | P2 | 22 | 0 | 649 | 13 | 2121 | 100918 | 234 |
| Crowd | M2 | 22 | 0 | 735 | 22 | 2555 | 186128 | 0 |
| Survey | M1 | 54 | 1 | 1082 | 0 | – | 134814 | 0 |
| Survey | P1 | 54 | 0 | 549 | 0 | – | 75299 | 707 |
| Survey | P2 | 54 | 1 | 816 | 0 | – | 94364 | 450 |
| Survey | M2 | 54 | 0 | 614 | 0 | – | 122069 | 0 |

Reserve misses require synchronous work. Over 750 and Peak refer to the
supply owner. Lease columns refer to the saved-body grants in the crowd
fixture. Contact read and compile sum observed work across the fixture.
A dash indicates no separate lease sample. No aggregation of independent
peaks. One owner exceeding 750 µs is sufficient to fail the combined
allowance. Individual passes cannot establish that the sum fits.

### CPU and allocation indicators

CPU columns give main / observed pool million cycles followed by main /
observed pool CPU ms. Windows time increments are coarse. A zero may
reflect quantization. Compare the main and pool costs separately. They
can overlap. The death table pairs complete step CPU with net changes
sampled inside its callbacks. All net cells report nodes / engine static
bytes / objects. Removing hand segmentation eliminates 30 net new nodes
per intact death in these samples.

| Run | Death | ms | Step CPU | Nested net |
|---|---|---|---|---|
| M1 | Single | 10.226 | 23.879 / 6.044 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| M1 | Dual | 18.374 | 44.461 / 8.220 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |
| P1 | Single | 3.551 | 4.759 / 1.603 / 0.000 / 0.000 | 0 / 275,776 / 16 |
| P1 | Dual | 1.824 | 4.217 / 0.992 / 0.000 / 0.000 | 0 / 545,704 / 30 |
| P2 | Single | 1.920 | 4.435 / 1.274 / 0.000 / 0.000 | 0 / 275,776 / 16 |
| P2 | Dual | 2.000 | 4.815 / 2.274 / 0.000 / 0.000 | 0 / 545,704 / 30 |
| M2 | Single | 11.439 | 26.355 / 7.147 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| M2 | Dual | 17.784 | 43.070 / 8.969 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |

| Fixture | Run | Setup | Steps | Drain | Steps CPU | Setup + drain CPU |
|---|---|---|---|---|---|---|
| First | M1 | 247.475 | 264.204 | 5.661 | 570.480 / 348.743 / 265.625 / 62.500 | 618.730 / 0.000 / 250.000 / 0.000 |
| First | P1 | 218.198 | 160.205 | 5.650 | 357.585 / 273.953 / 125.000 / 0.000 | 543.279 / 0.000 / 203.125 / 0.000 |
| First | P2 | 234.195 | 159.735 | 5.842 | 356.263 / 296.989 / 156.250 / 0.000 | 545.705 / 0.000 / 250.000 / 0.000 |
| First | M2 | 234.505 | 245.957 | 6.608 | 571.257 / 377.588 / 250.000 / 250.000 | 599.213 / 0.000 / 234.375 / 0.000 |
| Crowd | M1 | 137.529 | 3536.071 | 2.249 | 7985.096 / 1987.972 / 3265.625 / 687.500 | 317.698 / 0.059 / 140.625 / 0.000 |
| Crowd | P1 | 134.411 | 3277.272 | 2.292 | 7512.116 / 2794.793 / 3046.875 / 1359.375 | 313.366 / 0.000 / 125.000 / 0.000 |
| Crowd | P2 | 153.289 | 3547.423 | 2.148 | 8399.305 / 2260.857 / 3453.125 / 625.000 | 367.988 / 0.000 / 171.875 / 0.000 |
| Crowd | M2 | 149.370 | 3624.616 | 2.353 | 8541.339 / 2293.445 / 3281.250 / 421.875 | 354.892 / 0.000 / 156.250 / 0.000 |
| Survey | M1 | 215.948 | 3503.068 | 5.125 | 8323.021 / 4728.827 / 3343.750 / 2015.625 | 542.129 / 0.000 / 203.125 / 0.000 |
| Survey | P1 | 203.431 | 2919.036 | 5.174 | 6760.244 / 3077.875 / 2687.500 / 1312.500 | 505.271 / 0.000 / 203.125 / 0.000 |
| Survey | P2 | 153.736 | 3119.665 | 3.884 | 7099.249 / 3070.732 / 2796.875 / 2359.375 | 389.159 / 0.000 / 156.250 / 0.000 |
| Survey | M2 | 163.848 | 3127.675 | 4.714 | 7148.634 / 3949.495 / 3109.375 / 1468.750 | 400.935 / 0.000 / 156.250 / 0.000 |

| Fixture | Run | Setup net | Sampled net | Drain net | Peaks MiB |
|---|---|---|---|---|---|
| First | M1 | 564 / 11,548,037 / 2,201 | 0 / 1,779,884 / 108 | -472 / -7,258,876 / -1,786 | 220.88 / 169.74 |
| First | P1 | 564 / 11,473,417 / 2,055 | 0 / 1,622,604 / 33 | -472 / -7,365,568 / -1,834 | 215.91 / 145.47 |
| First | P2 | 564 / 11,473,417 / 2,055 | 0 / 1,622,604 / 33 | -472 / -7,365,568 / -1,834 | 215.40 / 145.47 |
| First | M2 | 564 / 11,548,037 / 2,201 | 0 / 1,779,884 / 108 | -472 / -7,258,876 / -1,786 | 221.99 / 169.74 |
| Crowd | M1 | 2,090 / 17,255,405 / 2,989 | -1,866 / -9,045,350 / -2,322 | -224 / -2,898,904 / -612 | 235.17 / 153.93 |
| Crowd | P1 | 2,090 / 16,725,117 / 2,482 | -1,866 / -8,714,430 / -1,962 | -224 / -2,787,392 / -464 | 231.88 / 150.67 |
| Crowd | P2 | 2,090 / 16,725,117 / 2,482 | -1,866 / -8,716,782 / -1,962 | -224 / -2,787,392 / -464 | 231.66 / 150.67 |
| Crowd | M2 | 2,090 / 17,255,405 / 2,989 | -1,866 / -9,045,350 / -2,322 | -224 / -2,898,904 / -612 | 235.91 / 153.93 |
| Survey | M1 | 2,956 / 23,663,937 / 4,215 | -2,626 / -13,170,392 / -3,670 | -330 / -4,641,386 / -537 | 253.76 / 167.17 |
| Survey | P1 | 2,956 / 22,852,297 / 3,426 | -2,626 / -12,295,396 / -2,818 | -330 / -4,763,430 / -602 | 243.49 / 158.80 |
| Survey | P2 | 2,956 / 22,852,297 / 3,426 | -2,626 / -12,295,396 / -2,818 | -330 / -4,763,430 / -602 | 244.09 / 158.80 |
| Survey | M2 | 2,956 / 23,663,937 / 4,215 | -2,626 / -13,186,592 / -3,670 | -330 / -4,641,386 / -537 | 254.20 / 167.15 |

Setup includes room opening and any pre-step binding. Drain covers freeing
the enclosing scenes. Peak MiB gives process working set / engine static
peak, including observers and earlier rooms in that process. Sampled net
sums the nested measurements, limited to the main 161 samples for First.
The other fixtures sample each step. These observations cannot count
transient solver allocations or certify absence of leaks. No rendering
GPU work applies. The results cover the three declared fixtures. They
do not qualify terrain routes, actual weapons, rendering, network traffic,
mixed vehicles, durable storage, larger populations or a replacement set
of content.

## Reproduction and retained evidence

Run the offline audit from `TerraForest` with the local retained store.
The first command verifies the measurements. The second **must exit 2**
for this result. The synthetic checks use no engine or capture store.

```powershell
py -3 -B tools/analyze_resident_bounded.py --check
py -3 -B tools/analyze_resident_bounded.py --check --require-pass
py -3 -B tools/test_analyze_resident_bounded.py
```

The trial implementation stays local and disabled. On the preserved
development checkout the protected reproduction is shown below. This
is a record of the procedure. The stopping condition has already been
met. Do not spend a scored attempt on it.

```powershell
py -3 -B tools/build_resident_world.py
py -3 -B tools/run_resident_world_step.py shape-pairs
```

The local launcher enables `--tf-resident-primitives` for P only,
on top of the debug resident owner, first-use and shared model
switches. The controller, private binding, primitive profile, test
instruments, launcher, build and receipts are pinned in the local
manifests. The replay verifies their hashes and the exact fixed command,
private desktop, run order, engine, source, asset digests and observed
power conditions. Keep the existing imported R4 reference within
[GAP-002](LICENSE_INVENTORY.md). No new asset or external dependency
was admitted. Original code is 0BSD. Original documentation is CC0.

Under `reports/retained_artifacts` use the named stage in
`resident-bounded-<stage>-20261217.archive.json`. Read older consoles
through the retained store. These artifacts are local. A fresh checkout
alone cannot reconstruct the trial.

| Stage and fixture in execution order | Protected capture IDs |
|---|---|
| controls · First | `20261217T131837682664Z` · `20261217T131852812369Z` |
| controls · Crowd | `20261217T131906326534Z` · `20261217T131923985267Z` |
| controls · Survey | `20261217T131940206009Z` · `20261217T132001371829Z` |
| targets · Survey | `20261217T132132032285Z` · `20261217T132227515344Z` |
| owner · First | `20261217T132828930310Z` · `20261217T132844125004Z` · `20261217T132857347186Z` · `20261217T132910744895Z` |
| owner · Crowd | `20261217T132924896024Z` · `20261217T132947317709Z` · `20261217T133004483903Z` · `20261217T133023242783Z` |
| owner · Survey | `20261217T133041972021Z` · `20261217T133200440749Z` · `20261217T133231320830Z` · `20261217T133250711043Z` |

The following diagnostics were excluded before the paired measurements and retained separately.

* `observer` · `20261217T131657946686Z`. The process reported a Windows
  certificate-store error and the shooter obstructed the original queries.
* `admission` · `20261217T132520378390Z`, `20261217T132534824224Z`.
  An incomplete comparison stopped on first P admission.
* `signals` · `20261217T132637177576Z`. Ordinary attachment sent shape
  change notifications. P now validates the dimensions, margin and
  solver bias and rejects actual physical edits.
