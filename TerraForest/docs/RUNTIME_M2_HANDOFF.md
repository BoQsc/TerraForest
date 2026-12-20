<!-- SPDX-License-Identifier: CC0-1.0 -->

# M2 · Scene ownership through engine completion

**20 December 2026 · Keep the trial disabled. Step 1 is open.**
Across ten paired trial runs the new owner completed all 960 main
steps and all 240 separate changed-floor steps under 3 ms on stock
Steam Godot 4.7.2 and Jolt.
The comparison exposed a draw with **885.6 µs** of collision publication against
a **750 µs** allowance. The callback and engine completion costs were
mixed. Do not select this build for normal play or spend the last
scored comparison.

Both sides use the [previously measured clock and model publisher](RUNTIME_M2_PUBLICATION.md)
from the preceding trial. A keeps the individual body callback and the ordinary
planner. B binds one resident driver to the world, reserves vacant
actor slots and shares verified support answers within a planning edge.
Both keep the original collision shapes and registration rules.
Legion Quiet Mode stayed active on AC. The comparison checks isolation
and the power scheme. It does not lock the processor frequency.

**Acceptance was fixed before the comparison.** Require the same work,
state, delivery and collision history, no cost regression, every
complete step within 3,000 µs, no late work and aggregate preparation
within 750 µs per draw. Keep the final attempt closed while any of
these requirements or the retained route checks lack evidence.
Stop at an unbounded stock completion interval. No additional runs
to obtain a better result.

## Deadline ledger

Each row covers 480 main steps and 120 separate changed-floor steps
from five processes. The table gives elapsed microseconds. The full
step includes inspection. The signal column ends after any required
world reader and before the test reads the resulting state.

| Workload | Main misses | p95 | p99 | Peak | To signal peak | Edited floor peak | Measured preparation peak per draw |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Small A | 0 | 1164.3 | 2013.2 | 2786.2 | 2712.6 | 1679.9 | 176.3 |
| Small B | 0 | 1056.8 | 1824.3 | 2490.2 | 2397.2 | 1795.3 | 300.2 |
| Pressure A | 4 | 1398.5 | 2797.2 | 8349.6 | 8251.0 | 2139.7 | 727.3 |
| Pressure B | 0 | 1306.6 | 2223.2 | 2707.9 | 2608.1 | 2336.6 | 885.6 |

All four A misses happened before inspection. The first pressure pair
missed on steps 75 and 91 at 3,283.5 and 3,324.5 µs. The third pair
missed on step 1 at 3,505.6 µs. The fourth missed on step 68 at
8,349.6 µs. Both sides met the deadline on all the edited-floor
steps and on the 32 separate empty turns per process. These are
component observations. A zero count in this sample cannot guarantee
future frame times.

**The preparation miss is reproducible from the receipt.**
In pressure B, pair 3, draw 48 of `20261220T144619498948Z`, the moving
model parent and its return required 357.4 and 528.2 µs on steps 70
and 71. Each selected 135 batches, built 33 bodies, retired 33,
built 17 shapes and reused 51. The collision publications alone
exceeded the allowance by 135.6 µs. Both were due on their respective
physics turns. The reservation on draw 2 contributed zero to draw 48.
Keep both steps and both costs. The reported draw measure sums the
model spans and the separate actor reservation by draw. Other
preparation can only increase the work needing a bound.

**The longest B step was a different event.** Pressure B, pair 3,
step 38 took 2,707.9 µs. Of that, 2,165.3 µs elapsed between the
deferred marker and the next signal, with five main-thread switches.
The host took 219.6 µs, the span from host exit to models 177.4 µs, and models
15.9 µs. The remaining margin to 3 ms was only 292.1 µs. The enclosing
interval includes engine work, scheduling, waits and handoff. No
individual Jolt job or cause of a switch is established.

## Component costs

A → B gives the median of five measurements per side. For a group of
steps, each measurement is the run's mean per step. The spread column
is the absolute difference between the two unchanged controls on that
build, with a one-counter-unit minimum before division. ↓/↑ counts pairs
whose saving or increase exceeded the spread. A median alone is
insufficient. All entries use the same timeline. Nested rows overlap.

| Elapsed µs | Small A → B | Spread | ↓/↑ | Pressure A → B | Spread | ↓/↑ |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Reserve slots | 9.2 → 160.3 | 0.2 | 0/5 | 9.1 → 155.5 | 1.0 | 0/5 |
| First host | 1,324.9 → 976.3 | 865.8 | 0/0 | 1,416.6 → 1,011.8 | 99.1 | 5/0 |
| First step | 2,013.2 → 1,756.2 | 1,094.5 | 0/0 | 2,681.1 → 2,034.5 | 199.6 | 4/0 |
| Reserve plus first step | 2,022.6 → 1,930.0 | 1,094.7 | 0/0 | 2,690.1 → 2,199.1 | 198.6 | 3/0 |
| Resident update on first use | 698.0 → 430.0 | 555.0 | 0/0 | 689.0 → 423.0 | 34.0 | 5/0 |
| Actor pools on first use | 469.0 → 365.0 | 195.0 | 0/0 | 487.0 → 365.0 | 36.0 | 5/0 |
| Step 43, resident update | 597.0 → 286.0 | 306.0 | 3/0 | 595.0 → 256.0 | 51.0 | 5/0 |
| Step 43, edit cleared | 1,242.9 → 927.0 | 554.2 | 1/0 | 1,179.2 → 874.1 | 666.4 | 1/0 |
| Step 57, coverage restored | 989.6 → 685.0 | 571.3 | 0/0 | 1,178.7 → 838.8 | 7.4 | 5/0 |
| Changed floor, restart | 1,013.1 → 772.3 | 652.4 | 0/0 | 981.8 → 846.5 | 216.7 | 2/0 |
| Changed floor, host on restart | 665.8 → 430.6 | 518.8 | 0/0 | 664.1 → 448.6 | 129.2 | 5/0 |
| Body callback region | 130.4 → 134.1 | 9.8 | 0/1 | 147.8 → 133.0 | 12.0 | 3/2 |
| Deferred marker to receipt | 185.5 → 200.4 | 0.2 | 1/4 | 192.0 → 214.7 | 38.6 | 0/1 |
| All steps to signal | 587.1 → 580.3 | 21.8 | 1/1 | 674.6 → 633.3 | 104.8 | 2/1 |
| All steps through inspection | 640.7 → 627.1 | 21.2 | 3/1 | 728.7 → 691.5 | 113.7 | 2/1 |
| Changed floor, all 24 steps | 581.8 → 538.2 | 226.1 | 0/0 | 586.5 → 572.4 | 51.7 | 0/2 |
| Idle clock | 18.1 → 34.7 | 0.4 | 0/4 | 17.8 → 17.6 | 0.3 | 2/1 |
| Scene disposal | 6,589.5 → 6,301.6 | 806.2 | 0/0 | 6,100.6 → 6,262.1 | 459.7 | 1/1 |

The pressure host improved beyond spread in all five pairs on first
use and on the first step following a physical floor change. First
host cycles fell from 3,476,074 to 2,514,617, and restart host cycles
from 1,654,441 to 1,117,915, each in five of five pairs beyond spread.
The whole changed-floor restart only cleared the pressure spread
twice. The small scene controls varied enough that neither transition
is a proven whole-step saving there. The first step plus reservation
uses the actual two charges in each run, even though setup occurred
on an earlier draw.

The body callback region and completion cost still block integration.
In the small scene, the deferred interval grew beyond spread in four
pairs, and so did the idle step after teardown. No extra empty-world
listener survived. The first body callback region under pressure
rose from 95.7 to 120.2 µs and increased beyond spread in four pairs.
The measurements cannot attribute those changes to one callback or
pool worker.

<details>
<summary>CPU, memory, setup and disposal</summary>

Cycle counters and positive byte changes are per main step. Peaks are
per process. Thread times overlap. Windows reports CPU time in coarse
increments, so a zero CPU increment is not a zero-cost task.

| Counter | Small A → B | Spread | ↓/↑ | Pressure A → B | Spread | ↓/↑ |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Host cycles | 513,049 → 459,713 | 5,254 | 4/1 | 509,642 → 483,787 | 113,026 | 2/0 |
| Resident callback region cycles | 313,745 → 318,649 | 20,207 | 0/1 | 300,338 → 322,634 | 86,369 | 0/1 |
| Completion region cycles | 309,552 → 313,271 | 26,737 | 1/1 | 313,074 → 318,645 | 15,016 | 2/2 |
| Main thread cycles | 1,346,370 → 1,300,494 | 22,112 | 4/1 | 1,406,820 → 1,415,460 | 272,641 | 2/1 |
| Pool cycles | 1,810,492 → 1,657,866 | 332,553 | 1/0 | 1,703,024 → 1,696,588 | 57,130 | 2/2 |
| Live positive bytes per step | 3,731 → 3,407 | 12 | 5/0 | 4,941 → 4,628 | 12 | 5/0 |
| Static engine peak bytes | 732,399,290 → 732,399,850 | 1 | 0/5 | 732,399,486 → 732,400,046 | 1 | 0/5 |
| Peak private bytes | 821,219,328 → 822,042,624 | 4,931,584 | 0/0 | 823,078,912 → 819,437,568 | 2,437,120 | 2/1 |
| Peak working set bytes | 836,464,640 → 836,378,624 | 1,011,712 | 1/0 | 836,435,968 → 836,878,336 | 602,112 | 1/2 |

Median main-thread CPU time across the 96 steps was 46.875 →
46.875 ms in the small scene and 78.125 → 46.875 ms under pressure.
Pool CPU was 15.625 → 109.375 ms and 46.875 → 62.500 ms respectively.
The wall test remains decisive.

Reservation used 31,992 live engine bytes and 15 objects against
176 bytes and zero objects at the corresponding reference marker.
Positive object changes during live work averaged 0.36 → 0.21 per
step in both loads. Allocation moved earlier. The measured engine
peak rose by 560 bytes in each load. No process memory saving is
established.

The separately measured fixture setup includes construction, loaded
scripts and two synchronization frames. The small scene's median
was 230.207 → 247.489 ms, pressure 239.786 → 246.002 ms.
Creating the 135-model pressure fixture separately cost 3.275 →
2.985 ms. The disposal row brackets the release calls. A loading
interval or a release call cannot establish a full streamed-world
startup or teardown bound.

</details>

## The implemented boundary

The implementation stays local and disabled. It reuses the existing clock, native
resident owner, activation pool and route planner. Godot still owns scene
dispatch. Steam's bundled Jolt still owns the physics space, contacts,
constraints and queries. The experiment adds no engine build, new physics
backend, network field, save format, simulation rate or rendering rule.

| Owner | Admission and lifetime | Reject or recover |
| --- | --- | --- |
| World context | A bound scene with a live clock can admit one continuous reader. Keep one pair of [scene signals](https://docs.godotengine.org/en/4.7/classes/class_scenetree.html) for that reader. Leave the existing one-shot reader and the empty clock alone. | Reject a foreign scene, a second reader, a second request in one frame or advancing while a result is being read. Disconnect both signals on close. |
| Resident driver | Visit bodies once in the existing scene position. Use actual physics frame numbers at submission and receipt. The native sequence advances only on a submitted turn. A paused world has no obligation to invent a move. | No submitted frame means no body pass. Missing, stale or failed consumption freezes publication at the last accepted frame and stops new turns. No replay of earlier side effects. |
| Population | At scene admission reserve empty slots for populated packages within the existing cap of eight packages and sixteen package bodies. The check reserves four. Keep [disabled collision objects](https://docs.godotengine.org/en/4.7/classes/class_collisionobject3d.html) outside the space. | Attach at the existing selection deadline. Preserve the ordinary cold path on later additions. Drop views on empty, restore or close. A failed reservation cannot start the trial. |
| Terrain and actors | An edit invalidates both navigation domains via the game’s region change signal. The package and legacy pools each suspend once. The existing per-body coverage test, route service and movement guard run when ready. | No movement on pending edits. A change to nearby support must be observed before relying on it. No speculative advance, deferred order or cached movement result. |
| Navigation | Handle a tightly bounded set of adjacent floor samples within a single planning edge. Keep the existing revision cache, observation order, per-tick route service and hazard checks. | Ambiguous surface, different vertical extent, uncontrolled transform, missing support or unknown coverage uses the original decision. Live movement always uses its ordinary checks. |

### What the ground checks do

In both detailed pressure controls, 12 edges on the first turn after
the edit requested 251 support samples and spent 476–483 µs checking
support. Only 38–61 µs went into resident state changes in the first
two small diagnostics on that turn. A change to suspension alone
would have left the repeated geometry queries.

The local extension compiles the project's navigator as a distinct
debug class. Both measured sides use that same binary. A calls the
existing queries, B can share one actual answer among equivalent
vertical samples on one flat face. A successful answer requires a
static body with a single unscaled, axis-aligned box and sufficient
interior extent beyond the [shape margin](https://docs.godotengine.org/en/4.7/tutorials/physics/using_jolt_physics.html#collision-margins).
A current [overlap query](https://docs.godotengine.org/en/4.7/classes/class_physicsdirectspacestate3d.html#class-physicsdirectspacestate3d-method-intersect-shape)
uses the ray's exclusions and collision mask. It asks for up to two
results and must return just that body and shape. Each reused vertical
segment must have the same endpoints in Y and stay inside the queried
volume. At most one extra volume query is issued on a qualifying
edge. Only the query object survives. No shared answer crosses the
end of the edge, a readiness callback or an edit.

The individual 25 mm sample spacing, step and slope checks,
water policy, capsule overlap and sweep, and movement decisions
remain in place. The independent audit recasts every substituted ray
and compares body, shape, normal and height. These cases establish
fixture parity. They do not prove that all geometry in a streamed
world is safe to classify this way. In particular, ordinary triangle
terrain cannot use this box rule as its support source. On ambiguous
surfaces the extra query can itself cost time.

## Evidence boundaries

Only the two unscored component workloads were launched. Both keep
the revised world clock and grouped static publisher. The small scene
includes a player, two actor stores, a resident, dropped inventory,
a vehicle and two model batches. The pressure case adds 135 model
batches. Both run the same 96 input turns at the actual 60/120/60 Hz
physics schedule with a fixed 30 Hz authority. The navigation replay
retains geometry checks and fixes work delivery. It is not evidence
of the game's natural scheduling under streaming load.

- Keep both unchanged runs from before the game edits in each load.
  Same-build controls set the spread for each individual metric.
  Compare the five pairs in order A/B, B/A, A/B, B/A, A/B. A result
  exactly equal to the control spread is inconclusive.
- The main trace ends after the matching physics or process boundary,
  witness inspection and final stamp. A catch-up end is the next
  start. Visual frames are never used as a clock estimate. Main and
  pool cycles can overlap, so they are reported separately.
- A second, separate 24-turn trace changes a real static floor by 100 mm
  while movement is held. It emits the game's terrain change signal,
  checks a three-turn hold, and measures the first resumed turn and 20
  more. It covers physics publication and navigation after an edit.
  It does not generate a voxel mesh or measure streaming throughput.
- Check the four slots at first use, body eligibility, active membership,
  96 state witnesses, six stores, 35 authority deliveries, 93 actor
  steps, 518 coverage calls, 37 route units and 25 catch-up boundaries
  for agreement. Audit the full collision membership
  and all 266 pressure changes. Replacing the visiting actor removes
  its old slot at turn 32 and selects the new actor at 34.
- Use net live engine bytes and objects and the sum of positive
  changes as allocation indicators. They miss temporary allocations
  released between stamps. Report process peaks separately. Headless
  execution supplies no GPU timing or presentation claim.

## What passed and where to stop

Each trial process completed 96 consecutive submissions with 25
catch-up receipts, 90 eligible body updates and no update on the six
held turns. The 96 state hashes and six stores also matched the earlier
clock and publisher results. Neither the old nor new clock retained
an idle hook. The deep checks rejected a stale finish, rebinding, an
absent consumer and any further advance after the missing result.
They checked that one deliberately absent host did no work and that
the next submitted turn resumed without an artificial tick.

Across both loads, all eight audit processes and all 24 timed processes agreed
on the changed-floor trajectory and final saved data. The character
held for three turns, moved on 21, settled 101 mm lower on a 100 mm
drop and reported floor contact.

| Planning window | Edges | Support positions | A rays | B rays | B volume queries | Recast matches per B audit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Main 96 turns | 37 | 740 | 740 | 101 | 35 | 639 / 639 |
| First live turn after the floor change | 10 | 195 | 195 | 35 | 9 | 160 / 160 |

The audit uses extra rays. The timing runs omit those rechecks, retain
the service and state witnesses, and use the same build. Both planners
also agreed on 14 separate physical cases. Reuse occurred on the clear
floor, lowered floor, layer-excluded obstruction and distant floor. A
second surface, gap, step, slope, scale, compound, blocking obstacle,
triangle, unavailable support and already-arrived path used no shared
answer. A floor that is a single box is a favorable case.

**The next decision concerns the enclosing step.** Keep the isolated
improvements locally. Do not start a new round of actor tuning from
these data. Require a way to publish both due model transforms with
the same body identity, invalidation and contact rules inside one draw.
The measured movement pair needs at least 135.6 µs less work even
before any other preparation. Verify the surrounding scene and
completion costs with the retained workloads before advancing to
[living population](RUNTIME_IMPLEMENTATION_PLAN.md#m2-build-order).

The [five retained route residuals](RUNTIME_M2_BOUNDARY.md#reconciliation-of-the-five-saved-survey-ticks)
were rechecked offline. After removing the actor and completion spans,
Settlement 2319 and 2343 still had 3.040 and 3.077 ms left. Apartments
2327, 3705 and 3819 had 3.828, 3.048 and 3.588 ms. Probes are included.
Separately, scene plus server time exceeded 3 ms on Settlement 1990,
2170 and 2360 and Apartments 2530. The server interval at Settlement
2360 alone was 3.014 ms. The fixed floor cannot establish a bound on
any of those ticks. Do not subtract these component savings from them.
The existing physical handoff, safety and full workload gates also
remain open. There was no scored route run.

<details>
<summary>Controls, instrumentation and excluded runs</summary>

| Load and stage | Peaks µs in launch order | Main late steps in launch order |
| --- | --- | --- |
| Small, original A/A | 2,044.4 / 2,412.5 | none / none |
| Pressure, original A/A | 2,562.0 / 2,305.5 | none / none |
| Small, frozen A/A | 4,175.4 / 3,080.9 | 1 / 1 |
| Pressure, frozen A/A | 2,874.3 / 3,475.3 | none / 31 |
| Small, audit A/A/B/B | 4,113.9 / 2,257.4 / 3,046.2 / 2,927.7 | 5, 96 / none / 1 / none |
| Pressure, audit A/A/B/B | 3,529.2 / 3,833.5 / 3,680.3 / 3,959.6 | 1, 60 / 1, 22, 39, 43, 85 / 1 / 1, 11, 41 |

Every paired result remains in the comparison. The table above keeps
instrumentation and calibration outside it. A physics timer in the deep
checks split the final region. The per-run median from deferred marker
to timer was 2.2–2.7 µs. From timer to the following signal it was
179.1–205.4 µs. Individual server jobs remain outside this measurement.

The two early surveys per workload and the setup runs are separate.
Four harness failures remain archived. `20261220T143102764784Z` had a
duplicate registration. `20261220T143207235569Z` lacked bindings.
`20261220T143316203700Z` timed out after a script load failure.
`20261220T143504399163Z` still lacked bindings and expected one
route edge for an already-arrived agent. The corrected library loads
under a distinct class name. It uses the SDK's bindings. The short
route correctly requires zero edges. Earlier setup runs edited the
floor before the physics signal. The final checks moved the same
change into the measured interval and compared both sides at that
boundary. Keep their trajectories separate.

A file lock interrupted archival of the second small audit reference
after exit. Its original receipt and logs were verified and retained.
The audit continued with the two scheduled B runs and the same inputs.
No observation was retried for timing. All 36 processes used in the
control, audit and paired report passed isolation and power checks.

</details>

## Reproduce the evidence

Read the retained receipts with the [offline verifier](../tools/analyze_world_handoff.py).
Use the local archived logs for the measurement report. The synthetic
tests are self-contained. No launch, network, bootable world or saved route
is required by the reader.

```powershell
py -3 -B tools/test_analyze_world_handoff.py
py -3 -B tools/analyze_world_handoff.py --small 20261220T142312635808Z 20261220T144240051580Z 20261220T145026275437Z --pressure 20261220T142240034470Z 20261220T144356722839Z 20261220T144721898229Z
```

The following commands belong to the **local** disabled trial. The clean
checkout intentionally lacks the experimental runtime, native test libraries,
capture scripts and data. Two original controls per workload precede the
implementation. Both main series use the same game sources and binaries.

```powershell
py -3 -B tools/build_scene_navigator.py
py -3 -B tools/run_world_publication.py --surfaces deep small
py -3 -B tools/run_world_publication.py --surfaces deep pressure
py -3 -B tools/run_world_publication.py --surfaces pairs pressure
py -3 -B tools/run_world_publication.py --surfaces pairs small
```

The runner uses the protected private desktop, a 512 KiB allowance per
process, a temporary world and the exclusive runtime slot. It verifies
power, engine, libraries and inputs again. It restores the generated
descriptor list even on failure. Both sides include `--tf-owned-step`,
`--tf-world-turn` and `--tf-scene-library`. Only B adds
`--tf-world-residents --tf-scene-turn --tf-scene-support`.
The original path and the earlier clock and publisher remain selectable.
The full input list is retained locally. A grouped digest pins all inputs
and a second digest pins the subset that must match the original controls.
See [retention](DEVELOPMENT_RETENTION.md) for storage and archive ownership.
