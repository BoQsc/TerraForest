<!-- SPDX-License-Identifier: CC0-1.0 -->
# How much does spacing cost, and why did the encounter change?

15 December 2026 · [Runtime plan](RUNTIME_FRAME_PLAN.md#c-simulation-independent-of-character-art) · [Navigation standard](NAVIGATION_STANDARD.md)

**Keep the compact native scan for further tests. Keep normal play
unchanged.** With 16 active residents it took 25 µs at the median,
including reading positions and delivering steering, versus 100–100.5 µs
for the original loop. A spatial grid had the same median. Changing
the amount of navigation work delivered each tick changed damage
even with the original spacing loop. Preserve the authoritative
order of navigation decisions when testing a faster subsystem.

Saving 75 µs once per 60 Hz tick would free about 4.5 ms of processor
time **per second** for one group at this size. That calculation
uses medians and assumes one invocation per tick. It cannot explain
the [settlement frame deficit](RUNTIME_DRAW_COSTS.md). The point of
this change is to support growth without a per-pair scripting cost.

## Separate work from elapsed time

The [scene owner](../addons/characters/runtime/zombie_world.gd)
updates navigation, then spacing. Its [native planner](../addons/world_runtime/native/actor_navigator.cpp)
rotates through planning agents. It bounds work to 12 steps, or
48 with regional planning, and checks for 750 µs elapsed after
each step. A change in execution time can therefore change which
results actors can use. The cap is checked between steps. It cannot
limit the duration of a step already in progress.

The first [unprepared control](../reports/checks/20261215T135718565691Z/run.json)
had zero peer contacts and zero damage. Reject it. Start after three
physics ticks, as in the stair test, and require at least 12 residents
to move over a metre. All 16 moved in the main comparisons. The
first four moving runs below used the normal clock, a seeded
16-actor pursuit, a moving target and 420 physics ticks. The spacing
operation runs at the same point in the real host update. The test
subclass changes only that operation. In every mode a separate
read-only check compared both native answers to the applied vector
and compared the two sets of peer memberships after the update.

| Mode in execution order | Work at ticks 7 / 8 / 9 / 10 | Total work | Peer contacts | Damage |
|---|---|---:|---:|---:|
| [Original A](../reports/checks/20261215T135804548606Z/run.json) | 12 / 3 / 12 / 5 | 401 | 1,400 | 88.8 |
| [Direct B](../reports/checks/20261215T135822347707Z/run.json) | 5 / 12 / 12 / 3 | 347 | 1,124 | 60.6 |
| [Grid](../reports/checks/20261215T135840322483Z/run.json) | 12 / 12 / 8 / 0 | 359 | 1,106 | 70.8 |
| [Original again](../reports/checks/20261215T135925992988Z/run.json) | 12 / 10 / 10 / 0 | 377 | 1,156 | 81.0 |

The first six work counts were 12 in all four cases. The original
disagreed with itself on repeat. A later [original](../reports/checks/20261215T140038858792Z/run.json)
and [repeat](../reports/checks/20261215T140056546580Z/run.json)
agreed on 70.8 damage and the steering digest but differed in the last
60-tick combined digest. That version lacked separate per-tick hashes.
Leave the cause of that difference open.

## Replay the service schedule

Use the work counts from A and B as inputs. Run the same round-robin
planner, live queries and physics. In a separate debug-only headless
test, stop planning after exactly the recorded amount of work for
that tick. Keep the 12/48 work limit. Fail if the planner cannot
supply the requested work. No recorded position, route, steering or
contact is supplied. This deliberately isolates delivered work from
the wall clock. It does **not** justify removing the elapsed-time guard
in play. The [first hash check](../reports/checks/20261215T140141566696Z/run.json)
failed on zero-byte updates for no slides. The corrected test still
hashes the floor flag and slide count on every sample.

All six corrected runs had the same engine, script and native binaries.
Each exercised 6,720 actor samples. Times below are **median / p95 /
worst in µs**. Spacing includes the GDScript bridge and applying the
result. Owner time includes target motion and the host update with
navigation and spacing. It excludes later actor physics and the
independent verification. Never add these two columns.

| Schedule | Mode in run order | Spacing µs | Owner µs | Planning ≥750 µs, ticks |
|---|---|---:|---:|---:|
| A | [Original](../reports/checks/20261215T140222577677Z/run.json) | 100.5 / 138 / 1,466 | 429 / 970 / 2,724 | 0 |
| A | [Direct](../reports/checks/20261215T140240584958Z/run.json) | 25 / 27 / 70 | 348 / 691 / 1,571 | 0 |
| A | [Grid](../reports/checks/20261215T140258577751Z/run.json) | 25 / 28 / 67 | 346 / 709 / 2,041 | 3 |
| B | [Grid](../reports/checks/20261215T140317525482Z/run.json) | 25 / 29 / 52 | 344 / 693 / 3,924 | 1 |
| B | [Direct](../reports/checks/20261215T140335681672Z/run.json) | 25 / 31 / 172 | 346 / 736 / 2,750 | 1 |
| B | [Original](../reports/checks/20261215T140355038750Z/run.json) | 100 / 125 / 235 | 423 / 849 / 3,124 | 2 |

Within each schedule all three methods matched the complete steering
and membership digest, all seven combined blocks and all 420 hashes
in each of five streams. A yielded 34,844 directed neighbors, 1,400
peer contacts and 88.8 damage. B yielded 33,194, 1,124 and 60.6.
The grid's worst full owner update rose on B. The 750 µs column is
total planning duration. It does not say where the production guard
would have stopped.

With **only the schedule changed** between the two original controls,
the first differing samples were as follows. Ticks start at one.

| Observation | First different tick | Differing ticks out of 420 |
|---|---:|---:|
| Navigation work | 7 | 63 |
| Motion, floor normal, goals, navigation target and steering | 7 | 414 |
| Action and awareness state | 8 | 95 |
| Clip and animation cursor | 8 | 413 |
| Floor flag and ordered slides, peer indices, normals and points | 9 | 412 |
| Cumulative target damage | 233 | 75 |

The motion stream includes decision inputs. Its first difference
does not by itself locate the first body displacement. Slides
distinguish the player, other residents in roster order and other
surfaces as a group. These are engineering checks in one arena.
The older [combined changes](FRAME_HEADROOM.md#active-zombie-crowds)
and the [bare collision mismatch](RUNTIME_TICK_TRIALS.md#separating-the-body-from-its-representation)
remain open. This test cannot retrospectively explain either.

## Restore the ordinary clock and swap the schedules

Run original, direct, original with the normal time guard. Then
take each run’s 420 work counts and replay them using the opposite
spacing method. These six processes used the same inputs and binaries
as the controlled tests above, including the separate hash streams.

| Source → replay | Work | Peer contacts | Damage | Spacing median µs | Owner p95 / worst µs |
|---|---:|---:|---:|---:|---:|
| [Original](../reports/checks/20261215T140427218275Z/run.json) → [direct](../reports/checks/20261215T140534932650Z/run.json) | 354 | 1,422 | 96.6 | 98 → 26 | 851 / 4,129 → 938 / 4,821 |
| [Direct](../reports/checks/20261215T140444911599Z/run.json) → [original](../reports/checks/20261215T140613093315Z/run.json) | 359 | 1,106 | 70.8 | 25 → 99 | 784 / 2,857 → 977 / 2,536 |
| [Original again](../reports/checks/20261215T140502657199Z/run.json) → [direct](../reports/checks/20261215T140553718600Z/run.json) | 382 | 1,707 | 62.4 | 94 → 26 | 813 / 2,775 → 858 / 2,980 |

All five streams matched at **every tick within each pair**. Both
original controls ran with ordinary limits. At tick 2 the first
completed 12 units with 526 µs reported planning time and the other
seven with 778 µs. Their motion streams first differed on tick 9
and damage on tick 236. On tick 7 the first control took 1,624 µs
for eight units. Counts alone cannot guarantee an elapsed deadline.

Keep the unchanged controls, including these failures of repeatability.
The slower owner tails in both original-to-direct swaps prevent
claiming a general win. These pairs also change the planner’s stop
condition, so a timing difference cannot be assigned solely to
spacing. The two controlled schedules above isolate the loop more
closely. None of the runs measured rendered frame times.

## Where the index pays for itself

The [forward](../reports/checks/20261215T135517073367Z/run.json)
and [reverse](../reports/checks/20261215T135606555201Z/run.json)
matrix used the original scene spacing method on lightweight test
nodes, a packed native direct scan and an indexed variant. The native
calls take positions, goals and active flags. Callers deliver steering
in snapshot order. For the trial the bridge packs and writes the
arrays in GDScript. Include that work in the comparison. A production
path should consume the existing native owner span directly, with
no per-actor script dispatch.

The index assigns each living participant to a 1.25 m cell in XZ.
Each of 256 hash buckets contains a 128-bit membership mask. Union
the nine nearby buckets and visit ascending set bits. Hash collisions
can add candidates. The original height, distance, direction, tie
and length tests still decide the answer. Preserve resident order
for ties and floating-point addition. Rebuild the masks each step
so movement and slot changes cannot leave stale entries. The query
is bounded to this test size. Reject invalid positions and oversized
snapshots. No live residency or navigation limit was raised.

The two orders cycled all six invocation permutations, with six
warmups and 120 measured samples per cell of the matrix. Groups of
four moved across cell boundaries. In the dense test every eligible
peer was close. There were also 12 measured edge cases at 16,
including overlap, exact thresholds, negative coordinates, no goal
and inactive actors. Each order checked 59,232 measured output vectors.
Both candidates matched the original bytes and each other’s membership
masks. Both orders reproduced all 11 result digests. A separate
read-only 240-tick check matched 3,840 live steering vectors per
process, including 16,886 accepted directed neighbors.

Each time is a median in µs, **first order / reverse order**.
Counts are directed pairs considered over 120 samples per order.
Populations over 16 are synthetic snapshots only.

| Layout | N | Original | Direct | Grid | Direct candidates | Grid candidates |
|---|---:|---:|---:|---:|---:|---:|
| Groups | 6 | 12 / 12 | 4 / 4 | 4 / 4 | 3,232 | 1,506 |
| Dense | 6 | 13 / 12 | 4 / 4 | 4 / 4 | 3,232 | 3,232 |
| Groups | 16 | 67 / 67 | 8 / 8 | 8 / 8 | 25,924 | 5,178 |
| Dense | 16 | 81 / 79 | 9 / 9 | 10 / 10 | 25,924 | 25,924 |
| Groups | 32 | 268.5 / 252 | 18 / 15 | 17 / 15 | 106,757 | 12,308 |
| Dense | 32 | 345 / 313.5 | 23 / 20 | 23 / 22 | 106,757 | 106,757 |
| Groups | 64 | 1,105 / 969 | 35 / 31 | 32 / 29 | 435,430 | 30,108 |
| Dense | 64 | 1,443 / 1,290 | 60 / 54 | 61 / 56 | 435,430 | 435,430 |
| Groups | 128 | 3,893.5 / 3,995 | 72 / 73.5 | 58.5 / 61 | 1,754,786 | 92,132 |
| Dense | 128 | 5,195.5 / 5,077 | 166 / 160 | 169 / 163 | 1,754,786 | 1,754,786 |

The large dispersed groups provide a reason to keep the grid available.
At 128 it eliminated 94.7% of candidate checks but reduced median
whole-call time by only 12.5–13.5 µs compared with the native scan.
The reverse grouped grid peak was 2,898 µs versus 124 µs direct.
At 64 dense, grid peaks reached 3,440 and 1,723 µs. Do not select
an index solely by object count or the number of rejected pairs.
Keep the simpler scan as the next candidate at current sizes.

## Architecture decision

1. **Keep the decision with the authority.** Use the same native
   planner offline and on the server. An entity or data package
   supplies motion capabilities and goals. Do not let each client,
   actor type or mod start its own planning loop. Keep spacing as
   a separate deterministic operation on a stable ordered snapshot.
   No dependency on an actor mesh or animation is needed.
2. **Measure requested, completed and applied navigation work
   separately.** A completed job can affect a particular simulation
   tick only at a defined handoff. Carry owner ID, generation,
   goal and relevant world revision. Check the live route and
   readiness on application. Reject a stale result. Preserve the
   existing hold and blocked states when no valid result exists.
   Record the actual tick of application and the age of the oldest
   outstanding request. Keep input order and the rotating cursor.
3. **Test a bounded service budget shared by all groups.** Replay
   consecutive frames under normal and stressed CPU conditions.
   Keep the elapsed-time guard and count cap. Measure preparation
   and incomplete operations as well as successful work. Compare
   direct, regional, dense and split populations under moving goals,
   obstacle and water edits, unloading, save/reload and two-player
   interest. Require fair service, equivalent interactions and
   no increase in stale movement, overdue work or missed deadlines.
   An elapsed-time cutoff makes identical planning progress across
   machines unreliable. For replay, record accepted decisions and
   their ticks. For guests, replicate authoritative state through
   the [existing shared registry](RUNTIME_EXTENSION_DESIGN.md).
   A local work-count trace is a diagnostic aid and is insufficient
   as a save format or network protocol.
4. **Return to normal uninstrumented play** only after these checks.
   Retain the [full performance and fidelity gates](FRAME_HEADROOM.md#delivery-order-and-return-criteria).
   Keep the clock override out of the game. Do not raise limits or
   reduce geometry, physics, collision checks or animation quality.

## Reproduce

From `TerraForest`, read the receipts in place. The
[offline comparison](../tools/analyze_spacing.py) accepts ready or
archived logs. `live` reports differences relative to its first
argument. Check every `changes` object, including totals and all
tick streams. The two schedules intentionally disagree. The
`units` command extracts only the numeric service counts and can
also read the earlier logs before they included per-tick hashes.

```powershell
py -3 -B tools/analyze_spacing.py matrix reports/checks/20261215T135517073367Z reports/checks/20261215T135606555201Z
py -3 -B tools/analyze_spacing.py live reports/checks/20261215T140222577677Z reports/checks/20261215T140240584958Z reports/checks/20261215T140258577751Z
py -3 -B tools/analyze_spacing.py live reports/checks/20261215T140355038750Z reports/checks/20261215T140335681672Z reports/checks/20261215T140317525482Z
py -3 -B tools/analyze_spacing.py live reports/checks/20261215T140222577677Z reports/checks/20261215T140355038750Z
py -3 -B tools/analyze_spacing.py live reports/checks/20261215T140427218275Z reports/checks/20261215T140534932650Z
```

The trial remains local and uncommitted. It needs `spacing_lab.cpp`
and registration in `addons/tf_runtime/engine`, the headless debug
guard in `actor_navigator.cpp`, the pressure test switches and the
local launcher and retention rules. The two orders in the synthetic
matrix used script `fa22632a4957`. The final schedule comparisons
used script `f8e2fe400d68` and debug libraries `tf_runtime`
`167845e11d25` and `world_runtime` `c2af4ced9e6b`. Never compare
timings across different inputs. Reuse matching builds. If rebuilding,
follow the [incremental budget](RUNTIME_VIEW_BATCH.md#reproduce)
separately for each changed addon, substituting
`--addon world_runtime` for the planner. Serialize all runs.

```powershell
$check = @('zombie_pressure','--headless','--timeout','150','--require')
$flags = @('--','--lab-exclusive-runtime','--lab-runtime-watch','--crowd-steps','--spacing-lab')
py -3 -B tools/run_godot_check.py @check 'SPACING_LIVE ' @flags
py -3 -B tools/run_godot_check.py @check 'SPACING_LIVE ' @flags --spacing-reverse
py -3 -B tools/run_godot_check.py @check 'SPACING_PLAY ' @flags --spacing-live=reference
$units = py -3 -B tools/analyze_spacing.py units reports/checks/20261215T135804548606Z
if ($LASTEXITCODE -ne 0 -or $units.Length -ne 840) { exit 1 }
foreach ($mode in 'reference','direct','grid') {
    py -3 -B tools/run_godot_check.py @check 'SPACING_PLAY ' @flags "--spacing-live=$mode" --spacing-clock-replay "--spacing-units=$units"
    if ($LASTEXITCODE -ne 0) { exit 1 }
}
```

Use the B source `20261215T135822347707Z` and reverse the mode order
for the second schedule. Omit both replay flags for the ordinary
clock. Reuse each new source receipt for the opposite-mode check.
Require the private desktop, exclusive runtime, zero diagnostics
and successful exit in every receipt. The archived [script check](../reports/project_script_compilation/870df03d39d7879afa6c6c72109fc545086058d34ae0ce6970c7428b9de0d335/summary.archive.json)
compiled all 1,947 scripts on a private desktop. Follow [retention](DEVELOPMENT_RETENTION.md#spacing-and-navigation-replay-2026-12-15).

Original AI-assisted experiments and analysis from TerraForest fixtures.
No external assets, code imports or additional dependencies.
