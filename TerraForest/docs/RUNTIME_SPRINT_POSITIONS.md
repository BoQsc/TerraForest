<!-- SPDX-License-Identifier: CC0-1.0 -->
# What repeats on the same street?

15 December 2026 · [Runtime architecture](RUNTIME_FRAME_PLAN.md#why-these-systems-first)

**Plan for both sustained cost and intermittent stalls.** All 6,672
single-step intervals in four settlement diagnostics took over 10 ms.
Even joining the cheaper work before drawing to the cheaper draw across
two nearby visits missed 10 ms in every matched settlement pair. At
the apartments that same test missed in over half the pairs. Removing
only a few extreme events will leave insufficient room for content.

## Full routes

The [walking recorder](../tests/walking_performance.gd) captured three
out-and-back passes per diagnostic on Wild Forest. Keep all 20,552
intervals. Each sprint was uncapped, Forward+, 1920 × 1080 at 1×.
The queue column counts **late** intervals with zero pending
[backend jobs](../addons/volumetric_terrain/terrain_backend.gd) at the
post-draw sample. The final column is the range of the specialization
compilation monitor within that run.

| Run | Frames | Late at 61 | Late with queue empty | Single tick over 10 ms / all single ticks | Specializations |
|---|---:|---:|---:|---:|---:|
| [Saved A](../reports/checks/20261215T095009993938Z/run.json) | 1,862 | 669 | 597 | 1,657 / 1,657 | 87–87 |
| [Saved B](../reports/checks/20261215T101337609708Z/run.json) | 1,840 | 696 | 670 | 1,658 / 1,658 | 87–87 |
| [Apartments A](../reports/checks/20261215T095739137334Z/run.json) | 3,084 | 118 | 118 | 1,377 / 1,779 | 91–91 |
| [Apartments B](../reports/checks/20261215T101624402066Z/run.json) | 3,049 | 80 | 79 | 1,549 / 1,793 | 91–91 |
| [Earlier saved A](../reports/checks/20261214T161802667382Z/run.json) | 2,017 | 477 | 444 | 1,725 / 1,725 | 95–101 |
| [Earlier saved B](../reports/checks/20261214T162036142949Z/run.json) | 1,933 | 561 | 526 | 1,632 / 1,632 | 99–99 |
| [Earlier apartments A](../reports/checks/20261214T162256358335Z/run.json) | 3,420 | 42 | 41 | 1,176 / 1,796 | 103–103 |
| [Earlier apartments B](../reports/checks/20261214T162513828686Z/run.json) | 3,347 | 37 | 37 | 1,314 / 1,797 | 103–103 |

Of 2,680 late intervals, **2,512** ended with that queue empty. A job
may have finished, been running or reached a separate staging queue.
Measure those stages directly. The draw compilation counter stayed at
zero. Seven runs also had constant specialization counts. Keep cold
loading, first use and other [pipeline compilation monitors](https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html)
in the test plan. The recorded counters cannot explain the recurring cost.

Save `7ea99014b9fe` used [native page diagnostics](RUNTIME_PAGE_TRIALS.md#moving-work-and-acceptance)
in A and [camera recording](RUNTIME_CAMERA_REPLAY.md#controls-and-scope)
in B. The source identities differ. The earlier save `a1756cbf76d4`
used the [basic and detailed tick observers](RUNTIME_TICK_TRIALS.md)
on one source identity. Keep their clock, memory, observer and other
activity warnings. These are observational pairs, unsuitable for
promoting an implementation or comparing FPS gains.

## What changes at nearby positions

The [offline comparison](../tools/compare_sprint_positions.py) validates
each sprint, reconciles each frame's microseconds and total ticks, then
matches only single-step intervals. Require the same numbered leg and
ground contact flag. Limit yaw difference to 0.01 radians. Each point
must be the other's nearest 3D player position under those conditions,
within 0.5 m. Break ties by earlier frame. No timing information enters
the matching. Keep unmatched frames in the full routes. Player position
does not guarantee identical cameras, animation, lighting or residency.

| Pair | Matches | Both late | Only A / only B late | Neither late | Both over 10 ms | Optimistic mix over 10 ms | Mean mix ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| Saved | 1,369 | 243 | 236 / 249 | 641 | 1,369 | 1,369 | 15.296 |
| Apartments | 1,602 | 21 | 70 / 52 | 1,459 | 1,093 | 1,045 | 10.733 |
| Earlier saved | 700 | 94 | 86 / 135 | 385 | 700 | 700 | 14.660 |
| Earlier apartments | 1,746 | 11 | 27 / 19 | 1,689 | 922 | 841 | 10.297 |

For each pair the mix is `min(before_draw_A, before_draw_B) +
min(draw_A, draw_B)`. Count the entire elapsed time up to pre-draw
once. This estimates sensitivity to the recorded variation. It cannot
predict a new cadence or the cost of a new architecture. Tightening
the distance to 0.25 m retains 1,259 and 655 settlement pairs.
Relaxing it to 1 m retains 1,382 and 703. Every settlement mix still
misses at either distance. The earlier saved pair covers just 700 of
1,725 and 1,632 eligible frames at 0.5 m. Avoid extrapolating its
matched fractions to the full route.

For pairs with exactly one miss, subtract the on-time member from the
late one. The five disjoint intervals below reconcile to the total
before rounding. These are mean differences in ms. The final column
counts pairs with higher main-thread cycle readings on the late frame
in the process callbacks and draw respectively. The two counts overlap.

| Pair | One miss | Total | Physics callbacks | Other before process | Process callbacks | After process | Draw | More cycles, process / draw |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Saved | 485 | 2.637 | 0.455 | 0.132 | 1.029 | 0.047 | 0.974 | 428 / 397 |
| Apartments | 122 | 6.745 | 1.491 | 0.300 | 1.467 | 0.080 | 3.407 | 105 / 112 |
| Earlier saved | 221 | 3.250 | 0.482 | 0.116 | 1.353 | 0.054 | 1.245 | 197 / 189 |
| Earlier apartments | 46 | 6.181 | 1.065 | 0.247 | 1.371 | 0.051 | 3.446 | 37 / 44 |

In the latest saved and apartment comparisons, draw counts differed
by only 5.59 and 6.27 on average in absolute terms in these pairs.
More cycles can reflect different work, memory access or clocks. Waits
can also extend the intervals. Equal draw counts say little about
which pass changed or what was uploaded.

For latest saved pairs late on **both** visits the process callback
mean was 3.516 ms, against 1.395 when neither missed. At the apartments
the corresponding values were 4.160 and 1.823 ms. The next measurement
should join changed owner IDs, bytes and application cost in process
callbacks with the pass that first consumes each change. Include draws
with no changes, track retirement and leave unassigned time explicit.
Keep fixed-step and renderer cost in the budget even after fixing spikes.

## Do the cover batches become expensive together?

The [ground cover owner](../addons/world_ecosystem/ground_cover.gd)
sends the same camera position to all nine native species batches.
Each [native batch](../addons/structures/native/static_streaming.cpp)
marks selection dirty after moving 4 m from its own previous selection.
The query extends its radius by 4 m. Radius changes and content updates
can also invalidate it. Each batch orders its own bounds by distance,
applies page and byte limits, preserves eligible resident prefixes and
updates shadows. A common focus can align their work. Their differing
bounds and limits make a shared final answer unsafe.

Each recording kept nine batch timings on its 24 longest frames.
Count a group when at least seven selection timers each reach 25 µs
on the same frame. The threshold is descriptive. These timers enclose
the dirty check and optional search. They do not prove a search, a
specific trigger, changed membership or an upload. The table shows
the mean combined callback time of all nine batches in ms. Selection,
cleanup and upload sit inside the total. The remainder includes detail
updates and overhead.

| Save and group | Frames | Total ms | Selection ms | Upload ms | Cleanup ms | Total at least 1 ms |
|---|---:|---:|---:|---:|---:|---:|
| Latest, seven or more | 48 | 2.188 | 1.043 | 0.174 | 0.078 | 48 |
| Latest, other | 48 | 0.226 | 0.017 | 0.048 | 0.037 | 4 |
| Earlier, seven or more | 54 | 2.058 | 0.987 | 0.191 | 0.101 | 54 |
| Earlier, other | 42 | 0.348 | 0.045 | 0.085 | 0.016 | 6 |

Across both saves 103 frames met the group condition at 10 µs,
102 at 25 µs and 17 at 50 µs. **Do not extrapolate these frequencies**
to the whole route. Subtract the entire nine-batch callback time once
from each recorded interval, keeping everything else fixed. The latest
four runs still miss 61 on 24, 24, 24 and 23 frames. The earlier ones
still miss on 24, 24, 20 and 21. That leaves **184 of 192** above
the deadline even with free callbacks. This omits secondary effects
on drawing and future frames.

The next cover test should record actual selection reasons, previous
focus, revisions, unchanged pages, post-upload detail inputs and first
use across **all** frames. Compare the [retained local experiment](RUNTIME_FRAME_TRIALS.md#what-survives-during-travel)
with one prepared list of candidate regions per view. A conservative
union of species bounds can reject a whole distant region only when
every member is outside its padded range. Retain the exact species
tests and ordering for all survivors. Include index maintenance in
cost. Stop if most bounds survive, memory rises or validation consumes
the gain. Staggering selection past the padding risks missing coverage.

## Reproduce

From `TerraForest`, read the original or archived inputs without
launching Godot, writing files or creating another world.

```powershell
py -3 -B tools/compare_sprint_positions.py reports/checks/20261215T095009993938Z reports/checks/20261215T101337609708Z
py -3 -B tools/compare_sprint_positions.py reports/checks/20261215T095739137334Z reports/checks/20261215T101624402066Z
py -3 -B tools/compare_sprint_positions.py reports/checks/20261214T161802667382Z reports/checks/20261214T162036142949Z
py -3 -B tools/compare_sprint_positions.py reports/checks/20261214T162256358335Z reports/checks/20261214T162513828686Z
```

Use `longest_frames_cover` for the two sets of 24. Sum the four
receipts for each save by group, then divide each time total by the
group's frame count and 1,000. Missing owner data remains unknown.

Original AI-assisted analysis of TerraForest captures. The comparison
and its tests are new 0BSD code. No external implementation was imported.
