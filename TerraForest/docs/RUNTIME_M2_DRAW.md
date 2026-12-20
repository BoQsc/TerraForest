<!-- SPDX-License-Identifier: CC0-1.0 -->

# M2 · Collision publication on consecutive physics turns

**20 December 2026 · The two-turn collision change passed the component
budget. Keep it disabled. Step 1 is open.**

The parent moved on turn 70 and returned on 71. A used the previous
scene design. B published both changes using shared immutable shapes
and fresh bodies. All five B draws stayed within **750 µs**.
The median dropped **51.7%**, from **775.2 to 374.2 µs** including commands.
All five savings exceeded the 7.3 µs spread of the unchanged controls.
Publisher cycles fell from 1,822,142 to 850,539 on the same pair of
turns. Both changes reached physics in order.

The measured collision and admission charges fit all 960 paired B draws.
**Two draws exceeded the shared budget when actor planning was
included.** One first step also exceeded 3 ms. No scored comparison
was run. Keep Legion Quiet Mode, normal play and the final attempt as
they are.

## Where the budget went

The table shows microseconds in pressure draw 48. A and B use the
same game code, assets, engine and timing probes. Only B shares hulls
between collections and across replacement. The 135-model workload
changes the parent twice. The smaller control has no such group. With both measured
planners, the worst B result was 426.4 µs for the movement draw.

| Pair | Order | A both | B turn 70 | B turn 71 | B both | B including measured planning |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 1 | A/B | 752.9 | 198.2 | 163.6 | 361.8 | 376.8 |
| 2 | B/A | 775.2 | 220.4 | 189.0 | 409.4 | 426.4 |
| 3 | A/B | 1,805.8 | 192.3 | 181.9 | 374.2 | 390.2 |
| 4 | B/A | 1,273.9 | 211.3 | 172.5 | 383.8 | 403.8 |
| 5 | A/B | 721.0 | 192.7 | 154.7 | 347.4 | 364.4 |

The four A misses in timed collision preparation were all draw 48.
The two same-build A controls measured 744.5 and 737.2 µs there. The
two earlier unmodified runs measured 708.5 and 715.6 µs for callbacks
alone. On their first turn those earlier callbacks measured 865.8 and
1,237.1 µs. Their complete steps took 4,827.5 and 3,244.4 µs. Keep both
as evidence of variability. They predate the added command stamps.

### What still misses

Costs below are in µs.

| B run and draw | Collision and commands | Settlement planner | Resident planner | Total measured | Excess |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pressure pair 3, draw 3, turn 1 | 621.5 | 42 | 852 | 1,515.5 | 765.5 |
| Pressure pair 4, draw 34, turns 43 and 44 | 469.2 | 51 | 293 | 813.2 | 63.2 |

- In `20261220T153808178774Z`, planning alone required 894 µs. On
  that same turn, the host took 1,739.8 µs including the group command.
  The signal arrived at 2,880.9 µs. Inspection and closing the sample
  brought the full step to **3,044.0 µs**. Keep the 44 µs miss. There
  were six main-thread switches. No individual engine job is identified.
- In `20261220T153819004209Z`, the first turn after the edit used
  40.8 µs for collision, then the population of static models changed
  for 428.4 µs on the same draw. Combined planning left 406 µs.
  Both complete steps individually fit 3 ms.
- The highest B charge in the narrower ledger was **723.4 µs** on
  changed-floor turn 12 in pressure pair 3. This includes the full
  715.0 µs before the host and 8.4 µs of model callbacks. The pre-host
  interval is charged conservatively. Its cause is unresolved.
- The detailed pressure audit also saw a 1,360.5 µs B draw on the
  coverage increase at turn 11, including 768.3 µs in the group
  command and 587.4 µs in the callbacks. That turn still has four
  cold shapes on both sides. Retain the finding outside the timed pairs.

**Return condition.** Keep both implementations. At the [first M2
gate](RUNTIME_IMPLEMENTATION_PLAN.md#m2-build-order), account for the
first planning pass and the edit and coverage change on turns 43/44 in one
draw. Include the other unmeasured preparation owners and the
[historical route residuals](RUNTIME_M2_BOUNDARY.md#reconciliation-of-the-five-saved-survey-ticks).
Retain service, immediate collision, stale handle rejection, contact and
save semantics. Keep the option off in gameplay and the final attempt in reserve.

## What changed in the game

The previous [world owner](RUNTIME_M2_PUBLICATION.md) still owns the
scene slot for up to 256 contiguous internal model collections.
During one callback the local option gives the group a table keyed by
the nine components of the world basis, the three components of the
box offset and its three dimensions. Equality is exact. Each table
entry refers to one immutable convex shape. The collection still owns
its placement IDs, shape **order**, local sharing by basis, readiness
and pending queue. Bodies and contacts stay in stock Jolt.

This uses the existing [PhysicsServer3D shape and body API](https://docs.godotengine.org/en/4.7/classes/class_physicsserver3d.html#class-physicsserver3d-method-body-add-shape).
The group builds only missing shapes. A shared shape can have users
in several collections. A hinge takes private copies before modifying
any of its shape data. The old shape stays alive until the last body
and the current pass have released their references.

| When | What happens in that turn |
| --- | --- |
| First use or focus change | Build the first instance of each required shape. Later identical parts in that pass attach the existing shape. Retain the original total work limits on bodies and parts. |
| Translation | Retain eligible hulls across retirement in this one callback. The old bodies still leave, their handles become stale, readiness is invalidated, the original selection runs and new bodies enter the same space in order. |
| Return in the same draw | Observe the actual parent transform again and repeat publication. The move is visible to the intervening physics step. The previous callback has already released its table. |
| Compound edit, different basis, pending or invalid input | Do not carry the previous collection's references across retirement. Compare exact current geometry for new admissions. Keep existing incomplete and invalid states. |
| Sharing table full | Stop adding keys after 256, the existing maximum number of parts admitted by one collection on a turn. Finish all due work normally. |
| End of a pass | Release all temporary references immediately. Only active geometry can keep a shared shape alive. No cross-frame cache of inactive shapes or outstanding worker job. |

The sharing limit bounds the table. It cannot guarantee a CPU deadline
for arbitrary cold or distinct content. This is a local debug build.
The installed game library, previous implementation, rendering settings,
save data, networking and engine are unchanged.

## Physical work

The proof checks all 135 batches at all 96 turn boundaries. Each of the
four pressure audits used 9,408 placement reads, 1,960 real rays through
posts and openings, 373 hits and 1,125 inspections of the eight original
vertices. Position, normal, shape index, readiness, owning placement,
collision filters, transforms, attached geometry and retirement matched.
The separate two-batch check still saw 38 changes in 636 reads.
The active group ended with no resident or pending body and no retained
geometry variant.

| Event | Registered / retired bodies | Attached shapes | Created A → B | Reused A → B |
| --- | ---: | ---: | ---: | ---: |
| 1 · First selection | 14 / 0 | 52 | 22 → 4 | 30 → 48 |
| 11 · Extend coverage | 51 / 0 | 193 | 4 → 4 | 189 → 189 |
| 26 and 27 · Edit, each | 1 / 1 | 4 | 0 → 0 | 4 → 4 |
| 44 · Replace the resident set | 33 / 65 | 68 | 17 → 3 | 51 → 65 |
| 57 and 58 · Remove then restore | 1 / 1 | 2 | 0 → 0 | 2 → 2 |
| 70 and 71 · Translate, each | 33 / 33 | 68 | 17 → 0 | 51 → 68 |
| 92 · Drain | 0 / 33 | 0 | 0 → 0 | 0 → 0 |
| **Full scene** | **167 / 167** | **459** | **77 → 11** | **382 → 448** |

The work retained 814 selections and 828 index visits. The 135 batches
use the same source mesh with two, three or four authored parts. That
is a favorable case for sharing across collections. Across a translation,
one collection can also reuse its own shapes even with no identical
neighbor. The cold collection arriving on turn 11 has no match in its
pass and still creates four shapes.

After timing, separate checks exercised a one-body-per-turn cap, an
offset change, scaling, rotation, a moving hinge, sibling destruction
and readiness across a translation. A second proof submitted 320 parts
on each of two turns. Both implementations registered all 320 and hit
the last part on both turns. A built 640 shapes in total. B built 384,
including the 64 beyond the table on the second turn. No publisher
skipped a due part after reaching the sharing limit.

## Scope and predeclared stop

Keep stock Steam Godot 4.7.2, bundled Jolt, AC, Legion Quiet Mode, the
real 60 / 120 / 60 physics demand and fixed 30 Hz authority. No scored
walk, saved world, renderer, power, engine, worker or solver change.

- Use two same-build A controls and five pairs A/B, B/A, A/B, B/A,
  A/B per load. Audit both sides separately with full membership,
  geometry and query checks. Cover private motion, changed data,
  teardown and limited admission. No retries for a better time.
- Require the same 96 state witnesses, stores, service, all 266 pressure
  changes, old-handle retirement, per-turn registrations, evictions and
  shape attachments. Only physical shape creation and reuse may differ.
  Stop comparison on any disagreement or unqualified capture.
- Sum actual collision preparation by process frame, including all
  publication passes, command spans and the measured actor reservation.
  Include cold and changed-floor costs, CPU, allocations, process peaks,
  drain and enclosing time through the following engine signal and
  inspection. Compare against same-build control variation.
- Every measured live draw must fit 750 µs. No cost regression, no
  late work and every complete physics step within 3,000 µs before
  claiming the simulation fits. Preserve failures and partial gains.
  Keep a mixed result disabled and uncommitted. Stop at the first open
  [implementation gate](RUNTIME_IMPLEMENTATION_PLAN.md#m2-build-order)
  and keep the last attempt in reserve.

## What was measured

A and B use one stock engine, one local structures library, one
[navigation and scene driver](RUNTIME_M2_HANDOFF.md) and identical
scripted commands. Only the explicit collision switch changes. The
small load has the two independent placement sets. The pressure load
adds 135 ordered collections. Keep the vehicle rate change, its 25
catch-up boundaries, the 30 Hz authority, 35 deliveries, all 518
readiness calls, 93 actor updates, 37 resident route units and six
final stores. The actor replacement uses the existing separated lanes.
Each process also includes a distinct 24-turn changed-floor sequence
and 32 idle turns.

Use [process frames](https://docs.godotengine.org/en/4.7/classes/class_engine.html#class-engine-method-get-process-frames)
to group the work even in headless mode. The measure includes these
non-overlapping intervals on the same 10 MHz clock.

- Count the actor reservation once on its actual draw. Count both
  command sources, including selection requests, edits and parent
  transforms. Add every model callback span between the scene markers.
  Read the actual engine frame numbers at both entry and publication.
- For the separate changed-floor sequence include the entire interval
  before the host and the model callback. This covers the scripted
  floor movement and navigation invalidation.
- Retain the complete 3 ms measurement independently. Each command
  and publication is already inside its turn. CPU, worker cycles and
  the two overlapping budgets are never added to elapsed time. The
  next process or physics signal and the final inspection are included.
  The end of a catch-up turn is the start of the next one.
- Record live engine byte and object changes around the publisher,
  cycle counters, thread switches, CPU time and process peaks. Net
  changes cannot see allocations released inside one interval. Windows
  thread times have coarse resolution. No graphics pass was run.
- Evaluate the collision component separately from the other systems.
  The wider preparation estimate adds the settlement and resident
  planning times reported during the 96 main turns. It is still a lower
  bound. It cannot certify all preparation in a streamed encounter.
  The additional crowd, item, model and streaming gates remain open.

Record one measurement per process for each row below. Report the two
medians over five fixed pairs per load. Count a saving or increase only
if it exceeds the absolute A/A difference, with a one-counter minimum
before normalization. Keep every failure. An audit deliberately does
more inspection than a timing run. The two original runs per load
pre-date command accounting. Retain them separately.

## Timed results

Each A/A row has two processes. A and B have five each. One process
contributes the actor reservation, 71 main draws containing 96 turns,
and 24 changed-floor draws. All values other than counts are in µs.
The last column counts late draws when the two measured planning
intervals are added. It is an incomplete lower bound for wider work.

| Case | Draws | Late collision | Peak charge | Peak turns 70+71 | Main >3 ms | Main peak | Floor >3 ms | Floor peak | Late with plans |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Small A/A | 192 | 0 | 201.2 | 54.3 | 0 | 2,618.2 | 0 | 2,878.6 | 0 |
| Small A | 480 | 0 | 191.5 | 74.2 | 0 | 2,425.6 | 0 | 1,875.0 | 1 |
| Small B | 480 | 0 | 310.8 | 64.5 | 0 | 2,177.8 | 0 | 1,549.2 | 0 |
| Pressure A/A | 192 | 0 | 744.5 | 744.5 | 0 | 2,244.2 | 0 | 2,091.3 | 5 |
| Pressure A | 480 | 4 | 1,805.8 | 1,805.8 | 3 | 4,654.7 | 1 | 3,015.5 | 11 |
| Pressure B | 480 | 0 | 723.4 | 409.4 | 1 | 3,044.0 | 0 | 2,853.8 | 2 |

Every idle turn fit its deadline. On pressure A, turns 20, 29 and 67
in pair 4 took 3,435.6, 4,654.7 and 4,283.1 µs. Changed-floor turn 6
in pair 1 took 3,015.5 µs. B's only timed miss is recorded above.
For pressure B, p95 and p99 through inspection were 1,398.2 and
2,197.0 µs across 480 main steps.

The ↓/↑ columns count pairs below or above the opposing measurement by
more than control variation. The smaller load is a negative control.
The named events in its rows use the same turn numbers without the
135-model commands. The combined time for both movement turns spans
**two** separate 3 ms deadlines.

| Elapsed µs | Small A → B | Spread | ↓/↑ | Pressure A → B | Spread | ↓/↑ |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Turns 70+71, collision and commands | 67.4 → 52.0 | 10.1 | 2/0 | 775.2 → 374.2 | 7.3 | 5/0 |
| Move and return, callbacks | 53.1 → 40.6 | 8.3 | 2/0 | 731.0 → 341.7 | 8.1 | 5/0 |
| Move and return, commands | 11.3 → 11.1 | 1.8 | 2/0 | 44.2 → 32.5 | 0.8 | 5/0 |
| First turn | 167.8 → 156.5 | 9.0 | 4/1 | 490.3 → 348.7 | 22.5 | 4/1 |
| Extend coverage | 11.1 → 7.8 | 0.3 | 4/0 | 380.9 → 379.3 | 161.7 | 0/0 |
| Replace resident set | 7.8 → 9.0 | 4.9 | 0/0 | 461.5 → 359.7 | 82.9 | 4/0 |
| Drain | 8.2 → 9.0 | 2.9 | 0/1 | 140.1 → 124.0 | 169.4 | 0/0 |
| Ten change turns, per turn | 33.5 → 29.5 | 2.7 | 2/0 | 251.8 → 195.1 | 14.5 | 5/0 |
| Other 86 turns, per turn | 13.7 → 13.3 | 3.2 | 0/0 | 20.5 → 19.7 | 0.4 | 3/1 |
| All 96 turns, per turn | 16.2 → 15.0 | 3.1 | 0/0 | 43.8 → 38.1 | 1.2 | 5/0 |
| Per measured draw, including admission and floor | 22.3 → 21.6 | 5.3 | 0/0 | 52.0 → 46.0 | 5.1 | 4/0 |
| Both complete turns combined | 1,504.7 → 1,178.8 | 1,238.7 | 0/0 | 3,037.2 → 2,099.5 | 86.7 | 5/0 |
| Deferred marker to engine signal, per turn | 200.0 → 194.5 | 24.7 | 1/0 | 202.8 → 211.4 | 7.7 | 2/1 |
| Complete step, per turn | 670.4 → 647.0 | 131.7 | 0/0 | 732.0 → 697.7 | 72.7 | 2/0 |
| Changed floor, per turn | 628.5 → 564.6 | 189.2 | 0/0 | 687.0 → 564.0 | 47.0 | 3/1 |
| Idle, per turn | 17.7 → 17.6 | 2.2 | 0/1 | 17.9 → 17.6 | 0.1 | 4/1 |
| Release calls | 5,866.8 → 5,954.2 | 1.9 | 3/2 | 6,450.8 → 6,496.7 | 237.8 | 2/3 |

Pressure publication including commands improved beyond spread in
all five pairs over the full scene and the ten change turns. For the
first turn the cost rose by 36.4 µs in one pair. First-turn publisher
cycles fell from 1,069,541 to 694,894 beyond the spread of 42,805
in all five pairs. The coverage increase on turn 11 showed no reliable
saving. Completion, disposal and first-use elapsed time remain mixed.

<details>
<summary>Cycles, memory, setup and release</summary>

| Main step counters | Small A → B | Spread | ↓/↑ | Pressure A → B | Spread | ↓/↑ |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Move and return, publisher cycles | 107,596 → 99,835 | 20,759 | 1/0 | 1,822,142 → 850,539 | 20,228 | 5/0 |
| Move and return, including commands | 133,060 → 126,452 | 25,351 | 1/0 | 1,929,086 → 928,092 | 18,821 | 5/0 |
| Move and return, net engine bytes | 280 → 280 | 1 | 0/0 | 600 → 600 | 1 | 0/0 |
| Publisher cycles per turn | 23,374 → 22,710 | 5,781 | 0/0 | 85,246 → 69,544 | 6,004 | 5/0 |
| Including commands per turn | 38,105 → 35,685 | 7,952 | 0/0 | 107,373 → 92,075 | 7,592 | 5/0 |
| Positive publisher byte deltas per turn | 345.3 → 345.3 | &lt;0.1 | 0/0 | 2,047.8 → 1,842.5 | &lt;0.1 | 5/0 |
| Positive publisher object deltas per turn | 0.00 → 0.00 | 0.01 | 0/0 | 0.00 → 0.00 | 0.01 | 0/0 |
| Main thread cycles per turn | 1,445,251 → 1,371,698 | 373,427 | 0/0 | 1,531,875 → 1,515,739 | 175,203 | 2/0 |
| Worker cycles per turn | 1,758,120 → 1,690,021 | 490,939 | 0/0 | 1,790,301 → 1,696,717 | 187,596 | 0/1 |
| Positive engine byte deltas per turn | 3,408.5 → 3,408.5 | &lt;0.1 | 1/1 | 4,629.4 → 4,436.1 | &lt;0.1 | 5/0 |
| Engine peak bytes | 732,593,018 → 732,593,162 | 1 | 0/5 | 732,593,214 → 732,593,358 | 1 | 0/5 |
| Private peak bytes | 819,183,616 → 822,804,480 | 1,961,984 | 1/2 | 819,654,656 → 818,950,144 | 331,776 | 3/1 |
| Working set peak bytes | 837,173,248 → 836,513,792 | 2,027,520 | 0/1 | 837,337,088 → 836,739,072 | 339,968 | 3/0 |

All cycle measurements are per main turn except rows for 70 and 71,
which sum both. Thread CPU for all 96 main turns in pressure was
62.500 → 78.125 ms on the main thread and 0 → 46.875 ms in the pool.
The small load saw 46.875 → 46.875 ms and 78.125 → 0 ms respectively.
The median sum of the publisher's CPU time increments was zero on
both loads. The cycle counter captured work between CPU time updates.

The publisher's positive byte changes decreased under pressure, while
the observed engine peak rose by 144 bytes in every pair on both loads.
No overall memory reduction is established. The collision library
is shared between the compared runs. Native allocator activity outside
the engine counters is visible only indirectly through process peaks.

Fixture construction including synchronization took 265.041 → 246.902 ms
in the small scene and 255.505 → 263.741 ms under pressure. Registering
the 135-model test catalogue separately took 2.939 → 3.082 ms.
This is pre-test setup in both versions. It does not fit a 750 µs live
allowance. No shape construction was moved to that setup. Live admission,
first publication, changes and drain are charged in the tables.
Release calls are reported separately from the live steps.

</details>

## Reproduce the checks

The [reader](../tools/analyze_world_draw.py) is offline. Its synthetic
tests work on a clean checkout. Reading the measurements also requires
the archived local captures from this machine.

```powershell
py -3 -B tools/test_analyze_world_draw.py
py -3 -B tools/analyze_world_draw.py --small 20261220T151635169810Z 20261220T153605444726Z 20261220T154113139406Z --pressure 20261220T151604499848Z 20261220T153518472120Z 20261220T153855505436Z
```

The following commands require the **local disabled experiment** and
its existing scene, resident and navigation libraries. They run protected
headless checks on the reserved runtime slot. No benchmark or capture
is part of normal game startup.

```powershell
py -3 -B tools/build_world_publication.py
py -3 -B tools/run_world_publication.py --draws deep pressure
py -3 -B tools/run_world_publication.py --draws deep small
py -3 -B tools/run_world_publication.py --draws pairs pressure
py -3 -B tools/run_world_publication.py --draws pairs small
```

The previous `--surfaces` path remains available. Both new sides keep
`--tf-owned-step --tf-world-turn --tf-world-residents --tf-scene-turn`
and `--tf-scene-library --tf-scene-support`. Both measure the draw with
`--draw-collision-check`. Only B adds `--tf-draw-collision`.

The earlier grouped fingerprint starts with `f2bd8758dfbb`. The new one
starts with `a05011d0c019`. Of the 43 earlier input entries, 37 remained
identical. Only the native structures group, trial library and receipt,
two test scripts and the runner changed. One observer script was added.
See [retention](DEVELOPMENT_RETENTION.md) for the private evidence.

<details>
<summary>Harness failures and diagnostics</summary>

Retain `20261220T152740754783Z`, which indexed the last row incorrectly,
and `20261220T152857516434Z`, where the separate one-turn cap test saw
two callbacks before inspection. The recorder now indexes by the host
step. The isolated cap test starts on the process signal and checks
for exactly one physics tick. The subsequent functional check
`20261220T153004342720Z` passed. Its detailed recorder measured a
770.5 µs edit draw. Keep it separate from the timed workload.

The first pressure reference audit (`20261220T153138617836Z`) failed
the state check on turn 55. The unmodified settlement actor planner
spent 950 µs and stopped after one route unit. It served ten more on
turn 56. This moved nine readiness calls across the boundary. All 21
units were served. All saved snapshots, registration, ray and geometry
results matched. The difference excludes this run from the comparison.

The revised recorder preallocated 116,640 audit cells and checked
actor service on the exact original calendar, including 11 units
on turn 55. The actor time guard, engine, inputs and collision library
stayed intact. All eight revised audits and 24 timed processes passed
the ownership, isolation, work and power checks. All four earlier
unchanged controls are retained. No timing run was repeated.

The revised audits recorded these peaks in launch order. Keep the
observer overhead inside each run. Do not mix audit and timing rows.

| Case A/A/B/B | Peak charge µs | Complete main misses | Peak main µs |
| --- | ---: | ---: | ---: |
| Small | 209.3 / 173.2 / 156.4 / 428.6 | 0 / 0 / 0 / 3 | 2,684.9 / 2,284.3 / 2,093.7 / 4,159.6 |
| Pressure | 719.4 / 938.2 / 486.3 / 1,360.5 | 8 / 10 / 5 / 4 | 4,978.1 / 5,132.4 / 4,496.2 / 4,317.0 |

</details>
