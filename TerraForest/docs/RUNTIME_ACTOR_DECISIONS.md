<!-- SPDX-License-Identifier: CC0-1.0 -->
# Publish actor decisions once per step

15 December 2026 · [Runtime design](RUNTIME_FRAME_PLAN.md#c-simulation-independent-of-character-art) · Open

**Keep the last completed decision in its native owner. Build the public
report when requested.** The current [awareness service](../addons/world_runtime/native/zombie_awareness.cpp)
returns a new dictionary with 23 fields each step, plus a suspension
marker when inactive. The [world host](../addons/characters/runtime/zombie_world.gd)
uses nine fields in this loop. It retains a previous state to detect the
first sighting that raises an alarm. The cost recurs with every active
resident regardless of whether an inspector is open.

The proposed hot interface carries state, goal, revision, moving,
combat, visibility, chase multiplier, wake speed and wake readiness.
Keep exact types and the original tick and roster order. An immutable
snapshot also retains the other fields, including clocks, for inspection.
One record belongs to one local handle, generation and completed tick.
A later lookup with any stale key fails. A previously returned public
dictionary must remain valid, independent of changes to the slot.

## How much can this solve?

The [tick analyzer](../tools/analyze_frame_budget.py) removes measured
intervals from a copy of the timeline while keeping every draw, step,
wait and other interval in place. Start by removing the two boundary
probes. Then price the **entire** host awareness phase at zero. This
includes sensing, state transitions and some navigation setup beyond
reporting. For scale, also remove the measured body movement and animation
spans, then body intent including the motion guard. Each row accumulates
these exclusions. Keep guard, support and other nested probes out of
the sum. Engine work outside these spans stays in the timeline.
This calculation bounds the named intervals on this schedule only.
It cannot model changes in catch-up, queues or service order.

The [14 December settlement](../reports/checks/20261214T161802667382Z/run.json)
and [apartment](../reports/checks/20261214T162513828686Z/run.json)
captures use save `a1756cbf76d4`. These two historical receipts predate
the private desktop result field. See the [original intervals and probe
limitations](RUNTIME_TICK_TRIALS.md#what-must-fit-between-physics-ticks).
Source files changed during the [first](../reports/checks/20261215T200052275523Z/run.json)
and [second](../reports/checks/20261215T202004218242Z/run.json) attempts
on the newer save. Exclude their timings.

| Cumulative zero-cost assumption | Settlement steps >3 ms | Apartments steps >3 ms | Settlement draws >10 ms / late 61 | Apartments draws >10 ms / late 61 |
|---|---:|---:|---:|---:|
| Boundary probes | 1,783 | 1,730 | 1,817 / 441 | 1,266 / 36 |
| Also host awareness | 1,757 | 1,537 | 1,817 / 378 | 1,097 / 30 |
| Also body movement and animation | 972 | 418 | 1,817 / 228 | 632 / 23 |
| Also body intent | 287 | 57 | 1,817 / 161 | 432 / 20 |

Each route had 1,804 steps. The saved route had 2,017 draws, the
apartments 3,347. Even the last row leaves every settlement draw that
exceeded 10 ms after probe removal above that threshold.

## How large a change is needed?

For each tick subtract everything outside the resident host and body
callbacks from 3,000 µs, ignoring the two boundary probes. The remainder
is what those two owners could jointly spend on that tick. Include the
engine tail in other work. Divide any shortfall by that same tick's
measured joint cost before taking percentiles. A negative remainder
means the rest of the tick already missed. Never budget against an
average actor cost or subtract independent percentiles.

| Historical sample | Steps | Joint median µs | Available median / p05 µs | Required cut median / p95 | Steps impossible even at zero |
|---|---:|---:|---:|---:|---:|
| Settlement, all | 1,804 | 3,326.5 | 1,967 / 1,539 | 42.0% / 63.5% | 1 |
| Settlement, 16 of 16 ticking | 424 | 3,884 | 1,901 / 1,522 | 50.6% / 67.3% | 0 |
| Apartments, all | 1,804 | 2,579.5 | 2,034.5 / 1,685 | 22.1% / 51.1% | 2 |
| Apartments, 12 of 12 ticking | 1,543 | 2,579 | 2,042 / 1,699 | 21.8% / 48.5% | 2 |

**A faster script bridge alone cannot close this gap.** At 16, keep only
movement, animation and motion guards within the resident system.
Even with all other host and body work free, 117 of the 424 ticks
still exceeded 3 ms. Include route planning and resident readiness and
that rises to **379 of 424**, median 3.608 ms. The two counts at 12 in
the apartments were 46 and 385 of 1,543. These populations occupy
different parts of each route. Do not infer the incremental cost of
a resident from the difference between samples.

## Current save check

Two 30-second Wild Forest sprints on 15 December used the same
source `dc91f4d80d4b`, save `7ea99014b9fe`, engine `12310c74bdda`
and walking test `7d20cb21c7b3`. Both ran uncapped at 1920 × 1080 and 1× on private desktops
with the ordinary owner and detailed tick timers. All steps reconciled
to the recorded frames. Streamed occlusion stayed off. These diagnostics
measure the size of the job. They do not compare a treatment, show
an improvement over another save or qualify normal play.

| Diagnostic | [Settlement](../reports/checks/20261215T202752413708Z/run.json) | [Apartments](../reports/checks/20261215T202528188884Z/run.json) |
|---|---:|---:|
| Frames / steps / FPS | 1,777 / 1,806 / 59.11 | 2,846 / 1,804 / 94.75 |
| Median / p95 / p99 / max ms | 16.088 / 23.539 / 29.076 / 41.156 | 10.691 / 16.235 / 19.856 / 30.115 |
| Worst 60-frame mean ms | 21.9284 | 14.3593 |
| Draw intervals over 10 / 13.1148 ms | 1,745 / 1,696 | 1,709 / 589 |
| Late at 61 / 60 | 779 / 688 | 133 / 121 |
| Mean step / other time per draw ms | 4.935 / 11.901 | 4.391 / 7.771 |
| Draws already over 10 ms in drawing alone | 241 | 38 |
| Peak private / dedicated GPU GiB | 4.284 / 1.668 | 4.292 / 1.668 |
| GPU MHz min / median / max | 1,965 / 2,422.5 / 2,520 | 2,040 / 2,257.5 / 2,445 |

Both private peaks exceeded the 4 GiB warning. Keep every interval
including waits. Clock ranges differ, and both routes include the
cost of detailed probes. Compare within each recording only.

| Full resident roster | Settlement, 13 | Apartments, 12 |
|---|---:|---:|
| Steps | 1,196 | 1,541 |
| Joint median / available median µs | 3,667.5 / 1,984 | 3,033 / 1,915 |
| Required cut median / p95 | 46.0% / 65.1% | 38.0% / 66.7% |
| Over 3 ms keeping three spans / five spans | 85 / 1,194 | 214 / 811 |
| Median step keeping the five spans, µs | 3,435.5 | 3,053 |

At 13, planning averaged **839.3 µs** and resident readiness
251.6 µs. At 12 in the apartments the respective means were 316.1
and 304.6 µs. Do not equate time in the host's whole navigation call
with the planner's cooperative 750 µs limit. That check follows each
work unit. Setup, a complete last unit and reporting can take it past
the target. A faster query can buy more completed work in the same
time. Track work delivered and result age alongside elapsed cost.

Even if the settlement reached 3 ms per step, 60 such steps would
leave 8.2 ms per draw at 100 FPS on average. Its observed 11.901 ms
per draw outside physics still needs about **3.70 ms per draw** of overlap
or removal under that assumption. In the apartments 127 of 133 late
draws had one step and six had multiple steps. Test steady drawing
and the resident system together. Changing the catch-up policy alone
cannot address those one-step costs.

## Work inside the navigation pass

The local `--tick-detail planning` observer retains the counters
from [each native advance](../addons/world_runtime/native/actor_navigator.cpp)
before catch-up can overwrite them. Four [edge timers](../addons/world_runtime/native/actor_route.cpp)
measure separate parts of that call. The remainder includes setup, graph
work, unclassified calls and reporting. Resident readiness, planner
readiness and the live motion guard are three distinct readings.
Count tested edges even when they fail. An edge can issue many support
rays. A unit need not test an edge.

The observer changed the harness to `664883634ac0`, source
`696f6558b193`. Keep these two diagnostic 30-second sprints on
the same save separate from the body captures above. Both retained
all 57 fields per tick, with no overflow or source changes.

| Navigation per step or route total | [Settlement](../reports/checks/20261215T203503581852Z/run.json) | [Apartments](../reports/checks/20261215T203738580370Z/run.json) |
|---|---:|---:|
| Steps / units / edges | 1,806 / 17,663 / 16,837 | 1,803 / 5,999 / 5,830 |
| Native median / p95 / p99 / max µs | 803 / 896 / 995 / 1,163 | 19 / 839 / 878 / 1,650 |
| Native mean / host call mean µs | 772.51 / 787.99 | 282.01 / 296.87 |
| Support / readiness mean µs | 508.65 / 79.06 | 202.30 / 26.67 |
| Clearance / hazards / remainder mean µs | 99.25 / 45.20 / 40.36 | 10.23 / 16.53 / 26.26 |
| Support requests / exact hits / casts | 409,531 / 169,459 / 240,072 | 139,301 / 16,975 / 122,326 |
| Shapes / sweeps / water batches | 32,631 / 16,988 / 16,640 | 5,833 / 5,831 / 5,830 |
| Readiness probes / cache hits | 7,540 / 9,513 | 2,475 / 3,355 |
| No work units / at count limit / ≥750 µs | 101 / 1 / 1,699 | 1,181 / 0 / 573 |
| Passes with regional limit / ≥750 µs among those | 1,694 / 1,694 | 562 / 555 |
| Total thread cycles / sampled CPU ms | 3,443,995,691 / 1,500 | 1,225,406,615 / 484.375 |
| Frames / mean FPS / worst 60 mean ms | 1,956 / 65.08 / 19.6256 | 3,181 / 105.96 / 17.3383 |
| Frame median / p95 / p99 / max ms | 15.136 / 19.488 / 24.509 / 32.051 | 9.654 / 14.300 / 20.065 / 38.695 |
| Over 10 / over reserve / late 61 / late 60 | 1,871 / 1,750 / 453 / 396 | 1,369 / 268 / 82 / 74 |
| Private / GPU peak GiB | 4.400 / 1.651 | 4.279 / 1.659 |
| GPU MHz min / median / max | 2,085 / 2,520 / 2,535 | 2,040 / 2,280 / 2,490 |

The settlement used **65.8% of native planning time on support**
despite a 41.4% exact hit rate. The apartments spent 71.7% on support
with a 12.2% hit rate. The planner had no work units in 1,181
apartment steps. Its busy 48-unit passes averaged 808.01 µs, close
to the settlement's 818.45 µs. The main difference is how often
that level of demand appears.
All settlement passes with the 48-unit limit took at least 750 µs.
None completed 48 units. The median was nine. Only one 12-unit
pass reached the count limit. These counts show high demand.
A final duration alone cannot identify the exact stop condition.
The CPU counter advances in coarse increments. Summing many short
samples can exceed elapsed time. Do not divide that sum by wall
time to estimate utilization. Clock variation and both memory
warnings also preclude a qualification claim.

**The [follow-up replay](RUNTIME_SUPPORT_REPLAY.md) traced the misses.**
Across the two policy-aware captures, 73 of 73 publications were
scoped changes to the set of conditional obstacles. A history that
rejects every policy change saved zero casts there, despite reducing
real work on the fixed geometry test. The next steps below remain
the decision rules for testing alternatives.

The [existing exact cache](../issues/runtime-performance/navigation-query-cache-2026-11-09.md)
already keeps 65,536 entries per navigator. The [regional graph](REGIONAL_NAVIGATION.md)
supports local invalidation. Support ray generations still change on
every publication. Hit counts alone cannot distinguish first visits,
changed sample coordinates, direct-mapped replacement and stale
generations. No gain from a larger cache is established.

1. In a bounded native shadow pass, classify misses by exact floating
   point origin and endpoint, policy, revision and overlapping edit.
   Count occupancy, replaced keys and time since last use. Keep the
   present answer authoritative. Never round a key or skip a sample.
2. If unrelated publications dominate, test reuse only when the entire
   ray segment is outside every intervening old and new affected volume.
   Treat unknown geometry, missing history, exclusion changes, recipient
   changes and provider changes as global invalidations. Keep policy
   changes and movement guards live. Compare each answer and all routes.
3. If first visits dominate, compare a native static support query
   against live casts at every adaptive sample. Preserve the actual hit,
   elevation, normal and ordering across stairs, seams, ceilings, gaps,
   doors, edited terrain and overlapping shapes. Fall back on any
   ambiguous coverage. Require faster completion at identical work,
   followed by shorter service age under the real scheduler. Do not
   shorten the 750 µs limit or reduce the support density to claim a win.

## Replay the producer boundary

Use the real awareness service for 300 deterministic steps with 6
and 16 residents. Include all nine states, stalled routes, sight loss,
hearing, sleep, wake, 39 and 104 suspended decisions, and replacement
of the first actor under its old ID at step 160. Compare the ordered
ID, generation, tick and serialized reports from `advance` against
native reconstruction. Check `status` too, after removing the optional
suspension field. Require exact bytes, all three stale-key rejections,
one held report through reuse and rejection beyond the trace limit.

The local debug replay freezes these 1,800 and 4,800 results before
timing. It compares two ways of publishing the same values. Both
overwrite one bounded window in place. No actual NPC reads it.

* **Full** constructs a fresh dictionary for every record with the
  same field order and types as the service. It already has the state
  string and numeric values. It pays no field extraction or script
  dispatch. This is a reconstruction of report creation. A separate
  calibration calls the real `status` from script once per agent.
* **Rows** copies every complete record into the current window.
  Materialize dictionaries only for requested details. Compare no
  readers, one rotating reader per tick and every actor inspected.
  The latter is a pressure test for tools and legacy consumers.

Warm up one pass per case and verify the nine decision fields and
requested reports. Measure 24 passes of 300 steps. Each pass includes
individual wall timer reads. Check its last tick outside timing.
Input generation, setup, checking and the calibration are separate.
Cycle and CPU totals use the calling thread. Thread CPU readings
are coarse enough to return zero for a short run. Peak private
commit is sampled for the whole headless process. No GPU work or
GPU telemetry is required for this isolated CPU question.

The [failed pilot](../reports/checks/20261215T200912008409Z/run.json)
tried to finish a second wake on actors that were never replaced.
Repeat that wake only for the replacement. Restart both controls.
The new digest prefixes are `fca8df0f90d8` and `cf0b8b3c9e63`.
Require the same engine, script and native binaries across all runs.

The [first control](../reports/checks/20261215T201152731770Z/run.json)
and [second control](../reports/checks/20261215T201207299088Z/run.json)
precede three full then rows pairs. All eight runs passed on private
desktops with exclusive runtime monitoring. Engine `12310c74bdda`,
test `96ecfb5e1993`, debug runtime `360528bb57f1`, debug world owner
`e5b616bf9694`. No timing comparison across different binaries.
The real report calibration median was 24–30 µs at six and 66–80 µs
at sixteen per roster, including agent lookup and script calls.

| Pair and receipts | No readers, 6 actors µs | One, 6 µs | All, 6 µs | No readers, 16 actors µs | One, 16 µs | All, 16 µs |
|---|---:|---:|---:|---:|---:|---:|
| 1 [Full](../reports/checks/20261215T201238588797Z/run.json) [Rows](../reports/checks/20261215T201251937469Z/run.json) | 30.20 → 0.95 | 30.81 → 7.43 | 25.98 → 31.34 | 69.68 → 1.67 | 67.35 → 5.35 | 74.97 → 74.15 |
| 2 [Full](../reports/checks/20261215T201308963995Z/run.json) [Rows](../reports/checks/20261215T201323160603Z/run.json) | 24.68 → 0.39 | 24.69 → 4.57 | 23.91 → 27.30 | 70.03 → 1.05 | 67.45 → 5.48 | 81.04 → 76.75 |
| 3 [Full](../reports/checks/20261215T201708754521Z/run.json) [Rows](../reports/checks/20261215T201727614856Z/run.json) | 24.24 → 0.38 | 25.94 → 4.39 | 29.30 → 24.09 | 66.37 → 0.98 | 72.38 → 5.20 | 64.95 → 73.02 |

Values are elapsed means per roster tick including timer reads.
Control spread is the absolute difference in cycles divided by the
lower control. Positive paired percentages mean fewer cycles.

| Actors / readers | Control spread | Pair 1 | Pair 2 | Pair 3 | Reports built per run and case, full → rows |
|---|---:|---:|---:|---:|---:|
| 6 / 0 | 28.65% | 98.63% | 98.38% | 98.34% | 43,200 → 0 |
| 6 / 1 | 22.35% | 77.85% | 82.43% | 82.35% | 43,200 → 7,200 |
| 6 / 6 | 15.98% | −21.52% | −12.58% | 17.66% | 43,200 → 43,200 |
| 16 / 0 | 29.98% | 98.54% | 98.50% | 98.50% | 115,200 → 0 |
| 16 / 1 | 21.52% | 91.77% | 92.01% | 92.79% | 115,200 → 7,200 |
| 16 / 16 | 12.20% | −0.78% | 4.15% | −5.13% | 115,200 → 115,200 |

**Keep the sparse publication result.** At 16 with one reader,
each of the three 7,200-step measurements took
484.375 ms of thread CPU for full output versus 46.875, 31.250 and
46.875 ms for rows. Their tick p95 fell from 72.6, 69.6 and 103.4 µs
to 6.1, 5.8 and 5.3 µs. Full inspection is mixed. Even without readers,
the worst measured tick in the first 16-body pair rose from 360.2
to 3,668.9 µs despite the reduced cycles. Attribution of isolated
peaks and clock matching remain open. No gameplay timing credit.

Decision fields occupy 64 bytes, the full retained input 176 bytes
and the 16-slot window 3,072 bytes including optional dictionary
handles. Replay storage adds 316,800 or 844,800 bytes. These sizes
exclude referenced strings, keys and heap storage. Dictionary counts
measure constructions. Allocator totals remain unknown. Sampled private peaks
were 185.25–185.82 MiB. Engine static peak was 154,968,843 bytes in
all eight processes. No reduction in process memory established.

## Next proof on the full owner

Measure the existing host and all resident callbacks together under
a recorded service schedule. Use one bounded native array in roster
order. Bind identity, profile and local handles once on admission.
Keep updates sequential wherever one changes the next actor's input.
Take each current transform at its decision point. Submit an independent
readiness batch only across a proven read-only interval. On any
unverified callback, recheck the remainder in order. Feed the confirmed
decision directly into steering and the same grounded controller.

The first run should shadow the actual owner without controlling a
single actor. Match every requested and consumed query, eligibility,
goal revision, velocity, contact, transform, animation event and wake.
Include suspended and removed residents. Separate animation sampling
from applying bones and the engine's next signal. Keep one live physics
step per body. Record the joint cost at the same occupancy and service
age, including retries, allocation and publication. Use the recorded
3 ms remainder on each tick to judge the size of the residual.
Run the independent [draw work](RUNTIME_FRAME_PLAN.md#first-three-experiments)
in parallel as a design effort. These tick savings cannot pay for frames
that already exceed 10 ms drawing alone.

## Integration decision

1. **Keep the native transition and the consumer together.** Write into
   the current slot directly from the existing authority. Decoding the
   current public dictionary to create a row would pay both costs.
   Keep the separate report API, including its legacy consumers.
   A subscriber asking about the completed step must see that step's
   state, even if callbacks later change the underlying agent.
2. **Preserve order across actors.** Treat a sighting, alarm, response,
   revised roam destination and wake as ordered events. A decision can
   change a later peer's input in the same step. Keep physical contact
   and clearance live. Never collapse ordered events into the latest
   state. Replay the [same planning service](RUNTIME_SPACING.md#replay-the-service-schedule)
   and then test natural deadlines, including interruption and slot reuse.
3. **Use a narrow interface for extensions.** A module requests typed
   state and events for an authorized handle. Bind fields once. Use
   [existing replication descriptors](RUNTIME_NETWORK_SELECTION.md) for
   approved public values, with durable IDs and the host's sequence.
   No local pointers, raw record bytes, debug fields or per-actor
   network round trips. Test a second actor family, unload, rejoin,
   save and reload before treating this as a common interface.
4. **Measure the consuming host.** Compare complete host cost and event
   streams including alarms, movement, query results, attacks and wake.
   Count real script readers and allocations. Price full inspection
   separately. Require matched full-quality travel runs, memory and
   motion review under the [adoption criteria](FRAME_HEADROOM.md#delivery-order-and-return-criteria).
   Keep the local switch disabled and uncommitted. No change to
   normal simulation, visuals, population, occlusion or the wire format.

## Reproduce

From TerraForest. The [reader](../tools/analyze_actor_intent.py) accepts
two full controls followed by full/rows pairs. It reads ready or
archived logs in memory.

```powershell
$ids = @(
    '20261215T201152731770Z',
    '20261215T201207299088Z',
    '20261215T201238588797Z',
    '20261215T201251937469Z',
    '20261215T201308963995Z',
    '20261215T201323160603Z',
    '20261215T201708754521Z',
    '20261215T201727614856Z'
)
$checks = $ids | ForEach-Object { "reports/checks/$_" }
py -3 -B tools/analyze_actor_intent.py @checks
py -3 -B tools/analyze_frame_budget.py reports/checks/20261214T161802667382Z reports/checks/20261214T162513828686Z | ConvertFrom-Json | ForEach-Object { $_.tick_work.decision_sensitivity }
py -3 -B tools/analyze_frame_budget.py reports/checks/20261215T202752413708Z reports/checks/20261215T202528188884Z | ConvertFrom-Json | ForEach-Object { $_.tick_work.decision_sensitivity }
py -3 -B tools/analyze_frame_budget.py reports/checks/20261215T203503581852Z reports/checks/20261215T203738580370Z | ConvertFrom-Json | ForEach-Object { $_.tick_work.planning }
Push-Location tools
py -3 -B -m unittest test_analyze_actor_intent test_analyze_frame_budget
Pop-Location
```

Repeat only with the local debug trial retained. It uses
`addons/tf_runtime/engine/intent_lab.cpp`, the shared debug registration,
the crowd test switch and receipt-owned log rotation. Use the existing
matching DLL. When a build is necessary, coordinate access, then run

```powershell
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from development_storage import admit; admit(report_bytes=2*2**20,scratch_bytes=64*2**20,world_bytes=0)"
if ($LASTEXITCODE -ne 0) { exit 1 }
py -3 -B tools/build_native.py --addon tf_runtime --target template_debug
```

Record the two controls before the pairs. The walking checks are
separate diagnostic baselines with no change to the live producer.

```powershell
$lab = @('zombie_pressure','--headless','--timeout','120','--require','CROWD_STEPS checks=2 failures=0','--','--lab-exclusive-runtime','--lab-runtime-watch','--crowd-steps','--intent-lab')
foreach ($mode in 'full','full','full','rows','full','rows','full','rows') {
    py -3 -B tools/run_godot_check.py @lab "--intent-mode=$mode"
    if ($LASTEXITCODE -ne 0) { break }
}
$walk = @('--source','Wild_Forest','--seconds','30','--pacing','uncapped','--sprint-jump','--sample-clocks','--wait-idle','--tick-detail','bodies')
py -3 -B tools/run_walking_lab.py @walk --start saved
py -3 -B tools/run_walking_lab.py @walk --start flats --building-front
$walk[-1] = 'planning'
py -3 -B tools/run_walking_lab.py @walk --start saved
py -3 -B tools/run_walking_lab.py @walk --start flats --building-front
```

The [private compilation check](../reports/project_script_compilation/7fad82dd18d2282a6d20c60e5446164c2d593d70f5302f4710c73bfd15c86fdc/summary.archive.json)
compiled 1,953 of 1,953 scripts with unchanged inputs. The launch
policy checks passed. The wider suite ran 302 tests with one skip.
The offline audit re-read all eight successful headless checks and
six matched walks, including archived logs. Keep the two source
changes and the failed pilot outside the comparisons.

Follow [retention limits](DEVELOPMENT_RETENTION.md#actor-decision-reports-2026-12-15).
Original AI-assisted test, design and analysis of existing TerraForest
code at the user's request for measurable native simulation headroom.
No imported dependencies, code or assets.
