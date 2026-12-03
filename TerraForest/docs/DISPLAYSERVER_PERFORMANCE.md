<!-- SPDX-License-Identifier: CC0-1.0 -->
# DisplayServer, latency and the world lifecycle

## Current-source check — 3 December 2026

Rechecked from clean `master` at `a704915d`. The 2 December investigation below
is retained with its original evidence identity; the conclusion still holds on
this revision. This is a source audit, not a new performance measurement.

**Decision:** retain DisplayServer as the window/presentation owner. Ground each
optimization in the server or data owner that executes its expensive work.
No missing direct DisplayServer path was found that would accelerate terrain
generation, archive loading, collision creation, AI or object rendering.
The source does not establish that the current presentation policy is the
lowest-latency choice for the actual display/driver, either.

The production/auxiliary source inventory still has **16 files** with literal
DisplayServer references, excluding tests, archives and vendor code. Six of the
eleven source fingerprints recorded below are unchanged, including presentation
policy, controller, resource preparation, static collision and GPU reconstruction.
Changed session, world, model-horizon, terrain-backend and walking-test sources
were revisited; the lifecycle trace records the additional paths.

| Rechecked boundary | Source observation | Consequence |
| --- | --- | --- |
| Window policy | `fullscreen_policy.apply`, `set_fullscreen`, `restore_vsync` and `refresh_frame_cap` still own composed fullscreen, VSync and foreground/background caps. `Engine.max_fps` is a separate pacing control. | A direct window call is not a new renderer. Test effective presentation policy separately from CPU/GPU workload changes. |
| Native event delivery | Upstream `OS_Windows::run` and `Window::set_mode` were re-read at the retained engine revision linked below. They already pump DisplayServer events and forward native window mode changes to it. | Literal project call counts underestimate actual use. Replacing the wrapper does not remove simulation or draw work. |
| Gameplay input | `controller._ready` disables input accumulation; `_physics_process` also calls `Input.flush_buffered_events()` before movement guards. | These paths already address buffering. Long owner callbacks, tick waits and presentation queues still need separate attribution. |
| Loading | `WorldSession.open_world` retains threaded dependency preparation; `controller._update_loading` still short-circuits into `world._additional_loading_ready`. | Frame pacing can change polling/slice opportunities, but cannot eliminate resource work or dependency gates. The three stable observations are frame-dependent; they are not the whole spawn cost. |
| Native/render work | Static collision still creates PhysicsServer3D RIDs directly. Terrain still has authority, pool and publication owners. Model horizons still submit batched visuals. | Optimize workload, repeated queries and final publication before replacing wrappers. The updated trace distinguishes the opt-in vertex-pulling renderer from compute. |
| Shared-building join | `world_session._open_session_view` now checkpoints and reopens the existing slot read-only before joining. | Join latency includes save, shutdown, full world readiness and document transfer. DisplayServer cannot shorten those operations directly. |

Follow the [updated lifecycle and subsystem notes](PERFORMANCE_SOURCE_TRACE.md#current-source-check--3-december-2026)
for the newer branches. The implementation order remains shared owner admission
and repeated readiness work (P01/P06/P09), loading dependencies and preparation
(P02/P05/P08), then measured draw-work reductions (P04). D01/D02 below answer the
distinct presentation-latency question. P07 must still qualify final-source GPU
correctness and complete loading before any compute speedup is claimed.

No implementation, runtime preference, save, binary or dependency changed in this
check. No build, engine launch, export or capture was needed. Documentation links,
named source entries and the focused diff are the verification scope.

## Original investigation — 2 December 2026

Source investigation: 2 December 2026. Starting HEAD `f979df61`, `master`, plus
the shared checkout's existing uncommitted changes. This extends the
[loading-to-gameplay source trace](PERFORMANCE_SOURCE_TRACE.md), which maps the
primary client paths, ownership, native jobs, compute experiment and optimization
ledger. It does not claim an exhaustive graph of dynamic addon callbacks or engine
internals. No gameplay code, settings, save, binary or dependency changed in this
investigation; no engine run, build, export or new performance capture was made.

## Finding: DisplayServer is already serving its intended role

There is no source evidence that insufficient direct DisplayServer use causes the
large loading or gameplay costs. It controls the native window and presentation
policy. Terrain, object submission, simulation and GPU compute have different
owners. A requirement to route those workloads through DisplayServer would target
the wrong API. The useful goal is minimal end-to-end latency with efficient work
at each actual owner, including the presentation boundary.

| System | Relevant responsibility | TerraForest evidence |
| --- | --- | --- |
| DisplayServer | Native window, focus, display information and VSync selection | `fullscreen_policy.gd`, browser, session, diagnostics and headless guards |
| Input / SceneTree | Input state and event delivery, UI ownership, callbacks | `controller.gd`, `world.gd`, `mouse_ownership.gd`; accumulated input is already disabled in gameplay |
| RenderingServer | Rendering instances, meshes, MultiMeshes and viewport work; node rendering ultimately reaches this server | Native model horizon, vegetation batches, entity renderer, frame tracing |
| RenderingDevice | GPU buffers, pipelines and compute dispatch | Experimental native terrain reconstruction worker |
| PhysicsServer3D / Jolt | Physics shapes, bodies and collision | Native static proxies, parked vehicles, pickups, player movement |
| Native jobs / WorkerThreadPool / owned threads | CPU preparation, terrain authority, reconstruction, sampling, IO and publication preparation | Terrain backend, regional archives, generation, water and forest preparation |

Godot's [RenderingServer reference](https://docs.godotengine.org/en/latest/classes/class_renderingserver.html)
specifies that bypassing nodes helps when scene overhead is the bottleneck, not
when other work dominates. Thus even a *RenderingServer* rewrite needs attribution.
Already batched MultiMeshes are materially different from thousands of individually
processed visual Nodes.

### Verify the wrappers against the engine, not API names alone

The retained production evidence identifies engine commit `ed1daf0bf` (reported
Godot 4.7.2). The corresponding upstream source was read directly:

- [Window::set_mode](https://github.com/godotengine/godot/blob/ed1daf0bf/scene/main/window.cpp#L502)
  delegates a native window mode change to DisplayServer. TerraForest's
  `window.mode = ...` already reaches that path; replacing the assignment with a
  singleton call does not bypass rendering, simulation or loading work.
- [OS_Windows::run](https://github.com/godotengine/godot/blob/ed1daf0bf/platform/windows/os_windows.cpp#L2187)
  pumps DisplayServer events before the engine iteration. The application does
  not need its own event pump to activate DisplayServer. A long main-thread
  iteration can delay the next pump; adding a call cannot preempt that long work.
- [DisplayServerWindows::window_set_vsync_mode](https://github.com/godotengine/godot/blob/ed1daf0bf/platform/windows/display_server_windows.cpp#L4636)
  forwards the request to the rendering context for an RD renderer. It changes
  presentation synchronization, not the terrain or gameplay algorithm.
- [MultiMesh::set_buffer](https://github.com/godotengine/godot/blob/ed1daf0bf/scene/resources/multimesh.cpp#L189)
  validates the buffer and forwards it to RenderingServer. TerraForest's native
  batch uploads already use this route. Replacing the wrapper alone keeps the
  same instances, surfaces and GPU work.

These are source facts for the retained engine revision, not a new verification
of every installed executable. The API documentation checked on this date uses
Godot's moving `latest` pages; validate proposed changes on the exact build.

## DisplayServer inventory and input path

The search covers `.gd`, `.cpp`, `.h` and `.hpp` under `TerraForest/demo`,
`TerraForest/addons` and `Launcher`, excluding nested tests and archives. Sixteen
files contain DisplayServer references, all GDScript. This includes diagnostics
and auxiliary entry points; it is an inventory, not a runtime call-frequency
measurement. Direct call count is not an optimization target.

| Location / function | Observed use and implication |
| --- | --- |
| [fullscreen_policy.gd](../addons/presentation/fullscreen_policy.gd): `apply`, `set_fullscreen`, `restore_vsync`, `refresh_frame_cap`, `measurement` | Central 1920x1080 viewport policy, composed fullscreen/windowed selection, screen bounds, focus, VSync and frame-cap policy. Unchanged VSync requests are already skipped to avoid needless presentation changes. |
| [world_session.gd](../addons/world_runtime/world_session.gd): `_enter_tree`, `_ready`, `_restore_presentation` | Applies the policy before browser startup and on scene/focus changes. Its Window calls are indirect DisplayServer use, beyond the literal search count. |
| [worlds.gd](../demo/worlds.gd): `_ready`; [world_launch.gd](../demo/world_launch.gd): `command`; [controller.gd](../demo/controller.gd): `_ready`, `_notification` | Browser and normal world launch select cap 60 / VSync enabled. Focus restores this policy. Titles and developer reporting also call DisplayServer. |
| [session_menu.gd](../addons/player_runtime/session_menu.gd): `refresh`; [hub_window.gd](../addons/hub/hub_window.gd) | Fullscreen preference reflection, tray capability and foreground management. These are control/event paths, not world-processing acceleration. |
| [world.gd](../demo/world.gd), [terrain_backend.gd](../addons/volumetric_terrain/terrain_backend.gd), [lake_world.gd](../addons/volumetric_water/lake_world.gd), [first_person_shadows.gd](../addons/player_runtime/first_person_shadows.gd) | Window title or headless/render-availability guards. These guards do not implement meshing or compute through DisplayServer. |
| [generation_job.gd](../addons/world_runtime/generation_job.gd), [dedicated_main.gd](../addons/world_runtime/dedicated_main.gd), [world_presentation.gd](../addons/world_runtime/world_presentation.gd), [arrival_photograph.gd](../addons/world_runtime/arrival_photograph.gd) | Select or reject headless paths and suppress graphical capture where unavailable. |
| [frame_trace.gd](../addons/world_runtime/frame_trace.gd), [structures.gd](../demo/structures.gd), [launcher.gd](../../Launcher/launcher.gd) | Record focus/mode/VSync or select graphical startup/capture behavior. |

Gameplay latency follows this conceptual chain (the render/driver portions may
overlap rather than run serially):

```text
OS input -> engine DisplayServer event processing -> Input / scene dispatch
  -> controller._input: key state, immediate release handling
  -> world._unhandled_input: UI/entry/vehicle ownership guards
  -> controller._unhandled_input: mouse yaw/pitch
  -> physics tick: readiness guards + movement/body integration
  -> process and pre-draw: streaming, publication, visual state
  -> RenderingServer / RenderingDevice: submit and execute
  -> presentation queue / compositor / display scanout
```

`controller._ready` already sets `Input.use_accumulated_input = false`. Godot
documents the responsiveness/CPU tradeoff in its
[Input reference](https://docs.godotengine.org/en/latest/classes/class_input.html#class-input-property-use-accumulated-input).
Keyboard releases are observed before GUI handling, and mouse capture passes
through [mouse_ownership.gd](../addons/world_runtime/mouse_ownership.gd), which
checks focus, root viewport and gameplay ownership. Direct native-window callbacks
would need to preserve those semantics; no measured dispatch bottleneck justifies
replacing them. High mouse polling rates could instead increase callback work.

`motion_latency_ms` measures event-handler timestamp to movement; the stop metric
ends at `frame_post_draw`. Neither includes physical input-device delay or proves
when a changed pixel reaches the monitor. Similarly, `frame_trace._end_draw` and
the walking harness measure engine boundaries, not physical scanout latency.

## How much could DisplayServer changes improve major situations?

There is **no qualified numerical DisplayServer speedup for this game**. The
mechanisms and existing observations support narrower conclusions:

| Situation | What a presentation-policy change can affect | What still needs work |
| --- | --- | --- |
| Saved-world load | Pacing of frame-polled jobs, scene yields and owner-thread slices; final frame visibility | Resource decode, archive validation/restore, terrain reconstruction, model/forest publication and readiness critical path. No direct acceleration of their computation. |
| Fresh Generate-to-control | The same frame-dependent coordinator/publication waits | Native planning, earthworks, object/water generation, verification, save publication and the subsequent load. Existing worker work does not become parallel through DisplayServer. |
| First spawn / respawn | When a prepared frame is presented; frame-counted readiness | Three consecutive ready observations, supported floor placement, actor/prototype activation and intentional entry/wake time. At 60 updates/s three observations are of order 50 ms, not the seconds spent preparing the world. Exact release phase varies. |
| Dense buildings / aiming / forest view | Queueing and synchronization after frame work; cap-limited output rate | Draw/material submission, visibility, shadow/foliage GPU work and model updates. Converting window calls does not reduce their workload. |
| Cold walking / driving | Visible cadence once collision and streaming work completes | Repeated readiness tests, per-collection collision admission, streaming and physics catch-up. Unavailable collision still must block movement. |
| Mining / explosions / water edits | Delay from a completed frame to its presentation | Accepted command, native mutation, geometry/contact/support work and compatible collision/visual publication. A worker finishing is not visible completion. |
| Mouse look / movement | Potentially less presentation queue delay, depending on actual display/driver behavior | Event-pump stalls, tick scheduling, long callbacks and rendering. Input accumulation is already disabled. |
| Unfocused/minimized use | Background energy use through the existing focus-dependent cap | Deliberately doing less background rendering is already a policy; maximum uncapped throughput can consume more power. |

Frame-dependent loading means the effect is not mathematically guaranteed to be
zero: more update opportunities can advance a sliced queue sooner. It also can
compete with workers and increase rendering load. Measure complete readiness and
control under unchanged content rather than deriving a load-speed percentage from
FPS or counting `await process_frame` statements.

### Existing measurements, with their limits preserved

The [walking lab pacing control](../issues/runtime-performance/WALKING_LAB.md)
`20261201T194225225663Z` already compares a frozen scene with reversed-order
cap/VSync controls. Its retained analysis is valid and its receipt reports unchanged
source. Frozen-window details below come from the lab's retained summary; the full
original capture is cold-retained and was not restored for this source audit.

- Cap 60 + VSync: **60.03 / 60.01 FPS**; uncapped/no VSync: **138.96 / 138.82 FPS**.
  This reveals capacity in a frozen scene. It does not establish a 2.3x faster game
  or a measured input-to-photon improvement.
- Cap 61 / no VSync still has **17.938 / 18.683 ms** individual intervals. The
  documented visible desktop was **144.023 Hz** then, not an assumed 60 Hz. The
  result contradicts a blanket claim that 60 cap plus 144 Hz VSync must yield 48 FPS.
- Separate ordinary gameplay runs retain **26.118 / 31.803 ms p99** and
  **44.773 / 62.261 ms maximum** at the apartment/tower frontage. A cap is not proof
  of a CPU bottleneck, but changing it did not establish all-frame gameplay quality.
- A later explosion-recovery diagnosis records three physics steps consuming
  roughly **22-23 ms** while GPU spans are **5.37-8.73 ms**. Another engine sample
  reaches draw submission/binding and a culling-group wait. These are separate runs,
  not additive costs, and neither identifies DisplayServer as the dominant work.

The existing [approved pacing record](../issues/runtime-performance/approved-pacing-2026-11-10.md)
retains the user's foreground cap, VSync and background cap preference. This
investigation changes none of them. Capacity, ordinary gameplay and physical
latency are distinct experiments; no diagnostic result substitutes for acceptance.

One refresh period is **16.67 ms at 60 Hz**, **6.94 ms at 144 Hz**, or **4.17 ms at
240 Hz**. These are arithmetic scales, not predictions of saved latency. Multiple
queues, scheduling and scanout can alter the total. Removing presentation wait
cannot remove 22 ms of required simulation work. If a measured fraction `p` of
serial elapsed time were removable presentation wait, its optimistic speedup
ceiling would be `1 / (1 - p)`; no such fraction is established here.

Godot documents VSync modes and fullscreen behavior in
[DisplayServer](https://docs.godotengine.org/en/latest/classes/class_displayserver.html).
Disabled synchronization can tear; mailbox may reduce latency when there is enough
rendering capacity. Exclusive fullscreen is an OS/driver-dependent experiment with
window-transition tradeoffs. None is a universal lowest-latency guarantee. The
current project deliberately uses composed fullscreen, including hybrid-GPU cases.

## The meaningful direct-server and multicore opportunities

The [full trace](PERFORMANCE_SOURCE_TRACE.md#7-ranked-improvement-ledger) remains
the implementation ledger. The DisplayServer audit sharpens its boundaries:

1. **Coordinate final work across systems (P01).**
   [static_collision.cpp](../addons/structures/native/static_collision.cpp) already
   creates PhysicsServer3D bodies/shapes directly and reuses geometry. Its allowance
   is per collection. A common frame deadline and interest-prioritized admission
   can address simultaneous bursts; replacing its already-direct calls cannot.
   Include terrain, models, water, character preparation and retirement without
   starving necessary collision. Measure worst indivisible calls as well as totals.
2. **Reduce loading's critical path (P02/P05/P08).**
   `world_session.open_world` already uses bounded threaded resource preparation.
   `controller._update_loading` short-circuits into
   `world._additional_loading_ready`, whose later stages advance population and
   vehicle prototypes. Separate safe preparation from readiness predicates and
   measure actual start/wait times. Prepared objects already removed live merge/LOD
   work: a retained matched cold comparison is **52.40 -> 43.36 s** to control.
   Forest publication still measured **124-220 ms in one owner call** in its
   experiment. Those are concrete opportunities unrelated to window API depth.
3. **Reduce draw work, then consider removing residual node overhead (P04).**
   [model_horizon.cpp](../addons/structures/native/model_horizon.cpp),
   [entity_renderer.cpp](../addons/world_runtime/native/entity_renderer.cpp) and
   [vegetation flush](../addons/vegetation_runtime/native/flush.cpp) already batch
   visuals through MultiMesh. Spatial/material batching, dirty-only uploads and
   appropriate culling can change workload. A raw RenderingServer RID experiment
   is justified only where measured page-node traversal/updates remain material;
   it must own RID retirement, bounds, scene removal and editable identity safely.
4. **Increase useful parallelism, not just thread count (P06/P09/P10).**
   Terrain already has an authority thread, pool tasks and the default four-lane
   cold-root pipeline. Shared immutable input views, reduced duplicate sampling,
   compact native packets and dependency-aware scheduling can expand concurrent
   useful work. Body integration and mutable authority still have owners. Global
   120 Hz physics requested for driving can multiply unrelated callbacks.
5. **Keep compute transport in the accounting (P07).**
   [gpu_density_worker.hpp](../addons/volumetric_terrain/native/gpu_density_worker.hpp)
   uses `RenderingServer.create_local_rendering_device`, dispatches, synchronizes
   and reads results back. It is off by default. DisplayServer does not replace
   that path. A local RenderingDevice cannot directly share resources with the
   global screen-rendering device, per the
   [RenderingServer API](https://docs.godotengine.org/en/latest/classes/class_renderingserver.html#class-renderingserver-method-create-local-rendering-device).
   A future GPU-resident visual pipeline therefore needs deliberate device/resource
   ownership, not merely removal of the readback call. Keep authoritative collision,
   editing, determinism/fallback and transport costs explicit. See the
   [compute guide](https://docs.godotengine.org/en/latest/tutorials/shaders/compute_shaders.html).

Direct server access does not make live scene/resource mutation safe on arbitrary
workers. Follow the [thread-safety constraints](https://docs.godotengine.org/en/latest/tutorials/performance/thread_safe_apis.html)
and the exact engine's configuration. The retained production separate-render-thread
experiment has empty-image errors; a clean minimal project separately reproduces
a shutdown defect. This does not prove a general engine ceiling, and that setting
is not an adopted optimization.

## Follow-up experiments and closure evidence

These are open proposals, not implemented fixes or pending required work for this
source audit. Reuse the existing loading/walking harnesses and artifact admission;
do not create a second profiler, saved world or export just for this review.

| ID | Next investigation | Evidence required to close |
| --- | --- | --- |
| D01 | Extend presentation attribution on a frozen build | Existing per-frame cap/VSync/focus and refresh identity plus explicit effective backend, window/display pixel sizes and queue/present timing where available. Engine post-draw must remain labeled separately from scanout. Driver-level attribution must distinguish requested from effective behavior. |
| D02 | Compare physical latency in representative interactive scenes | Unchanged resolution/content, warmup outside windows, repeated order-reversed controls and normal gameplay baseline. Use suitable hardware for input-to-photon timing; external presentation traces are explicitly labeled proxies. Include high-polling mouse, movement, equip and edits; report power/thermal consequences. |
| D03 | Test any mode policy through the existing owner | Ensure scene changes, focus, F11, dialogs and startup do not silently restore a different test mode. `restore_vsync` currently enforces enabled; the walking harness explicitly overrides policy for diagnostics. Preserve the accepted default unless a separately reviewed change is intended. |
| D04 | Test a selected RenderingServer/native workload change | First attribute node, submission, CPU/GPU, wait and publication costs. Keep content, collision, saves and visual quality equivalent; compare complete routes, cold travel and load/control, memory/backlog and teardown. Accept neither higher frozen FPS nor a faster isolated kernel as whole-game proof. |

Source inspection cannot choose the best VSync mode for this machine or promise a
percentage improvement. The next implementation choice should follow measured
critical work from P01/P02/P04, with D01/D02 answering the separate presentation
latency question. Existing stable-61-FPS, loading, shutdown and visual-acceptance
failures stay open in the linked contracts.

## Review identity and verification

Selected SHA-256 prefixes of the inspected working-tree bytes (16 hex characters,
not a complete reproducible source/binary manifest):

| Path relative to TerraForest | SHA-256 prefix |
| --- | --- |
| `addons/presentation/fullscreen_policy.gd` | `83f0d71bff21d17b` |
| `addons/world_runtime/world_session.gd` | `113fb8a363789aca` |
| `demo/world_launch.gd` | `57c9d9622ba205f2` |
| `demo/controller.gd` | `83c48748267c733a` |
| `demo/world.gd` | `8357f7c8b44660e8` |
| `addons/world_runtime/startup_resources.gd` | `6137ddacf2b6c42c` |
| `addons/structures/native/static_collision.cpp` | `73efcc77fd44a239` |
| `addons/structures/native/model_horizon.cpp` | `6a9df7d14580ab3e` |
| `addons/volumetric_terrain/terrain_backend.gd` | `fcf6be62951cbab0` |
| `addons/volumetric_terrain/native/gpu_density_worker.hpp` | `9475df380d2ad7eb` |
| `tests/walking_performance.gd` | `4a7c67beacf5aa27` |

Verification is limited to source/reference inspection, local link and named-entry
checks and whitespace review. The earlier lifecycle audit is reused, not presented
as a fresh runtime trace. Exact-build profiling and physical-latency measurement
remain the explicit return triggers above. No runtime tests were needed for this
documentation-only change, and no overlapping native/render work was launched.

New original analysis is CC0-1.0 under the contribution policy. AI-assisted from
the user's DisplayServer-first performance request, repository source and retained
evidence, with linked official API/engine sources used as references. No upstream
implementation, asset, dependency or license exception was imported.
