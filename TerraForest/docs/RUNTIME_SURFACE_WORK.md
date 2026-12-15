<!-- SPDX-License-Identifier: CC0-1.0 -->
# Where the renderer repeats work

15 December 2026 · [Runtime plan](RUNTIME_FRAME_PLAN.md#3-reduce-work-created-by-a-moving-view) · [Earlier driver study](RUNTIME_DRAW_COSTS.md)

**Test how the renderer reads transforms for many small groups.**
About half the sampled opaque draw commands repeated a geometry and
pipeline combination within the same pass. Ignoring material bindings
or dynamic offsets alone revealed zero repetitions of the remaining
bindings. Ignoring the transform set exposed the whole repeated
opaque count on both routes. This is a reason to test sharing
transform storage. It does not show that the underlying transforms,
instances, bounds or objects were identical.

## What the observer measures

The pinned engine already [combines compatible consecutive elements](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L787-L815).
Its [Forward+ convention](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.h#L58-L61)
assigns set 2 to transforms and set 3 to materials. The renderer
[selects these bindings separately and sets per-draw parameters](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L491-L553).
Use this mapping only for the corresponding 3D work on this engine.

The opt-in Vulkan observer extends the [private layer](RUNTIME_DRAW_COSTS.md#reproduction-and-limits).
On each process frame divisible by 73 it assigns pass-local ordinals
to the following recorded state. The draw sample stream never contains raw
handles or payload bytes.

* Geometry includes the latest [vertex buffer binding](https://docs.vulkan.org/refpages/latest/refpages/source/vkCmdBindVertexBuffers.html),
  its offsets, draw kind, element count, start, signed base vertex
  and, for indexed calls, the bound index buffer, offset and type.
  Report [index counts](https://docs.vulkan.org/refpages/latest/refpages/source/vkCmdDrawIndexed.html)
  or [vertex counts](https://docs.vulkan.org/refpages/latest/refpages/source/vkCmdDraw.html)
  times the instance count as submitted elements. They do not measure
  unique vertices, shader invocations, triangles or pixels.
* Add the graphics pipeline and the latest [descriptor bindings](https://docs.vulkan.org/refpages/latest/refpages/source/vkCmdBindDescriptorSets.html)
  observed for each set since pass start, including layout and
  dynamic offsets. The observer retains the call's offset list for
  each set updated together. It cannot attribute a shared list to an
  individual set. Compare the same projections with all offsets
  omitted. Count a separate key including the last push-constant write.
* A repeat is one occurrence after the first equal key **inside one
  render pass**. Four shadow passes have four independent histories.
  Also count adjacent repeats, and repeat the calculation for the
  subset of one-instance commands. The key omits instance count to
  allow different group sizes. Never treat two matching keys as
  duplicate world objects or a license to drop a draw.

The comparison uses 64-bit fingerprints internally. Hash collisions,
unused bindings, changing contents of a buffer, partial state,
specialized shader behavior and instance-specific data all limit
interpretation. The observer does not track object identity,
visibility cells, mesh names, complete pipeline state or every
Vulkan entry point. The analysis rejects incomplete streams,
unmatched frames, secondary commands, indirect work in the selected
passes and inconsistent per-pass instance counts.

## Measurements from the unchanged renderer

An [initial sample](../reports/checks/20261215T141256459538Z/run.json)
covered 393,406 direct commands in 60 sampled frames. It lacked
separate set projections and per-frame movement labels. The next
two checks added both. Match process frame, host timestamp interval,
device frame, next-slot readback count and the actual stage name in
that frame. Keep the final host frame even when its GPU result has
not arrived. All selected commands in the table passed classification.

| Route | Named frames | Opaque draws | Same geometry and pipeline after the first | Same ignoring set 2 | Same ignoring set 3 | Same ignoring offsets |
|---|---:|---:|---:|---:|---:|---:|
| [Settlement movement](../reports/checks/20261215T142106034914Z/run.json) | 24 | 68,259 | 33,543 | 33,543 | 0 | 0 |
| Settlement turns | 32 | 62,823 | 31,547 | 31,547 | 0 | 0 |
| [Apartment movement](../reports/checks/20261215T141832390526Z/run.json) | 39 | 48,742 | 24,136 | 24,136 | 0 | 0 |

All these opaque repetitions were adjacent. Depth had the same
counts. Neither stage contained a repeated geometry, pipeline and
full descriptor key. Omitting offsets in addition to set 2 did
not increase these counts. On the settlement sprint, 11,994 of
44,478 single-instance opaque draws repeated the same projection
within the single-instance subset. Only 7,778 were adjacent to an
equal single-instance draw in the actual order.

The order matters. In the settlement's transparent pass during
movement, ignoring set 2 exposed 10,300 repeats out of 15,056 draws.
Only 2,029 were adjacent. At the apartments those figures were
12,699 of 13,907 and 2,677 adjacent. Keep transparent order intact.
For shadows the corresponding repeats were 8,096 of 34,182 and
9,303 of 31,344. Measure light coverage separately.

## Test the existing grouping system in motion

The [earlier static model experiment](../issues/runtime-performance/WALKING_LAB.md)
already shares fixed surface LOD geometry. It puts visible compatible
pages in spatial MultiMeshes, keeps original shadow casters, uploads
changed transforms, defers work at a deadline and restores originals
on unsupported inputs or edits. Retest it before designing a replacement.
The local switch remains off.

These four private uncapped captures use the same save, lab source,
engine and observer. The ordinary path ran first on each route. The
settlement includes turns after the sprint. The table counts **every**
frame in the measured route. A late frame exceeds 1/61 second. Slowest
60 is the throughput of the slowest consecutive 60 frames.

| Capture | Frames | Mean FPS | Slowest 60 FPS | Over 10 ms | Late | p95 / p99 / max in ms | GPU MHz min / median / max |
|---|---:|---:|---:|---:|---:|---|---|
| [Settlement original](../reports/checks/20261215T142106034914Z/run.json) | 4,075 | 63.72 | 36.10 | 3,654 | 1,465 | 23.614 / 31.212 / 47.648 | 1,890 / 2,385 / 2,535 |
| [Settlement grouped](../reports/checks/20261215T142443685672Z/run.json) | 3,837 | 60.03 | 44.92 | 3,631 | 1,845 | 24.178 / 29.524 / 43.949 | 1,815 / 2,272.5 / 2,535 |
| [Apartments original](../reports/checks/20261215T141832390526Z/run.json) | 2,845 | 94.70 | 59.69 | 1,786 | 115 | 15.901 / 21.555 / 40.575 | 2,055 / 2,317.5 / 2,535 |
| [Apartments grouped](../reports/checks/20261215T142842891582Z/run.json) | 2,583 | 85.98 | 67.05 | 1,830 | 180 | 17.260 / 20.735 / 31.052 | 2,190 / 2,340 / 2,520 |

Clock readings use the process observer inside the estimated measured
interval, excluding one second at each end. These were high-clock
runs with different distributions, memory pressure and instrumentation.
A single pair per route cannot isolate a timing effect. The tails
improved on some measures while more frames missed 61 on both routes.

Use reciprocal nearest positions within 25 cm, identical route phase
and ground contact, yaw difference up to 0.01 radians and one physics
step in both frames. Match by position without using cost. This
controls for some differences in movement. It does not force the same
visibility, readiness, light state, timing or view. Values are means,
original → grouped, in milliseconds except draw counts. Pass recording
is a subset of drawing. Do not add it again.

| Section | Matches | Direct draws | Pass recording | Before draw | Draw interval | Frame | Faster pairs |
|---|---:|---:|---:|---:|---:|---:|---:|
| Settlement movement | 1,300 | 7,798 → 6,953 | 2.141 → 2.000 | 8.121 → 8.628 | 9.087 → 8.562 | 17.208 → 17.190 | 604 |
| Settlement turns | 836 | 5,825 → 5,312 | 1.645 → 1.665 | 7.577 → 8.754 | 7.391 → 7.420 | 14.968 → 16.173 | 251 |
| Apartment movement | 1,421 | 3,739 → 3,402 | 1.074 → 1.117 | 7.021 → 7.838 | 5.219 → 5.370 | 12.240 → 13.209 | 393 |

**The grouped renderer submitted fewer commands in all 3,557 pairs.**
In the 835 turn pairs with GPU labels on both sides, depth and opaque
each fell from 2,043 to 1,787 draws on average. Shadows went from
1,099 to 1,098 and transparent draws remained at 564. Removing pairs
with a detailed state sample on either side left 1,262, 807 and 1,388
pairs. Their frame means were 17.202 → 17.174, 14.933 → 16.145 and
12.229 → 13.188 ms. They still carry the pass observer and profiler.

The settlement ended with 376 active groups representing 510 of
1,288 tracked pages, 68,947,104 charged bytes and 2,028 cumulative
source deferrals. At the apartments it was 150 groups, 210 of 1,288
pages, 65,368,928 bytes and 927 deferrals. The last view updates
took 911 and 288 µs. Those two individual readings cannot explain
the means or the slow frames. Track the distributions and downstream
cost of applying the updates before choosing a new page size.

## What draw batching cannot cover on its own

The [frame plan](RUNTIME_FRAME_PLAN.md#frame-budget-and-content-reserve)
reserves 20% of a 61 FPS interval for variation. Even the current
workload exceeded the 13.1148 ms expanded-content ceiling on 3,125
original settlement frames and 434 original apartment frames.

As a sensitivity check, keep each recorded frame intact except for
the indicated intervals. For the last three columns subtract **all**
pass recording time and all separately timed host calls, including
fence waits. The reader checks that these intervals are disjoint.
This gives more credit than any plausible batching improvement in
those intervals. Future work can also change the surrounding engine
work, downstream stalls and the number of physics steps.

| Route | Before draw alone late | Draw alone late | Remaining over 10 ms | Remaining over 13.1148 ms | Remaining late |
|---|---:|---:|---:|---:|---:|
| Settlement original | 98 | 12 | 3,587 | 2,375 | 633 |
| Settlement grouped | 89 | 10 | 3,568 | 2,788 | 837 |
| Apartments original | 12 | 1 | 1,148 | 245 | 68 |
| Apartments grouped | 4 | 0 | 1,576 | 433 | 99 |

These are separate counterfactuals. Do not sum the columns. The
unmodified settlement path already had 501 frames over 10 ms before
drawing and 443 over 10 ms inside drawing alone. A change confined
to either interval cannot deliver the target in this recording.
Measure both sides of the [publication boundary](RUNTIME_FRAME_PLAN.md#ownership-and-the-new-frame-boundary)
and keep input age and missed ticks visible.

## Hold the camera still

In each grouped run the post-route check alternated original and
grouped rendering in the order A B B A B A A B. Each window had
32 warm-up and 64 measured frames. Take the median of each window,
then the median across four windows per mode. The CPU and GPU readings
can overlap. The frame column measures the interval between draws.

| View | Engine draws | Render CPU ms | GPU ms | Frame ms |
|---|---:|---:|---:|---:|
| Settlement | 4,841 → 4,432 | 5.510 → 5.056 | 4.602 → 4.653 | 8.359 → 8.215 |
| Apartments | 2,370 → 2,205 | 3.267 → 3.169 | 5.591 → 5.602 | 6.395 → 6.431 |

The raw settlement image matched exactly. At the apartments the
largest channel difference was 1 and the mean was below 0.000001.
Both original repeat checks matched exactly. The saved views were
inspected. These are limited fixed views. Moving images, replacement
resources and player approval remain open. After timing, a real
nightstand removal hid the old grouping, restored the original
fallback and removed the canonical record. Removing a live table
collision provider invalidated readiness in both the cached and
reference paths. Both still returned false immediately after
reattachment. Test successful recovery as a separate requirement.

## Check the primitive counter against the commands

The [pinned Forward+ renderer](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L995-L1017)
counts a selected mesh LOD differently from a fixed mesh. The latter
branch explicitly multiplies by the instance count. A change to fixed
surface geometry can shift the engine's reported primitive count
without a corresponding change in submitted work. Do not convert a
percentage change in this monitor into an estimate of GPU cost.

Two additional runs tagged one complete render after each timed
window. Each had its own stage labels and asynchronous readback.
Both used the same updated lab source. These are separate camera
endpoints from the first pairs. All four observations per mode
agreed in each scene, including the distribution by stage, draw
kind and size weighted by instance count. Compare within each row.

| Frozen view | Godot primitives | Vulkan direct draws | Instances across passes | Submitted elements across passes |
|---|---:|---:|---:|---:|
| [Apartments](../reports/checks/20261215T143355137845Z/run.json) | 1,557,751 → 1,688,653 | 3,546 → 3,216 | 50,659 → 50,659 | 25,097,040 → 25,097,040 |
| [Settlement](../reports/checks/20261215T143730554322Z/run.json) | 3,450,867 → 3,691,521 | 7,753 → 6,921 | 64,154 → 64,218 | 26,481,954 → 26,544,546 |

* At the apartments, depth and opaque each went from 1,190 to 1,025
  draws and stayed at 6,524,712 elements. Each pass had four fewer
  instances of non-indexed size 90 and four more of indexed size 90.
  Equal totals do not guarantee the same memory access or shading.
* At the settlement, each pass went from 2,857 to 2,441 draws
  and from 9,487,305 to 9,518,601 elements. Besides the same size-90
  shift, there were 32 extra indexed instances per pass. Three at
  size 6,276 accounted for 18,828 of the 31,296 extra elements in
  each pass. The total increase across passes was **0.24%**, while
  the engine primitive monitor rose by **6.97%**. No object identity
  can be inferred from these counts.
* Shadow and transparent counts and submitted elements held steady
  in each scene. The maximum absolute channel difference in the
  separate frozen image checks was zero at the apartments and one
  at the settlement. Retain the original path for comparison.

## What to build next

**Keep the prepared geometry. Test updating only affected groups.**
The local [native owner](../addons/structures/native/model_horizon.cpp)
validates parents, clears planned membership, visits tracked pages,
checks six planes with a four-metre margin, chooses surface LODs and
regroups them in 512 m buckets. A changed source first reverts to
originals. A changed bucket can then repack every member and supply
a complete transform buffer. Even when uploads are rare, planning
and comparison still cost time. The existing cooperative deadline
cannot interrupt the initial scan. The [first measurement](RUNTIME_VIEW_PLANNING.md)
separates planning, packing and sending the buffers. Keep the cheaper
planner as an option. Next check which pages actually leave or join a
group, including when a source falls back to its originals.

1. **Start in read-only comparison mode.** Keep the original spatial
   owner and sorted page IDs. Record the input revision, page, surface,
   LOD, pass, instance range and generation for each decision. Count
   tested, changed, reverted and restored records, actual CPU packing
   time, engine calls, bytes submitted and the first draw that uses
   the change. Track the next two draws for deferred work. Keep
   resident and retired memory in the parent's existing allowance.
2. **Separate membership from transforms.** Prepare native contiguous
   member lists on page edits. Cache only invariant compatibility and
   source ranges. A view change may still alter visibility and LOD.
   First reuse prepared lists with the full reference visibility test.
   Then compare spatial rejection of whole cells with exactly the same
   per-page result. Keep the four-metre margin as a separate variable.
   Check the 32 extra instances against the original per-page decisions.
   Do not assume their cause from the fixed-camera totals.
3. **Vary one cost at a time.** Compare current full repacking with
   updating only dirty ranges of persistent transforms. Check how
   much the engine actually uploads. If the driver still receives the
   full buffer, compare smaller stable pages against the increased
   number of submissions. Measure construction, steady movement,
   eviction, retirement and emergency fallback. Keep original
   coverage until an entire replacement is ready for that revision.
   Reject any stale result after an edit, parent move, LOD change,
   unload, reconnect or slot reuse.
4. **Preserve authority and presentation.** Static opaque rendering
   is the first consumer. Shadows, transparent order, picking, physical
   colliders, navigation, trigger events, saves and network identity
   remain independent. [Data-only packages](RUNTIME_EXTENSION_DESIGN.md)
   supply resources to the same owner. Keep the loop native. Recheck
   with a second resource set and a replacement addon, including
   removal, positive recovery, a connected guest and save restoration.
   Keep the same density, horizon, occlusion settings and image quality.
5. **Decide on the complete moving frame.** Compare unobserved, ordered
   pairs in both directions at matched clocks and memory pressure.
   Check both routes, first appearance, continuous motion, shadows,
   selection and edits. Require a reproducible net saving after
   preparation, application and retirement, with no regression under
   the [return criteria](FRAME_HEADROOM.md#delivery-order-and-return-criteria).
   Keep the [simulation and publication work](RUNTIME_VIEW_BATCH.md)
   separate. A 17.208 ms movement frame still needs about 7.208 ms
   off its mean to reach 10 ms in this subset. Even removing the whole
   2.141 ms pass recording interval would leave 15.067 ms. That is a
   sensitivity calculation only.

## Reproduce

From `TerraForest`, read existing captures in memory. The tools
verify retained stream hashes and can read archived content.

```powershell
$base = 'reports/checks/20261215T'
py -3 -B tools/compare_surface_routes.py "${base}142106034914Z" "${base}142443685672Z"
py -3 -B tools/compare_surface_routes.py "${base}141832390526Z" "${base}142842891582Z"
foreach ($id in '141256459538','142106034914','141832390526','143355137845','143730554322') {
    py -3 -B tools/analyze_vulkan_draw.py "$base${id}Z"
}
py -3 -B tools/test_godot_launch_policy.py
Push-Location tools
py -3 -B -m unittest test_analyze_surface_work test_analyze_vulkan_draw
Pop-Location
```

For new evidence use the **local, uncommitted** native group trial,
observer and lab options. Run one command at a time in this checkout.
Use the same inputs for each pair. The first pairs used observer
`345f4f11f079` and lab script `e1b54c78a1b7`. The two additional
runs used the same observer and lab script `9f2c8e6fad35`. Repeating
the pairs with the latest lab creates new evidence.

```powershell
$common = @('--source','Wild_Forest','--seconds','30','--pacing','uncapped','--sprint-jump','--vulkan-surfaces','--render-gpu-stages','--quiet-render-profile')
$town = @('--start','saved','--turn-sweeps')
$flats = @('--start','flats','--building-front')
$group = @('--model-view-buckets','--material-cluster-control')
py -3 -B tools/run_walking_lab.py @common @flats
py -3 -B tools/run_walking_lab.py @common @town
py -3 -B tools/run_walking_lab.py @common @town @group
py -3 -B tools/run_walking_lab.py @common @flats @group
py -3 -B tools/run_walking_lab.py @common @flats @group --vulkan-frozen
py -3 -B tools/run_walking_lab.py @common @town @group --vulkan-frozen
```

The diagnostic launches returned 2. They passed validation on a
private desktop with isolated rendering and unchanged source.
**None qualifies for capacity.** Check [storage admission and
retention](DEVELOPMENT_RETENTION.md#surface-draw-sampling-2026-12-15)
and review memory warnings before repeating. The final [script
check](../reports/project_script_compilation/00b3f483bd05602cca4c9cb1240a1c3a27ff45a373798738a22be88845c2c239/summary.archive.json)
compiled all 1,947 project scripts on a private desktop.

Original AI-assisted tests, analysis and design from project captures.
The linked engine source and API specifications are references.
No copied upstream implementation or new third-party dependencies.
