<!-- SPDX-License-Identifier: CC0-1.0 -->
# World architecture choices for TerraForest

15 December 2026 · [Runtime design](RUNTIME_FRAME_PLAN.md) · [Measured street comparisons](RUNTIME_SPRINT_POSITIONS.md)

**Start with the work a change causes.** Keep one authoritative world
and one simulation clock. Let each native owner publish what changed
and the revision it belongs to. Give the camera, each light, collision,
interaction and each remote player separate reasons to consume it.
Rebuild only the affected products. Measure the cost to prepare,
validate, apply and retire them. A fast producer can still make a
frame slower.

The [M1 decisions](RUNTIME_DECISIONS.md) consolidate this survey and the
subsequent measurements. The [milestones](RUNTIME_MILESTONES.md) set the
delivery order. The questions below about work across passes and changes
in process cost now belong to M3.

## What the evidence requires

| Finding | Design consequence |
|---|---|
| In [eight sprints](RUNTIME_SPRINT_POSITIONS.md), every one of 6,672 single-tick settlement frames exceeded 10 ms. At 1,369 matched settlement positions on the latest save, combining the cheaper pre-draw work with the cheaper draw still averaged 15.296 ms. | Reduce ordinary work on both sides of drawing. Investigate spikes separately. The matched subset holds step count fixed and cannot predict FPS. |
| At nearby positions with only one visit late, process callbacks and drawing together accounted for 2.003 of 2.637 ms extra at the settlement and 4.874 of 6.745 ms at the apartments. | Track mutations through the next consuming pass, including frames with zero mutations. Draw count alone missed most variation. |
| At 60 steps and 100 draws per second the [fixed-rate replay](RUNTIME_PIPELINE_REPLAY.md) needs 3.54–3.97 ms per draw removed or overlapped at the saved position. | A simulation worker alone cannot cover the gap. Test a producer only after paying for its consumer, handoff and input age. |
| [Camera reuse](RUNTIME_CAMERA_REPLAY.md) cut a median page query from 721 to 55 µs but increased the mean saved replay interval by 184 µs. [Water reuse](RUNTIME_WATER_PROBE.md) halved simple fill times while the real cut used another path. | First demonstrate eligible work and net benefit on real inputs. Retain the local probes. Stop expanding either into a general service. |

The planning budget is **10 ms** at current load, including the frame
with a simulation step. A first engineering split to test is 5 ms
drawing, 3 ms for one tick, 1 ms required updates and at most 1 ms
optional work. Catch-up spends real time and receives no extra grant.
At 100 draws and 60 steps the average tick cost in that model is
1.8 ms per draw. Measure both the worst frame and sustained service.
Reserve the proposed 3.115 ms growth to 13.115 ms for measured extra
content. Leave the last 20% of the 16.393 ms period unassigned.
These are targets for the whole interval. Do not add overlapping CPU,
worker and GPU times.

## First implementation boundary

Use existing regional partitions and immutable native records. A shared
identifier does not require the same cell size for every system.

1. **Request.** An interest source asks an existing owner for a bounded
   region, purpose, required revision and deadline. Merge truly identical
   work. Preserve individual cancellation, priorities and deadlines.
   A visible surface, safe floor, valid pick and replicated revision
   can be ready at different times. The [four-ray check](RUNTIME_WATER_PROBE.md#collision-contact-and-volume-controls)
   found two targets still absent 915 ms before all four were available.
   Observe target readiness. Never impose that wait globally.
2. **Change.** At the current owner, record a stable ID, lifetime
   generation, previous and current bounds, changed fields and revision.
   Include removal and parent movement. Visit consumers touched by
   either bound. Reuse an existing clean product only when all its
   inputs still match. Start by observing this on one street.
3. **Prepare.** Use contiguous arrays for independent derived work and
   budget bytes as well as time. Workers see immutable input. Cancel
   superseded optional work. Keep one pending visual result per owner
   in the first test. Never coalesce ordered actions, authoritative
   simulation, save commits or reliable network mutations.
4. **Consume.** The current scene owner validates identity, generation,
   dependency revisions and coverage once per changed batch. Keep
   ordinary rendering on uncertainty and valid old coverage during
   handoff. A terrain edit that affects collision, picking and water
   needs a coherent commit. Reject a stale pick or leave it explicitly
   pending. Retire old resources only after the last user releases them.
5. **Account.** Join request, preparation, validation, engine submission,
   first use and retirement by ID and frame. Record work cancelled or
   repeated, stale results, oldest wait, service count and peak bytes.
   Use bounded counters at owners. Avoid a new per-object scene callback
   or a synchronous renderer query for every change.

For a door opening, the building owner changes its transform and
interaction state once. The movement owner must see the right collider
on the authoritative step. Notify the affected navigation connection,
nearby players and overlapping lights. Check the doorway and old caster
bounds. A distant terrain remesh or rebuilding every light list is
unexpected. Test close, removal, immediate slot reuse, a guest walking
through, and save/reopen with the same door identity.

## Which standard techniques fit

These references describe techniques to evaluate. Their performance
claims do not transfer to TerraForest. The decisions below use this
project's code and measurements.

### World, simulation and data

| Established technique | TerraForest decision and first falsification test |
|---|---|
| [Streaming sources and target states](https://dev.epicgames.com/documentation/en-us/unreal-engine/world-partition-in-unreal-engine) | Keep the current terrain, forest and structure partitions. Track loaded, visible, collision-ready and actionable revisions separately. Overlap two players, then diverge, turn and teleport. Check that shared requests coalesce and one departure cannot evict the other's floor. |
| [Separate simulation, presentation and replication detail](https://dev.epicgames.com/documentation/en-us/unreal-engine/overview-of-mass-gameplay-in-unreal-engine) and [CPU data locality](https://docs.godotengine.org/en/4.7/tutorials/performance/cpu_optimization.html) | Extend the [native entity store](../addons/world_runtime/native/entity_store.hpp) with stable active lists where profiling finds scans. Test 1×, 2× and 4× dormant records at fixed active count before considering broader entity-system changes. Check event order, joins, promotions, saves and cache footprint. Current character models remain reference loads pending replacement. |
| [Fixed steps and catch-up headroom](https://gafferongames.com/post/fix_your_timestep/) | Retain 60 Hz simulation. Keep physical movement and contacts ordered. Stagger only independent work with an explicit latest service time. Compare input age, contacts, catch-up and simulation progress under sustained overload. Never hide a missed frame by discarding a step. |
| [Collision shape locality](https://docs.godotengine.org/en/4.7/tutorials/physics/collision_shapes_3d.html) and [path request scheduling](https://docs.godotengine.org/en/4.7/tutorials/navigation/navigation_optimizing_performance.html) | Use the [existing native route core](NAVIGATION_STANDARD.md#runtime-limits-and-failure-states). Measure candidates, true contacts, failed searches and invalidations separately. Reuse an unchanged route prefix when dependencies agree. Reject any stale floor, missed obstacle or unbounded retry. The [grouping trial](RUNTIME_FRAME_TRIALS.md#can-many-consumers-share-collision-work) already found interleaved requests with no call savings. |
| [Aggregate unchanged stretches](https://www.factorio.com/blog/post/fff-176) or [merge storage into segments](https://www.factorio.com/blog/post/fff-416) | Summarize repeated derived calculations only where result order survives. Instant access throughout a fluid segment changes propagation. Keep finite quantities, level, pressure boundaries and connectivity in the water owner. Check a breached sill and a split at equal volume. |
| [Persistent per-client relevance lists](https://dev.epicgames.com/documentation/en-us/unreal-engine/replication-graph-in-unreal-engine) | Share spatial candidates per tick. Apply ownership and relevance per peer, preserve reliable changes and version complete snapshots. Test distant peers, loss and rejoin against the [existing receiver contract](RUNTIME_FRAME_PLAN.md#d-content-saves-and-connected-play). |
| [Background loading](https://docs.godotengine.org/en/4.7/tutorials/io/background_loading.html) and [thread-safe APIs](https://docs.godotengine.org/en/4.7/tutorials/performance/thread_safe_apis.html) | A premature fetch can block. Measure waits, decode, registration, destruction and durable save time separately. Prepare data privately and attach on the owning thread. Compare cold, warm and invalidated loads plus repeated world exits. Only pool resources if measured creation cost pays for retained memory and generation checks. |

### Rendering and terrain

| Established technique | TerraForest decision and first falsification test |
|---|---|
| [Nested terrain clipmaps](https://developer.nvidia.com/gpugems/gpugems2/part-i-geometric-complexity/chapter-2-terrain-rendering-using-gpu-based-geometry) | Consider incremental strips for distant, single-valued terrain if far-field rebuilds dominate. Preserve the editable volume, caves, overhangs and exact collision. Reject gaps at seams, zoom changes or edits across levels. Compare with current native selection first. |
| [Hierarchical LOD with hysteresis](https://docs.godotengine.org/en/4.7/tutorials/3d/visibility_ranges.html) and [spatial MultiMeshes](https://docs.godotengine.org/en/4.7/tutorials/performance/using_multimesh.html) | Forests and structures already use spatial groups and distance transitions. MultiMesh visibility is coarse. Measure visibility, material variation and duplicated depth, colour and shadow work for each group. Test one unchanged block with current near detail, bounds and interaction. [Grouping already changed pixels](WORLD_RENDERING_CONTRACT.md#temporary-multimesh-grouping). |
| [Precomputed visibility cells](https://dev.epicgames.com/documentation/unreal-engine/precomputed-visibility-volumes-in-unreal-engine?lang=en-US) | Static assumptions break on editable walls and moving doors. Keep streamed occlusion off. A room or portal hint needs a conservative fallback on turns, destruction and stale geometry. Do not resume a camera-only worker on current evidence. |
| [Separate static and dynamic shadow work](https://dev.epicgames.com/documentation/unreal-engine/virtual-shadow-maps-in-unreal-engine?application_version=5.9) | Count invalidations per light and caster before considering reuse. [Resident lights](../addons/structures/native/resident_lights.cpp) already skip redundant position and energy writes. The [local range trial](../issues/runtime-performance/WALKING_LAB.md#restricting-local-shadow-submissions-by-light-range) cut 1,448 pairs to 410, with mixed live outcomes. Test change frequency and first-use cost across the entire route. |
| [Lower-level server updates](https://docs.godotengine.org/en/4.7/tutorials/performance/using_servers.html) and [MultiMesh buffers](https://docs.godotengine.org/en/4.7/classes/class_renderingserver.html) | Look for avoidable server round trips and rewrites. Track synchronous reads, buffer bytes, allocations and releases around LOD changes. Compare stable slots and changed ranges only on fixed layouts. Maintain conservative bounds and verify zero leaks on repeated exits. |
| [GPU culling and indirect commands](https://docs.vulkan.org/samples/latest/samples/performance/multi_draw_indirect/README.html) | [Local indirect allocation](WORLD_RENDERING_CONTRACT.md#measurements-on-the-rtx-4050-laptop-gpu) leaked a buffer. [Ordinary-count compute](WORLD_RENDERING_CONTRACT.md#timed-transform-updates) saved about 15 µs of submission yet missed more intervals. Defer indirect work until clean lifetime tests and a measured bottleneck. Prefer resident visual data without synchronous readback. |
| [Lighting and transparency costs](https://docs.godotengine.org/en/4.7/tutorials/performance/optimizing_3d_performance.html) and [pipeline compilation](https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html) | Isolate shadow, opaque, foliage, transparent and resolve spans at matched clocks. Watch pass time and pixels when primitive counts barely change. Measure cold first use separately. Prepare all town titles at restore regardless of the live label limit. Preserve quality, view distance and output resolution. |

## Next proofs in order

This was the order of the initial investigations on 15 December.
Use the [M3 comparison](RUNTIME_MILESTONES.md#m3-rendering-and-streaming)
to decide which follow-ups still apply.

**1. Trace changed work through one street.** Start with structures,
local lights and cover. The [turn timing analysis](RUNTIME_TURN_MARKERS.md)
places the strongest timing relationship after the last host marker
and one device frame earlier. The [driver trace](RUNTIME_DRAW_COSTS.md)
confirmed that target. Next tie actual pass counts to changes at
the owner and separate transparent cost from opaque cost.
In the [frozen owner controls](RUNTIME_FRAME_TRIALS.md#what-submits-the-work-in-the-new-saved-view)
removing structures changed 2,422 submissions and disabling world
shadows changed 2,074. Those sets overlap. Neither is a savings
estimate. Keep all owners visible. On unchanged, walking, turning
and edited views count the following separately.

- On the producer, count candidates, changes, reasons for invalidation,
  prepared bytes, cancellations, queue age and CPU time per frame.
- At application, count validated, rejected, attached, rewritten and
  freed records plus time and bytes. Include any first item that
  exceeds the remaining budget.
- At consumption, separate depth, opaque, local shadow, sun and
  transparent passes. Measure actual submissions where available,
  host cycles, elapsed waits and completed device spans. Join by frame
  and generation. Keep unknowns explicit. A candidate list cannot
  establish a GPU submission count.
- Use the ordinary renderer as a reference. Measure recorder overhead
  with observation off and on. Reject incomplete traces, observer
  effects comparable to the proposed gain or changes in output.

**2. Choose one intervention from that trace.** If process time and
uploads rise on unchanged inputs, skip only proven identical writes
at the owner. If expensive pass work repeats across unchanged members,
replay invalidation lists in observation mode before building a cache.
Include old and new light influence, parent transforms, caster geometry,
material and LOD, shadow masks, slot reuse and first use after load.
If membership is already stable and the renderer resubmits anyway,
a CPU list cache has no such submission benefit. Investigate compatible
surfaces and real pass cost instead. If elapsed time rises without
corresponding cycles, inspect synchronization and device timing first.

Use full windows to compare avoided work with **all** new preparation,
application, validation, misses and retirement. Stop when a best-case
replay cannot pay the added work. Proceed to a local opt-in control
only when actual savings could exceed uncertainty. Compare both routes,
stationary and moving images, lights, edits, picking and teardown.

**3. Reintroduce work under load.** Preserve the fixed simulation
clock and test changed transform records with the same body identities.
Repeat on a street plus one resident shoreline with a pending action
and an incoming player. Reintroduce optional publication only after
observing arrivals, deadline misses and queue drain together. If
mandatory work leaves no service, reduce that cost first. Verify
the [water deadline](RUNTIME_WATER_PROBE.md#next-decision), all
collision checks and the unresolved contact case in the
[tick tests](RUNTIME_TICK_TRIALS.md).

**4. Qualify or keep local.** Use the [full route and presentation protocol](RUNTIME_FRAME_PLAN.md#execution-and-acceptance).
First require reproducible improvement without regression on both
controls. Then test [content dimensions and their overlap](RUNTIME_FRAME_PLAN.md#how-content-earns-its-budget)
at 1×, 2× and 4×. Report the first failing workload. A 100 FPS average
does not certify zero 61 FPS misses, 2× reserve, display timing, input
latency or visual equivalence. No performance trial here is approved
for normal play.

## Original work and external reading

This is original AI-assisted analysis of TerraForest code, measurements
and the linked technical references. The references were read for design
ideas. No external code, text excerpts, art, data, runtime or library
was imported. Keep new original code, shaders, tools and tests under
**0BSD** and original documents, authored text and art under
**CC0-1.0**. Preserve inherited terms and notices. Follow the
[intake rules](../CONTRIBUTING.md) and [existing inventory](LICENSE_INVENTORY.md)
before any dependency or content change. The existing distribution
still has exceptions and unresolved provenance.
