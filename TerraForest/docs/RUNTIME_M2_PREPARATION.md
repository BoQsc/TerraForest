<!-- SPDX-License-Identifier: CC0-1.0 -->

# M2 · One preparation allowance for planning and collision

**The overlap fits. First use still exceeds the limit.** Under pressure,
the draw with the terrain resumption and population replacement fell from
706.4 to **530.8 µs** at the median. All ten redesigned overlap draws fit,
with a worst of 588.6 µs. First use fell from 1,064.5 to 781.8 µs under
pressure. It still missed in three of five pressure pairs and one of five
small pairs.

Across both workloads, late preparation draws fell from **15 to 4 of
960**. There was also one separate complete-step miss in 1,200 redesigned
steps. Keep the experiment disabled, keep [M2 step 1](RUNTIME_IMPLEMENTATION_PLAN.md#m2-build-order)
open and preserve the final comparison.

## Scope fixed before comparison

20 December 2026. Start from the disabled [collision publisher](RUNTIME_M2_DRAW.md).
The first load and the draw containing turns 43 and 44 are the two
targets. Keep the 60 / 120 / 60 physics demand, 30 Hz authority, stock
Steam Godot 4.7.2 with Jolt, AC and Legion Quiet Mode. No scored route.

- The world owns a single allowance of **750 µs per process frame**.
  Charge actual admission, resident, settlement and guest route work,
  model commands and publication. Keep the allowance spent across
  catch-up steps. Include the separate edited floor and first use.
  Charge an interval only once. Report completion through inspection
  on the independent 3,000 µs deadline of each physics turn.
- Route owners keep their order and service, including the original
  actor time guards. The existing recorded resident service keeps
  the paired comparison reproducible. Coalesce adjacent support queries
  only under positive evidence for the entire queried area within one
  uninterrupted planning call. Test replacements against live queries.
  Keep live clearance and motion, edit invalidation and readiness.
- Reserve actors first. Spend only unused admission time on a bounded
  set of immutable shape definitions. No early bodies, future positions,
  generation changes, speculative routes or advance knowledge of edits.
  Follow the original live path on a miss. Keep committed work due
  despite an exhausted allowance. Report every miss and drain all leases.
- Require the same state and service on all 96 steps, 24 changed-floor
  steps, 32 idle turns, six stores, 38 watched changes and 266 pressure
  changes. Keep the original contact proofs, order, 167 group registrations
  and 459 attachments. Report all shape preparation separately from live
  use. Preserve duplicate and lifetime failures as regression checks.
- Two unchanged processes per load, then two controls on the new build
  and five pairs A/B, B/A, A/B, B/A, A/B per load. Compare beyond the
  control spread. Separate two detailed audits per side and load.
  Include elapsed time, cycles, CPU, operation counts, allocation
  indicators and memory peaks. No graphics pass in the headless scene.
  Stop a comparison on changed work, invalid isolation or unqualified
  service. Keep failed runs. No repeats for better timing.
- A narrower success cannot qualify the enclosing world. Keep mixed
  work disabled and local. Keep the [first M2 gate](RUNTIME_IMPLEMENTATION_PLAN.md#m2-build-order)
  open while wider completion, retained routes or gameplay remain
  unverified. Keep the final attempt reserved.

## Decision and remaining work

Keep one world account, exact shape reuse and the distinction between
optional admission and due work. Treat the first-turn and full-step
failures independently. The [next gate](RUNTIME_IMPLEMENTATION_PLAN.md#m2-build-order)
requires both to pass on the same revision.

1. **First use needs less live work.** In pressure pair 4, actors alone
   cost 785.0 µs. Removing all collision would still leave 35.0 µs over.
   Keeping the measured collision cost allows **526.1 µs** for all actor
   work. The three route timers were 400, 40 and 86 µs. Even a hypothetical
   transfer of every other actor charge to admission moves 259.0 µs,
   leaving 603.3 µs at admission and **749.9 µs** at first use. A 0.1 µs
   apparent margin is below the resolution of the actor timers. It assumes
   free transfer of decisions that depend on current positions, targets,
   readiness and exclusions. Reject that schedule. A viable design must
   reduce actual live query or registration cost and keep those dependencies.
2. **The complete step has a separate owner.** Small pair 2, turn 16
   spent 81.4 µs on preparation. The next engine signal arrived at
   3,014.6 µs, including 2,558.6 µs from the deferred marker to the
   signal. Inspection added 119.0 µs. Even subtracting the whole 81.4 µs
   with all other spans fixed leaves **3,052.2 µs**. There were four
   thread switches in the completion span and a CPU change across the
   step. They do not identify which engine job or wait caused it.
   Keep the full charge. The same-build small controls also include
   a 9,617.6 µs changed-floor step. No stable completion bound follows.
3. **Stop this comparison here.** Keep all results and the disabled
   implementation. Before another live comparison, specify which
   mandatory operations change, how they stay valid on the due turn,
   and how the engine-completion interval will be bounded. Preserve
   physical contacts, action timing, per-turn service and the original
   route and save requirements. No smaller encounter or extra frame
   is credited here.

## World ownership

The world opens a single account for actor and collision preparation.
The key is the world's [process frame](https://docs.godotengine.org/en/4.7/classes/class_engine.html#class-engine-method-get-process-frames).
A second physics tick adds to the first tick's charges. It cannot reset
the balance. A different world owns different resources.

| Phase | World rule | Work that stays on the original turn |
| --- | --- | --- |
| Admission | Bind actor slots and measure the remaining time. Prepare empty avoidance helpers up to occupied store demand and available slots. Prepare blank query objects up to resident demand and navigator capacity. | Empty reservations have no assigned actor, target, active avoidance or collision. |
| Model definitions | After actor requests, visit up to 256 authored parts and retain at most 16 immutable hulls. Stop between units at the first spent allowance. Share a hull only on an exact key including the effective basis and box coordinates in the same world. | Selection, registration, layer, transform, readiness, revision and removal stay with each publisher. An unmatched definition is built on demand. |
| Planning | Charge resident request updates and navigation, settlement selection and routing, and guest activation, selection and routing. A suspended population contributes no service. | Preserve selection order, original work limits, obstacle and water queries, steering and movement. A missed allowance cannot choose who moves. |
| Publication | Submit focus to the sealed model group in one native call. Preserve order and use the original dispatch for external or unsealed groups. Charge both command sources and all publishers. | Apply commands immediately, publish all due shapes, retain the first blocked state and invalidate on edits. |
| Release | Keep ownership one way. Live batches hold the world account and the exact definitions they use. The account holds no batches. | Release unused helpers with their slots. Check for orphans, stale membership and a surviving account. |

The admission cutoff is cooperative. One indivisible operation can finish
after the target. Mandatory work continues after a miss and the balance
can go negative. This makes missed service distinguishable from a late
draw. It gives no hard real-time guarantee.

### One ground answer for adjacent route segments

An existing stock ray must hit the top of an isolated, unscaled,
axis-aligned static box with one shape. The planner checks that the full
footprint is inside that face. A stock volume query excludes competing
contacts.
Only consecutive direct segments of the same route can share the result.
The endpoints must be inside the checked footprint with identical ray
heights. A readiness callback, route change, obstruction, new turn or uncertain
geometry requires new evidence. No cached floor crosses an edit.

An early audit found that the next segment could start at a different
height. Its rays correctly ran live, but the wider check prevented the
new segment from establishing its own evidence. The final version checks
vertical bounds before accepting a previous footprint. It kept the
17 valid adjacent joins in the main scene and four on the lowered floor.
In each detailed process the main scene requested 740 support samples.
Direct rays went from 101 to 84 and volume checks from 35 to 18.
The 639 and 656 answers served by the respective versions were independently
rechecked against the engine in audits only. There were no mismatches.

## Physical work

The small load includes two independent placement sets. The pressure
load adds 135 model collections. The model counts below separate
construction from attachment. Both versions use the previous
[consecutive-turn publisher](RUNTIME_M2_DRAW.md). The trial adds
cross-publisher preparation and the shared actor policy.

| Work in one process | Previous | Shared |
| --- | ---: | ---: |
| Independent placement registrations / evictions | 12 / 8 | 12 / 8 |
| Independent placements, new hulls during publication / reused | 6 / 30 | 0 / 36 |
| Group registrations / evictions under pressure | 167 / 167 | 167 / 167 |
| Group, new hulls during publication / reused | 11 / 448 | 0 / 459 |
| Independent and group hulls built at admission, small / pressure | 0 / 0 | 3 / 4 |
| All hulls built including admission, small / pressure | 6 / 17 | 3 / 4 |
| Independent ray checks / hits in audit | 144 / 46 | 144 / 46 |
| Group ray checks / hits in pressure audit | 1,960 / 373 | 1,960 / 373 |

Both versions kept 814 group selections, 828 index visits and 1,125
geometry checks in each pressure audit. Many collections share the
same authored parts. This is a favorable case for definition reuse.
The original size cap, moving hinge, transform, independent membership,
teardown and changed-floor checks still apply. The exhausted-budget
case recorded one miss and prepared zero definitions. Cancellation left
no orphan helper. A reservation supplied two empty avoidance helpers
and one resident request in the scripted trial.

The 96 main turns kept all 35 deliveries, 93 actor updates, 518
readiness calls, 636 watched reads, 38 independent changes and 266
group changes under pressure. The six stores, snapshots, membership,
contact geometry and per-turn service agreed. Across the 96 main and
24 edited-floor turns, the three planners performed 47 resident, 24
settlement and 25 guest work units. The aggregate hashes differ because
they include shape allocation counts. The reader pins each side's exact
counts and digest and compares the underlying state separately.

## What was measured

Every measured process starts with one admission draw, then 71 main
draws with 96 physics turns, then a separate 24-turn changed-floor test.
Keep the deliberate repeated request as a negative control between the
two sequences. It receives no credit on either side. Check 32 additional
idle turns for regressions.

* Add the enclosing actor admission interval, independent definition
  binding and group binding on their actual draw. Group binding is also
  inside catalogue setup. Count it once for the preparation limit.
* On every main turn, add the three actor charges to the two command
  envelopes and the entire model callback interval. On the changed
  floor include the edit interval before the host and the model callback.
  Keep selections and guest startup in scope. Count cumulative service
  as differences between turns within a single draw.
* Check the internal account against the independent 10 MHz wall clock.
  The latter includes command and callback dispatch. Report its full
  charge for the 750 µs decision. The internal counters use whole µs.
* The 3 ms clock runs per physics turn through the next engine signal
  and inspection. It includes all in-turn preparation. CPU and pool
  counters describe overlapping work. Adding them or the preparation
  estimate to the enclosing wall time would charge an interval twice.
  Two turns on one draw have two separate step deadlines.
* Keep the stock engine, Jolt, quiet power plan, fixed resident service
  replay, separated lanes and terrain edit schedule identical. The older
  controls lack guest timing and cannot stand in for the new controls.
  All measured A/B runs use the same test libraries and observer.
  Only the shared preparation switch changes.

These are isolated component measurements. The experiment does not cover
concurrent streaming, visual or GPU work, every population, first-use
physics for fallen characters, or the full retained routes. The resident
replay checks deterministic service separately from a live wall-clock
guard. No FPS estimate or scored comparison is inferred here.

## Timed results

A/A contains two unchanged runs on the comparison build per workload.
A is the prior behavior in the five pairs. B uses the shared policy in
those pairs. The four earlier runs on the previous build had an incomplete
preparation clock. Their observed peaks, including two planners, were
633.3 and 560.3 µs in the small scene and 847.9 and 659.2 µs under
pressure. They are retained for state comparison only.

All elapsed values in the next three tables are µs. A wall peak includes
the complete publication envelope. A counter peak is the internal
reading. Step peaks include inspection. Counts for active steps include
the edited floor. No idle step missed.

| Load | Draws | Over 750 | Wall peak | Counter peak | Turns | Over 3 ms | Step peak | Edited peak |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Small A/A | 192 | 2 | 804.1 | 794.0 | 240 | 1 | 9,617.6 | 9,617.6 |
| Small A | 480 | 6 | 2,563.1 | 2,550.0 | 600 | 2 | 5,986.4 | 1,371.0 |
| Small B | 480 | 1 | 785.8 | 775.0 | 600 | 1 | 3,133.6 | 2,460.4 |
| Pressure A/A | 192 | 3 | 1,151.0 | 1,134.0 | 240 | 0 | 2,243.0 | 1,335.5 |
| Pressure A | 480 | 9 | 1,453.0 | 1,425.0 | 600 | 0 | 2,494.0 | 1,494.9 |
| Pressure B | 480 | 3 | 1,008.9 | 995.0 | 600 | 0 | 2,684.7 | 2,684.7 |

The internal counters alone detected all four B misses and only ten
of the fifteen A misses. Keep the enclosing measurement. All 950 B
draws other than first use fit the shared allowance, including
the ten separate admission draws. The 99th percentile complete step
was 1,538.0 µs in the small trial and 1,912.6 µs under pressure.

### Each redesigned pair

The last column shows turn number and duration. Turns 97–120 identify
the separate edited-floor sequence. Each pair uses a separate process for each
version in the order declared above.

| Load and pair | Admission | First use | Turns 43 + 44 | 55 + 56 | 70 + 71 | Floor restart | Worst turn |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Small 1 | 320.8 | 682.7 | 306.5 | 73.9 | 93.6 | 291.0 | 90 · 1,616.8 |
| Small 2 | 347.3 | 690.1 | 354.4 | 91.4 | 98.8 | 262.1 | 16 · 3,133.6 |
| Small 3 | 315.1 | 638.2 | 293.1 | 70.8 | 84.4 | 260.9 | 1 · 1,538.0 |
| Small 4 | 323.0 | 785.8 | 297.8 | 71.2 | 102.5 | 282.4 | 1 · 1,805.5 |
| Small 5 | 312.9 | 640.8 | 307.2 | 90.1 | 175.2 | 286.2 | 1 · 1,505.4 |
| Pressure 1 | 361.2 | 732.1 | 530.8 | 83.2 | 405.5 | 287.7 | 5 · 1,912.6 |
| Pressure 2 | 350.5 | 830.2 | 588.6 | 88.4 | 415.8 | 296.8 | 1 · 2,399.2 |
| Pressure 3 | 348.4 | 781.8 | 571.0 | 87.7 | 436.8 | 315.8 | 117 · 2,684.7 |
| Pressure 4 | 344.3 | 1,008.9 | 508.3 | 146.6 | 480.1 | 304.8 | 1 · 2,026.2 |
| Pressure 5 | 336.9 | 738.4 | 506.4 | 88.2 | 487.9 | 280.1 | 1 · 2,129.7 |

### All redesigned misses

Each late draw was the first use of the active scene. The four charges
in each row are disjoint.

| Load and pair | Turns | Resident | Settlement | Guest | Collision or admission | Total | Over |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Small 4 | 1 | 440.0 | 55.0 | 180.0 | 110.8 | 785.8 | 35.8 |
| Pressure 2 | 1 | 337.0 | 55.0 | 215.0 | 223.2 | 830.2 | 80.2 |
| Pressure 3 | 1 | 299.0 | 54.0 | 218.0 | 210.8 | 781.8 | 31.8 |
| Pressure 4 | 1 | 487.0 | 57.0 | 241.0 | 223.9 | 1,008.9 | 258.9 |

### Component costs

A and B are medians of five paired processes. Spread is the absolute
difference of the two A/A runs with a minimum of one counter unit
before division. Arrows count pairs that improved or worsened beyond
that spread. Subrows use their own medians. Grouped turns share one
draw limit. The two rows combining admission and first use describe
the cost across two draws and have no combined deadline.

| µs | Small A → B | Spread | ↓/↑ | Pressure A → B | Spread | ↓/↑ |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Actor and definition admission | 227.9 → 320.8 | 17.2 | 0/5 | 256.9 → 348.4 | 24.0 | 0/4 |
| Actor component at admission | 196.4 → 276.2 | 16.7 | 0/5 | 211.6 → 270.3 | 19.5 | 0/4 |
| Independent binding | 31.4 → 44.5 | 0.5 | 0/5 | 34.3 → 42.6 | 6.5 | 0/3 |
| First use | 757.6 → 682.7 | 44.8 | 4/0 | 1,064.5 → 781.8 | 42.1 | 4/0 |
| Resident requests and planning | 337.0 → 303.0 | 11.0 | 4/1 | 373.0 → 299.0 | 36.0 | 4/1 |
| Settlement selection and route | 58.0 → 54.0 | 2.0 | 5/0 | 62.0 → 54.0 | 53.0 | 0/0 |
| Guest activation, selection and route | 213.0 → 181.0 | 25.0 | 3/0 | 247.0 → 215.0 | 32.0 | 3/0 |
| Guest selection alone | 132.0 → 99.0 | 22.0 | 3/0 | 158.0 → 121.0 | 24.0 | 3/0 |
| Collision including commands | 150.8 → 115.1 | 6.8 | 5/0 | 348.5 → 210.8 | 27.1 | 5/0 |
| Admission plus first preparation | 986.5 → 1,003.5 | 27.6 | 2/2 | 1,340.3 → 1,130.2 | 66.1 | 4/1 |
| Admission plus first full step | 1,918.5 → 1,853.1 | 27.5 | 3/2 | 2,369.2 → 2,370.5 | 61.2 | 2/3 |
| Coverage increase · 11 | 34.9 → 37.1 | 1.2 | 2/3 | 422.0 → 313.0 | 207.5 | 1/0 |
| Return and replacement · 43 + 44 | 351.3 → 306.5 | 31.9 | 3/0 | 706.4 → 530.8 | 74.9 | 5/0 |
| Resident portion · 43 + 44 | 216.0 → 174.0 | 21.0 | 5/0 | 215.0 → 177.0 | 19.0 | 5/0 |
| Settlement portion · 43 + 44 | 43.0 → 45.0 | 2.0 | 1/1 | 44.0 → 43.0 | 6.0 | 0/0 |
| Guest portion · 43 + 44 | 70.0 → 65.0 | 6.0 | 1/0 | 73.0 → 67.0 | 41.0 | 0/0 |
| Collision portion · 43 + 44 | 17.5 → 17.2 | 2.9 | 2/1 | 373.8 → 244.8 | 8.9 | 5/0 |
| Route burst · 55 + 56 | 73.5 → 73.9 | 0.6 | 2/3 | 90.4 → 88.2 | 10.0 | 1/1 |
| Wake · 57 + 58 | 234.6 → 212.2 | 50.3 | 1/1 | 344.5 → 296.6 | 25.4 | 4/0 |
| Move and return · 70 + 71 | 98.5 → 98.8 | 17.8 | 1/1 | 649.3 → 436.8 | 6.2 | 3/2 |
| Lowered floor restart · 100 | 299.4 → 282.4 | 21.9 | 3/0 | 309.5 → 296.8 | 29.8 | 1/0 |
| All preparation per draw | 78.4 → 82.0 | 4.4 | 2/1 | 121.9 → 101.1 | 9.1 | 5/0 |
| All 120 steps, per step | 665.2 → 671.4 | 79.6 | 1/0 | 726.6 → 680.2 | 67.0 | 3/0 |
| Full live step, main 96 | 683.5 → 657.7 | 17.3 | 3/2 | 761.8 → 679.6 | 63.7 | 3/0 |
| Engine signal interval, main 96 | 202.1 → 194.0 | 18.6 | 2/1 | 216.4 → 205.7 | 9.7 | 2/0 |
| Floor steps only | 568.3 → 635.6 | 467.0 | 0/0 | 668.7 → 636.4 | 80.3 | 2/2 |
| Idle turn | 18.0 → 17.4 | 0.3 | 3/0 | 19.0 → 17.6 | &lt;0.1 | 3/2 |
| Release calls | 6,805.2 → 5,774.4 | 977.7 | 3/0 | 6,578.1 → 6,169.0 | 705.3 | 0/1 |
| Setup, admission, steps and release in ms | 89.941 → 86.635 | 8.552 | 1/0 | 98.263 → 92.350 | 7.951 | 3/0 |

Under pressure both planning for residents and collision at the
43/44 overlap improved beyond spread in all five pairs. Average
preparation including admission also fell in every pressure pair.
First use improved beyond spread in four pairs per workload. The
first-turn collision component improved in all ten pairs. Admission
became more expensive. Including admission and the full first step,
the pressure result was mixed, with two pairs faster and three slower.
The count of complete-step misses is a separate safety check.

<details>
<summary>CPU, memory, setup and teardown</summary>

| Counter | Small A → B | Spread | ↓/↑ | Pressure A → B | Spread | ↓/↑ |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Admission, actor cycles | 480,513 → 679,665 | 40,657 | 0/5 | 517,983 → 665,190 | 45,484 | 0/4 |
| Admission, independent binding cycles | 61,042 → 93,433 | 1,996 | 0/5 | 66,032 → 89,535 | 14,018 | 0/4 |
| Admission, actor net bytes | 33,064 → 108,504 | 1 | 0/5 | 33,064 → 108,504 | 1 | 0/5 |
| Admission, actor net objects | 16 → 26 | 1 | 0/5 | 16 → 26 | 1 | 0/5 |
| Admission, independent binding net bytes | 272 → 1,192 | 1 | 0/5 | 272 → 1,192 | 1 | 0/5 |
| First host cycles | 2,286,239 → 2,109,072 | 91,181 | 4/0 | 2,724,365 → 2,236,600 | 148,673 | 4/0 |
| First publication cycles including commands | 374,602 → 285,612 | 16,718 | 5/0 | 866,869 → 523,576 | 67,886 | 5/0 |
| First whole step cycles | 3,789,241 → 3,467,874 | 259,456 | 3/0 | 4,821,252 → 3,972,845 | 33,479 | 4/0 |
| 43 + 44 host cycles | 1,624,840 → 1,514,784 | 232,774 | 1/0 | 1,795,747 → 1,544,989 | 377,430 | 0/1 |
| 43 + 44 publication cycles including commands | 40,480 → 39,725 | 7,695 | 2/1 | 896,632 → 607,023 | 22,643 | 5/0 |
| 43 + 44 whole step cycles | 3,822,280 → 3,524,099 | 829,450 | 1/0 | 5,012,960 → 4,488,566 | 558,355 | 2/0 |
| Publication cycles per main turn | 34,058 → 35,299 | 1,731 | 2/2 | 106,301 → 81,316 | 12,119 | 4/0 |
| Positive publisher byte deltas per main turn | 340.6 → 291.3 | &lt;0.1 | 5/0 | 1,841.7 → 1,695.3 | &lt;0.1 | 5/0 |
| Positive live byte deltas per main turn | 3,407.3 → 2,571.5 | 12.0 | 5/0 | 4,427.2 → 3,506.3 | &lt;0.1 | 5/0 |
| Positive live object deltas per main turn | 0.21 → 0.10 | 0.01 | 5/0 | 0.21 → 0.10 | 0.01 | 5/0 |
| Main thread cycles per active turn | 1,354,714 → 1,447,063 | 29,608 | 2/3 | 1,610,224 → 1,424,722 | 148,497 | 2/0 |
| Pool cycles per active turn | 1,732,903 → 1,725,906 | 706,200 | 0/0 | 1,868,808 → 1,860,162 | 155,172 | 1/1 |
| Net engine bytes per active turn | 2,215.5 → 1,551.4 | 9.6 | 5/0 | 2,215.6 → 1,599.1 | 9.6 | 5/0 |
| Net objects per active turn | 0.18 → 0.09 | 0.01 | 5/0 | 0.18 → 0.09 | 0.01 | 5/0 |
| Engine peak bytes | 733,195,896 → 733,196,032 | 1 | 0/5 | 733,196,092 → 733,196,228 | 1 | 0/5 |
| Peak private bytes | 819,974,144 → 824,602,624 | 6,164,480 | 0/2 | 820,244,480 → 822,222,848 | 73,728 | 1/3 |
| Peak working set bytes | 837,496,832 → 837,443,584 | 589,824 | 2/2 | 838,184,960 → 837,615,616 | 86,016 | 2/2 |

Actor admission added 75,440 net engine bytes and ten objects. Measured
positive changes during play fell. Peak engine memory rose by 136
bytes in all ten pairs. These are endpoint changes and peaks, so they
cannot establish total allocation traffic or native allocations released
between readings. Private and resident memory were mixed.

Windows reported median main-thread CPU over the 96 main turns of
62.500 → 46.875 ms for small and 62.500 → 62.500 ms for pressure.
Worker totals were 0 → 78.125 ms and 46.875 → 93.750 ms respectively.
The median publisher CPU increment was zero on both sides. The coarse
CPU clock makes a zero increment inconclusive. The higher-resolution
cycle counters show that publication and its commands still took work.

Fixture creation and synchronization took 251.187 → 261.003 ms in
small and 270.962 → 244.373 ms in pressure. The separate 135-collection
test setup took 3.534 → 3.069 ms. This setup cannot be assumed to fit
inside a live draw. The setup and release subtotal excludes fixture
creation, idle and deliberate fault injection. It includes the catalogue
once, both remaining admissions, the 120 active steps and release
calls. No deferred work is subtracted from the live deadline.

</details>

The eight deep processes repeat queries to validate the answers.
They are outside the timing pairs. The small A/A/B/B audits had
2/3/2/2 late draws and zero step misses. Pressure A/A/B/B had
4/3/4/4 late draws and 8/1/11/4 step misses. The lowered floor used
195 samples with 35 → 31 direct rays and 160 → 164 verified answers.

## Reproduce the checks

The [reader](../tools/analyze_world_preparation.py) and the [offline
tests](../tools/test_analyze_world_preparation.py) are independent of
the game trial. Synthetic tests run from the project directory on a
clean checkout. A replay also requires the local archived receipts.

```powershell
py -3 -B tools/test_analyze_world_preparation.py
py -3 -B tools/analyze_world_preparation.py --small 20261220T155846543373Z 20261220T163742442898Z 20261220T164323804449Z --pressure 20261220T155824253059Z 20261220T163641346938Z 20261220T164056573513Z
```

The following commands require the disabled local game changes and
the isolated libraries recorded with them. Use the existing ready
builds when their receipts match. The protected runner uses a private
desktop, stock headless Godot, a temporary session and no persistent
save. It verifies the engine and selected libraries before and after
each process. A process using the game project blocks the check.

```powershell
py -3 -B tools/run_world_publication.py --budget deep pressure
py -3 -B tools/run_world_publication.py --budget deep small
py -3 -B tools/run_world_publication.py --budget pairs pressure
py -3 -B tools/run_world_publication.py --budget pairs small
```

The earlier version used `--draws` with `owned` twice per load.
The new controls use `--world-budget-check` with the previous collision
and scene options. B adds `--tf-world-budget`. Neither is a normal play
setting. `--boundary-deep` adds the independent queries and cancellation
checks. Omit those checks during timing.

The first test of the isolated actor extension also loaded
the installed descriptor from a scene preload. Keep that failed
setup separate from the measurements. The test now obtains the selected
[extension](https://docs.godotengine.org/en/4.7/classes/class_gdextensionmanager.html#class-gdextensionmanager-method-get-extension)
and binds its [resource path in memory](https://docs.godotengine.org/en/4.7/classes/class_resource.html#class-resource-method-take-over-path)
before any scene preload. The generated list is restored on exit.
No shipped descriptor or library is replaced.

### Evidence

The final input fingerprint is
`a9db04924d81abb67cf79eeb5999b418f1e6c9e6d6e5e3695ff67abbce5c00fc`.
The four unchanged controls are in `world-budget-reference-20261220`.
The admission-only proof and the earlier helper and support audits are
in `world-budget-admission-20261220` and `world-budget-service-20261220`.
Keep these distinct from the final comparison. The failed double load
was `20261220T162827120566Z`. The repaired pressure proof was
`20261220T163513459104Z`. Use the `previous` chain in each final
receipt to recover the exact run order. The
[retention notes](DEVELOPMENT_RETENTION.md) describe the source and build
archives and the per-process receipts. Measurements, libraries and
experimental game code remain local.
