<!-- SPDX-License-Identifier: CC0-1.0 -->
# First-use costs and stopping decision

17 December 2026 · [Architecture](RUNTIME_M2_FIRST_USE.md) ·
[Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap) ·
[Offline verification](../tools/analyze_resident_first_use.py)

**Stop before adoption.** The first-use path is implemented locally.
M2 is still at one of two comparisons. No scored or rendered run.
No full-game headroom estimate. Legion Quiet Mode stayed active.

## What moved

The complete warm two-actor step went from **9.871 to 4.504 ms**
and **7.654 to 4.664 ms**. Inside the spawn calls, the main thread used
17.380 and 17.999 million cycles in the controls, then 9.811 and
10.030 million cycles in the candidates. These savings exceed the
original warm-pair wall spread of 0.841 ms and the two later controls'
2.217 ms spread. Two observations cannot bound the worst case.

The live rig itself took a combined 2.073 and 2.063 ms at cold admission,
compared with 2.057 and 2.315 ms. That does not establish a separate
registration improvement. The spent work includes model preparation and
a larger supply at startup. Across the three measured worlds, including
open and free, the captured costs rose from 471.971 to 496.328 ms and
419.926 to 482.435 ms. A smaller allocation at admission is only a
local saving.

| Candidate | Complete ms | Nested Jolt construction ms | Remainder if construction were free, ms |
|---|---|---|---|
| F1 cold pair | 18.837 | 6.120 | 12.717 |
| F2 cold pair | 18.674 | 7.618 | 11.056 |
| F1 death | 13.817 | 9.312 | 4.505 |
| F2 death | 13.101 | 7.235 | 5.866 |
| F1 dual death | 22.255 | 17.066 | 5.189 |
| F2 dual death | 21.480 | 17.440 | 4.040 |

This is a subtraction within each observation. The rest interval for a
cold pair includes staging and the private-space queries. For death,
the interval covers the owner-thread hull queries. Even removing those
whole intervals on paper leaves all six steps over budget. No actual
saving is assigned to that subtraction. The two simultaneous deaths
took longer in both pairs, even with one additional worker dispatch
overlapping the preceding delivery. Their later engine windows were
0.271 and 0.227 ms in the candidate. Keep the much larger
[historical route intervals](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
charged separately.

## Correctness and coverage

* Two unchanged M2.5 processes, then an alternating D, F, D, F series.
  D uses the existing authority. F adds the new reserve, worker handoff
  and first-solve deadline. Each final pair uses the same engine, native
  build, scripts, assets and fixed route grants. The two pre-change
  controls lack the extra deferred world and detailed binding probes.
  Use them for reference behavior and noise only.
* 160 movement observations, 616 slides, 2,310 live contact points,
  48 live and 12 restored samples including six held frames, the same
  save and handoff, the same first contact and support decisions.
  The live host records 273 living turns and 46 physical turns before
  restore. Three picture transitions keep the simulation. The saved
  fixture first cancels at offset 2, then publishes at offset 75.
* The final build compares the capsule and all 15 bone offsets, joint
  frames, point arrays, node, bone and server transforms at seven
  checkpoints. The reference capsule error and provisional rig failures
  remain in the [archive](DEVELOPMENT_RETENTION.md#resident-first-use-2026-12-17).
  Raw contact enumeration varies. Compare the entire ordered packet and
  reviewed decision, including every repeated entry.
* One new pose uses 45 shapes with 8,211 points and 14 constraints.
  Pressure admits and releases seven generations with two seats. Four
  tasks launch and join, two outputs are discarded, one edited hand
  invalidates a snapshot and one replacement finds the seats occupied.
  Two exact fallbacks finish on the same step. Two deaths are delivered
  in order. All poses and ordered records match.
* The extra admission test uses the real population manager with a
  fixed record source. It withdraws the first request before assembly.
  Both modes finish the next preparation before the same eligibility
  tick. One resident enters, seven post-step observations and the two
  store writes agree, and all unused bodies are released. This check
  holds the eligibility decision fixed. Natural timing under an
  unrestricted population stream remains open.
* The unchanged 1,328-byte save was replayed in 12 processes. Each
  exercised full, paused, missing hand, missing head, early, late
  and retry cases. All six successful generations per process matched
  the historical reference for their cache history, including 16
  downstream states and ordered contacts each. The deliberately late
  generation stayed hidden. The full body appeared on eligible tick 73
  across rates. The empty and primed references still differ.
* All four streamed scenarios satisfied their built-in interaction checks.
  The stronger replay comparison failed in the second D control. The
  stored initial player and home transforms, body and death hashes,
  and 8,170 generated points by count matched. Motion matched the
  previous reference at observations 0–2. At 3 it diverged while
  the ordered contacts still matched. Contacts diverged at 4. All
  15 phase summaries changed. That run detected zero patch ties
  and counted 677,674 points. The other three runs matched all 4,650
  observations, three patch ties and 783,157 points. Both candidate
  runs closed their two first readers. The missing ties are a downstream
  observation. The logs do not establish which individual bone, player
  field, world state or internal solver decision caused the difference.
  No streamed cost comparison qualifies.
* The SHA-256 of the concatenated motion and contact digests was
  `0e8e111c87fb136710566cb5a8be1654f1a34f6218e27593c4fc7d5b0da6b005`
  for both F runs and the first D run, and
  `ca20ebc71c30bb51b24aebbc24e01f0a54cd8806a1bc611fff49ff43aab7998c`
  for the second D run. Keep both. If the architecture changes again,
  capture per-body fields and supporting surface identities across
  observations 0–4 before accepting the next paired series.
* Ordinary lifecycle, collision cloud, restore and reactivation checks
  passed with the debug path off. The native contract replay covered
  876 slots and 12 publications and detected the two known historical
  wake mismatches.

## Reading the evidence

The Steam build ran headless on a protected desktop at 60 physics ticks
per second on AC. The clocks measure work directly. No GPU pass runs.
The outer QPC clock starts at the scene-tree physics callback and closes
after the resident process signal, including the final stamp. The six
adjacent intervals cover entry through the late physics observer,
deferred calls, timers, a later deferred marker, the interval through
process entry and the signal through receipt. The engine interval includes
scene and server work, waits and handoff. No attribution to individual
engine jobs. The owner uses a second monotonic clock between physics
entry and process or next physics entry. It checks catch-up independently.
These are overlapping observations.

Mcycles are millions of thread cycles. The pool covers threads reached
by the discovery group. CPU counters use 100 ns units with coarse Windows
updates. A zero reading cannot establish zero work. Switches are observed
context changes. The worker join is elapsed owner wait. Neither a switch
nor a wait bitmap assigns exact scheduler time. The nested scopes include
their own probes. Never add nested clocks to a containing interval.

Controller phase counters can include earlier preparation. The cold
supply prepares visual packets at startup and installs them at placement.
The controller's visual column measures its own remaining bake call.
Rig time includes assembly and registration. The whole-world sums include
observed steps, opening and disposal calls only. They exclude test report
formatting and comparisons between steps. Allocation evidence consists
of net node, engine byte and object changes, peak working set and Godot
peak memory. No count of all transient allocations or individual Jolt
allocations is available.

The local offsets start at zero per block. In live, offset 3 admits the
pair and 115 activates the death. In pressure, pairs arrive at 2, 14 and
26 with transitions at 4, 16 and 28. The deferred experiment uses 12
ticks. Refill stage 0 instantiates a scene and stage 3 prepares anatomy.
The reload table reports the standard full body's visible tick, draw
count and maximum draw service, then over-budget service calls across
all seven cases after each request. The owner peak and miss count cover
the whole test including priming. Streamed peaks include the test's
world work and probes. A dash indicates missing coverage or an inapplicable
field. No timing threshold was relaxed.

Blocked by fixed steps, forest preparation, forest steps, refill, reload steps, saved preparation, streamed repeatability.

<!-- first-costs -->
### Complete wall time in ms

| Run | Cold pair | Death | Publish | Retire | Warm pair | Dual | Edited | Replaced | Over 3 ms |
|---|---|---|---|---|---|---|---|---|---|
| D1 | 22.912 | 13.424 | 4.292 | 1.738 | 11.173 | 22.319 | 12.130 | 19.203 | 12 / 290 |
| D2 | 23.341 | 10.945 | 1.854 | 1.323 | 10.332 | 21.238 | 13.042 | 17.876 | 8 / 290 |
| D3 | 28.585 | 12.312 | 1.764 | 1.282 | 9.871 | 19.358 | 9.996 | 15.409 | 10 / 302 |
| F1 | 18.837 | 13.817 | 2.084 | 1.315 | 4.504 | 22.255 | 10.909 | 15.443 | 8 / 302 |
| D4 | 21.374 | 12.580 | 1.790 | 1.470 | 7.654 | 19.345 | 10.439 | 15.534 | 10 / 302 |
| F2 | 18.674 | 13.101 | 1.778 | 1.265 | 4.664 | 21.480 | 10.859 | 15.746 | 10 / 302 |

### Disjoint step intervals in ms

| Run | Event | Actors | Deferred | Timers | Late | Engine | Receive | Switches | Main / pool Mcycles · main / pool CPU ms |
|---|---|---|---|---|---|---|---|---|---|
| D1 | Admit | 22.584 | 0.026 | 0.002 | 0.036 | 0.110 | 0.154 | 12 | 56.468 / 0.688 / 15.625 / 0.000 |
| D1 | Death | 0.338 | 12.585 | 0.009 | 0.045 | 0.336 | 0.111 | 5 | 27.876 / 5.394 / 0.000 / 0.000 |
| D1 | Dual | 0.525 | 21.411 | 0.010 | 0.038 | 0.262 | 0.072 | 15 | 50.343 / 10.712 / 15.625 / 0.000 |
| D2 | Admit | 23.043 | 0.027 | 0.002 | 0.118 | 0.130 | 0.021 | 6 | 57.961 / 1.423 / 31.250 / 0.000 |
| D2 | Death | 0.489 | 9.998 | 0.010 | 0.049 | 0.318 | 0.082 | 7 | 24.950 / 5.908 / 15.625 / 0.000 |
| D2 | Dual | 0.612 | 20.255 | 0.011 | 0.058 | 0.230 | 0.072 | 8 | 48.098 / 9.653 / 15.625 / 0.000 |
| D3 | Admit | 28.259 | 0.024 | 0.002 | 0.034 | 0.244 | 0.022 | 13 | 47.841 / 1.648 / 31.250 / 0.000 |
| D3 | Death | 0.371 | 11.513 | 0.010 | 0.047 | 0.290 | 0.082 | 6 | 28.278 / 6.122 / 15.625 / 109.375 |
| D3 | Dual | 0.393 | 18.625 | 0.008 | 0.031 | 0.235 | 0.066 | 6 | 43.287 / 8.530 / 15.625 / 0.000 |
| F1 | Admit | 18.596 | 0.032 | 0.002 | 0.043 | 0.148 | 0.016 | 16 | 45.727 / 1.221 / 15.625 / 0.000 |
| F1 | Death | 0.497 | 12.724 | 0.011 | 0.069 | 0.400 | 0.115 | 7 | 31.624 / 7.672 / 15.625 / 0.000 |
| F1 | Dual | 0.552 | 21.322 | 0.009 | 0.038 | 0.271 | 0.063 | 11 | 53.207 / 8.950 / 15.625 / 0.000 |
| D4 | Admit | 21.045 | 0.028 | 0.002 | 0.037 | 0.243 | 0.018 | 19 | 48.507 / 1.726 / 15.625 / 0.000 |
| D4 | Death | 0.328 | 11.749 | 0.007 | 0.038 | 0.343 | 0.114 | 5 | 23.547 / 5.313 / 15.625 / 0.000 |
| D4 | Dual | 0.419 | 18.602 | 0.007 | 0.029 | 0.236 | 0.051 | 5 | 44.151 / 8.440 / 15.625 / 0.000 |
| F2 | Admit | 18.453 | 0.026 | 0.005 | 0.034 | 0.140 | 0.016 | 9 | 46.018 / 0.761 / 15.625 / 0.000 |
| F2 | Death | 0.463 | 12.157 | 0.008 | 0.042 | 0.328 | 0.103 | 8 | 23.990 / 5.760 / 15.625 / 0.000 |
| F2 | Dual | 0.607 | 20.551 | 0.008 | 0.035 | 0.227 | 0.052 | 7 | 45.399 / 9.084 / 15.625 / 0.000 |

### Cold pair controller stages in µs

| Run | Scene | Parts | Anatomy | Fit | Visual packets | Rig | Animation |
|---|---|---|---|---|---|---|---|
| D1 | 1213 | 265 | 3810 | 10178 | 1324 | 2263 | 1668 |
| D2 | 2130 | 363 | 5457 | 7862 | 1223 | 2260 | 1586 |
| D3 | 4767 | 279 | 5160 | 7504 | 3125 | 2057 | 1625 |
| F1 | 1083 | 252 | 3897 | 7014 | 323 | 2073 | 2930 |
| D4 | 1204 | 259 | 5034 | 7329 | 1237 | 2315 | 1655 |
| F2 | 1244 | 272 | 3801 | 8518 | 330 | 2063 | 1775 |

### Nested construction in µs

| Run | Compile | Rest | Bind | Capture | Join | Build | Largest | Install | Activate | Both builds |
|---|---|---|---|---|---|---|---|---|---|---|
| D1 | 3955 | 6159 | 328 | 2 | 2128 | 8796 | 2541 | 505 | 870 | — |
| D2 | 1319 | 6467 | 337 | 3 | 857 | 7426 | 2465 | 508 | 887 | — |
| D3 | 1091 | 6356 | 2198 | 3 | 953 | 8829 | 2646 | 534 | 931 | 14174 |
| F1 | 896 | 6120 | 432 | 89 | 1019 | 9312 | 2524 | 678 | 1454 | 17066 |
| D4 | 811 | 6452 | 342 | 2 | 2871 | 7285 | 2522 | 482 | 860 | 14400 |
| F2 | 1534 | 7618 | 338 | 96 | 922 | 7235 | 2359 | 418 | 833 | 17440 |

### Admission and activation scopes

| Run | Scope | Wall ms | Main / pool Mcycles · main / pool CPU ms | Net nodes / bytes / objects |
|---|---|---|---|---|
| D1 | Cold pair | 21.576 | 53.279 / 0.000 / 15.625 / 0.000 | 158 / 2,790,118 / 351 |
| D1 | Warm pair | 10.660 | 26.447 / 0.000 / 15.625 / 0.000 | 158 / 1,106,466 / 258 |
| D1 | Unstocked | 19.352 | 41.172 / 0.000 / 31.250 / 0.000 | 395 / 2,644,307 / 598 |
| D1 | Death | 13.423 | 27.889 / 5.394 / 0.000 / 0.000 | 30 / 835,172 / 46 |
| D1 | Dual | 22.316 | 50.348 / 10.712 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |
| D2 | Cold pair | 21.779 | 54.138 / 0.000 / 31.250 / 0.000 | 158 / 2,790,118 / 351 |
| D2 | Warm pair | 9.756 | 24.350 / 0.000 / 15.625 / 0.000 | 158 / 1,106,466 / 258 |
| D2 | Unstocked | 17.139 | 42.678 / 0.000 / 31.250 / 0.000 | 395 / 2,644,307 / 598 |
| D2 | Death | 10.940 | 24.947 / 5.908 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| D2 | Dual | 21.227 | 48.084 / 9.653 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |
| D3 | Cold pair | 27.253 | 44.852 / 0.043 / 31.250 / 0.000 | 158 / 2,790,582 / 351 |
| D3 | Warm pair | 9.411 | 17.380 / 0.026 / 0.000 / 0.000 | 158 / 1,106,782 / 258 |
| D3 | Unstocked | 15.633 | 38.001 / 0.000 / 0.000 / 0.000 | 395 / 2,645,171 / 598 |
| D3 | Death | 12.310 | 28.282 / 6.122 / 15.625 / 109.375 | 30 / 835,172 / 46 |
| D3 | Dual | 19.357 | 43.296 / 8.530 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |
| F1 | Cold pair | 17.368 | 42.288 / 0.000 / 15.625 / 0.000 | 64 / 1,659,220 / 145 |
| F1 | Warm pair | 3.933 | 9.811 / 0.000 / 0.000 / 0.000 | 64 / 376,060 / 36 |
| F1 | Unstocked | 16.517 | 40.962 / 3.383 / 31.250 / 0.000 | 395 / 2,790,255 / 598 |
| F1 | Death | 13.815 | 31.635 / 7.672 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| F1 | Dual | 22.253 | 53.213 / 8.950 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |
| D4 | Cold pair | 19.903 | 45.341 / 0.000 / 15.625 / 0.000 | 158 / 2,790,582 / 351 |
| D4 | Warm pair | 7.220 | 17.999 / 0.360 / 15.625 / 0.000 | 158 / 1,106,782 / 258 |
| D4 | Unstocked | 16.840 | 41.430 / 0.000 / 15.625 / 0.000 | 395 / 2,645,171 / 598 |
| D4 | Death | 12.583 | 23.568 / 5.313 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| D4 | Dual | 19.336 | 44.153 / 8.333 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |
| F2 | Cold pair | 17.402 | 43.068 / 0.000 / 15.625 / 0.000 | 64 / 1,659,220 / 145 |
| F2 | Warm pair | 4.097 | 10.030 / 0.000 / 0.000 / 0.000 | 64 / 376,060 / 36 |
| F2 | Unstocked | 15.326 | 37.832 / 3.814 / 31.250 / 0.000 | 395 / 2,790,255 / 598 |
| F2 | Death | 13.098 | 23.993 / 5.760 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| F2 | Dual | 21.473 | 45.380 / 9.015 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |

### Reserve and completion in µs

| Run | World | Load | Admits | Rig | Miss | Slices | Refill | Over 750 | Peak | Stage | Solved | Receive peak |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| F1 | Live | 2744 | 2 | 2073 | 0 | 94 | 8354 | 0 | 466 | 0 | 2 | 84 |
| F1 | Pressure | 3607 | 2 | 1923 | 5 | 3 | 618 | 0 | 369 | 0 | 4 | 101 |
| F1 | Deferred | 4162 | 1 | 1099 | 0 | 8 | 1115 | 0 | 417 | 0 | 0 | 23 |
| F2 | Live | 5815 | 2 | 2063 | 0 | 94 | 8450 | 1 | 787 | 3 | 2 | 73 |
| F2 | Pressure | 5267 | 2 | 1934 | 5 | 3 | 606 | 0 | 369 | 0 | 4 | 59 |
| F2 | Deferred | 3578 | 1 | 936 | 0 | 8 | 1041 | 0 | 353 | 0 | 0 | 21 |

### Whole worlds

| Run | Step sum ms | Switches | Main / pool Mcycles · main / pool CPU ms | Peak working set / Godot MiB | With open and free ms |
|---|---|---|---|---|---|
| D1 | 287.033 | 674 | 630.404 / 343.016 / 234.375 / 93.750 | 213.01 / 142.31 | 431.232 |
| D2 | 246.783 | 559 | 578.295 / 364.129 / 250.000 / 109.375 | 214.08 / 142.31 | 392.649 |
| D3 | 283.683 | 553 | 538.425 / 904.999 / 250.000 / 406.250 | 214.65 / 143.64 | 471.971 |
| F1 | 266.094 | 731 | 616.029 / 377.450 / 250.000 / 31.250 | 215.04 / 143.64 | 496.328 |
| D4 | 243.708 | 645 | 526.257 / 288.998 / 218.750 / 46.875 | 215.73 / 143.64 | 419.926 |
| F2 | 254.031 | 617 | 530.158 / 253.854 / 171.875 / 46.875 | 214.97 / 143.64 | 482.435 |

### Setup and teardown

| Run | Scope | Wall ms by world | Main / pool Mcycles · main / pool CPU ms | Net nodes / bytes / objects |
|---|---|---|---|---|
| D1 | Open | 83.124 / 57.403 | 335.386 / 0.000 / 156.250 / 0.000 | 188 / 6,491,085 / 1,032 |
| D1 | Free | 1.923 / 1.748 | 9.047 / 0.000 / 0.000 / 0.000 | -190 / -3,769,736 / -1,023 |
| D2 | Open | 91.504 / 50.257 | 328.523 / 0.000 / 140.625 / 0.000 | 188 / 6,491,085 / 1,032 |
| D2 | Free | 1.636 / 2.469 | 10.040 / 0.000 / 0.000 / 0.000 | -190 / -3,769,736 / -1,023 |
| D3 | Open | 82.603 / 52.670 / 48.495 | 432.719 / 0.000 / 156.250 / 0.000 | 282 / 8,743,766 / 1,543 |
| D3 | Free | 1.564 / 1.487 / 1.470 | 11.263 / 0.000 / 0.000 / 0.000 | -285 / -5,651,048 / -1,534 |
| F1 | Open | 102.441 / 60.118 / 61.852 | 548.778 / 0.000 / 234.375 / 0.000 | 564 / 11,437,797 / 2,197 |
| F1 | Free | 2.012 / 1.761 / 2.050 | 14.423 / 0.000 / 0.000 / 0.000 | -472 / -6,773,972 / -1,768 |
| D4 | Open | 76.920 / 48.610 / 45.994 | 405.419 / 0.000 / 156.250 / 0.000 | 282 / 8,743,766 / 1,543 |
| D4 | Free | 1.671 / 1.534 / 1.489 | 11.535 / 0.000 / 15.625 / 0.000 | -285 / -5,651,048 / -1,534 |
| F2 | Open | 110.377 / 56.503 / 56.130 | 501.014 / 0.000 / 218.750 / 0.000 | 564 / 11,437,797 / 2,197 |
| F2 | Free | 1.975 / 1.793 / 1.627 | 13.168 / 0.000 / 0.000 / 0.000 | -472 / -6,773,972 / -1,768 |

### All missed steps by local offset and wall ms

| Run | Live including settle | Reload | Pressure | Deferred |
|---|---|---|---|---|
| D1 | 3 (22.912), 24 (3.046), 46 (4.789), 115 (13.424) | 31 (5.595), 75 (4.292) | 2 (11.173), 4 (22.319), 14 (7.073), 16 (12.130), 26 (10.217), 28 (19.203) | — |
| D2 | 3 (23.341), 115 (10.945) | — | 2 (10.332), 4 (21.238), 14 (7.481), 16 (13.042), 26 (7.423), 28 (17.876) | — |
| D3 | 3 (28.585), 27 (30.915), 115 (12.312) | — | 2 (9.871), 4 (19.358), 14 (6.766), 16 (9.996), 26 (6.547), 28 (15.409) | 3 (5.980) |
| F1 | 3 (18.837), 115 (13.817) | — | 2 (4.504), 4 (22.255), 14 (7.819), 16 (10.909), 26 (6.554), 28 (15.443) | — |
| D4 | 3 (21.374), 59 (3.489), 115 (12.580) | — | 2 (7.654), 4 (19.345), 14 (6.895), 16 (10.439), 26 (7.597), 28 (15.534) | 3 (4.530) |
| F2 | 3 (18.674), 5 (3.900), 115 (13.101) | 31 (5.594) | 2 (4.664), 4 (21.480), 14 (6.675), 16 (10.859), 26 (6.635), 28 (15.746) | — |

### Raw ordering and complete records

| Run | Live raw Δ | Reload raw Δ | Ordered Δ | Pose Δ | Collect µs |
|---|---|---|---|---|---|
| D1 | 0 | 0 | 0 | 0 | 1706 |
| D2 | 0 | 6 | 0 | 0 | 1594 |
| D3 | 0 | 6 | 0 | 0 | 1185 |
| F1 | 0 | 6 | 0 | 0 | 1442 |
| D4 | 0 | 0 | 0 | 0 | 1345 |
| F2 | 0 | 6 | 0 | 0 | 1204 |

### Reload and catch-up

| Mode | Model | Hz | Tick | Draws | Max draw µs | Ticks >750 µs | Max tick µs | Catch-up | Steps >3 ms | Peak µs |
|---|---|---|---|---|---|---|---|---|---|---|
| D | Empty | 30 | 73 | 37 | 4134 | 45 | 3820 | — | — | — |
| F | Empty | 30 | 73 | 37 | 6156 | 73 | 5850 | 304 | 15 | 12081 |
| D | Empty | 60 | 73 | 73 | 7988 | 41 | 7988 | — | — | — |
| F | Empty | 60 | 73 | 73 | 5695 | 43 | 6450 | 0 | 10 | 6565 |
| D | Empty | 120 | 73 | 73 | 3593 | 41 | 3593 | — | — | — |
| F | Empty | 120 | 73 | 73 | 3511 | 33 | 3511 | 0 | 2 | 4441 |
| D | Primed | 30 | 73 | 37 | 4739 | 36 | 2888 | — | — | — |
| F | Primed | 30 | 73 | 37 | 2859 | 34 | 2108 | 305 | 3 | 17730 |
| D | Primed | 60 | 73 | 73 | 2157 | 40 | 4545 | — | — | — |
| F | Primed | 60 | 73 | 73 | 2289 | 39 | 2548 | 0 | 5 | 17138 |
| D | Primed | 120 | 73 | 73 | 2335 | 32 | 2335 | — | — | — |
| F | Primed | 120 | 73 | 73 | 2148 | 35 | 2861 | 0 | 3 | 16672 |

### Streamed interaction

| Mode | Points | Seams | Collect µs | Peak read µs | Over 750 µs | Max grant µs | Refill >750 | Max refill µs | Steps >3 ms | Peak µs |
|---|---|---|---|---|---|---|---|---|---|---|
| D | 783157 | 3 | 304447 | 1588 | 10 | 7894 | — | — | — | — |
| F | 783157 | 3 | 295495 | 3456 | 10 | 5393 | 3 | 4650 | 36 | 54580 |
| D | 677674 | 0 | 281761 | 2992 | 10 | 7474 | — | — | — | — |
| F | 783157 | 3 | 287185 | 1433 | 6 | 3478 | 0 | 661 | 41 | 28840 |

| Mode | First motion Δ | Motion Δ | First packet Δ | Packet Δ | Phases Δ | Push counts | Historical match |
|---|---|---|---|---|---|---|---|
| D | — | 0 | — | 0 | 0 | 20 / 125 / 231 | Match |
| F | — | 0 | — | 0 | 0 | 20 / 125 / 231 | Match |
| D | 3 | 4647 | 4 | 4646 | 15 | 12 / 107 / 234 | Failed |
| F | — | 0 | — | 0 | 0 | 20 / 125 / 231 | Match |
<!-- /first-costs -->

## Reproduce

From `TerraForest`, the first two commands use the retained evidence and
offline tests. The verifier checks the decision record. Add
`--require-pass` to return a failing status when a gate is missed. The other commands require the local, disabled game files
and existing development tools. They run protected checks. Recreating the
pre-change controls requires the archived inputs. Do not mix builds.

```text
python -B tools/analyze_resident_first_use.py --check
python -B tools/test_analyze_resident_first_use.py
python -B tools/build_resident_world.py
python -B tools/run_resident_world_step.py first-use
python -B tools/run_resident_world_step.py first-schedule
python -B tools/run_resident_world_step.py first-forest
```

Use `first-controls` for two D runs, `first-pair` for D and F, and
`first-check` for a single F diagnostic. The [retained stages](DEVELOPMENT_RETENTION.md#resident-first-use-2026-12-17)
list the pre-change references and the failed placements. The latest
local build is `2f0abf20d05d3ebbc7c5036fbf603293928f591f6aac4f0307fe571f9d7e7d42`.
All candidate launches add `--tf-first-use` to the M2.5 authority path.
The ordinary checks omit the entire debug controller. Run each with
`python -B tools/run_godot_check.py TEST --headless --timeout 150 --require "failures=0" -- --lab-exclusive-runtime --lab-runtime-watch`.
Replace `TEST` with `zombie_residency_lifecycle`, `zombie_collision_cloud`,
`corpse_restore_cost` and `zombie_ragdoll_reactivation` in order.

The 24 final receipts appear below. Within each reload group the
order is D then F at 30, 60 and 120 Hz presentation.

* Fixed
  `20261217T084736045807Z` `20261217T084750514802Z` `20261217T084803429776Z` `20261217T084813883034Z`
* Empty
  `20261217T084840855911Z` `20261217T084853071184Z` `20261217T084910262126Z` `20261217T084936836885Z` `20261217T085002941184Z` `20261217T085059758344Z`
* Primed
  `20261217T085112181760Z` `20261217T085124604131Z` `20261217T085136453636Z` `20261217T085156263920Z` `20261217T085209248228Z` `20261217T085221508856Z`
* Streamed
  `20261217T085240554092Z` `20261217T085453958130Z` `20261217T085639854417Z` `20261217T085846780044Z`
* Ordinary
  `20261217T090055224730Z` `20261217T090109998959Z` `20261217T090122789822Z` `20261217T090135398874Z`

Original CC0-1.0 report, AI-assisted from the maintainer's brief and
measurements in the existing TerraForest project.
