<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Cost and gameplay effects of reusable collision shapes

17 December 2026 · [Architecture](RUNTIME_M2_RIG_LIBRARY.md) ·
[Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap) ·
[Offline verification](../tools/analyze_resident_rig.py)

**Stop before adoption.** Keep the model preparation change locally.
Reject the proposed shape rule as an equivalent replacement. The
3 ms whole-step and 750 µs preparation limits both failed. The local
comparison count stays at **one of two**. Neither route is qualified.
Ordinary play, the installed engine, save and Legion Quiet Mode are
unchanged. No frame-rate or gameplay headroom credit.

## What improved

| Scope | Paired F | Change | Interpretation |
|---|---|---|---|
| Model only, 13 actors in second room | 41.678 / 41.219 ms | 28.958 / 30.709 ms | 102.342 / 101.380 million main-thread cycles became 72.176 / 76.593. Net engine bytes fell by 580,940 per roster. Same measured outputs. |
| Model only, setup for first pair of rigs | 2.917 / 2.717 ms | 2.007 / 2.071 ms | Smaller nested stage. Full cold admission was mixed. |
| Reusable, one death | 10.373 / 12.534 ms | 1.529 / 1.645 ms | Both complete steps fit, with different physical results. |
| Reusable, simultaneous deaths | 18.254 / 19.094 ms | 2.003 / 2.040 ms | No new convex hulls on either death. Contacts changed. |
| Reusable, cold pair | 18.713 / 18.932 ms | 2.623 / 3.140 ms | One miss. Charging earlier setup is essential. |
| Reusable, replacement at capacity | 16.691 / 15.800 ms | 3.346 / 3.674 ms | Both missed. Completing a partial actor on demand cost 1.378 / 1.463 ms within those steps. |

F is the [first-use reference](RUNTIME_M2_FIRST_USE.md). M adds only
shared model data. G includes the new stock, registration and reusable
physics. E is the earlier separation experiment with exact fitting after
the new placement. Every series alternates with its own F. Compare
within a series. Timings with changed outputs describe the cost of a
different workload. A slower or faster solve cannot establish the cost
of the original one.

## What failed and where

1. **The first solve changes.** At live offset 112 the same death pose
   reaches 15 bodies and 14 joints. G has 8,260 rest points. F has 8,211
   from the live pose. All 45 point arrays differ. Both report six foot
   contacts against the floor. Three contacts in each direction between left and
   right thigh disappear. All 48 ordered packets change. Four of five
   live support decisions change under the same reducer. The largest
   observed live centre shift is 203.837 mm at the right upper arm.
   The 1,328-byte save differs in 614 bytes. Loading that save yields
   a 224.511 mm peak centre difference at the spine.
2. **Exact active shapes alone are insufficient.** In E the original
   synchronous fitter reproduces all 45 live shapes, body and joint
   frames, the geometry digest and the first ordered contact packet.
   Motion differs at that first solve. The first different packet comes
   one solve later. The altered save differs in 597 bytes. Before
   activation the capsule, movement, animation and bone-node transforms
   match. The dormant shapes differ and server positions differ by up to
   0.477 µm. This localizes an earlier difference. It does not identify a
   particular internal solver operation as the cause. The exact fallback
   itself took 13.633 / 10.759 ms.
3. **The smaller change has mixed costs.** M matches F at all seven
   placement checkpoints, 160 movement observations, 616 slides, six
   physical histories, both deferred writes, the save and the first
   handoff. The 13-actor and six-body run also matches throughout.
   The two unchanged loaded controls before the comparison averaged
   3.086 / 2.700 ms, a spread of 0.386 ms. M took 3.022 / 3.141 ms
   versus its own F at 2.949 / 3.003 ms. Main cycles rose in both
   steady pairs. This shows no reliable steady gain. The two samples
   do not establish a general slowdown either.
4. **The complete step still misses.** G misses 1 / 302 and 2 / 302
   fixed steps. Its three world openings cost 280.846 / 277.449 ms
   versus 216.657 / 221.596 ms. Summed observed work with release
   changed from 463.745 / 484.197 to 459.000 / 463.545 ms, with different
   outputs. The two largest loaded steps take 7.511 / 6.848 ms.
   During recovery the entry interval alone exceeds the budget 51 / 55
   times. The rest of the same step alone exceeds it 1 / 5 times.
   Freeing the entire entry interval on paper would still leave misses.
   A first-reader receipt closes the obligation. It grants no credit for
   the historical 3.014 ms handoff at settlement tick 2360.
5. **The schedule is reproducible.** All twelve common-save checks use
   the same 1,328-byte input from the earlier authority archive. They
   exercise full, interrupted, hand missing, head missing, early, late
   and retry requests. G validates once per surviving member and holds
   until the same appointment. The full body is visible on eligible
   tick 73 at 30, 60 and 120 presentation groups per second. A forced
   late result stays hidden. All 96 motion and packet observations per
   G process differ from the corresponding F, even with identical input
   bytes. These rates test scheduling. They do not measure rendered FPS.
6. **Streamed response changes before terrain contact.** Both F controls
   reproduce the good historical result. Keep the earlier failed
   [streamed control](RUNTIME_M2_FIRST_COSTS.md). The player matches
   for the first five observations. At observation 0 the two directed
   thigh contacts in F are absent in G. The first static patch is the
   same at observation 2. Every one of the 4,650 ordered packets and
   motion digests differs. All 15 phases and push counts change. The
   ordinary interaction checks still pass. The largest observed G
   intervals are 97.026 and 218.267 ms. They include other world work
   and observers. These traces cannot assign the full intervals to the
   new code or to particular engine jobs.

The streamed sequence hashes are
`0e8e111c87fb136710566cb5a8be1654f1a34f6218e27593c4fc7d5b0da6b005`
for both F runs and
`55c1e468d957bd7247f42983a101e3416274b5b60e9bd3372bee603e94e47e1e`
for both G runs.

## Why a single subsystem cannot close the budget

Of the **129** missed steady steps across the two reusable runs,
**115** exceed 3 ms only when the actor callbacks and all other work
are combined. Five steps in each run exceed 3 ms inside the actor
callbacks alone. One and four respectively exceed 3 ms outside those
callbacks. In the second run one step exceeds both limits independently.
These counts reconcile as 10 + 5 − 1 + 115. Removing either entire
side on paper would still leave misses in both runs. The exact model-only
path shows the same problem, with 8 and 3 actor misses and one other
miss per run.

Use a single deadline from the world entry to the receipt of all results.
The actor owner has to reduce the 13 due turns without changing a
decision. The world owner must also account for planning, contacts,
scene completion, server work and waits. Sharing model data at startup
cannot pay these costs at steady load.

The [steady split](#steady-loaded-steps-by-cost-outside-and-inside-the-actors)
uses only the 288 steps after the six restorations and before any
retirement. Sum the 13 sequential per-actor timers inside each entry.
Subtract once from the same complete QPC interval. The remainder includes
host and observer time and cannot be assigned entirely to physics.
Keep the actual step fixed for this calculation. No simulated speedup
or scheduler attribution. Miss columns give counts over 3 ms and the
subset still over if every start and end reading were off by 1 µs in
the direction most favorable to that interval. This 26 µs sensitivity
check does not cover clock drift or probe effects. Peaks show the
zero-based steady offset and elapsed ms. Only the original whole-step
clock determines a miss.

## Reading the measurements

* Steam Godot 4.7.2, headless protected desktop, AC, Quiet Mode.
  Fixed 60 Hz simulation. GPU work is inapplicable. CPU cells give
  main / observed pool million cycles followed by main / pool CPU ms.
  Windows CPU counters update in coarse quanta. Zero does not imply
  no work. The pool covers the discovered workers. No inference of
  scheduler wait from a context change.
* The complete QPC clock covers entry through the late physics observer,
  deferred work, timers, the late marker, engine through process entry
  and receipt through the final stamp. The engine includes waits and
  scene work. The first-use owner measures a separate overlapping clock
  through process or next physics entry. Never add nested clocks. Nearest
  rank p95 and p99. Thresholds use the original ticks before rounding.
* Net columns give changes in node count / engine bytes / object count.
  Peak MiB gives process working set / Godot static memory. Includes
  instrumentation, retained witnesses and previous rooms in that process.
  No complete count of transient or internal Jolt allocations is available.
* The fixed worlds cover 252 live and reload steps, 38 pressure steps
  and 12 deferred steps. Cold pair, death, retirement and publication
  are at offsets 3, 115, 163 and 239. Warm pair, simultaneous deaths,
  changed hand and replacement use pressure offsets 2, 4, 16 and 28.
  The two control processes preceded runtime edits. In the later pressure
  world G consumed seven actors, six ready and one finished on request.
  Rig setup can include time spent in stock before admission. Ticket
  cooking excludes E's synchronous fit. G includes 45 owner-thread
  queries per world open and zero such queries at death.
* Each physical comparison preserves the ordered sequence, repeated
  entries, both shape indices, signed zero, hold state and preceding
  solve used for support. Fresh points exclude held repetitions. Raw live
  points count engine observations. Pair counts Δ counts observations
  with changed multiplicities of bone, peer and proxy pairs. Decision Δ
  compares the chosen body, peer, proxy, patch and movement, load and
  rest flags. Extent Δ is the largest absolute difference of any local
  point-cloud bound. Centre is the world body origin. First indices
  start at zero. The fixed reload uses the candidate's own save.
* The crowded fixture has a 13-actor room, then a second 13-actor room
  with six saved bodies on the same step clock. Admission of all 13
  occurs before the clocked loop and is separately charged as Roster.
  Living and Loaded each contain 288 steady steps. Restoring covers
  576 steps including the six publications at offsets 52, 123, 194,
  265, 336 and 407. Both rooms then retire one resident per step and
  drain. They cover 3,835 and 11,323 live turns. The 81 physical bones
  produce 3,885 fresh body records across the six generations.
  G changes all 825 active crowded observations and 152 awake counts.
  The living signatures, 6,089 / 17,074 slide records and 259 / 432
  route units agree. Entry and tail miss counts apply to disjoint
  parts of each step. Individual missed offsets are available offline.
* Draw service sums all calls after each request within its presentation
  group. The reload section also reports individual service ticks.
  Owner summaries include priming. The streamed test retains aggregate
  peaks and miss counts. The fixed and crowded clocks retain each
  interval. Recheck the [return conditions](RUNTIME_M2_RIG_LIBRARY.md#complexity-and-return-boundary)
  before any further work on the final comparison.

Blocked by E fixed steps, E physics or save, E refill, G crowded outcomes, G crowded preparation, G crowded steps, G fixed steps, G forest service, G forest steps, G physics or save, G refill, G reload outcomes, G reload service, G reload steps, G streamed outcomes, M crowded preparation, M crowded steps, M fixed steps, M refill.

<!-- rig-costs -->
### Effects relative to each paired F

| Mode | Binding samples Δ | Server µm | Raw live points | Save bytes Δ | Save SHA-256 prefix |
|---|---|---|---|---|---|
| M | 0 | 0.0000 | 2310 | 0 | 5aebded754ee3e92 |
| E | 7 | 0.4768 | 2218 | 597 | a6c9e9386e43b123 |
| G | 7 | 0.4768 | 2297 | 614 | 9a06247b7138f052 |

### Ordered geometry and contacts

| Mode | Event | Shapes Δ | Extent Δ mm | First points F / test | Fresh points F / test | Pair counts Δ |
|---|---|---|---|---|---|---|
| E | Live | 0 | 0.000 | 12 / 12 | 2232 / 2128 | 31 |
| E | Reload | 45 | 69.876 | 91 / 88 | 916 / 813 | 12 |
| E | Dual A | 0 | 0.000 | 6 / 6 | 93 / 93 | 0 |
| E | Dual B | 0 | 0.000 | 2 / 2 | 61 / 61 | 0 |
| E | Hand removed | 0 | 0.000 | 2 / 2 | 72 / 72 | 0 |
| E | Replacement | 0 | 0.000 | 2 / 2 | 54 / 54 | 0 |
| G | Live | 45 | 36.318 | 12 / 6 | 2232 / 2222 | 48 |
| G | Reload | 45 | 88.472 | 91 / 81 | 916 / 809 | 12 |
| G | Dual A | 45 | 35.332 | 6 / 0 | 93 / 43 | 9 |
| G | Dual B | 45 | 42.635 | 2 / 0 | 61 / 31 | 9 |
| G | Hand removed | 29 | 42.272 | 2 / 0 | 72 / 35 | 9 |
| G | Replacement | 45 | 33.822 | 2 / 0 | 54 / 36 | 9 |

### Downstream differences

| Mode | Event | First motion / count | Sleep Δ | First packet / count | Review Δ | Decision Δ |
|---|---|---|---|---|---|---|
| E | Live | 0 / 48 | 0 | 1 / 47 | 5 | 3 |
| E | Reload | 0 / 12 | 0 | 0 / 12 | 1 | 1 |
| E | Dual A | 0 / 9 | 0 | 1 / 8 | 1 | 0 |
| E | Dual B | 0 / 9 | 0 | 1 / 8 | 1 | 0 |
| E | Hand removed | 0 / 9 | 0 | 1 / 8 | 0 | 0 |
| E | Replacement | 0 / 9 | 0 | 1 / 8 | 1 | 1 |
| G | Live | 0 / 48 | 0 | 0 / 48 | 5 | 4 |
| G | Reload | 0 / 12 | 0 | 0 / 12 | 1 | 1 |
| G | Dual A | 0 / 9 | 0 | 0 / 9 | 1 | 0 |
| G | Dual B | 0 / 9 | 0 | 0 / 9 | 1 | 0 |
| G | Hand removed | 0 / 9 | 0 | 0 / 9 | 1 | 0 |
| G | Replacement | 0 / 9 | 0 | 0 / 9 | 1 | 1 |

### Peak changes from the paired control

| Mode | Event | Body | Observation | Centre mm | Linear m/s | Angular rad/s |
|---|---|---|---|---|---|---|
| E | Live | Spine2 | 46 | 184.088 | 1.8696 | 32.8970 |
| E | Reload | Spine2 | 11 | 181.831 | 1.5849 | 10.1201 |
| E | Dual A | RightUpLeg | 8 | 0.039 | 0.0052 | 0.0242 |
| E | Dual B | RightFoot | 7 | 0.035 | 0.0082 | 0.0231 |
| E | Hand removed | RightFoot | 8 | 0.036 | 0.0049 | 0.0302 |
| E | Replacement | RightLeg | 6 | 0.367 | 0.0506 | 0.1253 |
| G | Live | RightArm | 47 | 203.837 | 1.8956 | 29.4198 |
| G | Reload | Spine2 | 11 | 224.511 | 1.6698 | 12.2755 |
| G | Dual A | LeftFoot | 8 | 2.463 | 0.0706 | 0.7949 |
| G | Dual B | LeftFoot | 8 | 1.952 | 0.0557 | 0.2955 |
| G | Hand removed | RightLeg | 8 | 21.976 | 1.3088 | 3.6637 |
| G | Replacement | RightFoot | 8 | 1.498 | 0.0656 | 0.6778 |

### Complete fixed steps in ms

| Run | Cold | Death | Publish | Retire | Warm | Dual | Edited | Replace | p95 | p99 | Max | Over / 302 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Base 1 | 17.000 | 10.813 | 1.774 | 1.331 | 4.521 | 18.564 | 10.935 | 16.290 | 1.104 | 10.935 | 18.564 | 8 |
| Base 2 | 23.285 | 11.257 | 1.808 | 1.657 | 4.871 | 20.994 | 10.740 | 16.172 | 1.657 | 11.257 | 23.285 | 9 |
| Exact·F1 | 19.249 | 12.657 | 1.991 | 1.404 | 5.028 | 25.191 | 11.716 | 18.845 | 1.458 | 12.657 | 25.191 | 10 |
| Exact·E1 | 4.019 | 15.875 | 2.022 | 1.705 | 2.390 | 26.236 | 12.263 | 15.982 | 1.868 | 12.263 | 26.236 | 5 |
| Exact·F2 | 20.000 | 14.656 | 3.166 | 1.505 | 6.318 | 24.993 | 17.533 | 32.937 | 1.702 | 17.533 | 32.937 | 10 |
| Exact·E2 | 2.505 | 12.704 | 1.919 | 1.555 | 1.742 | 25.047 | 11.928 | 14.523 | 1.450 | 11.928 | 25.047 | 4 |
| Model·F1 | 20.967 | 12.274 | 1.932 | 1.510 | 5.218 | 20.328 | 13.882 | 18.907 | 1.510 | 13.882 | 20.967 | 8 |
| Model·M1 | 20.156 | 10.235 | 2.316 | 1.222 | 4.729 | 19.330 | 10.781 | 18.762 | 1.581 | 10.781 | 20.156 | 10 |
| Model·F2 | 22.063 | 10.497 | 1.896 | 1.504 | 6.785 | 26.232 | 15.529 | 20.299 | 1.494 | 15.529 | 26.232 | 8 |
| Model·M2 | 26.674 | 11.340 | 2.482 | 1.359 | 4.955 | 19.773 | 11.895 | 22.475 | 2.217 | 11.895 | 26.674 | 12 |
| Rig·F1 | 18.713 | 10.373 | 1.790 | 1.292 | 5.348 | 18.254 | 12.892 | 16.691 | 1.373 | 12.892 | 18.713 | 8 |
| Rig·G1 | 2.623 | 1.529 | 1.929 | 1.244 | 1.806 | 2.003 | 1.255 | 3.346 | 1.499 | 2.220 | 3.346 | 1 |
| Rig·F2 | 18.932 | 12.534 | 2.268 | 1.349 | 4.772 | 19.094 | 12.674 | 15.800 | 1.407 | 12.674 | 19.094 | 9 |
| Rig·G2 | 3.140 | 1.645 | 2.580 | 1.215 | 2.228 | 2.040 | 1.300 | 3.674 | 1.572 | 2.228 | 3.674 | 2 |

### All three worlds in ms

| Run | Open | Steps | Free | Sum | CPU | Open net | Peak MiB |
|---|---|---|---|---|---|---|---|
| Base 1 | 207.058 | 230.182 | 5.506 | 442.746 | 1055.810 / 314.846 / 406.250 / 78.125 | 564 / 11,437,797 / 2,197 | 219.77 / 167.87 |
| Base 2 | 215.103 | 258.878 | 5.253 | 479.234 | 1104.415 / 342.371 / 406.250 / 125.000 | 564 / 11,437,797 / 2,197 | 221.53 / 167.87 |
| Exact·F1 | 240.781 | 277.834 | 5.968 | 524.582 | 1214.103 / 366.164 / 437.500 / 234.375 | 564 / 11,468,535 / 2,197 | 220.05 / 169.59 |
| Exact·E1 | 312.722 | 326.220 | 9.182 | 648.124 | 1534.804 / 339.616 / 625.000 / 187.500 | 936 / 14,786,427 / 2,457 | 220.58 / 166.88 |
| Exact·F2 | 297.672 | 352.538 | 5.590 | 655.800 | 1540.853 / 384.492 / 656.250 / 15.625 | 564 / 11,468,535 / 2,197 | 219.85 / 169.58 |
| Exact·E2 | 288.603 | 250.998 | 9.470 | 549.071 | 1318.785 / 400.082 / 531.250 / 125.000 | 936 / 14,786,427 / 2,457 | 221.16 / 166.88 |
| Model·F1 | 253.371 | 288.350 | 5.582 | 547.302 | 1264.356 / 403.162 / 500.000 / 203.125 | 564 / 11,472,535 / 2,197 | 221.63 / 169.59 |
| Model·M1 | 228.220 | 250.325 | 5.530 | 484.075 | 1087.143 / 382.125 / 468.750 / 328.125 | 564 / 11,539,845 / 2,201 | 220.42 / 169.65 |
| Model·F2 | 239.692 | 291.288 | 5.625 | 536.605 | 1241.366 / 354.755 / 484.375 / 187.500 | 564 / 11,472,535 / 2,197 | 220.84 / 169.59 |
| Model·M2 | 250.559 | 280.693 | 5.995 | 537.248 | 1208.343 / 359.369 / 546.875 / 218.750 | 564 / 11,539,845 / 2,201 | 220.16 / 169.65 |
| Rig·F1 | 216.657 | 241.795 | 5.293 | 463.745 | 1101.802 / 343.871 / 500.000 / 0.000 | 564 / 11,472,535 / 2,197 | 219.97 / 169.59 |
| Rig·G1 | 280.846 | 170.159 | 7.995 | 459.000 | 1025.204 / 295.051 / 437.500 / 78.125 | 936 / 14,798,897 / 2,457 | 220.27 / 170.33 |
| Rig·F2 | 221.596 | 254.088 | 8.513 | 484.197 | 1128.918 / 297.898 / 437.500 / 125.000 | 564 / 11,472,535 / 2,197 | 220.14 / 169.59 |
| Rig·G2 | 277.449 | 179.593 | 6.503 | 463.545 | 1082.676 / 349.263 / 453.125 / 375.000 | 936 / 14,798,897 / 2,457 | 220.13 / 170.34 |

### Live world work in µs

| Run | Rig setup | Joint reads | Clip bindings | Queries | Initial cook | Ticket cook | Fit | Activate | Read |
|---|---|---|---|---|---|---|---|---|---|
| Base 1 | 2003 | — | — | 60 | 6329 | 7570 | 8833 | 962 | 1227 |
| Base 2 | 2099 | — | — | 60 | 10230 | 8204 | 9431 | 848 | 1755 |
| Exact·F1 | 2547 | — | — | 60 | 7452 | 8595 | 10302 | 910 | 1648 |
| Exact·E1 | 2818 | — | 5 | 45 | 8823 | 0 | 13633 | 1028 | 2064 |
| Exact·F2 | 2590 | — | — | 60 | 6518 | 10303 | 12076 | 1453 | 2181 |
| Exact·E2 | 1460 | — | 5 | 45 | 7495 | 0 | 10759 | 946 | 1753 |
| Model·F1 | 2917 | — | — | 60 | 7572 | 8841 | 10078 | 910 | 1477 |
| Model·M1 | 2007 | 45 | 2 | 60 | 6804 | 7251 | 8477 | 775 | 1482 |
| Model·F2 | 2717 | — | — | 60 | 6688 | 7288 | 8547 | 882 | 1469 |
| Model·M2 | 2071 | 45 | 2 | 60 | 9065 | 8054 | 9482 | 803 | 4081 |
| Rig·F1 | 2770 | — | — | 60 | 6697 | 7258 | 8474 | 904 | 1188 |
| Rig·G1 | 1517 | 0 | 5 | 45 | 7394 | 0 | 0 | 787 | 1353 |
| Rig·F2 | 2815 | — | — | 60 | 6837 | 8677 | 10227 | 1154 | 1431 |
| Rig·G2 | 1373 | 0 | 5 | 45 | 7684 | 0 | 1 | 791 | 1416 |

### Supply by world in µs

| Run | Used | Miss | Slices | Over 750 | Peak | Total refill | Finish partial | Owner misses |
|---|---|---|---|---|---|---|---|---|
| Base 1 | 2 / 2 / 2 | 0 / 5 / 0 | 94 / 3 / 8 | 0 / 0 / 0 | 509 / 377 / 367 | 8341 | — | 8 |
| Base 2 | 2 / 2 / 2 | 0 / 5 / 0 | 94 / 3 / 8 | 0 / 0 / 0 | 450 / 378 / 353 | 8425 | — | 9 |
| Exact·F1 | 2 / 2 / 2 | 0 / 5 / 0 | 94 / 3 / 8 | 0 / 0 / 0 | 428 / 398 / 648 | 10043 | — | 10 |
| Exact·E1 | 2 / 7 / 2 | 0 / 1 / 0 | 10 / 30 / 8 | 3 / 8 / 1 | 1075 / 1262 / 766 | 29706 | 1955 | 5 |
| Exact·F2 | 2 / 2 / 2 | 0 / 5 / 0 | 94 / 3 / 8 | 0 / 1 / 0 | 541 / 922 / 351 | 11934 | — | 10 |
| Exact·E2 | 2 / 7 / 2 | 0 / 1 / 0 | 10 / 30 / 8 | 0 / 2 / 1 | 735 / 1028 / 801 | 22982 | 1569 | 4 |
| Model·F1 | 2 / 2 / 2 | 0 / 5 / 0 | 94 / 3 / 8 | 0 / 0 / 0 | 723 / 397 / 374 | 10758 | — | 8 |
| Model·M1 | 2 / 2 / 2 | 0 / 5 / 0 | 16 / 3 / 8 | 0 / 1 / 0 | 411 / 3172 / 378 | 7785 | — | 10 |
| Model·F2 | 2 / 2 / 2 | 0 / 5 / 0 | 94 / 3 / 8 | 0 / 0 / 1 | 530 / 708 / 1713 | 11609 | — | 8 |
| Model·M2 | 2 / 2 / 2 | 0 / 5 / 0 | 16 / 3 / 8 | 1 / 0 / 0 | 901 / 386 / 363 | 6159 | — | 12 |
| Rig·F1 | 2 / 2 / 2 | 0 / 5 / 0 | 94 / 3 / 8 | 0 / 0 / 0 | 583 / 367 / 360 | 8683 | — | 8 |
| Rig·G1 | 2 / 7 / 2 | 0 / 1 / 0 | 10 / 30 / 8 | 0 / 1 / 1 | 646 / 1106 / 1216 | 21862 | 1378 | 1 |
| Rig·F2 | 2 / 2 / 2 | 0 / 5 / 0 | 94 / 3 / 8 | 0 / 1 / 0 | 454 / 800 / 356 | 9432 | — | 9 |
| Rig·G2 | 2 / 7 / 2 | 0 / 1 / 0 | 10 / 30 / 8 | 2 / 0 / 1 | 1190 / 670 / 914 | 22084 | 1463 | 2 |

### Intervals within the fixed steps in ms

| Run | Event | Entry | Deferred | Timers | Late | Engine | Receipt | Switches | CPU |
|---|---|---|---|---|---|---|---|---|---|
| Rig·F1 | Cold | 18.442 | 0.025 | 0.002 | 0.033 | 0.191 | 0.019 | 16 | 45.659 / 1.388 / 15.625 / 0.000 |
| Rig·F1 | Death | 0.467 | 9.439 | 0.009 | 0.045 | 0.327 | 0.085 | 7 | 24.068 / 5.794 / 15.625 / 0.000 |
| Rig·F1 | Dual | 0.560 | 17.306 | 0.008 | 0.031 | 0.240 | 0.109 | 2 | 44.240 / 8.533 / 15.625 / 0.000 |
| Rig·F1 | Replace | 3.869 | 12.048 | 0.007 | 0.475 | 0.204 | 0.087 | 3 | 39.725 / 4.765 / 31.250 / 0.000 |
| Rig·G1 | Cold | 2.400 | 0.029 | 0.002 | 0.029 | 0.150 | 0.013 | 3 | 6.275 / 1.770 / 0.000 / 0.000 |
| Rig·G1 | Death | 0.358 | 0.832 | 0.004 | 0.022 | 0.244 | 0.069 | 4 | 3.611 / 1.833 / 0.000 / 0.000 |
| Rig·G1 | Dual | 0.540 | 1.225 | 0.004 | 0.018 | 0.166 | 0.050 | 5 | 4.834 / 1.285 / 0.000 / 0.000 |
| Rig·G1 | Replace | 2.173 | 0.597 | 0.003 | 0.357 | 0.177 | 0.038 | 2 | 8.302 / 2.238 / 0.000 / 0.000 |
| Rig·F2 | Cold | 18.710 | 0.030 | 0.002 | 0.040 | 0.119 | 0.031 | 9 | 45.269 / 0.844 / 15.625 / 0.000 |
| Rig·F2 | Death | 0.474 | 11.452 | 0.011 | 0.064 | 0.407 | 0.124 | 4 | 29.529 / 6.391 / 0.000 / 0.000 |
| Rig·F2 | Dual | 0.557 | 18.108 | 0.009 | 0.038 | 0.275 | 0.108 | 13 | 45.722 / 9.669 / 15.625 / 0.000 |
| Rig·F2 | Replace | 3.775 | 11.182 | 0.008 | 0.496 | 0.248 | 0.089 | 15 | 38.788 / 4.616 / 15.625 / 0.000 |
| Rig·G2 | Cold | 2.768 | 0.039 | 0.002 | 0.040 | 0.150 | 0.142 | 2 | 7.591 / 1.552 / 15.625 / 0.000 |
| Rig·G2 | Death | 0.386 | 0.838 | 0.003 | 0.023 | 0.322 | 0.072 | 8 | 3.594 / 2.374 / 0.000 / 0.000 |
| Rig·G2 | Dual | 0.523 | 1.198 | 0.004 | 0.016 | 0.219 | 0.081 | 4 | 4.875 / 1.652 / 0.000 / 0.000 |
| Rig·G2 | Replace | 2.413 | 0.641 | 0.004 | 0.429 | 0.151 | 0.035 | 3 | 9.115 / 1.587 / 0.000 / 0.000 |

### Nested work and allocation observations

| Run | Scope | ms | CPU | Net |
|---|---|---|---|---|
| Base 1 | Cold | 15.703 | 38.913 / 0.000 / 15.625 / 0.000 | 64 / 1,659,220 / 145 |
| Base 1 | Warm | 4.055 | 9.645 / 0.000 / 15.625 / 0.000 | 64 / 376,060 / 36 |
| Base 1 | Death | 10.809 | 24.771 / 6.267 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| Base 1 | Dual | 18.562 | 44.508 / 9.209 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |
| Base 2 | Cold | 21.939 | 46.184 / 0.000 / 0.000 / 0.000 | 64 / 1,659,220 / 145 |
| Base 2 | Warm | 4.295 | 10.691 / 0.000 / 0.000 / 0.000 | 64 / 376,060 / 36 |
| Base 2 | Death | 11.255 | 24.995 / 5.507 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| Base 2 | Dual | 20.990 | 45.623 / 10.139 / 15.625 / 46.875 | 60 / 1,646,616 / 90 |
| Exact·F1 | Cold | 17.573 | 43.146 / 0.000 / 15.625 / 0.000 | 64 / 1,659,220 / 145 |
| Exact·F1 | Warm | 4.002 | 9.989 / 0.000 / 0.000 / 0.000 | 64 / 376,060 / 36 |
| Exact·F1 | Death | 12.655 | 28.416 / 6.145 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| Exact·F1 | Dual | 25.193 | 61.198 / 10.701 / 15.625 / 15.625 | 60 / 1,646,616 / 90 |
| Exact·E1 | Cold | 1.873 | 4.448 / 0.000 / 15.625 / 0.000 | 0 / 22,628 / 3 |
| Exact·E1 | Warm | 0.968 | 2.422 / 0.000 / 0.000 / 0.000 | 0 / 19,656 / 2 |
| Exact·E1 | Death | 15.859 | 37.748 / 1.963 / 15.625 / 0.000 | 0 / 852,124 / 61 |
| Exact·E1 | Dual | 26.232 | 62.415 / 1.923 / 31.250 / 0.000 | 0 / 1,667,708 / 120 |
| Exact·F2 | Cold | 17.810 | 44.242 / 0.000 / 15.625 / 0.000 | 64 / 1,659,220 / 145 |
| Exact·F2 | Warm | 4.798 | 11.922 / 0.000 / 0.000 / 0.000 | 64 / 376,060 / 36 |
| Exact·F2 | Death | 14.652 | 33.819 / 6.450 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| Exact·F2 | Dual | 24.986 | 58.417 / 10.222 / 31.250 / 0.000 | 60 / 1,646,616 / 90 |
| Exact·E2 | Cold | 1.015 | 2.535 / 0.000 / 0.000 / 0.000 | 0 / 22,628 / 3 |
| Exact·E2 | Warm | 0.726 | 1.813 / 0.000 / 0.000 / 0.000 | 0 / 19,656 / 2 |
| Exact·E2 | Death | 12.696 | 31.437 / 1.898 / 15.625 / 0.000 | 0 / 852,124 / 61 |
| Exact·E2 | Dual | 25.041 | 60.908 / 1.919 / 31.250 / 0.000 | 0 / 1,667,708 / 120 |
| Model·F1 | Cold | 19.149 | 46.061 / 0.000 / 15.625 / 0.000 | 64 / 1,659,220 / 145 |
| Model·F1 | Warm | 4.140 | 10.317 / 0.000 / 0.000 / 0.000 | 64 / 376,060 / 36 |
| Model·F1 | Death | 12.264 | 26.827 / 6.196 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| Model·F1 | Dual | 20.219 | 48.978 / 9.688 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |
| Model·M1 | Cold | 17.858 | 42.869 / 0.000 / 31.250 / 0.000 | 64 / 1,693,364 / 145 |
| Model·M1 | Warm | 3.667 | 9.112 / 0.000 / 0.000 / 0.000 | 64 / 406,456 / 36 |
| Model·M1 | Death | 10.228 | 23.829 / 6.029 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| Model·M1 | Dual | 19.330 | 45.621 / 8.728 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |
| Model·F2 | Cold | 20.163 | 44.494 / 0.000 / 15.625 / 0.000 | 64 / 1,659,220 / 145 |
| Model·F2 | Warm | 5.327 | 10.665 / 0.000 / 0.000 / 0.000 | 64 / 376,060 / 36 |
| Model·F2 | Death | 10.490 | 24.281 / 6.585 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| Model·F2 | Dual | 26.219 | 62.984 / 9.883 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |
| Model·M2 | Cold | 24.698 | 52.757 / 0.000 / 31.250 / 0.000 | 64 / 1,693,364 / 145 |
| Model·M2 | Warm | 3.802 | 9.499 / 0.000 / 0.000 / 0.000 | 64 / 406,456 / 36 |
| Model·M2 | Death | 11.334 | 26.118 / 7.012 / 0.000 / 0.000 | 30 / 835,172 / 46 |
| Model·M2 | Dual | 19.772 | 47.513 / 9.870 / 31.250 / 0.000 | 60 / 1,646,616 / 90 |
| Rig·F1 | Cold | 17.086 | 41.864 / 0.028 / 15.625 / 0.000 | 64 / 1,659,220 / 145 |
| Rig·F1 | Warm | 4.314 | 10.619 / 0.000 / 0.000 / 0.000 | 64 / 376,060 / 36 |
| Rig·F1 | Death | 10.366 | 24.064 / 5.794 / 15.625 / 0.000 | 30 / 835,172 / 46 |
| Rig·F1 | Dual | 18.253 | 44.253 / 8.533 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |
| Rig·G1 | Cold | 1.061 | 2.594 / 0.000 / 0.000 / 0.000 | 0 / 22,628 / 3 |
| Rig·G1 | Warm | 0.770 | 1.929 / 0.000 / 0.000 / 0.000 | 0 / 19,656 / 2 |
| Rig·G1 | Death | 1.522 | 3.605 / 1.833 / 0.000 / 0.000 | 0 / 463,704 / 16 |
| Rig·G1 | Dual | 1.998 | 4.831 / 1.285 / 0.000 / 0.000 | 0 / 919,840 / 30 |
| Rig·F2 | Cold | 17.288 | 41.260 / 0.000 / 15.625 / 0.000 | 64 / 1,659,220 / 145 |
| Rig·F2 | Warm | 3.801 | 9.490 / 0.000 / 15.625 / 0.000 | 64 / 376,060 / 36 |
| Rig·F2 | Death | 12.531 | 29.539 / 6.391 / 0.000 / 0.000 | 30 / 835,172 / 46 |
| Rig·F2 | Dual | 19.096 | 45.739 / 9.669 / 15.625 / 0.000 | 60 / 1,646,616 / 90 |
| Rig·G2 | Cold | 1.144 | 2.860 / 0.000 / 0.000 / 0.000 | 0 / 22,628 / 3 |
| Rig·G2 | Warm | 0.693 | 1.732 / 0.000 / 0.000 / 0.000 | 0 / 19,656 / 2 |
| Rig·G2 | Death | 1.639 | 3.589 / 2.374 / 0.000 / 0.000 | 0 / 463,704 / 16 |
| Rig·G2 | Dual | 2.038 | 4.884 / 1.652 / 0.000 / 0.000 | 0 / 919,840 / 30 |

### Crowded steps in ms

| Run | Interval | Mean | p95 | p99 | Max | Over | Entry over | Tail over | CPU |
|---|---|---|---|---|---|---|---|---|---|
| Base 1 | Living | 2.379 | 3.580 | 6.319 | 9.164 | 24 | 12 | 0 | 1563.367 / 384.339 / 640.625 / 312.500 |
| Base 1 | Restoring | 3.123 | 5.277 | 7.235 | 11.640 | 216 | 56 | 8 | 4023.724 / 1051.432 / 1640.625 / 437.500 |
| Base 1 | Loaded | 3.086 | 5.136 | 7.246 | 7.378 | 96 | 30 | 2 | 2055.444 / 478.396 / 921.875 / 296.875 |
| Base 2 | Living | 2.817 | 4.906 | 9.323 | 11.896 | 65 | 29 | 1 | 1803.166 / 507.198 / 781.250 / 156.250 |
| Base 2 | Restoring | 2.898 | 4.771 | 6.092 | 7.334 | 140 | 39 | 5 | 3785.472 / 890.846 / 1546.875 / 296.875 |
| Base 2 | Loaded | 2.700 | 4.467 | 5.778 | 6.127 | 58 | 17 | 3 | 1774.173 / 270.729 / 734.375 / 15.625 |
| Model·F1 | Living | 2.355 | 3.477 | 4.202 | 4.557 | 29 | 9 | 0 | 1604.811 / 439.843 / 609.375 / 234.375 |
| Model·F1 | Restoring | 2.958 | 4.375 | 5.485 | 6.113 | 191 | 47 | 1 | 3954.638 / 1019.274 / 1562.500 / 312.500 |
| Model·F1 | Loaded | 2.949 | 4.196 | 5.516 | 6.362 | 98 | 19 | 0 | 1983.571 / 477.257 / 828.125 / 328.125 |
| Model·M1 | Living | 2.381 | 3.417 | 4.131 | 4.992 | 32 | 8 | 0 | 1656.078 / 474.473 / 718.750 / 0.000 |
| Model·M1 | Restoring | 2.761 | 3.753 | 4.336 | 5.271 | 138 | 16 | 0 | 3797.117 / 1052.028 / 1562.500 / 468.750 |
| Model·M1 | Loaded | 3.022 | 4.598 | 5.540 | 5.837 | 109 | 25 | 0 | 2051.497 / 476.862 / 890.625 / 359.375 |
| Model·F2 | Living | 2.318 | 3.305 | 4.184 | 4.670 | 28 | 6 | 0 | 1571.086 / 381.860 / 609.375 / 31.250 |
| Model·F2 | Restoring | 3.006 | 4.294 | 5.236 | 7.436 | 227 | 50 | 0 | 4033.460 / 1079.585 / 1578.125 / 453.125 |
| Model·F2 | Loaded | 3.003 | 4.302 | 5.653 | 6.450 | 95 | 27 | 2 | 2017.131 / 477.969 / 859.375 / 31.250 |
| Model·M2 | Living | 2.650 | 4.120 | 4.753 | 5.541 | 62 | 22 | 0 | 1749.740 / 588.489 / 781.250 / 250.000 |
| Model·M2 | Restoring | 3.400 | 4.925 | 6.059 | 7.386 | 360 | 105 | 0 | 4555.362 / 1357.007 / 1890.625 / 218.750 |
| Model·M2 | Loaded | 3.141 | 4.393 | 5.046 | 6.354 | 137 | 36 | 0 | 2168.423 / 607.046 / 843.750 / 0.000 |
| Rig·F1 | Living | 2.395 | 3.454 | 4.444 | 4.977 | 32 | 7 | 0 | 1632.703 / 446.769 / 671.875 / 437.500 |
| Rig·F1 | Restoring | 3.019 | 4.322 | 5.428 | 5.915 | 233 | 54 | 0 | 4055.213 / 1160.200 / 1671.875 / 406.250 |
| Rig·F1 | Loaded | 2.826 | 4.395 | 6.507 | 6.804 | 62 | 19 | 1 | 1909.409 / 458.796 / 718.750 / 203.125 |
| Rig·G1 | Living | 2.323 | 3.579 | 4.831 | 5.379 | 37 | 15 | 0 | 1562.550 / 391.554 / 687.500 / 343.750 |
| Rig·G1 | Restoring | 2.963 | 4.743 | 5.877 | 7.473 | 190 | 51 | 1 | 3972.337 / 1109.897 / 1531.250 / 500.000 |
| Rig·G1 | Loaded | 2.809 | 4.422 | 6.018 | 7.511 | 69 | 20 | 0 | 1890.145 / 424.632 / 750.000 / 93.750 |
| Rig·F2 | Living | 2.626 | 3.717 | 5.056 | 6.114 | 52 | 14 | 0 | 1790.817 / 486.956 / 687.500 / 187.500 |
| Rig·F2 | Restoring | 3.118 | 5.345 | 7.005 | 25.131 | 203 | 57 | 12 | 3922.924 / 1470.192 / 1562.500 / 546.875 |
| Rig·F2 | Loaded | 2.924 | 5.002 | 6.493 | 6.665 | 81 | 21 | 6 | 1914.590 / 671.540 / 859.375 / 250.000 |
| Rig·G2 | Living | 2.196 | 3.625 | 5.191 | 5.719 | 24 | 14 | 0 | 1465.709 / 331.180 / 578.125 / 0.000 |
| Rig·G2 | Restoring | 2.820 | 4.866 | 5.879 | 7.281 | 144 | 55 | 5 | 3523.227 / 915.828 / 1421.875 / 296.875 |
| Rig·G2 | Loaded | 2.751 | 4.064 | 5.437 | 6.848 | 60 | 11 | 0 | 1790.610 / 327.798 / 875.000 / 109.375 |

### Crowded lifetime in ms

| Run | Saved | Open | Roster | Steps | Free | Sum | CPU | Roster CPU | Roster net | Peak MiB |
|---|---|---|---|---|---|---|---|---|---|---|
| Base 1 | None | 43.850 | 59.347 | 712.641 | 0.809 | 816.648 | 1867.942 / 403.182 / 781.250 / 406.250 | 145.425 / 0.000 / 62.500 / 0.000 | 933 / 7,613,493 / 1,249 | 220.25 / 153.94 |
| Base 1 | Six | 8.093 | 38.702 | 2719.739 | 1.383 | 2767.918 | 6272.090 / 1546.138 / 2656.250 / 734.375 | 96.147 / 0.000 / 31.250 / 0.000 | 933 / 5,997,705 / 1,140 | 235.93 / 153.94 |
| Base 2 | None | 48.869 | 66.854 | 847.220 | 0.823 | 963.766 | 2159.827 / 516.787 / 906.250 / 156.250 | 165.569 / 0.000 / 62.500 / 0.000 | 933 / 7,613,493 / 1,249 | 220.78 / 153.94 |
| Base 2 | Six | 8.818 | 48.534 | 2478.632 | 3.442 | 2539.426 | 5770.055 / 1180.602 / 2359.375 / 312.500 | 105.266 / 0.000 / 31.250 / 0.000 | 933 / 5,997,705 / 1,140 | 235.62 / 153.94 |
| Model·F1 | None | 52.037 | 58.672 | 704.152 | 0.799 | 815.661 | 1929.726 / 457.514 / 750.000 / 234.375 | 144.180 / 0.000 / 46.875 / 0.000 | 933 / 7,615,517 / 1,249 | 220.63 / 153.98 |
| Model·F1 | Six | 7.875 | 41.678 | 2586.706 | 1.350 | 2637.609 | 6135.370 / 1515.056 / 2468.750 / 640.625 | 102.342 / 0.000 / 31.250 / 0.000 | 933 / 5,999,729 / 1,140 | 235.59 / 153.98 |
| Model·M1 | None | 43.325 | 43.727 | 708.867 | 0.876 | 796.796 | 1926.677 / 501.113 / 812.500 / 0.000 | 108.409 / 0.000 / 46.875 / 0.000 | 933 / 7,038,325 / 1,249 | 219.47 / 153.49 |
| Model·M1 | Six | 9.488 | 28.958 | 2501.004 | 3.286 | 2542.737 | 6039.908 / 1555.114 / 2500.000 / 828.125 | 72.176 / 0.000 / 31.250 / 0.000 | 933 / 5,418,789 / 1,140 | 234.60 / 153.49 |
| Model·F2 | None | 42.099 | 56.741 | 688.626 | 0.884 | 788.350 | 1847.642 / 400.803 / 718.750 / 31.250 | 129.848 / 0.000 / 62.500 / 0.000 | 933 / 7,615,517 / 1,249 | 219.88 / 153.98 |
| Model·F2 | Six | 9.241 | 41.219 | 2630.191 | 1.573 | 2682.224 | 6251.000 / 1575.835 / 2531.250 / 484.375 | 101.380 / 0.000 / 46.875 / 0.000 | 933 / 5,999,729 / 1,140 | 235.29 / 153.98 |
| Model·M2 | None | 65.046 | 66.309 | 793.418 | 1.062 | 925.835 | 2132.709 / 610.984 / 937.500 / 250.000 | 163.105 / 0.000 / 62.500 / 0.000 | 933 / 7,038,325 / 1,249 | 220.04 / 153.49 |
| Model·M2 | Six | 8.277 | 30.709 | 2902.201 | 1.677 | 2942.864 | 6915.451 / 1991.769 / 2812.500 / 296.875 | 76.593 / 0.000 / 31.250 / 0.000 | 933 / 5,418,789 / 1,140 | 235.90 / 153.49 |
| Rig·F1 | None | 38.465 | 52.968 | 713.359 | 0.845 | 805.637 | 1908.181 / 469.853 / 781.250 / 515.625 | 128.416 / 0.000 / 62.500 / 0.000 | 933 / 7,615,517 / 1,249 | 219.51 / 153.98 |
| Rig·F1 | Six | 7.643 | 41.801 | 2589.840 | 2.015 | 2641.299 | 6165.025 / 1640.528 / 2468.750 / 609.375 | 101.428 / 0.000 / 31.250 / 0.000 | 933 / 5,999,729 / 1,140 | 234.47 / 153.98 |
| Rig·G1 | None | 68.322 | 29.491 | 690.687 | 1.182 | 789.683 | 1830.185 / 407.576 / 796.875 / 343.750 | 61.720 / 0.000 / 31.250 / 0.000 | 1,199 / 5,683,365 / 1,257 | 220.53 / 152.37 |
| Rig·G1 | Six | 20.427 | 23.927 | 2546.223 | 1.671 | 2592.248 | 6041.285 / 1554.615 / 2375.000 / 593.750 | 59.164 / 0.000 / 31.250 / 0.000 | 1,199 / 5,348,885 / 1,256 | 234.47 / 152.37 |
| Rig·F2 | None | 39.059 | 54.876 | 779.533 | 0.841 | 874.309 | 2072.989 / 506.174 / 812.500 / 187.500 | 135.407 / 0.000 / 62.500 / 0.000 | 933 / 7,615,517 / 1,249 | 220.07 / 153.99 |
| Rig·F2 | Six | 10.554 | 39.229 | 2675.863 | 1.368 | 2727.014 | 6038.151 / 2159.854 / 2500.000 / 796.875 | 95.308 / 0.000 / 31.250 / 0.000 | 933 / 5,999,729 / 1,140 | 235.55 / 153.99 |
| Rig·G2 | None | 80.978 | 23.562 | 658.484 | 1.348 | 764.372 | 1753.647 / 343.403 / 687.500 / 0.000 | 58.734 / 0.000 / 15.625 / 0.000 | 1,199 / 5,683,365 / 1,257 | 219.66 / 152.37 |
| Rig·G2 | Six | 21.289 | 26.242 | 2450.055 | 2.078 | 2499.664 | 5502.350 / 1259.748 / 2375.000 / 406.250 | 64.804 / 0.000 / 31.250 / 0.000 | 1,199 / 5,348,885 / 1,256 | 233.66 / 152.37 |

### Loaded means in ms and nested actor means in µs

| Run | Entry | Deferred | Timers | Late | Engine | Receipt | Actors | Move | Intent | Animation | Ragdolls | Planning |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Base 1 | 2.232 | 0.131 | 0.003 | 0.221 | 0.190 | 0.309 | 1702 | 463 | 520 | 486 | 146 | 48 |
| Base 2 | 1.947 | 0.122 | 0.003 | 0.187 | 0.147 | 0.294 | 1479 | 429 | 421 | 423 | 122 | 48 |
| Model·F1 | 2.119 | 0.141 | 0.003 | 0.202 | 0.190 | 0.294 | 1609 | 454 | 473 | 473 | 119 | 48 |
| Model·M1 | 2.148 | 0.143 | 0.003 | 0.215 | 0.191 | 0.322 | 1626 | 474 | 476 | 502 | 127 | 49 |
| Model·F2 | 2.164 | 0.151 | 0.003 | 0.214 | 0.182 | 0.289 | 1649 | 462 | 498 | 472 | 120 | 51 |
| Model·M2 | 2.243 | 0.142 | 0.003 | 0.227 | 0.201 | 0.324 | 1683 | 502 | 490 | 505 | 138 | 57 |
| Rig·F1 | 2.043 | 0.134 | 0.003 | 0.191 | 0.167 | 0.288 | 1553 | 447 | 456 | 446 | 115 | 53 |
| Rig·G1 | 2.008 | 0.131 | 0.003 | 0.194 | 0.182 | 0.291 | 1520 | 453 | 451 | 456 | 120 | 47 |
| Rig·F2 | 2.085 | 0.144 | 0.003 | 0.198 | 0.173 | 0.322 | 1603 | 450 | 478 | 450 | 125 | 47 |
| Rig·G2 | 1.964 | 0.137 | 0.003 | 0.200 | 0.170 | 0.278 | 1471 | 455 | 428 | 437 | 113 | 47 |

### Loaded world activity in µs

| Run | Fresh points | Read total | Read peak | Awake sum | Grants over | Grant peak | Refill over | Refill peak | Mesh links | Clip bindings |
|---|---|---|---|---|---|---|---|---|---|---|
| Base 1 | 626906 | 179159 | 3347 | 0 | 20 | 3520 | 1 | 3062 | — | — |
| Base 2 | 626906 | 167471 | 3253 | 0 | 20 | 2916 | 0 | 406 | — | — |
| Model·F1 | 626906 | 162618 | 853 | 0 | 18 | 1467 | 1 | 924 | — | — |
| Model·M1 | 626906 | 170525 | 1705 | 0 | 20 | 1274 | 0 | 473 | 14 | 13 |
| Model·F2 | 626906 | 168297 | 1476 | 0 | 20 | 2424 | 0 | 513 | — | — |
| Model·M2 | 626906 | 196905 | 1411 | 0 | 19 | 2068 | 0 | 586 | 14 | 13 |
| Rig·F1 | 626906 | 169086 | 2346 | 0 | 21 | 2113 | 1 | 985 | — | — |
| Rig·G1 | 567838 | 164025 | 1479 | 0 | 7 | 2018 | 3 | 1600 | 20 | 21 |
| Rig·F2 | 626906 | 182186 | 3101 | 0 | 19 | 2872 | 0 | 556 | — | — |
| Rig·G2 | 567838 | 157545 | 2291 | 0 | 5 | 1236 | 1 | 2512 | 20 | 21 |

### Peak step during recovery in ms

| Run | Offset | Unit | Entry | Deferred | Timers | Late | Engine | Receipt | Retire over |
|---|---|---|---|---|---|---|---|---|---|
| Base 1 | 285 | configure_6 | 9.075 | 0.152 | 0.003 | 0.235 | 1.914 | 0.261 | 3 |
| Base 2 | 65 | configure_6 | 5.105 | 0.149 | 0.004 | 0.260 | 1.718 | 0.097 | 3 |
| Model·F1 | 407 | publish | 4.455 | 0.168 | 0.005 | 0.233 | 0.946 | 0.307 | 2 |
| Model·M1 | 336 | publish | 4.321 | 0.132 | 0.003 | 0.209 | 0.366 | 0.240 | 6 |
| Model·F2 | 151 | install | 6.260 | 0.246 | 0.005 | 0.310 | 0.454 | 0.161 | 4 |
| Model·M2 | 272 | configure_5 | 4.433 | 0.142 | 0.004 | 0.218 | 2.116 | 0.473 | 5 |
| Rig·F1 | 466 | — | 4.775 | 0.188 | 0.005 | 0.442 | 0.213 | 0.294 | 4 |
| Rig·G1 | 417 | — | 5.867 | 0.272 | 0.009 | 0.394 | 0.569 | 0.363 | 1 |
| Rig·F2 | 41 | hand | 2.147 | 0.113 | 0.002 | 0.134 | 22.682 | 0.053 | 4 |
| Rig·G2 | 115 | hold | 4.250 | 0.113 | 0.002 | 2.755 | 0.081 | 0.079 | 4 |

### Steady loaded steps by cost outside and inside the actors

| Run | Over / 288 | Actor misses | Actor peak | Other misses | Other peak | Both alone | Only together |
|---|---|---|---|---|---|---|---|
| Base 1 | 96 | 13 / 13 | 140 / 5.936 | 7 / 7 | 224 / 5.070 | 0 | 76 |
| Base 2 | 58 | 10 / 9 | 156 / 4.903 | 5 / 5 | 208 / 4.196 | 0 | 43 |
| Model·F1 | 98 | 11 / 9 | 107 / 4.866 | 1 / 1 | 1 / 3.673 | 0 | 86 |
| Model·M1 | 109 | 8 / 8 | 210 / 4.114 | 1 / 1 | 276 / 3.324 | 0 | 100 |
| Model·F2 | 95 | 8 / 8 | 143 / 3.736 | 3 / 3 | 34 / 5.274 | 0 | 84 |
| Model·M2 | 137 | 3 / 3 | 98 / 3.214 | 1 / 1 | 151 / 3.901 | 0 | 133 |
| Rig·F1 | 62 | 10 / 10 | 241 / 5.583 | 5 / 5 | 90 / 4.758 | 0 | 47 |
| Rig·G1 | 69 | 5 / 5 | 104 / 5.315 | 1 / 1 | 1 / 3.361 | 0 | 63 |
| Rig·F2 | 81 | 14 / 14 | 206 / 4.619 | 9 / 9 | 233 / 4.491 | 1 | 59 |
| Rig·G2 | 60 | 5 / 5 | 35 / 4.285 | 4 / 4 | 150 / 3.573 | 1 | 52 |

### Same save, seven appointments

| Model | Hz | F draws over / peak µs | G draws over / peak µs | Handoffs Δ | Motion Δ | Packets Δ | Full holds G |
|---|---|---|---|---|---|---|---|
| Empty | 30 | 46 / 4341 | 7 / 1430 | 6 | 96 | 96 | 32 |
| Empty | 60 | 40 / 3894 | 8 / 1137 | 6 | 96 | 96 | 32 |
| Empty | 120 | 35 / 3403 | 6 / 1026 | 6 | 96 | 96 | 32 |
| Primed | 30 | 47 / 3047 | 8 / 1654 | 6 | 96 | 96 | 32 |
| Primed | 60 | 35 / 2253 | 5 / 1131 | 6 | 96 | 96 | 32 |
| Primed | 120 | 37 / 2355 | 6 / 1377 | 6 | 96 | 96 | 32 |

### First five streamed observations relative to F1

| Run | Player Δ | Rig samples Δ | Contact counts | First static | Patch | Stream SHA-256 prefix |
|---|---|---|---|---|---|---|
| F1 | 0 | 0 | 2 / 2 / 6 / 9 / 9 | 2 | (800, 1312, 16) | 0e8e111c87fb1367 |
| G1 | 0 | 5 | 0 / 0 / 4 / 12 / 12 | 2 | (800, 1312, 16) | 55c1e468d957bd72 |
| F2 | 0 | 0 | 2 / 2 / 6 / 9 / 9 | 2 | (800, 1312, 16) | 0e8e111c87fb1367 |
| G2 | 0 | 5 | 0 / 0 / 4 / 12 / 12 | 2 | (800, 1312, 16) | 55c1e468d957bd72 |

### Reload and catch-up

| Mode | Model | Hz | Tick | Draws | Max draw µs | Ticks >750 µs | Max tick µs | Catch-up | Steps >3 ms | Peak µs |
|---|---|---|---|---|---|---|---|---|---|---|
| F | Empty | 30 | 73 | 37 | 4341 | 40 | 3542 | 304 | 3 | 3652 |
| G | Empty | 30 | 73 | 37 | 1125 | 6 | 1359 | 304 | 3 | 3902 |
| F | Empty | 60 | 73 | 73 | 3602 | 40 | 3894 | 0 | 4 | 4589 |
| G | Empty | 60 | 73 | 73 | 1137 | 8 | 1137 | 0 | 2 | 3347 |
| F | Empty | 120 | 73 | 73 | 3403 | 35 | 3403 | 0 | 2 | 3529 |
| G | Empty | 120 | 73 | 73 | 1026 | 6 | 1026 | 0 | 1 | 3119 |
| F | Primed | 30 | 73 | 37 | 3023 | 41 | 2299 | 305 | 4 | 19501 |
| G | Primed | 30 | 73 | 37 | 1654 | 7 | 1397 | 305 | 3 | 4327 |
| F | Primed | 60 | 73 | 73 | 2253 | 35 | 2253 | 0 | 2 | 18768 |
| G | Primed | 60 | 73 | 73 | 1131 | 5 | 1131 | 0 | 4 | 4146 |
| F | Primed | 120 | 73 | 73 | 2209 | 37 | 2355 | 0 | 3 | 19529 |
| G | Primed | 120 | 73 | 73 | 1244 | 6 | 1377 | 0 | 5 | 3800 |

### Streamed interaction

| Mode | Points | Seams | Collect µs | Peak read µs | Over 750 µs | Max grant µs | Refill >750 | Max refill µs | Steps >3 ms | Peak µs |
|---|---|---|---|---|---|---|---|---|---|---|
| F | 783157 | 3 | 227091 | 2423 | 7 | 3195 | 0 | 404 | 22 | 22075 |
| G | 683215 | 1 | 194327 | 2321 | 1 | 981 | 1 | 956 | 20 | 97026 |
| F | 783157 | 3 | 264855 | 3099 | 4 | 1889 | 0 | 454 | 26 | 23446 |
| G | 683215 | 1 | 205947 | 2818 | 1 | 809 | 1 | 772 | 28 | 218267 |

| Mode | First motion Δ | Motion Δ | First packet Δ | Packet Δ | Phases Δ | Push counts | Historical match |
|---|---|---|---|---|---|---|---|
| F | — | 0 | — | 0 | 0 | 20 / 125 / 231 | Match |
| G | 0 | 4650 | 0 | 4650 | 15 | 12 / 144 / 256 | Failed |
| F | — | 0 | — | 0 | 0 | 20 / 125 / 231 | Match |
| G | 0 | 4650 | 0 | 4650 | 15 | 12 / 144 / 256 | Failed |
<!-- /rig-costs -->

## Reproduce

From `TerraForest`, the first two commands use the offline evidence.
Add `--require-pass` to the first to return exit 2 on a blocked gate.
Use `--misses` for the individual over-budget fixed and crowded steps.
The other commands need the retained local implementation, the pinned
game data and the existing development tools.

```text
python -B tools/analyze_resident_rig.py --check
python -B tools/test_analyze_resident_rig.py
python -B tools/build_resident_world.py
python -B tools/run_resident_world_step.py rig-model
python -B tools/run_resident_world_step.py rig-cost
python -B tools/run_resident_world_step.py rig-dense-model
python -B tools/run_resident_world_step.py rig-dense
python -B tools/run_resident_world_step.py rig-schedule
python -B tools/run_resident_world_step.py rig-forest
```

The [retained stages](DEVELOPMENT_RETENTION.md#resident-rig-library-2026-12-17)
preserve each earlier build, including the failed instrumentation.
Use `rig-controls` and `rig-dense-controls` on their original inputs
for the control pairs. The earlier separation used `rig-exact` on
the handoff archive. All launches use the protected runner. Follow
the [ordinary procedure](RUNTIME_M2_FIRST_COSTS.md#reproduce) for the
four switch-off checks. The local native input key is
`79188158d9319b13b21888bad9bf87e46d53c655265dcda3de75853990b610b1`.

The following 36 receipts use the final game and diagnostic inputs.
Each fixed and crowded group alternates F and the indicated mode twice.
Each reload group uses F then G at 30, 60 and 120 Hz in that order.

* Model
  `20261217T095242431271Z` `20261217T095253954147Z` `20261217T095302294607Z` `20261217T095311585463Z`
* Rig
  `20261217T095321767167Z` `20261217T095332709217Z` `20261217T095341005408Z` `20261217T095349189478Z`
* Model crowd
  `20261217T095359202969Z` `20261217T095413994130Z` `20261217T095426685208Z` `20261217T095438765302Z`
* Rig crowd
  `20261217T095453642030Z` `20261217T095508900552Z` `20261217T095520583988Z` `20261217T095532407212Z`
* Empty
  `20261217T095605111081Z` `20261217T095615431628Z` `20261217T095623739863Z` `20261217T095631106630Z` `20261217T095639027002Z` `20261217T095649518731Z`
* Primed
  `20261217T095657107865Z` `20261217T095704972871Z` `20261217T095713315547Z` `20261217T095724226620Z` `20261217T095731868982Z` `20261217T095739575612Z`
* Streamed
  `20261217T095748808264Z` `20261217T095838797544Z` `20261217T095919680137Z` `20261217T100002673889Z`
* Ordinary
  `20261217T100054513989Z` `20261217T100101347628Z` `20261217T100108800102Z` `20261217T100115099003Z`

Original CC0-1.0 report, AI-assisted from the maintainer's brief and
measurements in the existing TerraForest project.
