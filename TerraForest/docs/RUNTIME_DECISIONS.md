<!-- SPDX-License-Identifier: CC0-1.0 -->
# Runtime architecture decisions

17 December 2026 · [M1 decision record](RUNTIME_MILESTONES.md#m1-architecture)

**Keep one editable world and one authoritative simulation. Change where
repeated work happens and what each consumer has to rebuild.** Keep Godot
4.7.2 Forward+, Jolt, the current save format and specialized native
extensions as the reference. The choices below set the implementation
direction for M2–M4. None of the candidate paths has qualified for play.

The [implementation plan](RUNTIME_IMPLEMENTATION_PLAN.md) owns build order
and component decisions. Its [runtime structure](RUNTIME_IMPLEMENTATION_PLAN.md#runtime-structure-and-engineering-rules)
maps the ownership rules to established algorithms, game code and tests.
The first local shape warm-up increased cost. The [in-game collision check](RUNTIME_M2_INTEGRATION.md#collision-readiness-in-the-game)
also misses the full step budget. Keep ordinary attachment in play.

Preserve the order of bodies in the live space through disposal and reuse.
[Ordered rig registration](RUNTIME_IMPLEMENTATION_PLAN.md#ordered-rig-registration)
restored movement after removing masked bodies changed overlap recovery.
Deferring idle joints saved setup time. The [combined owner](RUNTIME_M2_INTEGRATION.md)
restores joint types on transfer and preserves the final scheduled turn
of a removed actor until deletion. The first solved pose now matches.
The [restore and wake owner](RUNTIME_M2_RECOVERY.md) preserves the
surviving bodies and supplies repeatable ordered records in the fixed
scene. The [M2.5 decision](RUNTIME_M2_AUTHORITY.md) replaces two
ambiguous behaviors on the opt-in path. Simulation time and admitted
anatomy determine first use. A complete solved contact set determines
support. Retain the old raw reports for diagnosis. The 750 µs
preparation limit and the 3 ms step still block adoption. Keep
ordinary registration and joint creation in gameplay.

**Fallen characters, 20 December.** Keep stock Godot and Jolt in
charge of joint motion, contacts, sleep and wake. The host owns the
physical result. Each view chooses its own visual detail. The
[fallen character design](RUNTIME_M2_FALLEN_RIG.md) retains the
15 moving parts and 14 joints needed for independent support and
severing. The [stock comparison](RUNTIME_M2_FALLEN_TRIAL.md)
rejected pairing finger segments. It changed grip, blocked a 4 mm
object, failed the elevated drop and showed no reliable step saving.
Keep 45 pieces in play with the original safety issue open. End work
on this variant. Reuse the world, physics and view boundaries across
actor types.

## Why both simulation and drawing must change

The [four starting traces](RUNTIME_MILESTONES.md#starting-measurements)
answer different questions. On the unprofiled settlement run, 1,176 of
1,569 frames missed 61 FPS. At the apartments 242 of 2,174 missed despite
a mean above 61. The instrumented runs show where to begin.

| Cost to change | Settlement | Apartments | Consequence |
|---|---:|---:|---|
| Full 60 Hz step mean | 4.935 ms | 4.391 ms | Recover 1.935 and 1.391 ms just to meet the mean. Every step must pass. |
| Median joint host and body time / available time at full roster | 3.668 / 1.984 ms | 3.033 / 1.915 ms | [Per-tick cuts](RUNTIME_ACTOR_DECISIONS.md#current-save-check) of 46% and 38% at the median. Change the complete update. |
| Mean interval outside steps | 11.901 ms | 7.771 ms | At 3 ms × 60 steps, 820 ms/s remains for 100 draws. The settlement still needs approximately 3.70 ms per draw. |

The 8.2 ms is an average. A 10 ms frame with one 3 ms step leaves 7 ms
for everything else. Two such steps leave 4 ms. Do not spend the same
time twice or credit hypothetical overlap. Keep the 5 ms pre-draw and
5 ms drawing split for diagnosis only. The decision rests on finished
frames, service deadlines and visible results.

## State and execution

| Owner | Decision | Invariant |
|---|---|---|
| [World context](../addons/tf_runtime/engine/world_context.gd) | Bind owners once per world lifetime. Own the simulation clock and a separate serial for each draw opportunity. | A frame may have zero or several ticks. The headless host advances without a camera. |
| [Native domain owners](RUNTIME_FRAME_PLAN.md#ownership-and-the-new-frame-boundary) | Keep specialized spatial indexes, stable active lists and packed typed records. Cross the script boundary once per batch where work scales with population. | Exactly one writer per state and one integrator per active body. A view, cache or mod cannot become a second authority. |
| [Entity store](../addons/world_runtime/native/entity_store.hpp) and feature owners | Persist stable IDs. Bind local slots with a generation and world epoch. Keep tick, sequence, revision and old and new bounds for transitions. | Reject stale epochs and reused slots. Retire the old identity and invalidate its bounds before freeing a handle. Never save or transmit a local handle. |
| Scene, physics and renderer | Apply validated output on its owning thread. Prepare immutable inputs privately with bounded workers. | Reserve memory for in-flight, replacement and retiring data. Reject late results, charge disposal and retain a valid reference path. |
| Package host and scripts | Use GDScript for lifecycle, UI, infrequent actions and bounded integration. Keep per-entity loops, readiness, selection and serialization in their native owners. | Bind capabilities once. No new per-object script polling, general event bus or parallel world model. |

An owner publishes changes after applying ordered commands. A consumer reads
only the authorized fields and relevant revisions. Keep all accepted edits,
contacts, alarms, wakes, removals and reliable events in sequence. Coalesce
only superseded presentation requests whose intermediate states have no
consumer. Preserve the relevant history for motion, temporal effects and
interpolation. Never infer collision, interaction or peer interest from
camera visibility. A missed transition forces an exact refresh before use.

This extends the [current ownership model](RUNTIME_WORLD_REVIEW.md#which-standard-techniques-fit)
without replacing every object with an entity system or forking the engine.
Godot documents [scene and resource threading constraints](https://docs.godotengine.org/en/stable/tutorials/performance/thread_safe_apis.html)
and [blocking retrieval during background loading](https://docs.godotengine.org/en/stable/tutorials/io/background_loading.html).
Poll for completion. Never wait for speculative work on a required path.

## M2 World step

**The world drives gameplay.** A resident has a persistent simulation
record, a separately owned physical binding and an optional presentation.
The scene tree may deliver an engine notification. It cannot grant an
extra turn, select a delivery tick from elapsed time or retire a binding
that physics still reads. Keep one integration authority per body. The
[implementation plan](RUNTIME_IMPLEMENTATION_PLAN.md#world-step) fixes
the ownership transitions and the lifetime of the engine handoff.

The [latest calibration](RUNTIME_M2_INTEGRATION.md#complete-cost-and-stopping-decision)
rules out relying on faster actor callbacks or repeated collision
geometry. Even perfect reuse cannot cover activation. The scene and
server interval alone also exceeds the deadline. Reject that dependency
structure. Preserve the existing registration order and exact observable
behavior. No new engine, relaxed contact rule or change in cadence.

## M2 First implementation comparison

**Measure the work outside the actor update in the same round.** On
each recorded step, subtract host, body and both boundary probe times
from the step wall interval. The remainder includes other callbacks and
the gap through the next physics signal. The following two steps each
exceeded 3 ms even under that optimistic assumption.

| Retained route | Tick / process frame | Other actors / player / remaining callbacks µs | Engine tail µs | Total outside µs |
|---|---:|---:|---:|---:|
| [Settlement](../reports/checks/20261215T202752413708Z/run.json) | 3151 / 3628 | 71 / 292 / 474 | 2428 | 3265 |
| [Apartments](../reports/checks/20261215T202528188884Z/run.json) | 3126 / 4553 | 38 / 283 / 1640 | 1315 | 3276 |

These are historical landmarks. Match position, action, residency and
tick workload on new controls. Split the settlement tail into execution
and waiting, and assign the apartment callbacks to their owners. Neither
span is proof of cost in Jolt. Measure how they change under real service.
Keep the whole-step gate even if the outliers do not repeat.

**Move the ordered host and resident update together.** Start at
[the current host](../addons/characters/runtime/zombie_world.gd) and
[existing native awareness transition](../addons/world_runtime/native/zombie_awareness.cpp).
Character art is a replaceable workload. Expose a typed result for the
next consumer and retain the completed snapshot for inspection on demand.
Keep the public API and previously returned reports valid.

1. Pin [both ordinary routes](RUNTIME_FRAME_PLAN.md#execution-and-acceptance)
   and repeat the [separate step diagnostics](RUNTIME_ACTOR_DECISIONS.md#reproduce).
   Capture the inputs at each decision, including roster order, handle
   generations, current transforms, query answers, navigation work delivered,
   result age, application tick, contact and animation events. Include
   suspension, removal, slot reuse, wake and changed world revisions.
2. Run the new native path as an observer. The reference alone moves bodies
   and emits effects. Replay identical service, compare every decision and
   the first divergent tick. Then test natural deadlines. A fixed snapshot
   taken at the beginning of a tick is unsafe when an earlier actor changes
   the next actor's input. Keep ordered segments sequential.
3. Switch one whole update locally only after parity. Bind the roster once,
   perform required reads at their use point, write intent into the existing
   controller, then run each body exactly once. Batch independent queries only
   during proven read-only intervals. On missing dependencies or overflow,
   use the original path before side effects, or resume at the first
   unconsumed item. Never run an already applied action a second time.
4. Keep active bodies current for every player. Aggregate regional work only
   with equivalent elapsed ticks and event order. Dormant records wake on
   ordered changes. Compare complete step wall time and downstream service
   at fixed occupancy, including setup, validation, fallback, animation and
   physics. Record tick-by-tick remaining time and the first negative margin
   under the [M2 gate](RUNTIME_MILESTONES.md#m2-simulation).

[Compact spacing](RUNTIME_SPACING.md) took 25 µs versus 100–100.5 µs for
16 residents. Changing planning service changed later damage even with
the old loop. [On-demand reports](RUNTIME_ACTOR_DECISIONS.md#integration-decision)
also save only part of the target. Reuse these trials behind their switches.
A faster producer with different service timing cannot establish parity.

## M2 Complete step design

**Retain one ordered owner through handoff.** The
[design review](RUNTIME_SIMULATION_DESIGN.md) specifies how the host
and resident controllers share typed state without moving a turn
ahead of its inputs. Keep presentation reuse separate from physical
ownership. Prepare the exact saved collision shapes, retain live
validation and registration order, and account for canceled admission,
deletion, solver work and synchronization. Zero speculative capacity
in normal play until verified.

The [offline feasibility check](RUNTIME_SIMULATION_DESIGN.md#feasibility-from-retained-measurements)
covers 10,831 walking steps and 8,112 fixture steps. With other
callbacks fixed, even an idealized change to seven of ten measured
groups cannot cover both surveys. All project work free still leaves
engine and other callbacks over budget on eight survey steps. The
[three original overruns](RUNTIME_SIMULATION_DESIGN.md#return-to-the-three-original-overruns)
each need an identified remedy. No measured upper bound supports the
complete correction. Keep M2 at 1/2 and preserve the original protocol.

The [same-engine diagnostic](RUNTIME_SERVER_BOUNDS.md) places
long intervals on both sides of physics completion. Require separate
accounting through server return and through handoff. Do not assign
all elapsed time to contact work, infer waits from switch counts or
use earlier per-position maxima as future limits. Keep the enclosing
deadline and the final attempt unchanged.

The [joint timeline](RUNTIME_SIMULATION_TIMELINE.md) separately
bounds engine transition, process entry and signal delivery.
Preserve the distinction between the last physics callback, scene
completion and engine return. Charge each elapsed interval once.
Worker counters and overlapping job timings cannot identify the
critical dependency. A short lifetime call can precede a deletion
span over 3 ms. Require actor identity through disposal and task
ownership through join. [Keep the comparison reserved](RUNTIME_SIMULATION_TIMELINE.md#return-condition).

The [engine job calibration](RUNTIME_ENGINE_JOB_CLOCK.md) separates
the thread that executes a Jolt body from the worker wrapper and
the tick that retires the pool task. Track all three. Budget nested
submissions, actual joins, scene work and server post-processing
without adding overlapping waits twice. Two cross-tick controls
failed and actor digests differed from Steam. No observation pair.
[Require equivalence and a whole-step bound](RUNTIME_ENGINE_JOB_CLOCK.md#return-condition)
before the last comparison.

**Retain Steam as the behavior reference.** The
[actor witness](RUNTIME_ACTOR_DIVERGENCE.md#rotation-and-movement)
found a different spawn coordinate, then a different orientation matrix
for the same yaw before movement. Compare the actual transform, motion
and ordered contacts at each turn. Work counts agreed for 209 ticks even
though actor bytes had already diverged. Preserve exact outcomes.

[Follow a job across ticks](RUNTIME_ACTOR_DIVERGENCE.md#cross-tick-calibration)
by its worker task through join, independently of the body winner. Count
complete reads only during the actual delay. This recovers control 2 in
both traces. Control 3 still fails, so no timing transfer or budget credit.
The [complete proof](RUNTIME_ACTOR_DIVERGENCE.md#architecture-implications)
remains a prerequisite for the final comparison.

## M3 Rendering and streaming

**First reduce work that must reach the renderer.** Keep spatial pages
and stable native transform slots. Derive changed ranges per pass from
the same owner revisions. Keep camera, shadow, transparency and interaction
requirements separate. Recompute membership when bounds, material,
light, level of detail or camera dependencies change. Reuse an unchanged
binding only after proving all of those dependencies. Keep the ordinary
page on uncertainty. Measure validation, buffer updates, retirement, CPU
submission, GPU passes and the first consuming draw plus two successors.
Include every interruption and forced fallback.

[Transform binding](RUNTIME_SURFACE_WORK.md) differentiated many otherwise
similar opaque draws. That warrants testing retained data within existing
groups. [MultiMesh visibility](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html)
operates on the group. Merging groups can increase visible work. Keep
streamed terrain and building occlusion **off** with zero publications.
Prepare all distinct town names during restore, including the seventh.
Six is only the number displayed at once. Preserve all [rendering checks](WORLD_RENDERING_CONTRACT.md#preventing-frame-time-regressions).

**Then control how much work a change creates.** On travel, the ground
script, native cover and terrain accounted for [89.1% and 87.0% of the
difference in process time](RUNTIME_PROCESS_OWNERS.md) in the selected samples.
Keep natural placement results. Change membership once at the owner and
prepare only affected ranges. Share spatial candidates, then test each
consumer's exact predicate. Model loaded, visible, collision-ready and
actionable states separately for each revision and every player's interest.

- Collision owners record create, move and retirement before the next
  dependent query. The [live observer](RUNTIME_LIVE_SUPPORT.md#streaming-exposes-an-ownership-gap)
  lacked complete membership on 99 and 334 passes. An omitted invalidation
  produced 120 stale hits in the [fault test](RUNTIME_LIVE_SUPPORT.md#what-the-two-controls-establish).
  Require a complete revision history and fresh-answer parity before
  broadening reuse. Fall back to the authoritative query on any gap.
- [Terrain, collision and water](RUNTIME_FRAME_PLAN.md#b-local-terrain-and-water-edits)
  commit a local edit at one revision. Preserve quantities, connectivity,
  caves and overhangs. Check banks within 2 cm and objects within 1 cm.
  Count the entire input-to-visible interval and physics readiness. All
  60 paired [experimental fills](RUNTIME_WATER_PROBE.md) exceeded a frame.
- One world service accounts for optional preparation, attachment and
  release without owning the queues. Open once per draw. Reserve remaining
  required work and drawing before granting the smaller of remaining time
  and unused allowance. Charge actual time once. Cap optional work at
  1,000 µs total, including catch-up. Bound bytes, work units and oldest
  age. Allow one packet drawing and one preparing. Reserve cleanup capacity,
  cancel stale work and stop speculation under pressure. Mandatory work
  still runs and every miss counts.
- Observe before enforcing. The [admission replay](RUNTIME_FRAME_EVIDENCE.md#replaying-optional-work-decisions)
  found both new misses and starvation. Compare predictions against real
  completions and backlog drainage. A tighter timer cannot make an
  oversized indivisible operation cheap. Split it at its producer.

## M4 Content and connected play

**One implementation per feature family.** Keep the [existing package
host](RUNTIME_EXTENSION_DESIGN.md). A variant declares namespaced data,
dependencies, assets and version. A new simulation family supplies a
trusted native owner, typed state and a bounded adapter once. Register
only approved commands, events, persistence and peer-visible fields.
Unload in reverse dependency order after revoking handles, cancelling
pending work and retiring resources. Swap two art sets and a data-only
pack without editing simulation, transport or save code.

Keep offline play direct. The same authority validates local and remote
commands. Reuse spatial candidates across viewers, then select per-peer
permissions, interest, priority and sequence. Batch only compatible
fields. Service due sends promptly within negotiated credits. Preserve
ordered reliable events and coalesce replaceable state only under its
declared rules. In the [16-viewer pressure test](RUNTIME_NETWORK_CAPACITY.md#a-practical-limit-with-the-same-content)
delayed drainage replaced 12,704 of 20,480 updates against zero with
immediate drainage. A faster selector alone cannot buy freshness. Count
bytes, replacements, oldest state, loss recovery and the cost of application.

Capture a consistent immutable save revision, encode bounded records off
the scene thread and preserve the [durable commit and recovery path](../addons/tf_runtime/engine/save_store.gd).
Restore stable IDs and versions, rebuild derived caches and reject stale
replies after unload. No scene pointers, local slots or debug records on
disk or the wire.

### Network boundary for characters

Keep contact records, collision shapes, individual limb velocities, preparation
work, controller internals and diagnostic data on the machine that owns
physics. The server validates movement, damage, missing parts, support,
interaction and loot. Clients render repetitive animation from compact
state and perform local interpolation. Separate disk snapshots from the
public protocol. Relevance, initial state and recovery after packet loss
need explicit tests.

The [existing character sender](../addons/addon_game_session/session_creatures.gd)
periodically includes up to 16 live actors at 69 bytes each plus one count
byte. It sends a clip and timing with the root transform. No live limb
array is included. For nearby corpses it compares a 224-byte pose
including 15 transforms against the last accepted pose for that peer.
It skips identical bytes, limits interest to 48 metres and sends at most
three new or changed poses per peer per opportunity. A single moving
limb can still trigger the whole pose. The [session schedule](../addons/addon_game_session/world_activity.gd)
uses four session ticks for live actors and eight for corpses, multiplied
by the number of groups of up to three peers. These are payload sizes
from source inspection. They exclude transport, retries and framing.

Within the existing M4 matrix, measure actual per-peer bytes for idle,
moving, dying, settled, reactivated, newly visible and reconnecting actors.
Require no stream of unchanged poses and no routine per-limb simulation
feed. Compare compact state changes and authoritative corrections while
preserving interaction, missing limbs and reliable events. Keep explicit
recovery snapshots where needed. No gameplay or protocol change is
authorized by a component result alone.

The [collision design](RUNTIME_M2_COLLISION_DESIGN.md#what-crosses-the-network)
assigns physical decisions to the world and proposes event-driven pose
corrections against an acknowledged baseline. It leaves the existing
sender and protocol in place until the M4 comparison.

## Decisions to leave closed

| Direction | Evidence and condition for reconsideration |
|---|---|
| Deeper render queue or camera-only worker | [Removing timed driver calls](RUNTIME_DRAW_COSTS.md) still left 3,421 of 3,625 frames over 10 ms. [Free camera updates](RUNTIME_PIPELINE_REPLAY.md#what-to-build) still lost time. Reconsider only with end-to-end savings and no increase in input age. |
| Last frame's visibility or broader grouping | A [0.1 radian turn](RUNTIME_PAGE_TRIALS.md) exposed missing pixels. [Fewer commands](RUNTIME_SURFACE_WORK.md) in 3,557 matched pairs still missed more deadlines on both routes. Require conservative coverage and a cheaper complete draw. |
| Another isolated visibility trial | [Settlement turn](RUNTIME_PAGE_BINDINGS.md#decision-on-group-visibility) saved 48.98% of cycles on replayed calls. At the apartments zero of six pairs beat control variation. Revisit only inside the complete M3 comparison with recovery and moving images. |
| More per-item microbenchmarks | [Block array writing](RUNTIME_BLOCK_STREAMS.md) saved 48.3% on fixed meshes. Whole upload averaged 22.01 and 3.18 µs per frame. Revisit only if the measured workload makes that owner material to the deficit. |
| Treating synchronized images as live proof | [Cover matched 384 comparisons](RUNTIME_COVER_FIDELITY.md) but initial live frames differed even between controls. Require matched first-use timing, movement and actions. |

Keep controls and trials reproducible as described in the linked studies.
No sums of these savings, changes to quality or experimental defaults.

## Resource and license boundaries

Follow the [resource budgets](RESOURCE_BUDGETS.md). Investigate 4 GiB
private RAM and 3.5 GiB dedicated GPU warnings. Keep within 6 GiB private,
4 GiB dedicated, 3 GiB terrain cache and 5 GB shipped content. Both step
traces crossed the RAM warning. The [storage review](RUNTIME_STORAGE.md#after-the-page-binding-checks)
found 8.69 GiB free and 137.8 MiB left in the reports budget at that scan.
Recheck [admission and retention](DEVELOPMENT_RETENTION.md) before allocating.
Reuse hashed inputs and read archives in place. Keep saves and evidence.

Use original 0BSD code and CC0-1.0 documents and assets. This review adds
no external implementation, asset, library or license exception. Preserve
[inherited terms](LICENSE_INVENTORY.md) and follow [intake rules](../CONTRIBUTING.md).

Original CC0-1.0 analysis, AI-assisted from the maintainer's brief,
TerraForest source, local tests and the linked technical references.
