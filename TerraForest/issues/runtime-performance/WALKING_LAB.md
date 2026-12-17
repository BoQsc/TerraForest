# Walking performance lab — updated 2026-12-14

Status: **scoped native optimizations tested; overall qualification still fails**. User requested systemic resolution of every
walking drop below 60 FPS, with 61 FPS and headroom. The human-approved vegetation
snapshot is `dd5accbb`; this investigation does not reduce nearby detail, lighting,
population, physics, streaming or view distance. The user authorized committing
and pushing the historical 2026-11-28 checkpoint; normal-desktop and human
performance validation remain open.

## Settlement turn in Wild Forest

14 December 2026. **Open.** Run from TerraForest with the existing save.
This is a supplementary stress test near the recorded slowdown. Keep the
[standard routes and acceptance checks](../../docs/FRAME_HEADROOM.md#delivery-order-and-return-criteria)
for adoption.

```powershell
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --settlement-turn
```

The six physical sprint legs run unchanged. Back up another 10 m using
ordinary controls and turn through 360 degrees in eight seconds at eye
level. All frames count, including the return. A blocked return, missed
leg, incomplete turn or short turn invalidates the run. The world is
temporary in memory. Exit status 2 means valid coverage with missed
frame budgets. The receipt includes one-second GPU clock samples where
supported. Use `--sample-clocks` separately to collect those on the original
routes. They do not measure CPU frequency.

The [instrumented turn](../../reports/checks/20261214T122556586612Z/run.json)
reached X 1108.56, Z 1106.61. Its busiest 60 frames averaged 6,703 draw
calls and the peak was 7,170. The earlier player sample averaged 7,192
over its slowest 60 near X 1107, Z 1110. The turn covers a similar view
with different movement, residents and pacing. The slowest 60 frames of
the instrumented turn averaged 56.07 FPS. On the preceding sprint the
longest interval was 68.230 ms, including 66.46 ms drawing with no
physics tick. The draw used 15.31 million main-thread cycles versus
18.42 million at the median across the route. None of the delayed GPU
times exceeded 20 ms. Inspect renderer waits and scheduling before
attributing this hitch to graphics work. GPU and CPU samples overlap.

### Repeated turns and straight travel

14 December 2026. **Open.** Replace `--settlement-turn` above with
`--turn-sweeps` for four eight-second turns in alternating directions.
Add `--render-gpu-stages --quiet-render-profile` for attribution only.
Validate the 10 m return, direction, duration, rotation, continuity and
position. Keep simulation and lighting active throughout movement.
Each device sample must fit inside the original draw on the CPU clock.
Count missing device samples separately. The profiler adds work and
its timings cannot qualify gameplay.

| Four-turn diagnostic | Turn frames matched | Longest final split to first light | Longest combined light CPU time | Missed 61 on entire route | GPU MHz min / median / max |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Default](../../reports/checks/20261214T133602132144Z/run.json) | 1,850 of 1,851 | 1.035 ms | 1.543 ms | 1,789 of 3,755 | 810 / 1,245 / 1,620 |
| [Eight workers](../../reports/checks/20261214T134133387426Z/run.json) | 1,846 of 1,847 | 0.951 ms | 1.829 ms | 1,980 of 3,747 | 990 / 1,267.5 / 1,620 |

Neither run repeated the earlier 23.683 or 25.042 ms interval while
turning. All matched turns had four local light sections per frame. The default
run did record 17.165 ms in the same interval on frame 2406, **1.52 s
into straight travel**, with 21.77 million draw cycles and a separate
15.239 ms GPU span. A turn is unnecessary for this symptom. The markers
do not establish the cause. The final draw of each route had
no completed query in the recording.

The temporary eight-worker setting loaded and was removed. Its p99
improved from 27.542 to 25.304 ms while misses increased. Both clock
ranges exceeded 10%. Retain the normal pool. On the default run 783 of
the 1,789 late draws had GPU spans over 16.3934 ms. Of the 96 retained
long frames, 95 had such GPU spans. Within those 95 the median opaque
pass gap was 8.12 ms and point shadows took 7.27 ms. These are selected
extremes. CPU intervals and GPU spans overlap. Median recording overhead
was 1.022 ms in the default diagnostic and 1.117 ms with eight workers.

The [next replay](../../reports/checks/20261214T134548640854Z/run.json)
hit 20.443 ms between the same two markers, 34.48 seconds into the
route at yaw 5.14 radians. Frame 4737 had 21.31 million draw cycles
and a 13.700 ms GPU span. Across captures the pauses occurred at
different angles and elapsed times. Compare per-worker scheduling
and time spent updating meshes at the actual wait before another
scheduler change.

### Local shadow costs

Run the original settlement command with `--shadow-owners`,
`--render-gpu-stages` and `--quiet-render-profile`. Only after the
movement recording ends, freeze the scene and temporarily remove one
group from shadow casting at a time. Take 24 samples after 12 warmup
frames in each window. Restore the group before the next reference.
Check all reference pixels and the number of draws and primitives on
both sides. Missing pass markers have no duration. A matching image
after restoration alone cannot establish equal submitted work.

| Frozen window | Point shadows before / without structure casters / restored, ms | Draws before / without / restored | Primitives before / without / restored |
| --- | ---: | ---: | ---: |
| [First](../../reports/checks/20261214T134548640854Z/run.json) | 3.471 / 0.854 / 3.118 | 4,523 / 3,382 / 4,523 | 3,841,358 / 2,606,721 / 3,841,358 |
| [Repeat](../../reports/checks/20261214T134926495559Z/run.json) | 3.022 / 0.855 / 3.169 | 4,514 / 3,373 / 4,514 | 3,823,092 / 2,588,455 / 3,823,092 |

The two structure controls restored counts and pixels. Submission
counts cover the entire scene, including the sun. The reference
GPU clocks varied. These controls identify expensive work without
establishing a gameplay gain. Keep all shadows in play.

The first version could expose shadow-only objects when suppressing
their shadows. The repeat hid those objects during the corresponding
control. On both runs the combined ground cover and tree controls
failed to restore draw counts even though restored pixels matched.
Exclude those controls. In the repeat each of nine individual ground
cover controls restored its reference and none alone eliminated the
point shadow pass. The [engine can request another shadow update for
animated casters](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_scene_cull.cpp#L3313-L3324).
A still camera does not imply static shadows.

### Restricting local shadow submissions by light range

**Local reproduction for the 14 December trials.** These commands
need the retained, uncommitted versions of `tools/run_walking_lab.py`
and `tests/walking_performance.gd`. The last also needs the local
`addons/vegetation/canopy_shadows.gd` control. All three are disabled
in ordinary play. Mixed results still block promotion.

Run each separately from `TerraForest/`. The first repeats the frozen
comparison and eight additional views. The second builds the light
lists during the first turn and compares four live turns. The third
selects [tree-shadow texture reuse](#tree-shadow-mask-at-the-16-m-crossing)
on its own sprint.

```powershell
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --light-clip
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --live-lights ABBA
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --canopy-path reuse
```

The local option parser and command builder reproduce the settings
recorded in the [frozen](../../reports/checks/20261214T135549597196Z/run.json),
[live](../../reports/checks/20261214T140203009291Z/run.json) and
[mask](../../reports/checks/20261214T125604553349Z/run.json) receipts.
The measurements below are from those original runs.

14 December 2026. **Experimental, outside normal gameplay.** Four
lights in the settlement had an 8 m reach. A prop group can intersect
a light while some of its member meshes are entirely outside it.
Two local tests retained the ordinary color pass and sun geometry.
For the tested static groups, each light received shadow instances
from its own list. Use the original world transforms, group bounds,
materials and LOD bias. Group bounds alone are insufficient to
reject individual props. The tests added 0.5 m to each light radius.

The [box trial](../../reports/checks/20261214T135324561396Z/run.json)
retained 748 of 1,448 instance and light pairs and submitted 70,736
fewer primitives. Its nine frozen windows matched the reference
pixels. The [sphere trial](../../reports/checks/20261214T135549597196Z/run.json)
used the nearest point of each transformed mesh box to the light
and shared identical filtered buffers. It retained 410 of the 1,448
pairs. The 40 affected groups used 82 shadow nodes and 16,944 bytes
of transform data. This excludes node, resource and driver overhead.

| Sphere trial, 24 frames per window | Full | Filtered |
| --- | ---: | ---: |
| Scene draws | 4,545 | 4,457 |
| Scene primitives | 3,845,580 | 3,655,204 |
| Point shadow GPU time in successive windows, median ms | 2.615 / 3.704 / 3.713 / 3.515 / 3.717 | 1.824 / 1.885 / 1.889 / 1.888 |
| Entire GPU span, median ms | 14.357 / 18.642 / 19.312 / 18.871 / 19.972 | 17.456 / 17.676 / 18.062 / 17.334 |

The order was full, filtered, filtered, full, filtered, full, full,
filtered, full. All nine frozen images matched. Eight more camera
angles, including 8.60, 8.74 and 5.14 radians, each matched both
with filtering and after restoration. These stills do not establish
moving parity. The two gameplay recordings before the frozen tests
missed 1,080 of 2,332 and 1,192 of 2,313 frames respectively. Neither
used the filtered lists during play. Variable clocks and RAM warnings
remain. Even the filtered windows exceeded 16.3934 ms at the median.

#### Live turns with fixed light positions

Two temporary diagnostics alternated the original renderer (A) with
the filtered lists (B) in order A, B, B, A. Each mode covers both
directions. The six legs and return used the ordinary renderer.
Simulation continued throughout. At the end of each turn check the
light positions and ranges, and the affected prop groups' transforms,
mesh identities, shadow flags and transform buffers. These boundary
checks cannot detect transient changes between checks. All frames
count, including preparation. The per-frame GPU monitor is delayed.
The live tests ran without the per-pass GPU profiler.

| Preparation and turn | Mode | Missed 61 / frames | Slowest 60 FPS | p99 / worst ms | Median GPU MHz |
| --- | --- | ---: | ---: | ---: | ---: |
| [Synchronous](../../reports/checks/20261214T135843362814Z/run.json) 1 | A | 115 / 515 | 59.00 | 22.52 / 42.81 | 1,462.5 |
| 2 | B | 167 / 498 | 48.15 | 23.96 / 25.70 | 1,260 |
| 3 | B | 105 / 521 | 58.96 | 20.50 / 24.86 | 1,260 |
| 4 | A | 147 / 520 | 56.12 | 20.24 / 29.09 | 1,485 |
| [Incremental](../../reports/checks/20261214T140203009291Z/run.json) 1 | A | 42 / 550 | 61.99 | 18.63 / 24.39 | 1,440 |
| 2 | B | 88 / 550 | 54.89 | 20.24 / 23.23 | 1,267.5 |
| 3 | B | 92 / 527 | 60.23 | 19.76 / 34.86 | 1,215 |
| 4 | A | 49 / 551 | 61.22 | 18.69 / 20.34 | 1,470 |

Both sequences retained the same 410 pairs, 40 groups and 82 nodes.
The synchronous build took 21.286 ms in the first A turn. The first
frame there lasted 42.806 ms, so the baseline was also charged for
trial setup. The repeat limited the light search to the sun, flashlight
and resident light pool, walked structure nodes incrementally, reused
the captured transforms and prepared lists during the first A turn.
Total preparation took 8.676 ms across 46 slices, median 0.168 ms,
maximum 0.273 ms. The nominal 0.160 ms slice target is a check
between nodes, so an individual node can overrun it. The first interval
took 16.71 ms. No light or group changes were detected at turn boundaries.

**Do not adopt.** In the first replay B missed 272 of 1,019 frames
against 262 of 1,035 in A. In the repeat B missed 180 of 1,077 against
91 of 1,101 in A. The GPU ran slower during B, and the ordering was
the same in both runs. The extra work in A and variable clocks block
a causal comparison. Complete route misses were 965 of 4,189 and
713 of 4,301. Neither result qualifies 61 FPS. Both reported memory
warnings. The experimental scripts remain in the owned captures.
The restored controls above are local to the walking lab.

For another attempt, build lists from existing native placement
records during publication. Restore the original caster immediately on
any light, group, mask, transform, material or mesh change until a
fresh list is valid. Include retirement, streaming, appearance changes
and the cost of building and releasing lists. Verify live moving images,
turns, interactions and both required routes under matched conditions
before considering adoption. This reduces one source of GPU work in
the frozen test. The intermittent CPU wait remains open.

#### Verification with the ordinary renderer

The [combined replay](../../reports/checks/20261214T140541113094Z/run.json)
used `--turn-sweeps --render-gpu-stages --quiet-render-profile --shadow-owners`
after removing the worker and shadow trials. It matched 1,980 of 1,981 turn
frames with no overflow. On the fourth turn, frame 5956 at yaw 36.17 degrees
took 37.274 ms. The interval before the first local light was 16.902 ms.
The four light sections themselves totaled 0.501 ms. The independent GPU
span was 16.899 ms. The longest frame, 3917 on the sixth sprint leg, took
49.126 ms including 19.686 ms of physics callbacks and 17.336 ms drawing.
Investigate the long physics steps independently.

The engine completed 3,992 frames at full quality with 1,373 misses at 61.
All misses matched GPU samples. Of these, 585 GPU spans exceeded the budget.
Median recorder time was 1.024 ms, GPU clocks ranged from 780 to 1,470 MHz
and process memory reached the warning range at 4.32 GiB. This instrumented
run fails capacity. All 648 post-route samples were captured. The structure
control restored counts and pixels. The combined ground cover and tree
controls again failed count restoration and remain excluded.

The original Wild Forest save hash matched after testing. The startup
index check, 74 Python tests, [28 town sign checks](../../reports/checks/20261214T140426025068Z/console.log)
and [1,944 script compilations](../../reports/project_script_compilation/b015bf1c3eec65309d66ef254dc947fdec4111eef6f77a3a5109ce21827d2a9a/run.json)
passed. The temporary source worker control and filtered shadow list
trial were removed. The existing packaged diagnostics are unchanged.

### Tree-shadow mask at the 16 m crossing

14 December 2026. **Open.** At X 1108, crossing Z 1104 moved the
origin of the distant tree-shadow texture by 16 m. A 256 × 256 R8
image is published when the worker result agrees with the current
origin, vegetation revision and sun. The live path updates its pixels
and then assigns the same texture to the terrain shader again.
In the installed engine, [an image update](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/scene/resources/image_texture.cpp#L90-L102)
uses the existing handle. [Assigning a texture parameter](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_rd/storage_rd/material_storage.cpp#L2361-L2376)
queues a material update.

Use the settlement command with `--canopy-control`, `--render-gpu-stages`
and `--quiet-render-profile`. The control records which draw first saw
each new mask. After movement it freezes the scene and replays the
same pixels and region, changing which operations run. The two
numbers in each cell are median draw times from two 16-sample
windows in reverse order. Time is in milliseconds.

| Operations in addition to writing the region | Update draw | Following draw |
| --- | ---: | ---: |
| Upload and assign | 10.468 / 10.348 | 11.351 / 11.292 |
| Upload only | 7.540 / 7.440 | 7.494 / 7.650 |
| Assign only | 10.694 / 10.536 | 11.310 / 11.060 |
| Neither | 7.641 / 7.538 | 7.304 / 7.139 |

All eight [original windows](../../reports/checks/20261214T125022410504Z/run.json)
and eight [repeat windows](../../reports/checks/20261214T125225758114Z/run.json)
matched their frozen reference pixels. The isolated cost followed
the redundant assignment. Both movement runs crossed the boundary
six times. In the first, the largest CPU marker gap on all 12 affected
frames ran from scene setup to sky setup. All 12 missed the 61 FPS
budget. A local trial kept the existing binding if the material already
referenced that texture. It kept the worker, image uploads, origin, sun,
shadow range, sampling, publication checks and frequency unchanged.
The 12-frame median draw time fell from 12.41 to 8.25 ms and six
of the 12 frames were late. No late frame had scene setup as its
largest gap on the repeat. Total misses rose from 217 of 2,908 to
405 of 2,790 under profiling at unmatched clocks.

The original also recorded a second, independent 25.042 ms gap
in the directional split to first light interval during the camera
turn. Retest the turn separately from the six mask updates.

#### Full-quality movement

The ordinary-timing runs below retain every interval including those
outside the two-draw mask update window. Use the same physical sprint,
30 seconds uncapped, without the turn or renderer profiling. For the
apartment street, use `--start flats --building-front` in place of
`--start saved`. The masks changed six times at the save and 24 at the
apartments. The figures for each update include the following draw.
The table uses the midpoint median for the draw samples.

| Route and binding | FPS mean / slowest 60 | p95 / p99 / worst ms | Late 61 / 60 / reserve | Update draw median ms | Late during updates | GPU MHz min / median / max | Peak private GiB |
| --- | --- | --- | --- | ---: | --- | --- | ---: |
| [Saved original](../../reports/checks/20261214T125425316725Z/run.json) | 71.66 / 53.86 | 17.335 / 20.113 / 33.883 | 200 / 167 / 1,353 | 12.657 | 12 of 12 | 1,020 / 1,185 / 1,275 | 4.422 |
| [Saved reuse](../../reports/checks/20261214T125604553349Z/run.json) | 68.16 / 56.26 | 18.132 / 20.656 / 29.552 | 333 / 279 / 1,645 | 10.081 | 3 of 12 | 1,125 / 1,282.5 / 1,470 | 4.316 |
| [Apartment reuse](../../reports/checks/20261214T125741276334Z/run.json) | 87.85 / 68.61 | 14.783 / 16.578 / 20.848 | 34 / 26 / 448 | 5.626 | 1 of 48 | 975 / 1,432.5 / 1,725 | 4.498 |
| [Apartment original](../../reports/checks/20261214T125921441724Z/run.json) | 79.40 / 62.13 | 16.013 / 19.455 / 29.996 | 85 / 71 / 871 | 10.393 | 35 of 48 | 900 / 1,230 / 1,560 | 4.500 |

All four runs passed route and save integrity. Each reported a private
memory warning. The largest observed dedicated GPU allocation was 1.65 GiB.
Each GPU clock range exceeded 10%. The saved route also had more total
late frames with binding reuse. Do not treat the apartment gain as an
expected speedup. The isolated material cost is reproducible. Keep the
runtime trial local and disabled pending the [full comparison, memory,
interaction and visual checks](../../docs/FRAME_HEADROOM.md#delivery-order-and-return-criteria).

#### Shadow texture verification

[The first sequence](../../reports/checks/20261214T130121456970Z/run.json)
cycled four mask positions and camera directions without settling between
views. One image differed by up to 57 channel values despite matching
texture bytes. [Repeating the original first](../../reports/checks/20261214T130343564663Z/run.json)
changed the same view by up to 67 even between original passes.
Two comparisons to the second reference differed, one with each method.
All texture readbacks matched. Both runs failed and remain excluded
from performance comparisons. Immediate camera turns still need a
repeatable moving image reference.

[The settled comparison](../../reports/checks/20261214T130604135648Z/run.json)
held each camera angle and the prior mask for 12 draws before changing
the pixels and region. It read the first new frame at all four angles
in original, original, reuse, original, reuse order. All 20 textures
had their expected bytes. All 16 frame comparisons had zero pixel
error. Eight frozen cost windows also matched. This separates mask
publication from fast-turn image variation. It leaves continuous motion
and player visual approval open.

The same run matched all 866 late frames to renderer timestamps.
214 GPU spans exceeded the 61 FPS interval with GPU clocks ranging
from 900 to 1,485 MHz. The earlier reference at 2,355 to 2,520 MHz
had no such GPU spans among its 512 retained matches. These observations
were taken at different clocks with the profiler active. Preserve both
the CPU and GPU investigations.

The [local reuse repeat](../../reports/checks/20261214T130936626730Z/run.json)
also passed all 20 mask readbacks, 16 settled image comparisons and
eight frozen windows. It matched 1,388 of 1,389 late frames without
index overflow. Of those, 509 GPU spans exceeded the entire 61 FPS
interval. GPU clocks ranged from 930 to 1,530 MHz. All 12 mask-related
frames missed the target in both low-clock diagnostics. The largest
matched CPU gap on the repeat was 2.668 ms. The longest frame still
took 39.990 ms. These are profiled measurements with variable clocks.
The reduced CPU work alone did not deliver steady play.

### Visibility checks and renderer waits

14 December 2026. **Open.** Run the settlement command with
`--render-gpu-stages --quiet-render-profile` for a separate diagnostic.
The profiler changes the workload. Match the CPU timestamps of each
completed device frame to its original draw. The GPU clock is independent.
The renderer index now keeps up to 4,096 matched late draws within the
existing renderer trace allocation. That includes enough room for every
miss on this 40-second route. Longer routes still report overflow. The
summary associates the largest CPU marker gap, post-marker interval and
GPU span with their original frames.

The [normal diagnostic](../../reports/checks/20261214T123903125948Z/run.json)
missed 588 of 2,644 frames. The original 512-entry index overflowed by 76,
but the independent longest-draw list retained frame 5016. It spent
31.973 ms drawing with 23.683 ms between the last directional split and
the first light. Its matched GPU span was 7.50 ms. The
[installed engine's scene culling code](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_scene_cull.cpp#L3138-L3153)
can wait for a worker group in this interval. The markers cannot
distinguish that wait from other CPU work or scheduling delays.

A [temporary serial culling diagnostic](../../reports/checks/20261214T124216932144Z/run.json)
set the threaded threshold from 1,000 to 2,147,483,647 before startup.
It missed 285 of 2,932 frames. The slowest 60 improved from 43.25
to 52.94 FPS. All 285 misses matched completed GPU spans, at most
9.878 ms. The worst draw took 20.819 ms, including 14.285 ms after
the last marker. That interval can include [submission and frame reuse](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/rendering_device.cpp#L7101-L7114).
Both diagnostics kept streamed occlusion off.

| Ordinary timing | Mean FPS | Slowest 60 FPS | p95 / p99 / worst ms | Missed 61 | Longest draw ms | GPU MHz min / median / max |
| --- | ---: | ---: | --- | ---: | ---: | --- |
| [Serial](../../reports/checks/20261214T124409372872Z/run.json) | 79.54 | 62.91 | 16.326 / 19.663 / 28.729 | 153 | 22.110 | 2,265 / 2,512.5 / 2,520 |
| [Original](../../reports/checks/20261214T124601767749Z/run.json) | 77.77 | 57.88 | 17.075 / 21.194 / 32.260 | 230 | 23.324 | 2,070 / 2,422.5 / 2,520 |
| [Serial repeat](../../reports/checks/20261214T124753250191Z/run.json) | 73.76 | 44.50 | 18.438 / 25.456 / 44.172 | 345 | 25.017 | 2,115 / 2,475 / 2,520 |

All three clock ranges exceed 10%. The second serial run also overlapped
a source search. The result is mixed. The launcher removed each temporary
setting during startup, confirmed the loaded threshold and retained the
receipts. Keep the normal scheduler. No source override path remains.

### Building props during movement

These uncapped 1080p runs used the same six legs, return and turn.
The middle run added `--model-view-buckets --material-cluster-control`.
All three runs used ordinary timing during travel. The middle run is
classified as experimental and its extra image and edit checks came
after movement. Numbers below include every recorded interval.

| Renderer | Frames | Mean FPS | Slowest 60 FPS | Turn slowest 60 FPS | p95 / p99 / worst ms | Late at 61 / 60 / reserve | GPU MHz min / median / max | Peak private GiB |
| --- | ---: | ---: | ---: | ---: | --- | --- | --- | ---: |
| [Original](../../reports/checks/20261214T122811903983Z/run.json) | 3,158 | 79.18 | 50.85 | 64.97 | 17.161 / 23.099 / 32.942 | 204 / 191 / 1,241 | 2,280 / 2,460 / 2,520 | 4.41 |
| [Grouped](../../reports/checks/20261214T123042400213Z/run.json) | 2,858 | 71.68 | 44.51 | 44.51 | 19.381 / 26.428 / 47.875 | 409 / 359 / 1,801 | 2,295 / 2,460 / 2,520 | 4.48 |
| [Original repeat](../../reports/checks/20261214T123415427343Z/run.json) | 3,347 | 83.90 | 64.21 | 64.21 | 15.409 / 17.951 / 31.641 | 75 / 63 / 1,075 | 2,310 / 2,497.5 / 2,520 | 4.40 |

In the first control, frames 3343 through 3402 on the first retreat
averaged 19.66 ms near X 1108.36, Z 1101.14. Drawing averaged 10.29 ms
and the interval before process averaged 6.79 ms. The latter includes
physics and other work. During the turn, 21 frames exceeded 16.3934 ms.
With grouping, 181 turn frames exceeded it. The grouped run's slowest
60 frames averaged 12.53 ms drawing and 6.01 ms before process.
The frozen view fell from 4,549 to 4,337 draw calls with identical
pixels, including the repeated reference. The nightstand edit and
collider removal checks passed in the temporary world. Moving image
parity and general interaction coverage remain open.

The first control's GPU clock spread exceeded 10%. The grouped run
and original repeat met the clock check. Grouping missed more frames
and had higher p95, p99, worst time and peak private memory. Neither
original run sustained 61 FPS. One comparable pair is enough to withhold
a change and cannot establish a typical effect size.
Every run crossed the private memory warning threshold. The source save
hash stayed unchanged. Retain the original renderer and keep the
61 FPS target open. Next isolate rendering waits on the first retreat
and compare work on consecutive physics ticks before changing scheduling.
The original timing files remain intact. Recompute each phase from
the raw intervals using `analyze(*read_run(folder))` in
`tools/analyze_walking_performance.py`. The first draft counted
earlier route time in the first window of each later phase. The table
uses corrected phase origins checked against direct 60-interval sums.

### Rejected experiments

* The [layer survey](../../reports/checks/20261214T120956360356Z/run.json)
  restored the first view. Adding buildings after ground cover raised
  calls from 1,219 to 2,416. Enabling shadows across the scene raised
  them from 2,484 to 3,808. The building blocked the second viewpoint,
  so this is a partial count comparison only.
* [Skipping the depth prepass](../../reports/checks/20261214T121406921640Z/run.json)
  changed pixels in all three views. The street medians with the pass
  on, off, off and on were 6.624, 7.033, 6.905 and 6.796 ms. All restored
  images matched. The test failed visual parity.
* Both coverage experiments always returned the independent collision
  answer. The [player-centered box](../../reports/checks/20261214T122033326515Z/run.json)
  covered 40 of 37,329 queries. The cost was 67.309 ms for 0.530 ms
  of enclosed work. Up to three [boxes around queried residents](../../reports/checks/20261214T122254795941Z/run.json)
  covered 9,830 of 36,865, with zero disagreements. Their checks took
  180.393 ms compared with 100.491 ms for all enclosed queries.
  Both approaches lost time before accounting for bookkeeping.
  No coverage reuse or depth setting change remains.

## Full task checkpoint — 2026-12-02

The user subsequently requested saving every task-owned change, including
unfinished research. `9aa070c7` checkpoints the native model-rendering experiments;
`4b6dfca3` checkpoints the full walking/mining/explosion controls, cover experiment,
source-admission diagnostics and bounded capture tooling. Experimental modes
remain opt-in and off by default. These are research checkpoints, with the
failures below preserved; **stable 61 FPS remains unresolved**.

The final diagnostic preparation `20261202T213827649384Z` builds both native
variants and packages successfully, but no gameplay route runs before this
checkpoint. The preceding broadened GPU route fails its active near/far material
check because both sampled table views use canonical fallback. Resume by tracing
the exact source/LOD admission rejection, then require a measured full-frame gain
and unchanged-quality walking, mining, explosions, actual edits and active near/far
material checks. No unavoidable Godot or hardware ceiling has been established.

Shared compiled structures DLLs contain independent building-addon changes and
are excluded from these source commits. Rebuild the structures addon from the
complete intended sources before using the new native diagnostic APIs:
`python -B tools/build_native.py --addon structures --target all`.
No new runtime/default-quality setting is adopted by this checkpoint.

## Verified-only checkpoint — 2026-12-02

Historical checkpoint `4f826c77`, before the subsequent full task checkpoint above.

At the user's request, commit the verified work and stop further renderer trials.
`8c5d17e7` adds opt-in conservative movement envelopes: 86,016 loaded-world query
replays retain their answers, and actual collider retirement refuses the former
positive proof. It remains off by default and is not a sustained FPS result.
`0d29b75a` refreshes the prepared-model artifact after native builds; packaging
and complete release routes verify that repair. The walking launcher also keeps
zero-frame setup failures explicit and excludes unloaded review/docs scripts
from runtime identity while following their explicit runtime dependencies.

**Stable 61 FPS remains unresolved.** Renderer experiments and mixed native
binaries remain outside this verified-only commit. Their default flags stay off;
no rejected GPU, shadow, occlusion, worker or quality setting is promoted.
The latest complete broadened GPU candidate `20261202T212628307508Z` finishes
walking/mining/explosions but fails appearance verification because both table
views exercise canonical fallback. Its median/p99/max are 10.220/23.400/36.071 ms,
against reference `20261202T212312623044Z` 10.275/22.333/49.339 ms. Frozen controls
remove 905 draws but trade about 0.8 ms renderer CPU for about 0.9 ms GPU work;
this does not establish a sustained gain. The near fallback image is inspected,
not accepted as evidence for the changed GPU path.

Admission diagnostics preparation `20261202T213827649384Z` builds both native
variants and packages successfully, but its gameplay route does not run before
the user's checkpoint request. It is not a completed performance check. Return
when renderer work is resumed: identify why costly near-model pages fall back,
reduce the measured full-frame bottleneck, then repeat unchanged-quality walking,
mining, explosions, actual edits and active near/far material checks. Keep every
failed/invalid capture visible. No unavoidable Godot/hardware ceiling is proved.

## Worst-view systemic follow-up — 2026-12-02

Stable 61 FPS remains failed. The complete latest Crystal Ridge action route now
has a frozen release comparison; both engines are non-debug/non-editor, use the
same package/native/save identities, and complete four terrain contacts, published
and settled mining, two shots and one settled explosion. The experimental mode
uses the same light recorder; its diagnostic label prevents premature promotion.

| Full route | Frames | Median ms | p99 ms | Maximum ms | Frames above 16.667 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Original model pages, `20261202T171736504034Z` | 3,415 | 15.155 | 30.178 | 41.061 | 1,144 |
| Per-instance model culling, `20261202T172108709397Z` | 3,591 | 14.286 | 29.357 | 70.483 | 963 |

Firing medians remain 23.909/23.071 ms; explosion recovery is 22.270/19.391 ms.
This first pair is a modest observation, not a sustained-gain acceptance. The
70.483 ms candidate spike and native visual/edit parity still need attribution.
The candidate removes the empty MultiMesh rendering base while its exact mesh
leaves render: zero visible instances alone still leave culling/sorting work.
Original transform buffers, node ownership, save records and fallback stay intact.
No experimental model mode is enabled by default.

The preceding full owner diagnostic, `20261202T165657265667Z`, completes all
play actions and clean engine ownership but remains invalid for capacity because
`addons/volumetric_terrain/terrain_backend.gd` changed. Its frozen owner controls
localize about 4 ms renderer CPU to model submissions (9.34–9.70 versus 5.59 ms)
and about 4 ms GPU to ground cover (7.68–7.87 versus 3.78 ms). Disabling first-person
protection does not remove that cost. All-world shadow attribution is about
2.5 ms GPU; disabling shadows is not adopted. Firing-view submissions rise from
roughly 1,700 to 6,000 as the camera turns across the populated island.
The earlier all-page experiment `20261202T164031040160Z` has exact frozen pixel
parity but no reliable gain; changing unloaded issue-review code invalidates its
whole-run source check. Future identity excludes unloaded docs/issues while still
following explicit dependencies. Neither rejected capture is retroactively passed.

Driver observations show intermittent 780 MHz/software power/thermal limits,
then normal 2.5 GHz boost during active play. This is not a confirmed persistent
cause or a reason to blame hardware. The current candidates target measured
scene work. The separate analytic far-cover experiment is rejected for adoption:
reference `20261202T173146969045Z` has median 10.012/p99 21.581 ms, while
candidate `20261202T173454756117Z` has 11.190/25.877 ms and is additionally
invalidated by a separate character editor opening during measurement. Frozen
controls save only about 0.4 ms GPU, add 148 draws and do not improve cadence.
The candidate image has visible far-horizon grain. No default or visual approval
is claimed; controlled experimental code remains off.

### Native spatial material batches

Original 0BSD code combines compatible existing model LOD geometry by material
inside 128 m cells, on one immutable-data worker. It keeps canonical pages and
shadow geometry current, immediately restores them on edits or LOD changes, and
charges source data, jobs, GPU geometry and retirement against the existing
128 MiB model-horizon reservation (64 MiB child cap). The implementation uses
Godot's documented mesh-surface LOD/index-stride APIs; no engine code is copied.
This is a renderer candidate, not an adopted default.

| Complete latest-island route | Median ms | p95 ms | p99 ms | Maximum ms | Critical / frames |
| --- | ---: | ---: | ---: | ---: | ---: |
| Original pages, `20261202T182056215239Z` | 11.516 | 27.642 | 35.939 | 59.822 | 815 / 4,241 |
| Native batches, `20261202T182438966680Z` | 11.554 | 20.498 | 28.273 | 37.809 | 639 / 4,592 |

Both captures are valid and complete ordinary walking, published/settled mining
and a paid settled explosion. The tail improves in this first observation, but
the median is unchanged and **both fail**. Frozen balanced windows reduce
5,752 draws to 5,475; the modest CPU gain does not establish sustained 61 FPS.
Raw reference/candidate pixels differ by at most one channel level (RMS 0.0006014);
both images have been inspected. This protects the stationary captured view,
not every moving view or human acceptance. Removing actual resident bed identity
146 after timing hides the old cluster and restores canonical page rendering
atomically. The save remains unchanged. Route residency reaches 27 clusters / 368
pages, but 996 published jobs expose excessive rebuild/eviction churn.

Full-route attribution `20261202T182738914702Z` is valid and still fails
(p99 31.451, maximum 51.453 ms). In its worst explosion-recovery sequence,
three physics steps consume about 22–23 ms of callbacks before draw submission;
GPU spans are only 5.37–8.73 ms. In one such frame, 78 repeated structure
readiness queries cost 3.694 ms; actor intent includes the motion guards and must
not be added to them again. Actual route planning costs only 0.048 ms in the
last step, so a planner-budget rewrite would target the wrong operation.
The positive cache still validates about 130 model transforms on every query.
Grass and ferns have measurable GPU cost, but hiding them does not improve the
CPU-bound frozen cadence. Removing vegetation, physics or shadows is not adopted.

The next candidate gives coarse source LODs priority across the entire catalog,
holds an eviction target until its reserved capacity can be used, and counts edit,
LOD and capacity invalidations. Conservative two-metre readiness envelopes retain
the original exact fallback and every transform/epoch guard. Both candidates
remain opt-in pending the new complete-route comparison and real-world replay.
`tools/run_material_cluster_lab.py` serializes preparation and all full routes;
it creates no saved world or separate source checkout. All frames and failed
captures remain retained, including focus changes.

The first cache revision does not improve the complete route: reference
`20261202T184537370438Z` has median 10.920/p99 27.501/max 143.073 ms;
candidate `20261202T184903881145Z` has 12.287/30.408/68.379 ms. Both are valid
and complete all actions. The candidate still makes 1,067 capacity evictions;
the initial reserved-target change is insufficient. Pixel rounding and an actual
provider removal pass. The independent full-route diagnostic
`20261202T185238532725Z` is valid (p99 26.824/max 40.724 ms). Its frozen
replay has zero changed answers across 86,016 non-bypass checks; collision
state is unchanged. Readiness reuse increases, but this operation result does
not establish whole-route improvement.

Distance-only residency with strict admission stops the large rebuild cycle:
`20261202T190233858273Z` adds 67 jobs and 24 capacity evictions during timing,
compared with the previous roughly thousand-job captures. It tracks 1,282 pages
but represents only 267 at the route end. Its whole route remains insufficient:
reference `20261202T185915114214Z` median 10.460/p99 25.301/max 41.927 ms;
candidate 10.648/24.628/122.867 ms. Both complete actions and remain valid.
Pixel/edit checks pass; the candidate image is inspected. No sustained FPS gain
or adoption is claimed. Diagnostic `20261202T190529113457Z` completes cleanly
but is invalid for performance isolation because another BG5 Godot project opens;
its max 44.632 ms cannot qualify capacity. The character project is closed
normally under the user's authorization; no force termination is used.

The larger replacement under verification uses shared existing **surface LOD
geometry plus spatial MultiMeshes**, rather than copying transformed vertices
for each cell/placement. Native frustum tests group complete compatible pages
into 512 m buckets; only changed instance transforms upload. Source geometry is
prepared during loading, original shadows remain current, and source edits
atomically restore canonical pages. Per-source ordered ranges avoid a sources
times buckets scan. Admission includes fixed geometry, transform buffers, node
metadata and retirement, with at most 4,096 buckets and a 1.5 ms cooperative
update deadline. The child cache may use up to 96 MiB of the **unchanged 128 MiB
parent reservation**; page admission checks the actual remaining parent allowance.
Unsupported materials/LODs, unavailable budget and delayed source updates retain
the original rendering. `--model-view-buckets` is experimental and off by default.
It still requires complete-route timing, raw pixels, images, actual provider edit
and real collider-retirement negative checks before adoption. No 10–50 FPS gain
or stable 61 FPS result exists yet.

Shared-geometry release pair `20261202T191806927392Z` /
`20261202T192124624288Z` is valid: median 10.136/10.320 ms, p99
25.770/21.163 ms, maximum 61.052/37.331 ms. Firing median improves
18.331 to 16.644 ms; this is approximately 55 to 60 FPS, **not the target**.
Frozen controls reduce 5,793 to 5,239 draws and retain exact pixels; GPU work
is 7.4–7.6 ms and renderer wall time is largely unchanged. Native view work is
about 0.48 ms; the new memory charge is 67,966,304 bytes, representing 761 pages
in 649 buckets. Actual nightstand removal restores originals, and removing a
live table collider owner invalidates the previously positive readiness proof.
The provider is reattached synchronously and the canonical save is unchanged.

Diagnostic `20261202T192407583891Z` is valid (max 44.897 ms). Its worst draw
is 37.081 ms, including a 22.814 ms CPU gap between the last directional-shadow
setup marker and `Render 3D Scene`, but GPU work is only 4.655 ms. This scope
includes scene culling, worker completion and skinned-mesh updates; its name
does not identify the exact blocking call. Main-thread cycle counts also expose
substantial waiting. The exact upstream engine source at `ed1daf0bf` places a
worker-group wait and mesh-instance updates in this interval; no upstream
implementation is imported into project code.

The same-package culling control is not adopted: default threshold 1,000 in
`20261202T193532626260Z` has median 11.219/p99 25.026/max 46.785 ms;
serial threshold 2,147,483,647 in `20261202T193904690441Z` has
11.625/26.537/54.739 ms. Both complete actions and verify settings at startup.
Serial diagnostic `20261202T194154607437Z` still fails (p99 27.453/max
54.923 ms); its largest retained CPU gaps are 6.031 ms in shadow preparation
and 5.683 ms in scene setup, rather than the earlier 20 ms culling interval.
Three physics steps still consume 29.711 ms before process in its worst frame.
This is one counterfactual observation, not proof of a universal scheduling fix.

Default-worker reference `20261202T194858583382Z` is valid (p99 23.684/max
39.636 ms) and records 12 logical processors. The six-worker control
`20261202T195212667072Z` produces **zero gameplay frames** because world loading
times out; it has no FPS result and is rejected. Its empty trace also exposes
the driver's setup-failure reporting bug. The launcher now records such a case
as explicitly invalid without decoding a nonexistent trace; the original timeout,
empty-hash engine error and failed engine receipt remain unchanged. No worker
setting is adopted. The next full-route diagnostic samples only its own child
process's main thread to identify the actual wait before further redesign.

Scheduler controls create at most 1 KiB of `override.cfg` inside the existing
admitted runtime fixture, refuse an existing file, record exact text/hash, and
remove only the unchanged owned file after engine exit. Both completed controls
record restoration. They replace neither project settings nor installed exports.

Clean owned-main-thread capture `20261202T201138046973Z` is valid for attribution:
2,580 bounded stack samples, zero sampler errors and no other runtime jobs. The
earlier `20261202T200200545128Z` overlaps a reopened character preview and remains
invalid. The clean capture repeatedly reaches clustered draw submission,
vertex-array binding and uniform binding, and also samples the scene-cull group
wait. Read-only PE unwind ranges plus embedded function/error strings identify
these code regions; the executable has no debug symbols, so inferred helper
names are not presented as resolved symbols. Pipeline-wait code appears only
three times and does not establish a dominant shader-compilation bottleneck.
Sampler suspension can itself reach 17.625 ms; this capture's FPS is not an
ordinary-capacity comparison. No worker/thread setting is adopted.

Complete material chunks remove the one-output-per-cell coverage restriction.
Each job/upload stays <=2 MiB; a 128 m cell can hold up to 64 independently
invalidated chunks. This opt-in experiment permits 192 MiB child / 256 MiB total
model-horizon memory within the unchanged 6 GiB process limit. Filesystem budgets
are unchanged. Pair `20261202T202812197516Z` / `20261202T203129234172Z` is valid:
median 13.464/10.878 ms, p99 24.743/25.953 ms, maximum 38.350/37.199 ms.
Walking-right/left medians improve 12.158/14.354 to 9.878/10.352 ms; firing
20.795 to 17.209 ms. **Explosion recovery regresses 17.988 to 18.804 ms** and
the overall tail is worse; this is not a stability fix or an adopted default.
Coverage reaches 1,041/1,282 pages in 66 chunks, charged 193,199,856 bytes.
Frozen windows remove only 480 draws (5,798 to 5,318), with a small primitive
increase. Raw pixel RMS is 0.0015912/255; both images are inspected, actual
provider removal/fallback and collider-retirement refusal pass. Actions and
canonical-save/source identities pass. This does not qualify motion everywhere.

The coupled individual-model/distant-occlusion control
`20261202T204020394154Z` is valid and completes full actions (p99 24.375,
max 42.233 ms). Its 66 exact distant occluders still leave all eight windows
at 5,015 draws / 5,477,487 primitives, with exact pixel parity and no repeatable
CPU gain. Merely combining those two existing controls is insufficient.

The next opt-in implementation uses a shared float geometry texture and a
64-triangle primitive to instance different compatible models together by
material. Existing per-page LOD indices and poses remain authoritative; source
attributes are prepared once during loading and later changes upload compact
instance/slice records. Canonical shadows and immediate edit fallback remain.
The immutable texture is <=48 MiB with staging/image/GPU memory charged; the
child/parent bounds are 192/256 MiB and the process limit remains 6 GiB. Unsupported
materials, missing LODs and admission failures retain canonical rendering.
Compilation, complete-route timing, raw pixels, images and real edit fallback
are **pending**. No sustained gain or engine ceiling is claimed.

The first shared-GPU route `20261202T205538005149Z` is valid but insufficient:
median 10.338/p99 26.369/max 127.609 ms against reference
`20261202T205224548900Z` 10.304/25.396/43.164 ms. Firing medians remain
18.242/18.292 ms; explosion recovery is worse. Frozen wide pixels are exact and
provider/retirement checks pass, but coverage is only 345/600 eligible pages and
304 draws removed. The 127.609 ms barrel-placement interval includes 125.904 ms
in drawing and remains unresolved. No adoption or visual approval is claimed.

The broadened implementation accepts multi-surface, known opaque standard PBR
materials with their original albedo, normal, metallic, roughness and emission
maps, filters and channels. Original 0BSD spatial-shader variants use documented
PBR outputs; Godot's internal StandardMaterial conversion is not exposed by the
exported binding API, and no upstream shader implementation is copied. Tangents
and handedness join the immutable attribute stream. Ordered material sets preserve
atomic fallback across all surfaces of each canonical page. A normal-mapped table
from the loaded save is additionally compared at near/far poses, with other model
collections and block occlusion hidden only after timing and then restored. These
isolated asset comparisons are not world-quality or performance qualification.
Four <=192 KiB JPEG crops add a 1 MiB admission forecast (5 MiB total for this
full-route mode), with receipt-owned retention for these and the wide images.
First broadened compilation `20261202T210629757610Z` fails on three ambiguous C++
string additions; explicit String operands correct those errors. Compilation,
full action route, appearance and sustained gain remain pending.

`prepare_performance_runtime.py` now refreshes the bounded prepared-model artifact
after native builds, before freezing/exporting inputs. The first export rejection
is retained at `reports/performance_runtime/20261202T170554667659Z`; corrected
preparation `20261202T170904873090Z` succeeds. This packaging repair is not an FPS
gain. The two release captures carry `RETAIN_READY` pins until paired review and
spike/visual follow-up finish, then use verified cold retention.

Remaining: verify the revised renderer and readiness candidates' whole-route
gain, cache churn and appearance, reduce catch-up simulation and submission costs, then repeat ordinary
latest-island walking/mining/explosions against the unchanged headroom gate.
Godot's indirect MultiMesh interfaces provide a further batching/culling route if
these candidates are insufficient; no safe-renderer engine ceiling is established.

## Production-runtime result and rendering-thread failure — 2026-12-02

**Stable 61 FPS remains failed.** The current-content production run
`20261202T153132770097Z` uses the existing official Godot 4.7.2 executable at
the same `ed1daf0bf` engine commit, with `debug_build=false` and
`editor_feature=false`. Its frozen package is 682,709,652 bytes, SHA-256
`7fb8fd57ff5983e263d9d1c1c4802899ee190ff3aced79a315fd75b9a8ebcc33`.
The engine identity is recorded; native sidecars and package are checked before/after the route;
the package, source-save root and runtime reservation remain unchanged.
Preparation receipt: `reports/performance_runtime/20261202T152855943721Z/run.json`.

The complete tower route travels 181.81 m, completes four terrain contacts,
published/settled mining, two handgun shots and one settled explosion, with zero
invalid gameplay frames and clean engine completion. All **4,232 frames** remain:
median **12.191 ms**, p95 **23.260 ms**, p99 **29.787 ms**, maximum **172.980 ms**;
**882** exceed 16.667 ms. The first interval contains 163.914 ms before process,
2.480 ms process-to-draw and 6.586 ms drawing. The exact operation inside that
first before-process interval remains unattributed; it is not removed as warm-up.
The sustained heavy aiming view has median 21.020 ms frames / 11.699 ms drawing;
explosion recovery has 18.257 / 11.082 ms. These lightweight draw intervals are
not isolated GPU timings. Release mode does not remove the frame-budget failure.

The earlier release attempt `20261202T152231005676Z` silently ignored the
template's unsupported script override; it produced no route and is failed.
`20261202T152452511166Z` exposed missing packaged harness shaders and optional
model checks that incorrectly used filesystem existence after export remapping.
The corrected package includes literal harness dependencies and a dedicated
entry scene, uses ResourceLoader for optional meshes, and preserves diagnostics
without assuming an optional path field. The successful production run above
has none of those startup errors. These are capture/packaging fixes, not FPS wins.
No installed export or player save was replaced.

Production separate-render-thread control `20261202T154637102341Z` repeatedly
reports empty-image updates in `TextureStorage::_texture_2d_update`; its owned
process is stopped before claiming a measurement. It reproduces the earlier
failed `20261202T093255285735Z` control. No capacity result or default threading
change is admitted. `20261202T154250972228Z` fails on a busy archival writer before
launch and likewise has no FPS result.

The minimal immutable/short-lived texture fixture passes all pixel readbacks in
both safe and separate modes. In the actual project, safe
`20261202T155448718605Z` exits cleanly; separate `20261202T155500216247Z` fails
at shutdown. A clean project with **no addons, autoloads, worker code or saved
world** reproduces this distinction: safe `20261202T155628274346Z` passes;
separate `20261202T155643082106Z` reports `finalize` called outside the render
thread and two leaked ObjectDB instances. Both use Vulkan/Forward+ on the same
installed engine. This isolates an engine shutdown defect in experimental
separate rendering. It does **not** isolate the game's empty-image updates or
establish a ceiling for Godot's safe renderer. The tiny hash-reused fixture and
complete logs remain available for an engine report; none has been sent.

Fifty-one Python checks pass, including nested runtime-reservation ownership, asset
changes invalidating package reuse, and prevention of double-counted report
allowances. The initial package-preparation receipts recorded a duplicated
allowance when their caller already applied it; actual report usage stayed below
the approved 4 GiB + 64 MiB ceiling. The helper now sets that exact ceiling.
Headless content lifecycle regression `20261202T155942787470Z` also passes.

Archival refusal remains recorded separately from the successful engine run.
Lossless recompression checks 768 existing chunks and recovers **240,198 bytes**,
verifying each changed raw hash before atomic replacement. No evidence, save or
budget is removed/raised. Receipt: `reports/performance_archive_recompression.json`.
The two failed package checks and valid production baseline have explicit
`RETAIN_READY` pins pending paired review and available verified archive capacity.

Unfinished: reduce the sustained heavy-view submission/simulation cost and
identify the first before-process stall. Small model-query savings, the rejected
occluder/merge controls and this engine threading defect do not close that work.
Return with measured call costs and a concrete safe-renderer change, then require
unchanged-quality latest-island walking, mining and explosions with every frame
retained and the existing 61 FPS/headroom gate. No global performance resolution
or unavoidable engine limit is claimed.

Optional spatial/material/model-owner controls remain working-tree diagnostics,
including the native model-horizon/PackMesh prototypes and their render-mesh
harness changes. Their failed or drifting comparison records are not promoted to
default gameplay. A focused native source/DLL integration is still missing:
shared DLLs also contain unrelated construction/terrain work and cannot be staged
as this change. Return after those binary/source identities can be reconciled,
retain the original controls, and repeat their focused parity checks plus an
unchanged-quality whole-route comparison before any production adoption.

## Latest saved-world investigation — 2026-12-01

Status: **61 FPS in all player cases remains open**. The initial source gameplay
captures load `Island_1703_b743c970` read-only. Its initial root SHA-256 is
`33c7f6d0a459880433c0336206fb439fcd7e8b82fe5e6b120e747a3891e4cbc4`.
Root hashes were unchanged after walking, shoreline explosions, bucket transfers
and pickaxe mining. These checks do not claim a hash audit of every save sidecar.
During the interruption that save was updated externally (800,018 bytes,
2026-12-01 12:03:41 UTC). The afternoon apartment captures use root SHA-256
`2bd5206a80a9e5706c31da4c0e9b256a4ed56bb2eb6a4aa1a5e9f4c282fc73dd`.
It is not the same input as the morning coastal captures. A refreshed inventory
also finds a newer `Crystal_Ridge` save (711,750 bytes, 12:26:25 UTC), seed
822768562, generator 38, root SHA-256
`84cd63eac94347eedb2346fda729442c7a737ac26bb20e274f02f95136a6b6b6`.
Subsequent latest-world qualification must use that save, keeping each source
revision separate. The labs do not overwrite either save.
RTX 4050 Laptop GPU, Godot 4.7.2 Steam, Forward+, 1920×1080 at scale 1.0;
normal gameplay content, simulation and rendering settings remain enabled.

### Verified positive model-coverage reuse - 2026-12-02

Repeated readiness queries were traversing the same model families even after a
larger envelope had proved ready. The native provider now retains positive model
coverage only, with a private exact scope snapshot, immediate transform checks,
and a lifetime/mutation epoch. Blocks are always queried fresh. Publication,
retirement, edits, unloading, disabled collision residency and collection deletion
invalidate coverage. There are at most 128 certificates and 16 coordinate frames
within a declared 256 KiB application reservation; larger frame scopes fall back
to the original provider. No collision, population or view-distance reduction is
involved. The original path remains available as a diagnostic disable control.

Focused proof run `20261202T122305575660Z` passes 25 assertions. Combined existing
readiness regressions and coverage proofs pass **53 assertions** both explicitly
and with the new default (`20261202T124111478331Z`,
`20261202T124930675354Z`). The default debug DLL hash is
`62ec2ef6a1df7a17342f6949de421f73a192fdcccdccbe645f3faf4235905857`.
The final balanced 128-family fixture takes 8.366-9.939 ms per 1,024 original
queries versus 5.554-5.830 ms cached; all 8,192 answers and snapshots match.

Actual-world frozen replay `20261202T122924872620Z` measures median **14.622 us**
for the prior shared-frame provider versus **6.770 us** for coverage reuse
(**53.7% lower**). All oracle answers and model collision state match. Whole-route
capacity is invalid because runtime inputs changed during capture; its 32.266 ms
p99 / 86.247 ms maximum / 810 critical frames remain retained, not qualification.
Walking, four terrain contacts and two shots / one settled explosion complete.
The source save is now `d6d67ca125403fa447199c5d68b305834d9923caaa6672bab2470f3b042e4af6`,
a separate externally updated input, and remains unchanged by the lab. Cache
finish counters include the frozen controls and are not gameplay-only hit ratios.

This capture also corrects a profiling camera error: owner controls had restored
the cheaper pre-aim view (about 1,776 draws). They now retain the actual final
measured view. In that heavy view, hiding model visuals removes **2,400 of 5,796
draws**, with renderer CPU 4.395 ms versus 7.051/7.702 ms in its visible brackets.
This localizes roughly 2.7-3.3 ms of submission work without establishing a total
frame fix or authorizing hidden content. Terrain and ground cover also cost GPU
time; visibility controls overlap and their savings cannot be added together.
A separate valid larger-page-span diagnostic (`20261202T120340051674Z`) still
reaches p99 30.474 ms / maximum 45.550 ms / 792 critical frames. It establishes
no improvement and is not adopted. **Stable 61 FPS with headroom remains open**;
return with default-path walking/mining/explosions, model-owner attribution and
the unchanged full route/presentation matrix. No engine ceiling is established.

The first ordinary default-cache action route `20261202T125310832665Z` has clean
engine completion, three terrain contacts, two shots / one settled explosion,
182.28 m travel, unchanged save root and no competing engine at completion.
It remains **source-invalid**: `demo/world.gd`, vegetation startup preparation
and desert authoring/model inputs changed. Its 4,092 frames, median 12.103 ms,
p99 33.448 ms, maximum 50.367 ms and 982 critical frames cannot establish a
before/after speedup. Ordinary gameplay alone records 47,381 cache hits /
42,008 misses; conservative invalidation and many different envelopes limit
reuse. This is a scoped query optimization, not resolution of the building-area
frame budget. Repeat qualification against stable runtime inputs remains required.

### Visible model-family attribution - 2026-12-02

Action diagnostic `20261202T130407882536Z` completes the tower walking/mining/
settled-explosion sequence without engine errors or invalid play frames. Runtime
inputs change again, so its 4,018 frames / p99 32.834 ms / maximum 49.325 ms /
913 critical frames remain source-invalid capacity evidence. The final heavy
camera has 5,778 draws / 3,997,012 primitives. All models hidden leaves 3,378 draws
and renderer CPU 5.133 ms versus visible brackets 7.505/8.070 ms. Built-in models
account for 821 draws, packed models for 1,579; these separate visibility/timing
controls are not additive performance gains or production settings.

A frozen per-family sweep retains counts and exact reference repeats. Six low
rank families drift during their repeats, so the overall sweep is not wholly
stable. Each of the top six contributors has matching before/after counts:
room lamps 202 draws, wooden doors 183, wooden windows 140, tables 68, outdoor
trash cans 62, chairs 58. Individual timing deltas are noisy and do not prove a
single dominant asset. A broad submission/culling change needs a measured benefit
across families, not a triangle reduction justified by one expensive-looking mesh.
The inspected final image contains nearby actors, open ground and district
buildings; its paused 36 FPS HUD is stale, not a frozen-window measurement.

The 49.325 ms frame records 13.423 ms actor body work across 32 body ticks;
the 49.240 ms frame has 13.218 ms / 48 body ticks. Structure readiness is nested
within that work (3.466/3.740 ms), not an additional amount to sum with it.
Catch-up steps amplify both actor and readiness work. Default-cache gameplay
records 46,449 hits / 42,146 misses and 1,225 conservative invalidations; a hot
query benchmark does not establish that the overall route gains the same 53.7%.

Source inspection identifies a specific culling coverage gap: BlockOcclusion
selects resident world.visuals only, while BlockHorizon retains distant meshes
under DistantBuildings. A frozen exact opaque distant-mesh occlusion control is
now pending, bounded to 128 nodes / 4 MiB payload / 512 KiB per decoded source.
Its completed control `20261202T131553566955Z` builds 66 exact occluders,
445,200 bytes / 14,007 triangles. Candidate and reference-repeat pixel errors are
both exactly zero. However, **all eight windows retain 5,789 draws / 4,008,167
primitives**. CPU timings drift and establish no repeatable gain. This independent
coverage change is not adopted; it does not prove that different batching plus
occlusion could never help. Walking, four terrain contacts and a settled blast
complete, but the encompassing route remains source-invalid (p99 34.363 ms,
maximum 77.886 ms, 1,059 critical / 3,891 frames). Post-run retention separately
encounters a busy archive-writer lease; engine checks pass and evidence remains.
Building edits, openings and streaming invalidation would require lifecycle
verification before any future adoption. **Stable 61 FPS remains unresolved;
no engine ceiling is established.**

### Shared material lookup defect — 2026-12-02

A same-engine counter identifies a second avoidable render preparation issue.
`StandardMaterial3D.albedo_texture` returns a null **OBJECT Variant (type 24)**
for an untextured surface. The shared atlas's white-layer key is a literal
**NIL Variant (type 0)**. Both compare equal to null, but the Dictionary lookup
fails across those representations. The converter therefore allocated a private
texture array and material instead of selecting the existing shared white layer.
Normalize the texture key to literal NIL before the shared lookup and local
layer lookup/insertion; non-null texture identities stay unchanged.

The first probe (`20261202T103734872025Z`) assigned literal null to a typed
script variable and reported successful lookup. That was an inadequate control:
it did not exercise the native property getter. The corrected rendered probe
`20261202T105104348633Z` records `native_type=24 raw_lookup=false
normalized_lookup=true`. In the optional single-surface/exact-layout diagnostic,
all **166** convertible groups now share; the preceding measured version had
**134 private / 32 shared** groups (`20261202T104918645970Z`). Catalog material
count falls **180 to 52**, with the same **209** prepared surfaces. All **241**
geometry, ownership, fallback and render assertions pass. Six near comparisons
have peak error **1/255**, mean **0.0001093/255**; near and far paired images were
inspected. These diagnostic catalog numbers do not establish production FPS,
justify promoting the larger conversion experiment, or qualify all appearances.
The key normalization also applies to the existing production conversion path.

The passing rendered capture's process/engine checks pass, but its wrapper later
reports a busy shared archive-writer lease during receipt-owned retention.
The following production catalog attempt stops at that same lease before engine
launch. Both failures are preserved; neither is a gameplay result. The subsequent
tower walking/mining/explosion diagnostic serializes archive I/O through the
existing writer lease while the engine runs. Its frozen ABBA/BAAB control changes
only shared material identity versus private duplicates: geometry, LODs, shader
code, textures, placements, lighting and collision remain exact. It includes
some material groups already shared before the fix, so any measured gain is an
upper bound for that fix alone. **Whole-route 61 FPS and sustained building
rendering cost remain open pending the new integrated result.**

The production-path rendered check `20261202T111017240499Z` (without either
conversion flag) also passes **241 assertions**, with **82 materials** and peak
near pixel error **1/255** (mean **0.00007874/255**). Its engine exits cleanly;
the post-run archive lease again defers the wrapper's completion. The native
spatial-merge compiler added afterward is a frozen-only experiment, with 32 MiB
output / 16 MiB source-array caps; it is not called by ordinary model rendering.
Its correctness, bounded allocation, paired images and actual cost must pass
before any production design decision.

Tower material control `20261202T105656019262Z` completes **182.09 m** physical
travel, **3 terrain contacts**, and **2 shots / 1 settled barrel explosion**.
Engine checks pass, save root is unchanged, and archive I/O was serialized.
Whole-route qualification is **invalid**: runtime/model/bake inputs changed and
another rendered Godot process was active at completion. Retained cadence is
p99 **41.742 ms**, maximum **63.519 ms**, **1,006 critical / 3,776 frames**; these
are not accepted capacity numbers. Slow post-blast sections include substantial
physics work as well as drawing; the worst frames retain 3 catch-up ticks.

In the same frozen scene, shared/private materials retain identical **5,972 draw
calls / 4,250,415 primitives**. Four paired renderer-CPU median differences are
**0.826 / -0.119 / 0.469 / 0.203 ms** in favor of sharing, with timing drift.
This supports at most a small variable binding benefit, not a dominant-bottleneck
solution. The inventory covers **128 surfaces / 2 shared materials**, including
some prior sharing. Candidate image was inspected; frozen HUD FPS is stale and
must not be treated as the measured frozen-window rate. The broader route and
full-detail spatial geometry cost experiment remain open.

The first spatial-compiler catalog run `20261202T111816975566Z` passes all
five new native geometry/normal/winding/immutability/rejection checks and its
rendered pixel gate, but is **strictly failed (11 / 246 assertions)**: the newly
active persistent bake returns reconstructed unsupported materials instead of
the source material objects expected by the existing identity assertions. This
failure remains preserved. The next `--live-compiler-only` check explicitly skips
the persistent bake to qualify the live converter and adds the 32 MiB preallocation
rejection witness. It does not weaken the original unsupported-material check
or claim the bake's identity contract is resolved. Debug spatial compiler build
is `9dc3ed0f01ec3a8e792d41ee43aab3b4029a9d1c4b7242d0250c95972c071da7`;
the build succeeded, while its initial reporting wrapper incorrectly assumed a
return value. The wrapper receipt is reconciled from the builder's own record.

### Spatial rendering experiment and clean lightweight repeat - 2026-12-02

The first frozen spatial run `20261202T112337935090Z` completes walking,
4 terrain contacts and a settled blast, with unchanged sources and no other
render job at completion. Its control compiler rejects engine-reconstructed
tangent channels before a cost window; that rejection makes the run failed.
The focused channel probe `20261202T112900764980Z` identifies 4 tangent floats
per vertex in the decoded bed mesh. The native diagnostic compiler now preserves
and transforms those channels, including reflected handedness. Two atomic DLL
install attempts return WinError 5 without removing the old binary; cause is
not established. The successful debug build is
`a527c831e4c01e74b1022cc3a175eb16487843c732534315441edd3bc5a23901`.
`20261202T113922122770Z` passes all **373** live-compiler assertions, including
every compatible decoded catalog surface and preallocation rejection above
32 MiB. No release/export qualification follows.

Corrected run `20261202T114416705689Z` is a **valid, failing diagnostic**:
3,329 gameplay frames, p99 **43.099 ms**, maximum **96.369 ms**, **1,243** above
16.667 ms. All inputs remain unchanged, no other renderer is active at completion,
and walking, 3 terrain contacts, 2 shots / 1 settled blast complete. The worst
frame contains **58.880 ms physics callbacks / 5 catch-up steps**, plus 21.127 ms
drawing. This distinguishes the long physics component from renderer work; it
does not identify every callback's cause or qualify ordinary cadence. Its engine
passes; later retention encounters the shared archive lease and remains pending.

The 32 MiB frozen merge covers **45 original pages / 416 placements** in **23**
combined pages, with 16,140,996 source-array bytes and 33,550,776 output bytes.
Both modes force full-detail LOD. In this view it removes only **one** visible
draw (**5,992 to 5,991**) and increases submitted primitives
**4,279,767 to 4,766,107**, so it misses most of the actual visible workload.
Four paired renderer CPU median changes are **+0.667 / -1.148 / -0.919 / +1.835 ms**
(candidate minus original), with drift and no reliable benefit. The full image
has max channel difference **2/255**, mean **0.000002291/255**; repeated original
pixels are exact. Both images were inspected. The experiment is **not adopted**;
these results do not reject all possible spatial batching or prove a triangle
ceiling. The captured HUD value is stale during frozen measurement.

The subsequent **lightweight ordinary** route `20261202T115344708845Z` is valid
with clean engine/source consistency: **4,801 frames**, median **11.074 ms**,
p99 **26.145 ms**, maximum **41.522 ms**, **715 critical frames**. Four terrain
contacts and one settled projectile-triggered explosion complete. The worst
frame has 18.029 ms before process, 5.733 ms process-to-draw and 17.760 ms drawing.
It still fails the unchanged 61 FPS/headroom gate. The next scoped diagnostic
uses existing internal actor timers without per-node callback probes, plus
same-scene render-owner controls. Stable 61 FPS remains open.

### Newest Crystal Ridge and retirement follow-up

The saved Crystal Ridge root changed again between the early survey and the
16:30 UTC trial (file modification time 15:40:08 UTC). The latter and both retirement/action trials use the same hash
`119ece17458a04eec75d2c2891078c9dd3ead26877280bab37cc398550d35868`;
each run verifies it unchanged at exit. Do not compare these revisions as the
same saved input.

The newer save starts with 9.4 health. Apartment/survey capture
`20261201T144835906585Z` reaches death and respawn: its 512 critical frames and
68.493 ms maximum remain **invalid qualification evidence**. Its frozen endpoint
is the respawn shelter, not the apartment. One worst respawn frame spends 8.584 ms
in terrain eviction, including synchronous physics disconnection. This identifies
work outside the existing 500 µs cleanup slice, not a universal frame-time cause.

`--respawn-before-route` provides a separately identified fixture: normal defeat
and respawn happen before measurement, restoring the ordinary 100 health, then
the existing untimed landmark setup runs. It does not assign health, suppress
damage or exclude any timed frames. The original low-health case remains failed.
The full-turn trial `20261201T145538140503Z` also dies during the stationary survey
and is invalid (141 critical frames, maximum 60.752 ms). A new original 30-second
apartment walk without that survey, `20261201T163015269692Z`, is **valid but fails**:
2,588 frames, p99 22.692 ms, maximum 32.634 ms, 226 critical frames.

Terrain eviction now excludes retired collision layers immediately, while body
disconnection, individual nested shape destruction and CPU entry release run
inside the existing soft cleanup slice. The nested walker no longer frees a
whole brick's physics subtree as one operation. Reload avoids double-queuing
entries already owned by a retired dictionary. This does not make an indivisible
engine operation preemptible or establish a hard memory cap for retirement queues.
`20261201T163609638833Z` passes all 654 planner/lifecycle assertions, including
immediate ray exclusion, disconnection before shape deletion, and deferral after
one indivisible over-budget payload release.

The same-save candidate walk `20261201T163834366338Z` is valid but still fails:
2,397 frames, p99 24.711 ms, maximum 38.526 ms, 279 critical frames. This pair does
**not** demonstrate improved walking throughput. Retain the adverse comparison;
cleanup ownership correctness and whole-frame performance are separate findings.
The unprofiled outdoor action route `20261201T164224797863Z` is also valid:
6,246 frames, p99 16.171 ms, maximum 31.223 ms, **49 critical frames**. It completes
five terrain mining contacts, two handgun shots and one settled explosion, with
182.0 m of travel and unchanged source identity/save root. Barrel placement has
31 critical frames, mining four, firing two and explosion recovery one. The
remaining 11 occur in walking/strafe/retreat. Its p99 below 16.393 ms does not pass
the all-frame contract or establish a matched speedup against earlier saves.
Next: attribute the remaining live physics and publication costs in a valid
apartment diagnostic, complete latest-save actions, then repeat strict capacity
and pacing across building views. No unavoidable Godot limitation is established.

Native live-motion query timing is separate from route-planning counters and is
drained once per recorded frame. It is disabled in ordinary capacity runs.
`20261201T164853946355Z` passes 13 navigation assertions, including unchanged
guard results with diagnostics disabled, counter draining, exact support-cache
equivalence and immediate post-removal support rejection. The native debug build
receipt is `reports/motion_profile_20261201/build.json`; source identity and
current-build checks pass. The 31 Python analyzer/launcher/retention tests pass.

The valid 30-second apartment diagnostic `20261201T165022751343Z` retains 3,417
frames, p99 19.765 ms, maximum 26.810 ms and 75 critical frames. This is diagnostic
evidence, not a capacity pass or a matched optimization speedup. In its retained
slow frames, aggregated live-guard readiness costs approximately 0.3–1.4 ms,
compared with mostly less than 0.25 ms for capsule clearance. Whole-frame tails
also include ordinary actor simulation, terrain attachment and draw waits. The
next control splits readiness by the unchanged terrain/structure/vegetation/rock
provider order, preserving short-circuit semantics; no shape redesign is justified
by the broader guard span alone.

The provider diagnostic `20261201T165447784303Z` is valid but still fails (3,346
frames, p99 19.237 ms, maximum 31.185 ms, 80 critical frames). Structure readiness
uses 1,140,152 µs across 28,052 calls, about 85% of measured provider time; terrain,
vegetation and rocks use 74,148 / 85,889 / 34,436 µs. One retained frame spends
1,982 µs checking structures. These nested costs are not added to the enclosing
live-guard or physics spans.

The native readiness candidate reuses a complete, untruncated collider selection
for queries conservatively enclosed by its selection radius. Current transform,
clean selection, empty build queue and exact candidate/body counts are required;
active retirement cannot certify coverage. Unloaded metadata is checked first.
All other queries keep exact per-placement/part bounds checks, skipping bounds
reconstruction only for bodies already published under the current transform.
This changes query work, not collider geometry, collision budgets or save data,
and introduces no cross-frame answer cache or new retained allocation.

Identical baseline/candidate fixtures at `20261201T165852601781Z` and
`20261201T170155503624Z` both pass 254 assertions. For 1,024 nearby models in one
region, seven 512-query windows have median **30.579 ms / 0.119 ms** (about 257×
faster), with all 3,584 answers ready in each build. Tests also cover immediate
same-region edits, transformed collections, partial residency with an empty
queue, real compound gaps and wide queries reaching missing distant bodies.
The engine and fixture hashes match; only the structures debug DLL changes.
Build identity/currentness are retained in `reports/readiness_coverage_20261201/`.
Integrated benefit and all-frame qualification remain separate requirements.

The unprofiled candidate `20261201T170257614217Z` is valid but fails: 3,453 frames,
p99 23.082 ms, maximum 42.895 ms, 136 critical frames. This is fewer critical
frames than `163834366338Z` but a worse maximum. The diagnostic follow-up
`20261201T170621648069Z` is also valid but fails: 3,422 frames, p99 20.715 ms,
maximum 35.779 ms, 95 critical frames. Structure-readiness cost is **not improved**:
1,199,528 µs over the same 28,052 character-provider calls, versus 1,140,152 µs
before the shortcut. The large synthetic speedup therefore does not identify or
resolve the actual building-area structure-readiness bottleneck. Vegetation/rock
totals fall to 40,550 / 17,362 µs, but no universal or whole-route claim follows.

At the maintainer's attribution checkpoint, further behavioral optimization is
held pending narrower causal evidence. In this last diagnostic, the largest span
of 49 critical frames is before process callbacks and of 42 is the draw boundary;
four have process callbacks as their largest span. Some draw spikes have markedly
more measured CPU cycles, not merely a long wall wait. A broad span is not an
identified GPU, driver or Godot defect. Next probes split native structure work
into blocks, collection dispatch and individual model queries, report exact
coverage/fallback work counts, and bracket regular/internal process callbacks
alongside the already calibrated physics callbacks. These remain diagnostics;
ordinary capacity runs retain no timing probes.

### Latest revision: measured work and profiler controls

Crystal Ridge changed again at 18:22:16 UTC (724,934 bytes), root SHA-256
`b3c94506ef3465077c82decacf515950b88129c9874f8c9d3a36ddc7163e552f`.
The 30-second apartment diagnostic `20261201T192008259174Z` preserves that
revision and is valid, with 3,056 frames, p99 23.702 ms, maximum 45.748 ms and
162 critical frames. This is a new input and has additional instrumentation;
its counts are not a paired comparison against the earlier save.

Native structure readiness performs 29,918 queries and 4,097,344 model calls
across 138 families. Timed totals are 69.790 ms in blocks, 383.713 ms in
collection dispatch and 992.365 ms in model queries. Model counters record
14,279,246 unloaded-index node visits, 2,017,324 coverage certificates, 54,441
placement visits and 28,269 placement-bounds tests. Only 20,208 model queries
see a dirty selection. These counts reject frequent dirty selections as the
general explanation for the shortcut's weak integrated benefit. They do not
measure how many fallback placements a certificate avoided. Per-model timing
adds millions of clock reads and must not be interpreted as production cost.

The largest span of 79 critical frames is before process callbacks, 71 is draw,
and 12 is process callbacks. The 45.748 ms frame includes 29.487 ms inside the
physics callback boundary; individual owner brackets account for 26.463 ms.
Its structure-readiness detail (4.839 ms) is nested in those callbacks, not
additional frame time. Another frame spends 5.981 ms receiving a terrain surface
batch. Other tails contain substantial draw-thread CPU work. This establishes
multiple expensive paths, not a single root cause or an engine ceiling.

The attribution build (`reports/readiness_attribution_20261201/build.json`)
passes currentness/source checks. `20261201T191632477463Z` passes all 265 native
placement assertions, including retirement locks, unloaded metadata, restore
before/after publication, identical profiled answers and counter draining.
`20261201T192623430528Z` calibrates both callback probes against parent/child
scripted work **and native internal Timer callbacks**: physics medians are
1,205 / 3,608 / 2,412 µs; process medians 1,204 / 3,603 / 2,405 µs. Parents
exclude child work and disabled subtrees contribute zero.

Per-model timing is now explicitly opt-in via `--readiness-detail`.
`--readiness-control` samples at most 64 actual gameplay query envelopes, then
replays them synchronously against one frozen final collision state in alternating
full / blocks-only / instrumented windows. Profiling must preserve every answer
and collision counters must remain unchanged. The blocks-only bypass is never
used to authorize actor movement. The control adds only small metadata under the
existing 2 MiB, two-ready walking-capture lifecycle. Production behavior is
unchanged; the purpose is to measure observer overhead and localize query cost
before selecting another behavioral change.

`20261201T193012399020Z` runs on the same `b3c94506...` save with aggregate
diagnostics/callback probes and **without** per-model timing during walking.
It is valid but still fails: 3,125 frames, p99 19.877 ms, maximum 28.207 ms,
88 critical frames. Dynamic route differences mean the lower maximum is not a
matched measurement of observer overhead. Structure-provider time remains
1,201,336 µs across 29,316 character calls.

The post-route replay is the matched control: 64 sampled envelopes, 512 queries
per window, four windows per mode in alternating order, unchanged collision
state. Median full / blocks-only / instrumented costs are **25.371 / 0.607 /
39.890 µs per query**. Every instrumented answer matches the full reference;
blocks-only changes 16 of 512 answers per window (two distinct envelopes).
Model dispatch/checks therefore account for almost all query cost in this frozen
scene, but removing those checks is unsafe. Instrumented replay is 57% slower;
this includes first-use diagnostic owner-table setup in each window and is not
a correction factor for arbitrary gameplay. Do not equate intrusive timings
with production cost or a large total query count with the entire frame drop.

The existing route also has a coverage gap: it begins beside the apartments but
walks away, with median draw counts dropping from 2,430 in walking to 1,723 in
the turn phase of `192008259174Z`. `--building-front` instead uses ordinary D/A
strafing along the street and S retreat while retaining a building-facing view.
It is a separately labelled route; the original captures remain intact. Frozen
owner-visibility controls run only after gameplay and never qualify capacity.
The 1,780-script compiler check passes with unchanged inputs at
`reports/project_script_compilation/0bf23b5420da5da70c5004e36487d74817f7d8fcbaab8ad488b8a5aae451c629/`;
this predates the new frontage branch. The 31 Python analyzer/launcher/retention
checks pass. No new behavioral optimization has been selected at this checkpoint.

The building-front capture `20261201T193345237510Z` is valid on the same save,
with 161.53 m of physical travel: 2,857 frames, p99 25.223 ms, maximum 37.979 ms,
185 critical frames (91 right strafe, 51 left strafe, 43 retreat). The retained
`barrel_render_view.jpg` was inspected and shows the apartment frontage and
adjacent building. This extends coverage; it is not a speedup comparison.

Frozen on/off/on controls keep the same pose and simulation state. Ordinary GPU
medians are approximately 6.6–7.0 ms. Hiding model pages reduces draws from 2,227
to 1,668 and GPU time to 5.805 ms. Hiding ground cover reduces GPU time to
3.312 ms, but total cadence remains 6.588 ms. Hiding structure blocks makes the
scene **more** expensive (2,667 draws, 7.852 ms GPU), consistent with their
occluders no longer hiding other geometry; owner bypasses are not additive cost
estimates. Terrain occlusion removes 555 draws / 648,166 primitives in the
retained on/off control. None of these frozen windows explains the live spikes
by building rendering alone or establishes an engine limit.

The worst live frame splits into 9.172 ms before process, 11.223 ms process
callbacks, and 17.186 ms draw (41.43 million main-thread cycles in draw).
Terrain occlusion reports 3.650 ms, nested in the 5.204 ms terrain callback.
Another frame spends 23.755 ms before process with two physics steps. The new
`--occlusion-publication-control` replaces one live terrain occluder resource
with identical triangles, alternating with no-ops in a frozen scene and retaining
submission plus the next four intervals. It admits no extra occluder node,
retains at most 128 KiB replacement geometry in memory, and writes only small
metadata under the existing 2 MiB walking lifecycle. This tests the publication
hypothesis; coincidence with a large draw span is not yet a causal conclusion.

That control completes in valid capture `20261201T193853763709Z` (same save,
2,574 frames, p99 28.506 ms, maximum 47.217 ms, 303 critical frames). Replacing
one 984-triangle / 18,408-byte occluder preserves its exact geometry. Across
four replacement and four no-op windows, median submission is 57.5 versus
10.5 µs and the first interval is 7.290 versus 6.756 ms. The largest of the four
following intervals is 11.128 versus 7.469 ms. Replacement adds measurable CPU
work but **does not reproduce the 38–47 ms gameplay spikes**. Do not select an
occluder redesign or claim an unavoidable engine stall from this control alone.

The maintainer confirms that the regular 40–55 FPS complaint concerns the game
launched from this chat, not a separately launched older executable. The current
visible desktop reports **144.023 Hz**; earlier 60 Hz observations are historical,
not the current display condition. Normal source gameplay uses a 60 FPS cap
with VSync, whereas capacity runs disable both. `--pacing-control` now compares
60-cap VSync, uncapped VSync, and 60/61/uncapped without VSync in alternating
frozen-scene windows. These small arrays use the existing 2 MiB/two-ready
lifecycle. Until measured, pacing is a hypothesis, not an explanation for the
reported sustained low FPS or a reason to change production settings.

Pacing control `20261201T194225225663Z` is valid (3,055 gameplay frames, p99
22.928 ms, maximum 46.287 ms, 170 critical frames). In the frozen scene, both
60-cap/VSync windows average 60.03 / 60.01 FPS; uncapped without VSync averages
138.96 / 138.82 FPS. The two 61-cap/no-VSync windows average 61.07 / 61.02 FPS
but still reach 17.938 / 18.683 ms individual intervals. One uncapped/VSync
repeat has a tail near 14.9 ms. These controls reject a simple claim that a
60 cap plus 144 Hz VSync necessarily locks this system to 48 FPS. They show
pacing variation, not stable all-frame performance or physical presentation.

`--pacing gameplay` now preserves the ordinary 60 cap and enabled VSync during
actual walking. It is explicitly ineligible for capacity qualification, and the
analyzer rejects any mode change or unknown pacing name. All 33 Python analyzer,
launcher and retention checks pass, including the new negative controls.

| Ordinary gameplay diagnostic, same latest save | Apartment front `20261201T194649448268Z` | Tower front `20261201T195028826907Z` |
| --- | ---: | ---: |
| Frames / mean FPS | 1,795 / 59.77 | 1,747 / 58.22 |
| Median / p95 / p99, ms | 16.579 / 21.423 / 26.118 | 16.647 / 23.603 / 31.803 |
| Maximum, ms | 44.773 | 62.261 |
| Frames above 20 / 25 ms | 147 / 24 | 223 / 74 |
| Strict critical frames (>16.667 ms) | 863 | 868 |

Both runs are valid, complete physical walking and preserve the save/source
identities. The tower travels 165.75 m beside Needle Street Tower. Critical
counts in 60-cap mode include ordinary limiter jitter; they are not counts of
proved CPU overloads. Neither average reproduces sustained 40–55 FPS across
the whole route, and neither passes the requested 61 FPS/headroom contract.

The apartment's largest two frames spend 35.755 / 29.019 ms in draw with only
15.80 / 10.70 million main-thread cycles, substantially different from CPU-heavy
draw outliers. Its 33.158 ms frame instead includes 3.310 ms terrain collision
attachment, nested in 4.702 ms staging and 13.581 ms process callbacks. The
tower's 62.261 ms frame has 31.009 ms before process (two physics steps),
11.816 ms process callbacks and 18.957 ms drawing, with 72.25 / 46.17 million
cycles before process / during draw. CPU activity includes possible spinning;
cycle counts alone do not distinguish useful work, lock contention or waits.

Current causal status: model checks demonstrably dominate the isolated readiness
query; calibration measures observer overhead; frozen visibility controls
localize rendering contributions; ordinary live frames expose both CPU-heavy
work and draw waits. The exact calls behind remaining simulation/render tails
and the user's sustained heavy view are **not yet fully attributed**. Further
behavioral changes require those narrower traces and matched controls. No
unavoidable engine ceiling is established. The bounded Windows scheduling
profile is original 0BSD development configuration, using existing Windows WPR;
its 8 MiB circular buffer avoids the installed default CPU profile's 828 MiB.
Read-only inspection found no pre-existing WPR session. The one-second calibration
`reports/frame_wait/20261202T001910340153Z` failed before recording: Windows
returned `0xc5585011`, "Failed to enable the policy to profile system performance."
Subsequent status confirms no recording is active. The 1,167-byte failed receipt
and log remain; no trace was produced, and no policy elevation is attempted.
This is a recorder capability failure, not evidence of an engine limitation.

The alternative `--render-stages` walking diagnostic reuses the existing
RenderingDevice marker helper. It retains at most 96 completed-device frames,
ranked by largest CPU gap, with at most eight gaps per frame. Absolute CPU
timestamps must fit wholly inside a retained draw interval; the callback's frame
number never substitutes for the delayed device frame. Engine GPU-profile logs
add a declared 16 MiB to report admission and follow the same receipt-owned
two-ready retention. This mode is intrusive diagnostic evidence, never capacity
qualification. Navigation guard instrumentation is committed as `f7a88946`;
the scoped collision certificate and readiness diagnostics are `154fbedf`.

Renderer run `20261202T002523144782Z` is valid on the unchanged latest save:
1,768 frames, median/p95/p99/max 16.648/22.069/29.542/40.092 ms. It captures
1,767 completed device frames, with one unavailable initial sample and no reversed
or truncated markers. All 768 retained gaps fit a prior draw interval. The largest
is 6.256 ms between scene setup and sky setup in gameplay frame 4063 (reported
in 4064), whose total is 29.802 ms. That region still includes several engine
operations; it is not attribution to one call or proof of a rendering ceiling.
The worst frame instead spends 28.425 ms before process, 2.822 ms processing and
8.845 ms drawing, with two physics steps. Structure readiness is nested within
those phases and costs 5.081 ms across 60 queries. The earlier unmarked tower run
has four one-second windows below 55 FPS, including 45.57 FPS in its last second;
its whole-route 58.22 FPS average masks those sustained short segments.

Recorder overhead in the marker run is median 0.514 ms, p99 1.473 ms, maximum
3.972 ms. It cannot certify ordinary frame capacity. Actual report size is below
1 MiB; the outer launcher admitted 18 MiB, but its secondary shared-wrapper
declaration initially selected the old 2 MiB walking branch before the GPU flag.
That declaration is corrected and covered by the launcher test. No budget was
exceeded. All 1,780 scripts compiled before this run with unchanged inputs
(`reports/project_script_compilation/17198b88ecfc275e146a0fae76cf5e6d485f88b34ffecf95ad7d47bc766ae36a`).
The Python analyzer/launcher/retention suites now pass 42 tests, including delayed
marker-to-frame matching and rejection of crossing intervals.

Shared-coordinate experiment: normal readiness converts one world envelope into
each model collection's local space, even when many collections have exactly the
same transform. The diagnostic alternative reuses that validated conversion only
within one synchronous query; every collection still checks its own unloaded
metadata and published collision. It stores no cross-call cache and never reuses
another collection's ready answer. This is query preparation reuse, not reduced
collision coverage or navigation polling.

`20261202T003435197881Z` passes all 272 placement assertions, including equal and
mixed transforms, reflection/skew, singular transforms, invalid collections and
unpublished bodies. The source-matched debug build receipt is
`reports/readiness_frame_reuse_20261202/build.json`. Production queries still use
the reference path while the candidate is evaluated. In tower run
`20261202T003600515975Z`, 64 actual gameplay envelopes replay with identical
answers and unchanged collision state: median 20.655 µs/reference versus
17.413 µs/shared preparation (15.7% lower). Four short windows per mode show
visible variation, so a longer alternating replay with CPU-cycle counters is
required before adoption. The route itself is still failing: 1,785 frames,
p99 26.641 ms, maximum 35.833 ms. No gameplay speedup is inferred from that run.

Longer repeat `20261202T004032066175Z` retains 12 alternating 2,048-query windows
per mode. Reference/shared medians are 17.017/14.661 µs and 40,686/35,605 thread
cycles per query: 13.8% less wall time and 12.5% fewer cycles. All 24,576 candidate
answers match, and collision state stays unchanged. This repeats the scoped
saving despite individual-window noise, so shared preparation is adopted for
ordinary and instrumented queries; the original path remains explicitly callable
for comparisons. This is a modest measured component improvement, not a 61 FPS fix.

**New high-priority failure:** the same valid route has 1,675 frames, p99 34.8 ms
and a **179.337 ms** maximum. At 5.206 seconds, frame 3169 spends 159.978 ms before
process, including 157.329 ms of physics callbacks and 152.239 ms in population
admission. It runs only one physics step; the next frame catches up eight steps
and takes 63.753 ms. Readiness is only 0.848 ms in the original hitch. Thus this
failure is not explained by readiness work, the frame limiter, or eight initial
simulation steps. The exact population suboperation is not yet known. New opt-in
admission timings retain per-frame rescan, queries, configuration-stage deltas,
visibility/support and publication/restoration costs. The 750 µs preparation
slice remains soft between indivisible operations; no speculative population
behavior change is made before this attribution.

Shared preparation is committed as `13eba551`. The adopted production path and
profiled path share the conversion; the old query remains an explicit reference.
Debug build `reports/readiness_frame_adoption_20261202/build.json` is current with
unchanged native inputs. Recheck `20261202T004728999042Z` passes 272 placement
assertions; `20261202T004821669548Z` passes all 30 character lifecycle assertions
after adding opt-in population subphase recording. Both shut down cleanly.
Integrated walking, mining and explosion qualification after adoption is pending.

Post-adoption tower diagnostic `20261202T005011716593Z` is valid: 1,798 frames,
p95/p99/max 19.656/22.450/27.927 ms, 888 frames above 16.667 ms under the ordinary
60-cap/VSync policy. Cap jitter contributes to that count. The 179 ms population
hitch does not recur, so it remains unresolved; a lower maximum in this separate
run is not a matched whole-game improvement claim. New population subphase
recording executes without errors. Its 24 worst whole frames contain at most
0.561 ms of population work, so more targeted event retention is still needed.

The captured final tower view was inspected and contains the intended large
building, street, nearby homes and ordinary characters/vegetation. In its frozen
on/off/on diagnostic, all-visible geometry uses 3,973 draws and 2,179,063
primitives. Hiding model geometry removes 1,871 draws, with renderer CPU medians
about 5.2–5.3 ms visible versus 3.37 ms hidden and GPU 5.5–5.7 versus 4.60 ms.
Hiding ground cover reduces GPU median from 5.53 to 3.65 ms. Hiding structure
blocks increases draws to 4,459 by removing their occlusion benefit; disabling
terrain occlusion increases draws to 5,024. These contributions are not additive,
and visibility removal is not a proposed production change. Full quality,
collision, actors and the saved world remain intact.

### Cold character admission and ordinary actions — 2026-12-02

Action diagnostic `20261202T010509968326Z` uses unchanged latest Crystal Ridge
`b3c94506...`, the normal post-respawn fixture and full-resolution uncapped
rendering. Five mining contacts publish and settle; two handgun shots trigger
one paid-barrel explosion after a 16.688 m physical retreat. All action gates
pass, but 8 of 8,840 frames exceed 16.667 ms (9 exceed the 61 FPS budget) (p99 12.177 ms, maximum 35.173 ms).
The largest frame includes 33.431 ms drawing with only 5.45 million main-thread
cycles and no new drawing pipelines. The mining maximum includes 17.881 ms in
process, only partly covered by recorded publication work. Other spikes include
physics/before-process gaps and draw time. These remain unresolved; the route is
a diagnostic, not a capacity pass. Population work reaches only 2.451 ms here.
The lab now retains its 16 worst population frames independently of the 24 worst
whole frames, plus the last 32 actual admission records.

Two independent rendered, four-actor cold/warm probes isolate first-use character
preparation (`20261202T011020399006Z`, `20261202T011625549025Z`). The first actor's
render preparation takes 222.052 / 236.862 ms; the second probe splits that into
123.743 ms material/texture-array creation and 113.112 ms merged render surfaces.
Warm actor render preparation is below 1.5 ms; sleep activation is below 0.6 ms.
Both probes pass 12 posture/admission assertions. This proves an indivisible
first-use operation far above the 750 microsecond preparation slice. It does
**not** establish that the historical 179.337 ms tower frame had this same cause.

The candidate moves the existing immutable merged surfaces, exact index LODs,
shader parameters and original-resolution mipmapped texture images into the
existing versioned character geometry bake. GPU arrays are built when that
resource loads, before ordinary actor admission. Original edited materials/meshes
invalidate the baked render path; live source geometry remains available. The
first headless attempt saved empty texture-array pixels and is rejected, with
its logs retained in `reports/character_render_bake_20261202_final/`. The corrected
format stores CPU images explicitly and excludes GPU arrays from serialization;
`reports/character_render_bake_images_20261202/` records a clean bake process,
but its first rendered reload (`20261202T072309020449Z`) still rejects empty GPU
overrides. The corrected serializer explicitly clears dynamic shader texture
overrides before saving the authoritative CPU images. Cold probe
`20261202T072822083986Z` then passes cleanly: 1.634 ms first-use render preparation
and 14.620 ms total first-actor initialization. The first parity check
(`20261202T072943493071Z`) passes every texture-pixel and rendered-view comparison,
but fails 46 exact packet/LOD checks. The narrowed repeat
(`20261202T073110889457Z`) identifies index differences only. Existing merge code
was shifting shared PackedInt32Array indices in place, corrupting the source CPU
packet. It now duplicates full and LOD indices before offsetting. The final
immutable bake is in `reports/character_render_bake_immutable_20261202/`,
7,986,834 bytes versus the prior 1,213,565 bytes. Its strict rechecks pass below. No texture resolution, mesh detail,
population, collision or visibility policy is reduced. Render check
`20261202T073829817607Z` passes all 246 assertions: original packet immutability,
exact merged attributes/morphs, every LOD threshold/index, all texture pixels and
mipmaps, six original/baked rendered views, replacement identity and edited-source
fallback. Both contact sheets were visually inspected. The preceding 245/246
trial (`20261202T073504895239Z`) had one test-reference error: it compared fallback
source meshes against the view switched to merged meshes; the corrected check
uses the retained original references. No production parity requirement changed.
Anatomy check `20261202T073936130738Z` passes 19 assertions, including independent
animated geometry, contacts, convex shapes and edit invalidation. Final cold probe
`20261202T074019716966Z` passes 12 assertions: render preparation 1.652 ms, total
first actor 14.186 ms, warm render preparation 1.118–1.312 ms and sleep activation
0.339–0.470 ms. These are scoped admission gains, not a whole-world FPS claim.
All bake source/output hashes match. Latest-world qualification remains open;
stable 61 FPS remains failed and no engine performance ceiling has been proved.
Binary `.res` resources now enter the walking lab's before/after source identity,
so changing the character bake cannot silently preserve a capture's validity.

The bounded `zombie_sleeper_runtime --admission-cost-only` probe declares 512 KiB
reports and zero world bytes, creates four in-memory actors and writes no captures.
Only matching completed receipts enter its two-ready log lifecycle; older logs
are hash-verified and cold-retained with their original run receipts still ready.
The source asset bake declares 1 MiB report and 32 MiB temporary output headroom,
atomically replaces its versioned asset, and keeps bounded attempt logs/receipts.

### Full-quality qualification after character bake — still failing

Commit `d7b9dcfd` is measured in two lightweight uncapped 1920x1080 routes on
unchanged latest Crystal Ridge `b3c94506...`, with ordinary respawn before setup.
Both engine runs are clean, source hashes remain unchanged (including binary
resources), and player movement/actions are valid. No heavy diagnostic counters
or component suppression are enabled.

- Tower frontage `20261202T074529100600Z`: 2,903 frames, 165.57 m physical travel,
  median/p95/p99/max 10.693/15.528/19.575/49.458 ms. There are 100 frames above
  the 61 FPS budget, including 91 above 16.667 ms. The worst frame spends
  47.811 ms drawing; the final retreat also contains mixed simulation/process
  and drawing costs. Recorder median/p99/max is 37/53/313 microseconds.
- Walking/mining/explosion `20261202T074936695060Z`: 8,921 frames,
  median/p95/p99/max 5.778/10.087/12.127/103.236 ms; eight frames exceed both
  thresholds. Five terrain mining contacts publish and settle, followed by a
  16.555 m physical retreat and two shots causing one settled barrel explosion.
  The 103.236 ms maximum occurs during ordinary walking, with 99.466 ms drawing.
  Mining reaches 15.874 ms; placement/retreat/firing retain additional failures.
  Recorder median/p99/max is 33/61/370 microseconds.

These runs reject stable 61 FPS and 20% headroom after the scoped character fix.
They do not assign the drawing stalls to GPU execution, command submission,
compilation or driver/OS waiting. The next diagnostic retains completed-device
GPU spans plus absolute CPU marker bounds, matched to actual draw intervals.
Retention ranks long matched draw intervals as well as CPU gaps/GPU spans, so a
wait outside the engine's first/last markers cannot silently fall out of the
96-frame evidence window. This mode remains diagnostic; no production renderer,
threading, quality, density, collider or frame-pacing policy is changed.

### Completed GPU frames and profiler-output control — 2026-12-02

GPU/CPU diagnostic `20261202T075808533675Z` completes with unchanged source/save
and 2,533 valid frames (maximum 39.899 ms). All 96 retained device frames have
GPU timestamps and absolute CPU bounds matched to recorded draw intervals;
none are reversed or truncated. Retained GPU spans reach 6.076 ms. However, the
run contains 29 gaps above 10 ms outside measured physics callbacks: 13.665 to
19.483 ms, recurring about every 1.02 seconds. This is diagnostic evidence with
substantial overhead, not a game-capacity result.

The stdout-suppressed control `20261202T080551832295Z` keeps the same renderer,
quality, save, route, completed-device capture and error reporting. All 29
periodic gaps disappear: zero outside-physics gaps above 10 ms in this repeat.
This identifies profiler stdout as the cause of those added periodic gaps;
it does not explain the earlier lightweight 49/103 ms drawing stalls. Godot's
[quiet CLI mode](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html)
retains errors. The test emits its required completion marker on stderr and
retains preparation, all frames and timings in JSON/binary evidence. Quiet mode
is rejected unless render diagnostics are explicitly requested.

The quiet diagnostic still fails: 2,493 frames, 231 above 16.667 ms,
p95/p99/max 18.522/24.275/43.021 ms. Its two longest frames contain 13.299/15.399 ms
of physics callbacks (two steps), 7.184/7.708 ms process-to-draw work and
16.802/15.411 ms drawing. Corresponding GPU spans are 5.418/5.349 ms; CPU
`Setup 3D Scene` to `Setup Sky` gaps are 7.313/7.282 ms. Retained GPU spans reach
6.011 ms. These are simultaneous CPU render preparation/simulation costs, not
proof of a GPU ceiling. Adjacent timestamp gaps are not individual function
profiles. Readiness consumes 2.307/2.655 ms across 42 provider calls in those
frames; terrain occlusion, receive/publication and character work also contribute.
The next frame catches up three physics steps. Pipeline counters do not increase.

Recorder median/p99/max is 0.809/1.942/3.748 ms in the quiet trace, so it remains
intrusive. The exact calls inside renderer setup and the intermittent long
low-CPU drawing waits remain open. No production renderer/threading change or
engine-limit claim is justified by these captures. Return with narrower CPU/wait
attribution and matched changes, followed by lightweight building/action routes.

### Native stack attribution — 2026-12-02

The latest Crystal Ridge root is now
`fa1557bb36c9e468752bfd97dffeb76236f78a28b3736a6fbe3d9801370abf69`.
It changed between investigations, not during these read-only runs. Keep it
separate from the earlier `b3c945...` input. Stable 61 FPS remains failed.

The Windows system-wide recorder was blocked by profiling policy. The new
`--stack-sample --visible-render` diagnostic instead samples only the launcher's
own child process, selecting its earliest-created thread. It captures registers
and at most 64 KiB of stack while briefly suspended, always undoing that one
suspension before unwinding or symbol work. It performs no injection or policy
change. Controlled busy/sleeping fixtures pass before use on gameplay.

The first implementation (`20261202T084433101701Z`) unwinds during the route:
886 samples, median 10.752 ms unwinding and a 12.309 ms maximum capture pause.
Its 31.150 ms maximum / 394 budget violations are intrusive diagnostic evidence,
not an optimization result. Preserve this rejected measurement approach.

The corrected implementation keeps at most 4,096 snapshots in bounded memory
and decodes after the route, with the game paused. It never writes raw stack
memory to disk. Fixture `reports/frame_stack_probe/20261202T090434932471Z`
identifies 71 busy and 73 sleeping samples, all 145 with multi-frame stacks,
zero errors, median/max capture pause 41/649 microseconds. The earlier fixture
is `20261202T084235244584Z`; both receipts retain their exact probe hashes.

Tower repeat `20261202T090631941091Z` is valid, source/save unchanged and full
quality. It walks 165.57 m over 2,958 frames, median/p99/max
10.520/19.394/40.434 ms, with 118 frames above the 61 FPS budget. All 1,423 stack
samples succeed; median/p99/max suspension-call spans are 72/571/947 microseconds.
The ordinary frame recorder is 35/61/154 microseconds median/p99/max.
Unwinding costs remain visible but occur after measurement. Sampling is still
intrusive and cannot qualify capacity.

This distinguishes several operations, without assigning sampled functions an
inclusive duration:

- The first capture repeatedly waits through the NVIDIA Vulkan driver. The
  actual engine image's function bounds and embedded labels identify
  `fence_wait`, called from the frame-reuse path. This is corroborated by
  [the exact installed engine commit](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/rendering_device.cpp#L7267)
  and its [Vulkan fence implementation](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/vulkan/rendering_device_driver_vulkan.cpp#L2786).
  This does not establish why a particular GPU fence is late, nor prove it causes
  the historical 49/103 ms stalls. It is not dominant in the corrected repeat.
- Corrected tower frame 5443 takes 40.434 ms: 4.494 before process, 15.873 between
  process and draw, and 20.067 drawing. Its retained draw sample is executing
  the compute-dispatch command-recording path, not waiting on that fence. The
  sample's capture pause is 50 microseconds; one sample cannot explain all 20 ms.
- Frames 4829 and 4831 retain condition-variable waits through
  `WorkerThreadPool::wait_for_group_task_completion`, with callers in Godot's
  CPU raycast occlusion update/raycast path. These are different from GPU waits.
  They motivate a matched occlusion-cost control, not disabling culling in
  production or assuming every wait is waste.

`stack_analysis.json` joins samples to frames with an explicit approximately
1 ms clock margin and labels near-boundary assignments uncertain. It assumes no
intervening wall-clock adjustment. Large nearest-export displacements remain
unresolved; an unrelated export is not a recovered engine function name.
`stack_binary_evidence.json` retains hash-matched PE function bounds and candidate
string references; these are supporting evidence, not a complete symbol table.
Use `tools/analyze_frame_stacks.py <run>` for ready or cold evidence.

Action repeat `20261202T091152381566Z` also stays valid and source/save unchanged:
five terrain contacts, published/settled mining, a paid barrel, two shots and one
settled explosion. All 8,802 frames are retained: median/p99/max
5.764/12.618/22.678 ms, with 14 budget violations. All 2,626 stack samples succeed;
median/p99/max capture spans are 56/453/4,189 microseconds. The longest capture
pause is an explicit limitation, not removed from the frame data. The worst
frame's retained sample is in ordinary render-list work (37 microseconds capture),
and another slow frame samples native structure-query work. The historical
103 ms draw stall does not recur; do not label it fixed or infer an improvement
across save revisions. Complete details are in the adjacent stack analysis.

Next: perform matched controls
for the identified CPU occlusion/render-command costs, and capture the rare
long drawing stall directly. Preserve contacts, population, visible output and
save compatibility. Neither universal 61 FPS nor an unavoidable engine ceiling
is established by this diagnostic work.

### Occlusion and spatial-batch controls — 2026-12-02

Frozen tower control `20261202T092203992556Z` uses eight balanced ABBA/BAAB
windows, 32 warm-up frames and 64 retained frames each. Occlusion removes 916
draw calls (5,145 to 4,229) and 769,378 primitives (3,129,343 to 2,359,965).
Enabled/disabled frame medians are 7.103/8.081, 7.296/8.366, 7.032/8.101 and
8.391/8.441 ms in the four paired windows. The last pair shows drift; do not
claim a universal 1 ms saving. Culling remains enabled in production. Its
measured CPU waits do not justify disabling useful visibility work.

The preceding diagnostic route still fails: 2,706 frames, p99/max
24.549/36.000 ms, 235 frames above the 61 FPS budget. All sources and the current
`fa1557...` save remain unchanged. The frozen GPU medians are 5.889–6.434 ms;
this does not establish the worst GPU cost of arbitrary gameplay frames.

Separate-thread control `20261202T093255285735Z` fails before measurement:
the installed engine repeatedly reports empty-image texture updates. The owned
process is stopped by exact run token, and the failed logs/receipt remain.
No capacity result or production thread-model change is admitted.

Model inventory from `20261202T005011716593Z` contains 138 asset types, 1,893
visual pages, 3,320 material surfaces and 9,483 instances. A source-level
spatial-layout control retains exact models, poses and canonical storage while
varying the visual page's 32 m cell span. Its first native check
`20261202T093701758670Z` passes all behavioral checks but fails the old test's
fixed four-page expectation under the explicitly smaller layout. The corrected
signed-boundary expectation retains exact IDs/poses; recheck
`20261202T093807671771Z` passes all 78 assertions with clean shutdown.
The debug source build is `reports/model_page_span_20261202/build.json`.
Latest-world performance and interaction evidence is required before adopting
any spatial layout; the diagnostic flag alone is no production optimization.

The smaller 32 m layout completes tower walking, four terrain-mining contacts
and one settled barrel explosion in `20261202T094017811040Z`, with source/save
unchanged. It still fails: 4,388 frames, 716 above 16.3934 ms, p99/max
29.757/61.139 ms. The post-explosion view reaches about 7,600 draw calls.
This layout has not been adopted. A separate sparse-instance rendering control
retains dense MultiMeshes and lets the engine batch small groups of compatible
meshes; unsupported instance-dependent shaders keep their original path.

Rendered native trial `20261202T094720606576Z` passes sparse geometry, hiding,
transitions and shader fallback but fails its dense memory-accounting gate.
Charging only actually reserved sparse-node capacity restores the unchanged
100,000-prop memory bound. Trial `20261202T095114040039Z` then exposes two
first-deletion checks exceeding the bounded advance; unchanged dense neighbors
remain represented after draining, but the first mutation's synchronization is
unacceptable. The model horizon lacks the CPU transform-cache preparation
already used by surface-LOD vegetation batches. A first per-instance transform
write can therefore retrieve the live GPU buffer.

The production correction primes that CPU cache immediately after allocation,
before the authoritative full transform upload. The temporary transform is
completely overwritten; instance counts, poses, meshes, collision and source
records stay exact. Reallocation primes again. The corrected rendered trial
`20261202T095348506939Z` passes all 88 assertions and shuts down without engine
errors, including the former deletion failure and dense memory gate. This is a
scoped correctness/budget result, not a whole-world 61 FPS claim. The combined
tower walking/mining/explosion test and matched first-write/sparse-draw controls
are running under `20261202T095527711640Z`; retain their full outcome before
promoting the optional rendering strategy.

The first-write counterfactual in `20261202T095527711640Z` confirms the model
edit mechanism on the installed renderer: four uncached writes take
8,133 / 8,620 / 8,185 / 8,726 microseconds; cached writes take 4 / 5 / 5 / 4.
All eight complete buffers match their authoritative input after timing.
The paired sparse-draw windows do not show a reliable CPU improvement and
increase draw/primitives counters (5,743 to 7,584 draws in that view). The paired
JPEGs were inspected and are byte-identical; this does not establish lossless
pixel parity. The sparse strategy is not adopted as a production optimization.

The full route in that capture completes three terrain-mining contacts and one
settled explosion, but fails source consistency because runtime files changed.
Its 62.327 ms maximum and 876 budget violations are retained as invalid
qualification evidence. Retry `20261202T100305113896Z` never launches because a
headless engine check starts during admission. Retry `20261202T100539578960Z`
completes gameplay but is invalidated solely by unrelated standalone test edits.
The guard now hashes every production input and follows the harness's literal
test-resource dependency closure, falling back to the full test inventory for
ambiguous dynamic roots. Its negative control still rejects loaded-helper and
production changes. Old captures are not retroactively made valid.

Retry `20261202T101344915954Z` also completes all activities but correctly fails
source consistency after `addons/world_runtime/generate_world_task.gd` changes.
It retains 4,385 frames, p99/max 30.135/48.515 ms and 877 critical frames.
A source-identity inspection also ran during part of walking; this extra observer
work further limits capacity interpretation. No all-frame success is inferred.
The current native cache fix is verified at operation/fixture scope; a clean
full-route qualification and the sustained submission-cost fix remain open.

### Callback attribution and catch-up preparation — in progress

`--callback-profile` enables diagnostic-only per-node physics brackets, plus
animation/intent/movement/ragdoll attribution for live characters. Equal-priority
markers preserve scene callback ordering and measure internal plus regular
callbacks, not the later PhysicsServer step. Internal children and non-default
thread groups are reported as uncovered. The original implementation follows
the documented [Node ordering](https://docs.godotengine.org/en/stable/classes/class_node.html);
no upstream code was copied. The [calibration](../../reports/checks/20261201T095951522976Z/run.json)
separates a 1,202 µs parent from its 3,603 µs child and excludes a disabled subtree.
Only bounded worst-frame detail is retained; profiling cannot qualify capacity.

The [first callback capture](../../reports/checks/20261201T100401003006Z/run.json)
has 2,971 frames, p99 25.520 ms and maximum 49.610 ms. The
[finer capture](../../reports/checks/20261201T101430552665Z/run.json) has 3,356
frames, p99 21.749 ms, maximum 46.583 ms and 103 critical frames. Both fail.
Slow clusters combine character movement/intent, repeated physics ticks,
corpse preparation and terrain collider attachment. Animation and static-batch
physics callbacks are smaller in these samples. For example, frame 2,460 contains
18.049 ms of physics callbacks over two ticks and 5.141 ms of terrain staging.
Nested subsystem timings must not be added to their enclosing spans. The original
first-interval physics counters also included the untimed boundary frame; the
recorder now resets them there. Historical frame cadence remains valid.

Character admission and corpse restoration previously received a fresh 750 µs
construction slice per physics tick. They now admit one preparation slice per
rendered frame; readiness/cancellation and ordinary active simulation still run
on every tick. This prevents catch-up from multiplying background preparation.
The [lifecycle regression](../../reports/checks/20261201T102726875044Z/run.json)
passes 30 assertions with a clean exit, including eight same-frame calls yielding
one slice, progress next frame and coverage loss cancelling after a consumed slice.
The earlier admission refusal and fixture cleanup failure are retained at
`20261201T102314061351Z` and `20261201T102540932557Z`. The latter passed assertions
but leaked an unattached fixture UI; the fixture now parents it normally.
These in-memory checks declare zero saved-world output without changing budgets.

`--actions` appends 25 seconds of continuous held-pickaxe mining, recovery, normal
paid barrel placement, retreat, handgun fire and explosion recovery after walking.
Supplies are provisioned before measurement in the temporary world. No timed
screenshots, deep inspection probes, teleports, direct damage or direct detonations
are used. Action completion and nonempty phase coverage are mandatory for validity;
all equipment, interaction and recovery intervals remain in the cadence record.
The original 37-second trials (`20261201T102907165476Z` and
`20261201T103424301360Z`) are retained failures: the first did not own melee mouse
input, and both reached player death. Synthetic melee now captures the engine
mouse normally. The controller retreats sideways clear of the mined hole and
checks at least 9 m of actual separation before shooting; it does not teleport,
disable enemies or suppress damage.

The [corrected diagnostic action route](../../reports/checks/20261201T105430084387Z/run.json)
is valid: five terrain contacts publish and settle, the player retreats 16.855 m,
and two ordinary handgun shots produce one settled explosion. The save root and
runtime source identities remain unchanged. It still fails: 6,549 frames, p99
21.146 ms, maximum 119.406 ms, 252 critical frames. The largest frame contains
67.391 ms inside handgun equipping, before the explosion, with no new draw-time
pipeline compilation. Its weapon/adapter/aim setup is 13.750/9.766/4.552 ms.
Barrel retreat also exposes a separate rendering limit: roughly 6,404 draw calls,
4.73 million primitives and median delayed GPU time 17.222 ms. That sustained
rendering cost cannot be solved solely by scheduling character preparation.

The handgun presentation candidate prepares one hidden weapon and muzzle effect
during loading and retains them across holsters. The action adapter still owns
and restores the active animation/morph snapshots; dormant scenes cannot fire,
reload or animate. [87 handgun assertions](../../reports/checks/20261201T105937830431Z/run.json)
pass with clean exit, including repeated scene reuse, exact body restoration,
paired animations, ammunition and no additional reload completion. This uses
Godot's documented [hidden-scene pipeline preparation](https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html)
without importing code or reducing presentation quality. The
[same-route candidate](../../reports/checks/20261201T110110400901Z/run.json)
is valid with five mining contacts, two shots and one settled explosion. Handgun
equip falls from 67.391 to 12.764 ms, with weapon setup falling from 13.750 to
0.071 ms; 62.825 ms of presentation preparation now occurs during loading.
The first firing-phase frame falls from 119.406 to 30.439 ms, still over budget.
The complete 5,672-frame route still fails: p99 21.872 ms, maximum 41.960 ms,
238 critical frames. This does not demonstrate a whole-route p99 improvement.
Barrel placement/retreat accounts for 219 critical frames; frozen-view owner
comparisons are the next prerequisite. Memory, remaining GPU/publication tails,
strict capacity/pacing routes and broader player cases remain open.

The [frozen-view diagnostic](../../reports/checks/20261201T111301836449Z/run.json)
also completes all actions and preserves the source identity/save root. Its
5,932-frame route still fails: p99 21.801 ms, maximum 33.298 ms, 258 critical
frames. After gameplay, visibility controls restore each owner between windows.
Structures account for 3,190 of 6,420 draw calls and about 4 ms of render-thread
time in this view; terrain accounts for 3.30 million of 4.80 million primitives.
GPU baselines drift between windows (roughly 10–15 ms), so their differences are
attribution evidence, not a paired candidate speedup. The post-measurement JPEG
was inspected: coastal grass, distant structures and the handgun are visible.
It is a diagnostic framing witness, not visual acceptance. Peak sampled RAM is
4.38 GiB (warning, not an exceeded gate). The first retention attempt used an
outdated duplicate archive ceiling; original data stayed intact, then normal
receipt-owned retention completed with the approved additional 32 MiB. Admission
and archive writing now share one ceiling constant. Shadow-versus-visible-pass
attribution is the next check before a rendering change.

The [shadow/pass diagnostic](../../reports/checks/20261201T111910558722Z/run.json)
removes only 402 structure shadow draws, compared with 3,190 total structure
draws; visible-pass submission is the larger issue. Room lamps, doors, windows
and furnishing pages contribute many material submissions behind the landscape.
The [exact-terrain occlusion probe](../../reports/checks/20261201T112624293914Z/run.json)
uses 96 current meshes, 1,108,800 geometry bytes and 59,218 triangles after the
ordinary route. Repeated disabled/enabled windows reduce 6,357 to 4,719 draw calls
and 4,734,212 to 3,329,678 primitives. Render-thread medians are 8.20/6.10 and
8.16/6.50 ms; GPU medians drift, so no universal GPU speedup is inferred. The
1920×670 central image region is pixel-identical for candidate and repeat control.
The retained candidate JPEG was inspected. This uses the documented
[Godot occlusion system](https://docs.godotengine.org/en/stable/tutorials/3d/occlusion_culling.html),
without importing code, simplifying the visible mesh or shortening draw distance.
The preceding ordinary route still fails: 5,960 frames, p99 19.523 ms, maximum
36.315 ms and 262 critical frames. Post-route culling cannot qualify that route.

The streaming candidate reuses published CPU arrays, with 96 nodes / 2 MiB,
one engine upload per frame and an incremental 250 µs selection slice. Mesh
replacement invalidates its occluder in the same scene operation; inactive
parents also hide their occluders immediately. Retiring geometry stays charged
until freed. The [first lifecycle/equivalence check](../../reports/checks/20261201T113630515356Z/run.json)
passes 649 assertions with clean exit. The stronger actual-resident-swap check
also passes [649 assertions](../../reports/checks/20261201T114529514262Z/run.json).
Full project compilation passes 1,780 scripts with unchanged inputs at
`reports/project_script_compilation/70bb20a7dc130d3e39dbd65fd64c1a733fe71510570ad4d13a5f7e01f99003ad/`.
The focused Python analyzer/launcher/retention suite passes 31 tests. These
checks establish scoped correctness; the strict integrated route below fails.

The [first strict candidate route](../../reports/checks/20261201T113932131230Z/run.json)
is valid with profiling disabled, five terrain contacts, two ordinary shots and
one settled explosion. The source save and runtime source identity remain
unchanged. It **fails**: 5,252 frames, p99 18.292 ms, maximum 37.516 ms, 126 critical
frames. Placement/retreat account for 84 of those frames; mining contains the
worst single interval. Occlusion has 96 nodes / 1,107,636 charged bytes, 237 total
uploads and maximum measured maintenance 1.037 ms. The 250 µs selection slice is
not a hard total-call bound: one engine upload or retirement is atomic and still
counts in the measured interval. These results cannot be directly subtracted
from profiling-enabled baselines to claim a whole-route speedup.

### Large island buildings — current priority

The user reports sustained 40–55 FPS around large buildings and elsewhere on
the latest islands. The lab now resolves flats/cathedral/tower landmarks from
the loaded plan, starts on a nearby published street, then uses ordinary walking,
turning and strafing. `--scene-render-control` adds diagnostic owner comparisons
without requiring actions. No new world or fixture is saved.

The [60-flat building capture](../../reports/checks/20261201T141328638698Z/run.json)
is valid diagnostic evidence: 3,587 frames, p99 23.519 ms, maximum 40.464 ms,
146 critical frames. The first walking phase contributes 142 of them; its p99
is 28.744 ms. Repeated static-model collision callbacks together take 8.315 and
8.840 ms in two slow frames. Other slow clusters combine character intent,
catch-up physics and terrain collider publication. Per-asset collision build
allowances multiply across model collections; this needs systemic work.

The inspected post-route image faces a close apartment window, about 50 m from
the initial street point. That frozen view has about 1,746 draws, 5.2 ms GPU and
2.4 ms render CPU medians. It does not reproduce sustained 40–55 FPS rendering
and cannot qualify other building angles. Hiding structure blocks also removes
their occlusion, increasing draws; visibility controls are not additive costs.
Production terrain occlusion is pixel-identical in the measured central crop,
but makes no draw-count difference at this endpoint. Source and save identities
remain unchanged. The credits-related launch interruption was resolved before
this run; no safety rejection or ongoing credit block remains.

Next: eliminate repeated collision construction/selection work, measure other
building views with lighting and model controls, and repeat strict unprofiled
walking/mining/explosions plus capped presentation. Wide MultiMesh pages and
cross-system publication budgets remain candidates, not proven engine limits.
No Godot limitation has been established and stable 61 FPS remains unqualified.

The first native collision candidate shares immutable convex shapes by the exact
world-space basis within each asset collection. Translations remain on separate
stable physics bodies; skew, reflection and nonuniform scale use separate keys.
Moving doors detach shared shapes before mutation, then retain their private
shape/body identities for subsequent motion. Last-user retirement frees the
cache entry, so the existing body/shape residency limits still bound memory.
Selection also traverses the existing bounds hierarchy instead of scanning all
world regions per asset. Authored records, readiness rules and collision extents
are unchanged. This is original project code, with no new imported dependency.

[244 static-placement assertions](../../reports/checks/20261201T143551475091Z/run.json)
and [34 door assertions](../../reports/checks/20261201T143629318007Z/run.json)
pass with clean exits. A 128-body fixture constructs four exact shape variants
and reuses 124; selection visits fewer than 80 nodes with 2,048 distant regions.
Rays, removal of a shared user, complete retirement, snapshot restoration and
moving-door isolation pass. The first run (`20261201T143319790584Z`) also passed
all assertions, but the launcher rejected its incorrect requested completion
marker; that original failed receipt is preserved. The corrected rerun passes.
The source/debug build receipt is `reports/collision_geometry_20261201/build.json`;
its native inputs remain unchanged during compilation. Shared debug/release DLLs
contain unrelated work and are excluded from the focused source commit. Rebuild
with `python tools/build_native.py --addon structures --target template_debug`.
Release, whole-frame improvement and wider-view qualification are still pending.

The first live candidate (`20261201T143846157354Z`) completed walking but failed
its post-route control: the test treated the horizon scheduler Node as a Node3D.
That receipt remains invalid. Controls now toggle the actual model collections.
The [corrected capture](../../reports/checks/20261201T144422909224Z/run.json) is
valid diagnostic evidence with unchanged source/save identities: 4,712 frames,
p99 22.047 ms, maximum 45.735 ms, 142 critical frames. The original 30-second
route has 139 critical frames, versus 146 in the pre-candidate capture; this small
observational difference does not establish a reliable whole-route improvement.
The added eight-second full-turn survey has three critical frames, p99 14.112 ms.
Model collision creates 640 bodies but only 98 shapes during these route
boundaries, reusing 2,146 shapes. The largest combined static-model callback in
the retained 24 worst frames is 1.514 ms, versus 8.840 ms in the earlier capture.

The [inspected outward apartment view](../../reports/checks/20261201T144422909224Z/barrel_render_view.jpg)
shows the street, grass and surrounding apartment blocks. Its roughly 5,037 draws
use 6.9 ms GPU / 5.5 ms render CPU medians. Hiding furnishings removes 2,353 draws
and about 2 ms of render CPU; disabling local lights removes 271 draws and lowers
GPU time to about 5.2 ms. These are diagnostic owner controls, not proposed quality
reductions. Terrain occlusion preserves the measured pixels but has no draw-count
effect at this view. The whole-frame target still fails: character motion guards,
catch-up physics and terrain publication remain significant. The 45.735 ms frame
contains 41.469 ms in the draw boundary but only 9.59 million main-thread cycles
there, without a new draw pipeline compilation. Its wait source is unresolved;
delayed GPU counters cannot establish a driver or engine limitation.

### Earlier baseline and terrain publication

| Baseline route | Frames | p99 / maximum ms | Frames above 16.667 ms |
| --- | ---: | ---: | ---: |
| Outdoor, isolated desktop, diagnostic | 4,452 | 12.106 / 43.366 | 3 |
| Saved position, normal desktop, diagnostic | 3,590 | 16.369 / 27.325 | 31 |

Evidence: [outdoor](../../reports/checks/20261201T063609330034Z/run.json),
[saved position](../../reports/checks/20261201T064753958891Z/run.json).
The legacy heavier route recorded populated-area walking p99 27.400/22.130 ms
and trader p99 24.737/21.685 ms across two laps each. Its
[full route failed](../../reports/checks/20261201T064121719152Z/run.json)
because this island has no legacy `coal_mine`; cave and later action coverage
were not reached. It is not a successful qualification run.

The separate [interaction run](../../reports/checks/20261201T065122129710Z/run.json)
completed shoreline blasts, four bucket transfers and mining, but failed the
lake waterline's unchanged 2 cm contact assertion. Outside explicitly marked
diagnostic intervals, mining/lake-blast/sea-blast p99 were 25.093/25.835/26.261 ms
and maxima 54.245/47.597/64.888 ms. These are diagnostic samples, not capacity
qualification: image/probe overhead and the older recorder's phase alignment
prevent causal attribution from those phase fields. Full raw intervals, including
capture stalls, remain retained. Do not label its 1.2-second capture intervals as
proved gameplay stalls or hide the failing waterline check.

The frozen post-walk render-scale control repeated ABBA/BAAB at an unchanged
2,468 draws and 2,495,806 primitives. Full-scale median GPU time was
6.638–6.723 ms versus 4.695–4.716 ms at half scale. This diagnoses baseline
pixel cost; **no resolution reduction was promoted**. Draw/process/streaming
tails still require attribution; delayed GPU samples do not identify the cause
of a same-numbered CPU frame. The 43.366 ms outdoor interval was chiefly before
process callbacks, without a new draw-pipeline compilation. Its cause is open.

The native terrain change batches visible-cut triangle/readiness accounting and
returns only entries that need activation. Scene mutation stays on the main
thread. It preserves empty-tile readiness, valid/freed bodies, ordinary bricks,
triangle pages, coarse owners, replacements and removals, and rejects malformed
publication inputs before mutating visibility. Per-owner temporary dictionary
keys/default containers are avoided. Equivalence and measured cost, not a
language migration alone, determine whether this change is useful.

Both native configurations build. The final
[planner regression](../../reports/checks/20261201T090856233010Z/run.json)
passes **643 assertions**. Forty alternating native/script comparisons over the
same 1,028 owners measure median **1.027 → 0.493 ms (52% less)**, excluding scene
setters, physics and drawing. The first native draft saved only 9%; reusing keys
and eliminating empty default-container allocations produced the final saving.

The first integrated attempt
([receipt](../../reports/checks/20261201T091033051504Z/run.json)) is **invalid**:
parallel construction work refreshed the palette before its controls existed.
The owning chat corrected initialization ordering. The subsequent
[clean diagnostic replay](../../reports/checks/20261201T091854777886Z/run.json)
walked 160.497 m over 3,061 frames, with unchanged source identity during capture,
p99 **21.948 ms**, maximum **31.631 ms**, and **139 critical frames**. This fails
the target and does **not** demonstrate a whole-frame improvement. Other source
changes landed between the historical baseline and this replay, so that difference
cannot isolate the terrain change. Within the final run, p99 spans were 7.658 ms
before process, 6.828 ms for process callbacks and 10.963 ms for drawing; delayed
GPU p99 was 8.467 ms. These overlapping/lagging spans are not additive or causal
proof. The worst frame includes collider attachment and zombie work; remaining
publication/physics/render tails need separate controlled attribution.

The [lightweight capacity repeat](../../reports/checks/20261201T092333297269Z/run.json)
is valid and fails qualification: **3,337 frames**, median **8.409 ms**, p95
**14.381 ms**, p99 **19.936 ms**, maximum **35.831 ms**, **86 critical frames**.
No diagnostic counters or render-scale experiment ran in that measured loop.
Thus removing diagnostic overhead does not close the target. Neither this run
nor the diagnostic replay is evidence that 61-cap display pacing passes.

The final [interaction repeat without screenshots](../../reports/checks/20261201T092636915423Z/run.json)
has **78 passing assertions and the same one failing lake-waterline assertion**.
Blasts, bucket transfers, mining publication, water conservation and unchanged
source-save root checks complete. Outside marked diagnostics, mining/lake-blast/
sea-blast p99 remain **29.337/25.274/46.535 ms**, with maxima
**53.985/38.357/76.543 ms**. Removing screenshot capture eliminates the known
capture stalls but does not produce a gameplay-performance pass. This remains
diagnostic evidence with first-publication probes and older phase alignment.

Final verification also passes [all 1,778 managed scripts](../../reports/project_script_compilation/d7b24324148c8a4f5fe49c4b1ea000cdfff0f1a9107f086ff07a67548196daed/run.json)
and 39 Python launcher/storage/frame-gate tests (one platform-specific skip).
Both terrain DLLs match current source signatures; automatic API extraction is
Ready at identity `7b747b0abb4b288a8a0d1cce668f9f2bdacd990babfb06077b54f21119760594`.
Rendered runs peak around 4.3–4.4 GiB private RAM, above the 4 GiB warning level;
this optimization does not establish a memory-budget improvement.

Reproduce the saved-position diagnostic with
`python tools/run_walking_lab.py --source Island_1703_b743c970 --start saved --seconds 30 --diagnostic --visible-render`.
Omit `--diagnostic` for the lightweight capacity gate; use `--pacing cap61` for
the separate pacing experiment. `--start trader` selects the saved trader's
approach; the default outdoor route remains available. Draft untracked runtime
sources are included in source consistency checks. Each capture reserves 2 MiB,
creates no world/export and retains two ordinary ready captures, archiving older
receipt-owned evidence. The approved bounded storage exception is recorded in
[development retention](../../docs/DEVELOPMENT_RETENTION.md).

Remaining closure requires repeatable full-resolution routes below the unchanged
61 FPS/headroom limits, first-arrival and sustained edit/combat/vehicle coverage,
valid cave/interior fixtures, corrected lake contact, clean exits and normal
display/human traversal verification. Investigate remaining tails from matched
raw frame boundaries before choosing another change; do not lower content or
relax the acceptance contract to turn these failures into passes.

## Acceptance contract

- Retain every measured walking frame. Any interval above 1000/60 ms is critical;
  a good mean or p99 cannot override a single failure. Loading/setup is separate;
  a death, respawn, menu, missing sample or capture overflow invalidates the route.
- The 61 FPS budget is 16.3934426 ms. Initial **20% headroom** means every frame
  at or below 13.1147541 ms in an uncapped capacity run. This is intentionally
  stricter than the older p99 <=20 ms / maximum <=50 ms performance gate.
- Uncapped, VSync-disabled capacity and 61-cap pacing are different experiments.
  A 60 FPS limiter cannot prove 61 FPS capacity. Engine post-draw cadence does not
  measure physical display presentation; display refresh/VRR must be qualified
  separately on the interactive desktop.
- Production actors, ground contacts and streaming remain active. Only initial
  route setup teleports. Route movement uses held keys and yaw steering with the
  normal player physics controller. The canonical save is read-only and hashed.
- Finite route passes do not establish universal world performance. Qualification
  must cover fields, populated streets, forests, shoreline, interiors, caves,
  streaming boundaries and combat/corpse accumulation, with repeats and human
  traversal. The first fixture is the already-tested Homestead outdoor route.
- Capture source/native/engine/save identity, actual viewport/render scale,
  adapter, presentation mode, cap, route state and exact frame IDs. Check source
  consistency and competing render jobs before/after. This is not proof that all
  unrelated background activity was absent during the run.

## Two recorder modes

`tools/run_walking_lab.py` is the bounded launcher. It uses the source project,
an existing save, the shared isolated-render runner and no export/world clone.

```powershell
python tools/run_walking_lab.py --seconds 30
python tools/run_walking_lab.py --seconds 30 --diagnostic
python tools/run_walking_lab.py --seconds 30 --pacing cap61
python -m unittest discover -s tools -p test_walking_performance.py
```

Qualification uses preallocated packed scalar samples, no frame dictionaries,
images, JSON serialization, trace flushing or GPU queries in the measured loop.
Binary compression and analysis occur after measurement. The recorder's measured
callback overhead is retained, not subtracted from cadence. This does not include
all signal dispatch/observer effects; matched instrumentation comparisons remain
required before a borderline success can be accepted.

Diagnostic mode adds delayed viewport GPU/render CPU counters, draw/primitive and
pipeline counts, terrain queue/stage work, vegetation/residency timings and native
main-thread cycle/CPU counters. Windows thread CPU time is coarse, not a precise
per-frame execution timer. GPU values can lag; do not correlate them to a current
frame as though they have matching IDs. Engine phase spans and subsystem work
overlap, so they must not be added together. Diagnostics cannot qualify capacity.
The heavy historical rolling recorder remains available for follow-up causes;
it is not enabled in the lightweight qualification run.

Both modes retain all frame cadence and positions, an index of every critical
frame, and a small worst-frame convenience table. Raw data is SHA-256 checked on
analysis. The gate's negative controls include a single 50 ms hitch hidden by a
10 ms p99, a 61-only miss, missing frames, NaN, overflow, death and cap changes.

## Diagnosis and optimization policy

First reproduce a failing route and locate the wall-time phase. Then vary one
factor, retain adverse controls and repeat in alternating order. A subsystem
timing correlation is a lead, not a cause. Prove the responsible operation with
matched input/state or a narrow counterfactual. Distinguish actual CPU work,
physics stepping, GPU work, pipeline compilation, streaming/publication and
engine/driver/OS waits. A render-thread wait is not fixed by merely moving more
code into C++.

Use native contiguous records/jobs, bounded publication, batched rendering or
GPU compute when measured total cost improves. Include transfer/readback,
synchronization, memory peaks and worst-case work. A rewrite is justified by
measured structural limits, not by language or API alone. Preserve save
compatibility, contacts, population and visible behavior; compare those alongside
performance before promoting a change.

## Proven first cause: LOD mesh switches synchronously read back GPU buffers

The light baseline walked 174 m with normal actors/streaming at 1920×1080.
Detailed repeats located 15–24 ms in `NativeStaticBatch::update_surface_lod`,
outside its selection/upload/cleanup timers. Ground-cover GDScript was generally
only tens of microseconds. The offending operation is the MultiMesh mesh switch,
not a slow grass-generation loop. Bounds lookup was an initial lead; the isolated
mesh-assignment control below identifies the narrower operation.

Godot's [renderer implementation](https://github.com/godotengine/godot/blob/master/servers/rendering/renderer_rd/storage_rd/mesh_storage.cpp)
contains a mesh-switch path that reconstructs bounds from a GPU buffer when its
local transform cache is absent. That source is architectural context, not a
claim that online master is byte-identical to the installed 4.7.2 Steam engine.
The installed-engine counterfactual establishes the observed mechanism:

- Two non-visible MultiMeshes had identical 215-instance buffers, custom bounds,
  counts and mesh geometry. The same real-world scene continued rendering behind
  the test. Only one variant received a single transform write **before** the
  full buffer upload, creating Godot's local cache without a GPU readback.
- Eight alternating windows of 64 actual mesh switches: uncached median
  **16.921–20.025 ms**; cached median **0.009 ms** in every cached window.
- All four before/after full-buffer equality checks passed. No mesh, instance,
  shader, terrain colour or render-quality change produced that difference.
- Resident cover buffers totalled 3,558,912 bytes at the measured endpoint.
  A CPU copy therefore adds about 3.4 MiB of transform data for that population,
  plus engine metadata (not a universal bound or motion-vector estimate).

The native change in `static_streaming.cpp` creates that CPU cache
before the authoritative upload, only for batches configured with surface LOD.
The full upload overwrites the temporary transform exactly. The instance-count
change path handles cache reallocation too. Existing residency/upload limits
bound the extra copy; ordinary non-LOD props keep their old behavior. Only the
source/debug structures DLL has been rebuilt and tested; release/export coverage
is not claimed. Shared DLLs also contain unrelated native work and are excluded
from this focused source checkpoint. Rebuild the source module with
`python tools/build_native.py --addon structures --target template_debug`.

### Measurement can hide this bug

Godot's [per-instance getters](https://github.com/godotengine/godot/blob/master/servers/rendering/renderer_rd/storage_rd/mesh_storage.cpp)
can create the same local cache. Inspecting transforms before timing can therefore
erase the very stall being investigated. Several existing vegetation witnesses
inspect per-instance transforms, so their timings cannot alone qualify the
previously uninspected ordinary walking path. Full-buffer retrieval used by this
counterfactual returns the data without creating that cache. Correctness capture
and intrusive inspection must run **after** the ordinary performance window.

## Results and limits

All runs below used the same canonical save hash, start, input route, source engine
and full render resolution; saves stayed unchanged. Async simulation is not fully
deterministic, so whole-route comparisons are observational. The isolated
mesh-switch experiment above supplies causal evidence for that operation.
See [compact evidence and identities](walking-lab-evidence.json); raw binaries,
metadata, logs and cold-archive receipts remain under `reports/checks/<run>/`.

| Run | Mode | p99 ms | Maximum ms | Critical frames / total |
| --- | --- | ---: | ---: | ---: |
| `095830327744Z` | Original, lightweight | 39.783 | 44.599 | 964 / 1,487 |
| `100306271619Z` | Cache fix, lightweight | 24.832 | 31.348 | 352 / 2,168 |
| `100601394117Z` | Cache fix, diagnostic repeat | 20.383 | 39.599 | 112 / 3,040 |

All IDs have prefix `20261128T`. **Every row fails the strict target.** The last
row's extra instrumentation and run-to-run variation prevent treating it as an
ordinary capacity result. In its retained worst frames, the most expensive cover
batch was 1.059 ms; the former 15–24 ms mesh-switch signature is absent. The worst
remaining interval has 34.525 ms in the draw boundary with tiny vegetation work;
other frames include long physics callbacks and collision publication. They need
separate controls and normal-desktop verification, not attribution to this fix.

The frozen post-route full/half-resolution control retained identical draw and
primitive counts but had substantial timing drift between windows. It remains a
diagnostic, not evidence for reducing resolution or a precise pixel-cost claim.
No resolution change was promoted. The display reports 60 Hz; these uncapped
engine timings do not establish 61 physically presented images per second.

Validation: seven analyzer tests pass, including single-hitch, missing-frame,
invalid-state, resolution and clock-corruption negative controls. The existing
`vegetation_final_handoffs --smoke` regression (`20261128T100850403453Z`) passes
with exact nearby grass pixels, stable population and repeated-source parity.
That smoke scope covers the grass/proxy handoff, not every vegetation species.
Its engine result passed; automatic post-run archival initially failed at the
archive budget. Evidence stayed intact; recovery is recorded in its receipt.
`static_lod_cache` (`20261128T101641714139Z`) also passes all 15 assertions on the
actual renderer: initial pose/custom-data bytes, repeated near/far mesh switches,
growth, shrinkage, pooled-page reuse and unchanged authoritative snapshots.
Godot generated both new tests' UID sidecars. All six retained frame traces were
reanalyzed, including cold captures, preserving the original invalid-run status
and every critical-frame count. Reanalysis checks the engine receipt too, so a
trace flushed before a cleanup error cannot later become a false valid result.

Rejected runs remain visible: `093954545104Z` failed the new driver's initial
type check. `094224464864Z` completed traversal but failed cleanup because a
physics observer remained connected after freeing the game. Observer teardown is
fixed; its timing data is retained as failed evidence, not clean qualification.

### Remaining requirements

1. Attribute the remaining physics/collision-publication and draw-tail spikes
   with matched controls. Do not infer a driver or Jolt cause from a broad span.
2. Repeat lightweight uncapped and 61-cap pacing on the normal desktop, measuring
   instrumentation influence and recording display/power state. Current isolated
   desktop results cannot close presentation behavior.
3. Extend fixtures beyond this one outdoor route to the matrix above, including
   live combat/corpses, dense streets and streaming boundaries. Zero critical
   frames and the stated headroom are required, not just improved averages.
4. Obtain human playtest approval before closing appearance or normal-play
   performance acceptance. Nearby appearance and brightness remain protected.
   The user explicitly authorized commit/push of this partial checkpoint on
   2026-11-28; that authorization does not claim the remaining FPS target is met.

## Evidence lifecycle

Each invocation admits 2 MiB report growth and zero world/scratch output before
creating its receipt. The packed trace has 24,000-frame capacity and a 1.5 MiB
compressed-file bound. Exceeding either fails the run. Source/native hashes and
the driver copy accompany the receipt; logs and small analysis stay ready.
The shared receipt selector knows the `walking_performance` family. This launcher
archives only that family's older completed captures, retains two ordinary ready
copies and honors `.retain`/`RETAIN_READY`. Reconstruction is verified before
exact owned files retire. No storage budget is raised, save removed or evidence
silently discarded. Archives restore using the repository's existing retention
workflow. A failed budget or maintenance operation remains visible.
The analyzer can also read/hash-check this family's cold files directly without
allocating a restored copy. The small `static_lod_cache` renderer regression
admits 512 KiB for logs/receipt and zero saved-world bytes; it writes no captures.

Original lab code/documentation is AI-assisted repository work under 0BSD,
reusing the existing repository's walking setup and instrumentation interfaces.
No external implementation or asset was imported.
