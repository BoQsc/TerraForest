# Frame time and world scale

Agreed direction, 13 December 2026. Preserve world quality, view distance,
physical interactions and existing saves. Follow the [rendering contract](WORLD_RENDERING_CONTRACT.md#preventing-frame-time-regressions)
and [walking gate](../issues/runtime-performance/WALKING_LAB.md#acceptance-contract).
The throughput goal is 90–120 FPS uncapped. Every interval counts toward
the 16.3934 ms limit and the separate 13.1148 ms reserve check. Keep normal
60 FPS presentation and cold join measurements separate.

## Active zombie crowds

13 December 2026. **Open.** The target is 50–100 simultaneous awake, moving
zombies with stable 58–61 FPS. Keep the existing six ordinary residents
and 16 encounter residents. The cathedral's 40 persistent sleepers count
toward population only.

Run from TerraForest, changing the extra count to 0, 16, 50 and 100 in
separate processes. Each run keeps the same camera and the six ordinary residents.

```powershell
python tools/run_godot_check.py zombie_pressure --isolated-render --require 'CROWD_DIAGNOSTIC checks=' --timeout 230 -- --crowd-fps --lab-exclusive-runtime --lab-runtime-watch --crowd-island --crowd-count=100 --crowd-capped
```

Omit `--crowd-capped` for uncapped throughput. Omit `--crowd-island`
and `--crowd-count` together for the 16/50/100 arena sweep with a moving
target. Add `--crowd-profile` for per-tick timings on a separate run.
A successful diagnostic checks sample integrity only. `--require-stable-crowd`
also requires every draw interval to meet 58 FPS capped or 61 FPS uncapped,
with simulation within 0.5 Hz of 60. Profiled samples cannot qualify.
`CROWD_GATE` also reports the separate 20% reserve. All figures below
include every draw after the 120-tick warmup. Admission is timed separately.
Intervals are measured between engine post-draw callbacks. Display scanout,
loading and session joins are outside this test.

The [island fixture](../tests/zombie_pressure.gd) in `bee63990` uses the read-only Island save,
ground cover, actors, vehicles and construction. The stationary target
receives contact events with health loss disconnected to avoid respawn.
Awareness, local separation and navigation run in groups of up to 16,
all sharing one physics space. Each group has its own probe and planning
budgets. The check requires every extra actor to process physics awake
and finish over a metre from spawn. Chase counts vary during attacks and
pathfinding. Visibility of every actor on every frame is outside this check.
This is a local load test. One authoritative pool, persistent encounters
and multiplayer presentation still need separate testing.

### Island measurements

Godot 4.7.2 Forward+, i5-12450H and RTX 4050 Laptop GPU. One local
source run per count, 1920 × 1080 at 1× with 2× MSAA, 60 FPS cap,
VSync on, streamed occlusion off, 60 Hz simulation requested. All four
used the same start near (780, 47, 892), with six ambient residents at
entry. These are extra active counts. The receipt hashes matched after
every test. Peak process RAM was 4.25–4.32 GiB, in the warning range,
and dedicated GPU memory was 1.64–1.65 GiB. No clock matching or
other-machine comparison was performed.

| Extra active | Average FPS | Slowest 60 FPS | p95 / p99 / worst ms | Frames below 58 | Simulation Hz |
| ---: | ---: | ---: | ---: | ---: | ---: |
| [0](../reports/checks/20261213T132823737113Z/console.log) | 60.00 | 59.24 | 17.38 / 18.15 / 28.73 | 65 / 720 | 60.00 |
| [16](../reports/checks/20261213T132735376897Z/console.log) | 59.22 | 55.55 | 19.23 / 23.15 / 45.30 | 209 / 711 | 60.05 |
| [50](../reports/checks/20261213T132646402835Z/console.log) | 6.57 | 6.45 | 169.39 / 181.07 / 181.07 | 79 / 79 | 52.54 |
| [100](../reports/checks/20261213T132542214229Z/console.log) | 3.53 | 3.53 | 315.26 / 327.17 / 327.17 | 60 / 60 | 28.23 |

All 50 and all 100 moved and remained active. At least 44 and 93,
respectively, were chasing on each tick. Both samples spent eight physics
ticks per drawn frame on average. Even at that rate simulation fell behind.
The 50 and 100 runs had GPU monitor p95 of 65.76 and 82.42 ms. These
asynchronous readings may include waits. They do not isolate GPU cost.
The 100 run took 17 seconds to reach the minimum 60 intervals.

The [uncapped arena test](../reports/checks/20261213T133111089593Z/console.log)
with `--require-stable-crowd` returned a failure. The 16-body control
met both frame budgets. At 50 the average was 93.31 FPS, yet 12 of
1,121 frames missed 58 FPS and 36 missed 61. The worst frame took
26.63 ms. At 100 the average was 5.46 FPS and all 66 frames missed.
The raw intervals independently reproduced the counts and frame times.

The separate [50-body profile](../reports/checks/20261213T132914812005Z/console.log)
recorded 10.54 ms per physics tick for the added bodies. Animation took
2.13 ms, intent including motion guards took 3.15 ms and moving bodies
took 4.83 ms. Group management took another 2.36 ms. That leaves about
3.5 ms of the 61 FPS budget for everything else on a one-tick frame.
In a [local trial](../reports/checks/20261213T133011964556Z/console.log),
keeping inactive ragdoll simulators in place changed the slowest window
from 6.49 to 6.94 FPS. All 88 frames missed. These single profiled runs
lack matched clocks, motion and death-transition evidence. The trial
was removed.

### Return criteria for active crowds

Measure collision sweeps and shared support work first. Compare against
independent results at stairs, doors, edits, water and crowd contact.
Keep one physical integrator per active actor and validate animation,
contact timing, fairness, incapacitation and corpse transitions. Remeasure
presentation and catch-up separately. The [awareness pool](../addons/world_runtime/native/zombie_awareness.cpp)
accepts at most 16 and the [navigator](../addons/world_runtime/native/actor_navigator.cpp)
at most 64. The [guest snapshot](../addons/addon_game_session/session_creatures.gd)
currently sends up to 16 records of 69 bytes each. A new complete-set
protocol must handle missing and reordered batches before retiring
absent actors. Verify owner and guest agreement through joining, movement,
wake, combat, removal, save and reconnect.

Retest 50–100 active residents under a single authority on the saved
and apartment routes with normal health and the same interaction and
visual coverage. Require the [full comparisons](#delivery-order-and-return-criteria)
and both the capped and uncapped absolute frame gates before changing
defaults. Keep the two-machine and human reviews open.

### Earlier runs and rejected changes

The [ordinary pursuit test](../reports/checks/20261213T132402003436Z/run.json)
passed 22 checks. Earlier development runs include a [storage preflight
refusal](../reports/checks/20261213T130605862584Z/run.json) and a [script failure](../reports/checks/20261213T130725205894Z/run.json).
The [first arena](../reports/checks/20261213T130743349620Z/run.json)
retained synchronization during an uncapped request. The
[first profile](../reports/checks/20261213T130910450714Z/run.json) ran out
of interval storage at 16. The [stationary ragdoll trial](../reports/checks/20261213T131039681870Z/run.json)
had fewer late frames at 50 and a longer worst frame. At 100 every frame was
late. The [early island run](../reports/checks/20261213T131255246982Z/run.json)
omitted gameplay systems. The initial formation recorded
[60 FPS without extras](../reports/checks/20261213T131918944246Z/run.json)
and [6.67 FPS at 50](../reports/checks/20261213T131811194766Z/run.json).
At 100, [98 moved](../reports/checks/20261213T132023628516Z/run.json).
A [narrower grid](../reports/checks/20261213T132429233158Z/run.json)
failed admission. The measured series above searched a wider frontage
from the centre outward and required all requested actors to qualify.

## Retired ground cover in normal play

13 December 2026. The maintainer explicitly approved enabling this change
despite mixed frame times. The usual acceptance rules still apply to other
performance changes. The [six apartment pairs](../reports/checks/20261213T105305703822Z/RESULTS.md)
recorded 9,096 → 1,632 terrain requests and 170 → 173 late frames. The
median paired change in the slowest 60 frames was −1.21 FPS. GPU clocks
exceeded the comparison tolerance. The [saved route](../reports/checks/20261213T103502210345Z/RESULTS.md)
also had mixed results. The cause of the draw stalls remains open.

Up to 32 retired natural cells retain at most 64 KiB each of packed
placements and shelter points. Render, collision and interaction owners
still retire. Returns validate inputs, then publish through the ordinary
path at most once per frame. Authored owners always regenerate. The cache
is transient and clears on reset. Use `--lab-no-reuse-retired-cover` for
the regeneration control and `--lab-check-cover` for walking counters.
Run `py -3 -B tools/run_godot_check.py ground_cover_reuse --isolated-render --require GROUND_COVER_REUSE`
to check placement, edits, picking and moving views.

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

## Rejected trial of 13 December 2026

The local trial failed to show an improvement without regressions. Its
runtime changes, switches and binaries are excluded from `master`. Only
the post-run crossing analysis, its test and written findings remain.

The slowest 60-frame window fell from 92.64 to 90.24 FPS on the saved
route and from 95.75 to 88.34 FPS near apartments. Across those final
two comparisons, late frames inside crossing windows fell from 31 to 6
while late frames outside rose from 18 to 35. GPU clocks exceeded the
lab's 10% spread limit in every run. These observations block acceptance
and do not establish which individual change caused the differences.

The twelve 30-second Wild_Forest sprint and jump tests ran uncapped at
1920 × 1080. The first four compared a 16-cell reserve against controls.
The next four compared coverage auditing alone with the reserve, shared
preparation, batched readiness and sparse updates under the same audit.
The final four compared ordinary settings with the combined audit plus
directional preload and revised reserve eviction. Each run raised the
RAM warning. None met the full capacity or reserve targets.

Misses count frames over the 61 FPS, 60 FPS and 20% reserve thresholds,
respectively. Crossings count affected transitions out of twelve. Memory
is peak process private commit and dedicated GPU allocation in GiB.

| Route and trial | Frames | Mean / slowest 60 FPS | p95 / p99 / max ms | Misses | Crossings | GPU MHz | RAM / VRAM |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [Saved control](../reports/checks/20261213T070809995900Z/run.json) | 3041 | 101.23 / 76.83 | 13.417 / 17.530 / 33.119 | 49 / 44 / 177 | 9 | 1905–2445 | 4.294 / 1.648 |
| [Saved reserve](../reports/checks/20261213T070935156596Z/run.json) | 3156 | 105.06 / 90.86 | 11.853 / 14.930 / 25.342 | 13 / 11 / 67 | 2 | 1980–2415 | 4.451 / 1.653 |
| [Apartments control](../reports/checks/20261213T071059975448Z/run.json) | 3548 | 118.13 / 87.12 | 12.640 / 15.206 / 21.778 | 18 / 16 / 136 | 10 | 2070–2535 | 4.313 / 1.651 |
| [Apartments reserve](../reports/checks/20261213T071354939634Z/run.json) | 3514 | 117.04 / 98.32 | 12.223 / 15.471 / 39.494 | 17 / 14 / 108 | 6 | 2100–2535 | 4.436 / 1.648 |
| [Apartments combined](../reports/checks/20261213T071919160421Z/run.json) | 3455 | 115.05 / 88.66 | 12.532 / 15.317 / 39.030 | 19 / 17 / 115 | 5 | 2070–2535 | 4.332 / 1.651 |
| [Apartments audit](../reports/checks/20261213T072051620731Z/run.json) | 3284 | 109.36 / 84.78 | 13.575 / 16.746 / 24.135 | 37 / 33 / 208 | 11 | 2070–2520 | 4.458 / 1.651 |
| [Saved audit](../reports/checks/20261213T072222082060Z/run.json) | 2943 | 97.99 / 74.18 | 14.160 / 18.353 / 25.073 | 70 / 61 / 244 | 12 | 1845–2400 | 4.303 / 1.653 |
| [Saved combined](../reports/checks/20261213T072418003349Z/run.json) | 3151 | 104.91 / 94.60 | 11.883 / 14.214 / 20.103 | 8 / 8 / 61 | 4 | 2115–2475 | 4.302 / 1.653 |
| [Saved default](../reports/checks/20261213T073011173748Z/run.json) | 3125 | 104.06 / 92.64 | 12.392 / 15.176 / 20.531 | 21 / 19 / 105 | 9 | 1995–2460 | 4.331 / 1.653 |
| [Saved predictive](../reports/checks/20261213T073140209608Z/run.json) | 3137 | 104.48 / 90.24 | 12.008 / 15.033 / 23.222 | 18 / 16 / 74 | 3 | 2025–2355 | 4.306 / 1.653 |
| [Apartments predictive](../reports/checks/20261213T073305018081Z/run.json) | 3375 | 112.36 / 88.34 | 12.949 / 16.095 / 25.553 | 23 / 21 / 154 | 3 | 1995–2520 | 4.322 / 1.651 |
| [Apartments default](../reports/checks/20261213T073437976086Z/run.json) | 3350 | 111.55 / 95.75 | 12.993 / 15.939 / 25.345 | 28 / 23 / 158 | 11 | 2085–2535 | 4.446 / 1.651 |

The [first headless fixture](../reports/checks/20261213T071621779020Z/run.json)
failed 15 of 69 assertions because instance readback was unavailable.
The later [dense](../reports/checks/20261213T073612478306Z/run.json)
and [sparse](../reports/checks/20261213T073618450937Z/run.json) renderer
fixtures passed 104 checks each, including an expected incomplete result
at four times local density. The query hit its 256-result limit. Isolated
packet and submission improvements did not qualify the runtime changes.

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

Before committing or submitting a frame-time change, require three
alternating full-quality pairs on each route at
comparable clocks, including the slowest rolling 60 frames, p95, p99,
worst, late counts and full coverage. The working improvement target is
at least 5 FPS in the slowest window. Any regression or inconclusive
comparison blocks the change, including opt-in implementations. Check
memory, interaction and moving visual parity as well as frame times.
Retain measurements when rejecting a trial. Keep absolute frame gates,
human review and checks on additional hardware open until verified.
Keep streamed occlusion off and prepare the entire generated sign catalog.
