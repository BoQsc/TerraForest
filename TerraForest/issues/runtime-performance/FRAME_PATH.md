<!-- SPDX-License-Identifier: CC0-1.0 -->
# Where the settlement frame time goes

14 December 2026. **Open.** Target every gameplay interval at or below
16.3934 ms, with a working reserve target of 13.1148 ms. The default 60 FPS
cap and VSync stay unchanged. Uncapped routes test capacity. A display
presentation test is still required.

## Reproduce the accounting

From TerraForest, run the following against a receipt directory. Omit
`--summary` for JSON including the complete route, each phase, the slowest
60 frames, the ten longest intervals, hitch sequences, observed horizontal
displacement and sampled callback owners. The tool reads retained captures
in place, including cold evidence.

```powershell
py -3 -B tools/analyze_frame_budget.py --summary reports/checks/20261214T142702091651Z
```

[Frame accounting](../../tools/analyze_frame_budget.py) calls the existing
walking validator first. It reconciles the recorded integer microseconds.
In diagnostics, subtract physics callbacks from the interval before process
and split the next interval into callbacks and the gap to draw. Draw includes
waiting. The five wall intervals add to the frame. Unprofiled runs expose
three intervals. Delayed GPU samples and nested callback owners stay outside
the sum. A late episode begins on the first miss after an on-time frame or
at the start of the capture. A continuing miss belongs to the same episode.

## What the long frames contain

The [callback capture](../../reports/checks/20261214T142702091651Z/run.json)
covered six sprint legs, a return and a complete turn in Wild Forest.
431 of 2,691 intervals missed the target, in 108 episodes. 65 were isolated.
The longest episode lasted 96 frames. Of the 431 misses, draw alone exceeded
the budget in three, and everything outside draw exceeded it in two. In 426
the combined cost crossed the threshold. This breakdown cannot predict the
effect of removing work or shifting it between CPU and GPU.

| Elapsed time in ms | Other before process | Physics callbacks | Process callbacks | Gap to draw | Draw | Total |
|---|---:|---:|---:|---:|---:|---:|
| On time | 0.72 | 3.23 | 1.51 | 0.29 | 8.36 | 14.11 |
| First late frame | 0.91 | 4.02 | 2.34 | 0.33 | 10.15 | 17.75 |
| Continuing late frame | 1.24 | 4.16 | 2.04 | 0.34 | 11.05 | 18.83 |
| Frames 6520–6579 | 1.16 | 4.28 | 1.62 | 0.44 | 13.10 | 20.60 |

The slowest window averaged 48.55 FPS and needs 4.21 ms per frame back
to average 61. The worst individual frame, 5086, spent 30.26 of 36.61 ms
in draw. All 43 multiple-step frames with a recorded predecessor followed a
late frame. Keep the simulation step intact. Inspect the first stall and
the extra physics work on the following frame separately.

The timing probes add work. The [unprofiled control](../../reports/checks/20261214T143909047990Z/run.json)
missed 138 of 3,162 frames. 126 occurred on the six sprint legs, 12 on
the turn. Its longest draw took 32.11 ms. GPU clocks and instrumentation
differ between these captures. Neither comparison estimates probe overhead.

Two independent 30-second sprints recorded in the shared checkout
illustrate why both the window and individual misses matter. Neither
had the lamp experiment enabled. These omit the return and turn.

| Route | Slowest 60 FPS | Late / frames | Episodes | Longest in frames | Worst ms |
|---|---:|---:|---:|---:|---:|
| [Saved position](../../reports/checks/20261214T145213112413Z/run.json) | 59.89 | 219 / 2300 | 104 | 9 | 30.955 |
| [Apartment front](../../reports/checks/20261214T145422933420Z/run.json) | 86.21 | 34 / 3468 | 24 | 3 | 28.195 |

## System coverage

A source scan covered 2,498 tracked Godot scripts, C++ sources and headers,
shaders, extension descriptors and scenes. Of these, 978 were under
`addons` and `demo`, including 87 files with process callback matches.
It also checked input handlers, pre/post draw hooks, workers,
synchronization, rendering submissions and file operations. A textual
match can belong to a tool, a dormant branch or an offline test. The
following runtime checks narrow that list. They do not prove every path
was exercised.

| System | Evidence and consequence |
|---|---|
| Player, world and physics | Trace the player step, world scheduling, readiness and actual actor callbacks separately. In the 24 worst snapshots zombie physics spans averaged 3.159 ms. Count active bodies, motion queries and scheduler work before changing cadence. Keep the physics owner and movement semantics. |
| Models, blocks and streaming | In those snapshots static batches averaged 0.342 ms of process work, terrain 0.322 ms, model paging 0.124 ms and the horizon 0.073 ms. Check publication and retirement together on boundary crossings and reverse travel. Keep mandatory collision and edits synchronous where required. |
| Water, ecosystem and vegetation | Water averaged 0.153 ms, ground cover 0.120 ms and forest 0.064 ms in the same process samples. Terrain polls workers and stages results. Water shares its own deadline with retirement. Check the combined cost when both publish. Separately measure the draw after canopy texture changes. |
| Character presentation and HUD | Human view averaged 0.302 ms and player view 0.054 ms. Preserve per-frame heading updates and measure minimap sampling separately from draw. Pre-draw work is outside the node samples. Keep HUD quality and responsiveness. |
| Drawing and presentation | Compare CPU intervals inside each recorded draw with completed GPU timestamps. In the [first native shadow capture](../../reports/checks/20261214T143650616920Z/run.json), all 553 late frames had matching GPU spans below 8.95 ms. In an [earlier low-clock run](../../reports/checks/20261214T140541113094Z/run.json), 585 of 1,373 exceeded 16.39 ms on the GPU alone. Check CPU waits and sustained GPU load independently. |
| Saves, authority, networking, interaction and effects | The local sprint covers live world updates. It cannot certify restore, save, co-op, mining, destruction, inventory, combat or crowd scaling. Exercise each explicitly before expanding the claim to these workloads. |

The callback samples include nested work and an unlabelled owner. Their
means cannot be added to the wall intervals or extrapolated to all frames.

## Local native shadow experiment

Only in the local working copy. Rebuild the structures debug extension
after storage admission if needed. The ordinary route has no lamp flags.

```powershell
py -3 -B tools/build_native.py --addon structures --target template_debug
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --settlement-turn
```

Append `--native-light-lists route` for direct native construction,
`--lamp-cache` to reuse unchanged selections, `--lamp-local` to retain
the nearby index across far shadow changes, or `--lamp-reuse` for the
additional buffer pool. The last three flags each require
`--native-light-lists route` or `--native-light-lists views`. The latter
profiles the GPU and checks images after timing. For the other route use
`--start flats --building-front` in place of `--start saved` and omit
`--settlement-turn`.

The local renderer reads published transforms, including masked leaves.
Each lamp uses only casters whose bounds can reach its range plus a
0.5 m margin. The full source remains for color, other lights and
fallback. New or edited geometry uses its ordinary caster. Changing a
lamp restores its full mask before draw, then rebuilds over multiple
frames. Allocation is charged against the existing horizon budget.
Streamed occlusion stays disabled.

| Unprofiled capture | Slowest 60 FPS | p95 ms | p99 ms | Worst ms | Late / frames | GPU MHz min / median / max |
|---|---:|---:|---:|---:|---:|---|
| [Control](../../reports/checks/20261214T143909047990Z/run.json) | 59.06 | 16.132 | 19.954 | 38.259 | 138 / 3162 | 2130 / 2505 / 2535 |
| [Cached](../../reports/checks/20261214T144220121859Z/run.json) | 62.09 | 16.243 | 19.195 | 35.780 | 141 / 3137 | 2385 / 2520 / 2535 |

This pair is mixed. The control clock spread exceeded 10%. The cached
version improved the observed worst window by 3.03 FPS but missed three
more frames and had a higher p95. Each process reached a memory warning
near 4.29 GiB private commit. Neither met the reserve target.

The direct native trial reduced median frozen point shadow GPU time
from 1.36 to 0.78 ms with unchanged pixels. The
[local index trial](../../reports/checks/20261214T144526689358Z/run.json)
reused 332 unchanged selections. All nine windows, eight extra views and
a moved lamp matched, including the first fallback and rebuilt frames.
971 of 1,040 preparation steps took over 250 µs, with a 1.802 ms peak.

The [first buffer reuse trial](../../reports/checks/20261214T144905309401Z/run.json)
reduced preparation work but **failed the engine check**. Godot reported
eight light pairing errors at teardown. Its frame times cannot qualify.
The follow-up hides spare objects while retaining valid layers and
allows restored lighting to draw before shutdown.

The [first retry](../../reports/checks/20261214T150656901784Z/run.json)
stopped before launch during an update to the shared timing tools.
It contains no gameplay samples. After the update, 91 Python tests,
[28 town-sign checks](../../reports/checks/20261214T150700854912Z/run.json),
[95 model-horizon checks](../../reports/checks/20261214T150709660181Z/run.json)
and [1,944 script compilations](../../reports/project_script_compilation/3fbcd148b129af21e3dc41f7887ffe0d410f30e4f02646363cda71b33cfdb719/run.json)
passed. The model tests cover the ordinary renderer. They do not prove
every edit with the local lamp experiment active.

The [corrected buffer reuse run](../../reports/checks/20261214T150901143784Z/run.json)
passed the engine and coverage checks, including teardown. It recorded
18.089 ms of preparation in 136 slices over 53 lamp changes. Four slices
exceeded 250 µs, none exceeded 1 ms and the peak was 618 µs. A complete
set was active at 2,640 of 2,776 pre-draw checks. 116 checks used partial
coverage and 20 used full fallback. The end state used 57,600 transform
bytes. These totals describe the measured work, with different clocks
and change counts across runs.

With the same scene held still, the median point shadow pass fell from
1.38 to 0.77 ms. The median whole GPU span fell from 7.30 to 6.69 ms.
There were 88 fewer draws and 189,608 fewer submitted primitives. All
nine frozen windows and eight additional angles had zero maximum pixel
difference. The displaced lamp also matched at fallback and after rebuild.
The profiled route still had 375 misses in 2,774 frames. This establishes
the scoped rendering result only. Full movement remains unqualified.

## Same-build route with buffer reuse

The two uncapped runs used the same runtime source hash, save,
resolution and sprint plus turn. The trial ran first. Both passed
coverage checks and missed the 61 FPS and reserve targets.

| Route | Slowest 60 FPS | p95 ms | p99 ms | Worst ms | Late / frames | Longest streak | GPU MHz min / median / max |
|---|---:|---:|---:|---:|---:|---:|---|
| [Reuse](../../reports/checks/20261214T151139518720Z/run.json) | 66.76 | 15.480 | 17.988 | 29.886 | 79 / 3232 | 6 | 2415 / 2520 / 2535 |
| [Control](../../reports/checks/20261214T151355036680Z/run.json) | 61.05 | 16.215 | 21.331 | 36.152 | 156 / 3249 | 12 | 2250 / 2490 / 2520 |

During the six sprint legs the count fell from 111 to 76. The return
went from two to zero and the turn from 43 to three. Reuse prepared 49
lamp changes in 16.775 ms total with a 640 µs peak. Full filtered lists
were active at 3,107 of 3,234 pre-draw checks. The control peaked at
4.29 GiB private commit and reuse at 4.28 GiB, both warnings.

**Keep this as a local trial.** The 5.71 FPS difference in the slowest
window is promising. The control clock spread was 12%, above the 10%
comparison limit. Average throughput was 81.06 FPS with reuse and 81.45
in the control. Frames above the reserve threshold increased from 1,141
to 1,265. The trial did not eliminate stalls. Frame 2250 spent 25.02 ms
in draw. Frame 4461 spent 12.87 ms before process and 14.71 ms in draw.
Inspect worker waits and simulation together in those two areas.

The trace separates horizontal position changes of at least 1 mm.
Excluding the first frame, reuse missed 47 of 674 frames with displacement
and 31 of 2,557 others. The control missed 53 of 671 and 102 of 2,577
respectively. Most of the observed difference occurred with unchanged
horizontal position. This group includes camera turns, blocked movement
and frames without a physics step. Verify actual travel separately.

The [apartment route with reuse requested](../../reports/checks/20261214T151611807289Z/run.json)
on the same build averaged 111.34 FPS, yet missed 81 of 3,345 intervals.
Its slowest 60 averaged 74.60 FPS, p99 was 19.125 ms and the worst frame
took 33.867 ms. All 3,347 checks retained the original light path. The
test allocated no proxy buffers and made no lamp selection changes.
This covers fallback, with no evidence of a benefit on that route.
The GPU ranged from 1,860 to 2,520 MHz. The earlier apartment baseline
had a different build hash. Measure overlapping publication and the
longest draws there independently of the settlement light experiment.

## Return criteria

Keep each variant local, switched off in ordinary play. The renderer
must preserve moving views, complete casters, full lighting, active
gameplay, interactions, and memory bounds. Exercise page retirement,
edits and moving leaves during lamp changes. Then require
[three alternating pairs on both routes](../../docs/FRAME_HEADROOM.md#delivery-order-and-return-criteria)
at comparable clocks. Track the slowest rolling 60, p95, p99, worst,
late counts, reserve, process memory and continuous coverage. Record
both the complete route and the time spent updating the lists. Keep
the display review and broader gameplay checks in the
[runtime plan](../../docs/RUNTIME_FRAME_PLAN.md) open.
