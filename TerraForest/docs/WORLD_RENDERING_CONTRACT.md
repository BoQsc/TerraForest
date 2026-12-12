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
