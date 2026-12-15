<!-- SPDX-License-Identifier: CC0-1.0 -->
# What fills the draw interval

15 December 2026 · [Runtime design](RUNTIME_FRAME_PLAN.md) · [Earlier turn study](RUNTIME_TURN_MARKERS.md) · **Qualification open**

**Keep the current queue depth. Test the work that enters each pass
and the work before drawing.** The presenting thread waited on the prior
frame slot in thousands of frames. The waits were real, but removing
all the timed driver calls from our lighter trace would still leave
3,421 of 3,625 frames over 10 ms. Extra buffering risks older input
and leaves most of the measured cost in place.

Even with the Vulkan observer and GPU profiling off, the existing
walking diagnostic averaged **57.74 FPS**. Of 3,692 frames, 569 exceeded
10 ms before drawing began and 1,379 spent more than 10 ms in drawing
alone. These groups can overlap. Improving either side alone cannot
reach the design goal. This is diagnostic evidence on one machine.
The [normal gameplay gate](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
remains unchanged.

## Comparable work, different instruments

Four private-desktop runs used the same saved position, save
`7ea99014b9fe`, Godot 4.7.2 Steam debug build, RTX 4050 Laptop GPU,
1920 × 1080 Forward+, scale 1, uncapped. The first seven phases cover
the 30-second sprint and return. The last four are eight-second turns.
Every post-draw interval counts. The older [four-light turns](RUNTIME_TURN_MARKERS.md)
used a different save. Both new GPU profiles recorded zero local-light
sections on the turns. Keep their shadow workload separate.

| Capture | Frames | Mean FPS | Over 1/61 s | Movement / turn FPS | GPU MHz min / median / max | Stream |
|---|---:|---:|---:|---:|---:|---|
| [A · timed calls and GPU markers](../reports/checks/20261215T130633367062Z/run.json) | 3,650 | 57.08 | 1,993 | 51.03 / 63.12 | 780 / 810 / 1,110 | `3148f8c57921` |
| [B · timed calls](../reports/checks/20261215T131003642973Z/run.json) | 3,625 | 56.70 | 1,975 | 49.54 / 63.84 | 780 / 885 / 1,185 | `696eefd3305c` |
| [C · walking diagnostic alone](../reports/checks/20261215T131304932397Z/run.json) | 3,692 | 57.74 | 1,955 | 50.52 / 64.95 | 780 / 825 / 1,080 | `24ca61c5d356` |
| [D · timed calls, GPU markers and pass counts](../reports/checks/20261215T131653900027Z/run.json) | 3,191 | 49.93 | 2,419 | 42.52 / 57.31 | 780 / 817.5 / 1,095 | `dbca3a762f1d` |

Every frame exceeded 10 ms in all four runs. The game sources and
walking script matched across A–C. D added the marker summary to the
walking test. The once-per-second clocks cover the interior of each
route. The first and last second are excluded from clock selection only.
Peak private commit reached 4.40–4.57 GiB, above warning. Compare
per-frame structure and rough scale. One B/C pair, low varying clocks,
system memory pressure, and the extra work in D cannot establish a
small effect. In particular D ran materially slower. Keep its absolute
times out of any forecast of gains. These checks do not measure display
scanout, release performance or player input latency.

## The wait target

Godot [submits work and advances the frame slot](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/rendering_device.cpp#L7104-L7113).
When [reusing a slot](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/rendering_device.cpp#L7267-L7278)
the [Vulkan driver checks readiness, waits if necessary and resets the fence](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/vulkan/rendering_device_driver_vulkan.cpp#L2786-L2795).
A fence is the completion signal for a submission. Measure the actual
wait inside the call, including any scheduling delay. A reset without
a blocking call counts as zero time in that call.

The [reader](../tools/analyze_vulkan_draw.py) joins the host draw number
to the presenting thread. It checks ordered calls, elapsed bounds, one
acquire and present, the last submission's fence and the subsequent
reset. Two frame fences alternate. Additional submissions have separate
or empty fences. Each reset after the first targets the preceding
frame's final submission. The first reset has no observed producer
in each run. None of the three first frames blocked on that fence.
All **4,397 waits** matched the preceding submission. This identifies
the observed target, without measuring queue occupancy or the exact
instant the GPU signaled completion.

| Host mean in ms | Before draw | Draw | Acquire | All submits | Present | Wait | Other timed calls | Between calls |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 8.523 | 8.995 | 0.011 | 0.127 | 0.048 | 0.750 | 0.003 | 2.276 |
| B | 7.949 | 9.687 | 0.010 | 0.127 | 0.049 | 1.249 | 0.002 | 2.336 |
| D | 10.070 | 9.960 | 0.011 | 0.136 | 0.053 | 1.055 | 0.003 | 2.470 |

All columns after draw are inside it. Other timed calls comprise
resets and query results. Gaps cover only the intervals between
the first and last timed API calls. Work before acquisition and
after the last return is outside those gaps. QPC measures elapsed
time on the host. GPU timestamps run on a different clock.

| Run | Timed calls | Waited | Late without waiting | Still late with free calls | Still over 10 ms with free calls |
|---|---:|---:|---:|---:|---:|
| A | 25,411 | 1,357 | 1,369 | 1,619 | 3,512 |
| B | 25,659 | 1,728 | 1,053 | 1,487 | 3,421 |
| D | 22,430 | 1,312 | 1,423 | 1,999 | 3,131 |

The last two columns subtract disjoint timed calls from the same
host interval and hold everything else fixed. This is a sensitivity
check. Dependencies would change in a real implementation. In A the
48.044 ms peak had no blocking wait, 38.002 ms inside CPU markers
and only 0.334 ms in timed driver calls. Leave scheduling, locks
and unmeasured preparation open there.

## What the driver received

During [render graph recording](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/rendering_device.cpp#L7327-L7338)
the engine issues Vulkan commands. D timed each begin-to-end render
pass on the host. The 44,674 pass intervals fit in disjoint gaps before
submissions, 14 per frame. They contained **21,025,872 direct draw
commands** and **38,703,724 binding calls** for graphics pipelines,
descriptor sets, vertex buffers and index buffers. No observed indirect
draws or secondary command buffers. One binding call can bind several
resources or rebind an existing one. Do not equate this count with unique
materials or objects. The engine's high-level draw monitor has different
scope and can lag. Keep its values separate.

Mean pass recording accounted for 2.445 ms of the 2.925 ms between
calls during movement and 1.744 of 2.134 ms during turns. Even excluding
**all** these pass intervals and the timed driver calls leaves 3,118
frames above 10 ms and 1,280 late in D. This is a second, more generous
sensitivity check on the instrumented run.

The [timestamp slot](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/rendering_device.cpp#L7857-L7868)
links a pass to its preceding query marker. Require an unchanged ordered
list of 136 names and matching next-slot query counts. Sum adjacent
intervals on each clock independently and reconcile them with their own
full spans. The following means cover **1,834 matched turn frames** in D.
The four shadow passes share a marker. These are intervals following the
named markers. They can contain setup, other commands and waits. A GPU
interval is not exclusive shader time.

| Marker | Direct draws | Instances per draw | Draws with multiple instances | Binding calls | Host marker ms | Recording ms | GPU marker ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| Depth | 1,987.5 | 5.07 | 37.5% | 3,200.2 | 1.200 | 0.591 | 1.965 |
| Directional / spot shadows | 1,079.5 | 8.49 | 38.7% | 2,202.0 | 0.747 | 0.274 | 2.394 |
| Opaque | 1,987.5 | 5.07 | 37.5% | 3,210.0 | 1.122 | 0.509 | 5.426 |
| Transparent | 561.5 | 45.97 | 60.1% | 1,752.3 | 0.460 | 0.309 | 2.903 |

The four GPU intervals total **12.688 ms** of 14.513 ms. In D, 1,782
of 1,834 matched GPU spans exceeded 10 ms and 360 exceeded 1/61 s.
A had 1,998 of 2,021 above 10 ms and 200 above 1/61 s, with a 13.598 ms
mean. The last asynchronous query is missing in each run. Its host frame
still counts, 19.852 ms in D and 24.084 ms in A. Never add GPU time to
host time. Never assume that all recording is additional to the host
marker interval by comparing durations alone.

**Avoid a second opaque list.** Direct draws, instanced draws, instance
totals and vertex and index binding counts matched between depth and
opaque in all 1,834 paired frames. Pipeline and descriptor binding counts
differed in every pair. Godot already
[prepares and sorts one opaque list](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L1718-L1725)
and [uses it for depth and colour](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L1918-L1996).
The evidence supports reducing redundant work upstream of that list.
Matching counts cannot prove equal geometry or justify merging passes.
The [earlier depth control](../issues/runtime-performance/WALKING_LAB.md#rejected-experiments)
changed pixels. Retain the prepass.

**Separate transparent cost from draw count.** The transparent interval
used over half the opaque GPU time with less than a third of its direct
draw commands. Average instance count was already high and there were
about 337 pipeline binds per frame in that interval. Investigate coverage,
repeated shading of the same pixels, state changes and small draws
separately. The counters do not establish which dominates. Keep
[transparent order](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L2163-L2176),
alpha, fades and effects intact.

## Next implementation decision

The [follow-up surface study](RUNTIME_SURFACE_WORK.md) isolated
transform bindings on the shared opaque list. The local geometry
grouping control reduced submitted commands in every matched pair.
It did not reduce whole-route misses. Measure the cost to select,
repack and restore changed groups before testing a larger batch.

Run two independent experiments against the same street, apartment
crossings, held camera, turns and edits. The [existing owners](RUNTIME_FRAME_PLAN.md#ownership-and-the-new-frame-boundary)
keep their simulation, collision, picking, saves and network authority.
Do not add a renderer-specific network message, a mod callback per entity
or an alternative world database.

1. **Before drawing, follow changes from the fixed tick.** In C the
   movement interval averaged 19.795 ms. Physics callbacks used 5.341,
   process callbacks 2.386, the rest before drawing 1.400 and drawing
   10.668 ms. Track how many actual changes each fixed step produces,
   how many are published more than once before a display frame, and
   who consumes the intermediate values. Start in the existing native
   owners with a counter and a comparison against every original write.
   First test suppression of byte-identical derived writes. Consider
   coalescing distinct updates only for a visual consumer proven to
   observe the final sample alone. Interpolation may still require
   both poses. Preserve every ordered contact, action, transition,
   authoritative mutation and reliable delivery.
2. **During drawing, count work per visible surface before grouping.**
   Use the same native records for original and replacement content.
   First try a static page and an independently moving contributor.
   Record lifetime generation, old and new world bounds, mesh and
   surface revisions, material parameters, pose revision, layer masks,
   pass eligibility, visibility range, fade and shadow policy. Reuse
   current storage and existing identities. A package registers its
   resources once using the [existing content contract](RUNTIME_EXTENSION_DESIGN.md).
   Changing a mesh, attaching a child, modifying a material or
   unloading a package must invalidate all dependent records.
   A recycled slot must reject a stale job. Keep setup and UI in
   GDScript. No per-surface script dispatch.

First compare the unchanged path with a read-only replay. Count submissions
that could actually change under each rule. Pair candidate changes with
real pass totals, including rejected work and cleanup. An owner name or
a mesh's presence in a candidate set cannot identify a device draw.
Do not assign transparent cost to a particular asset without a
controlled differential measurement.

| Observation | First intervention to test | Stop if |
|---|---|---|
| Many identical derived writes, few true mutations | Suppress exact repeats at the native owner, retain current scene handles | A consumer expects the write or validation plus invalidation consumes the gain |
| Many compatible single-instance opaque draws | Reuse existing bounded instance storage inside the current visibility cells, split on all differing state | Larger bounds increase unseen work, picking changes, or combined pass time rises |
| Similar command counts, high transparent device cost | Compare the same camera and pixel output with conservative rejection of provably invisible whole groups | Draw order, alpha, reflections or shadows differ, or rejection costs more than it saves |
| A small change triggers large submission bursts | Compare dirty ranges against the existing whole-page update, retaining the current handoff on uncertainty | A new range fragments uploads, exposes stale coverage or delays a required interaction |

Use [the earlier page failures](RUNTIME_PAGE_TRIALS.md) as regression
cases. No last-frame-only visibility, streamed terrain or building
occlusion, model-specific rules, reduced density or render-scale changes.
Use the same owner with two interchangeable resource sets and a
data-only addon. Test replacement, unload, slot reuse, save/restore,
connected join, remote movement and reconnect. Verify equivalent
state and presentation and measure the cost of each invalidation.
The system should keep working if all example assets are replaced.
If a comparison cannot pay for itself on the same route, keep its
evidence and change the next experiment.

Return to normal unprofiled source and release runs on both routes,
including matched high and low GPU clock windows, the original
four-light workload where available, and [the separate apartment
stall](RUNTIME_COVER_ADMISSION.md#applying-both-local-changes).
Measure input age, 60 Hz simulation, 10 ms current-content performance,
13.1148 ms under added content and every 61 FPS deadline. Keep
the [promotion requirements](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
and [presentation checks](RUNTIME_FRAME_PLAN.md#preserve-presentation-and-play)
in force.

## Reproduction and limits

From `TerraForest`, read the retained captures in memory, including
cold records. Add `--all-markers` for every interval in D. The analysis
requires no Vulkan installation.

```powershell
foreach ($id in '130633367062','131003642973','131653900027') {
    py -3 -B tools/analyze_vulkan_draw.py "reports/checks/20261215T${id}Z"
}
py -3 -B tools/analyze_walking_performance.py reports/checks/20261215T131304932397Z --targets
Set-Location tools
py -3 -B -m unittest test_analyze_vulkan_draw test_analyze_turn_markers test_analyze_frame_budget
```

The `--targets` reader returns 1 for the ineligible diagnostic. To run
fresh checks, the **uncommitted local observation tools** are required.
From `TerraForest`, in separate processes, use the protected launcher.
Each successful diagnostic here returned 2, valid but unqualified.

```powershell
$route = @('--source','Wild_Forest','--start','saved','--seconds','30','--pacing','uncapped','--sprint-jump','--turn-sweeps')
$gpu = @('--render-gpu-stages','--quiet-render-profile')
py -3 -B tools/run_walking_lab.py @route --vulkan-draw @gpu
py -3 -B tools/run_walking_lab.py @route --vulkan-draw
py -3 -B tools/run_walking_lab.py @route --diagnostic --sample-clocks
py -3 -B tools/run_walking_lab.py @route --vulkan-passes @gpu
```

The [first attempt](../reports/checks/20261215T130219848736Z/run.json)
used a relative library path and failed Vulkan instance creation.
Godot fell back to Direct3D. Exclude it. The corrected manifest uses an
absolute path. The walking check rejects a different driver.

The lab uses the standard [Vulkan loader layer interface](https://github.com/KhronosGroup/Vulkan-Loader/blob/main/docs/LoaderLayerInterface.md)
in the protected launch environment. It targets one Win64 Godot
instance and device and the pinned renderer's commands. No registration,
driver changes or global environment changes. No copying of upstream
headers, implementation, art or dependencies into the game. Existing
external Windows, Zig, Godot and graphics tools retain their terms.
The probe times selected calls inside the drawing callbacks only.
Wall times do not identify thread scheduling, GPU idle time or all
driver work. Per-call observation, environment tags, engine profiling
and differing clocks all limit precision.

The walking lab admits 3 MiB extra for 65,536 bounded timing records
and another 16 MiB for up to 262,144 pass records when requested.
Write after measurement, keep frame numbers and local fence ordinals,
never raw handles. Reject incomplete streams. The walking archive
retains two ready captures plus pins. The private hash-addressed
observer build reserves 16 MiB scratch and 512 KiB report allowance.
Keep two ready builds plus pins and archive only receipt-owned files.

Original AI-assisted project analysis and text under CC0-1.0.
Original diagnostic and analysis code under 0BSD. No gameplay,
asset, binary or performance change is approved by these results.
