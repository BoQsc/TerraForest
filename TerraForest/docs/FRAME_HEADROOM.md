# Frame time and world scale

Agreed direction, 13 December 2026. Preserve world quality, view distance,
physical interactions and existing saves. Follow the [rendering contract](WORLD_RENDERING_CONTRACT.md#preventing-frame-time-regressions)
and [walking gate](../issues/runtime-performance/WALKING_LAB.md#acceptance-contract).
The throughput goal is 90–120 FPS uncapped. Every interval counts toward
the 16.3934 ms limit and the separate 13.1148 ms reserve check. Keep normal
60 FPS presentation and cold join measurements separate.

## What to measure

The [six 1080p runs](WORLD_RENDERING_CONTRACT.md#ground-cover-filtering-and-locality)
cover the baseline, the locality trial and the final default. Of 19,764
intervals, 157 missed 61 FPS. Of the 651 samples in the first 100 ms of a
32 m cell change, 82 were late. Outside those windows 75 of 19,113 were
late. 61 of 72 crossings saw a miss. This is an association across three
versions of the same two paths, with no causal attribution.

The walking analyzer computes `cell_crossings` after the engine exits.
Use floor of player X and Z divided by 32. The first changed sample starts
a half-open 100 ms window using draw end stamps. A new crossing restarts
the clock. Diagonal changes count once. Inspect offsets zero through eight
separately. Do not equate the player position with the exact camera,
publication time or GPU frame. No frame is excluded from qualification.

## Delivery order and return criteria

1. Isolate travel bursts. Compare a bounded reserve on both routes before
   trying directional preparation. Check reverse travel, teleports, edits,
   unchanged IDs, picking, shadows, missing owners and moving images. Reject
   a faster result that leaves holes or changes the visible world.
2. Coordinate optional work. Charge actual elapsed time for preparation,
   track deferred work and oldest age, and preserve mandatory player,
   physics, readiness and committed edit work. Test with overlapping jobs,
   long atomic steps and catch-up ticks. The [132.782 ms diagnostic](../reports/checks/20261213T061725430751Z/run.json)
   spent 89.511 ms inside corpse restoration. Separate initialization, pose
   and physics publication before choosing what to prebuild or pool.
3. Share nearby spatial work. Measure batch results against independent
   authoritative queries under movement, edits, paging and removal. Retain
   live transform checks. Compare changed instance submissions with dense
   updates and actual rendering before promoting any alternate path.
4. Schedule simulation by relevance. Active bodies keep one physics owner.
   Nearby decisions may be staggered. Regional work can aggregate elapsed
   ticks only when equivalent. Dormant records wake on ordered events.
   Before migrating any persistent activity, establish deterministic
   promotion, save/reload and multiplayer authority equivalence.
5. Test 1×, 2× and 4× content with the same interaction and visual budgets.
   Distinguish total population from local density. Test integrated travel,
   edits and encounters on top of bounded synthetic workloads. Record CPU,
   GPU, memory peaks and overdue work. Never raise residency limits to pass.

Promotion requires three alternating full-quality pairs on each route at
comparable clocks, including the slowest rolling 60 frames, p95, p99,
worst, late counts and full coverage. The working improvement target is
at least 5 FPS in the slowest window without a worse tail. This does not
replace absolute frame gates, human review or checks on additional hardware.
Keep streamed occlusion off and prepare the entire generated sign catalog.
