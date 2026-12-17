<!-- SPDX-License-Identifier: CC0-1.0 -->
# First physical use in the resident world

17 December 2026 · [Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap) ·
[Active rules](RUNTIME_M2_AUTHORITY.md) · [Final gate](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)

## Decision before implementation

Reopen the first-use dependency across M2.2–M2.6. Keep the Steam engine,
60 Hz simulation, Quiet Mode, original joints, all collision points, motion,
save format, wake rules and existing publication deadlines. Keep the
candidate local under a single additional switch. No changes to the
network protocol, asset licenses, world limits or ordinary defaults.

The two [previous measurements](RUNTIME_M2_AUTHORITY.md#cost-and-stopping-condition)
put two admissions at 19.5405 and 18.9345 ms and death at 11.2137 and
10.6371 ms. Removing even the whole 7.203 ms engine hull pass in the
[earlier cold test](RUNTIME_M2_INTEGRATION.md#reproduction-and-decision)
would leave 3.0266 ms on that sample. The historical server interval at
settlement tick 2360 alone was 3.014 ms. No individual change or sum of
savings from different captures justifies the remaining attempt.

### Ownership and deadlines

| Owner | Legal work before a request | Work required by the first reader |
|---|---|---|
| World supply | Prepare model inputs and a bounded reserve of unused, hidden configurations. No target, live slot, store ID, death pose, world collision or behavior. | Consume a fresh configuration once, after support and capacity succeed. Validate source and world. A shortage must take the exact cold path immediately. |
| Controller | Share immutable authored data. Keep per-actor pose, behavior, damage, and all mutable physics distinct. | Bind the supported transform and original ordered physics members. Expose one complete actor before its first due turn. Deferred spawns retain their staged contract. |
| Collision owner | Compile immutable skin and shape layout. Reserve private output. | Start work only at logical death on a frozen snapshot. Workers read data, never scenes or physics servers. Validate again at the original deferred handoff. Drain canceled and stale jobs. All shape creation and attachment stay on the owner thread. |
| Physics owner | Preserve the capsule, bone, joint and exception order. | Set exact transforms before restoring constraints. Deliver the impulse once. Keep simultaneous deaths in request order and use the exact same-tick fallback for an edit or exhausted capacity. |
| Completion owner | Track the world clock, generation and outstanding readers. | Account for the last actor, deferred activation, scene completion, deletion, servers, synchronization, solved record and actual disposal. Close at process or next physics entry in catch-up. Never treat a queued deletion or an idle worker as completion. |

Use model-local inputs to remove first-loader dependence. Compare both
cold and previously initialized geometry, including offsets and the
first solver result. Keep any difference against either reference
visible. No new gameplay geometry rule is authorized by this experiment.

### Finite acceptance test

1. Measure the unchanged M2.5 controller twice before changing the game.
   Record startup, paired admission, live movement, death, restore,
   suspension, first use and disposal. Add two simultaneous new poses,
   an edit between capture and handoff, cancellation, replacement and
   exhaustion. Exercise catch-up, empty and primed models and a streamed
   interaction. Never preload a future pose or identify a fixture in gameplay.
2. Run alternating controls and candidates on the same instrumented build.
   Check exact model and physics output, every due turn, first contact,
   complete ordered records, saved bytes and release. Separate preparation
   and activation from all enclosing intervals. Report whole wall times,
   main and pool CPU and cycles, operation counts, allocation observations,
   peak memory, waits, startup, fallback and drain. Charge overlap only once.
3. Require every runtime preparation interval within 750 µs and every
   complete step within 3 ms, with identical work and no carry past a
   deadline. Costs moved into startup, a reserve or later cleanup stay on
   the ledger. Repeat for correctness repairs only. Any miss, source
   discrepancy, unidentified cost or unproven reader blocks adoption.
   Keep the implementation and failures. No scored comparison, tuning
   sweep, rendered performance run or change to normal play.

## Implemented contract

**Status.** The opt-in first-use path is built and exercised in the game.
The [costs and replay](RUNTIME_M2_FIRST_COSTS.md) block adoption. Keep
the working version local. No changes to the attempt count or power plan.

A reserve entry has one consumer. A physical ticket has one generation
and one join. A first result has one due simulation tick. These are three
different lifetimes. Reserving one never satisfies the others.

| Phase | Sole owner | What can be observed | Failure or release |
|---|---|---|---|
| Prepare | World admission supply | At most two hidden never-used actors including any partial refill. No resident ID, target, navigation turn, world capsule or registered bone. | Revalidate model, world, display sources and membership. Reject stale entries. A miss takes the ordinary construction path. |
| Place | Spawn and population manager | Support succeeds before consumption. Resolve the world transform while the capsule is outside the space. The first real anatomy user chooses the existing shared fit. | Recheck support, interest and visibility on the deferred path. The population manager retains its admission decision. |
| Register | Character and ordered binding | Consume 15 unparented physics objects in the original sequence. Set CCD, shapes, offsets, 14 joints and neighbour exceptions through the existing character path. One admission binds one update owner. | Discard unconsumed bodies on tree exit. Each transferred body belongs to its simulator. Retired bodies never return to supply. |
| Capture | Collision owner | At logical death snapshot the actual pose, skin, membership and transforms. The immutable recipe has 12,082 source vertices and 12,136 selections. | Up to 16 seats with one outstanding worker group and a bounded FIFO. Cold execution stays available on exhaustion. |
| Deliver | World thread | Revalidate at the original deferred handoff. Join once. Start the next ready skin job before constructing this actor's hulls. Build and install all 45 convex shapes in order. | Join invalidated work before releasing its packet. A sever or replacement uses the complete synchronous fallback on that step. |
| Solve | Simulation owner | Arm the first reader at attachment, entry or wake. A held rig owes no fresh record until wake. A due solve must produce the whole readable record for this generation and tick. | A missing reader fails the check. Retirement before a solve counts as a withdrawal. The consumer cannot assign its own deadline. |
| Complete | World boundary | Accept the process signal or the next physics signal during catch-up. Check the actor, solver record, workers and retiring object identities. | Clear a retiring generation only after its node is gone. Destroy the world supply separately and charge that call. |

The new supply, binding, collision owner and first-solve rules are in the
local `addons/characters/runtime` files `resident_admission.gd`,
`resident_binding.gd`, `resident_collision.hpp`, `resident_first_use.hpp`
and `resident_world_binding.hpp`. The real host and controller use the
same placement and activation methods as the reference. The driver
requires the existing debug resident, collision, recovery and authority
switches plus `--tf-first-use`. No physical record goes onto the network.

### Why the reserve ends before registration

A first draft prepared the whole rig at the origin. Its admission looked
cheap, but the capsule was still at the origin in physics after the
character had moved to its spawn. The lead actor shifted by about 7 cm
on the first step. Fitting the shared rest shape at a different origin
also changed eight offsets and all 15 point clouds. Neither result was
accepted. The [retained stages](DEVELOPMENT_RETENTION.md#resident-first-use-2026-12-17)
preserve both defects.

The next version corrected movement and ordered contacts. It still
changed dormant server transforms before the first step and, later, on
deferred admission. The final rule is to allocate the body without a
parent or space and attach it at the real placement. Diagnostics verify
the original transforms before movement as well as after the solve.

* With an empty model, stop before anatomy. Prepare the visual inputs
  without replacing source meshes. No speculative loader can overwrite
  the first live or saved actor's reference frame.
* With a valid shared model, prepare through the material phase and stop
  before rig attachment. Reuse only the accepted revision. A source
  change invalidates stock. The first real fit remains placement-dependent.
* Refill cooperatively at most once per draw. Give foreground work
  priority. Include the measured cost of a single indivisible operation
  even if it runs past 750 µs. A shortage cannot move a required turn.

### Decision

Retain the ordered admission path. The two measured warm requests for
two actors took **4.504 and 4.664 ms** including completion. Both
corresponding controls exceeded 7.6 ms. Death and simultaneous activation
were slower in the paired runs. The extra setup, allocation and refill
costs remain on the ledger. The second streamed D control diverged
from its own reference after three matching observations. Keep both
the failed control and the matching candidates. Do not promote the
package.

A solution still needs to change **both** the same-tick construction path
and the rest of the step. The current game needs actual pose-dependent
hulls before its first contact. The remaining work is to establish a
compatible way to build those exact shapes, bind and solve them by that
deadline while the controller, registration, handoff and release fit in
the same budget. Require a measured bound on cold and exhausted supply,
two independent poses and the saved service path as well. If a
representation or timing change is necessary, record a separate gameplay
decision and its downstream equivalence tests before using it. No change
to collision detail, time of death, save bytes or contact precedence is
assumed here. The full route gate, including settlement tick 2360, stays
closed.

Original CC0-1.0 planning text and measurements, AI-assisted from the
maintainer's brief and the existing TerraForest project.
