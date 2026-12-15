# FPS / overview rendering and modular runtime

Status: **partial implementation; the requested whole-project overhaul is open**.
2026-10-30. Preserve authored/save data; improve representation, not world rules.

## Preventing frame time regressions

> **Do not force streamed occlusion back on in gameplay.** Leave
> `rendering/occlusion_culling/use_occlusion_culling` disabled, including
> platform overrides and graphics presets. World startup must never set
> `Viewport.use_occlusion_culling` to true. Preserve frustum culling, LODs,
> shadows, collision readiness and full draw distance.

* **Repeated stalls during travel.** A single terrain or building occluder
  change can rebuild the entire scenario index. Nine workers competed with
  gameplay on the test laptop. Across three pairs, game CPU share fell
  from 46.7% to 10.1% and the share of late frames from 34.0% to 8.5%
  with the forced setting removed. The frozen turn was faster with
  occlusion on. Relying on that view alone would select the wrong default.
  [Moving controls and limitations](#streaming-occlusion-and-frame-time).
* **Single-frame stalls on region entry.** Keep first-use mesh construction
  out of model publication. Prepare the saved town names up to the generated
  catalog size during restore. Using the six live labels as a cache limit
  left the seventh title to take 24.911 ms during gameplay.
  [Regression and timing evidence](#apartment-street-and-town-sign-paging).

From `TerraForest/tools`, run `py -3 -B -m unittest test_walking_performance`
to catch enabled project defaults and platform overrides without a GPU.
Before accepting rendering or streaming changes, run the ordinary
[saved-pose](#verification-and-remaining-work) and
[apartment](#apartment-street-and-town-sign-paging) sprint tests. Both
must keep occlusion off throughout movement and publish zero terrain and
building occluders. Only `--occlusion-cost-control` and
`--occlusion-publication-control` may opt in during movement.
Keep frozen comparisons outside the measured route. Run
`tests/town_signs.gd` for full-catalog preparation and seventh-title reuse.
Keep any replacement technique experimental until full-quality moving
tests on both routes show stable frame times with unchanged coverage.

The [saved-route regression check](../reports/checks/20261212T173907979533Z/run.json)
kept occlusion off for all 2,193 frames with zero terrain or building
publications. The FPS gate still failed. The [first run](../reports/checks/20261212T173708503318Z/run.json)
was invalid because gameplay sources changed during capture.

## Active frame budget and distance

**Open · 2026-12-14.** Keep the current Godot renderer as the reference.
Design for [100 FPS uncapped and stable 61 FPS](RUNTIME_FRAME_PLAN.md).
Measure the 10 ms current-content budget separately from the absolute
16.3934 ms deadline on every frame. Follow the
[walking lab contract](../issues/runtime-performance/WALKING_LAB.md#acceptance-contract)
for the stricter uncapped capacity check of 13.1148 ms with 20% headroom,
retaining every frame. Report worst interval, p95, p99, counts over
16.3934 and 16.6667 ms, and any missing samples. Test capped pacing and
desktop presentation separately. An inactive 15 FPS window is an optional
preference, off by default. Keep the simulation and transport running.
Report join time separately from the active frame budget.

### Ground cover filtering and locality

**13 December 2026.** The default path now combines the four masks in
native code and filters packed placements without repeatedly splicing
arrays. It retains all 16 layers, ordered IDs, twelve raw float components
per instance, the large-rock scale test, nine probes per footprint and
the taller plant test. No change to the terrain reply budget. The separate
trial `--local-cover-updates` on `tools/run_walking_lab.py` keeps a pending
scatter or support job across disjoint edits and submits only changed
species to their persistent batches. The trial stays off in normal play.

All six 30-second Wild Forest runs used sprint and jump, uncapped at
1080p. Use `--source Wild_Forest --start saved --sprint-jump` and
`--source Wild_Forest --start flats --building-front --sprint-jump`.
All intervals were retained, with zero invalid play frames, no occlusion
policy mismatch, no terrain occluder uploads and no block index. Each
run raised a RAM warning. Columns give mean and slowest 60-frame FPS,
milliseconds, then counts above 1000/61, 1000/60 and 800/61 ms.

| Route and version | Frames | Mean / slowest 60 | p95 / p99 / max | Late / 60 / headroom |
|---|---:|---:|---:|---:|
| [Saved baseline](../reports/checks/20261213T064151502680Z/run.json) | 3,130 | 104.20 / 88.18 | 12.799 / 15.730 / 19.899 | 22 / 21 / 135 |
| [Apartments baseline](../reports/checks/20261213T064331967939Z/run.json) | 3,380 | 112.53 / 74.39 | 13.193 / 16.397 / 25.011 | 34 / 28 / 177 |
| [Saved with locality](../reports/checks/20261213T064728282454Z/run.json) | 3,124 | 103.99 / 86.34 | 12.675 / 15.791 / 37.103 | 28 / 28 / 116 |
| [Apartments with locality](../reports/checks/20261213T064851573489Z/run.json) | 3,505 | 116.74 / 98.72 | 12.633 / 15.371 / 25.624 | 19 / 17 / 137 |
| [Saved final default](../reports/checks/20261213T065108482316Z/run.json) | 3,127 | 104.09 / 84.35 | 12.538 / 16.410 / 22.347 | 32 / 28 / 118 |
| [Apartments final default](../reports/checks/20261213T065232243776Z/run.json) | 3,498 | 116.42 / 94.89 | 12.909 / 15.721 / 22.381 | 22 / 18 / 160 |

These are individual runs, with no matched-clock gain established.
The trial ran before adding the switch. Its worst saved interval spent
33.696 ms drawing. The final default had ten more saved-route 61 FPS
misses than baseline and twelve fewer on the street. Neither satisfies
the capacity or headroom target. Recheck both with matched clocks before
attributing the variations to filtering. Local scheduling needs repeatable
improvement and paired moving coverage, shadow and interaction review.

[Two checks reproduced cancellation](../reports/checks/20261213T064500037183Z/run.json)
on disjoint edits. [178 checks](../reports/checks/20261213T065058431634Z/run.json)
then covered the disabled default, explicit trial, 8 m margin, support
invalidation, submission of only two changed species, exact ordered records,
reverse replies, edits, picking and retirement. [Town signs](../reports/checks/20261213T065515451005Z/run.json)
passed all 28. The [first filter fixture](../reports/checks/20261213T064616207913Z/run.json)
mutated the reference IDs and overran the normal log forecast. Its
failed evidence is preserved. The corrected test duplicates those IDs
and stops before timing on a mismatch. For 128 synthetic 256-instance
filters [one check](../reports/checks/20261213T064708469139Z/run.json)
measured 19,668 to 459 µs and [another](../reports/checks/20261213T065511051599Z/run.json)
17,536 to 498 µs. This includes copying the reference IDs and only
qualifies the operation. Both native configurations built. Full scene
pixel parity and hardware qualification remain open.

### Evidence before implementation

Start with a short, reversible [comparison of system cost](FRAME_HEADROOM.md#comparing-system-cost).
Replay identical inputs. Match visible content and count submissions,
primitives, uploads and rebuilds. Measure CPU preparation and submission
time, GPU pass time, waits and memory. Hiding content can help locate a
cost. Only a quality-preserving test can support a gain claim.

Then run the [paired movement checks](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
at full quality and distance with comparable clocks. Include every frame.
Check stalls and deadline misses independently of the measured system cost.
FPS is supporting context. The whole-game frame budgets remain in force.

### Streaming occlusion and frame time

**12 December 2026 · Open.** The current uncapped goal is 90–120 FPS
with every frame at or below 1000/61 ms. The 20% headroom check stays in
place. The normal 60 FPS cap and VSync preferences are unchanged.

The world used to force occlusion on for every graphical viewport. Each
published or retired terrain or block occluder can make Godot rebuild the
scenario-wide acceleration structure. A one-upload limit per frame bounds
our submission work but leaves that asynchronous rebuild unbounded.
[Godot's 4.7 occlusion implementation](https://github.com/godotengine/godot/blob/4.7/modules/raycast/raycast_occlusion_cull.cpp#L365-L445)
creates a new scene from the enabled instances and commits it on another
thread. [The same module](https://github.com/godotengine/godot/blob/4.7/modules/raycast/raycast_occlusion_cull.cpp#L602-L610)
requests ten Embree threads on this twelve-logical-processor machine.

The world now respects the existing viewport setting. Ordinary play avoids
both dynamic occluder publishers. An opted-in host still gets both exact
mesh paths. No change to draw distance, LOD, shadow maps, MSAA, collision
eligibility, streaming radii, AI, physics ticks or pacing. The tradeoff
is extra draws for surfaces behind opaque geometry. Check GPU-limited and
indoor routes separately before generalizing.

#### What occupied the CPU

* [Fixed-work diagnostic](../reports/checks/20261212T161338082011Z/run.json).
  On single-step frames where the faster of two identical timing probes
  took up to 10 µs, the mean frame took 13.24 ms. Above 15 µs it took
  19.89 ms. The groups averaged 3,695 and 3,699 draws and 5.61 and
  5.38 ms of delayed GPU time. A [child-only processor hint](../reports/checks/20261212T161515923084Z/run.json)
  still missed 808 frames and was discarded.
* [Thread sampling](../reports/checks/20261212T161919643722Z/run.json).
  Nine threads created together around 31.6 s accounted for most of the
  bursts. Their cycle deltas tracked longer frames. The main thread
  remained busy. A long draw interval alone cannot establish a GPU wait.
  In the [viewport-off control](../reports/checks/20261212T162112260616Z/run.json)
  the nine threads disappeared. Mean draws rose from 3,702 to 4,280
  and delayed GPU time rose from 5.52 to 6.18 ms. Over-budget frames fell
  from 605 to 144. GPU clocks differed. The attribution is based on timing,
  worker count and the control, without symbolized stacks.
* [Blocks alone](../reports/checks/20261212T162250142084Z/run.json) still
  had bursts and 301 misses. [Low](../reports/checks/20261212T162422610603Z/run.json)
  and [medium](../reports/checks/20261212T162729373950Z/run.json) BVH build
  settings missed 312 and 420 frames. Both experiments were removed.
  These instrumented runs are diagnostic. Their clock ranges fail the
  comparison gate. No system power policy or thread limit changed.

#### Uncapped capacity

Three alternating pairs on the same read-only Wild Forest save at 1920 × 1080.
Each run includes all three sprint-and-jump passes, about 309 m, with zero
invalid play frames. The prototype only changed world startup. Cleanup
removed two unused fields and the now-unnecessary viewport restore.
The lightweight runs omit clock sampling. They share the same lab key but
lack matched GPU clocks, so a formal matched-speed claim remains open.
CPU is game process time divided by available logical CPU time over
complete route intervals from the existing resource monitor.

| Run in order | Frames | Mean FPS | Slowest 60 FPS | p95 / p99 / max ms | Over 16.39 / 16.67 ms | CPU |
|---|---:|---:|---:|---:|---:|---:|
| [Host 1](../reports/checks/20261212T162905329672Z/run.json) | 2,515 | 83.71 | 58.07 | 16.685 / 21.300 / 30.759 | 139 / 127 | 10.2% |
| [Forced 1](../reports/checks/20261212T163043185626Z/run.json) | 2,041 | 67.89 | 47.44 | 25.289 / 30.521 / 43.211 | 650 / 622 | 45.8% |
| [Host 2](../reports/checks/20261212T163223662154Z/run.json) | 2,173 | 72.37 | 61.20 | 20.265 / 24.129 / 37.462 | 409 / 360 | 10.0% |
| [Forced 2](../reports/checks/20261212T163429292241Z/run.json) | 2,043 | 67.99 | 50.03 | 24.496 / 30.101 / 37.188 | 642 / 606 | 46.9% |
| [Host 3](../reports/checks/20261212T163701239956Z/run.json) | 2,645 | 88.02 | 71.40 | 15.512 / 19.446 / 38.611 | 76 / 67 | 10.0% |
| [Forced 3](../reports/checks/20261212T163836593386Z/run.json) | 1,859 | 61.79 | 39.19 | 29.243 / 35.849 / 49.102 | 727 / 705 | 47.3% |

Pooling by elapsed time, the old runs averaged 65.89 FPS with 2,019 of
5,943 intervals over budget. The host-policy runs averaged 81.37 FPS
with 624 of 7,333 over budget. Only 2,178 frames met 90 FPS and 952 met
120 FPS. All runs had RAM warnings. Every pair improved the slowest 60
by at least 10 FPS and reduced p95 and p99. The second pair had a
slightly worse single worst frame. Neither throughput nor stability passes.

#### Verification and remaining work

The [updated diagnostic](../reports/checks/20261212T164216988821Z/run.json)
logged zero terrain uploads, no block index and 10.1% game CPU. Mean
84.75 FPS, slowest 60 at 62.55 FPS. p95 / p99 / max were 16.161 /
19.335 / 30.026 ms. 105 / 93 of 2,546 frames exceeded 16.39 / 16.67 ms.
Only three intervals ran multiple physics steps. The 105 late frames
averaged 4.66 ms before process, 4.02 ms in process callbacks and 9.70 ms
drawing. The delayed GPU reading averaged 5.50 ms and overlaps these
intervals. In 24 worst frames the zombie update averaged 1.79 ms,
surface delivery 0.75 ms and terrain staging 0.57 ms. This identifies
several overlapping costs. Only 18 late frames included at least 1 ms
of staging. Thinning collision geometry has no support from this result.

Use `py -3 -B tools/performance_lab.py --source Wild_Forest --mode capacity`
for the uncapped gate and `--mode frames` for attribution. New reports show
complete-interval process CPU utilization and exact 61, 90 and 120 FPS
budget counts. The optional
`tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --sprint-jump --occlusion-cost-control`
requests dynamic occluders before loading. After movement it alternates
viewport occlusion in two frozen scenes. Only these post-route windows
compare images. Keep the dynamic reference and ordinary capacity runs
separate. No images are saved by this check.

The [first comparison](../reports/checks/20261212T164014677084Z/run.json)
had a maximum departure difference of one intensity step in one channel
of one pixel. The turn and both original repeats were identical. Disabling
occlusion increased draw calls by 187 at departure and 966 at the turn.

The [repeat](../reports/checks/20261212T164357998378Z/run.json) matched
both poses exactly, with the same draw deltas. The repeat turn averaged
6.32 ms with occlusion versus 7.05 ms without it when entirely frozen.
This explains why stationary tests alone did not expose the moving cost.
The comparisons check two poses only. Player review, moving image checks
and broader hardware coverage remain open.

The smaller terrain reply budget was **rejected**. A temporary probe
sampled requested ground-cover owners without resident data every eighth
frame. The [1,000 µs control](../reports/checks/20261212T164559187321Z/run.json)
and [350 µs trial](../reports/checks/20261212T164744206622Z/run.json)
both ended at 544 active terrain collision cells and 492 of 492 tiles.
The trial reduced late frames with at least 1 ms of surface delivery
from 59 to 18. Total misses were 174 of 2,472 vs 98 of 2,539.
But absent owner observations rose from 58 across 309 samples to
148 across 318. None were within two cells of the player. The maximum
reply backlog rose from five to seven and cumulative surface delivery
rose from 291 to 343 ms. This can defer coverage while moving. GPU clock
ranges also missed the comparison gate. The original delivery budget
and behavior remain intact.

#### Final source checks

[Ordinary 60 FPS and VSync](../reports/checks/20261212T164921044306Z/run.json)
averaged 60.05 FPS, with the slowest 60 at 58.93. p95 / p99 / max
were 19.167 / 20.930 / 31.506 ms. 1,094 / 883 of 1,806 intervals
exceeded 16.39 / 16.67 ms and one exceeded 25 ms. A 60 FPS cap
intentionally targets 16.67 ms. Use uncapped captures to test 61 FPS
capacity. All timings here are engine post-draw intervals on the
isolated desktop. They do not measure display scanout.

[Final uncapped](../reports/checks/20261212T165055054264Z/run.json)
averaged 87.03 FPS. Slowest 60 at 63.32 FPS. p95 / p99 / max
were 15.771 / 18.987 / 29.967 ms. 90 / 73 of 2,614 frames exceeded
16.39 / 16.67 ms and 556 missed the headroom gate. 899 met the
90 FPS budget and 471 met 120 FPS. Both final checks had zero invalid
play intervals, zero terrain occluder uploads, no block index, no
source changes during capture and a RAM warning. The combined SHA-256
inventory of 4,276 Wild Forest files including sidecars and backup data
matched before and after the read-only runs.

The performance, walking, runtime and retention suites and the API
reference tests passed 49 checks. The first combined run exposed a
stale test that expected only one prelaunch script and touched the real
startup index. The test now uses its own temporary index and verifies both
preparation scripts. The original checkout index was restored. Generated
API reference preparation and verification passed.

**Return criteria.** Keep the moving test, both frozen controls and
normal capped gameplay separate. The remaining time concentrates where
CPU submission and publication coincide. Measure the render submission
cost of hidden model pages under the host policy and amortize actual
surface placement work before changing delivery deadlines. Retest both
indoor and outdoor movement with comparable clocks and the same visible
content. Require 90–120 FPS uncapped, zero intervals above 1000/61 ms,
the separate 20% headroom check, unchanged coverage and full-quality
movement comparisons. Player approval and physical display timing remain
separate. No captures were trimmed or used to change the pass thresholds.

### Apartment street and town sign paging

**12 December 2026 · Late title preparation fixed for the generated catalog.**
The six simultaneous label slots limited preparation at snapshot restore.
The seventh distinct title could still generate a TextMesh synchronously
inside a model paging tick. A sign entering one region need not be visible
at the time. Reuse prepared meshes for all saved titles up to the 16
generated names. Memory and startup work can increase by up to ten
additional meshes at restore. The same geometry, material, text sizing,
visibility and native collision code run. The server still skips lettering.
This assumes the generated name set. Extra arbitrary titles beyond that
set can still fall back to on-demand construction.

[Two of 28 checks initially failed](../reports/checks/20261212T170138527116Z/console.log)
on the full catalog and seventh-title reuse. [All 28 passed](../reports/checks/20261212T170203926003Z/console.log)
with the fix. The isolated test used a 128 KiB log forecast, temporary
metadata and no world creation. Measure the additional startup work on a
cold join separately.

Run `py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --sprint-jump --seconds 30 --pacing uncapped --diagnostic`.
The camera faces the buildings while the player runs and jumps.
These 1080p diagnostics include all intervals and cost attribution.
They qualify neither physical display timing nor the lightweight gate.
The two earlier apartment passes each averaged about 2,479 draws, versus
4,281 in the saved-pose diagnostic. This helps explain why visible
building density alone predicts frame time poorly.

| Run | Mean / slowest 60 FPS | p95 / p99 / max ms | Over 16.39 / 16.67 ms | Frames | Peak scheduler tick involving signs |
|---|---:|---:|---:|---:|---:|
| [Six titles](../reports/checks/20261212T165447558954Z/run.json) | 118.21 / 99.70 | 12.507 / 14.771 / 30.774 | 14 / 10 | 3,550 | 17.753 ms |
| [Repeat](../reports/checks/20261212T165736788666Z/run.json) | 113.93 / 88.56 | 13.088 / 15.656 / 32.236 | 21 / 17 | 3,422 | 18.679 ms |
| [Timing probe](../reports/checks/20261212T165933850660Z/run.json) | 108.65 / 89.55 | 13.664 / 16.774 / 38.329 | 40 / 34 | 3,262 | 26.373 ms |
| [Full catalog](../reports/checks/20261212T170221904172Z/run.json) | 113.45 / 93.10 | 13.053 / 15.563 / 20.164 | 21 / 17 | 3,406 | 0.204 ms |

The first two worst intervals coincided with the sign transfer.
In the [temporary probe](../reports/checks/20261212T165933850660Z/console.log),
frame 2,627 increased the cache from six to seven. Lettering alone took
24.911 ms, while node setup took 17 µs. The probe was removed.
The scheduler measurement includes the entire tick. None of these walks
establishes a matched-clock gain for the full scene. The remaining
frame spikes, wider hardware coverage and cold loading stay open under
[the frame budget](#streaming-occlusion-and-frame-time).

After the fix the peak tick involving the sign ran on frame 2,541.
That frame took 11.695 ms. The longest remaining interval had no sign
change. The final street run met the mean throughput target but missed
the strict 61 FPS and headroom gates. All captures had RAM warnings.
The [saved-pose repeat with both fixes](../reports/checks/20261212T170438425433Z/run.json)
averaged 86.53 FPS with 69.52 FPS in the slowest 60. p95 / p99 / max
were 15.922 / 18.897 / 31.487 ms. Of 2,599 intervals, 100 / 89 exceeded
16.39 / 16.67 ms and 586 missed the headroom gate. The repeat retained
all frames, had zero invalid play intervals and recorded the same RAM
warning. All 4,276 protected Wild Forest files matched after both fixes.

### Terrain reuse and character entry

**12 December 2026 · Terrain and character setup work reduced. Stable 61 FPS remains open.** Wild Forest averaged 58.53 FPS with the 60 FPS cap. Uncapped, 570 of 2,123 frames exceeded 16.39 ms. No matched FPS gain.

Wild Forest, saved spot near X 864, Z 890. Three sprints out and back with
jumps at 1920 × 1080 on the isolated desktop. Each row retains all intervals,
including the first. Frame times use post-draw intervals. Light runs omit GPU
sampling and detailed callbacks. The original-demand control used the service
path to give all eight local actors the previous refinement policy. Temporary
installation counters were present for that control and Reuse, then removed.

| Saved route | Frames | Mean FPS | Slowest 60 FPS | p95 / p99 / max in ms | Over 16.39 / 16.67 ms |
|---|---:|---:|---:|---:|---:|
| [No retention](../reports/checks/20261212T153806020976Z/run.json) | 1,573 | 52.35 | 41.31 | 30.86 / 36.47 / 44.48 | 978 / 953 |
| [Original demand](../reports/checks/20261212T154241209933Z/run.json) | 1,831 | 60.95 | 45.27 | 27.65 / 33.94 / 42.74 | 794 / 764 |
| [Reuse](../reports/checks/20261212T154616430088Z/run.json) | 1,961 | 65.23 | 44.39 | 25.31 / 30.54 / 45.54 | 694 / 659 |
| [Reuse, light](../reports/checks/20261212T154901705474Z/run.json) | 1,816 | 60.39 | 43.39 | 27.57 / 33.84 / 43.76 | 818 / 781 |
| [Character cache](../reports/checks/20261212T155307176667Z/run.json) | 1,894 | 62.92 | 35.50 | 26.92 / 33.59 / 52.78 | 731 / 697 |
| [Sliced preparation](../reports/checks/20261212T155632686260Z/run.json) | 2,194 | 73.03 | 48.54 | 21.59 / 26.60 / 41.68 | 525 / 481 |
| [Gameplay, light](../reports/checks/20261212T155834868406Z/run.json) | 1,760 | 58.53 | 46.89 | 22.76 / 26.95 / 40.09 | 1019 / 903 |
| [Uncapped, light](../reports/checks/20261212T160026058176Z/run.json) | 2,123 | 70.65 | 47.50 | 23.91 / 29.00 / 41.59 | 570 / 525 |

The [previous capped replay](../reports/checks/20261212T152012698851Z/run.json)
averaged 59.01 FPS, with 52.00 in its slowest 60 frames. The new normal
replay averaged 58.53 FPS with 46.89 in its slowest window. Intervals above
20 ms increased from 217 to 242. Keep this regression signal open. These
are single runs without clock samples. The active gameplay cap remains 60
with VSync. The [previous light uncapped run](../reports/checks/20261212T151725779771Z/run.json)
averaged 72.48 FPS and 55.85 in its slowest window. The new one averaged
70.65 and 47.50 respectively. Its 570 late frames include 270 above 20 ms.
The terrain and character changes remain under evaluation.

#### Terrain demand

[Baseline checks](../reports/coop_gameplay/s06_aoifocus_before/20261212T153516Z/run.json) passed. The first
[build](../reports/coop_gameplay/s06_terrain_actor_build/20261212T153645Z/run.json) and [checks](../reports/coop_gameplay/s06_aoifocus_after/20261212T153729Z/run.json)
reduced requested tiles to 456 but still built 632 including startup. Under
cache pressure, dropping split tiles makes returning expensive. The revised
[build](../reports/coop_gameplay/s06_terrain_actor_build/20261212T154500Z/run.json) lets local actors use full 32 m tiles at
one-metre sampling. It keeps published 16 m children within the existing
hysteresis. Player, travel, camera, interaction, edge and service demand keep
their existing refinement. Clipped tiles retain the old handling. No change
to the cache budget, renderer, draw distance, LOD sampling or shadows.

| Counter | Original demand | Reuse |
|---|---:|---:|
| Tiles built between movement boundaries | 359 | 212 |
| Tile evictions / repeat builds since launch | 47 / 22 | 0 / 0 |
| Terrain staging / collision attach, ms | 380.98 / 209.58 | 274.36 / 139.76 |
| Late frames with at least 1 ms staging | 115 | 64 |
| End tiles / active collision cells | 600 / 544 | 492 / 544 |
| Accounted terrain cache at end, MiB | 277.46 | 272.87 |

Both runs ended with eight interest points, no staged backlog and all requested
tiles present. Cache accounting remains above the 192 MiB target because the
requested set is protected. The two captures started from 288 and 280 tiles
and admitted 16 and 15 characters respectively. The [reuse tests](../reports/coop_gameplay/s06_aoifocus_reuse/20261212T154544Z/run.json)
and [geometry suite](../reports/coop_gameplay/s06_aoifocus_mesh/20261212T154828Z/run.json) cover player priority, seam
readiness, unavailable coarse parents, retention, release and service peers.
On an in-memory shoreline and after an edit crossing both quadrant boundaries,
the 32 m and four 16 m packets matched as oriented collision and render triangle
multisets, including normals, both UV channels and colors. This is limited
fixture evidence. Whole-scene pixel parity remains unverified.

#### Character entry

The mesh cache checks identity before validating offline arrays. Parts share
one set of material and texture checks per preparation pass. A hidden actor can
yield between parts and keeps the originals until publication. Cancellation
releases partial work. A material edit invalidates pending replacements.

The 12-character headless test recorded the first separately. For the other
eleven, the median surface time changed from [748 µs](../reports/coop_gameplay/s06_admission_before/20261212T155126Z/run.json)
to [321 µs with caching](../reports/coop_gameplay/s06_admission_after/20261212T155221Z/run.json) and
[385 µs with scheduling](../reports/coop_gameplay/s06_admission_sliced/20261212T155556Z/run.json). Median maximum preparation
slices were 1,221, 827 and 812 µs. Median preparation took five, five and six
frames respectively. The first actor's maximum slice was 3.708, 3.943 and
7.042 ms. The 750 µs allowance is cooperative and individual operations can
exceed it. No first-entry improvement is established.

On the 15 admissions in each of Reuse, Character cache and Sliced
preparation, median render work took 1.831, 1.001 and 1.074 ms. The median
of each actor's longest slice was 2.051, 1.139 and 1.329 ms. Slicing permits
yielding during a long preparation. It cost more than caching alone in these
runs. The final assignment of meshes and animation setup are still atomic.

#### Remaining frame cost

In the slowest 60 frames of Sliced preparation the mean was 20.60 ms.
The intervals before process, from process to draw and during draw were
5.72, 5.11 and 9.77 ms. The delayed GPU estimate of 5.60 ms overlaps these.
Terrain staging across that run fell to 249.30 ms and 57 late frames had
at least 1 ms staging. Optimizing staging alone cannot recover the whole
4.21 ms average shortfall in this stretch. The slowest detailed and light uncapped windows
both began 1.58 s into the run near X 879, Z 884. The normal window began
at 2.34 s near X 886, Z 881. In the 41.677 ms diagnostic frame at X 881,
Z 883 the two physics ticks preceded 19.817 ms in draw. Terrain staging
took 3.694 ms including 2.983 ms attaching a collision node. The following
frame ran three physics ticks. The delayed GPU estimate was 6.135 ms.
The last route third still missed 170 of 742 frames in the light uncapped
run. Entry alone does not explain the problem. Capture
CPU render submission, streaming replies and actor activation together in
this stretch and compare with steady movement after entry. Keep collision
coverage and the same scene throughout. The graphics clocks varied and
resource monitoring logged RAM warnings. No paired FPS gain is established.

[Script, API and binary checks](../reports/coop_gameplay/s06_presentation_closure/20261212T160202Z/run.json) passed for 1,918 scripts and 16 native signatures. The focused
tests passed 755 terrain, navigation and lifecycle checks, 242 rendered-mesh
data checks and 164 mesh bake comparisons. All 46 performance tool tests
passed. Protected file counts and hashes matched on the guarded runs
(11,740 entries). The capacity and pacing failures stand. Keep the
three matched pairs, pixel checks, impaired joining and two physical
computers open before sign-off.

### Terrain visibility and distant buildings

**12 December 2026 · Terrain visibility now rechecks installed surfaces after changes. Stable 61 FPS remains open.** Wild Forest averaged 59.01 FPS in normal play. Uncapped, 538 of 2,178 frames exceeded 16.39 ms. No quality, shadow or distance changes.

These runs use the newer Wild_Forest save near X 864, Z 890. The earlier apartment
measurements used a different player location. Both the scene and GPU clocks
vary substantially across the two sets. The saved position, sprint and jump
inputs, 1920 × 1080 viewport, camera range, building LOD and four shadow
cascades were retained for the following checks on the newer save.

| Movement | Frames | Mean FPS | Slowest 60 FPS | p95 / p99 / max in ms | Over 16.39 / 16.67 ms |
|---|---:|---:|---:|---:|---:|
| [Normal before](../reports/checks/20261212T143931143542Z/run.json) | 1,737 | 57.81 | 50.95 | 24.04 / 28.36 / 44.87 | 987 / 907 |
| [Uncapped before](../reports/checks/20261212T144059694086Z/run.json) | 2,006 | 66.75 | 46.19 | 24.32 / 29.68 / 42.31 | 670 / 624 |
| [Normal after](../reports/checks/20261212T152012698851Z/run.json) | 1,774 | 59.01 | 52.00 | 22.30 / 26.85 / 32.81 | 1010 / 900 |
| [Uncapped after](../reports/checks/20261212T151725779771Z/run.json) | 2,178 | 72.48 | 55.85 | 21.47 / 25.66 / 37.56 | 538 / 500 |

These are engine post-draw intervals on the isolated desktop. The light captures
do not record device clocks. No paired speedup is established. The last normal
run had 217 intervals longer than 20 ms. Every interval counts.

#### What the renderer submitted

The [repeated layer check](../reports/checks/20261212T144233838843Z/run.json) averaged
3,751 draw calls per moving frame. The first attempt failed the stationary
repeat by one channel step. The repeat matched both original images exactly.
Read the controls below as isolated experiments. Each receipt retains its probe
and data through the walking lab archive. No mask, distance threshold, extra
occlusion geometry or test switch from these experiments remains in gameplay.

* [Model pages](../reports/checks/20261212T145149440759Z/run.json). With the world frozen,
  masking model groups whose closest bounds were 96–256 m away removed
  618 and 305 draws in the two views. Masking the farther group removed
  934 and 1,081 draws. At the turn the latter changed a color channel by
  up to 17 steps, so a blanket cutoff loses visible detail.
* [Extra occlusion geometry](../reports/checks/20261212T145637218228Z/run.json). Combining
  terrain and block surfaces removed 470 and 187 draws at two frozen poses.
  Both views matched, but timing varied across repeated windows. The extra
  geometry exceeded the normal selection budget and was discarded.
* [Camera selection](../reports/checks/20261212T145950789105Z/run.json). Prioritizing terrain
  in view under the existing 96-node and 2 MiB limits removed 120 draws at
  the start and one at the turn. No repeatable performance gain was shown.
* [Deliberately incomplete scene](../reports/checks/20261212T150416453638Z/run.json).
  Hiding 1,833 model pages selected before movement reduced average draws to
  2,302. This still missed 61 FPS in 820 of 1,806 frames with 47.17 FPS
  in the slowest 60. Exclude this capture from playable comparisons. It kept
  simulation and collisions active and deliberately removed visual content.

#### Change retained for validation

The stream owns terrain publication, activation, retirement and mesh swaps.
The visibility accelerator now checks its installed owners after a publication
or new selection, then stops checking once they are current. A replacement
mesh still invalidates its occluder immediately. A pending review survives
multiple retirements, which remain limited to one release per frame. Standalone
callers without publication events retain automatic mutation checks. The
nearest-surface policy, exact triangles and one-upload limit are unchanged.

For 96 settled surfaces the [original](../reports/coop_gameplay/s06_occlusion_baseline/20261212T150920Z/planner.log)
median and p95 were 144 and 377 µs. The [final test](../reports/coop_gameplay/s06_occlusion_regression/20261212T151656Z/planner.log)
measured 7 and 13 µs. An intermediate retirement test incorrectly inferred
object release from net bytes. An upload can replace the freed allocation.
[That failure](../reports/coop_gameplay/s06_occlusion_lifecycle/20261212T151626Z/run.json)
is retained. The corrected test checks the five original objects frame by frame.

In the [alternating diagnostic](../reports/checks/20261212T151215119230Z/run.json) the entire
terrain occlusion stage averaged 248 µs with notifications and 281 µs with
continuous checks. The respective p95 values were 647 and 468 µs. The legs
handled different upload counts. A 7,817.499 ms interval remains in this
capture, with 46.875 ms of coarse main-thread CPU time. The reason for that
wait is unknown. This mixed diagnostic cannot qualify gameplay. Rendered
runs also logged RAM warnings. [Focused checks](../reports/coop_gameplay/s06_occlusion_regression/20261212T151656Z/run.json) confirmed unchanged
protected data. [All 721 terrain, navigation and actor checks passed. Also passed 46 Python tests, 1,918 script compilations, API generation and 16 native signatures.](../reports/coop_gameplay/s06_presentation_closure/20261212T152221Z/run.json)

#### What to measure next

Capture long waits alongside memory pressure, scheduling and renderer
synchronization. Separate selection, validation and upload costs when many
tiles change. For buildings, compare conservative visibility of individual
spatial groups with their existing full-detail and shadow submissions.
Require repeated moving gains and matching views before promotion. Preserve
61 FPS, impaired joining and the two-computer requirements.

### Movement and structure collision

**12 December 2026 · Structure readiness queries took 33% less time per call on the saved route. Stable 61 FPS remains open.** At the normal 60 FPS cap the run averaged 59.96 FPS, with 57.34 across its slowest 60 frames. Uncapped, 171 of 2,912 frames exceeded 16.39 ms. GPU clocks differed between tests.

The sealed catalog now publishes a read-only list of model owners.
Installing or removing a package publishes a replacement. Mutable addon
callers still get a private snapshot. The native provider checks the live
transform of every relevant owner on every lookup, including hits. Tree
entry and exit invalidate the captured membership. Block readiness remains
fresh. On a moving miss the provider prepares one box per coordinate frame.
If both live and unloaded index bounds are disjoint, it skips the detailed
search. Either kind of overlap still takes the exact collision path.
No actor, terrain, shadow, distance or simulation setting changed.

| Native test | Repeated µs | Moving µs | Reference repeated µs | Reference moving µs |
|---|---:|---:|---:|---:|
| [Original baseline](../reports/coop_gameplay/s06_player_hotpath_baseline/20261212T140537Z/run.json) | 5.98 | 9.29 | 11.68 | 9.15 |
| [Extended tests before](../reports/coop_gameplay/s06_player_hotpath_before/20261212T140846Z/run.json) | 6.40 | 10.11 | 10.12 | 11.62 |
| [Rebuilt pair](../reports/coop_gameplay/s06_player_hotpath_after/20261212T141344Z/run.json) | 3.21 | 3.81 | 9.34 | 10.42 |
| [Integration repeat](../reports/coop_gameplay/s06_player_hotpath_integration/20261212T141412Z/run.json) | 3.21 | 4.43 | 8.29 | 8.49 |

These are medians per query across four windows per implementation with
128 collections. The old implementation passed the original 55 checks
and failed only the new skip-count assertion. After the change, 62 passed,
then 69 including live package handoff on a sealed catalog. Both the old
and new provider reject unready, edited, detached and moved geometry.
[Native build record](../reports/coop_gameplay/s06_player_hotpath_build/20261212T141016Z/run.json).

| Saved route | Mode | Frames | Mean FPS | Slowest 60 | p95 / p99 / max ms | Over 16.39 ms | Over 16.67 ms | Over 13.11 ms |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| [20261212T134022535972Z](../reports/checks/20261212T134022535972Z) | layers | 1675 | 55.66 | 40.21 | 24.60 / 31.39 / 47.14 | 1034 | 930 | 1649 |
| [20261212T134356318906Z](../reports/checks/20261212T134356318906Z) | capacity | 1656 | 55.11 | 44.01 | 23.63 / 30.02 / 46.70 | 1210 | 1131 | 1592 |
| [20261212T141829027276Z](../reports/checks/20261212T141829027276Z) | layers | 2676 | 89.09 | 58.61 | 18.66 / 23.78 / 33.11 | 282 | 253 | 799 |
| [20261212T142110866445Z](../reports/checks/20261212T142110866445Z) | capacity | 2912 | 96.95 | 75.99 | 16.78 / 20.27 / 27.68 | 171 | 157 | 634 |
| [20261212T142343085935Z](../reports/checks/20261212T142343085935Z) | 60 + VSync | 1802 | 59.96 | 57.34 | 20.64 / 23.61 / 31.39 | 1023 | 885 | 1679 |

Wild_Forest, saved position, 1920 × 1080, physical sprint and jump,
uncapped. The first pair precedes the change. Every measured frame
counts. Diagnostic runs include the two frozen comparisons after movement.
The structure timer covers character queries during movement only. The
provider counter also includes other callers through post-route sampling. The
diagnostic layer timings do not qualify gameplay. Capacity uses minimal
probes with GPU sampling off.

The measured structure provider went from 1,023,774 µs over
48,081 character calls to 693,102 µs over 48,416 calls.
The average dropped from 21.29 to 14.32 µs per query. The provider
skipped 1,932,885 detailed searches while still checking
8,427,921 owner transforms. The repeated query and moving
microbenchmarks above isolate the provider more closely than a whole walk.

[First diagnostic replay](../reports/checks/20261212T141509318793Z/run.json) is excluded
from the table. The unmodified repeat differed by one intensity level at the
turn even though the restored image matched. No tolerance changed. On the
next run both controls and both restored images matched exactly, including
draw calls and primitive counts. RAM warnings remain recorded.

The laptop's sampled median GPU clock was 885 MHz
before and 2,415 MHz after. Delayed GPU time averaged
15.29 and 5.21 ms. No power settings were changed. Starting
terrain residency also differed. The FPS gap cannot be assigned to this
change. The final row uses the ordinary 60 FPS cap and VSync on the same
isolated desktop. Its 11 frames over 25 ms are separate from jitter
around the limiter. This is not a measurement of Steam startup or scanout.

In the valid uncapped diagnostic, 250 of 282 late frames ran one physics step.
For single-step frames within budget versus over budget, the process callbacks
averaged 2.16 versus 4.74 ms and draw intervals averaged 4.79 versus 7.04 ms.
GPU measurements averaged 5.25 versus 5.19 ms respectively. These intervals
can overlap. The longest interval included a 2.67 ms collider attachment.
Sixty-eight late frames coincided with at least 1 ms of terrain staging.
No policy defers collision work or drops simulation steps.

All 176 focused Godot assertions, 72 Python tests, 1,918 script compilations, API generation and 16 native signatures passed. The repeated API and native verification is recorded in
[the closure receipt](../reports/coop_gameplay/s06_presentation_closure/20261212T142600Z/run.json).
All protected entries matched. Earlier failures and the two-computer
gate are unchanged.

Trace the remaining long single-step frames through collision attachment, process work and drawing. Recheck on the lower-clock route before attributing a player-facing improvement. Require all frames and matched visuals without reducing draw distance, simulation or shadows.

### Performance lab

**12 December 2026 · Performance lab ready for local movement checks. The lightweight route averaged 55.1 FPS and missed the 61 FPS target.** The slowest 60 frames averaged 44.0 FPS. Both diagnostic views returned to identical pixels, draw calls and primitive counts. The local host and client passed the 128 m route. Movement stalls remain.

In a Windows source build, load a saved single-player world. Open
**Esc → Developer → Performance lab**, select a scenario and confirm
**Save, quit and run**. This explicitly invokes the regular save and exit
path. The Windows Python launcher waits for the original process to exit.
Allow several minutes. Only the subsequent test runs on a read-only
snapshot. A temporary client, a world still loading or an active host
cannot start another run from this menu. No normal frame callback is added.

From the TerraForest directory with the game closed, use the same runner
directly. Substitute a saved slot identifier for Wild_Forest when needed.

~~~powershell
py -3 -B tools/performance_lab.py --source Wild_Forest --mode layers --open
py -3 -B tools/performance_lab.py --source Wild_Forest --mode frames --pacing gameplay
py -3 -B tools/performance_lab.py --source Wild_Forest --mode capacity
py -3 -B tools/performance_lab.py --history
~~~

| Mode | Workload | What the result means |
|---|---|---|
| frames | Three physical sprint and jump passes | Frame boundaries, main thread cycles, render timings and location bands |
| capacity | Same uncapped input with minimal probes | Only this route can pass the lab's strict 13.11 ms headroom gate |
| layers | Full movement followed by two stationary comparisons | Isolates renderer costs at the start and after a physical retreat |
| streaming | Walk, turn, strafe and full view sweep | Terrain demand and render work while views change |
| entities | Sprint with opt-in actor and callback instrumentation | Attribution only, with extra probe overhead |
| destruction | Existing mining and destruction route | Interaction phases on a temporary world |
| multiplayer | Existing local host and client moving 128 m on the owned co-op fixture | Separate co-op receipts and budgets. Two physical computers still required |

For a partial scene sweep, pass e.g. --layers terrain,water,cover,lighting,shadows
with --mode layers. Layers accumulate, then unwind in reverse. The empty
camera mask still retains sky and interface work. Each view starts and ends
with the complete live scene. Both cover focus and player movement are checked.
Count 32 warm-up frames and 64 measured frames per window. Treat layer deltas
as conditional on order, occlusion and light interactions. The report withholds
deltas if nearby clock readings are unavailable or differ by more than 10%.
A restored view must match its original pixels, repeated pixels, geometry
counts and visibility settings. Movement stats exclude all frozen windows.

Use --variant props or --variant shadows with --mode frames for the existing
opt-in model comparisons. The report checks original, candidate and repeat
pixels. These experiments never change the normal renderer. For ordinary play
use --pacing gameplay. The 60 FPS cap with VSync cannot certify 61 FPS.
--pacing cap61 is a pacing control. Production settings stay unchanged.

Find reports under reports/checks/&lt;timestamp&gt;/performance_lab.html with
run.json, walking_analysis.json and raw frames. After two recent ready runs,
the normal receipt archive preserves the report and frames. History reads
the retained summaries. A local pair uses reports/coop_gameplay/s06_moving_views.
The pair preserves the original guard and pinned island hashes. A bounded
compressed manifest captures additional files for this run inside the receipt.
It refuses any missing or changed original file. Normal co-op checks retain
their strict historical baseline. One-second NVIDIA readings are approximate and optional. Delayed render CPU and
GPU work can overlap each other and the three adjacent engine intervals.
A long interval alone cannot prove a GPU fence, driver fault or physics cause.

Use --compare followed by an earlier timestamp, or allow the latest matching
valid run to be selected. Matching includes save, route, instrument versions,
mode, variant, pacing, engine and presentation. Differing or unstable GPU
clocks block a claimed gain. A p95 or p99 increase above 5% or a slowest-60
FPS loss above 5% flags a regression for investigation. Require repeated
paired comparisons under matching conditions and visual and gameplay checks
before adoption. Single-run averages cannot close the target.
Exit 0 indicates route capacity passed, successful history listing or the
separate co-op runner's success. Exit 2 indicates a valid diagnostic or missed
frame target. Exit 1 indicates an invalid run, unavailable requested comparison,
regression signal or launch failure.

#### Evidence from the saved apartment route

Wild_Forest · saved position · 1920 × 1080 · uncapped on an isolated
desktop. Same player inputs and engine. This measures engine cadence.

| Run | Frames | Mean FPS | Slowest 60 FPS | p95 / p99 / max ms | Over 16.39 ms | Over 16.67 ms |
|---|---:|---:|---:|---:|---:|---:|
| Layers · 20261212T134022535972Z | 1675 | 55.66 | 40.21 | 24.60 / 31.39 / 47.14 | 1034 | 930 |
| Capacity · 20261212T134356318906Z | 1656 | 55.11 | 44.01 | 23.63 / 30.02 / 46.70 | 1210 | 1131 |

Preflights 20261212T132808803643Z and 20261212T133101932808Z, then the
integrated check 20261212T133614786975Z, exposed a change at the turn.
Hiding and showing geometry lost one draw and 7,472 primitives even after
the visibility flags were restored. Repeating the undisturbed view returned
identical pixels. The sweep now keeps geometry registered and restores its
original layer masks. Both final views matched exactly. The lab rejects
mismatched controls and records them separately from movement.

For the diagnostic movement route, the average interval before process
callbacks rose from 6.42 ms across the route to 11.79 ms in the slowest
60 frames. The delayed GPU average rose from 15.29 to 18.34 ms. Those
intervals overlap. Both worst 60-frame stretches began on the third return
toward the buildings. In the diagnostic stretch 30 of 60 frames ran two
physics steps. The terrain queue stayed empty. Draws averaged 2,114
against 2,159 across the route. Catch-up can follow a slow frame as well
as prolong one. GPU clocks ranged from 795 to 1,050 MHz during movement.
The clock check withheld 17 of 18 adjacent layer deltas. RAM warnings
remain recorded. The lighter run omitted the GPU sampler and diagnostic
callbacks. Comparing these two workloads cannot establish a speedup.

Measure what starts each slow sequence at matched GPU clocks. Separate device work, main-thread waits and physics catch-up before changing renderer or simulation costs.

The local host and client completed the 128 m out-and-back test
in 20261212T135518Z. All 266 client assertions and the host passed. The
request-to-joined event interval was 29.368 s in this one fixture run.
That is a separate measurement from cold launch or remote entry. The 36
movement samples reported 38 corrections, a peak displayed camera offset
of 1.65 m and a worst main-frame interval of 97.70 ms. Main-frame
intervals differ from post-draw cadence. Smooth multiplayer remains open.
The 4,579 original guard entries matched, and the lab included 17 additions.
No personal save was loaded as the host fixture.

All 72 Python checks, 1,918 script compilations, API generation and 16 native signature checks passed. The Windows dialog was constructed on a read-only world. Its save-and-quit
action was not invoked on a personal session.
No production renderer, shadow quality, draw distance or system power setting
was changed. Protected records matched before and after each guarded run.
The strict budget, real desktop pacing and remote validation remain open.

### Ground cover during physical movement

**12 December 2026 · The player route did not reproduce the extra 549 ground-cover draws. Stable 61 FPS remains open.** Preselected instances matched both views and saved 0.15–0.20 ms of GPU time under the 60 FPS cap. Combining distant groups changed pixels. No game change was accepted.

The earlier turn audit moved the camera after freezing the scene. It
left the foliage shader and resident pages at the street focus. That
comparison cannot establish how many extra draws a player incurs at
the turn. These runs travel there using ordinary movement after the
timed route, then pause for each comparison. The camera and foliage
eye positions agree. Actor and light state may differ between poses.
All timings are isolated 1920 × 1080 Forward+ measurements on the
temporary, read-only Wild_Forest snapshot.

#### Live focus and shadow contributions

The species audit measured 2,164 total draws at the street and 2,550
at the turn. Ground cover contributed 694 and 583 draws respectively.
With ground cover hidden the counts were 1,470 and 1,967. Even though
the turn still required 386 more draws overall, the earlier increase
of 549 for cover did not reproduce. Neither comparison proves cause
or the time saved by removing a draw.

Each row below measures the effect of hiding a group and, separately,
disabling its shadow casting. These changes apply only to frozen
diagnostics. All 44 comparisons recovered both original counters after
restoration. Shared lighting and occlusion make the effects non-additive.

| Group | Street draws | Turn draws | Street shadow draws | Turn shadow draws |
|---|---:|---:|---:|---:|
| Stone | 47 | 89 | 16 | 31 |
| Fern | 117 | 141 | 50 | 52 |
| Grass clump | 92 | 135 | 17 | 36 |
| White wildflower | 10 | 12 | 5 | 4 |
| Golden wildflower | 6 | 19 | 2 | 7 |
| Violet wildflower | 10 | 11 | 3 | 2 |
| Low bush | 42 | 54 | 12 | 18 |
| Dry twigs | 33 | 67 | 10 | 29 |
| Woody bush | 28 | 49 | 7 | 17 |
| boulders | 6 | 6 | 4 | 4 |
| whole | 694 | 583 | 429 | 200 |

#### Temporary MultiMesh grouping

In the first prototype a group is skipped only if every root is beyond
the existing 124 m fade. Shadow submission is skipped separately when
all roots exceed the existing 24 m grass or 48 m other-species cutoff.
The second prototype additionally combines distant pages within the
same 32 m cell. It requires the same mesh, transform, layers and detail
bias, no active shadows and a merged box beyond the last detail band.
Near groups retain their 16 m divisions. Positions, appearance data
and material references come from the original buffers. These changes
were removed before the lab returned to gameplay.

| View | Method | Draws | Primitives | Renderer CPU ms | GPU ms | Frame ms | Max pixel difference |
|---|---|---:|---:|---:|---:|---:|---:|
| Street | Original | 2,162 | 1,580,598 | 2.836 | 7.308 | 7.912 | 0 |
| Street | Skip faded groups | 2,019 | 1,572,216 | 2.648 | 8.705 | 9.200 | 0 |
| Street | Skip and combine | 1,986 | 1,570,926 | 2.579 | 8.535 | 9.146 | 62 |
| Turn | Original | 2,585 | 1,685,772 | 3.258 | 7.086 | 7.723 | 0 |
| Turn | Skip faded groups | 2,394 | 1,674,631 | 3.068 | 8.254 | 8.869 | 0 |
| Turn | Skip and combine | 2,326 | 1,671,583 | 3.054 | 8.064 | 8.755 | 36 |

At the street, 706 groups were fully faded and another 94 had no
remaining shadow contribution. At the turn those counts were 688
and 98. Combining 591 pages into 197 and 619 into 202 respectively
changed the image in both views. The original repeats matched exactly.
The faster CPU counter alone does not establish a gain in play.
Each mode retained four windows of 64 frames after 32 warm-up frames.
GPU time drifted substantially. Even the original street windows
ranged from 6.961 to 14.328 ms. No controlled slowdown is claimed.

#### Rendering preselected instances

This stationary experiment models a possible output of GPU selection.
It prepares the buffers before timing and uses the existing Godot
renderer. This experiment excludes the cost of live selection,
compute dispatch, and synchronization. Both modes use the same camera pose,
material and page boundaries. The selection retains the original mesh,
detail box and row order. It retains shadow-eligible plants even outside
the view, and excludes fully faded roots. Each selected mode and original
mode retained four windows of 64 frames after warming both buffer sets.
The table reports median values. Arrows run from original to selected.

| View | Resident plants | Retained | Empty groups | Shorter buffers | Draws | GPU ms | Frame ms | Max pixel difference |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Street | 69,639 | 10,571 | 1315 | 78 | 2,334 → 2,169 | 7.227 → 6.985 | 7.714 → 7.495 | 0 |
| Turn | 72,012 | 9,562 | 1346 | 75 | 2,557 → 2,367 | 6.274 → 5.961 | 6.963 → 6.515 | 0 |
| Street at 60 cap | 71,483 | 10,574 | 1348 | 84 | 2,313 → 2,180 | 6.073 → 5.875 | 16.657 → 16.691 | 0 |
| Turn at 60 cap | 72,009 | 9,573 | 1339 | 79 | 2,562 → 2,373 | 5.682 → 5.529 | 16.684 → 16.681 | 0 |

The raw image repeat also matched in each pose. This protects those
views only. The original renderer already rejects off-screen work.
Removing most resident instances saved only 11,185 and 10,625 reported
primitives in the uncapped comparisons, under 1% of the scene in each.
Renderer CPU medians fell from 3.051 to 2.921 ms at the street and
3.279 to 3.026 ms at the turn. CPU and GPU measurements overlap.

At the 60 FPS cap median GPU time fell by 0.198 ms at the street and
0.153 ms at the turn, with less than 0.04 ms change in median frame
time in either direction. The cap itself limits the frame comparison.
Uncapped, preselection saved 0.219 and 0.448 ms of stationary frame time
before computation, dispatch and synchronization. As a scale comparison,
raising 53.74 to 58.74 FPS takes about 1.58 ms per frame on average
in that window. This does not predict a movement gain. Given the small
signal there is no justification yet for a custom compute path, native
buffer rebuild or three pairs of movement runs for this prototype.

#### Full movement checks

These are unmodified movement baselines. Only the subsequent stationary
comparisons use the temporary prototypes. Each route included 19 jumps
over approximately 309 m on the same saved departure. No motion gain
is attributed to an uninstalled prototype.

| Route | MHz | Frames | Mean FPS | Slowest 60 | p95 ms | p99 ms | Worst ms | Over 16.3934 | Over 16.6667 | Over 13.1148 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [Species audit](../reports/checks/20261212T130459665566Z/run.json) | — | 1987 | 66.09 | 53.74 | 19.700 | 23.768 | 33.435 | 408 | 370 | 1700 |
| [Grouping audit](../reports/checks/20261212T130807086041Z/run.json) | — | 1914 | 63.74 | 56.10 | 19.918 | 24.912 | 36.691 | 513 | 431 | 1757 |
| [Selection audit](../reports/checks/20261212T131155660178Z/run.json) | — | 2834 | 94.31 | 70.17 | 16.743 | 20.747 | 28.786 | 163 | 147 | 695 |
| [60 cap selection audit](../reports/checks/20261212T131446933522Z/run.json) | — | 1802 | 59.96 | 56.93 | 20.399 | 23.097 | 33.854 | 1020 | 899 | 1687 |

The final clock samples include stationary work and shutdown.
Movement clocks are left blank. Each run recorded a RAM warning and
failed the strict capacity check. The engine exited cleanly and 11,736
protected entries matched. The game, save data, distance, shadows,
launch settings and current graphics selection are unchanged.

The normal 60 FPS cap cannot demonstrate 61 FPS capacity. At that cap
the slowest 60 movement frames averaged 56.93 FPS. In uncapped movement
the GPU varied from roughly 800 MHz to over 2,400 MHz across runs.
The 94.31 FPS mean in the selection audit came from ordinary movement
before applying any prototype. It is not evidence of an improvement.
For the next screen match GPU clocks and compare moving frames with
one and two physics steps in the same position band. Revisit GPU
selection only if a moving trace identifies enough avoidable work to
cover the cost of live selection and still meet the gain threshold.
Keep severe join recovery and physical two-computer validation open.

### Per-object culling at the apartments

**12 December 2026 · Stable 61 FPS remains open. Per-object culling gained 6.46 then 0.31 FPS in the slowest window and changed the image. No default change.** The second run missed the repeatability target. A separate ground-cover prototype matched both views pixel for pixel but took longer. CPU affinity did not help.

These are temporary, isolated 1920 × 1080 Forward+ runs on the same
Wild_Forest snapshot. Each used the saved camera departure, six legs,
19 physical jumps and about 309 metres of travel. Time covers every
frame of 30 seconds of uncapped movement. Normal play still uses its
existing pacing. No desktop, Steam or network timing is inferred.
For the lightweight routes, MHz is the median of one-second GPU samples
over the last 30 seconds of the process, including shutdown. The audits
continue after movement, so their trailing clocks do not describe the
route. No system power, clock or quality settings changed.

| Route | MHz | Frames | Mean FPS | Slowest 60 | p95 ms | p99 ms | Worst ms | Over 16.3934 | Over 16.6667 | Over 13.1148 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [Default 1](../reports/checks/20261212T122703498479Z/run.json) | 840.0 | 1932 | 64.29 | 53.68 | 20.709 | 24.958 | 39.267 | 441 | 390 | 1743 |
| [Performance cores](../reports/checks/20261212T122852645575Z/run.json) | 817.5 | 1939 | 64.53 | 53.47 | 19.642 | 24.188 | 42.642 | 452 | 398 | 1815 |
| [Owner audit](../reports/checks/20261212T123209670964Z/run.json) | — | 1974 | 65.71 | 56.74 | 19.838 | 24.730 | 34.554 | 351 | 309 | 1788 |
| [Per prop 1](../reports/checks/20261212T123644652943Z/run.json) | 795.0 | 2143 | 71.33 | 60.14 | 18.081 | 21.485 | 36.253 | 211 | 185 | 1410 |
| [Default 2](../reports/checks/20261212T123846575090Z/run.json) | 840.0 | 2018 | 67.15 | 59.07 | 18.626 | 23.504 | 31.754 | 281 | 250 | 1743 |
| [Per prop 2](../reports/checks/20261212T124049501785Z/run.json) | 832.5 | 2094 | 69.66 | 59.38 | 18.347 | 23.937 | 30.594 | 241 | 216 | 1547 |
| [Per prop image audit](../reports/checks/20261212T124246826851Z/run.json) | — | 2030 | 67.54 | 55.21 | 20.168 | 25.948 | 36.268 | 362 | 324 | 1528 |
| [Ground cover audit](../reports/checks/20261212T124814146785Z/run.json) | — | 1868 | 62.14 | 51.29 | 20.568 | 28.030 | 71.821 | 672 | 595 | 1710 |
| [Turn audit](../reports/checks/20261212T125212316258Z/run.json) | — | 2079 | 69.19 | 58.12 | 18.051 | 22.574 | 34.169 | 238 | 210 | 1629 |

The first control limited only the lab child to the eight logical
processors on the four performance cores. The slowest window fell
from 53.68 to 53.47 FPS. The normal processor mask was used thereafter.

#### What the renderer submitted

The owner audit varied visibility only after movement, with the player
and camera stationary. Disabling shadow casting under the buildings
took the draw count from 2,175 to 1,138 and restoring it brought the
count back to 2,175. Ground cover contributed 712 draws in its own
comparison. These controls overlap. Neither change is acceptable for
play. The graphics clock also rose substantially during these checks.

The existing walking lab option `--all-model-individuals` lets Godot
cull eligible static props individually. The light recorder retained
all frames. Each candidate is marked diagnostic. Compare default 1
with per prop 1 and default 2 with per prop 2. The slowest windows
gained 6.46 and 0.31 FPS respectively. The second p99 rose by 0.433 ms.
The additional per prop image audit uses `--all-model-draw-control`
to alternate both modes eight times at a single pose after moving.
Across four 64-frame windows per mode, the median fell from 2,307 to
2,121 draws, but reported primitives rose from 1,682,051 to 2,459,025.
Renderer CPU time rose from 3.011 to 3.114 ms. The raw reference
repeat was identical. The candidate had 0.0386 RMS difference and
a maximum channel difference of 23. The gain and parity checks both
failed, so there is no third qualifying pair or default change.

#### Where the remaining slow frames are

Use the player's world X position to separate the beginning and the
far turn on the same heading. In the second lightweight pair, frames
over 16.3934 ms below X 705 fell from 95/858 to 62/911. Between X 715
and 725 they rose from 76/421 to 78/435. At X 725 and above the change
was 64/294 to 57/287. Averaging the route hides this difference.

In the two diagnostic traversals beyond X 725 the default and per prop
modes spent 5.04 and 5.02 ms in physics callbacks, 2.74 and 2.90 ms
in process callbacks, and 7.44 and 7.06 ms drawing. The renderer CPU
counter rose from 3.52 to 4.10 ms despite the lower draw count. Delayed
GPU samples averaged 14.69 and 13.68 ms. Those samples overlap CPU
activity and cannot be added to the callback times.

#### Skipping invisible foliage work

The ground cover audit ran an external, temporary shader prototype on
13 materials. It skipped wind work for collapsed opaque geometry,
specialized the non-stone path and rejected fully faded grass and
fern proxies before projection. It kept the original fade distances,
geometry, lighting and shadows. Both original and candidate views used
the same frozen world after movement. Each alternated eight windows
with 32 warm-up frames and 64 recorded frames per window.

| Camera | Draws both | Primitives both | Original median GPU ms | Prototype median GPU ms | Original frame ms | Prototype frame ms | Maximum pixel difference |
|---|---:|---:|---:|---:|---:|---:|---:|
| Apartment street X 686 | 2,136 | 1,590,010 | 8.207 | 9.149 | 8.887 | 9.610 | 0 |
| Far turn X 732 | 3,179 | 1,875,732 | 7.750 | 8.985 | 8.688 | 9.649 | 0 |

The reference repeats also had zero pixel difference. Clocks varied
during the comparison. Neither pose showed the necessary gain. During
movement the prototype recorded a 71.821 ms frame, including 57.912 ms
in draw. No samples were dropped. The shader stayed outside the game.

#### Which draws increase at the turn

The shader comparison had 1,043 more draws at the turn. The turn
audit repeated the route with the original shaders and recorded a
similar increase of 1,022. After movement it held the world fixed at
the end of the route, moved the camera between the two recorded poses
and varied one group at a time. This isolates camera-dependent drawing
in that frozen world. It cannot reproduce changes in simulation or
streaming around a moving player.

| Comparison | Street X 687 | Turn X 733 | Change in draws |
|---|---:|---:|---:|
| Complete scene | 2,173 | 3,195 | +1,022 |
| Ground-cover contribution | 701 | 1,250 | +549 |
| Model contribution | 1,090 | 1,102 | +12 |
| Resident lights | 293 | 331 | +38 |
| Building shadow casting | 1,043 | 941 | −102 |

The last four rows measure the difference with one group hidden or
its casting disabled, then restored. Both draw and primitive counts
returned to their original values for each listed comparison. The
effects overlap and cannot be summed or converted directly into FPS.
Across all controls 11 samples failed the restoration check. Both
terrain controls, one tree control and eight individual asset samples
are excluded from attribution. The engine's route validity check does
not detect these post-route mismatches. No visibility change persisted.

The later [live focus checks](#ground-cover-during-physical-movement)
supersede the inference that ground cover added 549 draws during play.
Retain the 16 m divisions that [reduced shadow work on the earlier route](../issues/runtime-performance/native-cover-partitions-2026-11-09.md).

All valid runs still fail the strict budget. RAM warnings remain.
The before and after manifests of 11,736 protected entries and the
pre-existing work matched on each run. The ordinary renderer, shadow
settings, distances and shortcut are unchanged. Further work must
reduce the cost at the far turn without raising the number of submitted
primitives or changing which detail level casts shadows.

### Optional model shadow batches

**12 December 2026 · Working tree.** Shadow grouping rejected for normal play. The saved route averaged 63.11 FPS by default and 56.29 with grouping. Stable 61 FPS, impaired joins and two computers remain open.

The normal launch keeps the existing renderer. Pass
`--model-shadow-batches` after Godot's `--` separator to opt in.
The walking lab accepts that flag directly. Add `--model-shadow-control`
to compare two stationary views after movement. This feature changes
shadow submissions only. The original model and its visibility, draw
distance, shadow range, lighting, collision and persistence stay in place.

One shared mesh per compatible source concatenates the original index
streams within each culling policy. At the union of all detail boundaries,
each surface contributes exactly its active triangles. Positions, winding,
packed normals, culling box, bias, layer and placement transforms are
preserved. The implementation uses the same instance distance for all
surfaces, as in [Godot Forward+](https://github.com/godotengine/godot/blob/4.7/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L976-L1000).
Transparent, deforming, unsupported and custom-shadow meshes keep the
ordinary path. Color batching experiments and individual draws are
exclusive with this option. Any unsupported group keeps the whole
original prop. The caster allocation is charged inside the existing model
budget, limited to 24 MiB. Edits restore the original caster immediately,
and a visual upload can reapply batching. A changed watched source or
capacity pressure restores the regular renderer for the session.

[Baseline](../reports/coop_gameplay/s06_shadow_baseline/20261212T115325Z/run.json) passed 96 checks. The [first failing
test](../reports/coop_gameplay/s06_shadow_red/20261212T115854Z/run.json) required the new switch. [First implementation](../reports/coop_gameplay/s06_shadow_candidate/20261212T120349Z/run.json)
passed 113 checks. In the first street comparison it removed 90 draws.
[The second test](../reports/coop_gameplay/s06_shadow_groups_red/20261212T120745Z/run.json) showed a three-surface mesh
could still use two draws while retaining both face rules. The
[final focused checks](../reports/coop_gameplay/s06_shadow_group_after/20261212T120943Z/run.json) passed 115 model,
25 cover, 55 collision and 56 exclusion assertions. [Compiled scripts
and native signatures](../reports/coop_gameplay/s06_presentation_closure/20261212T121708Z/run.json) passed with 1,918 scripts
and 16 current signatures. All runs preserved 11,736 protected entries.

#### Two camera poses

[Rendered comparison](../reports/checks/20261212T121329974689Z/run.json) in Wild_Forest after
30 seconds of physical travel. The street view is the final camera.
The second view turns by 0.55 radians with 43° field of view.
Each cell lists four medians in order, original, grouped, grouped,
original. Each window uses 32 warm-up frames and 64 measurements.
CPU and GPU durations overlap. Scene work and GPU frequency can vary.

| View | Draws | Primitives | Renderer CPU ms | GPU ms |
|---|---|---|---|---|
| Street | 2313.0 / 2176.0 / 2176.0 / 2313.0 | 1692423.0 / 1680039.0 / 1680039.0 / 1692423.0 | 2.9175 / 3.028 / 2.906 / 3.0535 | 13.583 / 12.407 / 12.873 / 10.0495 |
| Zoom | 1779.0 / 1646.0 / 1646.0 / 1779.0 | 1333603.0 / 1321219.0 / 1321219.0 / 1333603.0 | 2.6555 / 2.4075 / 2.5935 / 2.585 | 16.1005 / 14.985 / 11.884 / 9.705 |

The [first grouped run](../reports/checks/20261212T121016999401Z/run.json)
removed 135 street draws and 133 zoom draws. The repeat removed 137
and 133 respectively. Both runs matched the original and the repeat
pixel for pixel at both poses. Street images were also inspected.
This covers those two views only.

Godot reported 12,384 fewer primitives at both poses. Its
[Forward+ counters](https://github.com/godotengine/godot/blob/4.7/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L995-L1017)
multiply counts by instance count on the fixed surface path and use
one selected index count on the mesh LOD path. Eight groups mixed
fixed and variable surfaces. To check for real geometry loss, the lab
compared the exact render data after the recorded movement. All 85
active pages matched their placement buffers, transforms and culling
bounds. Their 14 distinct active meshes matched 26,999 positions and
packed normals plus 272,676 ordered indices across 131 detail levels.
The reported counter difference does not establish a geometry saving.

The optional path charged 5,807,984 bytes for 20 prepared meshes and
85 active pages. Synchronous reactivation in the diagnostic took
48.8 and 52.7 ms. Keep setup in loading. A gameplay switch would need
preparation outside the active frame. The GPU clock changed during
the comparison and neither window showed consistent frame-time gains.
The strict 13.1148 ms capacity check failed on 1,643
of 1,692 frames in the unprofiled run. Preserve the RAM
warnings, impaired join failures and pending physical checks.

#### Full movement

| Route | Frames | Mean FPS | Slowest 60 | p95 ms | p99 ms | Worst ms | Over 16.3934 | Over 16.6667 | Over 13.1148 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [Before shadow changes](../reports/checks/20261212T115535627710Z/run.json) | 1873 | 62.34 | 51.85 | 20.736 | 24.041 | 36.081 | 677 | 603 | 1729 |
| [First comparison, normal movement](../reports/checks/20261212T120412425728Z/run.json) | 1866 | 62.07 | 49.08 | 20.724 | 26.387 | 37.119 | 693 | 594 | 1739 |
| [Grouped, diagnostic](../reports/checks/20261212T121329974689Z/run.json) | 1915 | 63.73 | 52.4 | 20.124 | 23.245 | 32.229 | 605 | 543 | 1719 |
| [Grouped, no profiling](../reports/checks/20261212T121532374929Z/run.json) | 1692 | 56.29 | 46.82 | 24.283 | 29.304 | 39.072 | 1018 | 964 | 1643 |
| [Original, no profiling](../reports/checks/20261212T121829156287Z/run.json) | 1897 | 63.11 | 50.11 | 20.636 | 26.464 | 38.78 | 546 | 482 | 1757 |

All frames were retained. All five routes are uncapped. The final two
use the same source with diagnostic probes off. Grouping averaged
56.29 FPS, versus 63.11 with the default path. The
slowest 60 frames averaged 46.82 and 50.11 FPS respectively. Compare within-view draw counts separately
from route timings. The grouped run was slower in this pair.
Variable clocks and one pair cannot establish a typical regression
size. There is no measured reason to enable it for players. Before
reconsidering, isolate the extra scene nodes, page turnover and
shared material validation on a repeatable, clock-matched route. Keep the
original renderer selected pending repeatable gains at comparable GPU
clocks, normal desktop movement and broader scene coverage.

### Running and landing at the saved building

**12 December 2026 · Open.** The saved building route averaged 56.89 FPS with the 60 cap. The slowest 60 frames averaged 45.61. Uncapped, 732 of 1,847 frames missed 61 FPS. Impaired joins and two-computer validation remain open. The shortcut and free movement
on the desktop still need a separate comparison. These tests run a
read-only replay from Wild_Forest at X 684.93, Z 1107.72. Each covers
30 seconds of physical travel at 1920×1080 with 19 jumps. All movement
intervals count. The slowest 60 column is the lowest mean FPS across
60 consecutive frames. Gameplay retains the 60 FPS cap and VSync.
Only rows labelled Uncapped omit diagnostic probes.

| Saved route | Frames | Mean FPS | Slowest 60 | p95 ms | p99 ms | Worst ms | Over 16.3934 | Over 16.6667 | Over 13.1148 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [CPU trace before](../reports/checks/20261212T111737819809Z/run.json) | 2295 | 76.41 | 55.22 | 20.314 | 25.875 | 38.001 | 438 | 399 | 1159 |
| [CPU trace after forest](../reports/checks/20261212T112317934879Z/run.json) | 2343 | 77.97 | 51.95 | 20.247 | 26.375 | 35.607 | 418 | 384 | 1109 |
| [Gameplay before](../reports/checks/20261212T110443599852Z/run.json) | 1781 | 59.33 | 54.62 | 22.237 | 27.152 | 40.855 | 998 | 854 | 1644 |
| [Gameplay after both](../reports/checks/20261212T112805579712Z/run.json) | 1698 | 56.51 | 48.86 | 22.713 | 31.227 | 38.656 | 1129 | 1036 | 1695 |
| [Uncapped before](../reports/checks/20261212T110706725492Z/run.json) | 2688 | 89.48 | 60.44 | 17.798 | 22.271 | 27.791 | 236 | 218 | 840 |
| [Uncapped after both](../reports/checks/20261212T112957025711Z/run.json) | 1865 | 62.05 | 50.32 | 21.872 | 26.76 | 36.837 | 580 | 495 | 1729 |
| [Scene analysis run](../reports/checks/20261212T113156396674Z/run.json) | 1811 | 60.23 | 50.3 | 21.933 | 27.815 | 39.693 | 775 | 643 | 1715 |
| [Gameplay after three](../reports/checks/20261212T114414859729Z/run.json) | 1712 | 56.89 | 45.61 | 22.393 | 28.098 | 41.446 | 1070 | 956 | 1700 |
| [Uncapped after three](../reports/checks/20261212T114619068323Z/run.json) | 1847 | 61.41 | 47.14 | 21.979 | 26.456 | 40.544 | 732 | 662 | 1658 |

**Camera motion and trees.** Landing changes the camera field of view
by up to 0.12 degrees. Each small change reset all tree decisions. The
native queue now charges camera motion plus the largest possible change
in a tree's distance threshold. Tree height times maximum scale divided
by the smallest pixel threshold bounds that change per unit of projection.
Large zooms, resets and instant updates still rebuild. The scripted
path, distance thresholds, models, fades and shadows are unchanged.

The [baseline](../reports/coop_gameplay/s06_landing_baseline/20261212T112050Z/run.json) passed. The [new test before the change](../reports/coop_gameplay/s06_landing_before/20261212T112126Z/run.json)
matched visual output and failed the new bound on rows visited.
The [new selection](../reports/coop_gameplay/s06_landing_after/20261212T112246Z/run.json) visited 61,971 of 179,616 rows,
matching scripted decisions, fades, shadow states and sampled buffers
over 180 frames with 2,000 trees. In the first two CPU traces, the
19 landing windows from 25 ms before contact to 300 ms after it
took 601.1 and 40.2 ms of forest work respectively. The number of
frames in those windows with over 1 ms of forest work fell from 304
to one. Overall p99 rose from 25.875 to 26.375 ms. The two traces
had similar delayed GPU means of 5.11 and 5.06 ms.

**Ground cover near buildings.** Archive polling stops when there
are no tickets. The query creates collision arrays after both spatial
tests find candidates. In a synthetic batch of 64 points and 128
references to one archived model, the median time per 256 calls fell
from [12,926 µs](../reports/coop_gameplay/s06_landing_mask_before/20261212T112641Z/run.json) to [7,195 µs](../reports/coop_gameplay/s06_landing_mask_after/20261212T112731Z/run.json).
All points stayed available with no additional archive reads. The
gameplay comparison after these two changes ran slower. Median delayed
GPU time rose from 5.635 to 15.262 ms and double physics intervals
rose from 23 to 112. During the second run the laptop reported Legion
Quiet Mode and an active software power limit near 780 MHz. We changed
no power settings. The timings do not establish a hardware ceiling.

**What draws at the building.** In the [scene comparison](../reports/checks/20261212T113156396674Z/run.json),
a frozen camera after movement recorded 2,165 draws. Each comparison
warmed for 32 frames then sampled 64 frames per state. Disabling only
structure shadows temporarily reduced draws to 1,122. Hiding ground
cover reduced draws to 1,471. Removing block occlusion by hiding the
blocks increased draws to 3,170. Effects overlap. These controls
restore every setting and cannot qualify performance. Existing color
batches retain individual shadows. Grouping casters still needs
equivalence through door motion, placements, changing light views
and retirement. No distance, lighting, quality or physics reductions
are included in the candidate.

**Moving ground cover.** The third change reuses packed world bounds,
scale, LOD bias and shadow state for partitioned, streaming cover.
The same camera equations still run for every page when movement or
zoom calls for an update. Only a tier switch needs to reach the scene
tree on a cache hit. Selection, shadow policy, uploads, edits and parent
transforms cause fresh reads. The table stores no scene references,
reports its capacity in render statistics and stops at 4,096 entries
per batch. Larger sets use the original scene reads.

The [rendered control](../reports/coop_gameplay/s06_landing_lod_before/20261212T113858Z/run.json) and [candidate](../reports/coop_gameplay/s06_landing_lod_after/20261212T114334Z/run.json)
each passed 25 checks. All 256 pages matched fresh scene reads across
120 views with 67 transitions and three mesh choices. Across those
120 updates the candidate took 1,165 µs, versus
8,016 µs forcing fresh scene reads in the same process.
The earlier control took 9,205 µs. This isolates selection,
which leaves draw counts and graphics quality unchanged.

**Where the dip remains.** The final gameplay replay's worst
60 frames spanned X 723.6, Z 1123.1 to X 711.7, Z 1118.2.
Each frame took 21.92 ms on average, with 8.29 ms of physics callbacks
and 0.09 ms of forest work. Delayed GPU time averaged 16.12 ms and can
overlap CPU work. Nineteen of those frames ran two physics steps. Across
the full run, 29 of 42 intervals above 25 ms ran two steps. The extra
step can follow a stall as well as extend it. Neither the power limit
nor physics alone explains every spike.

All 1,847 uncapped frames are accounted for. The mean was 61.41 FPS, p99 was 26.456 ms and the slowest 60 frames averaged 47.14 FPS. The strict 13.1148 ms check failed on 1,658 frames.

The [final focused checks](../reports/coop_gameplay/s06_landing_lod_after/20261212T114334Z/run.json) passed 205 assertions
and the forest parity comparison. The movement checks retained all
frames. RAM warnings ranged from 4.40 to 4.57 GiB in the rendered
runs during this follow-up.
The [final script and API checks](../reports/coop_gameplay/s06_presentation_closure/20261212T114756Z/run.json) covered 1,918
scripts and 16 native signatures. The rendered runs checked 11,736
protected entries including the saved world. No new save was produced.
Keep strict capacity, the normal desktop route, impaired admission and
the two physical computers open. Next compare the same view at similar
GPU clocks and reduce the cost of shadow submission and simultaneous
physics ticks. Preserve all failed traces and unrelated failures.

### Sprinting and jumping near buildings

**12 December 2026 · Working changes after f685c1ca.** The player reported
40–50 FPS while running and jumping between buildings. The latest normal
Steam Continue log reached the nearby terrain message at 25.350 s, recorded
door use and saved the player at X 684.93, Z 1107.72. That message does
not measure click to control. This saved pose differs from the earlier
X 837 sample. The local log has actions only, without frame telemetry.

The [first replay](../reports/checks/20261212T104455644448Z/run.json)
timed out before movement. The [provider trace](../reports/coop_gameplay/s06_player_load_proxy_probe/20261212T105235Z/load_render.log)
showed the first authored resident 85.5 m away. All 256 door bodies for
427 candidates and 128 lamp bodies for 176 candidates were assigned.
Both queues had drained and the player had priority. No pending job
could supply the missing collision. On a failed check, a published
interest with a settled, oversubscribed model selection can now defer
that resident until a new focus scan. It cannot grant motion, discard
a saved identity or retire a replacement for an unready candidate.
Unsettled work still waits. The original timeout and body limits remain.

[The same read-only slot](../reports/coop_gameplay/s06_player_load_capacity/20261212T105443Z/run.json) reached map and scene release in
26.627 s with six active residents, 14 examined and one deferred.
[Navigation and collision checks](../reports/coop_gameplay/s06_player_coverage_after/20261212T110405Z/run.json) passed 18 and 55 assertions.
A one-body regression verifies that the nearer player collider keeps
priority and moving toward the building makes the remote location eligible.

The [standalone lifecycle test](../reports/coop_gameplay/s06_player_life_before/20261212T111222Z/run.json)
caught a missing property on an alternate resident host even though the
engine exited successfully. The population now owns an optional capacity
callback. Existing hosts need no new member. The [final repeat](../reports/coop_gameplay/s06_player_life_after/20261212T111258Z/run.json)
passed 33 lifecycle, 18 navigation and 55 collision checks, then opened
the same read-only slot in 27.268 s with six active and one deferred.
The movement captures below precede the callback relocation.

#### Player movement

Use the walking lab with --source Wild_Forest --start saved --sprint-jump
--seconds 30 --pacing gameplay --diagnostic. The apartment route uses
--start flats --building-front. Three backward and forward passes hold
Shift and pulse Space while grounded. The checks require physical travel,
sprint speed on each leg, takeoffs and landings. No teleport occurs
during measurement. Gameplay runs use 1920×1080 with VSync and the
normal 60 cap. The final capacity run uses --pacing uncapped without
diagnostics. Save writes are disabled. The same map, collision, lighting,
distance, actor and graphics settings are retained throughout movement.
All frames count. Slowest 60 is the lowest mean over 60 consecutive frames.

| Route | Jumps | Frames | Mean FPS | Slowest 60 | p95 ms | p99 ms | Worst ms | Over 16.3934 | Over 16.6667 | Over 13.1148 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [Apartment street](../reports/checks/20261212T105549744554Z/run.json) | 19 | 1789 | 59.51 | 55.66 | 19.138 | 23.991 | 39.287 | 1153 | 903 | 1772 |
| [Saved, before native change](../reports/checks/20261212T105813446789Z/run.json) | 19 | 1756 | 58.42 | 49.43 | 22.357 | 26.439 | 34.968 | 1011 | 922 | 1689 |
| [Saved, after native change](../reports/checks/20261212T110443599852Z/run.json) | 19 | 1781 | 59.33 | 54.62 | 22.237 | 27.152 | 40.855 | 998 | 854 | 1644 |
| [Saved, uncapped](../reports/checks/20261212T110706725492Z/run.json) | 19 | 2688 | 89.48 | 60.44 | 17.798 | 22.271 | 27.791 | 236 | 218 | 840 |

#### What changed in the frame

The native model coverage cache used to read every live transform before
searching for a reusable proof, then read each again for an uncovered
query. It now checks containment first. Hits still check all transforms.
Misses use the exact current collision result and its transform together.
A different owner list, publication epoch or transform invalidates reuse.
Block queries remain fresh. The diagnostic route now includes the water
readiness check in the same order as the game. Both saved runs used the
local world with full water coverage.

The [before](../reports/coop_gameplay/s06_player_coverage_before/20261212T110123Z/run.json) and [after](../reports/coop_gameplay/s06_player_coverage_after/20261212T110405Z/run.json) windows each
used 128 collections. The median for a moving query fell from 17.66 to
8.61 µs. The uncached comparison moved from 9.69 to 8.73 µs, while
a contained lookup moved from 5.79 to 5.92 µs. Both tests retained
the same hit and miss counts. The [native pair](../reports/coop_gameplay/s06_player_coverage_build/20261212T110312Z/run.json) and
[script and API checks](../reports/coop_gameplay/s06_presentation_closure/20261212T111350Z/run.json) passed. All 32 Python tests passed.

The saved runs spent 1.418 s in 47,523 structure checks and 0.943 s
in 47,730 checks. That is about 0.48 s less CPU work in 30 seconds.
Mean delayed GPU time also changed from 9.05 to 5.65 ms. NVIDIA reported
a software power limit during parts of the first run. Legion Quiet Mode
and all quality and distance settings were left alone. The comparison
cannot isolate an FPS gain. The new worst capped frame took 40.855 ms,
including 22.4 ms inside drawing. Another frame took 16.3 ms just in
physics callbacks over two simulation steps.

The uncapped test reached 89.48 FPS on average, with 236
frames past 16.3934 ms. Its setup opened the session menu at 31.314 s.
That test skips the full map barrier. The earlier 26.627 s observation
does not establish a dependable sub-30 s opening. Stable movement
and the load target remain open. Next isolate drawing stalls during
actor admission and simultaneous terrain publication. Repeat with
turns through the saved district, the ordinary Steam window and
two physical computers. The tests used an isolated desktop and
did not measure desktop presentation or network delivery.

### Last World and spawn on Wild Forest

**12 December 2026 · f685c1ca.** The player reported a minute to load
and movement around 40 FPS. The Steam Continue command selects the newest
world, which was `Wild_Forest`, seed 1703. In the player's log, "World loaded"
appeared at 14.644 s and "Nearby terrain is ready" at 61.448 s. The first
message only indicates part of the restore.

The runs below use the game executable, a read-only snapshot of that slot,
the saved pose near X 837, Z 1117, and fresh object and block map output.
A temporary scene normally skips the map. The comparison explicitly
required all map layers at the release barrier. The water layer hit its
cache. Timings run from Godot startup to that barrier. They exclude Steam
startup, input during any entry sequence, and network transfers.

| Local step | World ready | Map ready | Block visibility jobs | Archive refusals |
|---|---:|---:|---:|---:|
| [One region at a time](../reports/coop_gameplay/s06_player_load_pixels_before/20261212T100714Z/run.json) | 56.645 s | 56.603 s | 848 | 839 |
| [Bounded reads](../reports/coop_gameplay/s06_player_load_pixels_window/20261212T100826Z/run.json) | 39.099 s | 39.057 s | 848 | 9,560 |
| [Worker continuation](../reports/coop_gameplay/s06_player_load_pixels_cover/20261212T101434Z/run.json) | 35.460 s | 35.421 s | 56 | 7,325 |
| [Opaque Survey screen](../reports/coop_gameplay/s06_player_load_pixels_theme/20261212T101559Z/run.json) | 28.332 s | 28.289 s | 57 | 7,204 |
| [Reserve shared capacity](../reports/coop_gameplay/s06_player_load_pixels_reserve/20261212T102152Z/run.json) | 26.048 s | 26.009 s | 57 | 405 |
| [Repeat after selection changes](../reports/coop_gameplay/s06_player_load_pixels_confirm/20261212T102614Z/run.json) | 27.001 s | 26.959 s | 58 | 595 |

The map alone held the original release for 24.159 s. Warming now reads
up to four regions in order within one source and checkpoint. It stops
at resident regions and cancels outstanding tickets on invalidation.
Extra reads leave space for two model requests. The current region can
still compete for service. Archive refusals are retried. Peak reservation
was 66,489,520 bytes within 64 MiB. No reads were outstanding at release.
The three image hashes and source signatures matched in every row.
Each restored 9,480 objects across 1,892 pages. In the final repeat the
model and block layers restarted 28 and 3 times during restore. Check
source invalidations before attempting to reuse more data.

The terrain worker can continue a partial mask during warm-up within
a 1 ms scheduling allowance and the same 256 input points. Each native
call keeps the original 16 expensive-column limit. Interactive updates
still use a single region and a single prefix. The opaque built-in
loading screens can omit hidden 3D draws while work proceeds. The local
60 FPS path uses the existing pacer for up to 120 update opportunities
per second. It restores normal rendering before release. Simulation,
map resolution, view distance, materials and shadow settings stay the same.

A separate [WorldSession restore](../reports/coop_gameplay/s06_player_load_session_real/20261212T103114Z/run.json) used the production
resource loader and the same saved slot. Scene release took 25.990 s,
including 5.676 s of resource preparation. The explicitly requested
map completed at 28.170 s. Snapshot mode released the scene independently
of the map, and the entry fly-in did not start. All three map hashes matched.
Use the normal Steam shortcut through player control for final confirmation.

#### Movement near the actual spawn and buildings

Each full-quality 1920×1080 sample covers 30 seconds. Gameplay uses
the existing 60 cap with VSync. The experimental 61 cap disabled VSync.
The first and last rows omit diagnostic counters. The spawn rows use ordinary
respawn at X 780, Z 892. The flats route strafes along the street.
Slowest 60 is the lowest mean FPS across any 60 consecutive frames.

| Route | Frames | Mean FPS | Slowest 60 | p95 ms | p99 ms | Worst ms | Over 16.3934 | Over 16.6667 | Over 13.1148 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [Saved pose](../reports/checks/20261212T101154962658Z/run.json) | 1,722 | 57.30 | 45.60 | 21.809 | 25.168 | 31.353 | 1179 | 1048 | 1717 |
| [Spawn](../reports/checks/20261212T101729304898Z/run.json) | 1,728 | 57.54 | 43.71 | 21.622 | 24.731 | 37.139 | 1189 | 1016 | 1722 |
| [Spawn at 61 cap](../reports/checks/20261212T101957220556Z/run.json) | 1,770 | 58.97 | 41.78 | 22.252 | 26.048 | 33.106 | 945 | 791 | 1718 |
| [Spawn repeat](../reports/checks/20261212T102939816179Z/run.json) | 1,800 | 59.93 | 56.54 | 19.263 | 21.735 | 29.859 | 1186 | 877 | 1750 |
| [Flats](../reports/checks/20261212T103210734810Z/run.json) | 1,803 | 60.04 | 58.71 | 19.699 | 21.316 | 26.674 | 1072 | 905 | 1735 |
| [Spawn uncapped](../reports/checks/20261212T103841193508Z/run.json) | 3,174 | 105.76 | 67.57 | 14.388 | 18.300 | 24.590 | 64 | 60 | 295 |

Every route failed strict pacing. The terrain selector now skips distant
or losing candidates before allocating records and inspecting geometry.
It retained the same 96 nearest surfaces in the planner check. The spawn
repeat had much less GPU time (6.59 vs 14.39 ms mean delayed measurement)
while mean render CPU time was similar (4.21 vs 4.11 ms). The machine
reported Legion Quiet Mode. During the 61-cap run NVIDIA reported a
software power cap. Later readings varied. No power settings were changed.
The change in FPS cannot be assigned to terrain selection.

Two shader experiments differed from the reference in 2 of 15 frozen-time
plant comparisons. Both were dropped. The attempted restoration was first
blocked by line endings, so that comparison repeated the second failure.
[Original shaders](../reports/coop_gameplay/s06_player_load_plant_original/20261212T102912Z/run.json) passed 15/15 after restoration.
The initial scratch-limited run and headless pointer checks remain recorded
in the file map. [Rendered menu checks](../reports/coop_gameplay/s06_island_default_after/20261212T100131Z/run.json) passed 87/87,
[frame pacing checks](../reports/coop_gameplay/s06_player_load_pixels_reserve/20261212T102152Z/run.json) passed 21/21 and the
[planner and survey checks](../reports/coop_gameplay/s06_player_load_pixels_confirm/20261212T102614Z/run.json) passed, including
664 planner assertions. The older Frontier tests now select that recipe
explicitly. Their full generation routes have not been repeated.

Keep severe-network recovery, host and client movement, the stricter
uncapped budget and all twelve two-computer cases open.

### What the current renderer already does

- Terrain uses native selection, collision demand, mesh publication and
  light updates. Buildings use separate nearby and distant renderers,
  surface LOD and occlusion. Forests use spatial MultiMeshes and visibility
  ranges. Benchmark the existing implementation before replacing a step.
- The [previous full route](../issues/runtime-performance/WALKING_LAB.md#full-task-checkpoint--2026-12-02)
  failed under motion. The prior GPU model mode still selected the original
  geometry in its near/far material check. A reduced CPU counter by itself
  does not qualify an alternative. Separate render threading also has an
  [open shutdown failure](../issues/runtime-performance/WALKING_LAB.md#production-runtime-result-and-rendering-thread-failure--2026-12-02).
- Keep authoritative edits, physics, collision, saves and networking
  independent of graphics capabilities. Continue to show old coverage
  until replacements are ready, including zoom, crossing a region boundary,
  streaming in both directions, holes from edits and rapid turns.

### Measurements on the RTX 4050 Laptop GPU

The [terrain control](../reports/coop_gameplay/s06_arrival_faults_after/20261212T040127Z/run.json)
ran twelve root cases per path. The native CPU pipeline took 478.843 ms
in aggregate against its 719.859 ms reference. The optional compute
pipeline took 1,877.276 ms against its own 654.889 ms reference.
All 192 packets matched exactly. These fixtures instantiate a fresh core
per case, with 1,392.665 ms total device startup and 187,929,664 bytes
transferred. These wall clocks include setup, submission and readback.
They cannot predict steady-state frames. Preserve the CPU path. A future
test should amortize setup across a route and separate transfers from
GPU execution using [RenderingDevice timestamps](https://docs.godotengine.org/en/stable/classes/class_renderingdevice.html#class-renderingdevice-method-capture-timestamp).
Avoid immediate synchronization in a frame-critical stage as discussed
in [Godot's compute guide](https://docs.godotengine.org/en/stable/tutorials/shaders/compute_shaders.html#execute-a-compute-shader).

The new isolated probe uses the documented
[RenderingServer indirect MultiMesh API](https://docs.godotengine.org/en/stable/classes/class_renderingserver.html#class-renderingserver-method-multimesh-get-command-buffer-rd-rid)
on the main device through a render-thread callback. This is separate
from the older spatial model batches. The probe uses one indexed box
surface, an orthographic camera and eight 3D transforms. A compute group
compacts transforms in original order using a supplied visibility mask
and writes the instance count into the draw command. Only the test reads
back settled frames for comparison. No gameplay setting is enabled.

| Probe | Result |
|---|---|
| [First attempt](../reports/coop_gameplay/s06_arrival_indirect_first/20261212T040742Z/run.json) | Missing indirect command handle. Headless declined the GPU path. |
| [Allocate before binding the mesh](../reports/coop_gameplay/s06_arrival_indirect_mesh/20261212T040838Z/run.json) | All five full-frame hashes matched ordinary MultiMesh output for masks 255, 170, 9, 0, 255. One storage buffer leaked on exit. |
| [Release and drain](../reports/coop_gameplay/s06_arrival_indirect_drain/20261212T040923Z/run.json) | Resetting capacity and waiting four extra frames still leaked one buffer. |
| [No compute shader](../reports/coop_gameplay/s06_arrival_gpu_control/20261212T041004Z/run.json) | Ordinary allocation exited cleanly. Indirect allocation still leaked one buffer. |
| [Bind mesh first](../reports/coop_gameplay/s06_arrival_gpu_order/20261212T041029Z/run.json) | Invalid command handle and buffer errors. This ordering is rejected. |

The five masks establish basic draw equivalence on one synthetic surface.
No performance, in-world visual or clean lifetime approval follows.
Keep indirect drawing out of the game pending a clean reduced lifecycle
test on the target engine and driver. No direct driver integration or
separate rendering thread is required by this investigation.

The [ordinary draw-count alternative](../reports/coop_gameplay/s06_arrival_gpu_direct/20261212T041540Z/run.json)
kept Godot in charge of the visible count. The compute shader wrote
only compacted transforms into the standard MultiMesh instance buffer.
All five complete images matched the reference hashes, with 1,008, 504,
252, 0 and 1,008 bright pixels across the center line. Headless declined
GPU work and the rendered process exited without errors or leaks. This
is the preferred research path if profiling implicates instance upload.
The mask and count were supplied. Actual selection, sustained performance,
multiple materials, edits, resource recovery and distant coverage require
an independent in-world comparison before any optional deployment.

### Timed transform updates

A [larger isolated comparison](../reports/coop_gameplay/s06_arrival_gpu_bench/20261212T044226Z/run.json)
used 8,192 transforms, one unshaded box mesh and masks that alternated
between two sets of 4,096 visible instances. Ordinary upload used prepared
384 KiB buffers. Compute reused resident transforms and updated the
standard MultiMesh buffer. Each window had 24 warm frames and 180
measured frames. VSync and the frame cap were requested off. These are
post-draw intervals and CPU submission costs, separate from display
timings and GPU execution times. No image readback ran in timed windows.

| Window | Median ms | p95 ms | p99 ms | Worst ms | Over 16.3934 ms | Median submission µs |
|---|---:|---:|---:|---:|---:|---:|
| Ordinary 1 | 15.885 | 18.264 | 19.198 | 20.870 | 29 | 38.5 |
| Compute 1 | 15.590 | 18.385 | 20.320 | 20.452 | 54 | 23.0 |
| Compute 2 | 15.523 | 18.631 | 19.251 | 20.107 | 55 | 23.0 |
| Ordinary 2 | 15.664 | 19.073 | 20.097 | 20.235 | 52 | 38.0 |

All five full-image comparisons matched for 7,936, 4,096, 512, zero and
4,096 visible instances. Both exits were clean. Compute saved around
15 µs of CPU submission time, but missed the frame budget 109 times in
360 intervals against 81 for ordinary upload. The two ordinary windows
also varied. This provides no dependable pacing improvement. Retain the
standard game path. Profile actual uploads, material cost and visibility
before investigating more complex GPU work.

### Godot features worth testing in this project

A source search on December 12 covered tracked C++, headers, GDScript,
shaders and scenes under the addons and demo directories. It found
existing terrain attribute updates, vegetation shadow meshes, visibility
ranges, model LOD bias and completed-frame timestamps. The installed
Godot bindings also expose the following methods. The search found no
direct production calls to them. These are candidates, with no speedup
assumed.

| If the trace shows | First comparison | Keep the current path when |
|---|---|---|
| CPU spikes on static near/far switches | Compare [visibility parents](https://docs.godotengine.org/en/stable/classes/class_node3d.html#class-node3d-property-visibility-parent) on a small settlement against the existing explicit handoff. Count callbacks, submissions, depth overlap and missing silhouettes while turning and zooming. | A parent cannot represent independent streaming, edits or missing children. Keep explicit readiness before any handoff. |
| Repeated full uploads with unchanged topology | Try [partial vertex writes](https://docs.godotengine.org/en/stable/classes/class_arraymesh.html#class-arraymesh-method-surface-update-vertex-region) for a fixed layout. Compare bytes, bounds, normals, shadows and rendering time against full replacement. | Topology, index order or layout differs. Most digging and crater changes need a new mesh. |
| Motion jitter in ordered instance batches | Test [interpolated MultiMesh buffers](https://docs.godotengine.org/en/stable/classes/class_renderingserver.html#class-renderingserver-method-multimesh-set-buffer-interpolated) on stable moving slots, with history reset on reuse. Measure motion latency and both buffers. | The network already smooths those poses, identity changes or the additional memory increases latency. Keep gameplay poses authoritative. |
| A diagnostic read stalls a GPU queue | Sample a tiny counter through [asynchronous readback](https://docs.godotengine.org/en/stable/classes/class_renderingdevice.html#class-renderingdevice-method-buffer-get-data-async) with a bounded number in flight. Tag frame and resource generation, discard stale replies and measure overhead. | Immediate knowledge is required. Never wait for a readback to establish collision, readiness or admission. |

### Uncapped walking on the island

The [ordinary solo walk](../reports/checks/20261212T080319576894Z/run.json) started from the protected
island pose at native 1920×1080 with VSync and the frame cap off. The
read-only test covered 165.45 m in 30.02 s, averaging 96.14 FPS. It
kept all 2,886 frames and recorded no gameplay validity errors. The
engine check passed. The performance check **failed**.

| Walk | Frames | Median ms | p95 ms | p99 ms | Worst ms | Over 16.3934 ms | Over 16.6667 ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| Ordinary | 2,886 | 9.935 | 15.114 | 19.269 | 28.094 | 81 | 71 |
| [Callback diagnostics](../reports/checks/20261212T080552071548Z/run.json) | 2,757 | 10.481 | 16.075 | 20.286 | 31.454 | 127 | 117 |

The draw phase was the longest of three measured phases in 68 of the
81 ordinary misses, though drawing alone exceeded 16.3934 ms only twice.
Its median rose from 5.800 ms across the walk to 9.413 ms on missed
frames. The process-to-draw median rose from 1.776 to 4.844 ms. On the
worst frame, drawing took 21.866 ms. Waits can occur in that interval.
No GPU-only cause is established.

The separate diagnostic pass cost extra time. Across its 24 retained
slowest frames the terrain callback accumulated 52.31 ms, with 21.79 ms
reported for collision node attachment. One model paging callback took
16.600 ms. Zombie physics callbacks reached 7.320 ms in a single frame.
These counters overlap. Check attachment bursts and native paging work
alongside render submission. Use the ordinary capture for capacity.
Both runs warned about process RAM (4.54 and 4.55 GiB) and matched all
11,732 protected entries, including the test island and other local saves.

### Character entry and frame pacing

**December 12 · 61 FPS remains open.** The previous moving client
stalled on the return toward another player. With the opt-in test trace
on, 389.001 ms of a 407.286 ms interval fell within one physics pass.
The largest measured terrain stage there took 0.255 ms. On the first
leg another 305.109 ms interval included 244.679 ms in process callbacks.
Either path can bring a remote character into view.

With one compatible character already present, the [original rendered test](../reports/coop_gameplay/s06_entry_avatar_before/20261212T073756Z/run.json)
spent 197.814–238.699 ms adding each additional character, median
203.470 ms across four trials. The [stage breakdown](../reports/coop_gameplay/s06_entry_avatar_stages/20261212T073843Z/run.json)
identified duplicate body geometry and animation composition.
The [repeat](../reports/coop_gameplay/s06_entry_avatar_after/20261212T074314Z/run.json) took 2.040–2.327 ms, median 2.234 ms.
This measures synchronous scene entry only. The first rig still pays
preparation costs. The normal Godot path now shares prepared variants
and derived animation libraries for the same source assets. Each view
owns its playback, skeleton, clothing, clip lookup and mesh instances.
A differing material binding gets a private copy. A weak reference
lets the assets go when the last character leaves.

The same dedicated host and two rendered 1280×720 clients share one PC.
The 384 m walk uses moderate network impairment during bootstrap. Timing
starts at each browser request. The return column selects the leg toward
x=900 on the way back. Waypoints and the number of legs vary slightly.
Intervals are in ms, joins in seconds. The final column is the highest
individual leg p99. No whole-route percentile is inferred.

| Build and trace | Checks | Joins | Avg FPS | First max | Return max | Route max | Worst leg p99 |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Before, off](../reports/coop_gameplay/s06_moving_views_far/20261212T050237Z/run.json) | 351 pass | 47.204 / 43.770 | 40.53 | 71.069 | 422.102 | 422.102 | 97.194 |
| [Before, on](../reports/coop_gameplay/s06_moving_views_far/20261212T073127Z/run.json) | 344 pass | 39.587 / 41.444 | 48.38 | 301.413 | 407.299 | 407.299 | 162.630 |
| [Prepared, on](../reports/coop_gameplay/s06_moving_views_far/20261212T075018Z/run.json) | 317 passed, run failed | 43.113 / 39.869 | 49.72 | 43.294 | 30.610 | 77.957 | 52.678 |
| [Prepared, off](../reports/coop_gameplay/s06_moving_views_far/20261212T080925Z/run.json) | 319 passed, run failed | 41.233 / 36.638 | 46.52 | 41.710 | 37.022 | 96.158 | 73.665 |

Run `tools/run_coop_session.py` with `--dedicated-pair --moving-views --moving-distance 384 --fault-profile moderate --walk-trace`
on the existing dedicated far route to collect one summary per leg.
The test records complete process-to-process intervals inside each leg,
excluding the partial endpoints. Physics is included in tail. Reported
GPU and rendering CPU counters lag the current frame. The draw interval
can include waits. It does not isolate GPU cost.

| Trace | Samples | Incomplete | Over 16.3934 ms | Mean ms | Callbacks | Pre-draw | Draw | Tail | Physics | Draw calls |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Before | 4,937 | 0 | 3,824 | 20.527 | 6.553 | 0.245 | 10.947 | 2.781 | 2.225 | 3,148 |
| Prepared | 5,202 | 0 | 4,002 | 20.032 | 6.238 | 0.241 | 11.059 | 2.494 | 1.996 | 3,256 |

An [earlier untraced candidate](../reports/coop_gameplay/s06_moving_views_far/20261212T075937Z/run.json) stopped before movement.
The writer joined in 37.892 s. The host refused the observer with
"World transfer input queue exhausted" and the ensemble stopped. Its
source hash matches both candidate walks. No observer timing, movement
or blackout pass is credited. The other untraced attempt is in the table.

An [offline check](../reports/coop_gameplay/s06_entry_replies/20261212T081500Z/run.json) reproduced legitimate reply pressure with
the production native transfer pair and the bridge worker. Use 96 unique
products with one critical root. After manifest admission, deliver one
whole sender window before consuming the control replies at the sender.
Drain replies once per batch and once per span. With 2 KiB products both
cases fit exactly 64 jobs. With 8 KiB products, 63 data frames generated
65 or 94 valid replies (4,160 or 6,016 bytes). Only 64 fit. The receiver
can send intermediate acknowledgements as well as completion and a new
request. The existing delayed small-product control misses this case.
The live refusal lacks packet-level timing to identify its precise mix.
Bound return traffic against outstanding credit, retain the current job
and byte ceilings, and recheck grouped and resumed transfers, throughput,
cancellation and both actual clients before accepting a network change.

Both candidate walks **failed** later gameplay checks.
With tracing on, the host refused addon placement with "World, model or source
changed during preparation". The observer then lacked a completed public
mutation. With tracing off the host refused placement at an earlier
stage with "Model collection unavailable". That check covers batch
identity, asset identity, admission and deferred change signals. The
runner stopped both ensembles before writer blackout, Save and clean
shutdown could qualify. The timing remains diagnostic.
A [December 6 failure](../reports/coop_gameplay/s05_hud_scene/20261206T034802Z/run.json)
reported a missing receipt at the same assertion, a different symptom.
Reproduce with per-revision evidence at `NativePrefabPlacement::current()`
before changing logic. Its checks include block revision, definition,
collection identity, transform and stream state. A residency change can
also advance the block mutation revision. This receipt does not identify
the changed condition. Preserve all admission and payment checks.

The worst traced interval on the return leg now took 30.604 ms,
including 2.285 ms in physics. The runner caps both clients
at 60 FPS. Use these runs for hitch diagnosis only. Shared hardware,
differing network schedules and one trial per combination make an average
throughput claim premature.

The [focused checks](../reports/coop_gameplay/s06_player_presentation/20261212T074503Z/run.json) passed 179 assertions across
presentation, replication, prediction, resync and movement. They exercise
independent appearance and release on last exit. The standing and crouched captures showed the expected rig. Animation
phases differed, so these captures do not establish pixel equivalence. [Source checks](../reports/coop_gameplay/s06_presentation_closure/20261212T074644Z/run.json) passed 1,918 scripts, API
generation and 16 native signatures. The [initial test](../reports/coop_gameplay/s06_player_presentation/20261212T074220Z/run.json)
failed the four new reuse checks. A [test scope error](../reports/coop_gameplay/s06_player_presentation/20261212T074433Z/run.json)
was corrected before the green run. A [storage refusal](../reports/coop_gameplay/s06_presentation_closure/20261212T074540Z/run.json)
preceded the successful source check. Verified cold retention kept the
original evidence. No budget or save location changed.

Measure drawing and main-thread work together. Replay the same camera with render-stage timing, then compare an unchanged-quality run with profiling off. Check terrain collision attachment and model paging spikes. Keep full distance, ordinary collision and the stock renderer. Recheck both the observer refusal during transfer and the building refusal after travel.

### Terrain delivery and town signs

**December 12 · Working tree after `4d7403dd`.** Three solo walks with profiling off averaged 101.19, 99.79 and 97.69 FPS. Worst frames took 26.093, 28.307 and 36.056 ms. All missed the 16.3934 ms limit. No multiplayer gain has been measured for these changes.
These are 30 s solo walks at 1920×1080 with the cap and VSync off.
All used the same saved starting pose on `Island_1703_720fdf74`,
ordinary Godot rendering and full view distance. No process frames
were missing. The last column counts frames outside the stricter
capacity target. Each run passed the engine check and failed capacity.

| Ordinary walk | Frames | Avg FPS | Median ms | p95 ms | p99 ms | Worst ms | Over 16.3934 ms | Over 16.6667 ms | Over 13.1148 ms |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [Before](../reports/checks/20261212T080319576894Z/run.json) | 2,886 | 96.14 | 9.935 | 15.114 | 19.269 | 28.094 | 81 (2.81%) | 71 | 317 |
| [Terrain A](../reports/checks/20261212T082705593141Z/run.json) | 3,061 | 101.97 | 9.517 | 13.704 | 16.338 | 36.755 | 30 (0.98%) | 24 | 220 |
| [Terrain B](../reports/checks/20261212T082857776674Z/run.json) | 2,954 | 98.43 | 9.772 | 14.350 | 17.545 | 23.905 | 60 (2.03%) | 52 | 291 |
| [Terrain + signs A](../reports/checks/20261212T084430832660Z/run.json) | 3,037 | 101.19 | 9.536 | 14.059 | 16.727 | 26.093 | 40 (1.32%) | 32 | 254 |
| [Terrain + signs B](../reports/checks/20261212T084618724218Z/run.json) | 2,995 | 99.79 | 9.694 | 13.939 | 16.900 | 28.307 | 38 (1.27%) | 33 | 227 |
| [Terrain + signs C](../reports/checks/20261212T085616580506Z/run.json) | 2,932 | 97.69 | 9.849 | 14.924 | 18.473 | 36.056 | 68 (2.32%) | 64 | 309 |

**Terrain.** Background delivery and staging share a 2.5 ms allowance
on the main thread. The scheduler deducts delivery time once and leaves
at least a quarter of the allowance for progress. A piece can overrun
that target. Initial loading, generation, urgent support, edits,
foreground actions and shutdown retain the full allowance. Existing
surfaces remain installed until their replacements are ready.
[Before](../reports/coop_gameplay/s06_cadence_before/20261212T082506Z/run.json) 793 assertions passed.
[New tests](../reports/coop_gameplay/s06_cadence_red/20261212T082619Z/run.json) caught the old behavior.
[After](../reports/coop_gameplay/s06_cadence_final/20261212T084114Z/run.json) all 805 passed across result delivery,
collision preparation, collision regions and the planner. The two
ordinary terrain repeats show why one run cannot qualify a change.
Their worst frames ranged from 23.905 to 36.755 ms.

**Sign admission.** In the [first paging trace](../reports/checks/20261212T083106949662Z/run.json)
one record took 16.106 ms of scheduler time. The
[asset trace](../reports/checks/20261212T083435936051Z/run.json) identified `wayfinding/town_sign/v1`.
One record with 246 bytes hashed took 16.569 ms including synchronous
lettering. The full frame took 24.216 ms. In the
[follow-up](../reports/checks/20261212T084247068557Z/run.json) the peak scheduler pass involving that
asset took 0.356 ms on frame 3,380. The full frame took 9.545 ms.
These timings cover the whole scheduler pass. The diagnostic records
up to eight changes per frame and peaks for 64 distinct assets.
Ordinary walks never install these signal handlers.

A rendering world builds up to six saved titles during snapshot restore,
retains unchanged labels and releases a label when its body disappears.
Collision-only authorities keep the body and metadata without drawing.
The [before](../reports/coop_gameplay/s06_sign_before/20261212T083629Z/run.json) and [after](../reports/coop_gameplay/s06_sign_after/20261212T083759Z/run.json)
rendered controls matched bounds and SHA-256 of mesh arrays for all
three titles. [Five new failures](../reports/coop_gameplay/s06_sign_red/20261212T083719Z/run.json) preceded the
fix. All 24 sign checks now pass.

| Title | Restore before → after ms | First admission before → after ms | Reentry before → after ms |
|---|---:|---:|---:|
| Coldwater | 0.030 → 63.914 | 94.629 → 0.239 | 0.699 → 0.145 |
| Dunvale | 0.026 → 5.483 | 6.203 → 0.087 | 0.444 → 0.058 |
| Ravenhill | 0.021 → 2.697 | 3.626 → 0.078 | 0.281 → 0.041 |

The first title includes cold font work. This **moves work into loading**.
The previous sub-30 s join results predate these changes. Measure both
loading and traversal in the next multiplayer run.

#### What still consumes the frame

The [render trace](../reports/checks/20261212T082229141010Z/run.json) retained 96 matched marker samples.
The largest measured GPU span was 11.732 ms. For the 39.303 and 37.678 ms
frames, GPU spans were 7.736 and 7.540 ms. CPU gaps from `Setup 3D Scene`
to `Setup Sky` were 8.028 and 7.853 ms respectively. Both frames ran two
physics steps. Marker gaps can contain waits, and CPU and GPU work can
overlap. These data do not establish a GPU bottleneck or a reason to
replace Godot's renderer.

After both changes, the [first callback replay](../reports/checks/20261212T083811761288Z/run.json)
still took 31.874 ms on a frame with two physics steps. The next
diagnostic peaked at 40.550 ms, including 33.946 ms between the draw
markers. Timing probes add overhead. Capacity decisions use the
ordinary rows above. All 11,732 protected entries matched after each
walk. The lab reported RAM warnings. Process peak private commit ranged
from 4.40 to 4.56 GiB.

Drawing was the longest phase in 127 of 146 late frames across
the three ordinary repeats. The lab records all frames. Its detailed
render trace ranks 96 samples by draw duration, CPU gap or GPU span.
In the [first follow-up trace](../reports/checks/20261212T084914386795Z/run.json) that selection covered
only 27 of 153 late frames. The optional profiler now also keeps up to
512 compact records of late draws. The analyzer checks timestamps
against the original frame and rejects duplicate device or process
IDs. It exposes unmatched frames and overflow. Ordinary captures skip
both the GPU trace and model change signals.

| GPU diagnostic | Late frames | Matched | Unmatched | Also in top 96 | Median GPU ms | p95 GPU ms | Max GPU ms | Over 16.3934 ms on GPU |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| [A](../reports/checks/20261212T085227775120Z/run.json) | 122 | 122 | 0 | 29 | 6.987 | 8.869 | 9.851 | 0 |
| [B](../reports/checks/20261212T085429188192Z/run.json) | 134 | 134 | 0 | 48 | 6.808 | 8.859 | 9.588 | 0 |

256 late frames had matching GPU timings. 0 measured GPU spans exceeded 16.3934 ms. This leaves CPU work, waits and overlap to investigate.
The detailed and compact timings agreed on every shared frame.
Both runs had zero overflow. GPU spans exclude time outside the device
markers. A gap between CPU markers can include work, waiting and scheduling delays.

In run B, frame 3,045 took 38.022 ms. The interval from Update Occlusion
Buffer to Update Visibility Dependencies took 27.019 ms. The measured
GPU span was 8.259 ms. Drawing took 31.902 ms and 12.04 million main-thread
cycles, compared with medians of 5.274 ms and 11.02 million cycles across
the five frames on either side. Run A's largest CPU gap was 8.366 ms
at a directional light cascade. A longer draw did not consistently
require proportionally more main-thread cycles. Check thread scheduling
and synchronization before changing occlusion, lighting or visibility.
These counters cannot distinguish waits from changes in clock speed.

The 18 walking lab checks include incomplete coverage and invalid
timestamp controls. All 11 cooperative gameplay tool tests passed.

Attribute CPU scene setup and draw waits on late frames. Repeat at full quality during interaction, cold join and multiplayer movement, including placement and observer confirmation. Custom rendering remains optional and off by default.

### CPU scheduling and rendering waits

**December 12 · Working tree, strict performance checks failed.**
The three ordinary repeats averaged 101.51, 102.65 and 98.22 FPS. Worst intervals were 24.286, 22.757 and 33.734 ms. No quality, draw distance or renderer changes.
The following walks start at the same saved position on the island. Terrain and
actor demand can differ between runs. The ordinary rows use full
1920×1080 at native scale and uncapped presentation. Counts include
every process frame in each 30 s walk.

| Ordinary walk | Frames | Avg FPS | p95 ms | p99 ms | Worst ms | Over 16.3934 ms | Over 16.6667 ms | Over 13.1148 ms |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| [Before](../reports/checks/20261212T090016242996Z/run.json) | 2,901 | 96.65 | 14.610 | 17.688 | 31.407 | 64 (2.21%) | 52 | 304 |
| [Simulation deadline, rejected](../reports/checks/20261212T090752215947Z/run.json) | 2,932 | 97.66 | 14.306 | 17.924 | 23.471 | 65 (2.22%) | 60 | 271 |
| [First refill, superseded](../reports/checks/20261212T091401874190Z/run.json) | 2,992 | 99.66 | 14.265 | 17.625 | 28.068 | 49 (1.64%) | 42 | 269 |
| [Guarded refill A](../reports/checks/20261212T091843865274Z/run.json) | 3,047 | 101.51 | 13.937 | 16.882 | 24.286 | 37 (1.21%) | 35 | 226 |
| [Guarded refill B](../reports/checks/20261212T092302595493Z/run.json) | 3,081 | 102.65 | 13.436 | 15.983 | 22.757 | 24 (0.78%) | 21 | 193 |
| [Refill removed for comparison](../reports/checks/20261212T093040541456Z/run.json) | 2,999 | 99.92 | 14.176 | 17.805 | 27.369 | 51 (1.70%) | 42 | 256 |
| [Reduced physics-frame allowance, rejected](../reports/checks/20261212T094011314770Z/run.json) | 2,907 | 96.84 | 14.937 | 19.560 | 28.843 | 83 (2.86%) | 72 | 327 |
| [Guarded refill C](../reports/checks/20261212T094309801668Z/run.json) | 2,948 | 98.22 | 14.698 | 19.039 | 33.734 | 82 (2.78%) | 71 | 301 |

**Scheduling.** The previous planner admitted up to four waiting mesh
jobs per pass. During ordinary stationary play the worker could finish
before the next 100 ms pass. When the main thread has finished publishing
and no mesh remains in flight, it can now submit more missing keys from
that same native priority list. This remains a provisional change. The four-job limit, foreground priorities,
geometry and coverage rules stay in force. Motion, a different focus,
reload, edits and the next planning tick discard unused requests.
The [new regression](../reports/coop_gameplay/s06_cadence_refill_edge_red/20261212T091552Z/run.json) caught a tile
that finished between planning and refill. Refill now skips resident keys.
The [final controls](../reports/coop_gameplay/s06_cadence_sched_restored/20261212T094212Z/run.json) pass 850 assertions
including navigation residency and distant views.

The first alternative cut background staging according to time spent
since the first physics tick. The check suite passed after the change,
but the diagnostic had 102 late frames compared with 67 before. The
ordinary run still had 65 late frames. This approach was removed.
Different starting coverage limits the attribution of these results.

| Diagnostic | Active leaves start → end | Completed meshes | Collision pieces | Staging peak / outstanding at end | Staging ms | Attached ms within staging | Late frames |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Before](../reports/checks/20261212T090345489442Z/run.json) | 320 → 432 | 336 | 437 | 2 / 0 | 280.79 | 183.06 | 67 / 2,888 |
| [Deadline](../reports/checks/20261212T090608533032Z/run.json) | 240 → 464 | 424 | 550 | 3 / 0 | 390.49 | 247.53 | 102 / 2,843 |
| [First refill](../reports/checks/20261212T091218860353Z/run.json) | 240 → 432 | 416 | 533 | 3 / 0 | 376.48 | 238.15 | 91 / 2,852 |
| [Guarded refill](../reports/checks/20261212T091645123795Z/run.json) | 320 → 464 | 352 | 462 | 3 / 0 | 289.70 | 189.77 | 33 / 3,054 |
| [GPU trace A](../reports/checks/20261212T092029099567Z/run.json) | 240 → 432 | 408 | 525 | 3 / 0 | 346.74 | 218.12 | 83 / 2,834 |
| [GPU trace B](../reports/checks/20261212T093353416095Z/run.json) | 240 → 464 | 432 | 558 | 3 / 0 | 379.15 | 239.05 | 128 / 2,709 |
| [Reduced physics-frame allowance](../reports/checks/20261212T093831185541Z/run.json) | 320 → 464 | 348 | 458 | 3 / 0 | 310.05 | 201.91 | 73 / 2,917 |

The guarded diagnostic submitted 16 stationary jobs before movement.
Neither GPU trace used a refill. Across three ordinary walks
143 of 9,076 frames (1.58%) exceeded 16.3934 ms. The two controls
without refill missed 115 of 5,900. Run C had more late frames than either control. These runs do not establish a reliable speedup. Timings
with diagnostics enabled do not qualify performance.

In the before, guarded and two GPU diagnostics, terrain staging of
at least 1 ms coincided with 109 late frames in 407 intervals with
physics and 2 in 116 without. A second experiment reduced ordinary
staging for at most two physics ticks after a frame without a tick.
It preserved loading, urgent work and full queues. The [experiment
checks](../reports/coop_gameplay/s06_cadence_sched_step/20261212T093812Z/run.json) passed 857 assertions, but the
diagnostic missed 73 frames and the ordinary run missed 83 with
a p99 of 19.560 ms. The rule and its bookkeeping were removed.

#### Separating long waits from additional CPU work

For each late frame matched to the device by CPU timestamps, the
analyzer compares drawing against the median of nearby frames. It
requires at least five neighbors within ten frames either side,
positive cycle counts and draw-call and primitive counts within 5%.
Those counts are delayed workload indicators. A slow draw took at
least 2 ms longer than its local median. Counts with missing controls
remain outside that comparison and still count toward the frame limit.

| Render trace | Matched late | Comparable | Slow draws | CPU cycles >1.30× | >1.10 to 1.30× | ≤1.10× | Max GPU ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Prior A](../reports/checks/20261212T085227775120Z/run.json) | 122 | 122 | 66 | 64 | 1 | 1 | 9.851 |
| [Prior B](../reports/checks/20261212T085429188192Z/run.json) | 134 | 134 | 74 | 66 | 7 | 1 | 9.588 |
| [Refill A](../reports/checks/20261212T092029099567Z/run.json) | 83 | 83 | 50 | 49 | 1 | 0 | 8.634 |
| [Refill B](../reports/checks/20261212T093353416095Z/run.json) | 128 | 128 | 57 | 50 | 6 | 1 | 9.648 |

Across the four traces, 229 of 247 slow draws used more than
30% extra main-thread cycles. Three used at most 10% more. The
largest GPU span among 467 matched late frames was 9.851 ms.
CPU cycles can include spinning. A low cycle count alone cannot
identify a wait or rule out clock changes. The analysis runs after
Godot exits. The optional terrain counters are off in ordinary play.

Among those 229 draws, the longest gap between CPU markers was in the
depth prepass in 93 cases, scene setup in 61, shadow submission in 46
and the opaque pass in 25. These are marker boundaries. They do not
measure time waiting for a particular worker. Check the submission
cost of unchanged geometry across depth, opaque and shadow passes
before considering changes to what gets drawn.

The analyzer splits the measured draw interval into time before,
inside and after the device markers, using CPU timestamps throughout.
The 113 frames retained in both compact and detailed traces agree.
Each maximum can refer to a different frame.

| Render trace | Before max ms | Inside max ms | After p95 ms | After max ms | After alone exceeded 16.3934 ms |
|---|---:|---:|---:|---:|---:|
| Prior A | 0.038 | 12.244 | 3.128 | 4.040 | 0 |
| Prior B | 0.114 | 30.538 | 3.605 | 5.122 | 0 |
| Refill A | 0.017 | 11.473 | 2.911 | 3.578 | 0 |
| Refill B | 0.058 | 9.753 | 2.923 | 27.688 | 1 |

Refill B frame 4,455 spent 31.070 ms drawing with 0.007 ms before,
3.375 ms inside and 27.688 ms after the markers. Main-thread cycles
were 1.01× the peer median. The GPU span was 7.410 ms. This single
long tail differs from the earlier occlusion spike inside the
markers. Both deserve separate checks for preemption or waiting.
Neither can be assigned to the GPU from elapsed time alone. All 20
walking analysis tests and 11 cooperative gameplay tool tests passed.

#### Interaction controls

| Walk and interact | Result | X, Z before mining | Terrain hits | Explosions | Late / frames | p99 ms | Worst ms |
|---|---|---|---:|---:|---:|---:|---:|
| [Saved position, refill](../reports/checks/20261212T092448022332Z/run.json) | Invalid | 675.35, 888.44 | 0 | 0 | 240 / 5,284 | 18.896 | 30.162 |
| [Saved position, refill removed](../reports/checks/20261212T092746557518Z/run.json) | Valid | 682.04, 888.42 | 5 | 1 | 193 / 5,197 | 23.532 | 913.757 |
| [Outdoor, refill](../reports/checks/20261212T093541930291Z/run.json) | Valid | 1811.85, 1776.26 | 5 | 1 | 95 / 8,260 | 16.756 | 33.538 |
| [Saved position, refill restored](../reports/checks/20261212T094448590958Z/run.json) | Invalid | 675.34, 888.49 | 0 | 0 | 436 / 5,026 | 21.774 | 39.433 |

Both saved-position runs with refill reached the same stone boulder
within 6 cm. Each recorded five cover contacts and no terrain change.
The game rejected placement on uneven ground. The control with refill
removed followed the same inputs but started mining about 6.7 m away.
It recorded a 913.757 ms stall about two seconds into walking,
before interaction. Process to draw took
901.522 ms. The next frame took 450.011 ms. No focus change was
recorded. The ordinary trace does not identify a blocking function.
The outdoor control completed the interactions on the same island
with a different start. No interaction run passed the frame limit.
Replay the saved route with a consistent endpoint before attributing
any interaction difference to scheduling.

All 11,732 protected entries matched after each run. The RAM warnings
and the existing `general_world.png` export warning remain. Repeat the
cold join, shared movement with two clients and physical two-computer
validation on the same candidate. The earlier loading times do not
cover these scheduling changes.

### Experiment order and adoption rules

1. **Measure the critical path.** Repeat the same saved-position route with
   ordinary rendering, identical world, resolution, quality, driver, native
   build and camera. Correlate post-draw intervals with completed GPU frame
   IDs, callback/physics counts, player replay, terrain faults, draw calls,
   triangles, changed upload bytes, resource retirements and peak private
   RAM and VRAM. Keep detailed recording opt-in. Repeat with it off. A
   one-PC host plus client is a contention test. Repeat on separate PCs.
2. **Use native Godot facilities first.** For CPU spikes, trace duplicated
   readiness and replay work, check invalidation on edits, and reuse
   revision-stable results. For draw submission, measure spatial grouping,
   conservative bounds, mesh LOD, shadow submissions and changed instance
   ranges. Fix existing near/far material eligibility before attributing
   speedups to a renderer that may have fallen back. For GPU-bound views,
   separate shading and overdraw from uploads using matched views.
3. **Isolate custom paths.** Each experimental backend needs an explicit
   independent opt-in, default off. Require device capability and budget
   checks, clean disable/re-enable and teardown, and an immediate fallback
   to ordinary draw ownership if unsupported, over budget or stale. Keep
   old geometry until the new path is complete. No second authoritative
   simulation, forced engine fork or required compute device.
4. **Prove the result.** Compare repeated reference/candidate/reference
   routes under travel, dense streets, forest, water, interiors, zoom,
   mining, explosions, save/reload and multiplayer correction. Check
   silhouettes, shadows, materials, seams, appearing or missing objects,
   edit visibility and handoff both ways. Inspect paired images and motion
   before visual acceptance. Keep the existing memory budgets below and
   measure idle cost. A win that depends on reduced detail, draw distance,
   actors, physics or hiding slow frames fails qualification.

## Required architecture

- One canonical editable world. Far meshes are derived views, never separate
  terrain, non-destructible replacement buildings or authoritative entities.
- Separate view detail from physics, interaction and navigation residency.
  Zoom must not hydrate the entire world into live bodies or editable regions.
- Native bounded selection, hysteresis, old coverage until replacements are ready,
  immutable worker inputs and revision-checked publication. No main-thread waits
  for streaming work during normal movement.
- Persist/cache canonical versioned identities; invalidate only changed owners.
  Explicit failure and resource ceilings, not silently missing silhouettes.
- Versioned module contracts. Native/compute implementations may change behind
  them; save identity, readiness and mutation rules remain host-owned.
- Keep the 4 GiB GPU, provisional 6 GiB private RAM, 5 GB distribution and 3 GiB
  terrain-cache targets. A higher view does not lift these ceilings.

## Implemented foundation

- Native terrain planner accepts an independent render position/projection scale;
  existing physical/travel/interaction requests and activation priority remain.
  All 64 root regions stay requested, and incomplete refinements retain old cuts.
- Actual coverage is now a play gate: all 64 roots must have published geometry.
  Missing coverage takes precedence over optional refinement after local physical
  activation. Coarse 64 m owners drop only nonexistent internal slab boundaries;
  exact outer seams, excavations and fine collision remain protected. Derived
  cache version changes without migrating canonical world data. See issue evidence.
- ESC → Player → optional World overview preview: collision-swept orbit camera,
  exponential wheel zoom, 3.4–1800 m; movement still controls the real player.
  No remote editing. Camera-specific atmosphere avoids distant fog washout without
  changing the normal environment. Existing third-person view remains available.
- Natural tree ownership now covers all 1,024 world owners before play. Stable
  identities use the existing native pixel LOD selection and 12-triangle far tier,
  with at least 3,500 m visual range; the host's coverage bounds extend it in 512 m
  bands when an edge/outside-world view needs more, before the shader fade band.
  Trunk bodies remain bounded to 256 within 96 m of the
  physical player. Movement no longer evicts or resamples accepted forest owners.
- Native surface pages use the existing checked, quota-controlled binary cache.
  Keys include exact candidate coordinates and local terrain dependencies; unrelated
  edits reuse them, local edits invalidate them, active input bypasses optional disk
  work. At most two surface requests are in flight and eight owners admitted per
  frame. Harvest and per-root edit exclusions remain authoritative.
- Prior native building horizon (`083917a7`) supplies real, compacted, destructible
  block geometry across the saved world without loading its far editable regions.
- Natural boulders now have independent whole-world ownership, native near/far
  fracture tiers and complementary shader blending. The active render camera is
  separate from player-local collision and grass focus. Existing harvesting,
  support removal, damage and save identities remain shared. Forest and boulder
  support probes share bounded cached requests instead of duplicating dispatch.
- Forest exclusion now uses native read-only archived occupancy, not whole unloaded
  building regions. Worker-decoded column masks and compound-model BVHs share the
  existing bounded archive reader; a 32 MiB / 256-page LRU admits at most two reads.
  Missing pages retain the previous accepted forest; no far physics or editable
  record hydration. Direct construction checks remain fail-closed.
- Explicit trusted module registry and independent vehicle adapters, typed binary
  fleet state and per-kind parked rendering: [vehicle API](VEHICLE_PACKS.md).
- Native parked-vehicle horizon retains all known fleet records in 256 m cells,
  with 128-instance pages and existing imported geometry LODs. Changed identities
  drive bounded uploads; near/body handoff publishes complementary ownership in
  the same frame. Physics remains local, far shadows are disabled. Known saved
  prototypes/coverage are part of the play gate, including never-near vehicles.
- Ranger's far prototype now consolidates its 32 source parts into one opaque
  material group offline. Exact base attributes/topology and all distinct imported
  LOD thresholds are retained in a checked binary resource, refreshed before
  export. Near/physics meshes remain unchanged. The optional adapter hook keeps
  original parts for other providers; no gameplay GPU readback/rebake is added.
- Saved-world static models now have one native persistent visual owner, independent
  of nearby editable records and physics. Exact archived transforms feed 256-instance
  pages sharing original mesh/material/imported LODs, with no distance eviction.
  Native authoring, doors, prefab attachments, undo and reset update that owner.
  The paged-world play gate requires all registered model visuals; nonpaged temporary
  scenes retain their existing local renderer and readiness checks.
- Generation verification uses the native occupied-region index rather than
  serializing the full resident world plus scanning 4,096 possible regions.
  Existing digests remain identical for the previous generated-world domain.

## Open milestones / return criteria

1. **Forest continuity and medium objects.** Exact read-only far exclusion pages
   replace the unloaded-region shortcut. Native debug/release fixtures cover
   same-region openings, negative boundaries, transforms, incremental admission,
   edits, cancellation and pressure (100,000 model instances / 270 sparse owners).
   The populated installed world retains all 8,742 tree identities through actual
   block-region admission/retirement, reload, harvesting and excavation. This is
   parity with resident occupied cells/proxy AABBs, not exact mesh intersections.
   Dense mixed model-streaming/water-change endurance, visual transitions and
   arbitrary oversized query batches remain unqualified. Repeated teardown exposed
   a retained exclusion payload in the worker-to-query handoff. That path now uses
   owned native data instead of a Godot object inside a cross-thread Variant.
   Twenty-four cancellation/consumption cycles per native configuration and two
   consecutive installed cold/warm runs release all pages without ObjectDB warnings;
   this does not qualify arbitrary mixed-world lifetime endurance.
   Boulders and registered static props now have independent far representations;
   other medium vegetation and mixed streaming qualification remain.
2. **Seamless terrain/mesh transitions.** The large grey patches were mostly
   absent geometry, not simply bad transition surfaces: only 37/64 roots existed
   after 30 seconds in the previous fixture. Whole-world readiness and cheaper
   coarse owners address that demonstrated failure. Continuous transition quality,
   dense edited-world budgets and physical held-input/endurance still require
   qualification. Requires a compatible volumetric
   transition solution (including edited caves), not a heightmap covering edits.
   Require continuous zoom/orbit recordings, seam/error checks, and user review.
3. **Medium props/vehicles.** The archived model primitive is now connected to the
   main saved-world renderer. One native owner replaces the duplicate near/far
   handoff: canonical admission/retirement does not republish unchanged visuals.
   Default work is 1,024 records/two uploads per tick, with a cooperative 1.5 ms
   target, two retained archive payload slots and a 128 MiB planning budget.
   Budget pressure is explicit and removals can recover it. The charge is not a
   total engine/mesh/GPU allocator cap. Resets and destruction are not fully sliced.
   Native debug/release pressure covers 100,000 records in 391 pages, 4.8 MB of GPU
   transforms; normal worker lifecycle checks cover save/reload/reset and a fresh
   scene. The populated fixture represents all 660 props in 203 pages, including
   a table 997 m from the physical player, without far gameplay hydration.
   Original meshes without imported LODs remain unsimplified. Dense real-prototype
   cost, continuous physical travel/zoom, shadow transitions and long mixed-edit
   lifetime still require qualification. See `model-horizon-verification.json`;
   prior primitive checks remain in `model-render-pages-verification.json`.
   Parked vehicles now retain world-wide render ownership; debug/release
   native pressure and installed four-Ranger loading/handoff checks pass. The
   65,536-record test uses one box, not 65,536 full cars. Ranger's far prototype
   is now consolidated from 32 parts to one; a same-process actual-car A/B retains
   4,096 instances with 64 rather than 2,048 draw calls, and 0.375 rather than
   12 MiB transform capacity. This is not total GPU memory: the shared derived
   mesh adds its own fixed cost. Near handoff bursts, mixed-world GPU cost and
   shadow/geometry transition continuity still require qualification. Return with
   full-prototype pressure, continuous drive/zoom evidence and sampled budgets
   before claiming cheap seamless fleets. No automatic custom-pack LOD baker.
   Isolated actual-car baseline now covers 64/1,024/4,096 Rangers: the 4,096-car
   overview costs 2,048 draw calls, GPU/render-CPU p95 4.96/3.48 ms; a close
   1,024-car frame reaches 76.60 ms. Not populated-world performance acceptance.
   The first consolidation candidate regressed GPU work by double-applying local
   scale to LOD thresholds; it was rejected. The corrected baker keeps the
   MultiMesh parent-scale policy and all distinct imported thresholds. Evidence,
   rejected runs and final packaged comparisons are retained in the issue's
   `vehicle-consolidation-verification.json`; no universal GPU speedup claim.
   Qualify remaining exact lightweight prop tiers before advertising all
   medium/large objects at arbitrary distance. Boulders no longer
   share local grass ownership. The earlier 100 km/h sweep reported up to eight near
   and 33 visible ground owners missing; grass continuity remains unresolved.
   The 2026-10-30 follow-up removes false whole-cover invalidation from unchanged
   block/model paging. A matched 160 km/h sweep now has zero missing near owners,
   but outer owners still arrive late and frame p95 is above 16.67 ms. This fixes
   an ownership error, not complete delivery/transition performance; see the
   vegetation issue's residency comparison and retained regressions.
   Extend independent medium-object visibility without expanding full grass/physics globally.
   Measure dense worlds and require continuous driving/zoom/edit/reload evidence.
4. **General module host.** Vehicle providers and a narrow data-only
   [door-content contract](DOOR_CONTENT.md) are integrated. Generator,
   biome, terrain, vegetation and other service providers, dependency negotiation,
   migrations and native-pack deployment are not implemented. Reuse host ownership
   and version/cache identities when adding them; no arbitrary automatic code scan.
5. **Generation/loading architecture.** Indexed verification is one measured
   improvement, not a pipeline rewrite. Existing native baking/worker stages remain.
   Next: cold creation → save → first play traces, parallel task dependencies and
   versioned derived-asset publication/cancellation. Require whole-workflow timings,
   determinism, unchanged save bytes and no new cursor capture.
6. **Qualification.** Dense cities, maximum terrain edits, long-session travel,
   4 GiB hardware, high-refresh/4K, camera sweeps near unloaded geometry and custom
   vehicle movement envelopes remain open. Microbenchmarks and one fixture cannot
   establish perfect frame times, universal LOD continuity or visual acceptance.

The overview camera is intentionally opt-in until these gaps are addressed; natural
forest, boulder, registered static-prop and known parked-vehicle coverage are enabled
in ordinary paged world launches. Continue with medium-object
coverage and transition qualification; do not close
this contract because the current engineering tests pass.
