<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Reusable collision geometry and first-use ownership

17 December 2026 · [Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap) ·
[Prior measurements](RUNTIME_M2_FIRST_COSTS.md) · [Final gate](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)

## Decision before implementation

Test one architectural change across creation, admission, death, recovery
and completion. The maintainer authorized a **disabled experiment** with
rigid bone-local geometry. Keep exact gameplay equivalence as a gate.
A different contact, motion, supported surface, gameplay decision or
saved byte needs explicit review. Authorization to test does not authorize
a change to ordinary play. Leave the existing controller and the earlier
opt-in implementations available. Add one debug switch, `--tf-rig-library`,
on top of [first use](RUNTIME_M2_FIRST_USE.md).

The measured two-actor admissions took 18.674–18.837 ms cold and
4.504–4.664 ms warm. Cooking fresh hulls cost 7.235–9.312 ms at one death
and 17.066–17.440 ms at two. Removing that whole interval leaves
4.040–5.866 ms in those same steps. Both the preparation model and the
transaction at first use have to change. The earlier settlement server
interval at tick 2360 stays open and charged independently.

### Design

| Lifetime | Owner and rule | Deadline and invalidation |
|---|---|---|
| Model revision | The world compiles one immutable library in the authored skeleton frame. Preserve the pelvis split, all 15 bodies, both 16-part hands, ordered proxies, margins, mass, CCD, neighbour exceptions and joint policy. Cook geometry on the owner thread. | Charge first compilation to world open. Hold resources until the last reader releases them. Reject a different source, skeleton, shape or world. Never use a future death, spawn position, store row or route to prepare a library. |
| Unclaimed configuration | A bounded supply builds the model, animation, body layout and physical resources out of the admission transaction. Every mutable controller, bone and node has a single owner. | Keep stock hidden, unavailable to gameplay and outside movement collision. Validate before transfer. Meter refill, unavailable stock, cancellation and release. A missed reservation must do the required work at the existing deadline. |
| Living generation | Grant only after support and capacity succeed. Publish at the host's decision. A capsule owns movement. A dormant rig must be inert. | Resolve the placed transform before the first movement. Keep target selection, route grants, damage, missing parts, identity and behaviour independent of picture lifetime. Never let a retired actor stand for a new identity. |
| Physical generation | At death validate the actual remaining membership. Commit transforms from that actor's exact sampled pose, then joint frames, velocities, impulse and recovery ownership. Bind immutable resources once. | No skin jobs or new hulls on the library path at death. Same logical event, ordered deferred delivery, solve and first reader. Validate edits after capture. Keep the original charged fallback on incompatible inputs. |
| Saved generation | The saved record owns pose, missing parts and eligibility. Use the same library for supported members. Keep a hidden generation until its original appointment. | Hold early completion. Cancel a late or stale result. Preserve the store format, freeze and wake rules, support precedence and solve obligation. |
| World step | One driver owns legal transitions and admits work. The native owner tracks generations through engine completion. | Charge registration, due turns, deferred work, waits, handoff, collection and actual retirement. No credit for queueing work. No cadence, power, network, GPU, physics setting or engine changes. |

### Finite test and stopping conditions

1. Run the prior F controller twice with identical inputs before runtime
   edits. Add observation outside the existing step clocks. Record body
   transforms, velocities, ordered contacts, support decisions and local
   point clouds. Preserve prior D and F evidence and the failed D stream.
2. On one pinned build alternate F and G twice. Include cold and warm
   pairs, fresh and simultaneous deaths, a cut after capture, cancellation
   and replacement at capacity, deferred population, supply pressure,
   save, restore, hold, wake and release. Check all complete steps and
   draw service. Include world open, drain, CPU cycles and time, memory,
   allocation observations and operation counts. Account for work moving
   into a different interval. No summing nested spans.
3. Replay the same archived save at 30, 60 and 120 presentation groups
   per second with and without a prior live admission. Exercise streamed
   contact with individual body and surface evidence at observations 0–4.
   Compare each control against itself and the earlier evidence. Locate
   the first divergence and follow it through the last reader. Keep
   unmatched work separate from equivalent-work cost comparisons.
4. Require exact authority, unchanged visible behaviour and saves, no
   outstanding readers, **750 µs per service draw** and **3,000 µs per
   complete step**, including pressure and fallback. Report every miss.
   Recheck ordinary play with the switch off. Keep improvements local
   and disabled on mixed results. Allow bounded repairs of demonstrated
   defects. No timing sweep, scored route, rendered run or retry for
   favourable noise. One of two M2 comparisons remains reserved until
   the complete solution passes the existing gate.

### Bounded separation check

The first disabled run changed the solved pairs and the saved record.
Keep that failure. Before making an adoption decision, run one additional
alternating series with the **original exact fit** after the new placement.
This is a test-only disconnection of the rig provider before handoff.
It uses the original synchronous path when no prepared ticket exists.
Record every disconnection, the first reader, all costs and any residual
differences from F. No new gameplay mode. Do not count this as an estimate
of the cost of a new exact fitter.

The crowded fixture fixes 13 living actors, then repeats with six saved
actors in the same world. Include all preparation, 288 steady turns, one
retirement per turn and a final drain. Keep the two original F controls.
The shared model program may also resolve the same named clips once,
with invalidation on a changed animation list. Preserve animation clocks,
movement, visibility and the individual players. Charge opening, all
13 admissions, all recovery service and the entire step. Require matching
work signatures before comparing the two independent steady intervals.

### Model-only control

When the separation repeated the original active shape bytes but changed
the first motion, stop treating the new registration as independent.
Retain that result. Check the smaller boundary once in each fixed and
crowded series. Keep the original F geometry, registration, joints,
worker tickets and handoff. Share only the immutable model inputs and
the original authored joint descriptions. Inspect all seven pre-activation
checkpoints and every later reader. Compare the program with F twice.
A win here cannot clear the geometry decision or the full-step gate.

## Implementation and decision

**Keep the M2.5 rule set and the exact F reference. Reject the new
package for adoption.** The [measured comparison](RUNTIME_M2_RIG_COSTS.md)
separates reusable model data, registration and the active collision
shape. This work uses the existing first-use boundary. No new milestone
or comparison was consumed.

| Mode | Admission and ownership | First contact |
|---|---|---|
| F | Earlier world supply of two never-used actors. Keep physical members unparented until the original placement. | Existing worker ticket, exact pose fit and ordered synchronous fallback. |
| M | F plus a per-world table of immutable model inputs. | Same registration, shapes and original worker ticket as F. |
| G | Model inputs plus two fully prepared configurations held outside the physics space. | One world-owned library of 45 convex shapes. Bind only the surviving members of the sampled pose. |
| E | Earlier diagnostic with prepared G placement. The fixture disconnects only the provider at handoff. | Synchronous exact fit. The control bypasses the ticket and compares the resulting bytes. |

### Ownership in the local game

* `resident_driver.gd` owns the world lifetime and chooses the debug
  components. `resident_model.gd` checks the default scene, geometry
  revision, material inputs and animation names. It freezes the shared
  behavior data. It never advances an animation. List changes remove
  a player's lookup table. The other players keep their original table.
  M reuses joint settings through the ordinary per-bone installation.
* `resident_rig_supply.gd` builds actors in the model frame. No actor is
  alive in the simulation until supported placement and admission.
  Stock holds at most two, counting partial work. Replenishment uses
  fixed configuration stages, at most one service call per draw.
  A shortage finishes the partial actor on the requesting tick or takes
  the normal direct path. The limit does not cover an arbitrary burst.
  Cancellation destroys the unused configuration.
* `resident_rig_library.hpp` compiles the ordered skin and part recipe
  in skeleton rest coordinates. All 13 single shapes and both sets of
  16 grip shapes have separate points, margin and ordering checks.
  The private-space queries finish expensive shape construction at
  world open. Sharing applies to these resources. A controller, body,
  collision node, live constraint, position or velocity is never shared.
  Recompute historical joint centres when a real placement first
  establishes a frame. Retain the rounded centres on that geometry
  revision. The first uncorrected run changed eight body offsets.
* `resident_rig_core.hpp` defines the ordered membership set. Capture
  the world generation, source revision and body identities at death.
  A later removal is legal only for the corresponding missing parts.
  The world checks the death generation, current members, original
  handles, local shape frames, margins, vertices and server state
  before activation. The handoff installs the current body poses,
  authored joint settings and velocities, then the original impulse.
  A rejected live binding pays for the exact fit on that tick. A saved
  generation cannot expose a partial rig.
* `zombie.gd` still owns the sampled pose and physical response.
  `resident_world_binding.hpp` connects it to the existing owner and
  calls the normal physics entry once per eligible actor. This restores
  the actor's real phase counters in the crowded test. The first version
  called the inner tick directly and the test rejected the missing
  observation. The invalid capture stays archived.
* Saved bodies do one member check per eligible grant and wait until
  the original appointment. A full record waits 32 grants. The existing
  owner still enforces cancel, publication, hold, wake and retirement.
  It consumes the first complete result at process entry or the next
  physics entry during catch-up. The same selection rule evaluates the
  previous complete contacts. Changing the contact set can change its answer.

### Complexity and return boundary

The local game diff against the previous retained F source is **928
added and 60 removed lines across 11 runtime files**. The four new
runtime files contribute 687 lines. The other seven integrate the
experiment with admission, the driver, geometry, registration and
handoff. The retained resident modules now total 3,993 lines, including
earlier work. These are source counts, without fixtures, tools or reports.
There is no new external dependency or replicated state. All diagnostic
poses and contact bytes remain local to the test process and receipts.

**Keep the smaller reusable boundary.** Loading the model once per
revision is independently testable. M preserves the exact outputs and
reduces the measured setup of a 13-actor cohort in the second room.
It fails the steady-work and complete-step delivery checks. Retain it
locally. Do not layer the rejected registration or rigid shapes into
the normal path.

| Remaining owner | Evidence needed to resume |
|---|---|
| Character and collision | Keep the exact original dormant registration, including server transforms. Match the first active pose, proxies, supports, contacts and saved bytes under simultaneous activation and replacement. If the geometry rule changes, obtain a separate gameplay decision and define the new reference first. |
| World schedule | Bound the full due actor set, the supported admission burst and the cold or depleted reserve. One completion deadline covers foreground work, preparation, engine handoff and release. A separate service budget still applies to every draw. |
| Engine and scene | Account for the measured tails in the crowded fixture and all retained route intervals, especially the 3.014 ms server and handoff interval at settlement tick 2360. Keep startup and retirement charged. |

The [last-attempt gate](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
remains unchanged. The permitted test of reusable bone shapes ends here.
No further parameter changes or route runs are implied.

Original CC0-1.0 planning text, AI-assisted from the maintainer's brief
and the existing TerraForest project.
