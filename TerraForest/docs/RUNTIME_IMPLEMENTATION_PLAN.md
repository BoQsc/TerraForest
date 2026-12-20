<!-- SPDX-License-Identifier: CC0-1.0 -->
# Implementation plan for stable 61 FPS

20 December 2026 · [Five milestones](RUNTIME_MILESTONES.md) · [Current design](RUNTIME_DECISIONS.md#m2-architecture-for-interactive-limbs) · [Build order](#m2-build-order)

**Research is closed.** See the [detailed roadmap](RUNTIME_MILESTONES.md#delivery-roadmap)
for status and dependencies. Keep the existing five milestones,
the reference laptop in Legion Quiet Mode, Steam Godot 4.7.2, Forward+, Jolt,
the saved world and full quality. M1 is complete. M2 has used **one of two**
attempts. **Zero of two routes qualify.** The remaining attempt stays closed
until the [whole-step check](#before-the-last-attempt) passes. No time has been
credited to gameplay. Existing reports supply evidence and contracts.

**Active M2 decision, 20 December.** Keep encounter sizes. Develop
one separate definition with an interactive trunk, head, arms and legs.
[Ten moving bodies](RUNTIME_DECISIONS.md#physical-definition) share
fourteen hit regions. Use authored contacts, one host and stock Jolt.
Start with [whole-step ownership and observation](#m2-build-order).
Everything below requiring the original R4 geometry, interactions and
registration remains binding on the existing game and saves. The new
definition must earn its own reference. No new gameplay is enabled.

## Architecture, content and frame rate

**Decision for the complete step, 17 December.** Stop tuning the current rig.
Keep the [model preparation improvement](RUNTIME_M2_RIG_COSTS.md#what-improved)
as the local M reference, with the original placement, body and joint order,
pose-derived collision and first solve. F remains the unchanged control for M.
Ordinary play remains the delivery reference. Exclude the rigid library and
its alternate registration. Keep trials disabled.

Decide three questions separately.

| Question | Pass condition | Status |
|---|---|---|
| Can the world run correctly with different views? | One ordered result for the same commands, simulation content and ticks, including a server without a view. No change from camera, skin or view lifetime. | [Matched two character models and independent cameras](RUNTIME_M2_PRESENTATION.md) in one process. A networked pair and a server with no render assets remain open. |
| Does this content fit? | A declared actor set, encounter size and event burst fit the simulation and preparation budgets with all interactions enabled. | The [R4 encounter survey](RUNTIME_M2_WORKLOAD.md) fails in ordinary travel, full pursuit and physical turnover. Keep it as a regression case. There is no qualified alternative. |
| Can the game sustain 61 FPS with room to grow? | [Whole game](RUNTIME_MILESTONES.md#what-counts-as-headroom) on both routes, including real rendering, services, cold use and catch-up. | Unproven. No headless check answers this question. |

The 3 ms limit is the **agreed simulation allocation** inside the 10 ms
current-content goal. At 61 FPS a frame has about 16.39 ms. Some draws contain
multiple ticks. A missed allocation blocks M2 qualification. It does not show
that a particular frame missed its display deadline or invalidate the ownership
model. Keep the existing gates and one remaining attempt. Stop a content trial
when it has answered its question.

### Contracts for one world

Use the [existing fixed clock, domain stores and single writer](#runtime-structure-and-engineering-rules).
Separate three lifetimes at their existing boundaries. No new scheduler,
parallel entity registry, per-character polling or second gameplay simulation.

| Lifetime | Owner and inputs | Published result and invalidation |
|---|---|---|
| Gameplay definition | At package load, compile stable identity and revision, behavior, movement, action timing, damage regions, pose sources and the ordered physics recipe. Keep the current source vertices, skin weights and required animation tracks when they determine gameplay. | Immutable data shared by the world. The current controller adapts its original model to this contract. A changed hit volume, transition, attack window or contact rule is a gameplay revision. |
| Actor generation | The local host or server owns one persistent actor, one due sequence and one physical binding. Bind by world, identity, generation and gameplay revision. Keep the actual pose, velocities, membership, contacts and wake state here. | Commit ordered gameplay events and a completed state revision. A stale job cannot mutate a new occupant. Save the authoritative state, never a camera tier or local handle. |
| View per observer | Resolve the appearance revision, compatible visual clips, meshes and materials outside the turn. Consume the last completed state pair and ordered events. Each observer selects its own view. | Replace a draw representation by identity, generation and appearance revision. Discard stale preparation. A visual change leaves the controller, physics registration, save and network authority intact. |

**Local implementation.** The [two-model check](RUNTIME_M2_PRESENTATION.md)
uses the original gameplay definition and clock. The presentation owner
resolves new skin bindings during setup. It takes the latest display choice
per actor generation after the simulation closes and before the draw.
Both appearances consume one live skeleton. An alternate appearance has no
animation player, collision, behavior, save entry or network identity.
Changing the display cannot reset an action. Damage, wake and removal keep
their original order.

**Separate consumers.** Keep joint descriptions and action timing tied to the
gameplay revision, materials and display bindings to the appearance revision.
A consumer outside the scene will need changed identities and previous and
current transforms for interpolation. Reset the pair on teleport or a new
generation. The local shared skeleton does not verify that separate path.

### Visual detail and simulation relevance

| Decision | Owner | What it could save | What must stay true |
|---|---|---|---|
| Detailed mesh, lower mesh LOD, distant impostor or no draw | Each viewer, using projected size, visibility and separate entry and exit thresholds | Draw submission, vertices, skinning, shading and cosmetic animation where the old work actually stops | Preserve silhouette, missing parts, action cues and interaction feedback. A swap never changes the body, aim, attack timing, support or contact. |
| Active, regional or dormant state | Simulation owner, using the union of player and world interactions | Work on genuinely inactive records after equivalent wake and elapsed-time behavior are proven | An offscreen attacker or a body reached by another player stays active. Promote before the first possible interaction. Keep uncertain cases active. |
| Different physical authoring | Content owner at definition review | Collision construction and solver work if a simpler representation proves suitable | Keep visual LOD independent. A changed collision result needs a separate gameplay decision, reference, save compatibility and multiplayer review. No such change is enabled. |

For a distant actor seen by one player and attacked by another, one observer
may draw an impostor and the other a full mesh. Both receive the same death
event. The authority evaluates the required pose once. It owes the same first
contact even if neither observer draws the actor. A server may omit the
display, while retaining every pose input used by physics.

**Exit check for the architecture.** The [original placeholder test](#view-independence-in-the-game)
and [real camera and main-world checks](RUNTIME_M2_PRESENTATION.md)
cover the local display boundary. Retain the same fixtures for future
LOD, impostor, split-process and multiplayer work. Exercise swaps in both
directions, a simultaneous near interaction and far view, attacks, limb
loss, death, save, reload, wake, removal and late completion after slot
reuse. Hold gameplay inputs and service fixed. Reject the first change in ordered
decisions, hits, registration, motion, contact bytes, events or saves.
Visual acceptance separately needs transition quality, CPU, GPU, memory,
upload and release measurements on the
[rendering contract](WORLD_RENDERING_CONTRACT.md). No visual saving is
credited in advance.

### How to judge a content set

The [actor and encounter budgets](RUNTIME_M2_WORKLOAD.md) fix the 1×
reference. Keep six ordinary residents or up to sixteen in an authored
encounter, with up to twelve separate physical corpses. Count temporary
overlap. Two arrivals, two departures and two other deaths can coincide
with returning support. The unchanged M survey recorded 1 and 6 misses
in 288 six-actor pursuit steps, 194 and 199 with sixteen, and 288 in
both runs with sixteen plus twelve. Even a single death exceeded 12 ms.
No tested combat load qualifies. Preserve the remaining attempt.

The [bounded collision comparison](RUNTIME_M2_BOUNDED_COLLISION.md)
tested one primitive per member. It removed per-death hull construction
and its 30 extra hand nodes. Full turnover with support returning still
took 16.246 / 15.301 ms, while encounter damage changed from 52.8 to
63.0. Keep it as a disabled, uncommitted reference. Keep original
gameplay in force. The interaction rules below are now explicit.
The combined admission and step budget remains unproven.

Design [independent detail levels](RUNTIME_M2_WORKLOAD.md#seamless-detail-in-each-view)
for characters, cars and weapons. Measure transitions and impostors in
M3. Keep the 50 and 100 moving-actor goals separate from the current
living limits. No gameplay or density change follows from this survey.

Use a workload description alongside each gameplay revision. Record the
active count, simultaneous arrivals and deaths, saved bodies, collision
parts, vertices, joints, contact limits and interaction ranges. Track
visual instances, passes, skinning, shadows and memory separately. The
current 45 shapes are one asset's measured input. A shared system must
not assume that count.

| Question | Hold fixed | Compare and decide |
|---|---|---|
| Is the shared owner costly? | Engine, world, player inputs and schedules | Measure the empty host, then admitted, active and retiring populations. Keep the whole step. The empty case is a diagnostic floor and cannot qualify an encounter. |
| Is the visual representation costly? | The same gameplay definition, camera path, visible quality and population | Compare the current view with a compatible alternative. Count CPU and GPU work, uploads, changes of detail and release. Require identical gameplay and visual review. |
| Is the gameplay definition too costly? | The same authority, encounter obligations and world | Compare a separately approved definition with a declared complexity budget. Inspect its actual behavior, cold admission, burst, steady work, service draws and disposal. Different outcomes require a new reference. |

A failure describes that definition on that implementation and hardware.
It does not establish a universal asset limit. Keep the original regression
fixture and the [content standard](MODDING_PERFORMANCE_STANDARD.md).
Never silently reduce density, interaction range, collision fidelity or visible
quality. No automatic new variant or route comparison follows a failure.

### Collision ownership

Use the [collision design](RUNTIME_M2_COLLISION_DESIGN.md) for the
replacement. One gameplay pose feeds three narrowly defined readers.
The movement capsule owns locomotion, the anatomical surface answers
attacks and targeting, and articulated bodies resolve obstruction,
support and impacts. The host owns all three. Clients can predict
their own motor where coverage matches and draw local secondary motion.
They receive events and relevant corrections, never authority over a hit.

The [stock comparison](RUNTIME_M2_FALLEN_TRIAL.md) closed the
33-piece proposal. Retain the current physical definition and
record both safety failures. The 96 fewer pieces in an eight-actor
pile did not reduce the 65,528 input points or 112 joints.
Use the same world step and completion rules across actor types.
Keep character-specific contact rules out of the scheduler.

**First implementation gate passed locally.** The [authoritative hit
reader](RUNTIME_M2_HITS.md) matched the visible reference on all tested
poses and kept all 194 target hits when hidden. The original alone
applied effects in the shadow check. Separate paired runs covered real
damage with each reader. Registration, body geometry and order matched.
The reader stays disabled. The full step still misses 3 ms.

**Second gate stopped.** The [local implementations](RUNTIME_M2_CONTACT_IMPLEMENTATION.md)
preserve the original pose fit and ordered registration on the paired
checks. Construction covers an expanded world and a cut during handoff.
Registration reuses the authored joint descriptions. The unchanged M
control reached 82.121 mm of ankle separation at the far origin, beyond
the [80 mm limit](RUNTIME_M2_PHYSICAL_CONTACT.md#geometry-and-stability).
The [disabled support trials](RUNTIME_M2_JOINT_SAFETY.md) met the joint
limit there and on the ledge. The [joint solver test](RUNTIME_M2_JOINT_LOADS.md)
held all measured gaps under 80 mm. The elevated pile remained awake
with severe floor penetration. The ground pile lost coverage as one
head woke. The [coupled solver](RUNTIME_M2_JOINT_CONTACT.md) completed
both rooms, handled seven partial steps and held the measured peak
to 20.002 mm. Its hand penetrated the torso and ground-pile cost rose.
The [articulated follow-up](RUNTIME_M2_ARTICULATED_CONTACT.md)
handled partial wakes but opened a wrist to 101.585 mm in the drop
and failed exact ground replay. **Close the custom solver work.**
Verify the full reference before continuing the candidate comparisons. A combined
comparison and the [integrated gate](RUNTIME_M2_COLLISION_DESIGN.md#implementation-order-inside-m2)
remain closed.
The historical M2.4 and M2.5 paths below remain regression references.

### Stock physics boundary

Retain Steam Godot 4.7.2 and its bundled Jolt. Neither the game,
dedicated server nor exports should depend on modified engine code.
The temporary builds answered a safety question. They earned no
runtime budget. Keep the fixtures and rejected implementations offline.

| Owner | Responsibility |
|---|---|
| TerraForest world | Decide which interactions affect play, which actors enter a tick and when a result becomes authoritative. Own content limits, hit queries, equipment, recovery, saves and replication. |
| Public Godot APIs and bundled Jolt | Register the authored shapes and joints. Own broad phase, contacts, impulses, joint limits, sleep, island scheduling and completion. Read actual completed state through the existing game boundary. |
| Views | Animate and select detail independently. Send gameplay events and corrections through the world. Never let a cosmetic limb change a hit, obstruction, support, wake or save. |

**M2.4 decision.** Follow the
[workload](RUNTIME_M2_WORKLOAD.md) and [physical contract](RUNTIME_M2_PHYSICAL_CONTACT.md).
Keep the original rig until a stock-engine replacement meets the same interactions or the
maintainer approves a changed interaction. A fixed driver, cosmetic
limb or lower concurrency changes the contract if any reader can tell.
The rejected primitive rig changed damage and saves. Do not revive it
by switching visual detail. For a new game-side design, demonstrate
the safety cases, then cost the whole workload before using the last
attempt. With the present content and rules the gate stays closed.

## Runtime structure and engineering rules

The [decision record](RUNTIME_DECISIONS.md#state-and-execution) sets the
ownership rules. The [technical review](RUNTIME_WORLD_REVIEW.md#which-standard-techniques-fit)
records where the patterns came from. This plan applies them to the
current game. The implementation is partial. An established algorithm
does not by itself guarantee timing, determinism or correct integration.

```text
World context and fixed physics clock
  └─ World host and domain state (identity, commands, ordered turns)
       ├─ Controller (input, behavior, motion, death and its exact pose)
       │    └─ Collision preparation (private data, bounded workers)
       │         └─ World thread (shape resources, bodies and joints)
       │              └─ Jolt (first solve, contacts and wake)
       ├─ Save / restore (persistent identity, publish or cancel once)
       └─ Presentation (consumes published state, may be replaced)
Engine boundary → consume results → release retiring generations
```

This shows responsibility and data flow. Real callbacks retain their
engine order. Required work, publication and teardown all count. The
[world context](../addons/tf_runtime/engine/world_context.gd) and
[world host](../demo/world.gd) exist in ordinary play. Under the local
switch a resident driver receives actual Godot physics frames. It has
yet to replace the other domains' callbacks. The controller still owns
the movement equations. The clock, gameplay services and engine scheduler
have separate responsibilities.

| Established pattern | TerraForest implementation | Observable test or remaining gap |
|---|---|---|
| [Fixed time step](https://gafferongames.com/post/fix_your_timestep/) | World context runs a 60 Hz base, 30 Hz authority and higher vehicle demand. | Count each due turn at the physics boundary. The 60 Hz resident fixture leaves combined authority, catch-up and 120 Hz coverage open. |
| Single writer and finite state machine | `resident_step.hpp` validates transitions for one world, actor and generation. A slot identifies one lifetime. Ownership survives view replacement. | Reject duplicate turns, stale leases and early release. Test canceled death, saved replacement and disposal. Only enrolled residents use this owner today. |
| Separate simulation and presentation | `resident_driver.gd` finishes ordered actor work before `resident_presentation.gd` applies changed views. | [Independent views](RUNTIME_M2_PRESENTATION.md) matched the original gameplay histories. Full visual quality and frame costs remain open. |
| [Linear blend skinning](https://github.khronos.org/glTF-Tutorials/gltfTutorial/gltfTutorial_020_Skins.html) and convex collision | Apply ordered weighted bone transforms to the current mesh samples. Separate torso and pelvis membership and hand segments at admission. Use the existing [convex cloud rule](../addons/world_runtime/native/convex_cloud.hpp) and Jolt for hulls. | Compare exact point streams and attachment order, margins, constraints, first solve and downstream events. New poses still carry expensive per-pose hull work. |
| [Parallel work with a join](https://docs.godotengine.org/en/4.7/classes/class_workerthreadpool.html) | The world snapshots immutable inputs, assigns disjoint outputs and joins the jobs before publication. Keep the scene and physics API on the world thread under the current [threading settings](https://docs.godotengine.org/en/4.7/tutorials/performance/thread_safe_apis.html). | Bound reservations and concurrency, account for the entire wait, reject stale input, fall back on the same tick and drain every consumer. A diagnostic involving physics calls on workers is excluded from the game design. |
| Explicit completion and retirement | Hold identity until the corresponding process or next physics signal and actual disposal. | The enclosing interval is measured. Individual engine server and scheduler waits remain unresolved under M2.6. |

**How to decide on a change.** Before editing a hot path, identify its
owner, immutable and changing inputs, first reader, deadline, legal
transitions, capacity, failure path and release point. State which
dependency changes and what falsifies the design. Compare against two
unchanged controls and account for the work in its new location. For a
timing proposal, first calculate what would remain if the targeted
interval cost zero. If any step already fails that optimistic bound,
the proposal cannot be a complete solution. Record component gains
separately. Never approve a design by adding savings from different
captures. The [delivery order](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
and [final comparison gate](#before-the-last-attempt) still apply.

## World step

**M2.6, 20 December.** The [shared host test](RUNTIME_M2_SHARED_STEP.md)
covers the player, two actor stores, a resident, dropped inventory and
vehicle demand. The context owns the clock and a single turn per engine
tick. Each domain keeps its own identity, movement and integration.
Only publish a completed tick after required readers accept it. Enforce
this once per host. Avoid another actor registry or a replacement solver.
The local signal-based implementation increased empty host cost.
It stays disabled. Keep the independent request tracking comparison
separate. No route credit.

**Applied locally.** In ordinary play the [world](../demo/world.gd)
calls the domain hosts and individual character nodes advance in scene
callbacks. Under the debug switch `--tf-world-residents`, the existing
[resident host](../addons/characters/runtime/zombie_world.gd) binds the
same characters to one native `WorldStep`. It disables each enrolled
node's independent turn, resolves the current identity and drives
the real [controller](../addons/characters/runtime/zombie.gd) in order.
The controller still owns the motion equations and the simulation rig.

Death is immediately visible. The owner pins a pose revision and applies
it at the original deferred point. The [save host](../addons/player_runtime/corpse_loot.gd)
can cancel hidden preparation or publish a completed body exactly once.
Release waits for the enclosing engine boundary and checks object disposal.
The adapter accepts either the next physics signal or the process signal.
It cannot attest to individual server returns or worker joins.

The [game integration check](RUNTIME_M2_INTEGRATION.md#resident-lifecycle-in-the-game)
exercises the original controller, store and Jolt. It also removes and
replaces a separate draw layer while the skeleton and source meshes stay
resident for collision sampling. The [offline replay](DEVELOPMENT_RETENTION.md#deterministic-simulation-2026-12-16)
uses the same C++ owner for controlled lifecycle failures. Keep both local.
Original joint construction remains mandatory on this path after the
deferred version changed the first solved pose and save bytes.

## One simulation, one publication order

1. **Decide who is due.** Use the [world context](../addons/tf_runtime/engine/world_context.gd)
   for the 60 Hz base, 30 Hz authority callbacks and 120 Hz vehicle demand.
   Open one interval per physics signal, even during catch-up. Track the
   draw opportunity separately. Resolve persistent identity in each domain
   store. A work item carries world epoch, identity, generation, source
   revision, due tick and sequence. Never persist a local slot.
   Validate local and remote commands at their assigned turn. Determine
   gameplay relevance from all players, interaction reach, contact and
   pending events. A camera cull cannot suspend an encounter.
2. **Prepare and admit.** Bind known definitions and reserve private work
   before first use. Check capacity across incoming, active and retiring
   generations. Preserve saved-body service, eligibility, ordered admission,
   the original dormant transforms and registration for R4. In the new
   definition reserve unbound resources instead. Never predict a future
   death pose. A depleted reserve still owes the exact required result.
   Private workers may prepare immutable data. Only the owner commits it.
   Cancel stale work, drain its reservation and charge its disposal.
3. **Run ordered turns.** Keep the [world host](../demo/world.gd) in order.
   Service saved bodies first. Scan transfers and retirements in reverse.
   Preserve awareness, navigation, steering, interest, spacing and population
   order, other callbacks and the final scheduled turn after removal.
   Batch only independent reads. Evaluate gameplay animation and movement at
   the turn, integrate once and expose effects to the next reader. At death,
   pin the actual pose and membership. Validate again at the original deferred
   handoff. The owner installs exact shapes, sets all transforms before
   restoring constraints and applies the impulse once. Charge edits and
   fallback. The view can disappear without canceling this obligation.
4. **Complete the tick.** Include scene work, servers, waits, contact
   selection, first reader, wake and disposal. Keep each catch-up tick
   accountable. Publish the completed revision. Release a generation only
   after its final reader. Carry later jobs by identity to their actual
   consumer. Count overlapping wall intervals once. Charge probes and all
   unassigned time. Never sum worker CPU as wall time. Never publish a stale
   or incomplete packet as a fresh result. Sorting a clipped subset cannot
   recover a lost contact.
5. **Consume independently.** Draw from published state at the local view
   rate. Send compact root motion, actions and changed state by relevance.
   Preserve reliable events. Keep visual detail local. The [existing sender](RUNTIME_DECISIONS.md#network-boundary-for-characters)
   still sends changed nearby corpse poses. Measure that separately before
   claiming a network saving.

Keep [exact registration and contact delivery](#reusable-collision-decision) for R4.
Reject the use of repeated poses to cover first use. A cache miss must
still meet the original deadline. Do not rely on faster actor callbacks to
bound the [separate scene and server costs](#before-the-last-attempt).
New original code uses 0BSD and original assets use CC0. No new dependency
or engine fork is part of this plan.

## M2 build order

Use one end-to-end implementation under the [interactive limb decision](RUNTIME_DECISIONS.md#m2-architecture-for-interactive-limbs).
These are dependencies within M2. No new attempts or variant sweep.
The [earlier tests](#first-component) remain regression evidence.

| Order | Change in the game | Stop at the first unmet condition |
|---|---|---|
| 1 · Host and cost boundary | Reuse the world clock. Guard the real host once per engine tick. Preallocate timing records. Track changes to static model collision by identity and revision. Separate deep snapshots from timing. | Require exact work counters, event and state witnesses, no extra idle turn and no uncharged time through completion. Account for all five [survey residuals](RUNTIME_DECISIONS.md#evidence-for-this-decision). If the unchanged surrounding work alone exceeds 3 ms, resolve that owner first. |
| 2 · Living population | Use ordered domain batches, a capsule, gameplay pose and hit data independent of views. Remove dormant fallen registration only in the new definition. | Verify original movement and action timing before the first physical change. Reproduce the nearby replacement at tick 36 and overlap recovery at 192–223, then prove equal per-turn results, with natural and fixed service. Include camera removal and all 194 target hits. |
| 3 · Physical handoff and recovery | Bind the authored shapes at the due transition. Keep actual pose and velocity, cuts, ordered activation, last readers, restore calendar and wake. | Verify all retained interaction cases, both piles, joint gaps below 80 mm, walk-over, visible alignment, search, partial wake and save/reopen. Require an explicit accepted reference for any changed outcome. Keep old saves and R4 tests intact. |
| 4 · Complete correction | Measure one frozen revision from admission through actual release on stock Steam. Include first use, pressure, mixed events, cancellation and catch-up. | Require all [entry conditions](#before-the-last-attempt). Charge the whole engine interval and unresolved work. Every step ≤3 ms, preparation ≤750 µs per draw, no late result, backlog or unknown margin. |

**Step 1 remains open, 20 December.** [The live clock](#live-world-clock) now guards
all three hosts. The following earlier trials include additional changes
that remain outside the game.

**Earlier host trials.** The [first guard](RUNTIME_M2_BOUNDARY.md)
rejected duplicate deliveries but cost more on an empty world. The
[revised clock and collision pass](RUNTIME_M2_PUBLICATION.md) reduced
empty CPU cycles in ten pairs and model time in five pressure pairs.
Eight of 960 trial steps missed 3 ms. In two small-world steps the time
outside both changed components exceeded 3 ms before inspection.

The [scene and terrain trial](RUNTIME_M2_HANDOFF.md) then measured
one owner through engine completion. All 960 main and 240 changed-floor
trial steps fit 3 ms. Under pressure the first host update and the
first host update after the floor changed cost less in all five pairs.
Callback and completion costs remained mixed. Two due publications in
one draw took 885.6 µs against 750 µs.

The [collision publication redesign](RUNTIME_M2_DRAW.md) kept both
turns and cut their median combined cost including commands from
775.2 to 374.2 µs. With both measured planners, that draw peaked at
426.4 µs. Keep the gain locally. Planning alone took 894 µs on first
use elsewhere. The edit and population change on turns 43/44 shared
813.2 µs. The slowest full step took 3,044 µs.

The [shared preparation check](RUNTIME_M2_PREPARATION.md) added guest
selection and planning, actor requests and admission across publishers.
All ten terrain and population overlaps fit, peaking at 588.6 µs.
First use still missed four times in ten, reaching 1,008.9 µs.
Moving all selection and setup earlier would leave just 0.1 µs on
that draw, even ignoring live dependencies. Separately, small turn
16 took 3,133.6 µs through inspection, including only 81.4 µs of
charged preparation.

The [first-use and engine check](RUNTIME_M2_FIRST_TURN.md) tested
shared support queries, detached collision bodies and stock serial
avoidance together. Required service matched. Keep the planner local,
use ordinary registration as the baseline and leave avoidance defaults
alone. Pressure registration rose from 830 to 1,015 µs across 179
bodies. The redesigned runs missed 11 draws and five complete turns.
Four of five pressure starts exceeded the combined 1,500 µs capacity
of admission and first use. On turn 93, removing all preparation and
time through the last avoidance answer would still leave 3,234.2 µs
before inspection.

The [population ownership check](RUNTIME_M2_RESOURCES.md) preserved
four logical slots per pool. Only selected actors occupied the physics
space. Pressure preparation on the first live draw fell from 823.9
to 729.0 µs across five pairs. The combined admission and first-use
cost remained mixed. Eight redesigned draws missed 750 µs. Small
turn 25 spent 3,507 µs after the navigation flush marker before the
next physics signal. The separate nearby references disagreed from
turn 36. Keep the trials disabled. Require repeatable nearby movement,
a reduction including setup and release, and a measured change after
that marker before advancing. Both original routes remain open.

The [ordered map check](RUNTIME_M2_ORDERED.md) reproduced the earlier
turn-36 failure by reversing two agents on 35. Ordering preserved all
recorded movement. A separate live route could still be one turn late.
Time through the last avoidance callback fell in every pair. The later
engine interval remained mixed and the old turn-25 spike did not recur
on either side. Both ordered 3 ms misses were on first use. Six draws
missed 750 µs. Keep step 1 open. Separate route availability from
response order, account for the remaining host time and require direct
evidence of any change to work or blocking after the marker.

**Return rule.** A passing graph check proves the design counts only.
Keep the final comparison closed while any row lacks evidence. A changed
gameplay definition cannot silently replace the established reference
or rescue a failed comparison.

Keep the earlier [spacing](RUNTIME_SPACING.md), [decision](RUNTIME_ACTOR_DECISIONS.md)
and [registration](#ordered-rig-registration) implementations local and
disabled. Do not combine savings from separate captures.

### Live world clock

Commit `0094508f` fixes a duplicate request in the [game](../demo/world.gd),
[hosted world](../addons/world_runtime/game_authority.gd) and
[dedicated server](../addons/world_runtime/dedicated_main.gd).
The [clock](../addons/tf_runtime/engine/world_context.gd) admits a live
physics frame before expiring demands or accounting for time. Closing
during a callback cancels further dispatch. Tools retain manual substeps.
Rate requests use each object's lifetime ID. Only expiry copies the keys.

Run `py -3 -B tools/run_godot_check.py world_clock --headless --require "WORLD_CLOCK passed"`
from TerraForest. The [test](../tests/world_clock.gd) covers recursion,
duplicates, expiry, fractional time, bounded catch-up and shutdown.

A second call on turn 97 moved the population count from 93 to 95 on
`7ca88a45`. It now reaches 94. The duplicate server request delivered a
13th tick after twelve, or a seventh after six plus a half interval.
The counts now stay at twelve and six. The checks used no network connection or saved world.

Two unchanged controls and five alternating pairs on stock Steam 4.7.2
in Legion Quiet Mode measured 4,096 accepted turns per row per run.
All delivered 2,048 authority ticks in order. Values are medians of run
means. Cycles exclude the measured empty bracket. Time includes dispatch.

| Rate owners | Main cycles per turn, old → new | µs per turn, old → new | Absolute control difference, µs |
|---:|---:|---:|---:|
| 0 | 4,631 → 3,413 | 2.217 → 1.685 | 0.107 |
| 2 | 6,364 → 4,306 | 3.071 → 2.071 | 0.806 |
| 128 | 111,410 → 19,486 | 46.028 → 8.239 | 0.755 |

Cycles decreased in all pairs. With two requests one elapsed pair rose
0.116 µs within control variation. At capacity, 128 weak references
became zero and live allocation above the empty roster fell from 123,796
to 10,644 bytes. No live object growth over the turn blocks. Peak process
working sets ranged from 131.66 to 132.07 MB. Engine peak memory
was 77,217 bytes higher with the new script in separate processes.
The same-process lifetime test kept its peak unchanged. No draw or GPU work.

In the 96-turn scene two natural histories differed from the first control.
Replaying ten planning units on turn 1 or three on turn 43 reproduced each
history on both clocks. With twelve available, both matched the first
control. All six final stores agreed. This checks clock equivalence under
equal service. The live planner's deadline can still change its grant.
The test used separated lanes and local debug libraries. Nearby replacement,
the full 3 ms step and both routes remain open.

Local evidence uses `reports/retained_artifacts/turn-20261220T<time>Z.archive.json`.
Each archive holds the exact test inputs, hashes, command and logs. Controls
`210027827426` and `210033907021` precede the ten paired captures from
`210048458941` through `210134021484`. Lifetime `211246019160`, servers
`210440965860` and `210448830252`, scene controls `210226484900` and
`210245420455`, differing histories `210308985041` and `211046870127`,
matched replays `210716268120`, `210728944639`, `210931578879`,
`210942720975`, `211152171534` and `211204204765`. Excluded the
shared-process scene comparison `210800534632` because its ending control
differed from its starting control. The reported comparisons used fresh processes.

## M2.4 collision readiness

**Decision, 16 December.** Bind the resident's collision inputs when the
real host configures it. Resolve the changing skin once on the current
death pose. Prepare the complete set of independent convex shapes before
the first one is installed. There is no pose cache or prediction. The
ordinary character and the M2.3 switch remain available as controls.
Add `--tf-collision-readiness` alongside `--tf-world-residents` in a
debug build to select this path.

| Owner | Work and boundary |
|---|---|
| World | Own a bounded recipe for the admitted rig, scratch space and a private inactive query space. Charge creation and destruction. Never insert a body or step that space. |
| Admission | Use the existing anatomy's CPU geometry. Compile skin bindings, torso and pelvis membership and ordered hand segments. Prepare the rest resources before registration. Keep every original body, collision layer and authored joint in order. |
| Controller | Record the actual pose, velocity, impulse and logical death in the existing order. The deferred delivery is still due before the same first solve. |
| Preparation | Check generation, source and rig, then use one snapshot of bone transforms, morph weights and mesh transforms. Jobs own disjoint point streams. The world thread joins once, sets the resource points and issues each query in sequence to request its Jolt hull. No worker may read a scene node or call physics APIs. |
| Publication | Validate the entire packet before touching collision children. Install in original order. Use the existing simulator, transforms, joints and impulse. A stale input, unavailable slot or unsupported model takes the full original path before publication. A withdrawn actor publishes nothing. |
| Retirement | Release the packet and its inputs at the owning boundary. Keep published shapes alive through their real consumers. No outstanding task, transferred ownership or retained actor at teardown. |

**Work limits.** One world can have one geometry group in flight. Its
width is one quarter of the logical processor count, rounded down and
clamped to one through three. That gives three on the reference laptop.
The world reserves one set of resources per seat up to a limit of 16.
The two-seat fixture exercises withdrawal and arrival at capacity.
Charge the entire join, including delays from other pool users. The
existing engine worker count, affinity and power policy stay unchanged.

**Thread ownership.** The current settings require a conservative
boundary for [physics access](https://docs.godotengine.org/en/4.7/tutorials/performance/thread_safe_apis.html#physics).
The thread that opens the private space runs each query, including rest
preparation. Workers only compute positions and point clouds. The earlier
experiments with worker physics queries are archived as diagnostics. They
are excluded from the runtime design and from any expected time saving.

**Component check.** Use Steam 4.7.2 on AC in Quiet Mode, full original
Jolt settings and the protected 60 Hz headless host. Run the unchanged
M2.3 path twice before the candidate. Keep the two residents, three view
changes, death at 112, suspend, wake, release, cancellation and natural
restore. Add unfamiliar poses, overlapping demand and a changed rig.
Compare ordered point bytes, margins, transforms, constraints, velocities,
contacts, events, saved bytes and restored states. Record the first
difference against **each** control. Keep every miss. Account for startup,
admission, due work, joins, first solve, drain, main and worker CPU,
allocation counts or explicit proxies and peaks. A successful query alone
does not establish that the hull was built. Measure real installation.

Stop at the component boundary on a behavior change or an overrun. Fix
implementation defects against the same contract. No scored comparison,
power change, normal enablement or inference of 3 ms from an inner timer.
M2.4 still requires the whole cold step to fit with unchanged results.
The [full gate](#before-the-last-attempt) also covers all other workloads.

**Local result.** The [component and streamed-world checks](RUNTIME_M2_INTEGRATION.md#collision-readiness-in-the-game)
confirmed exact initial collision without a pose hit. With all physics
calls on the owner thread, first use took 10.2296 ms and two admissions
took 22.8752 ms. The real world also showed one head hull above 3 ms.
Post-wake contact differences and admission cost prevent promotion.
Preserve the implementation locally with the existing controller as
the fallback. End this component here until a replacement accounts for
the entire first solve, admission and overlapping deaths.

## M2.5 restore, suspend and wake

**Contract, 16 December.** One world owns a hidden restore from its request
through publication or cancellation. The persistent record owns identity,
missing parts and exact save bytes. The controller owns the existing pose
math and physical transfer. The world owns availability transitions, the
generation, service order and the result of each completed physics step.
Change these boundaries together, behind `--tf-resident-recovery` on the
existing debug resident path. Leave the other lifetimes as controls.

| Boundary | Invariant to implement and test |
|---|---|
| Request | Preserve the poll, distance, terrain, active and pending limits. Bind one immutable admission record and generation. No visible, lootable or colliding partial actor. |
| Prepare | Check eligibility on every eligible physics tick, including after this draw's work was spent. One cooperative slice per process frame. Progress by named, bounded units, with the original 750 µs target. Measure every overrun. A worker race or elapsed time cannot select publication. |
| Publish or cancel | Revalidate the identity, source, pose, anatomy and world before the single physical transfer. No extra death, first impulse, hidden solve or reuse before release. On invalidation destroy private work and allow a fresh generation to compete normally. |
| Suspend and wake | Own the original ordered body modes and both velocities for this generation. Duplicate availability notifications have no effect. Wake only surviving members in the same world. Preserve joints, deferred order, detached parts and actual rest behavior. |
| Contacts | Observe all candidates before a four-entry report can lose information. Retain the raw order and multiplicity. Identify the other body and shapes. Bound storage and expose saturation explicitly. Test the actual consumer, including support, player interaction and return to rest. |
| Release | Keep the actor and each observation tied to one world, generation and physics step. Drain old results at the same disposal boundary as the actor. |

**Finite check.** Use the M2.4 implementation twice as the unchanged
control. Separately observe the complete contact input twice, with the
same positive reporting policy and a larger observation buffer. Run the
new path twice. Keep Steam 4.7.2, Jolt, AC, Legion Quiet Mode, the real
controller and native store, and the same fixed 60 Hz headless workload.
Check all live steps, save bytes, support loss, cancellation, replacement,
first handoff, activation, suspended and resumed movement, every contact
and disposal. Keep direct stage, CPU, operation and memory evidence.
Exercise the real streamed world separately.

**Stop.** Require the same ordered results, service and first visible
ticks against both controls as well as deterministic reruns. If the
controls conflict, keep the disagreement explicit. Never select one of
them, truncate evidence, normalize a capped sample or reschedule a first
contact to create parity. Distinguish a stable game protocol from the
original raw engine observations. Correct implementation defects against
this same contract. Stop at this component on unresolved parity or cost.
No tuning sweep, normal enablement, M2.6 work or scored comparison.
The [full gate](#before-the-last-attempt) still applies.

**Result, 17 December.** [Implemented and checked locally](RUNTIME_M2_RECOVERY.md).
One hidden owner, exact source and pose checks, a typed velocity record
and bounded contact delivery now run in the game. Both runs produced
the same 73 preparation operations, first visible step 75 and ordered
records. The original controls appeared at 59 and 71 and differ on
contact selection. The new path retained every measured input and
resolved three real terrain seams. It still changes the original raw
reports and misses the preparation allowance. The ordinary game keeps
its current behavior. No scored comparison or time credit.

### M2.5 decision on timing and selection

**17 December.** Supersede two ambiguous outputs for the opt-in resident
game only. Retain the timing and contact differences above as migration
evidence. The new reference is defined before running the implementation.
The other invariants, the 750 µs limit, the 3 ms whole-step gate and the
last comparison stay in force.

* **One publication appointment.** Admission is tick zero. Each subsequent
  distinct eligible 60 Hz simulation tick authorizes one service operation.
  Unavailable time pauses the clock. A catch-up tick counts and a second
  callback in the same tick does not. Recheck safety before every grant.
  A draw, worker completion or elapsed time cannot select publication.
  Reserve 24 configuration ticks, one pose tick, one per surviving proxy
  (16 per hand, one for each other body including pelvis), two extra for
  the head and one commit tick. Use the saved anatomy at admission. A
  complete standard rig therefore becomes visible, searchable and
  physical together on tick **73** after admission. Hold early work hidden.
  An invalid or late result cannot publish under that generation. Reoffer
  from the store. A missed appointment fails the check. Measure each tick
  and all service in a draw, including catch-up.
* **One contact input.** Preserve every occurrence from the completed
  positive-width member reports. Use the previous validated solve for
  support and rest, in its world, generation and surviving membership.
  Keep immediate force integration on the current solve. Impacts, player
  loads and island edges reduce over every valid candidate. Lowest
  qualifying collider point wins support. Break equal heights by skeleton
  index, then the existing exact contact key and terrain patch identity.
  Keep equal duplicates, exclude process handles from precedence and
  reject partial or ambiguous packets. A missing fresh result cannot
  settle a body. Detached groups keep their independent lifetime.
* **Decide once.** Compare two unchanged M2.5 runs with two authoritative
  runs on the fixed workload. Independently derive appointments and
  support choices, permute candidates, test pauses, cancellation, stale
  generations, severing, catch-up and extra draws. Check the streamed
  game, player interactions, release and ordinary controls. Any unrelated
  difference, cost regression or missed budget blocks adoption. No tuning
  sweep, M2.6, normal enablement or scored run.

**Result.** [The authoritative implementation](RUNTIME_M2_AUTHORITY.md)
passed the timing and contact checks locally. This supersedes the
requirement to reproduce contradictory control choices for the two
named observables only. Keep the two original controls, test the actual
downstream consumers and continue to compare all other outcomes.
The preparation and complete step budgets failed. Stay at M2.5 with
the new implementation disabled and the last comparison reserved.

### First use through engine completion

The [implemented first-use contract](RUNTIME_M2_FIRST_USE.md) connects
the world supply, original registration sequence, pose worker queue
and first reader. This is the common dependency of 2.2–2.6. Compare the
[measured costs](RUNTIME_M2_FIRST_COSTS.md) for admission, death,
catch-up and final disposal together. Earlier conflicting reports are
retained. The first-use component preserves the M2.5 rules. It does
not establish full engine attribution on the saved routes. Keep 2.7
and the final comparison closed.

### Reusable collision decision

The [reusable library](RUNTIME_M2_RIG_LIBRARY.md) was tested as a
separate collision rule with the maintainer's permission. Its first
solve omits the contacts between the thighs. Reapplying the original
active shapes after the new placement still changes motion. Keep the
exact registration sequence and the prior controller as the reference.

The [model-only comparison](RUNTIME_M2_RIG_COSTS.md) preserves the
checked behavior. Setup of the 13-actor cohort in the second room fell
from 41.678 / 41.219 to 28.958 / 30.709 ms. Steady work did not show
a reliable gain. Neither path meets the service and step budgets.
Keep both local. Return only with a correction covering the
[three owners](RUNTIME_M2_RIG_LIBRARY.md#complexity-and-return-boundary)
and the existing [whole-step gate](#before-the-last-attempt).

### View independence in the game

**Matched in the headless fixture.** Four protected runs used M with the
same game, native build, inputs and timing rules. Two unchanged controls
used the original draw layer. One hid the lead model and attached no draw
instances. One hid it and put a box and a billboard on separate layers.
The test swapped the two meshes at offsets 40, 96, 112 and 133.
Offset 112 falls after death capture and before activation. Offset 133
is wake. Each run removes the display holder at 56 and replaces it at 80.
Only the lead display varies. Its original source meshes, animation and
simulation skeleton remain available to physics.

| Display | Replacement instances | Raw live offsets | Raw reload offsets | Turns sampled | Physical records | Save bytes |
|---|---|---|---|---|---|---|
| original | 40 | None | None | 160 | 96 | 1328 |
| original | 40 | None | 0–5 | 160 | 96 | 1328 |
| hidden | 0 | 134–142 | 0–5 | 160 | 96 | 1328 |
| split | 2 | None | 6–8 | 160 | 96 | 1328 |

Compare the listed direct server report hashes with the first control.
They vary even on unchanged reloads. The game consumes complete ordered
packets. Those bytes, the sampled registration, motion, support decisions
and save match in all four runs and against the prior M reference. The
96 records cover 48 live observations from death, 12 after reload and 36
across the separate burst, edit and replacement cases. The later cases
use their original displays. Keep the direct differences visible.
A new consumer depending on raw enumeration has no equivalence proof.

This earlier placeholder check exercises display replacement inside one process.
The [subsequent check](RUNTIME_M2_PRESENTATION.md) covers a second character,
two cameras, a distant observer and the real game scene. Neither check covers
two network peers, production LOD assets, billboard quality, removal of
the source rig or whole-game frame time. No performance comparison in this table.
The [view receipts](DEVELOPMENT_RETENTION.md#resident-view-independence-2026-12-17)
and the cost tables below share one offline verification command.

### Original content and stopping decision

**Stop at the current evidence.** The same actor definition ran with and
without shared model preparation. F and M match on the fixed and crowded
histories. They use the same art and the same view sequence. Only these
earlier cost captures are used below.

| Recorded work or conditional screen | Pair 1 | Pair 2 |
|---|---|---|
| Second room, 13 actors with F (ms) | 41.678 | 41.219 |
| Second room, 13 actors with M (ms) | 28.958 | 30.709 |
| Cold pair, complete step (ms) | 20.156 | 26.674 |
| Single death, complete step (ms) | 10.235 | 11.340 |
| Single death, construction of 45 shapes (ms) | 7.251 | 8.054 |
| Slowest shape then installation and activation (ms) | 3.624 | 3.925 |
| Two deaths, complete step (ms) | 19.330 | 19.773 |
| Two deaths with free shape construction (ms) | 4.055 | 4.401 |
| Fixed steps over 3 ms / all | 10 / 302 | 12 / 302 |
| Crowded steps over 3 ms / all | 286 / 1180 | 567 / 1180 |
| Of those, steady loaded steps over 3 ms / steady | 109 / 288 | 137 / 288 |
| Largest saved-body service draw in the crowd (µs) | 1274 | 2068 |

Only the first row uses F. All other rows use M. The first two rows time
setup outside the steady window. Each column uses its own observations.
The 288 steady steps with six restored bodies form a subset of the 1,180
crowd steps. Do not count them twice. The original measurements include
the [CPU, allocation, memory and downstream checks](RUNTIME_M2_RIG_COSTS.md#reading-the-measurements).

Two checks explain why this content trial stops.

* For one death, keep only the slowest single shape, ordered installation
  and subsequent activation at their measured costs. Even granting free
  work everywhere else leaves a miss in each run. Parallel work on the
  other 44 shapes alone cannot resolve it.
* For simultaneous deaths, subtract the construction of all 90 shapes
  once from that same complete step. Keep installation, activation, other
  work, observers and handoff charged. Both remainders miss too.

These are conditional calculations on the current implementation.
They cannot predict a new asset or engine. Visual substitutions cannot
take credit for a physics operation they leave in place. The
[steady split](RUNTIME_M2_RIG_COSTS.md#steady-loaded-steps-by-cost-outside-and-inside-the-actors)
and [engine limits](#before-the-last-attempt) also remain independent
obligations. There is no basis to claim that replacing this rig alone
will make the game meet its target.

From `TerraForest`, run
`python -B tools/analyze_resident_rig.py --original-step --check` to verify
the retained evidence and this table offline. Add `--require-pass` for exit
2 on the blocked timing gates. The [reproduction commands](RUNTIME_M2_RIG_COSTS.md#reproduce)
keep M available through `rig-model` and `rig-dense-model`.

## First component

The [ordinary fixed-cost measurements](RUNTIME_SIMULATION_FIXED_COSTS.md#where-the-restore-time-went)
put **33.126 and 40.029 ms** into installing shapes across six saved bodies.
These are totals across restorations. Settlement tick 1990 had 3.129 ms of
saved-body service. Its precise record was never identified. This work tests
a repeatable contributor without claiming it explains that entire tick.

**Implemented locally, disabled.** Only the test harness can create a prepared
body. It primes the same resident model, removes the unrelated pursuit roster
and restores the original six records on the existing flat supports. Each
case starts in a fresh protected headless Steam process. Both paths use
the same save, anatomy, staged configuration, pose restoration and Jolt
activation. The test substitutes the constructor for the prepared body at
admission. Admission timing cannot establish a saving.

* The hidden owner prepares a single-use packet after pose restore. It takes
  up to 64 shapes, 16,384 points, 1,023 per shape and 64 KiB of identity
  data. It binds the admission and revision to the record, anatomy, skeleton,
  pose and offsets. It checks ordered vertex bytes, groups, margins and
  solver bias again at consumption. A mismatch invalidates the remainder.
  This first implementation has no shared cache or persistent entry.
* Build real Godot resources on the caller thread. Query each once in an
  inactive, empty private space with zero mask. Free the space before live
  attachment. Never query the active space to warm a resource. Charge both
  space operations, sampling, duplicate non-hand resources, checking,
  transfer and disposal. Empty query results alone earn no credit.
* Each record occupies 96 ticks. Admit at offset 0, stage configuration by
  29, restore at 30, reserve 31 for the preparation rehearsal on B or a
  matched gap on A, start single-shape service at 32 and activate at 95.
  Keep a 32-tick tail. This puts a measurable price on doing preparation
  earlier. It **does not** authorize that burst in a 750 µs live slice.
* Verify all 81 physical bones, 246 shapes including 176 hand segments,
  32,788 points, joint types, offsets, collision filters and all six saved
  geometry hashes. Compare every tick's transforms, velocities and sleep
  flags. Charge activation, physics through the process signal, the following
  ticks and disposal. A hash of body states cannot certify the full contact
  manifold, a natural restore schedule or a gameplay route.

Two unchanged controls set the noise floor. Freeze five alternating pairs
(A/B, B/A, A/B, B/A, A/B). For all 246 live fits require each paired reduction
in caller cycles and elapsed time to exceed the larger of counter resolution
and absolute control spread in that measure. Report preparation, activation,
downstream work and memory separately. No averaging away an adverse pair.
Stop for mismatched work or motion. No FPS comparison, clock tuning or retry.

### Result and decision

**Reject the private-space warm-up.** All 12 processes matched all six
geometry hashes and the detailed shape and motion checks over 608 ticks each.
**0 of 5 pairs** cleared both thresholds. For the same six restores the median
live fit rose from **48.126 to 55.363 ms**. The median for preparation, fitting
and activation combined rose from **53.462 to 100.881 ms**. Every pair used
more caller cycles on live fits alone. All 30 experimental preparation slots
exceeded 750 µs. The worst was **10.588 ms**. These are isolated costs,
independent of FPS. [See the pairs and limits](#component-evidence).

Keep ordinary restoration active. Preserve the local packet, rejection checks
and reference fixture. The extra sampling, per-slice checks and warming were
all paid. The installation counter itself did not show a reliable reduction.
These data cannot separate an internal engine rebuild from other attachment
costs. Do not retry with a different threshold or subtract preparation.

## Physics ownership

**Keep both prototypes disabled.** The first version removed inactive
bodies and changed later contacts. The [ordered version](#ordered-rig-registration)
keeps the bodies, defers joints and matches every measured movement block.
Rig setup improved in five pairs. That revision changed the first solved
pose. The [combined version](RUNTIME_M2_INTEGRATION.md#live-first-use)
corrected it. Later contacts and complete cost still block adoption.
Keep the whole 3,014 µs interval at settlement tick 2360 charged.

The original owner gives each resident rig a generation, actor, simulator,
world and physics space. Its 15 zero-layer, zero-mask bones keep their
nodes, shapes and joint definitions but stay out of the space while the
animation controls them. The movement body remains live. Before first
physical use, validate the entire rig, then attach once in bone order.
Reject stale generations and release borrowed references on exit. Saved
rigs use the ordinary path. The probe exercises death, freeze, wake and
retirement. Other cases such as severing, reparenting and network
ownership remain unqualified.

Treat body order as observable through retirement and later reuse. At
step 196, removing masked bodies reversed the player and neighbor in
the overlap query. Recovery moved the actor despite identical steering.
Keep the [original stopped pair](#physics-ownership-evidence) and the
[correction](#ordered-rig-registration) reproducible. Require physical
first-use parity before adoption.

## Before the last attempt

The [retained calibration](RUNTIME_M2_INTEGRATION.md#complete-cost-and-stopping-decision)
gives three independent reasons to reject the current dependencies.

* With installation made free on paper, the three live activations still
  cost **3.328, 3.018 and 3.623 ms** before transfer or the rest of the world.
* Six steps exceed 3 ms in scene completion and the server handoff alone.
  Their maximum is **4.1432 ms**. The actor path also exceeds 3 ms by
  itself on 131 steps. Reducing either side alone leaves a failing step.
* The new schedule repeats in the fixture but differs from natural delivery.
  The two controls also disagree on 26 contact reports through wake.
  The new and old miss counts cover different workloads.

The [earlier combined result](RUNTIME_M2_INTEGRATION.md#what-this-means-for-the-game)
keeps all 10,831 recorded walking steps and 8,112 earlier arena steps charged.
The prototype leaves 13 misses even if its own host and body callback
intervals are free. The first-use repair also requires a bounded same-tick
collision fit, and the unchanged controls must agree through wake.
The [original first-use discrepancy](#first-physical-use) below describes
the earlier joint deferral experiment.

Use the [retained whole-step calculation](RUNTIME_SIMULATION_DESIGN.md#return-to-the-three-original-overruns).
This table is a **conditional screen** in µs. It assumes eightfold faster
actor work, free probes, unchanged other callbacks and no improvement to
the smaller of the two remaining intervals. No component has earned those
assumptions. Restore every probe and actual cost in the final calculation.

| Route and tick | Interval still to bound | Recorded | At most under those assumptions |
| --- | --- | ---: | ---: |
| Settlement 1990 | Physics servers and handoff after saved-body service | 2,646 | 1,479 |
| Settlement 2360 | Physics servers and handoff | 3,014 | 1,390.625 |
| Apartments 3010 | Scene completion including retirement | 2,364 | 2,044 |
| Settlement 2170 | Scene completion during catch-up | 3,847 | 1,051.875 |
| Apartments 2530 | Scene completion | 3,169 | 1,816.875 |

Keep the [Steam actor witness](RUNTIME_ACTOR_DIVERGENCE.md) as the identity
check. The observer build diverged. No transfer of job times across engines,
rounding of actor state or subtraction of unproven waits. Match inputs and
outputs before using an interval. Keep the entire unexplained remainder.

**Release condition for the comparison.** Supply a measured bound on the
complete due work at each retained tick. Include first contacts, cancellation,
pressure and subsequent drainage. Resolve the 3,014 µs interval that exceeds
the budget by itself. Show an unchanged reference, a single frozen correction
and comparable conditions on AC in Quiet Mode. Hold engine, driver, native
inputs, save, quality and cache state fixed. GPU clock max/min must be ≤1.10
within each rendered run and between paired medians. A missing bound, unstable
control, stale result or backlog stops entry.

Only then enter the [last M2 round](RUNTIME_SIMULATION_STEP.md#round-one-protocol)
by explicit decision. Two unchanged controls, five alternating short pairs,
then three full-quality pairs per route for instrumented and ordinary play
separately. Check fixed and natural service, save/reload, wake and all
authority and vehicle obligations. Report p95, p99, maximum, worst margin
and misses across every step. **Zero steps over 3,000 µs on both routes.**
A valid miss or broken invariant ends the round. One invalid capture can be
replaced under the existing rules. No third attempt.

## After M2

| Milestone | Implementation and finite exit |
| --- | --- |
| M3 · Rendering and streaming | First retain native slots and changed ranges per pass. Check membership, picking, the consuming draw and two successors. Then test one street and editable shore through reversal, edits and retirement. Share the 1,000 µs optional budget per draw across owners. Keep streamed occlusion off and prepare all town names independently of the display cap. Both routes at current content need ≥100 FPS uncapped and every frame ≤10 ms. Two comparisons with at most one correction each. |
| M4 · Content and connected play | Use one native owner per family, namespaced package data and per-peer selection. Check two art sets, a data-only pack, lifecycle and solo plus host and two guests. Zero inactive work. Measure separate and combined 1×, 2× and 4× loads. At 2× require every frame to satisfy `elapsed_us * 61 <= 800000`, retaining 20% headroom. At 4× report first exhaustion and recovery. One matrix and at most one correction. |
| M5 · Qualification | Lock one release build. Recheck all scenarios, first use, catch-up, two computers and human review. Measure uncapped, cap61 and normal 60 Hz VSync separately. Require `elapsed_us * 61 <= 1000000` for every supported uncapped frame and zero game-caused presentation misses on a suitable display. One campaign, no tuning. |

The [milestone contract](RUNTIME_MILESTONES.md#how-a-round-ends) governs all
comparisons. The plan changes no gameplay defaults, resource caps or licenses.

## Component evidence

Each row sums the work on **six restores**. Times are milliseconds. Mcycles
means millions of main-thread CPU cycles. Total includes preparation,
fitting and publication. It excludes configuration, the rest of the physics
step and final release. The service wrapper differs at construction, and
the number of configuration calls varied from 24 to 28. Both paths completed
246 live fit calls and six publications at the same offsets.

<!-- shapes:controls -->
| Unchanged | Fit ms | Fit Mcycles | Prepare ms | Publish ms | Total ms |
| --- | --- | --- | --- | --- | --- |
| A1 | 44.252 | 109.579 | 0.023 | 5.441 | 49.716 |
| A2 | 51.864 | 122.989 | 0.024 | 5.129 | 57.017 |
<!-- /shapes:controls -->

The unchanged spread was **7.612 ms and 13,410,250 cycles**. Use raw counters
for the strict comparison. Pair labels give execution order. Values always
show A (unchanged) first, B (prepared) second.

<!-- shapes:comparison -->
| Pair | Fit ms A / B | Fit Mcycles A / B | Prepare ms A / B | Publish ms A / B | Total ms A / B | Fit clears both |
| --- | --- | --- | --- | --- | --- | --- |
| 1 AB | 48.285 / 55.363 | 109.828 / 133.784 | 0.022 / 39.809 | 5.155 / 5.709 | 53.462 / 100.881 | No |
| 2 BA | 57.785 / 56.410 | 121.118 / 139.256 | 0.022 / 45.005 | 6.150 / 5.399 | 63.958 / 106.814 | No |
| 3 AB | 46.783 / 54.295 | 115.823 / 132.016 | 0.030 / 41.003 | 5.932 / 4.998 | 52.745 / 100.296 | No |
| 4 BA | 48.126 / 50.175 | 115.384 / 124.201 | 0.024 / 42.324 | 5.848 / 4.625 | 53.998 / 97.124 | No |
| 5 AB | 44.998 / 62.024 | 111.784 / 138.214 | 0.021 / 45.852 | 5.279 / 5.403 | 50.298 / 113.279 | No |
<!-- /shapes:comparison -->

<!-- shapes:summary -->
| Median of five measurements per side | A | B |
| --- | --- | --- |
| Shape installation inside fit, ms | 33.606 | 34.509 |
| Hand attachment inside installation, ms | 14.798 | 15.554 |
| Live fit, ms | 48.126 | 55.363 |
| Live fit, million caller cycles | 115.384 | 133.784 |
| Prepare, fit and publish, ms | 53.462 | 100.881 |
| Prepare, fit and publish, million caller cycles | 128.365 | 246.445 |
| Slowest preparation slot per run, ms | 0.005 | 8.378 |
| Preparation over 0.750 ms, slots | 0 | 6 |
| Remainder on activation and next two ticks, ms | 8.628 | 8.080 |
| Worker pool across the 608 sampled windows, million cycles | 411.041 | 412.833 |
| Scene release call, ms | 2.690 | 2.768 |
| Net objects across the three stages | 422 | 428 |
| Net nodes across the three stages | 165 | 165 |
| Net engine memory across the three stages, KiB | 2,448.754 | 2,464.293 |
| Engine high water, MiB | 144.693 | 144.693 |
| Process peak working set sampled, MiB | 216.148 | 216.074 |
| Private bytes after two settling ticks, MiB | 200.914 | 201.344 |
<!-- /shapes:summary -->

The activation remainder covers 18 intervals from the end of the service
call to the process signal, including meter work. Its direction varied by
pair. The 12 observed workers cover wider windows, including synchronization.
Those counts cannot assign an individual engine job. The Windows CPU-time
counter is coarse. Elapsed time and caller cycles are primary. The offline
report includes CPU time, switches, worker windows and service peaks.
Headless work has no GPU pass. Object, node and engine byte deltas are net
changes. Short-lived allocations may escape them. Memory after two ticks
does not establish long-term residency.

### Reproduce

From `TerraForest/`, verify the saved measurements without launching Godot.

```text
python -B tools/analyze_pose_shape_transfer.py --check
python -B tools/analyze_pose_shape_transfer.py --json
```

The [reader](../tools/analyze_pose_shape_transfer.py) binds the 12 receipts
and console hashes to the original Steam inputs and the local
[retained prototype](DEVELOPMENT_RETENTION.md#saved-pose-transfer-2026-12-16).
The packet, harness and launch script remain uncommitted. These are the
original commands for the isolated component, given a matching local checkout.
A fresh reproduction uses its own two new control IDs. No route is launched.

```text
python -B tools/run_pose_shape_transfer.py controls
python -B tools/run_pose_shape_transfer.py pairs --controls 20261216T160521348788Z 20261216T160543757748Z
```

Four setup checks were excluded before timing. The first two lacked reference
geometry. Loading the resident model first and restoring the original
admission path recovered it. Reusing the engine process gave different
motion on activation. Replacing the world in process produced a headless
scenario error and two unchanged cases differed at tick 98. Fresh processes
removed this confound on the pinned fixture. No failed pair was replaced.

## Physics ownership evidence

The [historical survey](RUNTIME_SIMULATION_ATTRIBUTION.md#architecture-decision)
at settlement tick 2360, frame 2902, measured 9,867 µs for the step.
Across two static-model groups it recorded **zero** selection queries,
body builds, evictions, shape builds or reuses. The 13-resident roster
did not change. There was no observed static registration to eliminate
on that tick. The survey did not log every actor RID or record individual
wait intervals. It cannot be replayed as a complete engine snapshot.

**Measurement scope.** Use the [Steam fixture](RUNTIME_SIMULATION_FIXED_COSTS.md#2360-physics-and-handoff)
with six sleeping saved rigs (loaded) and without them (bare). Offsets
12, 96 and 170 are the only three per block with the recorded workload
of 13 actors, 20 slide contacts, six route units, seven movement decisions,
14 rays and seven sweeps. Matching counts do not identify the original
poses, scene or worker schedule. The old 3,014 µs spike did not recur at
these offsets. Compare setup separately from each subsequent step.

Two unchanged controls and a frozen five-pair sequence used fresh,
protected headless Steam processes on AC in Legion Quiet Mode. A is ordinary
registration. B uses the owner. Stop on the first changed movement block,
with no replacement for that result. For each measure both elapsed time and
main-thread cycles must improve by more than their respective control
spreads or one counter unit, whichever is larger, in every pair.

### Registration

Before and after each selected step, the 13 movement bodies stayed in
the space. The same 195 inactive bone identities, 195 shapes and 182 joint
definitions were tracked within each cohort. Registered inactive bodies
went from 195 to zero per cohort. These are membership snapshots. They
cannot count transient server calls between observations.

<!-- rig:setup -->
| Two setups | Attach ms | Attach Mcycles | Rig ms | Rig Mcycles | Admission ms | Release ms | Objects | Nodes | Net MiB | Peak private MiB |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Control 1 | 2.6344 | 6.506 | 36.7862 | 75.343 | 106.6483 | 11.6754 | 2158 | 2054 | 12.20 | 242.28 |
| Control 2 | 2.9999 | 7.389 | 32.4086 | 80.470 | 101.7454 | 10.9630 | 2158 | 2054 | 12.20 | 240.79 |
| A · ordinary | 2.7016 | 6.726 | 30.9716 | 77.053 | 99.2804 | 8.6115 | 2158 | 2054 | 12.20 | 241.96 |
| B · owned | 2.0239 | 5.024 | 24.3001 | 60.239 | 85.7418 | 8.1195 | 2184 | 2054 | 11.72 | 243.23 |
<!-- /rig:setup -->

Rows sum two 13-resident setups. Attachment covers adding 390 bone nodes
to their simulators. It is included in rig construction, which in turn is
inside admission. Release is the separate stage disposal call. Mcycles are
millions of caller cycles. Net objects, nodes and engine memory were
sampled across admissions. Process peak private memory covers the entire
run. The owner added 26 objects. Transient allocations may escape net counts.

### Execution and handoff

<!-- rig:detail -->
| Block | Offset | Window µs A / B | Main cycles A / B | Whole step µs A / B |
| --- | --- | --- | --- | --- |
| loaded | 12 | 131.9 / 117.2 | 329477 / 292655 | 4195.5 / 2275.2 |
| loaded | 96 | 169.0 / 160.1 | 393974 / 399809 | 2622.7 / 2695.4 |
| loaded | 170 | 169.9 / 143.6 | 382122 / 152351 | 3131.1 / 3009.9 |
| bare | 12 | 142.5 / 179.9 | 356145 / 449144 | 2661.2 / 2676.3 |
| bare | 96 | 213.0 / 130.4 | 490006 / 306398 | 5385.2 / 6853.8 |
| bare | 170 | 155.5 / 107.4 | 349801 / 268284 | 3372.8 / 2464.8 |
<!-- /rig:detail -->

<!-- rig:focus -->
| Six observations | Window µs | Main cycles | Switches | Pool Mcycles | Through physics µs | Handoff µs | Worst step µs | Over 3 ms |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Control 1 | 890.9 | 1629094 | 12 | 8.185 | 331.3–818.0 | 72.9–559.6 | 3237.1 | 2 |
| Control 2 | 950.2 | 1537333 | 13 | 9.770 | 374.5–884.7 | 65.5–575.7 | 5738.9 | 4 |
| A · ordinary | 981.8 | 2301525 | 8 | 10.012 | 403.7–907.5 | 74.3–578.1 | 5385.2 | 4 |
| B · owned | 838.6 | 1868641 | 3 | 7.476 | 365.5–794.7 | 43.9–473.1 | 6853.8 | 2 |
<!-- /rig:focus -->

The six windows sum the final scene marker through the next process signal.
The last two columns concern the whole measured steps. Main cycles fell by
432,884 and elapsed time by 143.2 µs **in aggregate** in the stopped pair.
The control spreads were 91,761 cycles and 59.3 µs. B used more main cycles
than either unchanged control. One window got longer, and B's worst whole
step rose to 6,853.8 µs. Two of its six steps exceeded 3,000 µs.

The [clock bounds](RUNTIME_SERVER_BOUNDS.md#bounding-a-recorded-window)
use the current frame and next profiler flush, with no delay injection.
Each through-physics range and its handoff complement describe the same
time. The possible A minus B handoff difference spans **−398.8 to +534.2 µs**.
Its sign is unresolved. Switches, wider pool samples and job totals do not
measure blocking. The original 448 µs sum of job names cannot be subtracted
from wall time. Coarse CPU time, worker samples and memory are available in
the offline output. No GPU work or FPS qualification was tested.

### Why the pair stopped

The first 192 steps of each block matched the original live and saved
motion hashes and work counts. This prefix was defined in the earlier
fixture. The live hashes first differ in **192–223** in both blocks.
The saved rigs still match. Counts expose differences later than hashes.
Offsets below are local to each block, including the subsequent 12-actor
cleanup test. All later output remains in the receipts.

<!-- rig:changes -->
| Block | Ticks with changed counts | First tick | Contacts A / B | Guard decisions A / B | Rays A / B | Sweeps A / B |
| --- | --- | --- | --- | --- | --- | --- |
| loaded | 17 | 262 | 20 / 21 | 8 / 8 | 16 / 16 | 8 / 8 |
| bare | 3 | 280 | 23 / 22 | 11 / 10 | 22 / 20 | 11 / 10 |
| cleanup | 136 | 213 | 15 / 16 | 3 / 4 | 6 / 8 | 3 / 4 |
<!-- /rig:changes -->

A separate activation check was already blocked. After the ordinary
time-budgeted restore, the two unchanged controls first differed at
activation offset 4 and accumulated 1,201 and 1,164 contact samples.
Moving activation ahead of the replay changed saved geometry from the
reference and the unchanged wake samples differed at offsets 21–27.
Exclude both reordered controls. Preserve the original two controls for
the independent movement blocks that completed before the variable work.
Retain all first-use failures. For one rig in the stopped pair the
immediate handoff cost 1.9 versus 141.6 µs. First use through the process
signal took 18.7497 versus 19.9938 ms. No first-use improvement is claimed.

### Verify the ownership result

From `TerraForest/`, [read the retained evidence](../tools/analyze_physics_ownership.py)
without starting the engine.

```text
python -B tools/analyze_physics_ownership.py --check
python -B tools/analyze_physics_ownership.py --json
```

The [local source archive](DEVELOPMENT_RETENTION.md#physics-ownership-2026-12-16)
includes the measured scripts and control variants. The local launcher now
reads the serialized profiler receipt directly, as the measurement wrapper
did. Only its postprocessing changed. To reproduce the component on the
same pinned inputs, run the safety check, then the control command. Use the
two fresh IDs in order for the movement comparison. These commands do not
qualify first use or invoke a route.

```text
python -B tools/run_physics_ownership.py check
python -B tools/measure_rig_registration.py
python -B tools/measure_rig_registration.py --controls FIRST_ID SECOND_ID
```

## Ordered rig registration

**Movement and contact parity restored.** Keep the same bodies in the
physics space, in the same order. Wait until the sampled death pose is
available to create the joints. This cut median rig setup time by 50.8%
on the local fixture. It retains the setup saving while giving up the
zero-body result. It did not establish faster synchronization. Its
[first-use discrepancy](#first-physical-use) prompted the later
[transfer repair](RUNTIME_M2_INTEGRATION.md#live-first-use).

### First changed movement

Use zero-based block offsets and resident slots. The original owner
removed all 195 inactive bone bodies. In the loaded and bare rooms the
first change was the return from actor 11's native movement call at step
196. All recorded input fields matched, including velocity (0, −0.1, 0)
in m/s. The actor had no requested horizontal movement. The player and
actor 9 both overlapped its capsule. The query returned them in reversed
order when the bodies were absent. Even the next cleanup group, which used
ordinary registration, saw a different result.

<!-- motion:first -->
| Block | Step | Slot | Original overlap order | With bodies removed | Position Δ mm | Floor point Δ mm | Later steps with changed work |
| --- | --- | --- | --- | --- | --- | --- | --- |
| loaded | 196 | 11 | player → 9 | 9 → player | 0.562566 | 0.561676 | 17 |
| bare | 196 | 11 | player → 9 | 9 → player | 0.562566 | 0.561676 | 3 |
| cleanup | 208 | 10 | player → 8 | 8 → player | 1.940705 | 1.938662 | 136 |
<!-- /motion:first -->

Each headless trace recorded 3,978 observations over steps 190–223 in
the three blocks. These cover every movement entry and return, the shared
inputs and all final slide contacts in engine order. Reconstructing the
192–223 live hashes gives the exact six hashes from the stopped pair.
A second diagnostic repeated the inputs with two read-only motion tests at
each divergence. The initial overlap list reversed. The reported collision
list can have its own order. A zero-displacement test returned the same
travel bytes as the actual slide on each side. The original velocity test
also matched each side's floor normal and point. This isolates penetration
recovery. The traces do not expose the engine's internal traversal.

### What changed

The local ordered owner keeps the character and 15 masked bone bodies
per actor. It retains generation, world, simulator and body checks through
retirement. Each cohort keeps 195 shapes and 182 authored joint definitions.
B skips the 182 rest-pose joints that the death path clears before fitting.
The existing activation code creates the physical joints against the
sampled pose. The two setups avoid 364 provisional joints. No changes
to steering, solver settings, masks or contact ordering were made.

The corrected and ordinary traces match on all 3,978 observations and all
three probes. With tracing off, the two unchanged controls and five
alternating pairs matched every fixed block and per-step work count,
including 288 loaded, 288 bare and 384 cleanup steps. All 156 later work
discrepancies disappeared. The timed restore also matched live motion and
final saved geometry. Its variable restoration schedule remains unpaired.

### Registration time

A is ordinary registration. B is ordered binding with deferred constraints.
Each row covers two setups of 13 actors. The three nested clocks cover
attaching 390 nodes, building the rigs and admitting the actors.
Release is separate. The medians exclude both controls.

<!-- motion:typical -->
| Median | Rig ms | µs per rig | Rig Mcycles | Coarse CPU ms | Admission ms | Admission Mcycles | 576 steps ms | 576 steps Mcycles |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | 29.0827 | 1118.57 | 68.417 | 31.2500 | 89.3449 | 209.966 | 1601.62 | 3623.312 |
| B | 14.3063 | 550.24 | 33.750 | 0.0000 | 70.3788 | 169.212 | 1565.96 | 3531.227 |
<!-- /motion:typical -->

Mcycles are millions of main-thread cycles. The coarse CPU counter moves
in 15.625 ms increments here. A zero median in that column still includes
actual work. Use cycles and elapsed time together. The 576 steps follow
admission and exclude the separate 384-step cleanup block.

<!-- motion:score -->
| Scope | Noise ms | Noise Mcycles | Saved ms | Saved Mcycles | Pairs clearing both |
| --- | --- | --- | --- | --- | --- |
| Build rig | 1.8667 | 7.117 | 10.4688 to 20.4511 | 31.213 to 50.625 | 5/5 |
| Attach bodies | 0.4877 | 0.601 | -3.3547 to 1.8073 | -0.065 to 2.935 | 2/5 |
| Six windows | 0.1572 | 0.250 | -0.4330 to 1.5330 | -0.287 to 0.222 | 0/5 |
| Two 192-step prefixes | 16.0176 | 13.483 | -3.2376 to 6.2737 | -11.233 to 15.001 | 0/5 |
<!-- /motion:score -->

Use the original scoring rule. In each pair subtract B from A in both
counters. Each difference must exceed the absolute spread of the controls
or one counter unit, whichever is larger. Rig setup saved 403–787 µs per
actor on average within each pair. The attachment call alone is mixed.
Keep the slow samples. The six windows match the recorded work counts
for settlement tick 2360. These measurements provide no reliable reduction
for the historical 3,014 µs window.

<!-- motion:costs -->
| Run | Rig ms | Rig Mcycles | Attach ms | Attach Mcycles | Admission ms | Release ms | Objects | Nodes | Net MiB | Peak private MiB |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Control 1 | 31.5089 | 73.863 | 2.7559 | 6.193 | 97.4795 | 10.3047 | 2158 | 2054 | 12.20 | 242.13 |
| Control 2 | 29.6422 | 66.746 | 2.2682 | 5.592 | 89.5854 | 10.4176 | 2158 | 2054 | 12.20 | 242.71 |
| 1 · A | 29.0827 | 66.941 | 2.2755 | 5.652 | 96.9162 | 9.1544 | 2158 | 2054 | 12.20 | 243.21 |
| 1 · B | 12.7872 | 31.698 | 2.0376 | 5.028 | 65.9646 | 7.8712 | 2184 | 2054 | 11.63 | 243.36 |
| 2 · B | 16.9631 | 33.750 | 5.5376 | 5.450 | 74.5708 | 8.2269 | 2184 | 2054 | 11.63 | 242.85 |
| 2 · A | 28.2454 | 64.963 | 2.1829 | 5.436 | 89.3449 | 9.2636 | 2158 | 2054 | 12.20 | 241.98 |
| 3 · A | 27.5891 | 68.417 | 2.2670 | 5.596 | 85.7683 | 10.5609 | 2158 | 2054 | 12.20 | 243.32 |
| 3 · B | 17.1203 | 35.058 | 3.4390 | 5.660 | 76.7405 | 7.7676 | 2184 | 2054 | 11.63 | 243.89 |
| 4 · B | 14.3063 | 35.184 | 2.3616 | 5.566 | 70.3788 | 8.3900 | 2184 | 2054 | 11.63 | 243.36 |
| 4 · A | 34.7574 | 85.809 | 3.2918 | 8.501 | 109.9068 | 11.3793 | 2158 | 2054 | 12.20 | 242.64 |
| 5 · A | 30.7819 | 74.037 | 3.7918 | 6.853 | 85.7260 | 8.2854 | 2158 | 2054 | 12.20 | 242.59 |
| 5 · B | 12.5138 | 31.041 | 1.9845 | 4.934 | 64.0648 | 8.0979 | 2184 | 2054 | 11.63 | 243.57 |
<!-- /motion:costs -->

Objects, nodes and engine memory are net changes during admission.
B adds one owner object per rig and lowers net engine memory by about
0.57 MiB across 26 actors. Short-lived allocations may escape these
counts. Peak private memory covers the process. The offline output also
includes working set, coarse CPU, switches, worker samples and cleanup.
This headless test measured no GPU work.

<!-- motion:later -->
| Run | Six windows ms | Six Mcycles | Over 3 ms of 6 | Worst of 576 µs | Over 3 ms of 576 | First use ms | Contact samples | First changed state |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Control 1 | 1.0625 | 1.973 | 0 | 15949.5 | 164 | 13.3020 | 1208 | — |
| Control 2 | 0.9053 | 1.722 | 2 | 7115.3 | 100 | 14.4168 | 1192 | 3 |
| 1 · A | 1.4213 | 1.679 | 3 | 7744.4 | 125 | 11.3114 | 1192 | 3 |
| 1 · B | 1.0383 | 1.966 | 2 | 8269.3 | 109 | 11.6364 | 1141 | 0 |
| 2 · B | 0.9935 | 1.618 | 2 | 8568.3 | 133 | 12.4152 | 1321 | 0 |
| 2 · A | 2.5265 | 1.450 | 2 | 7873.8 | 138 | 11.8475 | 1192 | 3 |
| 3 · A | 0.8680 | 1.847 | 2 | 9402.6 | 128 | 13.9102 | 1208 | — |
| 3 · B | 1.3010 | 2.001 | 3 | 6871.6 | 84 | 11.2857 | 1141 | 0 |
| 4 · B | 0.9579 | 1.881 | 2 | 9764.1 | 107 | 11.4753 | 1368 | 0 |
| 4 · A | 1.1400 | 2.103 | 3 | 11171.3 | 202 | 16.1816 | 1208 | 21 |
| 5 · A | 0.8313 | 1.791 | 3 | 11856.1 | 73 | 11.6107 | 1192 | 3 |
| 5 · B | 0.7916 | 1.581 | 1 | 6815.9 | 53 | 15.0865 | 1205 | 0 |
<!-- /motion:later -->

The six windows run from the final scene marker through the next process
signal. Misses and maxima use complete steps. Activation is a separate
one-actor check after the variable restore. Its time includes the handoff
through the process signal. The last column compares 48 successive
physical states with control 1. A dash means exact agreement.

### First physical use

The two timed controls first differed at sample 3. Every B run already
differed at sample 0. A separate follow-up held the replay order fixed
and sampled the 15 bones at four points. Its two ordinary controls agreed.
After removing the disposable joints the fitted shapes, observed bindings,
14 final joint specifications, first two contact samples, orientation and
velocities matched. Three positions differed after the first physics step.

<!-- motion:activation -->
| First solve | Axis | Original m | Deferred m | Difference mm |
| --- | --- | --- | --- | --- |
| Physical_Hips | x | 0.00231306883506 | 0.00231306976639 | 9.31323e-07 |
| Physical_Head | x | 0.00959003902972 | 0.00959003809839 | -9.31323e-07 |
| Physical_RightFoot | y | 0.0754736736417 | 0.0754736512899 | -2.23517e-05 |
<!-- /motion:activation -->

Both follow-up controls counted 1,192 contacts over 48 samples. B counted
1,205. Keep exact comparisons. Before using this implementation, preserve
the first solved pose and reproduce the full contact sequence in stable
controls through freeze, wake and disposal. Account for all first-use work.
Keep both local versions disabled. No changes to normal gameplay, no route
comparison and no credit against the 3 ms limit.

### Reproduce the ordered comparison

From `TerraForest/`, [verify the retained results](../tools/analyze_rig_motion.py)
without starting the engine. See [retention](DEVELOPMENT_RETENTION.md#ordered-rig-registration-2026-12-16)
for the source and receipt archive.

```text
python -B tools/analyze_rig_motion.py --check
python -B tools/analyze_rig_motion.py --json
```

The local reproduction uses protected headless Steam processes on AC in
Legion Quiet Mode. The first three commands record the original split,
additional overlap queries, then the corrected trace. Use the two new
control IDs in order. The last command diagnoses first use independently.
A process pass only confirms capture integrity.

```text
python -B tools/run_rig_motion_parity.py trace
python -B tools/run_rig_contact_order.py trace
python -B tools/run_rig_ordered_binding.py trace
python -B tools/run_rig_ordered_binding.py controls
python -B tools/run_rig_ordered_binding.py pairs --controls FIRST_ID SECOND_ID
python -B tools/run_rig_first_contact.py audit
```

Original CC0-1.0 planning text based on the project's design records and
the local deterministic component measurements. AI-assisted.
