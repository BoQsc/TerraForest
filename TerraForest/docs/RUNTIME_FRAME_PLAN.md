<!-- SPDX-License-Identifier: CC0-1.0 -->
# A runtime designed for 100 FPS uncapped and stable 61 FPS

15 December 2026 · Architecture proposal · **Performance qualification open**

**Build around one editable world, one simulation clock and one shared
limit for optional work in each frame.** Keep Godot 4.7 Forward+, Jolt,
the native world owners and current saves as the reference. Change how
much work a view or edit creates, when the engine receives it and how much
active content a region costs. Do this one working path at a time.

**Keep the same game on screen and under the player's control.** The
budget assumes the current full-quality resolution, view distances,
density, lighting, shadows, animation, interaction range and simulation
rate. Recover time by removing duplicate work. A shortcut that drops
details, makes a door late to open or changes what a player can reach
fails even if it meets every frame deadline. Use the
[equivalence checks](#preserve-presentation-and-play) for every owner.

The [world architecture review](RUNTIME_WORLD_REVIEW.md) compares
established techniques with the systems already in TerraForest.
Its [first field test](RUNTIME_WORLD_REVIEW.md#next-proofs-in-order)
follows a change from the owner to the pass that consumes it.
The [twelve turn comparisons](RUNTIME_TURN_MARKERS.md) pointed to
the preceding device frame. The [driver measurements](RUNTIME_DRAW_COSTS.md)
matched all 4,397 observed blocking fence calls to that frame.
Even excluding every timed driver call leaves 3,421 of 3,625 frames
above 10 ms on the lighter trace. Keep the queue depth. The
[moving-view comparison](RUNTIME_SURFACE_WORK.md) reduced draw
commands in all 3,557 matched pairs but missed more deadlines on
both complete routes. The [native view planner](RUNTIME_VIEW_PLANNING.md)
then saved 41% and 63% of planning cycles on fixed views. The larger
cost on deferred updates is outside the planner. The
[page binding trial](RUNTIME_PAGE_BINDINGS.md) avoided 87% of the
property writes implied by its live settlement decisions. Test
retaining unchanged groups through complete updates, including forced
fallback, then check the first consuming draw. Measure transparency
separately. Keep the whole-frame targets unchanged.

**Design for extension at the same boundary.** Use one trusted
implementation per feature, with [data-only packages](RUNTIME_EXTENSION_DESIGN.md)
sharing its native records. Keep GDScript for setup, UI, low-rate
actions and bounded engine publication. Keep the existing transport,
one authority and a direct offline path. The [collector](RUNTIME_NETWORK_SELECTION.md)
and [delivery tests](RUNTIME_NETWORK_CAPACITY.md) show that reducing
selection cost and delivering fresh state are separate requirements.
Neither improves the solo rendering baseline.

Start with two different problems found in [the first full-quality
sprints](RUNTIME_FRAME_EVIDENCE.md#testing-the-100-fps-design). At the
saved settlement the mean draw interval leaves too little time for
gameplay. At the apartments the game averaged 115.52 FPS but missed
61 FPS on 34 frames. Prioritize steady rendering cost at the settlement
and delayed stalls after cell crossings at the apartments. No defaults, binaries or
gameplay limits change in this plan.

The [next set of trials](RUNTIME_FRAME_TRIALS.md) tested a denser saved
position after the save changed. Its slowest 60 averaged **19.582 ms**,
including 10.185 ms before drawing and 9.397 ms in the draw. Keep the
two sides of the work in scope together. Even a perfect 5 ms ceiling
on drawing alone would leave 94 misses at 61 FPS in that recording.
The tests also identified reusable ground-cover data and ruled out
automatic grouping of the observed collision requests.

The [fixed-step measurements](RUNTIME_TICK_TRIALS.md) now bound what
both systems must achieve together. The detailed settlement sprint spent
4.583 ms per tick at 60 Hz. At that cost 100 draws a second leave
7.250 ms per draw for all other work, against 10.795 ms observed.
Even at 3 ms per step, the current 8.182 ms mean draw interval would
consume almost the entire 8.2 ms remaining average. Track the full
non-physics interval as well as the frame containing the step.

The [two-stage replay](RUNTIME_PIPELINE_REPLAY.md) quantifies the size
of the architecture change. At the observed costs, the two saved
diagnostics require **3.54–3.97 ms per draw** of overlap or removal
on average at 100 FPS. Even hiding all fixed-step work behind drawing
would leave a deficit of 0.79–1.14 ms. On a separate unprofiled saved
recording, ideal full overlap processed 110.43 recorded packets a
second, but missed 18 deadlines at 61 and increased p95 state age.
Treat this as a work model only. Keep input age and draw completion as
separate gates.

The [spacing and navigation tests](RUNTIME_SPACING.md) give a reason
to record when a decision takes effect. Changing the amount of route
work delivered on a tick changed later contacts and damage even with
the original steering code. Three schedule swaps reproduced the source
outcome across two implementations. Keep one authority for applying
results, with a record of the application tick and world revision.

Treat characters, vehicles and props as replaceable test loads.
Invest in shared simulation, spatial queries and presentation.
Require a [replacement and unload test](RUNTIME_DRAW_COSTS.md#next-implementation-decision)
with two resource sets and a data-only addon before generalizing a
change. Keep assumptions about a particular rig, animation track,
material, object name or mesh layout out of these systems.

### Delivery sequence

| Order | Lead owner and deliverable | Decision before expanding scope |
|---|---|---|
| 1 | Walking lab — [paired route evidence](#first-three-experiments) with frame, tick, job and page IDs | Separate submission, GPU cost, scheduler waits and publication bursts. Leave unattributed time visible. |
| 2 | Renderer — separate structure submission, local shadows and grass cost. World runtime — [record work](#how-a-frame-would-run) for cover, terrain and water | Keep enforcement off until simultaneous costs and service rates justify it. Test each change alone. |
| 3 | Streaming and physics — [one street](#a-shared-interest-and-collision-readiness) with shared queries, then [one editable shoreline](#b-local-terrain-and-water-edits) | Require identical motion, world revisions, quantities and visible results under pressure. |
| 4 | Gameplay and sessions — [art-independent simulation](#c-simulation-independent-of-character-art), then [save and guest lifecycle](#d-content-saves-and-connected-play) | Prove local and connected state equivalence before increasing active limits. |
| 5 | Content owners — [integrated capacity matrix](#how-content-earns-its-budget) and [full qualification](#execution-and-acceptance) | Publish the largest tested workload that passes and the first one that fails. |

## Frame budget and content reserve

The targets are **100 FPS uncapped with current content** and **stable
61 FPS through gameplay**. Measure throughput as frame count divided by
elapsed time. Check every frame against the 61 FPS deadline, including
first use, travel and catch-up. Also track the stricter 10 ms design
ceiling on every current-content draw. It quantifies how much room
remains for new content even on a route that averages over 100 FPS.
Existing acceptance and commit rules still apply.

| Uncapped frame | Maximum | What the time pays for |
|---|---:|---|
| Current full-quality game at 1× | 10.0000 ms | All existing gameplay, streaming, rendering, ordinary interactions and their peaks |
| Expanded workload | 13.1148 ms | Up to 3.1148 ms more on the critical path while keeping the agreed 20% reserve |
| Absolute 61 FPS deadline | 16.3934 ms | The remaining 3.2787 ms absorbs variation. Do not assign it to routine content. |

The table rounds each value independently. Use the exact comparisons
`elapsed_us * 61 > 800000` and
`elapsed_us * 61 > 1000000`. One miss fails the respective all-frame test.
Report the 10 ms design target separately. An incremental gain may qualify
while the overall goal stays open under the [existing delivery rules](FRAME_HEADROOM.md#delivery-order-and-return-criteria).

**Use a shared deadline.** The 5 ms before pre-draw and 5 ms drawing
split is useful for diagnosis. Enforcing each half independently would
misclassify 460 on-time frames at the settlement and 508 at the apartments.
Keep measuring input, fixed steps and authority against a working 3 ms
allocation, and game, UI and view updates against 1 ms. Give optional
publication and retirement together **up to** 1 ms per draw opportunity
across all physics steps and addons. Never restart this timer on catch-up.

Before granting optional work, subtract elapsed host time, outstanding
mandatory cost and a draw estimate from 10 ms. Clamp the remainder to
zero and the unused optional allowance. Estimate from recent completed
draws for comparable view and pass counts, with separate cold and changed
view samples. Replay estimates using only information available at the
decision point. Record both underestimates and wasted time. A 6 ms draw
estimate and 3.6 ms already spent leave at most 0.4 ms if no required
work remains. At 8 ms plus 3.6 ms, stop speculative work and record the
shortfall. If that continues, reduce the cost of the limiting pass or
prepare it earlier. An empty optional queue still cannot fix an overrun
in required work.

The [250 µs replay](RUNTIME_FRAME_EVIDENCE.md#replaying-optional-work-decisions)
rejected a fixed 5 ms reservation, a recent p95 and a recent maximum as
standalone rules. All three admitted work on frames that would then miss
10 ms. Some served no work for an entire sprint. The 1 ms allowance is
a ceiling to test. No subsystem can count on receiving it each frame.

Track a separate proposed 10 ms GPU span for 1×. CPU execution, worker
time, drawing waits and GPU spans overlap. Never add those clocks to infer
cadence or sell their margins twice. Measure the complete expanded scene
to prove that new content fits. A small upload can also cost time in a
later draw.

## Why these systems first

The [repeat visits](RUNTIME_SPRINT_POSITIONS.md) compare 20,552
intervals across two saves. All 6,672 single-tick settlement frames
took over 10 ms. At matched locations where only one visit missed 61,
the slower interval cost more in process callbacks as well as drawing
on average. Measure what each pass consumes after a scene change.

The [earlier five recordings](RUNTIME_FRAME_EVIDENCE.md#earlier-evidence)
separate continuous cost from isolated stalls.

* **Steady work is too high.** One saved sprint averaged 81.51 FPS. Of
  2,448 intervals, 1,819 exceeded 10 ms and 1,107 exceeded the reserve.
  Every draw section alone took over 5 ms. The worst frame spent 33.271 ms
  there. Optimizing only the slowest events would leave little room for content.
* **Travel needs two controls.** That sprint missed 61 on 51 frames with
  zero 32 m player cell crossings. On the apartment street 36 of 85 misses
  occurred in crossing windows. Test actual 16 m canopy updates, 32 m
  crossings, arrivals, uploads and retirements independently.
* **Catch-up can compound a delay.** Of 1,200 player intervals over 20 ms,
  832 contained one physics tick. Of 402 multi-tick intervals, 368 took
  over 20 ms. Lowering physics frequency would obscure both the first
  delay and its effect on simulation.
* **Drawing has multiple causes.** Of 1,373 late draws in a low-clock
  diagnostic, 585 had device spans over 1/61 second. A separate set of
  [earlier traces](WORLD_RENDERING_CONTRACT.md#separating-long-waits-from-additional-cpu-work)
  found extra host cycles on 229 of 247 comparable slow draws while GPU
  spans stayed under 10 ms. Identify the limiting operation in each
  workload. Neither observation establishes a universal bottleneck.

## Ownership and the new frame boundary

The [source trace](PERFORMANCE_SOURCE_TRACE.md#7-ranked-improvement-ledger)
already identifies separate allowances. Keep the specialized owners and
move **permission to start optional work** into one native service scoped
to the active world. It should have no authority over game outcomes.

| Existing owner | What the source does now | Proposed change |
|---|---|---|
| [World context](../addons/tf_runtime/engine/world_context.gd) and [world scene](../demo/world.gd) | Advance the shared clock, package callbacks, bodies, controls and interaction. Child nodes also work independently. | Open one accounting period before the first tick or process callback. Collect independent child costs through pre-draw. Keep authority ordering independent of rendering. |
| [Terrain stream](../addons/volumetric_terrain/terrain_stream.gd) | Shares staging within a process frame. Defaults include 2,500 µs staging, 1,000 µs surface receipt and 500 µs retirement. Some receipt time is deducted. A wide edit can draw on separate slack. | Account for receipt, dispatch, preparation, engine attachment, pre-draw and release under the same period. Protect collision and joint edit tickets. |
| [Lake world](../addons/volumetric_water/lake_world.gd) | Shares 850 µs locally, including some retirement. | Feed remaining time into its existing checks. Distinguish required local settlement from optional ocean and render pages. |
| [Structures](../addons/structures/structures_world.gd), [horizon](../addons/structures/native/model_horizon.hpp) and [blocks](../addons/structures/native/block_world.cpp) | Transfer tick uses 500 µs. Horizon has a separate 1,500 µs default. The block uploader permits an oversized first mesh. Collision follows upload. | Keep transfer byte and record guards. Account for the first upload, horizon work, collision and retirement separately. Split or prepare oversized units upstream. |
| [Cover](../addons/world_ecosystem/ground_cover.gd), [forest](../addons/vegetation/forest.gd) and [canopy](../addons/vegetation/canopy_shadows.gd) | Selection, placement, transitions, mask delivery and material writes have different triggers. | Submit changed owners and exact upload sizes. Keep visual focus, collision focus and shadow invalidation independent. |
| [Save store](../addons/tf_runtime/engine/save_store.gd) and [world services](../addons/world_runtime/world_services.gd) | Capture providers synchronously and check restore time between providers. | Snapshot an immutable revision, encode bounded records off the scene thread and preserve the existing durable commit and recovery protocol. |

These are **local policy limits**, not measured costs. Adding their maxima
would double-count some work. Record actual overlap before enforcing any
new limit.

Keep the integration small. Give each existing owner a handle at world
startup. At a work boundary the owner requests time and bytes for a batch,
receives a grant or a deferral, then reports elapsed time and progress.
The owner retains its queue, worker and cancellation logic. Pass numeric
handles and counts across addon boundaries. Keep per-object bookkeeping
out of the scene bridge. With the service disabled, the same owner runs
its original code and limits.

### How a frame would run

Test a [bounded preparation stage](RUNTIME_PIPELINE_REPLAY.md#what-to-build)
with one packet drawing and at most one in preparation. Keep the
existing safe render mode. Give workers immutable records and revision
numbers. The scene thread applies only valid changes. Keep authoritative
physics and ordered events on their current owners, with synchronous
fallback for mandatory work. Time that fallback and subsequent draws.
The [moving camera test](RUNTIME_CAMERA_REPLAY.md) rules out a dedicated
worker for camera-only page changes at the observed costs. Even free
updates would leave the measured saved sequence slower. Before assigning
a producer, measure its potential saving on the whole frame with its
consumer enabled, including the cost of restoring state.

1. **Open once.** Give the world a monotonically increasing frame serial
   independent of physics tick IDs. Cover zero-tick draws, catch-up, deferred
   callbacks and pre-draw. A forced redraw cannot refill the allowance.
   The headless host uses a simulation service period without a draw dependency.
2. **Advance required work.** Preserve input, one integrator per active
   body, authoritative events, readiness, local edit deadlines and network
   service. The current base is 60 Hz physics with 30 Hz authority callbacks.
   [Vehicles](VEHICLE_PACKS.md) can raise the global rate to 120 Hz.
   Count due, completed and dropped ticks. Allow no lost simulation time.
3. **Request work by change.** A compact request names owner, region,
   world epoch, dependency revisions, class, due tick, estimated next-step
   cost, bytes, upload count and cancellation handle. Coalesce obsolete
   view requests only. Preserve every ordered command and accepted edit.
4. **Prepare on bounded workers.** Read immutable inputs. Reserve space
   for current, in-flight, replacement and retiring data before dispatch.
   Poll completed results without waiting. Keep scene changes, physics
   publication and GPU resource operations on their current safe owner.
   [Godot's threading guidance](https://docs.godotengine.org/en/4.7/tutorials/performance/thread_safe_apis.html)
   explains the scene and synchronization constraints.
5. **Admit the next optional unit.** Use the smaller of unspent optional
   time and time to the pre-draw target after reserving remaining required
   work. Check local limits, remaining bytes and upload count as well.
   Estimate from measured high costs by operation and size. Admit one
   bounded unit, charge actual elapsed time once, then recalculate. No
   callback gets a fresh allowance. Unknown or indivisible expensive work
   needs a measured smaller unit or preparation before play.
6. **Validate and swap.** Check epoch, relevant revisions and live transforms
   at publication. Keep the last valid view until complete replacement.
   Stale collision never authorizes movement. Discard superseded replies,
   cancel further work and charge cleanup. Publish a joint edit as one
   coherent visible, physical and water revision.
7. **Make overload visible.** Within a priority class use earliest deadlines
   and rotate equal work. Reserve service for cleanup within the same
   allowance and throttle new speculative work when retirement grows.
   Track queue age, bytes, oldest deadline, oversized calls and unused time.
   A growing queue, blocked travel, stale view, hidden loading stop or
   late required operation fails the trial. A timer cannot interrupt an
   engine call already in progress.

## First three experiments

### 1. Identify what occupies a slow draw

Use the reference runs below to pin a reproducible view and load. Capture
straight travel, the first retreat, a return and repeated turns. Replay
the equipment wheel separately. Compare the preceding, affected and next
draw across zero, one and multiple ticks. Keep full distributions even
when a detailed trace retains only the worst samples.

At the settlement, start with the slowest rolling 60. Recovering the
**6.698 ms** average shortfall there needs a change across frames.
Identify the passes, CPU work or waits repeated in that view. At the
apartments, follow requests, attachments, uploads and releases through
at least 100 ms after each 32 m crossing. In the new sprint all 17
crossing-window misses came one to five frames later. Match nearby
non-crossing intervals by view and tick count. Compare the same pass
across both locations before deciding to replace a shared renderer path.

At the [updated saved position](RUNTIME_FRAME_TRIALS.md#returning-to-the-saved-position)
the slowest original window requires a **9.582 ms** average reduction
for 10 ms and **3.189 ms** even to average 61 FPS. Meeting an average
leaves the worst intervals unresolved. Use the same input positions
and poses to compare the cost of the same visible work. The next
comparison must account for both sides of the draw boundary.

* **Before drawing**, split required ticks from work caused by the
  moving view. The [longest frames](RUNTIME_SPRINT_POSITIONS.md#do-the-cover-batches-become-expensive-together)
  show frequent simultaneous cover costs. The [full sprints](RUNTIME_COVER_ADMISSION.md)
  show how often selection changes pages. Even removing all nine
  callbacks and three terrain timers from the observed intervals
  leaves 343 saved and 57 apartment frames late. Test the effect on
  later draws and steps before proposing a new scheduler.
  Time the producer and its consumer separately. Trace the source of
  multi-tick frames back through the preceding draw.
* **During drawing**, preserve the current geometry and record the
  repeated list of structure surfaces per camera, light and pass. Count
  unchanged entries as well as additions and removals. Test incremental
  list maintenance only if it reduces actual host preparation. Validate
  colour, depth, shadow and interaction parity. The [frozen controls](RUNTIME_FRAME_TRIALS.md#what-submits-the-work-in-the-new-saved-view)
  also identify grass as a separate GPU cost. Repeat that test with
  existing geometry and per-pass timings. Exclude the combined cover
  and boulder controls that failed to restore their counters.

| Evidence at the slow interval | Next controlled change | Reason to stop that branch |
|---|---|---|
| High active CPU work in repeated setup, depth or submission | Isolate changed material bindings and unchanged page submissions at matched visibility. Measure calls, primitives, uploads and pipeline counts by pass. | No repeatable fall in active work, or moving images differ |
| Main thread ready but unscheduled, blocked on a worker, or spinning | Trace the worker that releases the wait. Move one competing optional producer away from that interval. Keep the default worker count. | No aligned worker evidence or the change moves the stall to later frames |
| Completed device span exceeds budget | Separate opaque work from local shadows and uploads. Compare one reversible caster filter with the ordinary renderer. | Lower draw count without lower device cost, changed pixels or expensive list churn |
| Long before-process time | Split input dispatch, fixed steps, physics server, callbacks and limiter waits. Match equipment state and test the same contact workload. | A phase label alone cannot identify the responsible call |

Join completed [RenderingDevice timestamps](https://docs.godotengine.org/en/4.7/classes/class_renderingdevice.html#class-renderingdevice-method-get-captured-timestamps-frame)
by device identity and containment in the host draw interval. Keep missing
matches unknown. Use existing [frame tracing](FRAME_TRACE.md) and the
[bounded scheduling profile](../tools/frame_wait.wprp) only where available.
The [previous Windows calibration](../issues/runtime-performance/WALKING_LAB.md#latest-revision-measured-work-and-profiler-controls)
failed. Without [running, ready and waiting evidence](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/cpu-analysis),
use application job enqueue, start, finish and consume timestamps. Leave
the OS wait cause open. No privilege, driver or power changes are assumed.

### 2. Test shared publication without changing game rules

Start with a **record-only** implementation in `world_runtime`. Observe
cover, terrain and water, including the callback that receives a worker
result after the normal process turn. Record the optional decisions the
service would make while the existing schedulers still decide. Reconcile
exclusive host time with the recorder. Measure the observer itself.

The [callback profiles](RUNTIME_FRAME_EVIDENCE.md#are-terrain-and-water-spending-time-together)
show limited overlap in the worst samples. They also show a substantial
single-tick cost. Trace the required movement, contact and spatial queries
on that tick in parallel with recording the optional queues. If required
work dominates, advance the [shared spatial query experiment](#a-shared-interest-and-collision-readiness)
before any change to optional scheduling. In the [new apartment profile](RUNTIME_FRAME_TRIALS.md#can-ground-cover-reuse-existing-page-data)
seven of 24 slow samples contained at least 1 ms each in terrain and
native static batches. Give this pair priority over the terrain and
water combination. On [two complete routes](RUNTIME_PROCESS_OWNERS.md#what-accounts-for-the-slow-steps)
both terrain and native cover reached 1 ms in 81 frames. Only 17
coincided with cell retirement or return. Preserve separate paths for
receipt and staging, and for changing membership. Check the first
consuming draw before enforcing any shared allowance.

Replay simultaneous ready surface replies, ocean page work, retirement
and a required wet edit using fixed inputs. Include a unit larger than the
remaining allowance, two ticks, a late reply after reset and a direction
reversal. Require exact ticket order, no double spending, unchanged
collision and quantities, bounded queue age and complete drainage. Confirm
real overlap on the routes. If overlap is rare, leave enforcement off and
work on the expensive individual call or draw identified in experiment 1.

If overlap matters, enable **only optional** terrain and water admission
in a local trial. Compare unmodified, accounting-only and enforced modes.
Keep existing local ceilings. Add blocks, model transfer, cover and finally
save preparation one owner at a time after the preceding slice proves useful.
Measure upload and destruction effects through subsequent draws. A faster
frame purchased with delayed readiness or accumulating work fails.

### 3. Reduce work created by a moving view

Keep the full world horizon. Reuse prepared geometry and partition by
spatial owner, compatible material, LOD and actual pass cost. A
[MultiMesh is culled as a unit](https://docs.godotengine.org/en/4.7/tutorials/performance/using_multimesh.html).
Small pages reduce false visibility but create more submissions. Test a
small range of page sizes on the same saved views. Compare main-thread
work, light and camera visibility, primitives, upload bytes and retirement.
Use current per-instance paths as controls. Never merge the entire town.

* **Keep membership separate from transforms.** In the [pass samples](RUNTIME_SURFACE_WORK.md#measurements-from-the-unchanged-renderer)
  about half of opaque commands repeated geometry, pipeline and
  bindings when ignoring the transform set. Retain the local shared
  geometry trial. Compare prepared member lists and dirty transform
  ranges separately against its full scan and buffer replacement.
  [Count actual submissions](RUNTIME_SURFACE_WORK.md#check-the-primitive-counter-against-the-commands)
  across LOD paths. Measure pre-draw work, first consumption and
  retirement together. Prove full moving coverage and edit recovery
  before expanding to another owner.
* **Keep the local canopy reuse switch.** The [mask experiment](../issues/runtime-performance/WALKING_LAB.md#tree-shadow-mask-at-the-16-m-crossing)
  reduced update-window misses from 12 to 3 on the saved route, while
  total misses rose from 200 to 333 at unmatched clocks. Separate pixel
  updates from binding identity and test continuous movement.
* **Reuse unchanged cover inputs at selection.** The [native trial](RUNTIME_FRAME_TRIALS.md#reselecting-the-real-resident-pages)
  reduced the cost of a forced reselection by roughly half on two
  actual resident sets. Treat numeric page bounds, visibility membership
  and the current detail decision as separate data. A change to one
  must invalidate its dependents. Keep the original data owner and
  nearest-first admission order. Recheck after uploads and on scene
  mutation. Do not spread mandatory work across later frames to match
  the isolated timing.
  The [complete owner traces](RUNTIME_PROCESS_OWNERS.md#follow-the-same-cells-through-two-owners)
  place all 220 ground script intervals over 1 ms on cell removal or
  restoration. Each also spent over 1 ms in the native cover batches.
  Test [updates to affected groups](RUNTIME_PROCESS_OWNERS.md#test-membership-changes-before-another-selector)
  before adding a wider reserve. Keep the existing retired placements.
* **Build on the local light-list experiment.** The [frozen trial](../issues/runtime-performance/WALKING_LAB.md#restricting-local-shadow-submissions-by-light-range)
  retained 410 of 1,448 prop/light pairs. Live results were mixed. Reuse
  existing native placement records. Test moving lights, masks, door
  transforms, destructible geometry and retirement. Restore original
  casters immediately on invalidation until a complete list is valid.
* **Keep pass decisions separate.** A [native camera query](RUNTIME_PAGE_TRIALS.md#native-whole-page-check)
  matched all 442 saved page decisions. Retaining the mask saved 164
  draws and 0.212 ms at the frozen median. Recomputing each draw cost
  more than it saved. The apartment view had no eligible pages.
  Keep the original shadow casters. The [player position replay](RUNTIME_PAGE_TRIALS.md#would-the-result-last-long-enough)
  exhausted a shared 15 cm box every 1.08 draws on average during
  the saved sprint. The [actual camera replay](RUNTIME_CAMERA_REPLAY.md#draw-the-moving-view)
  kept 75% of the geometric opportunity with 16 fresh searches per
  draw. On average, it saved only 35 draws at the settlement and
  cost 184 µs per frame overall. Retain the query for diagnostics.
  Reopen if its output can also serve more expensive passes and the
  full change, including restoration, improves moving results.
* **Keep disqualified paths out of play.** Grouped props worsened
  [moving results](../issues/runtime-performance/WALKING_LAB.md#building-props-during-movement).
  Skipping depth changed pixels. Separate rendering has a
  [shutdown failure](../issues/runtime-performance/ENGINE_RENDER_THREAD_REPRO.md).
  The eight-worker test had more misses. Keep streamed terrain and building
  occlusion off everywhere in ordinary play. Prepare every distinct town
  title on restore. Six controls simultaneous display only.

The later work and acceptance checks below apply independently to each
experiment. Keep each useful variant runnable and reversible while another
cost is investigated.

## Rework and reintroduce systems in this order

Each stage starts with a vertical slice in the real world. Its first
consumer and failure test are the scope boundary. Keep an independent
switch and a reference path through the full comparison. All stages are open.

### A. Shared interest and collision readiness

After identifying expensive repeated work, extend the existing
[route caches](../addons/world_runtime/native/actor_navigator.cpp) and
[region paging](NATIVE_REGION_PAGING.md). Build a native list of changed
owners for four separate needs — visible world, swept physical motion,
interaction or edit target, and navigation. Union overlapping requests by
owner and revision. Keep priorities and required precision per consumer.
The overview camera must never pull in the entire physics world.

Start with repeated static support queries on a moving street. Cache only
an exact equivalent result or a proven positive resident subset. Include
profile, bounds, exclusions, transforms, coverage and local revisions.
Recheck dynamic contacts live. Compare each answer and total cost against
independent queries. [Large enclosing boxes](../issues/runtime-performance/WALKING_LAB.md#rejected-experiments)
cost more than the work they covered. Drop caching where lookup and
invalidation cost more than repeating the query.

The [ground support replay](RUNTIME_SUPPORT_REPLAY.md#separating-policy-from-geometry)
identified a separate source of repeated work. The breakable-body
policy changed on all 73 observed publications across two routes.
Keep geometry, policy and actual movement distinct. Prototype bounded
invalidation only for publishers that can prove the affected volume
on both sides of a change. The [bounded replay](RUNTIME_SUPPORT_REPLAY.md#what-if-the-door-owner-can-certify-its-bounds)
would have avoided 23.39% of physical planning rays in the settlement
and 11.67% in the apartments. No live savings are credited. Refresh
everything else. Require live coverage and repeat the motion guard
even after a planning hit.

The [live physics check](RUNTIME_LIVE_SUPPORT.md#streaming-exposes-an-ownership-gap)
found missing members in the exclusion list on 99 settlement and
334 apartment steps. All tested answers matched, but withholding
reuse across incomplete observations left only 5.86% and 8.40% of
current casts as candidates in these new walks. Record the old
identity and volume at native collision retirement. Never recover
them by polling a freed handle. Keep this work focused on route
service and correctness.

The [1×, 2× and 4× query replay](RUNTIME_FRAME_TRIALS.md#does-this-carry-over-to-movement)
rules out transparent grouping for the measured call stream. Only a
producer that can supply an independent nearby set should request a
batch. Keep sequential contacts and movement on their authoritative
path. Retry each negative group in order in the diagnostic and measure
the additional work. Do not trade changed answers for a smaller count.

The [independent query trial](RUNTIME_READINESS_PACKETS.md) found a
different opportunity. One native loop can read a live model transform
once and check each original box separately, including dispersed
requests. Both live observations saved about 51 µs per tick including
input collection. All 44,614 predicted boxes and answers matched the
ordinary host, including 12 unavailable results. This is worth keeping
as a local control. The saving is small next to the multi-ms overruns.
In four [cover traces](RUNTIME_COVER_ADMISSION.md#how-much-slow-work-belongs-to-terrain-scheduling),
242 of 327 slow single steps had no measured terrain scheduling.
In [two further sprints](RUNTIME_PROCESS_OWNERS.md#what-accounts-for-the-slow-steps),
the ground script, native cover and terrain account for 89% and 87%
of the extra process time on those steps. Separate terrain receipt and
staging from cell changes and measure the first draw that uses each result.
Keep the steady rendering work in parallel. Even free process callbacks
would leave both recorded timelines over budget.

Preserve the actor host's ordering, physical bounds and short-circuit
rules. Collect inputs once. Use individual calls after
any state change that could invalidate the remaining answers. Confirm
that safety rule against live edits before consuming a single result.

Preserve [retired natural cover reuse](FRAME_HEADROOM.md#retired-ground-cover-in-normal-play).
Retest a bounded nearby reserve before directional preparation, only for
owners with measured demand stalls. Derive lead distance from travel speed
and measured time from request to usable coverage. Test reverse travel,
zoom, teleport, fast driving, changed terrain, doors and removal. Require
zero false-ready answers, no new movement stops and unchanged picking.

### B. Local terrain and water edits

The [wide water probe](RUNTIME_WATER_PROBE.md) found an already bounded
first shallow response and a twofold gain for repeated fill profiles.
The packaged cut used a different solver. Count real receiver, contact
and column reuse before extending the proposed [resident basin capacity design](REAL_TIME_TERRAIN_AND_WATER_EDITING.md#implementation-decision).
Persist canonical densities
and water quantities. Cache derived connectivity, outlets and volume by
level per region. Update touched regions and affected connections instead
of rediscovering the whole lake for each brush. A breached sill or split
requires explicit conservation and new connectivity before commit.

Begin with a small shoreline dig and fill at two lake sizes. Compare a
dry control, wet edit, interrupted bucket, sealed pocket and 64 m cut
across owners. Check foreground and overview editing while moving. Keep
the [next-draw feedback and two-draw, 33.33 ms resident deadline](REAL_TIME_TERRAIN_AND_WATER_EDITING.md#what-counts-as-instant)
for visible terrain, picking, collision and water together. Verify the
entire footprint, 2 cm bank and 1 cm object tolerances, volume, undo where
supported and save/reload. An unfinished solve remains an explicit failure.

### C. Simulation independent of character art

**Measure the resident host and active bodies together.** On
[424 settlement ticks with all 16 residents](RUNTIME_ACTOR_DECISIONS.md#how-large-a-change-is-needed)
their median combined cost was 3.884 ms. The median time available
within a 3 ms step was only 1.901 ms. Keeping just the current
movement, animation, guard, planning and readiness costs inside
those two owners still left 379 ticks over budget.

Start at the existing native owner. Commit ordered decisions and
give the next consumer a typed record keyed by identity, generation
and tick. Build inspection reports on demand. The [first replay](RUNTIME_ACTOR_DECISIONS.md#replay-the-producer-boundary)
saved 62–67 µs per step at 16 with one reader. Full inspection was
mixed. Keep the experiment local. Test the [complete update](RUNTIME_ACTOR_DECISIONS.md#next-proof-on-the-full-owner)
under controlled and live service before applying any savings to
the plan. In the [current save](RUNTIME_ACTOR_DECISIONS.md#current-save-check)
the five operations still leave 1,194 of 1,196 settlement steps with
13 ticking residents above 3 ms. The [navigation measurements](RUNTIME_ACTOR_DECISIONS.md#work-inside-the-navigation-pass)
place 66–72% of planner time in ground support. The [exact request
comparison](RUNTIME_SUPPORT_REPLAY.md) found that removing even the
entire planning call would still leave 1,784 of 1,806 settlement
steps over 3 ms at fixed work. Target faster route completion and
measure response age under the live scheduler. Even meeting
the step budget leaves about 3.70 ms per draw to recover elsewhere
at 100 FPS in the settlement recording.

In the [new diagnostic walks](RUNTIME_LIVE_SUPPORT.md#consequences-for-the-frame-budget),
subtracting the entire outer planning call and both step timers
still left 629 settlement and 90 apartment frames over the 61 FPS
deadline. At 10 ms the counts were 1,666 and 1,526. Prioritize a
complete host and body update and a complete view update through
its first draw. Measure both before assigning a content allowance.

The [first split between simulation and presentation](RUNTIME_TICK_TRIALS.md#separating-the-body-from-its-representation)
matched the ordered contacts and sampled world transforms in all ten
full-body checks at 12, 24 and 48 bodies. Removing the presentation tree
entirely changed one contact normal at 48. Preserve body identity and
registration. Updating the whole hierarchy after each step also cost
0.52–0.63 ms on average at 48 and sometimes erased the gain.

The [native view batch](RUNTIME_VIEW_BATCH.md) preserved sampled
motion, contacts and all 36 scripted 1080p images. Two steps per draw
cut explicit transform writes from 17,079 to 8,557 at 48 bodies.
The native scan still raised both single-step peaks at 48. In one
saved route 1,590 of 1,955 late frames already had one step or none.
Keep the hierarchy in play and retain the adapter for comparison.

Next measure changes at the simulation owner. Have it supply changed
IDs, generation numbers and previous/current transforms directly,
without scanning the scene. Publish only the last completed pair
before drawing. Never coalesce damage, contact, wake
or removal events. Flush required pose dependencies before their gameplay
query. On buffer exhaustion or an invalid ID generation, restore synchronous
delivery for that owner and count it. Verify consecutive steps, idle
draws, teleports and removal/reuse in the same frame against the original.
Measure publication, interpolation and downstream server work together.

Use the [native entity store](../addons/world_runtime/native/entity_store.hpp)
and [navigation contract](NAVIGATION_STANDARD.md). Extend the existing
active, regional and dormant representations by relevance to **all**
players, physical contacts and ordered events. Make promotion and demotion
explicit transactions with a stable ID, last completed tick and revision.

* **Active** bodies integrate at every required step under a single owner.
  Batch independent static queries only where proven useful. At 16
  live residents the [compact native scan](RUNTIME_SPACING.md#replay-the-service-schedule)
  reduced median spacing time from 100–100.5 to 25 µs on two
  controlled schedules. Keep the [original loop](../addons/characters/runtime/zombie_world.gd)
  in play while host peaks and normal scheduling remain unresolved.
  Test the [grid](RUNTIME_SPACING.md#where-the-index-pays-for-itself)
  for larger dispersed groups. Keep roster order, blocked states,
  live collision and dense contacts. Preserve the planning time limit
  and measure service and result age across all groups together.
* **Regional** decisions can run on a staggered schedule with bounded
  response age. Aggregate elapsed time only after replay equivalence.
  **Dormant** records consume ordered wake events. Never classify an
  active encounter as dormant to pass a timing test. Verify patrols,
  movement, contact and persistence through promotion and reload.
* **Presentation** consumes stable identity, transform, locomotion state,
  time, appearance and ordered interaction events. Keep simulation free of
  mesh paths and bone names. Put asset-specific translation behind a
  replaceable adapter. Run existing visuals for parity. Rebaseline when
  new models arrive and measure their incremental cost separately.

Keep the [0/16/50/100 stress workloads](FRAME_HEADROOM.md#active-zombie-crowds)
and archived trials for evidence. The 50 and 100 runs used separate
groups. Passing them cannot qualify one authority. Keep six ordinary and
16 encounter residents as the defaults. Before scaling, address the
[16-agent awareness](../addons/world_runtime/native/zombie_awareness.cpp)
and 64-agent navigation bounds with one fair global service budget.
Do not multiply per-group allowances. Test normal interaction outcomes
and 60/120 Hz catch-up before changing population limits.

### D. Content, saves and connected play

Use the [extension design](RUNTIME_EXTENSION_DESIGN.md) to separate
declarative packs, trusted feature logic and native work. The
[packet selection experiment](RUNTIME_NETWORK_SELECTION.md) reduced
processing time in six synthetic workloads with identical output.
Sparse work remains inconclusive. Keep the experiment local. Measure
publication and dispatch, including send timing, before integrating
anything with the ordinary session.
Use the [scaling matrix](RUNTIME_EXTENSION_DESIGN.md#what-must-scale-independently)
to keep installed content, active work and viewers separate. The
[queue experiment](RUNTIME_NETWORK_CAPACITY.md) exposed different
limits on bytes, packets and burst credit. Preserve immediate motion
delivery while testing shared record families.

Compile definitions and expensive first-use resources at preparation
boundaries using [versioned native records](NATIVE_GENERATION.md). Reuse
by dependency hash. Validate cold, warm and invalidated cases. Prepare
equipment variants only where input replay and
[pipeline counters](https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html)
show first-use costs. Drive HUD, survey, audio and effects from changed
state or active playback. Keep instantaneous camera and input updates.
Inactive packages should add no frame callbacks or resident art.

For saves, first time each provider and preserve one consistent capture
revision across edits. Test interrupted write, reload, cancellation and
clean shutdown. Report startup, join, first use and active travel separately.
Reject transferring a hitch into an unbounded load, checkpoint or first move.

Share authoritative region work once per tick across overlapping players.
The current [creature receiver](../addons/addon_game_session/session_creatures.gd)
treats a packet of up to 16 records as the complete set and retires absent
replicas. Before expanding it, version snapshots with epoch, sequence,
part index and count. Bound bytes and assembly age. Install only complete
sets, retain the previous valid view on loss, and request resync on expiry.
Order reliable mutations independently. Compare local, host and guest
state through loss, reordering, reconnect and save. Repeat immediate and
delayed walks on [two computers](COOP_TWO_COMPUTER_VALIDATION.md).
A local guest cache previously [helped the host and hurt the guest](../issues/coop-item-input/README.md#guest-terrain-cache-trial).

## How content earns its budget

Start measuring the 1× reference now. Use hashed inputs and bounded
in-memory test workloads. Apply the same [provider rules](MODDING_PERFORMANCE_STANDARD.md)
to built-in content and addons. First change one dimension, then combine
the worst credible overlap. Keep the 1× world and visual settings intact.

| Scale independently at 1×, 2× and 4× | Hold fixed | Measure and reject |
|---|---|---|
| Total distant records, dormant entities and installed definitions | Same nearby owners, camera and actions | Reject recurring full-catalog scans, active-body growth or frame work proportional to inactive content |
| Local props, cover, lights and visible moving bodies | Same route, lighting policy, quality, interaction range and existing identities | Count expected, submitted, visible and interactable owners. Reject silent truncation, missing shadows or stale contacts. |
| Active decisions, movement queries, events and peer interest | Same simulation rate, command order and service deadlines | Check tick hashes, response age, authority traffic, fair service and overload behavior |
| Arrivals, edits and retirement together | Same canonical edit results and contact tests | Measure peak overlap, queue age, upload bytes, durable save cost and draw latency. Require drainage after the burst. |

Use the recorded 1× counts for each fixture. For example, start with a
known 64 eligible query results, then 128 and 256, and test 257 as an
explicit overflow control. The [earlier 4× test](FRAME_HEADROOM.md#rejected-trial-of-13-december-2026)
hit a 256-result limit. Count every required result or report incomplete
coverage. Never raise residency limits to make the test pass.

Proposed first capacity milestone — qualify **2×** in each dimension and
a combined dense street with travel, interactions, an edit, autosave and
an active guest inside 13.1148 ms. Use **4×** to locate the first limit
and record what prevents further growth. It needs the same proof before
claiming support. For each content change record incremental cost and
remaining room against 13.1148 ms on the complete workload. Do not sum
independent percentiles. If baseline already exceeds the ceiling, report
the deficit and keep the added content experimental.

## Preserve presentation and play

Give each owner a reference path and compare the same world revision,
camera, input and simulation steps. Keep witnesses from both the
player's view and the authoritative owner.

| What the player depends on | Evidence before adopting a replacement |
|---|---|
| Recognizing and tracking the world | Match content, materials, projected size, detail transitions, signs, lighting and shadows. Review movement, zoom, first appearance, occluded edges, rapid turns and returns. Keep render scale, view distance and quality fixed. |
| Acting on what is visible | Compare the first frame an action is available, target ID, hit, collision, navigation, feedback, authoritative result and elapsed input time. Repeat on a streaming boundary during load, edit, retirement and reload. |
| Playing together | Match allowed visibility, packet semantics, valid state age, authoritative tick and observable event order for host and guests. Verify joins, loss, catches after a stall, reconnects and missing optional content. |
| Returning to the world | Compare stable identities, ownership, quantities, removals, revisions and restored appearance after save and recovery. No visible stand-in may acquire its own authority or resurrect a removed object. |

First compare two unchanged paths. Use same-frame views and exact
buffers for deterministic work. Inspect real-time transitions as well.
If controls disagree, retain the failure, identify the varying input
and re-run with that input synchronized. Require separate ordinary
play evidence for timing, interaction and motion. Never turn a control
failure into an arbitrary pixel tolerance. Readback tests cannot
establish throughput. The [ground-cover test](RUNTIME_COVER_FIDELITY.md)
shows why the fade clock and the frame of first publication both matter.

At 2× and 4×, increase the content being tested while preserving the
same representation rules. If the machine cannot keep up, report the
first failing load. Do not recover reserve by silently dropping work,
making authoritative state stale or moving latency past the test window.

## Execution and acceptance

Use the main checkout and the existing [walking lab](../issues/runtime-performance/WALKING_LAB.md#acceptance-contract).
Run from `TerraForest`. The first two commands are the required routes.
The third is a separate diagnostic. Coordinate exclusive captures and builds,
use [storage admission and receipt-owned retention](DEVELOPMENT_RETENTION.md),
and reuse the existing read-only fixture. Recheck its hash and start pose.

```powershell
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --sample-clocks
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --seconds 30 --pacing uncapped --sprint-jump --sample-clocks
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --turn-sweeps --render-gpu-stages --quiet-render-profile
```

Check a ready or cold receipt without changing its original analysis.
This example uses the new [apartment sprint](RUNTIME_FRAME_EVIDENCE.md#uncapped-sprints).

```powershell
py -3 -B tools/analyze_walking_performance.py --targets reports/checks/20261214T145422933420Z
```

Read `throughput_100fps_pass` for the whole-route average,
`stable_61fps_pass` for zero misses and `reserve_pass` for the 20% reserve.
`design_10ms_pass` is the strongest 1× target. The read-only command exits
0 for that all-frame target, 2 for a valid uncapped miss and 1 for
ineligible evidence. Only valid, unprofiled uncapped runs are eligible.
Check `route_61fps_pass` and the actual intervals separately for cap61.
The existing launcher's capacity status still uses the reserve test.
The [admission replay](RUNTIME_FRAME_EVIDENCE.md#replaying-optional-work-decisions)
is an offline sensitivity check and earns no performance credit.

For local follow-up only, the saved sprint can separately use
`--canopy-path reuse`, `--light-clip` or `--live-lights ABBA` as described
in the [retained experiments](../issues/runtime-performance/WALKING_LAB.md#restricting-local-shadow-submissions-by-light-range).
Confirm switch availability against the local trial. None is a baseline.

1. **Freeze the comparison.** Record source and binary hashes, save,
   camera, quality, actual 1920 × 1080 at 1×, driver, renderer, adapter,
   power, temperatures, clock ranges, background load and cache state.
   Start with the [i5-12450H, RTX 4050 Laptop and 16 GiB](HARDWARE_BASELINE.md).
   Establish repeatability with two controls first. A clock spread beyond
   the lab's 10% limit makes a benefit comparison inconclusive. Keep
   low-clock results as a separate stress cohort.
2. **Measure the change.** [Compare system cost](FRAME_HEADROOM.md#comparing-system-cost)
   on deterministic inputs. Run targeted parity, stale-result, long atomic
   step, pressure, cancellation and teardown tests. Then run three alternating
   full-quality pairs **per route** in A/B, B/A, A/B order. Use at least
   five valid pairs per short provider scenario where the modding standard
   applies. Compare each pair and variability. Report the median, p95,
   p99, worst interval and largest rolling mean over 60 frames in ms,
   counts beyond 10, 13.1148, 16.3934 and 16.6667 ms, consecutive misses,
   missing samples, simulation rate, queues and peak memory. Include every
   measured frame. Diagnostics and frozen windows cannot qualify performance.
3. **Prove the world.** Check actual owner IDs, moving images, lighting,
   silhouettes, contacts, picking, action results, edit latency and save
   identity. Keep streamed occlusion off with zero terrain and building
   occluder publications. Run `town_signs` including the seventh title.
   Repeat fields, forest, settlement, interior, cave, shore, zoom, driving,
   building, mining, combat, joining and sustained travel. Require settled
   queues and memory under [existing limits](RESOURCE_BUDGETS.md) of
   6 GiB private RAM, 4 GiB dedicated GPU, 3 GiB terrain cache and 5 GB
   shipped content. Investigate the 4 GiB private RAM warning already seen.
4. **Separate presentation.** The [frozen apartment control](RUNTIME_FRAME_EVIDENCE.md#can-a-61-fps-cap-deliver-stable-intervals)
   missed 93 of 192 engine deadlines at the 61 cap even though every
   uncapped interval fit 10 ms. Measure requested sleep, actual wake-up,
   work completion and presentation on a common timeline. Use a display
   above 61 Hz for a separate experiment that leaves time between the
   intended frame finish and the deadline. Check power and input latency
   alongside cadence. Keep the 61 deadline unchanged.
   Repeat with `--pacing cap61` and
   `--pacing gameplay` separately. Preserve the normal 60 FPS VSync setting.
   Measure presented intervals and consecutive missed refreshes on the
   interactive desktop, separately from post-draw cadence. Require zero
   game-attributable missed refreshes. Record refresh and VRR. A 60 Hz
   display cannot demonstrate 61 distinct presentations per second.
   Repeat on additional hardware and obtain human motion and visual review.
5. **Promote or retain.** A repeatable improvement without regressions may
   advance independently. Mixed, incomplete or adverse results block normal
   enablement, commits and submission, including opt-in code and native
   binaries. Preserve useful local work disabled, with its exact command,
   baseline, gains, failures and next discriminating test under the
   [trial workflow](FRAME_HEADROOM.md#preserving-incremental-progress).
   Keep the full goal open until every applicable absolute gate passes.

## Implementation boundaries

**Keep storage work outside the frame.** The [storage audit](RUNTIME_STORAGE.md)
found the largest recent archive contribution in isolated co-op
renderer caches. Use an existing trace or headless owner check when
it answers the question. Keep the rendered controls for presentation,
integration and timing. Review free space, loose reports and the
archive separately. No background scan of the save or evidence tree.

Use original **0BSD** code for new runtime, tests, shaders and tools.
Use **CC0-1.0** for original documents, authored text, art and other
assets and data with provenance.
Retain existing license notices and the scoped
[inventory](LICENSE_INVENTORY.md). No engine fork, new dependency,
middleware, copied implementation or asset import is needed for these
experiments. Apply [intake review](../CONTRIBUTING.md) to replacement art
and any future library. External profiling tools remain development tools.

The design also draws on [Guerrilla's streaming overview](https://www.guerrilla-games.com/read/Streaming-the-World-of-Horizon-Zero-Dawn)
for considering preparation, memory and scheduling together and
[fixed-step headroom](https://gafferongames.com/post/fix_your_timestep/)
for testing catch-up. Godot documents [physics step limits and VSync precedence](https://docs.godotengine.org/en/4.7/classes/class_engine.html).
The numerical allocations above are project proposals. Original CC0-1.0
analysis was AI-assisted from the maintainer's 100 FPS, 61 FPS and model-replacement
brief, TerraForest source, local measurements and the linked references.
