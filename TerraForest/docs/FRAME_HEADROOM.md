# Frame time and world scale

For an implementation comparison, [measure system cost](#comparing-system-cost)
on deterministic inputs first. The targets below describe whole-game
capacity and pacing. Report those results separately.

Agreed direction, 13 December 2026. Preserve world quality, view distance,
physical interactions and existing saves. Follow the [rendering contract](WORLD_RENDERING_CONTRACT.md#preventing-frame-time-regressions)
and [walking gate](../issues/runtime-performance/WALKING_LAB.md#acceptance-contract).
The 14 December target is **100 FPS uncapped and stable 61 FPS**.
Every interval counts toward the 16.3934 ms limit and the separate
13.1148 ms reserve check. Keep normal 60 FPS presentation and cold join
measurements separate.

The [runtime design](RUNTIME_FRAME_PLAN.md) sets out the 10 ms budget
for current content, the [practical results](RUNTIME_FRAME_EVIDENCE.md#testing-the-100-fps-design)
and the first experiments. The existing [delivery and acceptance rules](#delivery-order-and-return-criteria)
remain in force. Current human and zombie models serve as load fixtures
pending replacement. Prioritize shared runtime work over rig-specific tuning.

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

### First 50-zombie optimization trials

13 December 2026 · Open. Every island run below missed **every** 58 FPS
deadline. The experiments were removed. Normal gameplay, native binaries,
graphics, six ordinary residents and the 16-body encounter limit remain
unchanged. No 100-body promotion or multiplayer claim follows from these
tests. Each island sample used 50 extra roamer bodies plus six ambient
residents at entry and a stationary target with health loss disconnected.
Fixture hashes matched. RAM warnings ranged from 4.23 to 4.37 GiB.
These exploratory runs lack matched clocks and alternating route pairs.

| Island at 60 FPS cap, unprofiled | Average FPS | Slowest 60 FPS | p95 / p99 / worst ms | Simulation Hz |
| --- | ---: | ---: | ---: | ---: |
| [Original](../reports/checks/20261213T132646402835Z/console.log) | 6.57 | 6.45 | 169.39 / 181.07 / 181.07 | 52.54 |
| [Shared queries, idle physics detached and constant tracks removed](../reports/checks/20261213T134153117948Z/console.log) | 18.81 | 15.41 | 70.34 / 76.49 / 81.40 | 60.09 |
| [Also detach hidden surfaces and cache walking speed](../reports/checks/20261213T134356784109Z/console.log) | 20.54 | 15.90 | 73.14 / 91.44 / 109.42 | 60.05 |
| [Reattach on damage, retain original tracks](../reports/checks/20261213T134625105738Z/console.log) | 14.30 | 11.64 | 133.75 / 153.72 / 168.15 | 59.53 |
| [Repeat with reattachment](../reports/checks/20261213T134814091647Z/console.log) | 17.45 | 16.21 | 72.86 / 123.81 / 162.42 | 59.84 |

The timing checks in `8e72b036` explain why simulation can reach 60 Hz while draws lag.
`draws_by_steps[i]` counts frames spanning exactly i physics ticks. The
profile splits elapsed time at the first physics callback in each batch,
process start, pre-draw and post-draw. It checks the histogram against
the total ticks and frames. These are elapsed times including waits.
The [original profile](../reports/checks/20261213T133537695616Z/console.log)
recorded eight steps per frame, 16.57 ms per tick. The
[final control](../reports/checks/20261213T135115847302Z/console.log)
recorded all 608 steps in 76 draws, 17.51 ms per tick and 18.03 ms
outside physics per draw. An [arena profile](../reports/checks/20261213T135240511792Z/console.log)
also checked frames with no physics tick.

* [Removing inactive ragdolls from physics](../reports/checks/20261213T133649945638Z/console.log)
  lowered the observed physics time to 14.88 ms per tick. The worst frame
  rose from 173.22 to 187.54 ms. The [uncapped run](../reports/checks/20261213T133757210921Z/console.log)
  reached 9.15 FPS.
* A positive readiness query over a 28 × 16 × 28 m area around the player
  agreed with [84,330 individual queries](../reports/checks/20261213T133902762690Z/console.log).
  The [timed trial](../reports/checks/20261213T133953732832Z/console.log)
  also skipped redundant animation name lookups. Test live edits, changing
  coverage and transformed geometry before reusing such a result within a tick.
* [Removing invariant tracks](../reports/checks/20261213T134104286786Z/console.log)
  reduced the alert walk from 184 to 171 tracks. [Also detaching 1,300
  hidden surfaces](../reports/checks/20261213T134308116653Z/console.log)
  and caching gait state reached 21.83 FPS uncapped. Physics averaged
  11.92 ms per tick, with 3.05 ms from process to draw, 9.66 ms drawing
  and 0.31 ms elsewhere per frame. Even one tick plus those average
  costs exceeds the frame budget. Measure active capsule sweeps and
  skinned draw submission independently before combining changes again.
  [Separate rendering](../reports/checks/20261213T134748537805Z/run.json)
  reproduced the empty-image error and was stopped before timing.

The reattachment version passed [33 lifecycle](../reports/checks/20261213T134559604898Z/console.log)
and [22 pursuit checks](../reports/checks/20261213T134605721581Z/console.log).
On the capped arena test, the [trial](../reports/checks/20261213T135002661233Z/console.log)
missed 102 of 720 frames versus 73 in the [control](../reports/checks/20261213T135054235794Z/console.log).
All nine pose hashes matched for both pixels and bone transforms. Run
the arena with `--crowd-fps --crowd-count=50 --crowd-capped --crowd-poses`
to compare `CROWD_POSE` rows on the same hardware. Five actors hold
staggered walk, attack and hit poses after timing, including a changed
limb. Images stay in memory. This sampled check leaves moving visual
review, live damage transitions, real encounters and co-op validation open.

### Capsule movement and skinned rendering

13 December 2026 · Open. All 50 extra zombies moved in the local
1080p island runs alongside six ambient residents. **Every frame with
50 extras missed 58 FPS.** No experiment qualified for normal play.
The game code, native library, graphics settings and population limits
remain unchanged. The trials had no clock matching or paired travel runs.
Island fixture hashes matched and RAM peaked at 4.23–4.37 GiB (warnings).

| Capped, unprofiled island trial | Average FPS | Slowest 60 FPS | p95 / p99 / worst ms | Frames below 58 | Simulation Hz |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Earlier original](../reports/checks/20261213T132646402835Z/console.log) | 6.57 | 6.45 | 169.39 / 181.07 / 181.07 | 79 / 79 | 52.54 |
| [Grouped arm, hand and foot surfaces with movement changes](../reports/checks/20261213T140838783910Z/console.log) | 28.12 | 25.74 | 46.91 / 50.42 / 53.46 | 338 / 338 | 60.07 |
| [Repeat](../reports/checks/20261213T141357099952Z/console.log) | 28.53 | 24.73 | 46.49 / 52.41 / 61.89 | 343 / 343 | 60.06 |
| [Also group torso, head and legs](../reports/checks/20261213T141131652386Z/console.log) | 31.32 | 27.23 | 43.30 / 48.04 / 49.27 | 376 / 376 | 60.06 |
| [First grouping with original instances detached from rendering](../reports/checks/20261213T141307955532Z/console.log) | 26.38 | 23.37 | 49.81 / 59.14 / 65.96 | 317 / 317 | 59.99 |

The [uncapped island without extras](../reports/checks/20261213T135617873812Z/console.log)
averaged 106.39 FPS with one late interval in 1,277. The
[original with 50](../reports/checks/20261213T135736158820Z/console.log)
averaged 6.56 FPS. The [combined profile](../reports/checks/20261213T140748852475Z/console.log)
used 11.12 ms per physics tick and 11.95 ms per draw outside physics.
Adding those averages gives 23.07 ms for a frame with one tick, about
6.68 ms over the 61 FPS budget. Of 334 draws, 312 spanned two or
three ticks. The 50 bodies spent 2.61 ms on movement, 2.12 ms on
animation and 1.60 ms on intent per tick. The four group updates took
1.81 ms. Drawing took 8.85 ms per frame including waits. These costs
overlap the totals above. A faster simulation alone cannot establish
stable presentation.

* The [instrumented control](../reports/checks/20261213T140117556627Z/console.log)
  counted 38 upward clearance tests and 56 slide calls per tick including
  ambient bodies. [Changing sweep order after peer contact](../reports/checks/20261213T140209589953Z/console.log)
  reduced upward tests to 1.4 but increased the worst frame from 176.51
  to 188.94 ms. [Checking both allowed heights first](../reports/checks/20261213T140524268145Z/console.log)
  retained the physical slide and reduced movement time for 50 from
  4.94 to 4.11 ms. Throughput was 6.93 FPS.
* [Repacking vertices](../reports/checks/20261213T135836642370Z/console.log)
  changed eight of nine images despite identical bone transforms.
  [Island throughput](../reports/checks/20261213T135906381789Z/console.log)
  was 6.62 FPS. [Copying packed attributes directly](../reports/checks/20261213T140658789052Z/console.log)
  matched all nine. The combined trial kept the original animation tracks,
  grouped eight surfaces into two, restored inactive physics and hidden
  parts on damage, cached gait work and shared positive readiness checks.
  Its [nine images and bone transforms](../reports/checks/20261213T140928309564Z/console.log)
  matched the [arena reference](../reports/checks/20261213T135054235794Z/console.log).
  Late frames rose from 73 to 96 of 720. [Lifecycle checks](../reports/checks/20261213T141003486076Z/console.log)
  passed. The [wider grouping](../reports/checks/20261213T141041555707Z/console.log)
  changed [three walking images](../reports/checks/20261213T141019418037Z/console.log).
  [Detaching originals](../reports/checks/20261213T141246227049Z/console.log)
  matched the images but missed 142 of 721 arena frames.

#### Comparing movement

Run the headless replay from `f84b7558` with a known control digest from
the same platform and build. Omit the last argument to record a control.

```powershell
python tools/run_godot_check.py zombie_pressure --headless --require 'CROWD_STEPS checks=' --timeout 120 -- --lab-exclusive-runtime --lab-runtime-watch --crowd-steps --expect-step-trace=b6695b2e7f29805be4cffc1f9d313f892ad5133727ce3808252ce7ca6c1a49dd
```

Six pairs of standing capsules move toward four risers, then reverse
under prescribed velocity inputs. One lane has a low ceiling. Over 420 ticks
the [control](../reports/checks/20261213T140459955513Z/console.log),
[reordered sweeps](../reports/checks/20261213T140512251709Z/console.log),
[combined trial](../reports/checks/20261213T140950256752Z/console.log)
and [restored runtime](../reports/checks/20261213T142826336452Z/console.log)
matched on 5,040 moves with 1,224 peer contacts and 167 steps.
The digest covers positions, velocities, floor state, step results,
ordered contact normals and peer indices. This isolates the movement
solver from live AI and rendering.

Add `--crowd-motion` to a separate rendered 50-body run to log hashes
over ten windows of 60 physics ticks from activation. They include
actor motion, floor state, slide counts, actions, awareness, clip times,
target position and cumulative damage. Traced timings cannot qualify.
The [trial with independent readiness checks](../reports/checks/20261213T141840774947Z/console.log)
matched 84,322 individual answers but diverged from the
[unverified trial](../reports/checks/20261213T141930445875Z/console.log)
on the first motion window. The [instrumented control](../reports/checks/20261213T142019850168Z/console.log)
also differed. Two controls on the original library
([first](../reports/checks/20261213T142246776948Z/console.log),
[repeat](../reports/checks/20261213T142337906593Z/console.log)) started
with identical numeric state hashes. The first 60-tick window already
differed. Cumulative damage matched through tick 360, then differed at
420 and reached 259.8 versus 241.2 by tick 600. Live repeatability is
unresolved.

The first 60 `CROWD_PLAN` rows separate per-group route work and
planning time from numeric body inputs and steering targets. In
[one original run](../reports/checks/20261213T142556860363Z/console.log)
and a [repeat](../reports/checks/20261213T142702978154Z/console.log)
with the same initial numeric state,
the first group completed six and seven operations on tick 0, taking
776 and 853 µs. The [navigator](../addons/world_runtime/native/actor_navigator.cpp)
checks elapsed time after each operation and stops at or above 750 µs even when
the work limit allows more. Steering first differed on tick 5 with
matching body inputs. Body inputs differed on tick 6. This identifies
a source of variation before the first attack. It cannot establish the
cause of every later difference.

Compare movement against recorded steering inputs in a separate replay
before assessing live fairness and timing. Keep the planner budget in
live checks. Test positive readiness under edits and travel, then profile
the full cost of animation, collision and rendering together. The
[ordinary pursuit](../reports/checks/20261213T142427217645Z/console.log)
and [lifecycle](../reports/checks/20261213T142448035687Z/console.log)
controls passed after restoration.

### Parallel animation and island movement

13 December 2026 · Open. The 28.53 FPS experiment was restored from
its verified local archive on top of `60c63860`. The table uses the
read-only island, full 1080p settings, six ambient residents and 50
extras in four groups. All island fixture hashes matched. Clocks were
unmatched. The trials were removed from the game. Libraries, graphics
quality, 60 Hz simulation and resident limits remain unchanged.

| Capped, unprofiled island trial | Average FPS | Slowest 60 FPS | p95 / p99 / worst ms | Frames below 58 | Simulation Hz |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Restored experiment](../reports/checks/20261213T144405608350Z/console.log) | 24.51 | 18.44 | 62.72 / 94.35 / 113.02 | 295 / 295 | 59.99 |
| [Parallel clip evaluation](../reports/checks/20261213T144707989220Z/console.log) | 28.96 | 22.50 | 49.91 / 59.23 / 66.13 | 348 / 348 | 60.08 |
| [Also group surfaces and check local clearance](../reports/checks/20261213T145442033717Z/console.log) | 43.16 | 33.62 | 32.81 / 38.82 / 49.99 | 511 / 518 | 60.00 |
| [Repeat](../reports/checks/20261213T145730533574Z/console.log) | 28.49 | 18.66 | 70.98 / 96.27 / 102.79 | 342 / 342 | 59.65 |
| [With native spacing](../reports/checks/20261213T150055314521Z/console.log) | 29.70 | 24.65 | 46.15 / 54.69 / 66.19 | 357 / 357 | 59.99 |
| [Native spacing repeat](../reports/checks/20261213T150258086184Z/console.log) | 31.94 | 29.77 | 39.10 / 48.03 / 71.68 | 384 / 384 | 59.98 |

* The [restored profile](../reports/checks/20261213T144249125816Z/console.log)
  spent 11.66 ms per physics tick and 12.32 ms per draw outside physics.
  Evaluating each living model in its own Godot process group before
  movement used 12 threads and had no missed handoffs in the
  [arena](../reports/checks/20261213T144512034006Z/console.log) or
  [island profile](../reports/checks/20261213T144533897428Z/console.log).
  Physics fell to 10.69 ms per tick. The time moved to workers remains
  part of the batch.
* [Comparing 20 grouping layouts](../reports/checks/20261213T144636483841Z/console.log)
  isolated the walking mismatch to combinations that included the head.
  Keeping it separate and hiding redundant renderer instances reached
  [40.26 FPS](../reports/checks/20261213T144827920012Z/console.log) but
  changed [three attack samples](../reports/checks/20261213T144805975637Z/console.log).
  Switching back to original surfaces before drawing active morphs
  matched [all nine samples](../reports/checks/20261213T144926547812Z/console.log)
  against the [reference](../reports/checks/20261213T135054235794Z/console.log).
  Late arena frames rose from 73 to 131 of 720. A
  [failed island run](../reports/checks/20261213T144948364906Z/console.log)
  referenced an actor after removal. Its disappearance remains unexplained.
  The check now fails explicitly on a lost actor.
* [Predicting blockage from prior contacts](../reports/checks/20261213T145159417628Z/console.log)
  produced four disagreements in a combined probe. The prediction never
  drove movement. That sample also contained a 1,023.51 ms interval and
  reached 4.60 GiB process RAM and 1.91 GiB dedicated GPU memory. The
  cause remains open. A [separate check](../reports/checks/20261213T145351988615Z/console.log)
  found no disagreement on 26,031 opportunities to omit the higher
  clearance sweep when no nearby ragdoll could require it. The
  [timed version](../reports/checks/20261213T145639115835Z/console.log)
  reduced raised sweeps from 83.4 to 45.4 per tick. It still took
  10.31 ms per tick and 10.75 ms outside physics per draw.
  Test a ragdoll moving or appearing during the same tick before reuse.
* The batched spacing calculation matched 42,050 actor vectors in
  the [arena](../reports/checks/20261213T145940089510Z/console.log) and
  42,100 on the [island](../reports/checks/20261213T150002280450Z/console.log).
  With the reference calculation removed the [profile](../reports/checks/20261213T150158935557Z/console.log)
  spent 0.063 ms per tick on spacing and interest queries compared with
  0.314 ms before batching. The average tick and draw still accounted
  for 9.93 + 12.16 ms, about 5.70 ms above the 61 FPS budget. The
  GPU monitor p95 was 9.74 ms in the 43.16 FPS sample and 26.51 ms
  on repeat. These readings include waits and cannot identify the cause.

With the original library restored, the [uncapped zero-extra control](../reports/checks/20261213T150452705413Z/console.log)
recorded 94.19 FPS and a slowest window of 77.02 FPS. All 1,131 draws
met 58 FPS. Two missed 61 FPS, with a worst interval of 17.20 ms. Averages
of 2.55 ms per tick and 8.99 ms outside physics leave about 4.85 ms
for added work on a single-tick frame. The native spacing profile adds
about 10.55 ms on this comparison. These estimates include waits,
use different runs and provide no assurance of headroom during travel.
Separate scene synchronization, collision response and rendering costs
under matched load before retrying. Keep the missing actor, long stall,
live contact and moving-image review open.

The two trial patches are in verified cold storage locally under
`reports/zombie_pressure_trials`. Receipts beginning `a85a078c` and
`b06f2e76` identify the variants without and with native spacing.
Both remain uncommitted. Neither qualified for route comparisons.

#### Animated stair replay

`e33d47ce` adds a 420-tick headless replay for 12 real actors with
prescribed velocity and clip requests. It exercises normal body and
animation callbacks. Walk, attack, hit and dragging clips are staggered
across the group. Compare the digest on the same platform. This tests
motion and poses independently of live planning and damage delivery.

```powershell
python tools/run_godot_check.py zombie_pressure --headless --require 'CROWD_STEPS checks=' --timeout 120 -- --lab-exclusive-runtime --lab-runtime-watch --crowd-steps --crowd-animated --expect-step-trace=cc54a05a0244fb787a7821bf08105772b95868de1f7b35622a58562892f6beeb
```

The [initial trial](../reports/checks/20261213T145312075876Z/console.log)
and [control](../reports/checks/20261213T145339744689Z/console.log) both
let the leading capsule rise just outside the original roof. A
[longer roof](../reports/checks/20261213T145544040001Z/console.log)
interfered with spawn. Extending the roof by half a metre in the
animated fixture covered the approach and retained the original low
clearance requirement. The [trial](../reports/checks/20261213T145615036598Z/console.log)
and [control](../reports/checks/20261213T145626912641Z/console.log)
matched across 5,040 body updates and 425 peer contacts.
The restored game passed [25 animated checks](../reports/checks/20261213T150606858848Z/console.log),
[21 original stair checks](../reports/checks/20261213T150619767729Z/console.log),
[22 pursuit checks](../reports/checks/20261213T150632890748Z/console.log)
and [33 lifecycle checks](../reports/checks/20261213T150653159397Z/console.log).
The results apply to the local fixtures. They leave live damage, contact
through edits, full route comparisons and multiplayer unverified.

### Island repeat variability

13 December 2026 · Open. The island diagnostic with 50 extra moving actors and six
ambient residents produced [43.16](../reports/checks/20261213T145442033717Z/run.json)
and [28.49 FPS](../reports/checks/20261213T145730533574Z/run.json).
The second sample had 65 draws with at least three physics ticks,
up from three. The GPU monitor p95 rose from 9.74 to 26.51 ms.
Draw calls increased by 0.54% and route work fell from 1,602 to 1,463.
Estimated CPU usage outside the game rose from 5.2% to 20.2% of
the machine. Those older samples lack clocks and precise measurement
boundaries. The estimate uses the interior 3–12 seconds before engine
exit, subtracting the process share across 12 logical processors from
system busy time. Another game started 14 seconds before the second
launch. Its activity is a plausible contributor. The original runs
cannot establish how much each source of contention cost.

The following diagnostics used the archived `a85a078c` variant, a
60 FPS cap, native 1080p and unchanged graphics and physics. The
Windows power plan was restored to Legion Quiet Mode after two runs.
Changing that plan did not establish a hardware mode change. The
other game closed before the last four controls in the table. Each linked
receipt includes the process measurements and the log in the
same folder contains the full interval sequence. GPU timing
includes waits. Clock samples cover the measurement period only.

| Island control | FPS | Slowest 60 FPS | GPU monitor p95 ms | Median GPU MHz | Other CPU estimate | Draws with 3+ ticks |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Quiet](../reports/checks/20261213T155501103498Z/run.json) | 27.95 | 23.56 | 29.12 | 780 | 19.4% | 65 |
| [Quiet repeat](../reports/checks/20261213T155655762304Z/run.json) | 24.88 | 17.41 | 28.91 | 780 | 19.6% | 90 |
| [Performance](../reports/checks/20261213T155826411423Z/run.json) | 29.62 | 24.15 | 28.46 | 780 | 18.0% | 41 |
| [Performance repeat](../reports/checks/20261213T155918149074Z/run.json) | 31.64 | 26.21 | 28.71 | 780 | 17.1% | 21 |
| [Quiet after closure](../reports/checks/20261213T160756928974Z/run.json) | 27.90 | 23.01 | 11.24 | 2,078 | 20.6% | 74 |
| [Quiet repeat](../reports/checks/20261213T160848815446Z/run.json) | 34.59 | 26.51 | 9.51 | 2,468 | 13.9% | 24 |
| [Quiet third control](../reports/checks/20261213T161611020692Z/run.json) | 27.95 | 23.97 | 10.70 | 2,220 | 18.2% | 62 |
| [Quiet after steering trials](../reports/checks/20261213T162222276457Z/run.json) | 37.54 | 30.75 | 9.81 | 2,445 | 8.5% | 6 |

The [uncapped profile](../reports/checks/20261213T161037735750Z/console.log)
recorded 10.30 ms per physics tick and 11.83 ms per draw outside physics.
Even one tick and one draw at those averages exceed the 58 FPS budget
by 4.89 ms. The 50 bodies spent 2.64 ms moving and 1.55 ms choosing
actions including 0.84 ms guarding motion. Group updates took another
1.97 ms. Faster graphics alone cannot cover the remaining CPU work.
The earlier GPU profiles with [50](../reports/checks/20261213T160018273614Z/console.log)
and [zero extras](../reports/checks/20261213T160109318244Z/console.log)
averaged 18.39 and 75.14 FPS at different clocks. Pass times from those
runs cannot isolate the cost of the added actors.

* Deferring the impact modifier and evaluating bone transforms on animation
  workers passed the [animated replay](../reports/checks/20261213T160528616421Z/console.log)
  and matched [nine sampled poses and images](../reports/checks/20261213T160541321577Z/console.log).
  The [first run](../reports/checks/20261213T160604886287Z/console.log)
  and [repeat](../reports/checks/20261213T160943466261Z/console.log)
  reached 33.01 and 31.16 FPS. The [profile](../reports/checks/20261213T160657132508Z/console.log)
  averaged 10.71 ms per tick plus 11.92 ms outside physics per draw.
* Removing four unchanged source meshes from the scene tree
  [broke attack contact](../reports/checks/20261213T161153638476Z/console.log)
  despite identical images. Keeping their transforms and releasing only
  redundant renderer geometry passed [37 replay checks](../reports/checks/20261213T161238541614Z/console.log)
  and [33 lifecycle checks](../reports/checks/20261213T161251380167Z/console.log).
  [All nine images](../reports/checks/20261213T161257793371Z/console.log)
  matched. The arena still missed 58 FPS on 176 of 720 frames.
  The [island trial](../reports/checks/20261213T161328593307Z/console.log)
  reached 26.06 FPS and [repeated](../reports/checks/20261213T161515090683Z/console.log)
  at 25.57 with a 212.63 ms stall and 59.47 Hz simulation. The
  [profile](../reports/checks/20261213T161419318752Z/console.log)
  averaged 11.35 ms per tick plus 12.75 ms outside physics per draw.
* [22 pursuit checks](../reports/checks/20261213T161739291875Z/console.log)
  passed with typed resident access and a position snapshot for each
  group. The [island comparison](../reports/checks/20261213T161759868379Z/console.log)
  evaluated both calculations and matched 42,050 steering vectors.
  With the reference disabled, [spacing and interest](../reports/checks/20261213T161853455487Z/console.log)
  took 0.159 ms per tick compared with 0.305 ms in the control. Total
  physics still took 11.22 ms per tick with 13.08 ms outside per draw.
  The [capped trial](../reports/checks/20261213T161957176971Z/console.log)
  averaged 36.63 FPS and [repeated](../reports/checks/20261213T162058320014Z/console.log)
  at 40.45 FPS. Slowest windows were 28.54 and 33.24 FPS.
  Frame times at p95, p99 and worst were 39.58, 49.53 and 55.02 ms
  on the first run and 33.10, 40.31 and 51.23 ms on repeat.
  Estimated CPU use outside the game fell from 12.9% to 9.0% between these runs.
  All 926 intervals missed 58 FPS.

Against the last control, the best steering run improved the slowest
60 frames by 2.49 FPS. The other run fell below the control. Every
timed island draw with 50 extras missed 58 FPS. All 50 extra actors were active
throughout and moved over one metre each. The island fixture hashes matched.
The 50-actor runs raised RAM warnings. The stationary target, separate
navigation groups and varying clocks preclude conclusions about
50 residents in a shared multiplayer session. Treat higher GPU clocks
and lower background CPU load as conditions to match before comparing
live contact, world updates and draw submission on the same route.

The three rejected variants remain local in verified cold archives
under `reports/zombie_pressure_trials`. Receipts beginning `bcfdf1f3`,
`db1f3a2a` and `916c15d5` identify the impact, renderer and steering
trials based on `1e6d0ff1`. The original game library was restored
byte for byte. No graphics, gameplay or population defaults changed.

On the restored game the [uncapped zero-extra diagnostic](../reports/checks/20261213T162432819943Z/run.json)
reached 99.58 FPS with one interval above 17.24 ms in 1,195 draws.
The [animated replay](../reports/checks/20261213T162522123857Z/console.log),
[stair replay](../reports/checks/20261213T162535266752Z/console.log),
[pursuit](../reports/checks/20261213T162547859906Z/console.log) and
[lifecycle](../reports/checks/20261213T162607719049Z/console.log)
checks passed. The analyzer reproduced average FPS, the slowest rolling
60 frames, p95, p99, worst and GPU monitor p95 for all 22 island traces.

#### Capturing a crowd timeline

With `27d0d5a2`, add `--crowd-timeline` to a single-density diagnostic. The
[analyzer](../tools/analyze_crowd_timing.py) reads the existing receipt
and log. For example, from `TerraForest` in PowerShell, run the following
control and substitute the printed check directory for `<folder>`.

```powershell
python tools/run_godot_check.py zombie_pressure --isolated-render --require 'CROWD_DIAGNOSTIC checks=' --timeout 230 -- --crowd-fps --lab-exclusive-runtime --lab-runtime-watch --crowd-island --crowd-count=0 --crowd-profile --crowd-timeline
python -B tools/analyze_crowd_timing.py --by-second '<folder>'
```

The test logs the start time, tick count and GPU monitor reading per
draw alongside raw draw intervals. These are post-draw samples. GPU
readings can lag the draw and the test cannot measure display scanout.
The analyzer checks the tick histogram and totals, weights complete
CPU polling intervals by duration and aligns optional one-Hz NVIDIA
clock readings to the measured window. Missing or sparse samples leave
the corresponding estimates out. A final partial second reports its
duration separately. This diagnostic cannot satisfy the stability gate.

### Blocked walkers and animation timing

13 December 2026 · Open. These local island trials started from the
archived 43.16 FPS version. All 50 extra zombies stayed active, moved
over a metre and shared the physics space with the normal six. Graphics
and the 60 Hz simulation were unchanged. The time from the first worker
entering its animation callback to the last worker finishing includes
scheduling delays. It overlaps the physics batch. Counts of repeated poses
include the 120-tick warmup. Timing averages exclude it.

* The [initial profile](../reports/checks/20261213T164024534440Z/console.log)
  measured 10.16 ms per tick plus 10.65 ms per draw outside physics.
  With [worker timing](../reports/checks/20261213T164221405178Z/console.log)
  20,697 of 42,100 animation calls had zero playback speed. Reusing an
  unchanged walking pose after [12 repeated ticks](../reports/checks/20261213T164319639446Z/console.log)
  reduced the average worker span from 1.20 to 0.77 ms. The longest span
  rose from 11.08 to 41.20 ms. [Earlier reuse](../reports/checks/20261213T165209122084Z/console.log)
  with the same clip, cursor and zero playback speed skipped 20,013 of
  42,050 evaluations and measured 0.53 ms on average, 12.24 ms worst.
* The [slide comparison](../reports/checks/20261213T164718522696Z/console.log)
  found 2,655 repeated inputs after a stationary grounded tick. In 431 cases
  the resulting position, velocity, floor state, normal or slide count
  differed. Never infer a stationary result from the actor's inputs alone.
  Each actor still performed its physical slide. Delaying prior-contact
  inspection until a step could occur left [362 deferred reads](../reports/checks/20261213T164900958581Z/console.log)
  over 40,376 slides. Recent steps kept the original checks.
* The [combined profile](../reports/checks/20261213T165616086297Z/console.log)
  added typed resident access, a position snapshot for separation and
  cached gait names. It measured 9.00 ms per tick plus 10.38 ms outside
  physics per draw. Even these averages leave a 2.14 ms gap to 58 FPS
  on a single-tick draw. The [deferred contact](../reports/checks/20261213T164656089414Z/console.log)
  and [combined](../reports/checks/20261213T165505222764Z/console.log)
  arena trials matched all nine reference images and poses.
  However, damage totals in the moving arena differed (93.6 and 30.6)
  and late frames remained above the original 73. Keep live pursuit,
  hit timing and moving-image review open.

| Capped island timeline | Average FPS | Slowest 60 FPS | p95 / p99 / worst ms | Frames below 58 | Median GPU MHz | Other CPU estimate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Initial control](../reports/checks/20261213T163934798107Z/run.json) | 37.84 | 32.33 | 33.96 / 36.69 / 40.22 | 455 / 455 | 2,048 | 14.8% |
| [12 repeated ticks](../reports/checks/20261213T164409962488Z/run.json) | 38.33 | 25.91 | 41.01 / 54.15 / 68.75 | 456 / 460 | 2,183 | 16.5% |
| [Repeat](../reports/checks/20261213T164501127122Z/run.json) | 45.35 | 35.19 | 31.53 / 43.16 / 48.36 | 479 / 545 | 2,520 | 8.3% |
| [Also defer contact reads](../reports/checks/20261213T164809693051Z/run.json) | 38.83 | 27.23 | 39.14 / 69.97 / 91.06 | 446 / 467 | 2,340 | 18.7% |
| [Earlier pose reuse](../reports/checks/20261213T165259842313Z/run.json) | 47.78 | 36.49 | 30.12 / 34.69 / 44.42 | 492 / 574 | 2,535 | 7.6% |
| [Combined](../reports/checks/20261213T165526544321Z/run.json) | 48.62 | 36.00 | 30.56 / 35.64 / 50.72 | 447 / 584 | 2,520 | 11.3% |
| [Combined repeat](../reports/checks/20261213T165706837997Z/run.json) | 47.20 | 27.72 | 34.80 / 48.88 / 62.86 | 404 / 567 | 2,445 | 10.6% |
| [Restored trial control](../reports/checks/20261213T165938360822Z/run.json) | 38.11 | 31.55 | 35.20 / 47.28 / 52.03 | 458 / 458 | 2,355 | 10.9% |
| [Second restored trial control](../reports/checks/20261213T170029169255Z/run.json) | 40.13 | 33.62 | 32.89 / 38.30 / 52.39 | 480 / 482 | 2,535 | 7.1% |

The timeline comparisons are diagnostic. The [animated replay with 12-tick pose holds](../reports/checks/20261213T164208804739Z/console.log),
[deferred contact replay](../reports/checks/20261213T164630761816Z/console.log),
[stair replay](../reports/checks/20261213T164643314227Z/console.log)
and [earlier reuse replay](../reports/checks/20261213T165156113702Z/console.log)
all matched the original hashes. The combined version also passed
[33 lifecycle checks](../reports/checks/20261213T170433668928Z/console.log).

With the same combined changes, the following separate runs disabled
the timeline, GPU clock sampler and phase profiling. They use the full
12-second sample including the approach. None met the frame gates.

| Combined island trial | Average FPS | Slowest 60 FPS | p95 / p99 / worst ms | Frames below 58 | Physics Hz |
| --- | ---: | ---: | ---: | ---: | ---: |
| [60 FPS cap](../reports/checks/20261213T170204160895Z/console.log) | 49.12 | 37.54 | 29.76 / 34.45 / 45.43 | 445 / 590 | 60.02 |
| [Uncapped](../reports/checks/20261213T170253980512Z/console.log) | 43.18 | 36.84 | 31.89 / 35.12 / 55.74 | 502 / 519 | 59.99 |
| [Capped repeat](../reports/checks/20261213T170343960691Z/console.log) | 50.61 | 38.08 | 28.98 / 32.78 / 37.93 | 424 / 608 | 60.01 |

Counting draws completed in successive four-second intervals gives
40.25, 54.00 and 53.00 FPS for the first capped sample and 42.25,
53.50 and 56.00 for the second. The first four seconds were slower
in both. No portion of the sample is excluded from the table. The
uncapped run ended at 39.75 FPS in its last four seconds. No clock
matching is possible for these three runs.

The runtime trials remain outside the game. Local verified archive
`3c8e417c` preserves the delayed-contact trial. The combined version is
`d584f0e35031718a493ca4fcd2c4e15e6f21bc40d7886f7261d018aa6e54017a`
under `reports/zombie_pressure_trials`, based on `1a18c5e5`. The latter
archive contains the extra replay checks and switches used for the last
runs. Neither archive includes a binary or a save. Process RAM peaked
at 4.35–4.37 GiB in the three runs without timeline capture, with
dedicated GPU memory at 1.65 GiB. Clock differences, memory warnings
and inconsistent slowest windows block submission even before the
full travel, multiplayer and visual comparisons.

Separate moving and blocked periods on the next attempt. Capture the
work done on approaching actors, including animation, support queries,
physical slides and skinning. Preserve all movement checks, attack
transitions and changing-world coverage. Never use a held pose to freeze
a body, skip contact testing or reduce the awake population.

#### Compression replay

The [headless fixture](../tests/zombie_pressure.gd) runs fifty actors
in ten columns with five actors each. They push against a wall, hold
their gait according to actual travel, change clips and separate.
The first 320 ticks hash motion, ordered contacts, bone transforms and
shape weights. Over the next 90 ticks, half the targets move out of
reach. Each target has its own damage counter. The digest includes the
per-tick contact counts, misses and damage. Use the same engine and
platform to check exact hashes.

```powershell
python tools/run_godot_check.py zombie_pressure --headless --require 'CROWD_STEPS checks=' --timeout 120 -- --lab-exclusive-runtime --lab-runtime-watch --crowd-steps --crowd-compression --expect-step-trace=ad172d49a24b201043d420b270f3a360fc1dc14c3828e5d21e8ee0f60576ab5d
```

The [12-tick trial](../reports/checks/20261213T165133713571Z/console.log)
and [earlier reuse](../reports/checks/20261213T165144934784Z/console.log)
matched the [reference motion and poses](../reports/checks/20261213T165113669560Z/console.log)
after skipping 6,025 and 7,040 animation evaluations respectively.
The [combined replay](../reports/checks/20261213T165804657083Z/console.log)
and [control](../reports/checks/20261213T165817820872Z/console.log)
matched at 5,640 peer contacts and 3,210 wall contacts. Each had
25 hits, 25 misses and 255 total damage with identical timing.
These use scripted input and static or evading recipients. They
leave live route choices, attack selection, damage reactions,
dynamic edits and multiplayer unverified.

The [first replay](../reports/checks/20261213T165009927272Z/run.json)
was stopped after a typed actor lookup rejected the static wall.
Only character bodies are now looked up in the actor array.
An [incorrect option](../reports/checks/20261213T165358888262Z/run.json)
omitted the intended digest check and a [malformed digest](../reports/checks/20261213T165410455625Z/console.log)
failed before simulation. Corrected [compression](../reports/checks/20261213T165421922768Z/console.log),
[animated stairs](../reports/checks/20261213T165433057532Z/console.log)
and [pursuit](../reports/checks/20261213T165445565344Z/console.log) checks passed.

After restoring the original native library byte for byte, the
[final replay](../reports/checks/20261213T170538842302Z/console.log) and
[repeat](../reports/checks/20261213T170551612183Z/console.log)
matched the combined digest above. Across all fifty actors the
minimum counts were 65 ticks held and 70 ticks moving after release.
No runtime trial or default population change was committed.

### Return criteria for active crowds

Extend the movement replay to doors, edits, water and dense crowd contact.
Compare shared support work against independent queries in these cases.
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

## Feature work

Implement the requested behavior and handle its performance checks as part
of the same task. Use the [comparison procedure](#comparing-system-cost)
on the paths the feature affects. Separate two questions.

- **What happens to existing work?** Replay the same actions before and
  after the change, including idle or disabled behavior where applicable.
  Check for regressions in equivalent work and downstream consumers.
- **What does the new behavior cost?** Exercise it on the same fixture,
  verify the intended result, and measure the incremental work against
  applicable budgets. For example, open, close and reopen a new panel.
  Verify that one action produces one update, closed panels stop processing
  and late results cannot overwrite the current view.

Only an optimization needs to demonstrate a speedup. Fix regressions in
scope and repeat the affected checks. Keep unrelated baseline failures
visible without turning them into a prerequisite for implementing a feature.
If an affected comparison remains inconclusive, [preserve the implementation](#preserving-incremental-progress)
and record the next check in the existing issue. The
[delivery criteria](#delivery-order-and-return-criteria) still apply.

## Comparing system cost

Start with the changed operation and the work it causes downstream.
FPS describes whole-game throughput. Converting that number to milliseconds
still cannot tell us how much time a particular system used.

1. **Fix the inputs.** Record the seed, generator and asset versions, initial
   state, ordered requests or simulation ticks, build hashes, quality and
   cache state. Vary only the implementation under test. Keep cold and warm
   runs separate. Start with two baseline runs to estimate normal variation,
   then alternate baseline and candidate under comparable clocks and load.
   Repeat if the difference is unclear.
2. **Verify the work.** Compare completed requests, coverage and output by
   stable ID or coordinate. Specify intended differences before testing.
   Check for missing, deferred or duplicated work and account for queues
   through completion. Keep the original inputs and a reproduction command.
3. **Measure cost directly.** Report total work for the fixed workload and
   cost per unit, such as microseconds per chunk. Include operation counts,
   CPU time, elapsed time, allocations, bytes and peak memory. Where relevant,
   measure GPU time for the matching pass and report synchronization waits
   separately. Compare individual pairs and variability. Keep timing probes
   out of normal play.
4. **Follow changed outputs into gameplay.** Replay the same actions at
   the same simulation ticks. Match positions, visible content and completed
   work before interpreting timings. Measure affected loading, streaming,
   collision and rendering work. Check full-quality frame intervals for
   stalls separately. Keep every interval, including misses. Report FPS only
   as context, never as the criterion for a subsystem improvement or regression.

For example, run both terrain planners on the same site, rotation and prefab.
Compare planning and baking time, command counts, and density and material
bytes by page. Outside the intended correction, verify unchanged output.
For changed pages and their neighbours, compare mesh and collision counts,
build time, memory and streaming work while crossing the corrected surface.
Verify that gameplay invokes the planner zero times. Two runs loading the
same precomputed terrain can measure noise but cannot validate the fix.

An optimization needs a repeatable reduction beyond baseline variation.
A correctness fix needs a failing case that passes with the fix and evidence
of no cost regression. State what increase the measurements could detect.
If noise could hide a material regression, improve the comparison before
deciding. A missed whole-game target alone cannot identify the cause.

## Preserving incremental progress

Record a gain at the level where it was measured. For example, spending
less GPU time on shadows in a fixed view is useful progress. Whether the
same code improves frame times during travel is a separate question.

1. Keep the useful implementation locally runnable and uncommitted behind
   an explicit test option. Keep normal play on the verified baseline.
   Record the command, comparison, limitations and evidence in the existing
   issue so the next run can use the same implementation.
2. Before replacing a useful variant, preserve a way to run it. If two
   variants cannot coexist, retain a verified, recoverable local patch
   against its source revision under the [storage rules](DEVELOPMENT_RETENTION.md).
3. Use the existing result to choose the next test. If setup causes a hitch,
   keep the faster rendering path and measure preparation separately. If
   GPU clocks fall outside the comparison tolerance, record the timing
   comparison as inconclusive. Work on
   independent checks while waiting for comparable conditions. Avoid
   repeating a test unless it can resolve a specific uncertainty.
4. Once an incremental improvement passes the relevant checks below, commit
   it in a focused change even if the overall 61 FPS goal remains open.
   Keep visual quality and gameplay requirements intact.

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

Apply the [system cost comparison](#comparing-system-cost) first. For
frame-time changes, also require three alternating full-quality pairs on
each route at comparable clocks. Report p95, p99, worst interval and the
largest rolling mean over 60 frames in milliseconds, late counts and full
coverage. Check memory, interaction and moving visual parity. A regression
or inconclusive comparison on an affected path blocks enabling the change
in normal play, committing it or submitting it. This includes opt-in
implementations.
Retain measurements and [preserve useful implementations](#preserving-incremental-progress)
when a trial fails these checks. Keep absolute frame gates,
human review and checks on additional hardware open until verified.
Keep streamed occlusion off and prepare the entire generated sign catalog.
