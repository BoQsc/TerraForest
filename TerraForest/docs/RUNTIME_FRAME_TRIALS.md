<!-- SPDX-License-Identifier: CC0-1.0 -->
# Testing the runtime design under load

14 December 2026 · [Architecture](RUNTIME_FRAME_PLAN.md) · [Baseline and budgets](RUNTIME_FRAME_EVIDENCE.md)

**Open.** The apartment route can average over 100 FPS and still hitch.
Reusing a tree-shadow binding shortened the affected draws on both
routes. On the denser saved route even the work before drawing averaged
over 10 ms in the slowest window. Reduce work on both sides of that
boundary. Drop automatic grouping of collision requests from the critical
path. It saved little on the observed requests. Keep normal play unchanged.

## What actually happened after a crossing?

The [apartment control](../reports/checks/20261214T151815503376Z/run.json)
ran 30 seconds in Wild Forest at 1920 × 1080, 1× Forward+, uncapped.
It retained 3,422 post-draw intervals. The mean was 113.99 FPS, the
slowest rolling 60 averaged 86.50 FPS and the worst interval took
22.068 ms. There were 982 intervals over 10 ms, 166 over the reserve
and 28 over 1/61 second. Simulation and movement remained active.

Count the first 100 ms after each 32 m player cell change, including
the crossing draw. Separately mark the draw that first received each
new tree-shadow mask and the following draw. The mask moves on a 16 m
camera grid. Its publication was one to five frames after the nearest
player crossing here. Overlapping windows count each draw just once.

| Intervals | Frames | Late at 61 | Median draw ms | Total excess over 10 ms |
|---|---:|---:|---:|---:|
| Crossing and mask | 24 | 10 | 9.141 | 144.68 ms |
| Crossing only | 90 | 0 | 4.742 | 109.81 ms |
| Mask only | 24 | 4 | 9.232 | 87.42 ms |
| Neither | 3,284 | 14 | 4.776 | 1,338.11 ms |

Excess is the sum of each positive overrun, with no credit for faster
frames. **79.6% of the 10 ms excess occurred outside both windows.**
Removing every overrun inside those windows would still leave 890
intervals over 10 ms and 14 misses at 61 under fixed remaining costs.
This accounting cannot predict how any change affects later frames.

The [earlier controls](../issues/runtime-performance/WALKING_LAB.md#tree-shadow-mask-at-the-16-m-crossing)
separated uploading the pixels from assigning the texture again.
Recalculate the joint groups on those movement recordings. Each cell
below gives late frames / all frames. All four used source
`225450a23b`. The counters for the retained publications are consecutive.

| Recording | Crossing and mask | Crossing alone | Mask alone | Neither |
|---|---:|---:|---:|---:|
| [Apartments, original](../reports/checks/20261214T125921441724Z/run.json) | 24/24 | 12/56 | 11/24 | 38/2,282 |
| [Apartments, binding reused](../reports/checks/20261214T125741276334Z/run.json) | 1/24 | 3/82 | 0/24 | 30/2,508 |
| [Settlement, original](../reports/checks/20261214T125425316725Z/run.json) | — | — | 12/12 | 188/2,142 |
| [Settlement, binding reused](../reports/checks/20261214T125604553349Z/run.json) | — | — | 3/12 | 330/2,037 |

The older runs show misses at crossings without a mask. They also show a
worse overall settlement result with reuse. Keep the existing binding
experiment local. Match clocks, movement and images before promotion.
Record the actual resource update and next draw for other materials
before adding a wider streaming reserve. Keep the settlement draw
investigation independent.

The new control used source `8389f24e71`, save `05d88273c8`, timing
stream `d6d1aa807e`. GPU clocks ranged from 2,025 to 2,520 MHz. Peak
private commit was 4.33 GiB, above warning. Dedicated GPU memory peaked
at 1.65 GiB. Route, engine, source, save and isolation validation passed.
The launcher stopped during post-run retention when the game opened.
The queued reuse test stopped before launch. The next idle lab runs
archived the control under its [receipt](../reports/checks/20261214T151815503376Z/homestead.archive.json).
Keep it separate from the fresh runs below.

### Apartment repeat after the save changed

The [new original](../reports/checks/20261214T153904352199Z/run.json)
and [reuse trial](../reports/checks/20261214T154230314868Z/run.json)
shared the updated save `a1756cbf76d4` and runtime identity
`f78f5e57d35b`. Both ran the unprofiled apartment sprint, traveled
over 308 m and observed 12 player crossings and 24 mask changes.

| Metric | Original | Retain texture binding |
|---|---:|---:|
| Frames | 3,395 | 3,409 |
| Mean / slowest 60 FPS | 112.89 / 70.03 | 113.53 / 86.54 |
| p95 / p99 / worst, ms | 13.584 / 18.322 / 66.124 | 12.931 / 15.219 / 18.324 |
| Over 10 ms / reserve / 61 FPS | 1,200 / 218 / 64 | 1,197 / 156 / 10 |
| Late in both / crossing only / mask only / neither | 14 / 0 / 8 / 42 | 0 / 4 / 0 / 6 |
| Mask and next draw, median draw ms | 9.390 | 4.948 |
| GPU MHz min / median / max | 1,995 / 2,235 / 2,520 | 1,995 / 2,190 / 2,505 |
| Peak private / dedicated GPU GiB | 4.33 / 1.65 | 4.32 / 1.65 |

Both clock ranges exceeded the comparison limit. Do not credit the
binding change with the reduction outside update windows. The original
66.124 ms frame spent 62.757 ms drawing outside both windows. The next
spent 23.233 ms before process. In the trial, the ten late frames
averaged 6.133 ms before process, 4.637 ms to pre-draw and 6.639 ms
drawing. Inspect the middle interval on the apartment route. Even
subtracting that section completely leaves 215 recorded intervals above
10 ms. The candidate still needs work in other sections.

### Returning to the saved position

The [reuse run](../reports/checks/20261214T154821853077Z/run.json)
preceded the [original](../reports/checks/20261214T155001616082Z/run.json)
here. Both used the same updated save and runtime as the apartment pair.
Each traveled over 301 m through 12 crossings and 18 mask changes.
The sampled GPU clock ranges were within 10%. The two mask tables use
the midpoint of the central two draw times for an even sample count.

| Metric | Original | Retain texture binding |
|---|---:|---:|
| Frames | 1,943 | 1,959 |
| Mean / slowest 60 FPS | 64.68 / 51.07 | 65.20 / 50.53 |
| p95 / p99 / worst, ms | 22.226 / 27.376 / 40.281 | 21.109 / 25.575 / 33.381 |
| Over 10 ms / reserve / 61 FPS | 1,823 / 1,616 / 585 | 1,855 / 1,621 / 602 |
| Late in both / crossing only / mask only / neither | 24 / 26 / 12 / 523 | 23 / 37 / 9 / 533 |
| Mask and next draw, median draw ms | 13.199 | 8.550 |
| GPU MHz min / median / max | 2,310 / 2,490 / 2,520 | 2,430 / 2,520 / 2,520 |
| Peak private / dedicated GPU GiB | 4.32 / 1.65 | 4.31 / 1.65 |

**Keep reuse local.** Fewer update misses and a better p99 coexist
with a worse slowest window and more late frames. The original spent
92.1% of its total 10 ms excess outside both event windows. Reuse
spent 93.0% there. Drawing was the largest of the three intervals on
545 of 585 and 546 of 602 late frames respectively.

The slowest original window averaged 6.535 ms before process, 3.650 ms
to pre-draw and 9.397 ms drawing. With reuse these were 6.742, 4.056
and 8.992 ms. At fixed remaining costs even a free renderer leaves
both window means above 10 ms. Eliminating the middle section instead
still leaves 1,741 and 1,752 intervals above 10 ms, including 159 and
134 above 1/61 second. These are bounds on the observed timelines.
Changing cadence could change tick placement and queue service.

### Would fixing one side of the draw boundary suffice?

**No.** In each original trace give one side of the host timeline a
best-case 5 ms ceiling. Keep the other side and any already faster
samples as recorded. Keep the order and number of ticks fixed. Each
cell gives remaining misses at 10 ms / 13.1148 ms / 1⁄61 second.
These are sensitivity tests, with no claimed change in actual FPS.

| Route and mask | Draw takes at most 5 ms | All work before draw takes at most 5 ms |
|---|---:|---:|
| Apartments, original | 1,131 / 149 / 18 | 607 / 56 / 7 |
| Apartments, reuse | 1,160 / 114 / 4 | 557 / 4 / 0 |
| Saved, original | 1,596 / 435 / 94 | 1,823 / 1,163 / 96 |
| Saved, reuse | 1,623 / 477 / 102 | 1,855 / 1,126 / 43 |

On the original saved sprint the best-case means in those two columns
are 11.699 and 13.414 ms. At the observed tick placement both
experiments miss the throughput target. Use the complete interval
as the acceptance gate. On
the apartment route, work before drawing is the stronger next target
after binding reuse. Do not enforce the 5 ms split on individual frames.

### Is catch-up the primary problem?

The [per-tick follow-up](RUNTIME_TICK_TRIALS.md) reconciles every step
in four more sprints and tests the movement owner at three densities.

**Start with one ordinary simulation step.** Three independent saved
diagnostics show the problem before catch-up. Split the recorded
motion at `physics_steps` equal to zero, one or at least two. The sum
of these step counts equals the independent tick count in each run.
Each cell in the first three columns gives intervals late at 61 FPS /
total intervals. The remaining columns consider single-step draws only.

| Diagnostic | Zero steps | One step | Multiple | Median frame ms | Median physics callbacks ms | Over 10 ms after limiting draw to 5 ms |
|---|---:|---:|---:|---:|---:|---:|
| [Saved, scene](../reports/checks/20261214T154413359771Z/run.json) | 0 / 196 | 524 / 1,685 | 59 / 59 | 15.321 | 3.704 | 1,560 |
| [Saved, species](../reports/checks/20261214T155142586441Z/run.json) | 0 / 309 | 355 / 1,752 | 26 / 26 | 14.660 | 3.729 | 1,649 |
| [Saved, pages](../reports/checks/20261214T160053061315Z/run.json) | 0 / 195 | 465 / 1,452 | 169 / 169 | 15.122 | 3.791 | 1,405 |
| [Apartments, pages](../reports/checks/20261214T155853374088Z/run.json) | 0 / 1,359 | 63 / 1,797 | 1 / 3 | 11.012 | 3.231 | 1,456 |

Every saved single-step frame exceeded 10 ms, even the fastest in each
recording. Every multi-step saved frame missed 61. The last column uses
`before_process_ms + process_to_draw_ms + min(draw_ms, 5)`. The physics
callbacks are already inside the first term. The page recordings used
a different source revision from the first two. All four include
diagnostics and their overhead. Treat them as evidence of repeated work
to investigate, without using them to qualify throughput.

Before any simulation rewrite, capture input, physics server, movement,
contact and event costs per tick, distinguishing first and later steps.
Require equal tick and event sequences and compare active contacts in
stable ID order. Keep genuine contact and collision work current. A
policy that merely suppresses a catch-up step cannot solve these misses.

## Can many consumers share collision work?

The [saved sprint](../reports/checks/20261214T145213112413Z/run.json)
recorded 6,715,303 model transform checks. The [apartment sprint](../reports/checks/20261214T145422933420Z/run.json)
recorded 5,161,464. These are differences between
`model_readiness_cache_stats.frame_checks` and the counter at route
start. Existing positive coverage proofs still check current transforms.
A parent can move before deferred notifications arrive.

The local test groups at most eight consecutive requests whose centers
are within two metres of the first. It asks the current native provider
about the enclosing box, enlarged by 1 cm for rounding. A negative result
retries every original request in order. A positive result is compared
against the independent uncached provider for every input. **No grouped
answer controls movement.** The experiment does not establish a general
geometric proof for transformed boxes or dependencies between requests.

The [in-memory check](../reports/checks/20261214T153242984928Z/run.json)
used 128 published model collections, six synthetic consumers and four
requests each. Sample 60 ticks, then repeat with copies shifted by 8 m
along X, Z or both. Each scale used six balanced pairs with a fresh
cache per window. The grouped path pays for grouping and all retries.
Report calls per window for individual / grouped queries.

| Workload | 1×, 1,440 requests | 2×, 2,880 requests | 4×, 5,760 requests |
|---|---:|---:|---:|
| Four close requests per consumer | 1,440 / 360 | 2,880 / 720 | 5,760 / 1,440 |
| Same requests, owners interleaved | 1,440 / 1,440 | 2,880 / 2,880 | 5,760 / 5,760 |
| Owner moved before publication | 1,440 / 1,620 | 2,880 / 1,800 | 5,760 / 2,160 |

All 47 assertions passed. Every answer matched across 362,880 requests
in the measured windows. The unavailable case had 720 negative answers
at each scale. A separate mixed pair returned ready and unavailable in
order. A 65th input invalidated the sample. The dense 4× case reduced
live transform checks from 737,152 to 184,192 per window. At 1×, failed
groups added 180 queries in the unavailable case. The headless check ran
while a separate game was open. Use the operation counts and answer
checks only. Its elapsed times cannot establish a frame improvement.

**Place the decision at the producer.** Only a producer that already
has independent nearby requests can offer them as one batch. Keep
sequential movement and contacts, unready areas, isolated queries and
uncertain revisions on their individual paths. Recheck all live owners
inside one synchronous call. Never keep a positive answer across a
mutation or a yield. A future native implementation must establish
containment in each local coordinate system and preserve unloaded-region
and block checks. Reject a policy that repeatedly retries negative groups.

The [first fixture](../reports/checks/20261214T152944853600Z/run.json)
and [first expanded fixture](../reports/checks/20261214T153220220509Z/run.json)
failed to parse due to local variable name collisions. The corrected
[dense check](../reports/checks/20261214T153030140815Z/run.json) passed
44 assertions before adding dispersed, overflow and unavailable controls.

### Does this carry over to movement?

**Reject automatic grouping of the observed stream.** It reduced query
calls by only 2.1% at the apartments and 7.3% at the saved position. At
4×, grouped queries won only two of six time comparisons on either route.
The best possible saving from eliminating this entire isolated check at
1× would be small compared with the earlier multi-millisecond frame deficit.

After the play session, the read-only save hash changed to `a1756cbf76d4`
and the saved starting point moved to X/Z 1185.84, 1115.90. These are new
workloads. The same source `f78f5e57d35b` and save were verified on both
routes. The [apartment diagnostic](../reports/checks/20261214T153714654084Z/run.json)
observed 37,467 requests in 1,803 ticks. The [saved diagnostic](../reports/checks/20261214T154050149673Z/run.json)
observed 41,559 requests in 1,805 ticks. Both replayed all requests from
61 sampled ticks, without overflow, changed collision totals or an answer
disagreement. These are calls reaching the structure provider from the
instrumented movement path. Other consumers and collision tests remain
outside the comparison.

Each cell gives individual / grouped values. Time is the median of six
window means per sampled tick. p95 is the median of the six within-window
95th percentiles. Pair wins count smaller grouped window times. No
simulated work was removed from the walking route.

| Route | Scale | Calls per window | Mean µs per tick | p95 µs per tick | Pair wins |
|---|---:|---:|---:|---:|---:|
| Apartments | 1× | 1,266 / 1,239 | 128.6 / 126.3 | 159.5 / 148 | 4/6 |
| Apartments | 2× | 2,532 / 2,478 | 236.4 / 239.3 | 292 / 296 | 3/6 |
| Apartments | 4× | 5,064 / 4,956 | 487.0 / 492.7 | 612.5 / 605.5 | 2/6 |
| Saved | 1× | 1,395 / 1,293 | 124.0 / 122.4 | 176.5 / 178 | 5/6 |
| Saved | 2× | 2,790 / 2,586 | 286.1 / 281.8 | 414 / 406 | 3/6 |
| Saved | 4× | 5,580 / 5,172 | 703.7 / 688.2 | 1,035.5 / 1,127 | 2/6 |

These are real first-scale inputs and synthetic translated copies against
the final world. All were available there. Only the separate headless
controls exercised unavailable answers. Several requests in the live
sequence can depend on previous decisions, so even the measured call
reduction may not be usable. The pending request list in
[actor navigation](../addons/world_runtime/native/actor_navigator.cpp)
is one place to investigate if it becomes costly. Preserve sequential
decisions and integration in [entity activation](../addons/world_runtime/native/entity_activation.cpp).
Revisit grouping only when a real producer can present independent,
spatially close requests and the total cost justifies it.

The [next comparison](RUNTIME_READINESS_PACKETS.md) uses the resident
roster as a source of independent boxes. It shares the live model
traversal while keeping each request and answer distinct, including
unavailable results. No movement decisions use the experiment.

The [quiet repeat](../reports/checks/20261214T161215131875Z/run.json)
passed all 47 checks, with the same operation counts and no answer
differences. On the ideal dense input at 4×, the median window mean
fell from 511.3 to 131.7 µs per tick and grouping won all six pairs.
With interleaved owners at 4×, the corresponding means were 460.9
and 462.1 µs. This confirms why the arrangement of real requests
matters as much as their count.

## Which renderer work is worth changing?

The [high-clock settlement diagnostic](../reports/checks/20261214T150901143784Z/run.json)
ran with the local lamp experiment. It was profiled, so keep its times
out of gameplay qualification. Of 375 late intervals, 374 had paired
device timings. None of those device spans exceeded 10 ms. Their median
was 6.279 ms and the maximum was 9.182 ms. Preserve the unmatched
interval. The [low-clock run](RUNTIME_FRAME_EVIDENCE.md#does-a-slow-draw-imply-an-over-budget-gpu)
shows why the device budget still matters.

On the CPU timeline, the largest recorded gap was between depth prepass
and resolve markers on 280 of those draws and in the opaque section on
76. These are elapsed intervals inside a draw. They include possible
waits. They do not measure shader execution. In a deliberately optimistic
calculation, subtract the **entire** largest gap on each matched interval.
150 still miss the 61 deadline and all 374 still exceed 10 ms with
everything else held fixed. One improved pass cannot establish capacity.

Use the [pinned Forward+ pass boundaries](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L1904-L1977)
to compare repeated owner submissions across depth, opaque and shadow
passes. In this build [automatic instancing](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L783-L816)
depends on adjacent compatible surfaces and excludes MultiMesh entries.
Count actual submissions before changing representation. Keep the
depth prepass and all visible owners in play. [Removing the pass](../issues/runtime-performance/WALKING_LAB.md#rejected-experiments)
changed pixels. A control that hides an owner can only help identify cost.

To reproduce from the retained data, join `late_render_matches.rows` by
`process_frame` to `frame` in the same capture. Count each pair of
`after` and `before` labels. Convert `gpu_span_ns` to milliseconds.
Test the residual using `frame_ms - largest_cpu_gap_us / 1000`. Preserve
unmatched frames in the full route and report them separately.

### What submits the work in the new saved view?

The [owner diagnostic](../reports/checks/20261214T154413359771Z/run.json)
kept all 1,940 intervals of physical movement. It missed 61 FPS 583 times.
After travel the world was stopped at the final view. Change one owner,
restore it, and compare the two references. Each window discards 32
warm-up frames and retains 64. Every reference draw and primitive count
must match, with a constant workload in the middle window. Times are
medians in ms for original / hidden or disabled / restored. The draw
column is the change in submission count during the middle window.

| Owner | Draws removed | Renderer CPU | Device | Frame |
|---|---:|---:|---:|---:|
| All structures | 2,422 | 5.77 / 2.60 / 5.64 | 7.64 / 5.66 / 7.08 | 9.03 / 6.41 / 8.47 |
| Models | 1,624 | 5.64 / 3.88 / 5.70 | 7.35 / 6.49 / 7.24 | 8.59 / 7.24 / 8.98 |
| Resident lights | 428 | 5.70 / 5.18 / 5.40 | 7.29 / 5.66 / 7.44 | 8.72 / 7.78 / 8.39 |
| All world shadows | 2,074 | 5.32 / 3.59 / 5.28 | 7.35 / 4.01 / 7.25 | 8.41 / 6.04 / 8.33 |

These controls overlap. Never add their differences or apply the changes
in play. The controls measure work exposed by a particular view. They
cannot estimate savings from an equivalent renderer. Peak private commit
was 4.44 GiB and dedicated GPU use was 1.65 GiB. Keep the memory warning.

**Reject the combined ground-cover control.** The reference changed from
4,906 to 4,899 draws and 3,864,736 to 3,854,656 primitives on restoration.
The [separate species check](../reports/checks/20261214T155142586441Z/run.json)
reproduced the same loss of seven draws and 10,080 primitives on boulders.
Each of nine individual plant and stone controls restored both counters.
Fern accounted for 240 draws and grass for 211. The grass control had
GPU medians 6.589 / 5.200 / 6.469 ms. The fern control had 7.295 / 6.597 /
6.681 ms. Repeat at several views and separate local shadows from colour
and depth before choosing geometry changes. Earlier [page merging](WORLD_RENDERING_CONTRACT.md#temporary-multimesh-grouping)
changed pixels. Retain the current pages and quality.

## Can ground cover reuse existing page data?

The [profiled apartment sprint](../reports/checks/20261214T154636141639Z/run.json)
with the local canopy switch had 119 intervals of at least 5 ms between
process and pre-draw. Its slowest 24 samples included seven in which
both native static batches and terrain callbacks took at least 1 ms.
Five paired the same batch cost with at least 1 ms in the ground-cover
script. None paired a 1 ms water callback with terrain. At frame 4025
the nine cover batches accounted for 3.156 ms of the 3.206 ms native
batch category. Selection took 1.776 ms and upload took 0.380 ms.
These are nested measurements. The remaining time includes level of
detail decisions. This diagnostic had 82 misses in 2,926 frames and
changes the cost of the route. Use it for attribution only.

The [existing selection](../addons/structures/native/static_streaming.cpp)
orders pages by distance to decide admission. It refreshes all the
[detail inputs](../addons/structures/native/static_surface_lod.cpp)
whenever it selects again. The local experiment preserves admission
order. It walks the two sorted key sets together for eviction and
retains numeric bounds and detail inputs only when the ordered resident
keys still match. Refresh shadow eligibility and force the detail
decision even at a stationary eye. An eviction, rewrite, upload, changed
parent or invalid cache takes the existing full path. Never retain node
pointers across retirement. The experiment is limited to partitioned
cover that owns the page transforms and has surface detail levels.

### Same-frame comparison at three loads

The [rendered fixture](../reports/checks/20261214T155620406492Z/run.json)
and [original against original](../reports/checks/20261214T155714282242Z/run.json)
each passed 58 checks. Both batches process each camera position in the
same frame. Switch the treatment between the first and second batch in
order A B B A B A A B. Each window has 24 changes in eye position and
two zoom levels. Report the median of eight window means in µs per
batch callback. The selection column is included in the callback.

| Resident pages | Original / trial | Selection alone | Trial wins | Two originals | Second wins |
|---|---:|---:|---:|---:|---:|
| 256 | 219.2 / 110.4 | 85.1 / 87.9 | 8/8 | 218.3 / 214.8 | 4/8 |
| 512 | 449.5 / 184.5 | 174.7 / 157.7 | 8/8 | 427.6 / 433.0 | 4/8 |
| 1,024 | 968.4 / 336.1 | 374.7 / 302.1 | 8/8 | 887.5 / 886.8 | 4/8 |

The callback improvement is larger than the selection difference.
Do not attribute the entire gain to changing the membership search.
Each scale matched page transforms, bounds, counts, mesh identities
and shadow modes through all 192 measured selections. This is a scale
test of stable pages. It does not multiply the whole game by four.

The [initial headless invocation](../reports/checks/20261214T155520311711Z/run.json)
lacked a renderer. The [first rendered attempt](../reports/checks/20261214T155539005721Z/run.json)
failed two refill comparisons using scene child order. The revised
check records order separately and compares page contents by location
after edits, changed parents, shadow changes, eviction and partial refill.
On 44 of 55 such frames at each scale, scene order differed even between
two original owners. All resident data checked by location and the final
authoritative snapshots agreed. Order remains relevant to moving-image
and submission checks. No visual equivalence is inferred from this test.

### Reselecting the real resident pages

The [apartment control](../reports/checks/20261214T155853374088Z/run.json)
and [saved control](../reports/checks/20261214T160053061315Z/run.json)
used runtime identity `56d1cbf989d0` and save `a1756cbf76d4`. The updated
local debug library includes the existing lamp experiment. Both runs
used the ordinary game path during movement and missed 61 FPS in 64
of 3,159 and 634 of 1,816 diagnostic intervals respectively.

After movement, stop simulation and leave the nine batches processing.
Mark selection dirty, then restore the camera focus before any batch
can run. The temporary focus never becomes a rendered view. Measure all
nine callbacks together, including selection, detail and cleanup.
Use original, trial, trial, original, trial, original, original, trial.
Discard eight frames then keep 24 per window. Report the median of four
window means per mode. Report p95 over all 96 retained samples per mode.
Compare consecutive pairs in their actual order.

| View | Instances / resident pages / detail pages | Median µs, original / trial | p95 µs, original / trial | Paired wins |
|---|---:|---:|---:|---:|
| Apartments | 64,302 / 1,579 / 972 | 1,525.6 / 781.2 | 2,323 / 1,140 | 4/4 |
| Saved | 76,872 / 1,819 / 1,133 | 1,819.8 / 952.8 | 2,215 / 1,502 | 4/4 |

All windows recorded 216 selections after warm-up. No pending or retired
pages remained. Upload and eviction counters were unchanged within and
across windows. Each end image matched the first in memory, byte for
byte. Every sampled frame in the apartment comparison had 2,358 draws
and 1,557,906 primitives. The saved comparison had 4,914 draws and
3,862,420 primitives. The [first harness attempt](../reports/checks/20261214T155819615450Z/run.json)
failed to parse before movement. The rerun declares the flag type and
checks the render counters as well as pixels.

**Keep this as a component result.** It measures full reselection at
fixed focus. Most frames in ordinary travel need no full selection.
An upload can invalidate a match before detail evaluation. Do not
count the measured difference as available every frame. Recheck
moving images, page coverage and readiness across direction changes
and edits. The image equality test has no human quality review.

### What survives during travel?

Use the same runtime and save as the two reselection controls. Keep the
original tree-shadow binding in both arms. Disable diagnostics. The
[apartment original](../reports/checks/20261214T160331731490Z/run.json)
ran before the [trial](../reports/checks/20261214T160553596764Z/run.json).
Each traveled over 308 m through 12 crossings and 24 mask changes.
The [saved trial](../reports/checks/20261214T160809770680Z/run.json)
ran before the [saved original](../reports/checks/20261214T161019179408Z/run.json).
All four kept streamed occlusion off with zero terrain and building
occluder publications. Peak private commit was 4.32–4.33 GiB, still
above warning, and dedicated GPU use was about 1.65 GiB.

| Route and path | Mean / slowest 60 FPS | p95 / p99 / worst ms | Over 10 ms / reserve / 61 FPS | GPU MHz min / median / max |
|---|---:|---:|---:|---:|
| Apartments, original | 108.38 / 84.12 | 13.704 / 16.503 / 33.385 | 1,302 / 246 / 35 | 1,980 / 2,280 / 2,505 |
| Apartments, trial | 108.84 / 84.43 | 13.696 / 17.293 / 28.506 | 1,348 / 241 / 48 | 2,040 / 2,190 / 2,520 |
| Saved, original | 64.28 / 48.54 | 22.307 / 27.587 / 41.919 | 1,780 / 1,630 / 591 | 2,265 / 2,520 / 2,520 |
| Saved, trial | 64.31 / 53.10 | 22.497 / 31.608 / 47.114 | 1,820 / 1,573 / 586 | 2,400 / 2,512.5 / 2,520 |

The apartment process-to-draw p95 fell from 4.212 to 3.985 ms. The
overall p99 and late count worsened and both clock ranges were too wide.
Late mask-window draws rose from 17 to 25. The 741 matching batch
selections could affect at most 741 of 3,268 frames through retained
detail inputs, even if they all occurred on separate frames and no
subsequent upload invalidated one. The membership search can also
change cost on a nonmatching selection. Record the frame IDs and actual
post-upload decisions before estimating how much budget is recoverable.

The saved trial had 651 matching selections. Its process-to-draw p95
fell from 5.308 to 5.136 ms and its slowest window rose by 4.56 FPS.
The p95, p99 and worst frame on the full timeline all worsened.
Moreover the original and trial covered 300.53 and 305.31 m with 12
and nine crossings, 18 and 17 mask updates and end positions 5.74 m
apart. The original exceeded the clock spread limit. Preserve these
as different movement outcomes. Do not assign the gains or regressions
to page reuse from this pair.

**Decision.** Preserve the tested improvement to the operation, disabled
and uncommitted. Neither route supports promotion. Avoid a larger
cache until actual per-frame savings justify its memory. Prioritize
the cost on ordinary single-step frames and repeated submissions
outside update windows. Return to this trial with the same route
endpoints, matched clocks, motion and interaction checks and three
alternating pairs per route.

The [normal town-sign fixture](../reports/checks/20261214T161251923535Z/run.json)
passed 28 checks, including independent preparation of the whole
catalog and reuse on first publication of the seventh title. The
[vegetation smoke test](../reports/checks/20261214T161258060524Z/run.json)
matched repeated source and nearby grass pixels with the population
unchanged. Both used the rebuilt debug library with the trial disabled.
They do not cover the new path during travel.

The [archived script compilation receipt](../reports/project_script_compilation/4322cfa0cef5abd2281378af57b44ce0c438802b5e6841e60b417fc5f53e90fe/summary.archive.json)
records 1,944 scripts compiled without errors. The local structures
debug binary matched the native build signature. The previous and
rebuilt library hashes begin `d66f2e09a540` and `c2bea9fab6e6`
respectively. Both full movement pairs in this section used the latter
binary, switching only the lab option.

## Reproduce the tests

Run from `TerraForest`. The first command is read-only and works on cold
walking receipts. Inspect `canopy.by_crossing` and
`frame_targets.one_side_5ms`. A missing log, counter gap or reported
overflow cannot support the joint partition. Exit 2 indicates a
valid route that missed the 10 ms budget.

```powershell
py -3 -B tools/analyze_walking_performance.py --targets reports/checks/20261214T151815503376Z
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --seconds 30 --pacing uncapped --sprint-jump --sample-clocks --wait-idle --canopy-path original
py -3 -B tools/run_godot_check.py static_placements --headless --timeout 120 --require MODEL_READY_CACHE_RESULT -- --readiness-cache-proof-only --readiness-sweep
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --sample-clocks --wait-idle --readiness-sweep
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --sample-clocks --wait-idle --scene-render-control
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --sample-clocks --wait-idle --ground-owner-control
py -3 -B tools/run_godot_check.py static_lod_cache --isolated-render --timeout 120 --require STATIC_LOD_CACHE -- --cover-reselect
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --seconds 30 --pacing uncapped --sprint-jump --sample-clocks --wait-idle --cover-reselect-control
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --seconds 30 --pacing uncapped --sprint-jump --sample-clocks --wait-idle --canopy-path original --cover-reselect
```

The opt-ins need the local harness. For the canopy candidate, replace
`original` with `reuse`. For the other route, interchange `--start saved`
and `--start flats --building-front`. Leave all other settings unchanged.
The query diagnostic samples one physics tick in 30 during travel, then
replays its observed structure queries synchronously against the final
world after timing. Inspect `readiness_sweep` in the receipt-owned
`readiness_cache.json` or `walking.json`. Grouping, synthetic pressure
and post-route controls remain separate from unprofiled gameplay.

The batch tests also need the local structures debug build. Reuse it if
current. The incremental command after [storage admission](DEVELOPMENT_RETENTION.md)
is `py -3 -B tools/build_native.py --addon structures --target template_debug`.
Append `--repeat-original` to the rendered fixture for the two-original
control. For the live pair remove only `--cover-reselect` for the
reference. Use `--diagnostic --callback-profile` with `--canopy-path reuse`
for the separate apartment callback profile.

**Still required.** Compare the slowest windows, queue ages, moving images, interaction
results and memory under the [acceptance plan](RUNTIME_FRAME_PLAN.md#execution-and-acceptance).
Only integrated movement at the stated content scale can demonstrate
headroom. Keep the 100 FPS, 61 FPS and presentation gates open.

Original AI-assisted investigation based on the project brief,
TerraForest source and local measurements. Prose and derived tables
are CC0-1.0. Original analysis and test code is 0BSD.
