# FPS / overview rendering and modular runtime

Status: **partial implementation; the requested whole-project overhaul is open**.
2026-10-30. Preserve authored/save data; improve representation, not world rules.

## Active frame budget and distance

**Open · 2026-12-12.** Keep the current Godot renderer as the reference.
The active target is 61 FPS, at most 16.3934 ms per frame. Follow the
[walking lab contract](../issues/runtime-performance/WALKING_LAB.md#acceptance-contract)
for the stricter uncapped capacity check of 13.1148 ms with 20% headroom,
retaining every frame. Report worst interval, p95, p99, counts over
16.3934 and 16.6667 ms, and any missing samples. Test capped pacing and
desktop presentation separately. An inactive 15 FPS window is an optional
preference, off by default. Keep the simulation and transport running.
Report join time separately from the active frame budget.

### Last World and spawn on Wild Forest

**12 December 2026 · Uncommitted.** The player reported a minute to load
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
