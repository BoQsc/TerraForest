<!-- SPDX-License-Identifier: CC0-1.0 -->
# Source trace: world loading, spawning and gameplay

DisplayServer-first follow-up: [window/presentation audit, engine call paths and
expected impact by game situation](DISPLAYSERVER_PERFORMANCE.md). It distinguishes
presentation latency from RenderingServer, physics, native-job and compute work,
and preserves the measured limits of existing cap/VSync comparisons.

## Current-source check — 3 December 2026

Revalidated against clean `master` at `a704915d`, before this documentation change.
The historical review identity below remains intact. Main entry, generation,
resource preparation, saved restore, spawn gates, frame/physics dispatch,
terrain jobs/publication, static collision, model horizon and water ownership
were checked against source. The existing detailed subsystem map is reused;
this is not a fresh dynamic trace of every callback or a benchmark of current DLLs.

The DisplayServer conclusion is unchanged: presentation policy is one latency
boundary, while the actual workload owners are RenderingServer/RenderingDevice,
PhysicsServer3D, native authority/jobs and scene callbacks. The current controller
already disables accumulated input and flushes buffered events before its
physics work. Existing native/parallel implementations must be measured and
improved rather than proposed again as missing features.

Three additions refine this map:

- The opt-in model renderer now includes GPU vertex pulling and spatial view
  buckets. It is not a RenderingDevice compute-culling implementation; see the
  [renderer update](#renderer-experiments-rechecked-3-december).
- Shared-building joins, document replication and authority-paid placement add
  distinct transition and callback costs; see the
  [shared-building path](#shared-building-and-document-network-path-3-december).
- The GPU/loading checkpoint now has storage admission under existing limits.
  Historical refusals remain evidence, but are not the current reason to call
  the experiment unqualified. Final-source GPU/fallback checks and matched full
  loading comparisons remain open in [WORLD_LOADING.md](WORLD_LOADING.md).

No gameplay implementation, settings, binary, asset, save or dependency was changed.
No engine run, build, export or capture was made. This extends the source notes
and experiment ledger; it does not close stable-61-FPS or cold-generation targets.

## Original review identity — 2 December 2026

Source review: 2 December 2026. Starting Git HEAD: `c9f45ba5` on `master`.
This is a reading of the shared working tree, including active, uncommitted
loading, terrain, structures and gameplay work. In particular, the GPU
reconstruction files were untracked when this review started. It is not a
benchmark of one frozen build, and the starting commit alone cannot reproduce
all the code described here. Links use file paths and named functions so they
remain useful as nearby lines change.

Purpose: map the execution paths, ownership and dependencies before selecting
larger performance changes. No runtime settings, source implementations, saves,
native libraries or generated assets were changed for this audit. No engine run,
build, export, saved-world copy or performance capture was made.

**Finding:** substantial native processing, parallel work, spatial residency and
derived caching already exist. The most promising next work is reducing the
critical path and coordinating the work that converges on the scene/physics/render
owners. Converting every script to C++, adding workers indiscriminately, or moving
one kernel to compute would leave several of those constraints intact.

## Reading the evidence

- **Source fact:** directly visible in the functions linked below.
- **Retained measurement:** an observation already recorded by another task;
  its original limitations and failures still apply. It was not rerun here.
- **Candidate:** a proposed improvement, not an established bottleneck or speedup.

This covers the primary client lifecycle and its production subsystem entry
points, plus the separate dedicated authority entry. It is not a formal exhaustive
call graph of every conditional branch, dynamically installed package, authoring
tool, historical renderer, test fixture, engine subsystem or driver. Native leaf
algorithms are examined where they explain scheduling, locality or publication;
their individual instructions have not all been profiled. Optional package callbacks
and engine-internal costs remain explicit measurement boundaries.

Related contracts and evidence:
[architecture](ARCHITECTURE.md), [native generation](NATIVE_GENERATION.md),
[loading experiments](WORLD_LOADING.md), [generation reuse](COLD_GENERATION_REUSE.md),
[runtime performance issue](../issues/runtime-performance/README.md),
[walking lab](../issues/runtime-performance/WALKING_LAB.md),
[navigation](NAVIGATION_STANDARD.md), [development retention](DEVELOPMENT_RETENTION.md).
These records retain the existing unclosed performance and correctness requirements.

## 1. End-to-end execution map

```mermaid
flowchart TD
    Browser[World browser / Continue] --> Choice{Saved or new world?}
    Choice -->|Saved| Session[Persistent WorldSession]
    Choice -->|New| Plan[Authoring resources + native planning worker]
    Plan --> Generate[Terrain data + buildings + water + world records]
    Generate --> Save[Save staged world and map products]
    Save --> Verify[Verify and publish world]
    Verify --> Handoff[Retain resources and compatible terrain packets]
    Handoff --> Session
    Session --> Resources[Dependency prefetch and scene construction]
    Resources --> Wire[Register components and gameplay services]
    Wire --> Restore[Terrain owner loads archive; scene owner restores components]
    Restore --> Terrain[Terrain coverage and local collision]
    Restore --> Objects[Building and object visuals / collision]
    Restore --> Landscape[Forest and boulder owner sampling]
    Restore --> Water[Water residency and surface publication]
    Restore --> Map[Map and survey preparation]
    Terrain --> Gate[Readiness checks and late activation work]
    Objects --> Gate
    Landscape --> Gate
    Water --> Gate
    Map --> Gate
    Gate --> Spawn[Three ready frames; floor placement]
    Spawn --> Entry[Optional entry flight and wake animation]
    Entry --> Play[Player control and continuous streaming]
    Play --> Edit[Commands / terrain edits / destruction / water changes]
    Edit --> Publish[Revision-checked local geometry and collision publication]
    Publish --> Play
    Play --> Persist[Capture / frozen asynchronous save]
    Persist --> Play
    Play --> Travel[Teleport / respawn / reload]
    Travel --> Gate
    Play --> Exit[Drain owners / save accepted changes / join workers]
```

The arrows describe dependencies, not separate threads. Several branches share
the terrain owner or the main thread. The readiness check itself starts some
activation work; those late starts are detailed below.

### Browser, Continue and scene transition

| Source entry | What actually happens | Performance implication |
| --- | --- | --- |
| [project.godot](../project.godot) | Main scene is `demo/worlds.tscn`; `WorldSession` is an autoload. Project declares Godot 4.7 / Forward Plus and Jolt. | Establish source-engine identity before comparing runs; user graphics overrides also matter. |
| [worlds.gd](../demo/worlds.gd): `continue_last_world`, `launch_selected`, `start_preparation`, `_open_game` | Validates selection; either begins generation or asks the persistent session to open the world. The normal generation job is scene-hosted despite command construction containing legacy process arguments. | Do not infer a process boundary or a worker from a variable named `pid` or a command array. |
| [world_launch.gd](../demo/world_launch.gd): `command` | Distinguishes saved world, integrated generation, older recipes and recovery. Normal launch includes ground cover, actors and vehicle fleet. | Tests omitting those flags measure a smaller workload. |
| [world_session.gd](../addons/world_runtime/world_session.gd): `open_world` | Preserves timing/cover, consumes retained generation resources, prepares dependencies, loads/instantiates the scene, awaits `startup_complete`, then hands timing to the scene loading UI. | Scene construction and `_ready` are separate from archive restoration, ready-to-play and actual control release. |
| [startup_resources.gd](../addons/world_runtime/startup_resources.gd): `prepare`, `_prepare_ordered`, `_prefetch`, `advance_independent` | Uses the startup dependency index, retains loaded resources and bounds prefetch at four requests. `parallel_startup` optionally permits subthread decoding for GLB/RES. | Threaded resource requests already exist. Ordered consumption can still wait for one predecessor; widening admission can instead increase CPU, I/O and memory contention. |

Measurement detail rechecked on 3 December: `_prepare_ordered` starts a pending
resource's reported duration at its request timestamp, then finishes when ordered
consumption reaches it. `slowest_resource.ms` therefore includes queue/dependency
and frame-polling delay as well as loading; it is not an exclusive decode timer.
Do not add overlapping resource durations to predict the startup critical path.
Its 8 ms owner slice is checked after individual loads, so a single script load
or resource consumption can overrun it.

Failure/cancellation branches keep ownership: session failure cancels forest
preparation; generation cancels or retains unpublished staging; rejected world
initialization returns to the browser. Startup resource draining and worker joins
are part of latency and teardown, not free cleanup.

### Fresh generation and Generate-to-play

The ordinary chain is:

1. [generation_coordinator.gd](../addons/world_runtime/generation_coordinator.gd)
   starts a scene job through [scene_job.gd](../addons/world_runtime/scene_job.gd).
   It also retains explicit external-stage/recovery paths.
2. [generate_world_task.gd](../addons/world_runtime/generate_world_task.gd): `run`
   prepares authoring inputs and starts one planning `Thread`. While it runs,
   independent resource prefetch and owner-thread render preparation advance.
   The earlier-resource-overlap variant is opt-in; its source comment records
   a previous regression. `advance_render_preparation` has an 8 ms soft slice.
3. [world_generation_plan.gd](../addons/world_runtime/world_generation_plan.gd)
   and [custom_world_plan.gd](../addons/world_runtime/custom_world_plan.gd) orchestrate
   native field, road, lot and reservation searches, cache identity, retries and
   plan records. A script running on a worker is not automatically internally
   parallel; dependent planning decisions and ordered RNG/placement remain relevant.
4. A generation-mode world scene registers the ordinary data owners, but omits
   parts of presentation/authoring. Before ordinary meshing, the terrain owner
   applies prepared earthworks and native lake preparation. It does not overwrite
   an existing saved world with generation data.
5. Native building work, sleepers, exploration sites, containers, doors, parked
   vehicles, room props, outdoor objects, bridges, roads, signs and location
   baselines are admitted. Representative native jobs are
   [generation_buildings.cpp](../addons/world_runtime/native/generation_buildings.cpp),
   [outdoor_generation.cpp](../addons/world_runtime/native/outdoor_generation.cpp)
   and [generation_maps.cpp](../addons/world_runtime/native/generation_maps.cpp).
   The [outdoor bridge](../addons/structures/outdoor_generation.gd) submits/polls
   the job; generation still contains legacy branches and script orchestration.
6. Terrain overview preparation has its own worker, but the coordinator waits for
   it before subsequent work. Arrival data and map inputs are prepared; the world
   is saved and map products are cached. Review photographs are conditional,
   not an unconditional cost of the normal new-world path.
7. The coordinator runs saved-data verification on a worker and then
   [world_publication.cpp](../addons/world_runtime/native/world_publication.cpp)
   publishes the staged world. Verification, publication and recovery are distinct
   operations. The browser then opens the published save.
8. [generation_mesh_handoff.gd](../addons/world_runtime/generation_mesh_handoff.gd)
   retains compatible resources and terrain packets for the new scene. This already
   avoids some generation-to-play reconstruction; it is not a whole-world live-scene
   handoff or a guarantee of hits for every requested patch.

**Candidates:** overlap only independent overview/resource/preparation jobs whose
inputs are sealed; compile more authoring data once; avoid materializing equivalent
intermediate representations; increase compatible handoff coverage. A persistent
data owner across Generate-to-play is a larger architectural option, requiring
publication/lease transfer, cancellation and ownership proof. Preserve generated
content, deterministic identifiers and save compatibility. Do not remove
verification or reduce world content to meet a loading number.

## 2. Saved-world restoration and first spawn

[world.gd](../demo/world.gd): `_ready` is a substantial orchestration layer. It
binds the package context and simulation clock, registers catalogs and persistence
providers, connects player/combat/inventory/vehicle/quest systems, initializes
terrain, prepares the human presentation, and attaches forest, ground cover and
water. `_startup_step` yields between stages; it does not preempt a long call
inside a stage. Numerous Nodes are constructed as member initializers before
`_ready`, which matters to both first construction cost and partial-startup cleanup.

The persistence chain is:

```text
world._ready
  -> world_persistence.attach
     -> NativeWorldArchive + optional NativeRegionWorldArchive adapter
     -> terrain.backend snapshot validators / preparers / capture hooks
  -> controller._ready -> terrain_world.start -> backend.start -> backend._run
     -> backend._load: read/decode/validate; mount regional terrain checkpoint
     -> prepare supported components on the terrain worker
     -> publish startup result
  -> terrain_world._process -> SaveStore.begin_restore / advance_restore
     -> component restores on scene owner, then normal subsystem streaming
```

Sources: [world_persistence.gd](../addons/world_runtime/world_persistence.gd),
[save_store.gd](../addons/tf_runtime/engine/save_store.gd),
[terrain_world.gd](../addons/volumetric_terrain/terrain_world.gd),
[terrain_backend.gd](../addons/volumetric_terrain/terrain_backend.gd),
[region_world_archive.cpp](../addons/structures/native/region_world_archive.cpp).

Terrain checkpoints stay regional instead of expanding into a whole-world terrain
byte array. Structure/model metadata-first loading and regional reads already
exist. Invalid snapshots inhibit writes. Unknown optional package state is retained;
an optimization must not silently discard it.

`snapshot_restore_budget_us` defaults to 1,000, but `advance_restore` checks time
**after** a provider restore. One expensive provider can exceed that allowance.
Native prepared restores help; a genuinely incremental provider interface would
address the remaining indivisible calls. First measure per-provider time using the
existing `restore <name>` spans. Package-state validation/restoration in
`begin_restore` also runs before the sliced provider loop; it needs separate
accounting. Similarly, `SaveStore.capture` calls providers
serially and already records per-section time/bytes.

### Readiness is more than terrain loaded

[controller.gd](../demo/controller.gd): `_update_loading` first calls
`terrain.loading_state`, then, only when that is ready and spawn height is resolved,
calls [world.gd](../demo/world.gd): `_additional_loading_ready`.

| Gate, in observed evaluation order | Required work / boundary |
| --- | --- |
| Terrain | `world_ready`, required coarse roots, and nearby collision samples. `world._ready` sets `nearby_first=false`, so normal terrain coverage is whole-map coarse coverage. |
| Location reset | No active quest location restoration transaction. |
| Boulders and forest | Default local landscape readiness; whole-landscape mode remains a comparison. Forest owner admission during loading uses the 640 m coverage window. Distant landscape continues later. |
| Immediate object collision | Building/tree collision around the player, with a departure margin. |
| Building horizon | Distant block rendering reports ready. |
| Object horizon | World-wide object horizon reports ready, followed by the nearby visual check. With the horizon active, the regular model readiness helper itself returns horizon readiness; changing only the 128 m query would not localize this gate. |
| Water | Water exists; render state and lake counts are ready. Errors are surfaced first. |
| Zombie population | Calls `population.advance(player_position, true)`; this both advances work and checks completion. |
| Vehicles | Calls `activation.prepare_from_saved()` and checks parked visual coverage. |
| Map | Calls `world_map.prepare_for_play()`. Map warming also starts earlier from `world._update_loading` after verified restore. This gate can release with an explicit error/retry state or after its 120 s failure deadline; it is not an unconditional success guarantee. |
| Stable readiness | Three consecutive ready observations before hiding the loading layer and releasing loading state. |
| Physical spawn and presentation | Floor placement is done on a subsequent physics tick; entry flight/wake can still block actions. |

**Candidate:** separate `advance_startup_work()` from pure readiness queries.
Admit safe independent population/prototype preparation as soon as its own
dependencies exist, then retain the same final correctness predicates. Short-circuit
readiness currently delays the loading-time calls to population and prototype work.
This does not prove that every subsystem is idle earlier: independent `_process`
callbacks also run, so instrument actual start and wait reasons before changing it.

**Larger candidate:** tiered readiness: nearby collision/interaction and conservative
distant representation can precede full-detail distant interiors, decorative owners
and complete map products. This requires usable proxies and visibility/arrival
coverage, not merely deleting a gate. Whole-map terrain and object horizon readiness
are explicit remaining barriers even after local forest/boulder readiness.

[controller.gd](../demo/controller.gd): `teleport`, `_height_ready`,
`_physics_process`, and [world.gd](../demo/world.gd): `_restore_player_pose`,
`_terrain_initialized` connect saved pose, asynchronous height requests and floor
collision. [entry_fly_in.gd](../addons/player_runtime/entry_fly_in.gd) waits for
floor placement and has a 3 s flight plus an applicable 5 s wake presentation.
Measure ready-to-render, loading release, floor-ready and actual control release
separately. Shortening an intentional animation is a product choice, not a CPU gain.

## 3. Continuous runtime and ownership

### Frame and physics dispatch

| Owner | Production work |
| --- | --- |
| [world.gd](../demo/world.gd): `_physics_process` | Package simulation clock, pickup physics, player life/respawn, zombie simulation, native actor activation/settling, then base player physics unless entry/vehicle owns the mode. |
| [controller.gd](../demo/controller.gd): `_physics_process` | Input, floor snap, local terrain readiness, walking/swimming/ladders, building/tree collision guards, one movement integration owner, edit input. Cold traversal can stop motion and reopen loading. |
| [world.gd](../demo/world.gd): `_process` | Interaction hints, authoring transactions, vehicle updates, base loading/stroke handling, water camera, pickups, previews, structure paging/focus and periodic HUD. |
| [terrain_stream.gd](../addons/volumetric_terrain/terrain_stream.gd): `_process` and pre-draw work | Receive results, stage resources, collision, atomic edit publication, LOD scheduling/cut, eviction, relighting, autosave and retirement. |
| Child callbacks | Model horizon, each static collection, block world, water, ecosystem, ground cover, character presentation, combat, UI and package-owned Nodes also run. Timing only `world._process` misses these costs. |

[world_context.gd](../addons/tf_runtime/engine/world_context.gd) owns a bounded
30 Hz authority callback schedule separately from engine physics. Physics demands
can raise the **global** physics rate to 120 Hz. Vehicle entry requests the adapter's
rate through [vehicle_client.gd](../addons/tf_vehicles/vehicle_client.gd).
Consequently, other physics callbacks can run more often, including catch-up ticks.
Native code on those callbacks is still work on their caller's thread.

**Candidate:** separate mandatory fixed-step body integration from perception,
selection, construction and background preparation cadence. Give the latter one
admission budget per displayed frame or their own elapsed-time schedule, preserving
simulation correctness. Do not skip CharacterBody integrations while feeding the
wrong timestep: `actor_world.gd` explicitly documents that failure mode.

### Terrain: authority, meshing, lighting and publication

[terrain_backend.gd](../addons/volumetric_terrain/terrain_backend.gd) owns one
long-lived `Thread` and an ordered job queue for terrain authority. `_run` services
mutations, save/load, height/density/surface queries, mesh requests, relighting and
water slices. Cooperative servicing lets urgent reads/interaction meshes run
between background owners, without crossing mutation/save barriers.
`terrain_stream._schedule` admits background meshes against a four-waiting-job
window. The backend's broader submission limits are 96 jobs and 128 combined
jobs/results, with additional per-kind limits; four is not its total queue cap.
This deliberately bounds stale work; increasing it is not inherently a throughput
improvement.

The normal coarse geometry consists of 64 m-wide full-height owned columns inside
coarser visible patches. Fine terrain and experimental brick/slab/whole-patch
alternatives coexist; do not treat an experimental branch as the normal renderer.
`_build_regions` performs dependency-key/cache reads, reconstruction, decode,
lighting, collision recipes and cache writes. Terrain edits identify affected
owners and can retain unaffected geometry; whole-world reconstruction per edit
is not the current default.

Current parallel work includes:

- `TerrainCore::pipeline_owned_columns` in
  [terrain_binding.cpp](../addons/volumetric_terrain/native/terrain_binding.cpp):
  up to four native pool lanes reconstruct cold coarse roots from private sealed
  field views. The owner consumes columns in order and shades/encodes while later
  geometry runs. It is enabled by default; mixed/warm roots keep the cache path.
- Resident edit geometry/contact/support group tasks, with bounded lanes and
  epoch/revision checks. These are additional parallel paths, not evidence that
  every terrain command is parallel.
- Frozen save publication on a separate thread after coherent capture.

Serialization remains in authoritative world access and ordered lighting/cache
state. [core.cpp](../addons/volumetric_terrain/native/core.cpp): `shade_mesh_impl`
iterates vertices and samples material/visibility through caches that include
mutable memoization. `const World&` alone is not evidence that lighting can be
concurrently called on the same world. Snapshot copying, page faults, cache hashing,
packing and owner publication can dominate after the reconstruction kernel improves.

**Candidates:** immutable dependency-local read views for more independent readers;
separate mutable lighting memoization from field authority; contiguous bulk-native
packets with fewer encode/decode conversions; SIMD/cache-layout work after native
profiles identify arithmetic or memory-bound loops; smaller indivisible upload and
collider construction units. Preserve seams, caves, density authority, cancellation,
matching collision and edit-to-visible completion. Never acknowledge an edit just
because a worker has computed a result.

### Buildings, models, draw submission and collision

[structures_world.gd](../addons/structures/structures_world.gd) owns native block
and per-asset static collections. [model_paging_coordinator.gd](../addons/structures/model_paging_coordinator.gd)
coordinates archive readers, horizon, regional resident transfers, and save/reload
draining. [model_transfer_scheduler.cpp](../addons/structures/native/model_transfer_scheduler.cpp)
shares a bounded transfer budget across collections. Distant visuals and nearby
resident editable/collision records are distinct representations.

The prepared object catalog in
[pack_render_mesh.gd](../addons/structures/pack_render_mesh.gd) already removes
ordinary runtime source merge/LOD compilation when the certified bake matches.
[model_horizon.cpp](../addons/structures/native/model_horizon.cpp) builds visual
pages and uploads MultiMesh buffers. It primes a CPU transform cache before full
upload, addressing a known first-edit GPU readback. Sparse individual rendering and
material-cluster paths in the working tree are experiments; do not assume their
presence means adoption or a qualified performance gain.

[static_collision.cpp](../addons/structures/native/static_collision.cpp):
`NativeStaticBatch::_physics_process` selects/builds proxies **per collection**.
Selection already prunes a spatial bounds hierarchy; immutable convex shapes are
already reused by exact basis within an asset. Shape creation reuse and moving-door
isolation should not be proposed as missing features. Each collection still has
its own build/shape allowance, and selection/removal are not bounded by one shared
world deadline. [structures_world.gd](../addons/structures/structures_world.gd):
`set_model_focus` also visits the collection list each frame.

**Candidates:** one collision admission/retirement scheduler across collections,
prioritized by player corridor and active interactions, with immutable shape reuse
retained; share spatial interest queries instead of multiplying owner scans;
aggregate distant static draws by compatible materials and spatial visibility
where measured; preserve near editable IDs, doors, exact collision and per-object
transactions. Broad merging can worsen culling, update cost and memory, so compare
both submitted surfaces and visible work. Merely making pages smaller is not a
qualified solution in the retained walking evidence.

### Renderer experiments rechecked 3 December

In [model_horizon.cpp](../addons/structures/native/model_horizon.cpp),
`ModelMaterialClusters` now has several distinct, opt-in paths:

| Path | Actual execution | Performance question |
| --- | --- | --- |
| `--model-material-clusters` | One native worker merges immutable vertex/index packets; owner publishes meshes and switches between canonical pages and derived batches. | Do fewer material submissions outweigh rebuild, upload, eviction and retirement costs across actual motion/edits? |
| `--model-view-buckets` | Native CPU view/LOD selection updates spatial MultiMesh buckets using prepared source meshes. | Does reduced per-page submission justify bucket selection and changed-buffer uploads without excessive false-positive visibility? |
| `--gpu-model-batches` | `prepare_geometry_stream` packs immutable source attributes into a float texture. A spatial vertex shader fetches them for shared 64-triangle primitives, with source slice and pose supplied through instances. Native CPU code still plans buckets and LODs. | Can cross-model geometry sharing reduce CPU bindings enough to offset added vertices/texture fetches, memory and fallback coverage? |

The GPU-named path contains no RenderingDevice compute dispatch. It does not
make CPU culling, authority, physics or save work GPU-resident. This distinction
matters when choosing a future compute experiment. Compatibility rendering keeps
canonical geometry; source/LOD/material admission can also leave objects on the
canonical path, so enabling the flag is not proof that the measured object uses it.

`NativeModelHorizon::_process` advances with a 3 ms soft budget during preparation;
ordinary advancement and frame-pre-draw validation retain their own boundaries.
These are not a common deadline with terrain, physics, water or other collections.
The current [walking lab checkpoint](../issues/runtime-performance/WALKING_LAB.md#full-task-checkpoint--2026-12-02)
retains a failed active near/far material check and requires source/LOD-admission
diagnosis plus a final full route. No renderer experiment is promoted here.

### Vegetation and ground cover

[world_ecosystem.gd](../addons/world_ecosystem/world_ecosystem.gd) schedules owner
cells; native scatter produces candidates; terrain surface requests return samples;
native filtering accounts for terrain, buildings, water and roads before publication.
During loading the queue window is eight requests, otherwise two; startup
reconciliation has a 2 ms soft deadline. Forest and boulder candidates can share
surface pages. Already completed local owners need not wait for the whole forest.

[vegetation_world.gd](../addons/vegetation/vegetation_world.gd) bridges tree rendering
and nearby trunk collision. [forest.gd](../addons/vegetation/forest.gd) uses native
selection/flush, travel-distance decision certificates, timed LOD transitions and
MultiMesh pages. **The active tree selection path is CPU/native; the presence of
historical `gpu*` shaders/files does not make it an active compute-culling renderer.**
Wind, fading and surface shading are GPU rendering work. World coverage and distant
visuals remain intentional; the default world sets a long forest draw range.

[ground_cover.gd](../addons/world_ecosystem/ground_cover.gd) handles native view-cell
selection, surface jobs, removal state, foliage shader parameters, boulder visuals
and nearby rock collision. [boulder_horizon.gd](../addons/world_ecosystem/boulder_horizon.gd)
is another publication consumer. Native batches already avoid one simulated node
per plant.

**Candidates:** extend prepared immutable forest resources and slice owner publication;
reduce repeated cross-system exclusion/support queries with revision-local shared
results; GPU cull/compact visual instances only if selection or upload profiling
justifies it. Keep CPU authoritative harvesting, support and collision. A visual
GPU path with continual full readback would undermine its intended benefit.

### Water and coupled edits

[lake_world.gd](../addons/volumetric_water/lake_world.gd) restores prepared state,
handles regional water/ocean residency, terrain/structure occupancy, connected-body
equilibrium, mesh workers and staged publication. Local contacts can use up to four
pool lanes; other jobs use individual pool tasks. Some sampling is serviced by
the terrain owner, so nominally separate water work still competes for it.

Wet edits are revision-owned joint transactions: changed terrain and water retain
the old published representation until compatible replacements are ready.
`_continue_joint_edit`, `_poll_edit_patches`, `_publish_meshes` and
`_commit_prepared_water` are the key handoffs. Water already shares its own
per-frame accounting across process/publication work and retires within remaining
allowance. [publication_budget.gd](../addons/volumetric_water/publication_budget.gd)
defines soft publication allowances, including 650 microseconds in gameplay and
4 ms while loading. This is not a world-wide budget shared with other addons.

**Candidates:** reduce redundant contact/occupancy sampling and improve immutable
terrain-reader throughput; retain local settlement and region-sized transactions.
GPU water presentation may be useful independently of authoritative volume and
equilibrium. Replacing the canonical solver requires conservation, topology,
terrain/building contacts, save/reload and publication proof, not just a fast shader.

### Actors, zombies, vehicles and pickups

| Path | Existing implementation | Candidate boundary |
| --- | --- | --- |
| [actor_world.gd](../addons/world_runtime/actor_world.gd) | Native entity store, activation pool and renderer; normal enable capacity 16. Selection at 0.2 s, batch refresh at 0.1 s, settling each physics tick. Package populations have separate explicit caps. | Run pure planning against versioned snapshots; preserve one body integration owner and declared budgets. |
| [zombie_world.gd](../addons/characters/runtime/zombie_world.gd) | Bounded residents, default six with a separate encounter limit; per-resident readiness/behavior, native navigation/awareness, two fair perception probes per update, corpse/ragdoll handling. | Batch repeated readiness/spatial queries; avoid multiplying noncritical work with physics catch-up; profile animation, rigs and ragdolls separately. |
| [zombie_population.gd](../addons/characters/runtime/zombie_population.gd) | Persistent native population records, surface sampling, supported spawn and incremental character configuration. `_advance_pending` already restricts preparation to one slice per displayed frame. | Do not redo that fix. Measure final admission, vitals/sleep restoration and first active frame, not just construction slices. |
| [navigation_residency.gd](../addons/world_runtime/navigation_residency.gd) | Bounded/snap-rounded interest points refresh on a 250 ms schedule and are distributed to terrain, building and vegetation owners. | Share collision/readiness results with movement/perception using region revisions; retain blocked/unavailable states and route invalidation. |
| [fleet_activation.gd](../addons/tf_vehicles/fleet_activation.gd), [vehicle_client.gd](../addons/tf_vehicles/vehicle_client.gd) | At most four resident vehicle bodies; saved parked prototypes and horizon pages; active vehicles own driving/focus, native spatial selection and adapter simulation. | Prepare prototypes independently when safe; retain dormant render representation, avoid waking all parked cars, measure global 120 Hz consequences. |
| [material_pickups.gd](../addons/world_runtime/material_pickups.gd), [pickup_physics.cpp](../addons/world_runtime/native/pickup_physics.cpp) | Native stores/physics and batch views; bounded targeting queries and revision-based ray cache; inventory transactions preserve item metadata. | Scale active physics by relevance and sleep, without losing drop/recollect/save semantics; profile crowded multi-item scenes. |

The custom [actor_navigator.cpp](../addons/world_runtime/native/actor_navigator.cpp)
and [regional_navigation.cpp](../addons/world_runtime/native/regional_navigation.cpp)
must be considered directly; changing Godot NavigationServer worker settings would
not automatically parallelize this custom route core or its physics queries.

### Input, combat, construction, character presentation and UI

- [world_interaction.gd](../demo/world_interaction.gd) already throttles hint picking
  to 100 ms without catch-up; an actual interaction re-picks current authoritative
  state. Preserve that distinction when caching more queries.
- Terrain tools flow through `controller._update_edit` / `_consume_stroke`,
  [brush_stroke.gd](../demo/brush_stroke.gd), `terrain_world.edit`, backend mutation,
  local reconstruction and atomic publication. Measure accepted input to the
  displayed/collidable result, including support/water dependants.
- [world_attack.gd](../addons/player_runtime/world_attack.gd) binds target selection,
  animation contact, durability, harvesting, repair and destruction. The native
  transaction and its scene feedback are separate costs.
- [combat_world.gd](../addons/player_runtime/combat_world.gd) runs projectile
  sweeps and impacts on physics callbacks; native destruction batches process up
  to 24 block records per slice, then script feedback, terrain craters, chain
  detonations and structural integrity continue. Readiness guards can be queried
  once per projectile segment. Count limits alone do not establish a time bound.
- Construction in `world.gd` (`_edit_structure`, `_advance_site_preparation`,
  `_advance_frontage_placement`) performs support/readiness and inventory/history
  transactions before native placement. Content authoring, package enable/remove
  and library generation are event paths; profile them separately from walking.
- [human_view.gd](../addons/characters/runtime/human_view.gd) handles authored rigs,
  equipment and animation. Dormant handgun presentation preparation already exists.
  First equip, first animation, first material use and first active character frame
  still need separate spans; moving allocation out of one handler can move its
  cost to the following frame.
- HUD/inventory/menu/map and optional package callbacks are scene-owner consumers.
  The base controller already avoids invisible debug-HUD renderer polling, and
  ordinary world telemetry is throttled. Further dirty-driven UI updates are a
  candidate only after attribution; do not assume UI dominates native/render work.

## 4. Save, travel, reload, respawn and shutdown

| Transition | Source path and ownership | Performance/correctness boundary |
| --- | --- | --- |
| Manual save / autosave | `terrain_stream.save_world` / `_flush_manual_save` -> lifecycle/model drain -> backend submit -> `SaveStore.capture` -> native terrain freeze -> publication thread -> commit/checkpoint completion. | Component capture can still cost main-thread time. Disk publication already overlaps later terrain work; preserve coherent sections and durable revision acknowledgement. |
| Reload / reset | `terrain_world.reload_world` and `terrain_stream.reload_world`; wait pending edit/model transfers, emit reload, bump epoch, deactivate/retire old resources, submit load/reset, restore and re-enter readiness. | Bulk deactivation and synchronous signal listeners can spike even when memory destruction is deferred. Do not drop accepted edits or allow stale workers to republish. |
| Walking / vehicle travel | Focus and velocity feed terrain/model/physics residency. Missing current/ahead collision blocks motion and can re-enter loading. | Measure cold travel and stalls, not only warmed stationary frames. Predictive corridor residency is a candidate, bounded by actual memory and travel speed. |
| Teleport | `world.teleport` / `controller.teleport` -> cancel pending actions, height/pose update and loading/readiness. | Arrival cannot inherit old-position collision certificates; bound cancellation/retirement backlog. |
| Death / respawn | [player_life.gd](../addons/player_runtime/player_life.gd): `step` releases vehicle/entry, teleports to saved spawn, searches supported clear positions in bounded attempts, then arms wake presentation. | Keep old ownership draining and new collision ready. Respawn is another cold activation path, not a position assignment. |
| Quit / teardown | Controller shutdown, terrain lifecycle drain, `terrain_backend.stop` / `_run` shutdown branch, owner-specific `_exit_tree` joins. | Backend drains accepted mutations, joins publication and saves coherent state. Forest/map/water workers are joined before their input owners disappear. Measure long joins and cleanup; do not detach unsafe work to make exit look fast. |

The separate [dedicated_main.gd](../addons/world_runtime/dedicated_main.gd) /
[dedicated_world.gd](../addons/world_runtime/dedicated_world.gd) opens its own
`user://authority` save, owns terrain/water/inventory, accepts bounded operator
commands and has an input reader thread. It explicitly rejects ordinary saves
with unsupported component sections. It is not the full client without rendering,
nor evidence of complete multiplayer or full-world server scalability.

### Shared-building and document network path (3 December)

This optional M05 branch is constrained to one writer and two localhost peers;
it does not replicate player movement or the whole game. Activation is idle until
host/join. See the [milestone contract](SHARED_BUILDING_MILESTONE.md) and
[addon scope](../addons/addon_shared_building/README.md).

```text
Mutable client chooses Join
  -> WorldSession.open_session_view
  -> checkpoint_session_view: stop local actions, save, await durable completion
  -> terrain.shutdown_after_edits
  -> open_world: same slot, snapshot-readonly + session-view
  -> ordinary startup/restore/readiness gates
  -> shared_session.join -> network_peer.start_client -> admission
  -> state_transfer snapshot/chunks -> validated native projection -> workshop

Shared Construction placement
  -> shared_session.request_placement / place -> placement_service.begin
  -> bounded native preparation from adapter.polled -> placement_service.advance
  -> commit_paid -> outcome + replication -> owner visual/collision publication
```

The first chain is in [world_session.gd](../addons/world_runtime/world_session.gd):
`checkpoint_session_view` and `_open_session_view`. A successful local checkpoint
has a 30 s deadline; readiness after reopening has a 180 s deadline. These are
failure limits, not expected durations. Joining can pay another whole-world load
even when document transport is fast. A lighter read-only view or reusable sealed
resources would require proof that projected state cannot enter personal save
owners; skipping the checkpoint is not an equivalent optimization.

[network_peer.gd](../addons/addon_network_peer/network_peer.gd): `Pump._process`
calls `poll`. Its receive loop allows 32 packets and 2,000 microseconds, but
`ENetMultiplayerPeer.poll`, an individual receive/dispatch operation and the
subsequent `polled` signal are not preempted by that loop budget. Synchronous
subscribers can add state capture, hash/restore or placement work before `poll`
returns. This is another participant for P01, not an independent hard 2 ms cap.

[state_transfer.gd](../addons/addon_network_peer/state_transfer.gd): `_start`,
`_begin_transfer`, `_next` and `_receive` capture at most 1 MiB and send
16,380-byte payload chunks, one acknowledged chunk at a time. Pump cadence and
acknowledgement turnaround therefore limit throughput as well as the transport's
configured 128 KiB/s bandwidth. The 1 MiB maximum would require 65 chunks;
this is arithmetic, not an observed latency. `_tick` and `refresh` can start
a new snapshot; measure restart counts and actual change bytes before proposing
larger messages, more peers or a pipelined send window. A send window must retain
bounded memory, ordering, integrity and the authority-epoch/recovery contract.

[placement_service.gd](../addons/addon_shared_building/placement_service.gd):
`advance` calls native preparation with `(2048, 16, 1000)` limits, then separately
calls `commit_paid`. [shared_session.gd](../addons/addon_shared_building/shared_session.gd):
`_placement_tick` runs from the adapter's `polled` signal while a job is pending.
The final atomic inventory/world commit, notifications and resulting render or
collision updates need separate spans; native execution is not automatically a
worker. Keep retry intents, writer/content generations and durable outcomes.

For this branch, measure join-click -> checkpoint -> owner shutdown -> reopened
world ready -> transport admission -> document ready; measure placement input ->
authority commit -> client projection -> visible/collidable result separately.
DisplayServer can affect scheduling/presentation around these operations, not
replace their dependency or networking work. No new M05 timing was captured here.

## 5. Where CPU parallelism is useful, and where it is not yet available

| Work | Current concurrency | Safe direction to investigate |
| --- | --- | --- |
| Resource decode | Bounded threaded prefetch; optional heavy-resource subthreads | Dependency-aware priority, memory reservations and measured decode concurrency. |
| Planning | One planning thread plus main resource/render preparation; native searches inside | Parallel independent site evaluations against sealed inputs, deterministic ordered commit; account for retry dependencies. |
| Terrain reconstruction | Four-lane cold-root pipeline plus bounded resident edit tasks | Better snapshot reuse and task granularity; preserve authority barriers and fair interactive service. |
| Terrain lighting | Ordered authority/cache owner while geometry overlaps | Private or immutable/versioned memoization before adding parallel shading. |
| Terrain queries | Cooperative queue and some sealed contact views | Shared immutable read snapshots, batched spatial requests, priority/fairness by consumer. |
| Blocks / model storage | Block mesh worker, regional archive readers, shared native transfer scheduler | Bulk immutable preparation; shared downstream collision/upload admission. |
| Water | Pool jobs and contact groups; sampling can depend on terrain owner | Reduce duplicated samples; exploit sealed independent contacts rather than parallel mutations. |
| AI planning | Native route/awareness work called from simulation; scene/physics query dependencies | Pure decision jobs, compact result packets, versioned read data and explicit commit on owner. |
| Physics bodies, live nodes, GPU publication | Engine/scene owner calls with local budgets | Prepare data elsewhere, admit final work in measured chunks; validate exact engine configuration before using another thread. |
| Saving | Coherent capture then one asynchronous publication | Incremental/provider-prepared capture and reduced duplicate serialization; preserve lease/recovery semantics. |

A central scheduler need not replace all existing queues. Start by sharing
admission/deadline/byte accounting across the owners that currently burst together.
Distinguish CPU work, waiting on dependencies, waiting on a lock, I/O, and publication.
Pool workers waiting for nested work or a single mutable owner do not increase useful
parallelism. Measure active lanes and queue delay, not merely thread count or overall
CPU utilization. Reserve headroom for simulation and rendering; saturating every core
can worsen frame latency.

## 6. Compute shaders: actual candidate and longer-term opportunities

The working-tree GPU path is narrowly scoped. In
[density_compute.hpp](../addons/volumetric_terrain/native/density_compute.hpp),
[density_compute_shader.hpp](../addons/volumetric_terrain/native/density_compute_shader.hpp)
and [gpu_density_worker.hpp](../addons/volumetric_terrain/native/gpu_density_worker.hpp):

- CPU lanes capture quantized density samples and double-precision face decisions.
- Compute reconstructs density-cell representatives, positions and normals.
- Connectivity, simplification, blocks, ordered lighting, collision and scene
  publication remain CPU/owner work. The canonical density field stays unchanged.
- One local-device thread batches up to four waiting jobs / 65,536 cells; buffers
  are reused. Input/output records are 64/144 bytes per cell: up to 4 MiB upload
  and 9 MiB readback for a full batch, before other copies.
- `dispatch` explicitly calls `submit`, `sync`, then `buffer_get_data`; requesting
  geometry lanes wait for results. This is synchronous transport for each batch,
  not asynchronous GPU-resident mesh generation.
- Unsupported/failed/invalid results fall back to CPU; stale epochs are rejected;
  GPU-derived geometry has a separate cache identity. `gpu_landscape` is off by
  default, independently of the default-on CPU pipeline.

**First decision:** finish the existing matched CPU/GPU experiment before a larger
GPU rewrite. Measure packing, copies, initialization/compilation, upload, queue wait,
dispatch/synchronization, readback, downstream CPU work and complete load/control
time. Current local-device counters are CPU wall times, not GPU timestamp timings.

**Possible next designs, conditional on results:** overlap CPU work with in-flight
device batches using a bounded ownership-safe pipeline; reduce/reformat returned
data; perform more of a derived visual pipeline on the GPU so results remain there;
use compute for visual culling/compaction or independently regenerable map/field
products. Purely visual GPU products can be separated from collision, but their
coverage and edit publication must still agree. GPU pathfinding, inventory, scene
construction and save transactions are not default choices for these dependencies.

Godot's [compute guide](https://docs.godotengine.org/en/stable/tutorials/shaders/compute_shaders.html)
documents synchronization/readback concerns, and its
[thread-safety guidance](https://docs.godotengine.org/en/stable/tutorials/performance/thread_safe_apis.html)
distinguishes server APIs from active scene-tree/resource mutation. These are
supplementary API constraints, checked on 2 December 2026; the project's exact
engine build still needs its own validation. Existing separate-rendering shutdown
failures in the walking lab make that setting an experiment, not a blanket fix.

## 7. Ranked improvement ledger

Priority reflects likely leverage and strength of evidence, not a promised speedup.
Each proposal remains open until its acceptance evidence exists.

| ID / priority | Proposed change | Evidence and expected mechanism | Required closure evidence |
| --- | --- | --- | --- |
| P01 / first | Shared frame admission for static collision, terrain/water publication, models, retirement and background character work | Independent allowances can coincide; collision costs previously multiplied across collections. Reduces bursts and catch-up amplification. Water-local and model-transfer shared budgets are foundations to reuse. | Per-frame inclusive work and worst indivisible calls; no starvation; same collision/readiness; strict walking, cold travel, mining, wet edits and blasts; memory/backlog plateau. |
| P02 / first | Start independent loading work at dependency readiness; make final predicates side-effect-free | Late population/prototype advancement; sequential stages coexist with already overlapping work. Reduces avoidable dependency wait. | Timestamp actual job starts, waits and critical path; preserve every readiness predicate, cancellation and owner cleanup; matched saved-load and fresh Generate-to-control trials. |
| P03 / high | Tier distant representation and first-play requirements | Whole-map coarse terrain and world-wide object horizon still precede control. Local forest readiness is already implemented. | Conservative complete distant visuals, playable local collision, cold fast travel, edits at representation boundaries, identical world content and visible review. Requires an explicit representation contract before relaxing gates. |
| P04 / high | Optimize furnished-building submissions by material and visibility region | Retained outward building view has thousands of submissions; material/occlusion experiments are already active. | Multiple building/interior/exterior views and motion; main/render CPU and GPU separately; draw/surface counts, culling, memory, doors/edit updates and visual equivalence. Adopt only after matched whole-route improvement. |
| P05 / high | Extend versioned prepared assets and compatible generation handoff | Prepared object catalog already yields a measured saved-load improvement; forest owner publication and character first use still have bursts. | Automatic dependency freshness, package/authoring invalidation, export delivery, fallback, cold/warm bytes and times; first-use frames and partial-startup teardown. |
| P06 / medium-high | Immutable region read views and shared batched sampling | Many systems queue through terrain authority or call overlapping readiness queries. More consumers can create waiting rather than throughput. | Queue service/wait/lock spans by consumer, snapshot copy and byte costs, deterministic replies, stale rejection, bounded working set, edit latency and fair service. |
| P07 / conditional | Finish GPU reconstruction comparison; extend only if end-to-end benefit exists | Current compute has synchronous 208-byte/cell round trip and downstream CPU stages. CPU pipeline already uses four lanes. | CPU/GPU x serial/overlapped startup matrix on identical inputs; output equivalence, fallback/cancellation, device/driver identity, transfers and full-load/control result. The 3 December source checkpoint has normal storage admission; each future run still needs its own admission. Final-source GPU and full-load gates remain open. |
| P08 / medium | Incremental provider restore/capture and reusable packed native records | 1 ms restore budget is checked after individual provider calls; main-thread capture iterates providers. | Provider timing/size, maximum call time, same restore/save bytes and optional state retention, corruption/failure recovery, clean exit. |
| P09 / medium | Decouple noncritical AI/background cadence from physics rate; share spatial readiness | Driving can increase the global physics rate; several consumers repeat queries. Some scheduling and frame guards already exist. | 60/120 Hz and catch-up comparisons, movement equivalence, perception responsiveness, blocked navigation and ragdoll behavior. No simulated-time shortcuts. |
| P10 / profile-led | Native SIMD, memory layout, allocation and serializer work | Hot loops and packed/native boundaries exist; source inspection alone cannot rank their cost. | Native samples plus allocations/bandwidth where available; matched outputs and complete operation latency, not kernel time alone. |
| P11 / optional-session scope | Reduce shared-building join and replication dependency waits | Mutable joins checkpoint/reopen the world; chunk transfer waits for each acknowledgement; poll subscribers and final placement commit can exceed their local preparation slices. | Separate transition, transfer, commit and projection spans; matched source and session contents; preserve read-only save isolation, integrity, bounded queues, retry identities and authority recovery. No whole-game multiplayer claim. |

Suggested sequence: P01 and critical-path instrumentation first; P02 and P05 using
that attribution; then P03/P04 for larger workload reductions. Finish P07 under its
existing experiment before proposing more GPU architecture. P06/P08/P09 follow the
measured waits and spikes. Pure arithmetic tuning is useful when profiles support it.
This is an implementation proposal; this audit does not claim those changes are done.

## 8. Retained measurements that constrain the plan

| Existing observation | What it establishes | What it does not establish |
| --- | --- | --- |
| Prepared object catalog: cold saved load to control 52.40 -> 43.36 s; 110 bake hits, zero live LOD calls/surface reads | Removing repeated preparation has already paid off in one matched comparison. See [loading evidence](WORLD_LOADING.md#full-saved-world-cold-and-warm-measurements). | Universal gain, warm reference speedup, new generation or clean shutdown; strict runs retained an ObjectDB leak. |
| Four-column batches -> CPU pipeline: cold saved load 42.961 -> 38.997 s; reverse-order repeat 41.128 -> 37.042 s | Actual four-lane geometry/lighting overlap and lower total latency in those comparisons. See [pipeline evidence](WORLD_LOADING.md#full-saved-world-comparison-and-default). | GPU gain; all total change attributable to geometry; statistical/universal performance; clean exit. |
| Early forest: shorter forest stage, but resource preparation before the intervention also varies | Safe overlap and a smaller consumer wait were demonstrated. | Attributable repeatable total gain or smooth loading frames; owner publication was 124-220 ms in that experiment. |
| Large-building collision reuse candidate: largest combined static callback among retained worst frames 8.840 -> 1.514 ms; route still p99 22.047 ms / max 45.735 ms | Shape reuse and hierarchical selection help their measured subsystem. See [large-building evidence](../issues/runtime-performance/WALKING_LAB.md#large-island-buildings--current-priority). | Whole-route stable 61 FPS; the small critical-frame count difference is not a reliable overall speedup. |
| Outward apartment view: about 5,037 draws, 6.9 ms GPU / 5.5 ms render CPU medians; furnishing visibility control removes 2,353 draws and about 2 ms render CPU | Submission and content grouping deserve investigation in real building views. | Permission to remove furnishings; additive per-system cost; representative GPU timing for every angle or the worst walking frame. |
| Corrected cold Generate-to-control 72.354 s in the retained generation record | The old 30 s requirement remains failed, with ordinary entry included. | Current saved-load timing or a measurement of this moving working tree. |

These numbers belong to different scoped runs. Do not add their gains together
or compare them as one before/after series. Existing shutdown failures, source-drift
rejections and unreviewed world-quality requirements remain open.

## 9. Measurement and acceptance plan

Use the existing harnesses, rather than a new source copy or export:
[measure_world_loading.py](../tools/measure_world_loading.py),
[startup_benchmark.gd](../tests/startup_benchmark.gd),
[run_walking_lab.py](../tools/run_walking_lab.py),
[walking_performance.gd](../tests/walking_performance.gd),
[frame_trace.gd](../addons/world_runtime/frame_trace.gd).
Any new captures must pass the normal storage admission and receipt-owned retention.
Coordinate source ownership and renderer/native-build exclusivity before measuring.

1. **Freeze identity.** Record source/native/engine/driver, package and fixture
   hashes, settings, resolution, VSync/cap and physics rate. A shared checkout
   changing during a run invalidates its comparison.
2. **Separate workloads.** Saved-load cold/warm, fresh generation, return/reload,
   first spawn/equip, building walking/turns, cold high-speed travel, mining,
   terrain-water edits, projectile/blast chains, crowded pickups, save during play
   and shutdown. A 64 MiB retained-cache trial is not reboot-cold or a fully cached
   production world.
3. **Trace dependency time.** One operation/job identity across request, dependency
   ready, admission, worker start/end, decode, upload/collision, visible publication
   and control release. Record wait reason and input revision. Use existing spans
   where available and add missing handoff spans before creating another recorder.
4. **Account for the whole frame.** Parent `world process`, `base controller`,
   nested terrain stages and child callbacks overlap; do not sum inclusive spans.
   Count physics ticks per displayed frame. Separate main CPU, render CPU,
   completed GPU measurements, presentation wait and unaccounted time. A long
   draw boundary is not by itself proof of a slow GPU shader.
5. **Observe service quality.** Record frame p50/p95/p99/max and misses against
   the target, input-to-visible edit latency, movement-blocked time, job age,
   stale/cancelled work, actual lane occupancy, peak resident/pending/native/GPU
   bytes, cache hit/miss bytes and I/O. Include loading-frame cadence, not only
   the total duration.
6. **Compare fairly.** Repeated matched order-reversed controls, identical content
   and camera/action route, and a final minimally instrumented run. Expensive
   diagnostics and renderer statistics can perturb the path they are measuring.
7. **Preserve contracts.** Exact/deliberately specified output equivalence,
   save/reload/recovery, collision and visual agreement, cancellation and teardown,
   and bounded memory/backlog. Retain failed results. Do not confuse engineering
   passes with player visual acceptance or universal performance qualification.

For 61 FPS the displayed-frame allowance is approximately **16.393 ms**. Independent
2.5 ms terrain preparation, 0.5 ms terrain retirement, surface replies, model
transfers, water, collision, characters and rendering cannot each assume the entire
remaining frame belongs to them. These are soft admission limits, not guarantees
that a single engine call finishes inside them.

Large gains need a reduction in critical-path work. As an illustration, making a
kernel that accounts for 60% of serial elapsed time ten times faster yields about
2.17x overall, not 10x. The actual fraction must come from this project's traces.
No numerical total-speedup forecast is justified by source inspection alone.

## Audit completion and follow-up boundaries

The source trace and improvement ledger are complete for the scope stated above.
Local link targets and key named entry points were checked, together with the
documentation diff's whitespace. These are documentation checks, not runtime tests.
Implementation, new controlled profiling, exact-build engine/driver attribution,
dynamic package coverage and the existing performance qualification gates are not
claimed complete. Return to this ledger when the active loading/runtime experiments
land: refresh defaults and source ownership first, then select a proposal using
the retained evidence and its closure column. Preserve the existing foundation
status and issue records; this note does not supersede or close their failures.

New original analysis in this file is CC0-1.0 under the repository contribution
policy. It was AI-assisted from the user's request to trace loading through spawning
and gameplay, repository source and existing evidence. No third-party implementation,
asset, dependency or license exception was imported.
