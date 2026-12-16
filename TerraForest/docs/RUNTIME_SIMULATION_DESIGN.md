<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Design for the complete 3 ms simulation step

16 December 2026 · [Milestones](RUNTIME_MILESTONES.md#m2-simulation) · [Decision record](RUNTIME_DECISIONS.md) · [Reproduce](#reproduce)

## Decision

**Keep the last attempt in reserve.** Choose one ordered simulation
with a native resident update, separate lifetimes for gameplay and
presentation, prepared collision shapes and explicit accounting through
the physics servers. Keep Godot and Jolt, the current integrators and
all service obligations. The saved measurements **reject a narrower
change and do not establish that the full design can reach 3 ms**.

* On the [survey](#which-costs-must-change), making the host, bodies
  and model callbacks instantaneous still leaves five settlement steps
  and three apartment steps over budget, even with free boundary probes.
* In the [fixed tests](#repeatable-cost-and-variable-stalls), 81 of
  1,701 closely matched positions miss in both direct runs. Even free
  corpse service leaves 56 repeat misses.
* In the [budget test](#how-much-would-have-to-change), assuming eight
  times faster actor work, seven times faster scene and server work
  and twice as fast separately measured other callbacks **still misses
  five steps** in the four lighter traces. Those factors describe a
  hypothetical cost allocation. No implementation has earned them.
* The engine interval can exceed the deadline by itself. The saved
  data leave both its cause on the original tick and a safe upper bound
  unresolved. Start any separately authorized investigation there.

This closes the design review. **M2 stays at 1/2, M3–M5 stay blocked,
zero routes qualify.** No prototype, new observation, power change,
comparison or performance credit. The [return conditions](#what-would-justify-the-last-attempt)
still apply. Passing this simulation target would leave 7 ms of the
[10 ms current-content frame limit](RUNTIME_MILESTONES.md#what-counts-as-headroom)
for all other work on a frame with one full-budget step. Two such
steps leave 4 ms. Neither amount is a demonstrated content reserve.

| Blocking case | What must change together | Remaining evidence |
| --- | --- | --- |
| [Settlement 1990](#prepare-the-actual-saved-collision-shapes) | Pose-specific shape installation, constraints, activation and first contacts | Measured savings across publication and following steps |
| [Settlement 2360](#physics-server-and-handoff) | Engine execution, worker completion and handoff | Explain a server interval that exceeds 3 ms by itself and show a bound |
| [Apartments 3010](#admission-transfer-and-destruction) | Cancellation, replacement, transforms and final destruction | Trace actual ownership through completion even at a level roster |

[Conditional costs on all three steps](#return-to-the-three-original-overruns)
and the [five lighter-trace failures](#one-conditional-budget-and-its-failure-points)
give the numerical checks for this design.

**Later diagnostic.** The [physics timing study](RUNTIME_SERVER_BOUNDS.md)
separates time through engine physics end from the remaining handoff
on new headless steps. It rules out transferring per-position upper
limits between runs. The three historical overruns and all original
return conditions remain open.

## One timeline and one writer

Use the [world context](../addons/tf_runtime/engine/world_context.gd)
for time and the existing stores for persistent identity. Keep the
[world callback](../demo/world.gd), its early returns and all consumers
in engine order. Share one packed work list per world and step. Give the
host a native entry point and each due body an ordered continuation at
its existing callback. Batch a contiguous run only when no intervening
reader, signal or state transition can observe the difference.

| Point of execution | Work and publication boundary |
| --- | --- |
| First physics signal | Start the wall clock. Open a sequence for this physics tick, including each catch-up tick. Preserve the separate draw serial, 60 Hz simulation, 30 Hz authority and existing 120 Hz vehicle demand. |
| World callback | Advance package clocks and run current pickup and player-life work. In the zombie host service stored bodies first, then scan residents in reverse for transfer, readiness and retirement. Run awareness, navigation, steering, interest, spacing and population in existing order. |
| Other owners | Preserve the separate actor update, player integration, model group callbacks, doors, combat and scheduled body turns. Keep their actual priority and tree order. Never move a body ahead of the player or a mutation it currently reads. |
| Each body turn | Validate identity and eligibility. Advance ragdolls, handle early branches, advance animation and events, consume intent and run the live guard at use. Integrate exactly once when due. Publish velocity, contacts, pose, damage and events before the next reader. |
| After callbacks | Drain due deferred calls, timers, transforms, deletion and navigation in engine order. Include all synchronization, 3D and 2D steps and handoff through the next physics or process signal. The enclosing elapsed interval decides the result. |

### State and interruption

Extend the [existing native owners](RUNTIME_DECISIONS.md#state-and-execution).
Use a dense array for the ordered roster and a lookup by world epoch,
stable ID, local slot and generation. Store tick, phase, sequence,
last applied event, eligibility, service cursor, target generation,
predecessor revision and pending effects. Keep previous transforms for
interpolation. Never save a slot, node instance ID or physics RID as an
entity identity. Keep previous inspection reports valid across ticks.

Capture immutable inputs only until the first possible writer. Re-read
current targets, transforms, contacts and exclusions at the original use
point. Before a synchronous call that can re-enter, record that the call
has begun. Deliver its effects once in order, then revalidate the
generation and resume after the last completed effect. A removal ends
that binding. A wake or admission uses the same first eligible callback
as the reference. Never replay a movement, wake, audio event or attack.
A partial operation with ambiguous completion is a parity failure.

Reserve work space before writes. For stale input, overflow, unknown
coverage or missing support, take the existing exact path before the
first side effect or resume it at a known unconsumed boundary. If the
phase cannot be resumed, keep that whole phase on the original path.
Charge the attempted work, invalidation, recovery and disposal. A miss
finishes the required work and fails the comparison. Time pressure
cannot skip a callback or extend a deadline.

### Ordered actors and motion

| Owner | Change | Work that must survive |
| --- | --- | --- |
| [Host](../addons/characters/runtime/zombie_world.gd) and [population](../addons/characters/runtime/zombie_population.gd) | Bind channels once. Use packed state, an ordered active list, typed perception results and preallocated neighbor scratch. Publish inspection dictionaries only on demand. | Exact coverage of the next swept bounds and sleeper reach, all recipients, timers, alarms, groans, pair order, two sight probes, readiness, persistence and admission checks. |
| [Navigator](../addons/world_runtime/native/actor_navigator.cpp) and [route core](../addons/world_runtime/native/actor_route.hpp) | Keep the cursor and typed results in the navigator. Reuse prepared query objects and immutable filter descriptions. Eliminate repeat conversion at the script boundary. | Same goal, capabilities, exclusion order, route units, answers, blocked and unavailable states, application tick and search progress. Keep the 12/48 external limits and 750 µs cooperative deadline. A final query can exceed it. |
| [Controller](../addons/characters/runtime/zombie.gd) | Keep action transitions and pose inputs in typed records. Share immutable per-rig clip indices and sampling plans. Skip a redundant pose write only with a proof that its value, dirty notifications and readers are unchanged. | Exact blend, clip clock, events, hit transforms, root motion, suspended states, stagger, ladder, jump, crawl, attack, sleeper, ragdoll and drag speed from actual travel. Preserve every early return. |
| [Movement](../addons/player_runtime/native/movement.cpp) | Keep one live integrator. Bind the motor directly and reuse per-body scratch. Share only identical immutable setup between guard and motor. | Guard a proposed edge using the route policy. The motor still tests actual capsule travel, riser, headroom, landing, moving or resting ragdolls, snap and slide. A guard result cannot substitute for a physical contact or a motor sweep. |

Keep the [navigation standard](NAVIGATION_STANDARD.md#runtime-limits-and-failure-states)
and [live support fallback](RUNTIME_LIVE_SUPPORT.md#implementation-order).
Tag old and new bounds before freeing a collider. A move, edit, hinge
pose, water change, retirement, replacement or gap in publisher history
invalidates affected proofs before a dependent read. A raw handle or
a repeated position cannot certify a cached query. Keep existing
proven reuse only. The guard, route core and motor already contain
native code. A language change alone earns no reduction in query cost.

The separate [16-resident encounter](RUNTIME_SIMULATION_STEP.md#fixed-encounter)
had 27 matching positions over 3 ms in host plus dispatch, 19 with
zero route units and six over in dispatch alone across both controls
([per-tick check](RUNTIME_SIMULATION_ATTRIBUTION.md)). It omits the
rest of the world and engine. The [spacing](RUNTIME_SPACING.md) and
[report publication](RUNTIME_ACTOR_DECISIONS.md) trials remain local
and disabled. Preserve their commands and gains without adding them
to this budget.

### Admission, transfer and destruction

1. **Reserve before construction.** Assign the generation at request
   time, before a node exists. Keep separate pending records for
   population and [corpse restore](../addons/player_runtime/corpse_loot.gd).
   Account for allocation, partial construction, rejection and retirement
   even when the visible count never changes. Validate the same distance,
   covered volume, occupancy, support, visibility, sleep, vitals and
   world revisions when each decision is due.
2. **Publish once.** Keep pending work hidden and unavailable. Preserve
   each owner's one cooperative preparation slice per process frame and
   its checks on every eligible physics tick, including cancellation
   before a spent slice. Keep the existing 750 µs limits. An individual
   install or activation can exceed a yield threshold.
   Keep the original poll cadence, load gate and first visible, loot,
   contact and behavior ticks. Maintain the same logical order in
   headless mode. Compare the actual service and readiness ticks under
   natural timing. A faster slice that changes them fails parity.
3. **Transfer or retire.** Synchronize the persistent record first.
   Remove awareness, navigation, target, obstacle and pending request
   references in the original order. Death transferring to loot keeps
   the same physical owner. A canceled partial admission has no active
   resident to remove. Record a terminal reason for both. Invalidate
   old callbacks, signals and peer references. Preserve the reference
   last eligible physics contact and the actual deletion phase.
4. **Separate presentation.** Allow at most two compatible inactive
   presentation rigs inside existing memory limits. The earlier
   [two-spare calculation](RUNTIME_SIMULATION_ATTRIBUTION.md#resident-lifetime)
   only counts opportunities. Keep live bodies, shapes, joints and
   controller identities out of the spare set. The [48-body contact
   difference](RUNTIME_TICK_TRIALS.md#separating-the-body-from-its-representation)
   at tick 318 makes creation order a parity risk. Verify even pure
   presentation reuse against the contact trace.
5. **Account through disposal.** Inventory the 78 enumerated nodes of
   a full test victim, internal children, animation, attachments,
   material overrides, signals, sound, script state, interpolation and
   resources. Disconnect all listeners. Clear pose and blend history.
   A spare has no ticking, physics, queries, rendering, sound, network
   or save participation. Any unknown reference, incompatible revision
   or unproven reset takes the ordinary release path. Charge reset,
   eviction, queued destruction and final releases where they run.
   No backlog may leak to idle processing, the next draw or unload.

### Prepare the actual saved collision shapes

Keep the existing omission of disposable rest-pose shapes and joints.
The [six saved records](RUNTIME_SIMULATION_FIXED_COSTS.md#where-the-restore-time-went)
took 33.126 and 40.029 ms in shape installation alone across the
ordinary direct runs. Hands account for 14.301 and 16.708 ms inside
those totals. Joint restoration consumed 3.099 and 4.107 ms inside
activation. No deferred hull job ran. Moving the existing worker job
cannot remove this work.

**Design a restore-time cache of final immutable shape resources.**
Key each entry by world and record revisions, rig and mesh content,
pose bytes, missing parts, exact basis and scale, offsets, ordered
vertex groups, margins and backend parameters. Use the same evaluated
skin, source indices, point order and cleanup as the
[existing construction](../addons/characters/runtime/zombie.gd). Include
individual finger segments and the current 0.002 hand and 0.003
non-hand margins. A fresh death, detached part or changed save that
cannot supply the exact key stays on the existing path.

* During ordinary loading, select only already known nearby records
  under the same interests. Prepare point arrays privately from copied
  immutable input. Create and finalize the actual engine resources on
  their owning thread. Never capture live nodes for a worker or join
  speculative work on a required turn.
* For the pinned Jolt backend, test warming **the same shape resource**
  in one temporary, inactive, body-free physics space. At a permitted
  synchronization point, use a valid transform, empty collision mask
  and positive result capacity. [Jolt's query](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_physics_direct_space_state_3d.cpp#L504-L531)
  flushes pending objects and requests the built shape before filtering.
  Never issue a warm-up query against the live space. An empty result
  alone cannot establish successful construction. Require valid geometry,
  no engine errors, identical published shape hashes and measured build
  and reuse evidence. [The cached shape](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/shapes/jolt_shape_3d.cpp#L88-L105)
  can be invalidated. Keep its exact resource alive and immutable.
  [Shape instances](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/shapes/jolt_shape_instance_3d.cpp#L73-L88)
  consult that resource. This is a feasibility hypothesis for this
  engine build.
* [Space creation and access](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/jolt_physics_server_3d.cpp#L171-L220)
  impose their own timing and ordering constraints. The temporary
  [space allocates a physics system](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_space_3d.cpp#L101-L111).
  Charge its creation, cold and warm work, high-water memory, teardown
  and any changes to later allocation order. Release it before play.
  If that cannot fit or changes registration or contacts, reject this
  mechanism. No second simulated world or new save is required.
* At the original service point validate the pose, shape hash and
  eligibility before consuming a prepared entry. Preserve final
  attachment, RID-to-owner identity, exclusions and group order.
  [CollisionShape3D](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/3d/physics/collision_shape_3d.cpp#L173-L208)
  updates the shape owner. [Jolt's change handler](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/objects/jolt_shaped_object_3d.cpp#L154-L156)
  can [rebuild an in-space body](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/objects/jolt_shaped_object_3d.cpp#L276-L313).
  An off-space body still [builds on entry](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/objects/jolt_body_3d.cpp#L80-L88).
  Keep compound assembly, tree attachment and broad-phase effects in
  the live budget.
* Precompute joint descriptors. Start the simulator, restore the exact
  node and server transforms, layers and masks, then bind constraints
  in bone order. Restore velocity, impulse, tracking, freeze state
  and loot visibility as today. Charge first contacts and wake work
  to the real later steps too. Keep ongoing readiness, capture,
  distance and open-loot exceptions intact.

### Capacity and invalidation

These are proposed ceilings for sizing the design. Keep all existing
stricter admission, memory and service limits.

| Owner | Bound and overflow behavior |
| --- | --- |
| Actors | Six ordinary or at most sixteen encounter residents, 240 ordered neighbor pairs, one pending population admission and one pending corpse restore. Preserve the existing active-corpse limit of 12 and current transfer, selection and excess-retirement order. A spare never increases these limits. |
| Prepared saved poses | Size the first cache to the observed six records, 81 retained bones, 246 shapes and 32,788 points in aggregate. Packed float3 input alone is 393,456 bytes. Reserve that cap across in-flight, ready and retiring arrays, including copies. One producer at a time. Stop issuing before exceeding any limit. |
| Speculation | Close the producer at the end of restore. Cancel immediately on any invalidation. An unused ready entry expires at first selection, revision change or end of the initial nearby-record scan, whichever comes first. Transfer ownership or release at that boundary. No runtime refill queue. Count discard and final references. |
| Memory | Reserve full bytes for current, replacing and retiring data, scratch, engine allocations, workers and spares before admission. The point count does not bound Jolt or node memory. Until headroom for those allocations is demonstrated, permit zero speculative engine resources and zero spares in gameplay. |
| Ordered effects | One writer per generation. Synchronous events stay synchronous. Use bounded per-owner scratch, including cancellation and reset. No new deferred gameplay queue. If an event or transition cannot fit, use the direct path before mutation and invalidate any dependent cache. Track peak depth, oldest age, cancellations and final drains, including shutdown. |

The ordered path needs no new worker for correctness. Any private
preparation must be independently cancelable. Charge all memory until
the final reference is released, even after cancellation. Invalidated
work must never acquire a new slot by pointer equality.

### Other callbacks, models and scene completion

Use a typed step context for world readiness, recipients and the
current interaction selection. Keep the existing pickup, actor, player,
door and combat owners. Remove duplicate conversion and redundant
report construction at their boundaries. Only share a pick or readiness
result with identical inputs and a complete revision history through
the consuming instruction. A door move, attack, pickup, edit or actor
motion between reads requires a fresh answer. Leave uncovered callback
time charged. The measurements supply no proof of a twofold reduction
here, especially in player movement and combat.

The [static model owner](../addons/structures/native/static_collision.cpp)
already shares geometry by basis. Prepare immutable part bounds and
transformed corners for exact content and basis revisions before
the first request. Reuse bounded selection scratch. At the existing
callback, re-evaluate interest, distance and ID tie order, retirement
locks, limits, removals and nearest-first admission. Publish attachment,
readiness and old/new bounds together. A stale transform, hinge, edit
or missing event takes the existing exact path. Preserve the
[rendering contract](WORLD_RENDERING_CONTRACT.md#preventing-frame-time-regressions),
all distinct town names at restore, the separate live label limit,
full draw distance and disabled streamed occlusion.

For every changed binding record the producer, last consumer, dirty
transforms, deferred sequence, timer, deletion enqueue and final
destructor. Give canceled pending records the same accounting as active
departures. Prevent redundant transform writes only when all readers
and notifications are equivalent. Keep FIFO disposal in the original
phase. Account for editor and gameplay owners sharing the same queues
without reassigning their cost. The [scene loop](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/main/scene_tree.cpp#L596-L624)
includes more than deletion. A marker after the timer cannot uniquely
identify the event at apartment tick 3010.

### Physics server and handoff

Keep the current scheduler, worker count, priorities, affinities,
solver, sleeping, collision masks, substeps and engine version.
[Godot's Jolt update](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_space_3d.cpp#L171-L185)
uses a [job system backed by the shared worker pool](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.cpp#L66-L104).
The [main loop](https://github.com/godotengine/godot/blob/4.7.2-stable/main/main.cpp#L4649-L4691)
also processes work outside that update.

**Project action.** Remove speculative hull submissions from active
play on validated restore hits. Avoid duplicate geometry publication,
unnecessary wakes and repeated transform writes only with parity.
Issue no new speculative main-thread wait. Preserve mandatory streaming
and navigation work at its deadlines. These interventions can reduce
demand. They do not explain a long handoff with no saved bodies.

**Required evidence.** Use a common monotonic clock, process, thread,
tick, job and dependency identifiers. Record 3D begin and end, 2D
begin and end, next signal, enqueue, runnable, worker start and finish,
wait begin and return, and preemption intervals on the critical path.
Join the following profiler flush to its actual originating step across
draws. Distinguish job queue delay, on-CPU work, dependency waits,
off-CPU time and unexplained wall time. Account for overlap by interval
union along dependencies. Never add parallel job durations to the
enclosing wall clock or equate thread cycles with elapsed time.

A project callback can bracket the step. The present retail engine
observations cannot supply every internal boundary. Require a supported
trace with the matching runtime and scheduling semantics or leave
that part **unbounded**. No assumed worker saving, hidden wait moved
to drawing, new engine fork or machine-wide tuning. If a repeatable
overrun lies in indispensable engine execution or scheduling outside
project control, this design stops at that finding.

## Feasibility from retained measurements

The [reader](../tools/analyze_simulation_design.py) verifies the saved
inputs and replays the arithmetic on **10,831 walking steps** and
**8,112 headless fixture steps**. Use each complete measured interval
once. Keep the two [M1 traces](RUNTIME_MILESTONES.md#starting-measurements),
two [round-one walks](RUNTIME_SIMULATION_STEP.md#walking-controls),
two [attribution surveys](RUNTIME_SIMULATION_ATTRIBUTION.md) and four
[fixture controls](RUNTIME_SIMULATION_FIXED_COSTS.md#measured-work)
separate. They differ in instrumentation, workload, sources or clocks.
No matching gameplay schedules or performance comparisons are inferred.
Every time below is in microseconds. A step at 3,000 passes the
arithmetic test. Even 3,000.1 fails.

### Accounting

For each walk **step = A + T + O + X**. The project work under
study is A, the tail is T, remaining callbacks are O and explicit
opening and closing probes are X. Diagnostic cases with free X
remove only those two markers. All real steps include them.
Markers, switches and waits inside other spans stay there.

| Symbol | Non-overlapping elapsed time on the survey |
| --- | --- |
| H | Host less route planning and resident corpse service. Includes readiness, awareness, steering, population and other host work. |
| B | Total recorded resident bodies less the guard, measured movement and animation intervals. Includes the rest of intent, ragdolls, early branches and unmarked time. |
| L | Host call to the route planner, including service and reporting. |
| G | Live motion guard, already inside intent. |
| D | Timed normal movement interval. Early movement branches can remain in B. |
| N | Animation interval, including setup inside that marker. |
| R | Resident corpse service inside the host, including existing bodies. |
| M | Measured static model collision callbacks. |
| S | Deferred queue, physics timer and remaining scene work through the server marker. |
| P | Server marker through the next physics or process signal. This includes synchronization and handoff. |

On the survey, A = H + B + L + G + D + N + R + M and T = S + P.
O includes the separate actor update, player, world balance, doors,
combat and uncovered callbacks. Check the
[per-body deltas](../tests/walking_performance.gd) on each catch-up
tick. Body totals cover the residents reported by the harness. A
callback no longer represented there stays in the remainder. On the
earlier walks A is host plus recorded bodies and T is the complete
unsplit tail. Model work stays in O because the older observers
could not identify it. Only actors and player have additional
owner markers in M1.

For the fixtures A is service, lifecycle request, host and remaining
callbacks. T is deferred work through handoff, including actual
deletion. There is no separate O or X. Instrumentation within A and T
remains in those intervals, including when a hypothetical divisor is
applied. There is no clean measurement of its removable fraction.
Preserve the 10 MHz counter resolution. The headless fixture uses
simple supports and separate setup. It cannot certify a gameplay step.

<!-- design:focus -->
| Survey | Tick | Frame | H / B / L / G / D / N / R | M | S | P | O | X | Step |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Settlement | 1990 | single | 980 / 271 / 35 / 0 / 399 / 199 / 3129 | 19 | 363 | 2646 | 529 | 998 | 9568 |
| Settlement | 2360 | single | 877 / 913 / 800 / 498 / 596 / 500 / 286 | 21 | 445 | 3014 | 603 | 1314 | 9867 |
| Settlement | 2170 | multi | 1414 / 913 / 889 / 546 / 701 / 573 / 163 | 34 | 3847 | 382 | 912 | 1464 | 11838 |
| Settlement | 2844 | single | 727 / 3512 / 806 / 1163 / 1930 / 660 / 251 | 26 | 422 | 211 | 1256 | 932 | 11896 |
| Apartments | 3010 | single | 712 / 588 / 35 / 351 / 408 / 376 / 11 | 23 | 2364 | 169 | 474 | 904 | 6415 |
| Apartments | 2530 | single | 1033 / 572 / 32 / 333 / 344 / 385 / 12 | 26 | 3169 | 174 | 667 | 905 | 7652 |
| Apartments | 2549 | multi | 2519 / 1063 / 56 / 828 / 639 / 664 / 17 | 74 | 772 | 286 | 1151 | 1679 | 9748 |
| Apartments | 2327 | single | 1100 / 133 / 42 / 0 / 532 / 332 / 10 | 1506 | 551 | 296 | 753 | 1569 | 6824 |
<!-- /design -->

“Multi” identifies a frame with more than one physics step. The
table includes each selected tick's own costs. At settlement 2844,
B includes 1,032 of intent outside the guard, 183 of ragdoll work
and 2,297 without a narrower label. The entire 3,512 cannot be
credited to script dispatch.

### Which costs must change

For each of 1,024 subsets, set selected survey intervals and X to
zero. Hold every untouched interval on its own step. A subset clears
this optimistic test only if **every** step on **both** routes fits.
Also repeat with all O free. This is a necessary scope test with
independent costs held fixed. It cannot predict how changing a
producer affects a dependent interval.

<!-- design:search -->
| Other callbacks | Subsets | Minimum size | Every smallest set made free |
| --- | --- | --- | --- |
| Charged | 1024 | 8 | HBLGDRSP, HBLDNRSP, HBGDNRSP |
| Free | 1024 | 7 | HBLGRSP, HBLDRSP, HBGDRSP, HBGNRSP, HBDNRSP |
<!-- /design -->

With O held, all three smallest sets include the remaining host,
remaining bodies, movement, corpse service, scene and server intervals.
They also include any two of planning, guard and animation. The
following single steps prove why. Leave only the named costs plus O.
Each of the first six alone exceeds the allowance. Each pair of the
other three also exceeds it. Model publication alone fits, but on
apartment 2327 it leaves only 741 for everything else.

<!-- design:witnesses -->
| Held | Route | Tick | Other | Held cost | Sum | Margin |
| --- | --- | --- | --- | --- | --- | --- |
| H | Apartments | 2555 | 921 | 3050 | 3971 | -971 |
| B | Settlement | 2844 | 1256 | 3512 | 4768 | -1768 |
| D | Settlement | 2844 | 1256 | 1930 | 3186 | -186 |
| R | Settlement | 1990 | 529 | 3129 | 3658 | -658 |
| S | Settlement | 2170 | 912 | 3847 | 4759 | -1759 |
| P | Settlement | 2360 | 603 | 3014 | 3617 | -617 |
| LG | Settlement | 2844 | 1256 | 1969 | 3225 | -225 |
| GN | Settlement | 2844 | 1256 | 1823 | 3079 | -79 |
| LN | Settlement | 2781 | 696 | 2388 | 3084 | -84 |
| M | Apartments | 2327 | 753 | 1506 | 2259 | 741 |
<!-- /design -->

<!-- design:misses -->
| Made free | Settlement misses | Apartment misses |
| --- | --- | --- |
| HBRM | 1658 | 595 |
| HBRMSP | 425 | 77 |
| HBRMSPL | 39 | 22 |
| HBRMSPLG | 2 | 0 |
| HBRMSPLGN | 1 | 0 |
| HBLGDNRM | 5 | 3 |
| HBLGDNRMS | 2 | 0 |
| HBLGDNRMP | 2 | 1 |
| HBLGDNRMSP | 0 | 0 |
<!-- /design -->

Even making all host, remaining-body, model, scene and server time
free, including planning, leaves **39 and 22** misses from guard,
normal movement, animation and O. Making those three body phases and
all other project work free instead leaves **five and three** misses
from the engine tail and O. This rules out a solution confined to
presentation reuse, one native loop or the three original outliers.

### Repeatable cost and variable stalls

Compare D1 and D2 on matching block outcomes, work counters and
lifecycle state at the same offset. Keep the faster **complete** step
at each position solely to test whether both miss. Never take the
faster member separately for each phase. Exclude the 300 ordinary
restore ticks in each run from this pairing because their physical
state timelines differ. They remain in every full-run calculation.

<!-- design:repeated -->
| Block | Pairs | Both miss | Same action | Strict pairs | Strict misses | Free service | Worst offset | Faster step |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| empty | 64 | 0 | 0 | 64 | 0 | 0 | 0 tick | 58.4 |
| fixed | 576 | 63 | 62 | 549 | 52 | 28 | 319 fit | 4511.4 |
| settle | 128 | 1 | 1 | 128 | 1 | 1 | 0 tick | 3083.5 |
| loaded | 288 | 13 | 13 | 288 | 13 | 12 | 277 tick | 3862.6 |
| bare | 288 | 6 | 6 | 288 | 6 | 6 | 32 tick | 3276.6 |
| cleanup | 384 | 9 | 9 | 384 | 9 | 9 | 374 tick | 3521.9 |
<!-- /design -->

There are 92 repeat misses at 1,728 positions with matching recorded
outcomes. At offsets 197 and 293 of fixed restore, one run configured
a rig while the other padded its slot. Only 293 missed twice. Requiring
the same action leaves 91 repeat misses. Excluding all remaining
configuration turns, whose internal progress can differ, leaves **81
of 1,701**. “Free service” counts strict repeat misses after removing
only each step's own service time. Matched observable work does not
prove identical instruction streams or thread schedules.

Six strict repeat misses occurred in the bare block. A separate
[bare offset 38](RUNTIME_SIMULATION_FIXED_COSTS.md#same-tick-different-elapsed-time)
had server intervals of 161 and 4,128 with unchanged work. Preserve
both kinds of failure. Repeatable work needs a cheaper execution path.
The moving stall needs an upper bound or an identified remedy even
when no saved rig is present.

### How much would have to change

First leave O at its recorded cost. “Min room” is the smallest
3,000 − O. “Free project misses” count T + O over 3,000. The shared
ceiling is the smallest (3,000 − O) / (A + T) over the trace. The
last column uses A alone in the denominator. These are maximum
**retained** shares if all affected times shrink proportionally.
These three calculations and free project misses omit X. Raw misses
include it. Percentages round down to two decimals. The step after
@ is the binding tick or fixture block and offset.

<!-- design:bounds -->
| Trace | Steps | Raw misses | Free project misses | Min room | Shared ceiling | Project if tail free |
| --- | --- | --- | --- | --- | --- | --- |
| M1 Settlement | 1806 | 1793 | 1 | 1620 @ 3155 | 12.86% @ 3155 | 13.78% @ 3155 |
| M1 Apartments | 1804 | 1782 | 1 | 882 @ 3641 | 13.97% @ 3641 | 16.16% @ 3641 |
| R1 Settlement | 1803 | 1786 | 7 | 1015 @ 4335 | 9.59% @ 4215 | 10.98% @ 4215 |
| R1 Apartments | 1805 | 1776 | 5 | 423 @ 2869 | 5.82% @ 2869 | 6.51% @ 2869 |
| Survey Settlement | 1807 | 1807 | 5 | 1432 @ 2553 | 17.96% @ 2844 | 19.21% @ 2844 |
| Survey Apartments | 1806 | 1806 | 3 | 1518 @ 2521 | 26.72% @ 2549 | 31.55% @ 2549 |
| D1 | 2028 | 321 | 0 | 3000 @ empty/0 | 47.81% @ fixed/35 | 52.63% @ fixed/35 |
| D2 | 2028 | 574 | 1 | 3000 @ empty/0 | 29.50% @ bare/44 | 34.90% @ loaded/238 |
| P1 | 2028 | 783 | 1 | 3000 @ empty/0 | 32.33% @ settle/98 | 37.68% @ settle/98 |
| P2 | 2028 | 399 | 4 | 3000 @ empty/0 | 15.09% @ fixed/194 | 25.54% @ fixed/281 |
<!-- /design -->

The older routes independently test the plan. The world-end to
door-start gap is inside the unassigned callback balance. It cannot
all be called model work. “Free gap room” removes the entire gap as
a sensitivity check. Both room columns omit X.

<!-- design:earlier -->
| Round one | Tick | A | T | X | O | Unknown in O | Gap in unknown | Room | Free gap room | Step |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Settlement | 4215 | 10268 | 1492 | 486 | 1872 | 320 | 159 | 1128 | 1287 | 14118 |
| Settlement | 4334 | 9643 | 3717 | 348 | 1564 | 510 | 76 | 1436 | 1512 | 15272 |
| Apartments | 2869 | 6490 | 772 | 235 | 2577 | 1781 | 1600 | 423 | 2023 | 10074 |
| Apartments | 3342 | 9712 | 1369 | 300 | 2297 | 594 | 72 | 703 | 775 | 13678 |
<!-- /design -->

On apartment tick 2869 the original allowance is 423. Giving away
the entire 1,600 gap helps that tick, but even removing the full
gap on 3342 leaves 775 for 9,712 of actor work plus a 1,369 tail.
The older traces cannot justify limiting scope to the three survey
events.

### One conditional budget and its failure points

Use reciprocal divisors for a readable stress test. Choose **one
third of T** as the initial hypothetical tail because even half of
the 4,229 tail at settlement 2170 plus 912 of O exceeds 3,000
before any actor work. Solve each inequality on its own steps.
Choose the smallest whole divisor that fits the resulting bound.

1. With X free and O unchanged, solve the two surveys for A with
   T at one third. This requires at least an eightfold reduction
   when expressed in whole divisors.
2. Hold A at one eighth and solve for T on the four independent
   fixtures. The P2 outlier requires a divisor of seven. That is a
   stress constraint from a profiled observation, with no evidence
   of a sevenfold improvement in essential server work.
3. At those two divisors, solve for O on the four lighter walks
   with their full X charged. The resulting factor of two assumes
   that even uncovered callbacks can improve.

<!-- design:sizing -->
| Solve for | Trace | Binding step | At most retained | Divisor |
| --- | --- | --- | --- | --- |
| Project at one third tail | Survey Settlement | 2170 | 12.96% | 8 |
| Fixture tail | P2 | fixed/194 | 15.99% | 7 |
| Other with probes | R1 Settlement | 4215 | 54.34% | 2 |
<!-- /design -->

Each cell gives **misses / minimum margin @ step**. Start with
A/8 + T/3 + O, then A/8 + T/7 + O/2. The third column of results
adds the recorded X. The final column also holds the unassigned
portion U of O at full cost. Thus it charges
**A/8 + T/7 + (O − U)/2 + U + X**. Calculations use exact fractions
before display rounding. No margin here is qualified content headroom.

<!-- design:pressure -->
| Trace | 8 / 3 / 1 free X | 8 / 7 / 2 free X | With X | With X and unknown held |
| --- | --- | --- | --- | --- |
| M1 Settlement | 1 / -129.12 @ 3155 | 0 / +720.88 @ 3155 | 0 / +528.88 @ 3155 | 0 / +268.88 @ 3155 |
| M1 Apartments | 1 / -84.88 @ 3641 | 0 / +1136.98 @ 3641 | 0 / +639.64 @ 3126 | 1 / -180.36 @ 3126 |
| R1 Settlement | 4 / -1008.38 @ 4334 | 0 / +481.62 @ 4334 | 0 / +81.36 @ 4215 | 2 / -121.38 @ 4334 |
| R1 Apartments | 4 / -967.33 @ 3342 | 0 / +441.93 @ 3342 | 0 / +141.93 @ 3342 | 2 / -335.54 @ 2869 |
| Survey Settlement | 0 / +24.21 @ 2170 | 0 / +1147.20 @ 2844 | 11 / -590.39 @ 2343 | 13 / -665.89 @ 2343 |
| Survey Apartments | 0 / +763.83 @ 2549 | 0 / +1540.86 @ 2549 | 8 / -878.41 @ 3819 | 13 / -943.91 @ 3819 |
| D1 | 0 / +1796.86 @ ordinary/171 | 0 / +2205.44 @ fixed/35 | 0 / +2205.44 @ fixed/35 | 0 / +2205.44 @ fixed/35 |
| D2 | 0 / +1026.58 @ bare/38 | 0 / +1700.27 @ bare/44 | 0 / +1700.27 @ bare/44 | 0 / +1700.27 @ bare/44 |
| P1 | 0 / +1396.10 @ ordinary/82 | 0 / +1816.76 @ settle/98 | 0 / +1816.76 @ settle/98 | 0 / +1816.76 @ settle/98 |
| P2 | 1 / -2557.76 @ fixed/194 | 0 / +252.41 @ fixed/194 | 0 / +252.41 @ fixed/194 | 0 / +252.41 @ fixed/194 |
<!-- /design -->

The first stress case leaves just 24.21 µs before X at settlement
2170 and fails on all four earlier traces and P2. In the stronger
case, halving all of O appears to leave 81.36 µs on the tightest
lighter walk. An added 82 µs per step consumes that margin. It
also leaves 19 misses across the heavy surveys with X charged.

Holding U removes that apparent feasibility. The following are **all
five failures on the lighter walks**. The survey separately misses
13 steps per route with the heavier meters. All receive zero pass
credit. The unknown balance here is outside A. Even this stricter
calculation still assumes an eightfold reduction in the unmarked
parts of the actor update.

<!-- design:deficits -->
| Lighter trace | Tick | A | T | Marked O | Unknown | X | Margin | Room for A at T/7 and marked O/2 | A ceiling |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| M1 Apartments | 3126 | 3472 | 1315 | 321 | 1640 | 758 | -180.36 | 253.64 | 7.30% |
| R1 Settlement | 4215 | 10268 | 1492 | 1552 | 320 | 486 | -78.64 | 1204.86 | 11.73% |
| R1 Settlement | 4334 | 9643 | 3717 | 1054 | 510 | 348 | -121.38 | 1084.00 | 11.24% |
| R1 Apartments | 2869 | 6490 | 772 | 796 | 1781 | 235 | -335.54 | 475.71 | 7.32% |
| R1 Apartments | 3342 | 9712 | 1369 | 1703 | 594 | 300 | -155.07 | 1058.93 | 10.90% |
<!-- /design -->

At M1 apartment 3126, retaining the actual boundary probes and unknown
balance leaves just 253.64 for 3,472 of actors after those other
assumed changes. The common retained actor share would have to be
about 7.3% there, roughly a fourteenfold reduction. Varying the
work by event can change that requirement. Nothing measured shows
such a saving or that the remaining elapsed costs can be bounded.

### Return to the three original overruns

Keep O unchanged and give A the same hypothetical eightfold
improvement. Leave the smaller of S and P at its original cost.
Solve for the larger. The last two columns are conditional ceilings
on that **one** interval, first without X and then with its survey
cost. Any extra validation, fallback or synchronization reduces the
allowance one for one.

<!-- design:engine -->
| Survey | Tick | Solve for | Recorded | Other tail held | Room free X | Room with X |
| --- | --- | --- | --- | --- | --- | --- |
| Settlement | 1990 | P | 2646 | 363 | 1479.000 | 481.000 |
| Settlement | 2360 | P | 3014 | 445 | 1390.625 | 76.625 |
| Settlement | 2170 | S | 3847 | 382 | 1051.875 | -412.125 |
| Apartments | 3010 | S | 2364 | 169 | 2044.000 | 1140.000 |
| Apartments | 2530 | S | 3169 | 174 | 1816.875 | 911.875 |
<!-- /design -->

* **Settlement 1990.** Match the exact saved identity, hull and hand
  sequence, joint activation, wakes and first contacts on a common
  clock. Prepared shapes could reduce the 3,129 service inside A.
  Even after the assumed project reduction, server time would need
  to fall from 2,646 to at most 1,479 with free probes. The fixed
  controls did not establish the original event identity or reproduce
  both peaks together.
* **Settlement 2360.** There were only 286 of corpse service. The
  recorded 3,014 server interval alone exceeds the deadline. Identify
  the critical jobs, waits and handoff, including 2D and unscheduled
  time. The 1,390.625 free-probe ceiling still requires a substantial
  cut even with faster actors. The profiled
  [2,993 interval with 23 of named jobs](RUNTIME_SIMULATION_FIXED_COSTS.md#every-server-interval-over-2-ms)
  prevents using job totals as an elapsed bound.
* **Apartments 3010.** Separate canceled pending construction,
  same-count replacements, deferred calls, transforms, timers,
  deletion, navigation and scheduling. The 2,364 scene span must
  fall to 2,044 even under the optimistic calculation. The
  [2,189 discard and 2,623 pre-deletion hold](RUNTIME_SIMULATION_FIXED_COSTS.md#3010-cleanup-with-a-level-roster)
  are possible mechanisms. The trace cannot identify a discarded
  rig as the cause.
* **Cross-check 2170 and 2530.** A design that addresses only
  level-roster events misses the scene work on decreases. At 2170
  even free scene completion cannot cover the full instrumentation
  under this allocation. Keep the heavy observer diagnostic.

## What would justify the last attempt

**Keep the last comparison closed.** Resolve these
dependencies in order before asking to spend the remaining attempt.
They are evidence for the existing gate, with no new milestone,
variant, clock retry or campaign.

1. **Bound engine execution first.** Account for the server critical
   path and the unexplained scene work, including the bare outlier.
   Name an intervention that reaches the limiting intervals. If
   essential unchanged work exceeds the available time, stop. A
   mechanism requiring an engine, scheduler or fidelity change needs
   a separate decision.
2. **Prove the ownership transitions.** For the one proposed path
   show an ordered journal from construction through final disposal.
   Exercise cancellation, replacement, stale generations, cross-owner
   transfers, failed reservations, cache misses and catch-up. Compare
   ordered motion, contacts, actions, animation, fixed service, natural
   service, publication, save/reload and wake outcomes. Include cold
   loading, resource pressure, all first uses and downstream drain.
3. **Replace every hypothetical divider with evidence.** For each
   recorded work class, provide cost bounds for its actual ordered
   operations, bridge, validation, fallback and serialization. Bound
   simultaneously runnable work by its measured critical path, account
   for all residual time and charge the lighter observer. Replay those
   bounds at every due tick, including single and catch-up steps. Report
   the smallest margin and first failure. A missing bound, unexplained
   shift, backlog or negative margin leaves the attempt reserved.
4. **Require a comparable environment.** Keep Legion Quiet Mode,
   AC, the same engine, driver, native inputs, save, quality, cache
   state and exclusive protected launcher. Coordinate the shared
   source and native-build window. Pin before and verify after. The
   survey clock ranges of 32.03% and 11.18% both exceed the limit.
   Require a credible way to meet max/min ≤1.10 within a rendered run
   and ≤1.10 between paired clock medians under the approved policy.
   No power, affinity or driver change and no repeat-until-valid loop.

Only a separately authorized next scope can gather missing evidence.
Keep the [original protocol](RUNTIME_SIMULATION_STEP.md#round-one-protocol)
and [finite stop](RUNTIME_MILESTONES.md#how-a-round-ends). Freeze one
correction, workloads and run counts. Record entry as attempt two.
Require two unchanged controls, fixed-service observation before
ownership, five alternating short pairs, natural outcomes, 30 Hz
authority and 120 Hz vehicle parity. Each fixed pair must beat the
larger of one cycle and control variation on host plus body dispatch.
Use three full-quality pairs per route in A/B, B/A, A/B order for
steps and separately for unprofiled gameplay. Apply the existing
CPU, GPU, allocation, peak and settled memory, queue, quality and
frame checks. Report p95, p99, max, count over and worst margin on
**all** 60 Hz steps including probes. Both routes require zero over
3,000. A valid miss or broken invariant stops. At most one replacement
for an invalid capture in the round. No third attempt or dependent
milestone. Preserve useful local trials disabled and uncommitted.

## Reproduce

Run from the project directory. The [offline reader](../tools/analyze_simulation_design.py)
uses only retained receipts and measurements, including archived
payloads in place. It validates route pins and existing evidence
checks, reconciles each elapsed interval and checks every table
marked as design evidence. The [tests](../tools/test_analyze_simulation_design.py)
cover accounting, drift, precision, matching and all subset masks.

```powershell
py -3 -B tools/analyze_simulation_design.py check
py -3 -B tools/analyze_simulation_design.py report
py -3 -B tools/test_analyze_simulation_design.py
py -3 -B tools/analyze_simulation_design.py what-if --project-divisor 8 --tail-divisor 3 --free-probes
py -3 -B tools/analyze_simulation_design.py what-if --project-divisor 8 --tail-divisor 7 --other-divisor 2
py -3 -B tools/analyze_simulation_design.py what-if --project-divisor 8 --tail-divisor 7 --other-divisor 2 --scale-unassigned --extra-us 82
```

The default scenario charges the recorded boundaries and holds
unassigned callbacks. An explicit switch is required to scale those
callbacks. Scenarios always report the miss count and tightest margin.
A successful command verifies arithmetic only. No FPS estimate or
runtime qualification follows.

Original AI-assisted 0BSD analysis and tests, CC0-1.0 report. The
design request and retained TerraForest measurements informed this
review. Linked Godot 4.7.2 sources are references. No new dependency,
copied source, asset, license exception, save or native binary.
