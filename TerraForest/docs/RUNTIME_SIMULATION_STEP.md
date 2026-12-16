<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Complete simulation step

16 December 2026 · [Milestones and stopping rules](RUNTIME_MILESTONES.md#how-a-round-ends) · [Decision](RUNTIME_DECISIONS.md#m2-first-implementation-comparison)

**Stopped in round 1 of 2.** Both diagnostics missed the 3,000 µs
deadline. The apartment run crossed the clock limit and used a different
source inventory. The comparison is inconclusive. The [measurements](#walking-controls)
show where the time went. Neither a candidate nor another round started.
[What would justify reopening](#decision-and-return-conditions).

**Later scope.** The maintainer subsequently reopened M2 for
[test stability and physics attribution](RUNTIME_SIMULATION_ATTRIBUTION.md).
The following protocol, measurements and stop apply to round one.

## Round one protocol

Freeze the ordinary live path. No change to power policy, simulation
frequency, renderer, population, contacts, world, player inputs or
presentation. The existing debug experiments stay disabled except for
the named meters and the headless service replay.

| Reference | SHA-256 prefix or setting |
|---|---|
| Checkout and engine | `6f440c73` plus local sources. Steam 4.7.2 `12310c74bdda` |
| Wild Forest | Read-only `7ea99014b9fe`. Saved pose and apartment front. No derived world cache. |
| Host and controller | `47deb7689a88` and `ac6cd8ff5fbf` |
| Walking source inventory and test | `0d204e3893a6` and `de1dcce8c123` |
| Crowd test and recorded service | `ff75a85018d9` and `97fc57b93c6b` from [schedule A](../reports/checks/20261215T135804548606Z/run.json) |
| Native inventory and authored inputs | `1476294bf8a6` and `09c6dfa42e69` (2658 inputs). Recheck before comparing. |
| Hardware | i5-12450H, 16 GiB, RTX 4050 Laptop, 617.42, AC, Legion Quiet Mode, OEM thermal setting otherwise unknown |

1. **Fixed work.** Two reference runs of the seeded 16-resident pursuit
   (1703, 420 consecutive physics ticks, 6,720 body callbacks). The host
   uses the recorded per-tick route units, real navigation and contacts.
   Pursuit is forced in this fixture and readiness is constant. Normal
   awareness, residency and publication belong to the walks. Require
   identical per-tick motion, contacts, animation, state, damage, service
   and steering. Count one physical integration per resident per tick.
2. **Remaining work.** Two unchanged controls per route, saved and
   apartments, in that order then reversed. Each is a 30-second uncapped
   six-leg sprint at 1920 × 1080, Forward+, 1×. Use `--tick-detail owners`.
   Measure the whole step including probes, other callbacks and the gap
   until the next signal. Attribute world, doors and player interaction
   separately. Report wall time, thread cycles and aggregate coarse CPU
   time. Do not convert cycles to elapsed time. Keep waits unassigned
   when a boundary alone cannot distinguish them. Keep every interval.
3. **Decision before changing simulation.** Stop on broken invariants.
   Compare the unchanged controls before any candidate. Require complete
   valid coverage and stable conditions. The [clock test](../tools/performance_lab.py)
   requires max/min ≤1.10 within a rendered run and a ratio ≤1.10
   between paired medians. A variable clock makes a comparison
   inconclusive. Require identical fixed inputs and outcomes. Compare
   natural runs by location, occupancy, service and actions, never as
   identical tick schedules. A recurring remainder above 3 ms after
   removing host, bodies and boundary probes needs an identified remedy
   in this round. Otherwise stop. Keep the 3 ms test on actual steps.
4. **Only if controls hold.** Test one ordered native actor update in
   observation first. Preserve existing movement, animation, live
   reads, wake, event order and single application. Primary fixed-work
   metric is total main-thread cycles for host plus body dispatch per
   completed tick, including the bridge, minus no observer estimate.
   Report host, body and joint wall time, operation counts, coarse CPU,
   memory, allocations where available and downstream work. Five
   alternating fixed pairs must each beat the larger of one cycle and
   the absolute difference in control totals. Require no regression.
   Verify the same encounter under natural service, plus authority,
   suspension, removal, wake, save/reload and 120 Hz vehicle checks.
5. **Only after parity.** Two controls then five alternating pairs on
   each short parity fixture, three alternating pairs per route for
   diagnostic steps and, separately, two controls then three pairs
   per route for ordinary unprofiled gameplay. A/B, B/A, A/B order
   on both routes. Zero complete 60 Hz steps above 3,000 µs, no
   dropped time, changed outcomes, shifted cost or visual regression.
   Include memory, matched images and downstream frame checks before
   promotion. One replacement at most for an invalid capture in this
   round. No retry for a valid miss. No automatic extension.

## Measurement history

The [initial preflight](../reports/project_script_compilation/bf453c0bc5faeabfbb77c14abd5c55d17c3d6e8f0962ee1e36b863e9a638dad3/run.json)
compiled all 1,953 scripts without diagnostics. A separate terrain test
changed during the check. The [repeat](../reports/project_script_compilation/79d9fbd206d2b1e51dbd19e812d014e27970038b9f209d1271ce5a0759ca55b6/summary.archive.json)
completed with stable inputs on a private desktop.

The [first headless attempt](../reports/checks/20261215T222533285319Z/run.json)
rejected callback or CPU accounting at sample zero. No usable measurements.
The original meter assumed a zero callback count at the start of the
encounter. A spawn tick can share the same process frame. Use a per-body
snapshot before each callback interval and check a delta of exactly one.
The failure message did not isolate the counter. Record the test-only
change from `ff75a85018d9` to `b74a97df4d75` and keep the same input,
clock schedule, runtime and budgets. This uses the one invalid-capture
replacement for round one.

Two unrelated terrain scripts changed after preflight but before the
first measured process started. The last write was 22:30:36 UTC.
The first valid headless process began at 22:31:06 UTC, after 122 s
waiting for the shared runtime slot. The pre-launch check blocked the
next launch until the difference was identified. Only
`generate_world_task.gd` and `terrain_backend.gd` differed from the
compiled inventory. Restoring those two hashes in the calculation
recovers `0d204e3893a6`. The headless arena loads neither. Both controls
used the same engine, native libraries and pressure test.
The first walking control used `ee0e3cd05520`.
No worktree, runtime, power setting or save was replaced.

## Fixed encounter

Both [control A1](../reports/checks/20261215T222859435144Z/run.json)
and [control A2](../reports/checks/20261215T223228192729Z/run.json) completed
420 consecutive ticks, 401 route units and 6,720 resident body callbacks.
All per-tick hashes of motion, ordered contacts, state, animation and
damage matched. Steering, route work and trajectory hashes matched too.
Both recorded 1,406 peer contacts and 88.8 damage.

| Measure | A1 | A2 |
|---|---:|---:|
| Mean host / dispatch µs | 553.41 / 2,335.96 | 514.25 / 2,162.12 |
| Joint mean µs | 2,889.37 | 2,676.36 |
| Joint median / p95 / p99 / max µs | 2,562 / 4,589 / 6,107 / 8,266 | 2,479 / 3,656 / 7,118 / 8,931 |
| Joint over 3,000 µs | 113 | 70 |
| Host thread cycles | 568,309,221 | 528,645,823 |
| Dispatch thread cycles | 2,310,053,696 | 2,133,859,695 |
| Total thread cycles | 2,878,362,917 | 2,662,505,518 |
| Aggregate coarse thread CPU ms | 1,218.750 | 1,109.375 |
| Peak process private bytes | 195,964,928 | 195,956,736 |

The absolute control gap is **215,857,399 cycles** or 8.11% of A2.
That was the minimum difference to beat in each candidate pair.
Dispatch accounted for about 80% of these cycles in each run. The host
and dispatch alone exceeded the entire 3 ms allowance on both runs.
These counts exclude the rest of the world and the engine tail. They
cannot qualify an entire physics step or describe the cost of normal
awareness in a populated world.

## Walking controls

Read the [settlement walk](../reports/checks/20261215T223319534311Z/run.json)
and [apartment walk](../reports/checks/20261215T223743277006Z/run.json)
as individual diagnostics. Each includes all six legs, catch-up ticks
and observer time. Each process used the private desktop and kept its
own inputs unchanged during execution. Neither can qualify game FPS.

| Measure | Settlement | Apartments |
|---|---:|---:|
| Source inventory | `ee0e3cd05520` | `47cb0fb73a31` |
| GPU MHz min / median / max | 2310 / 2520 / 2520 | 2070 / 2385 / 2520 |
| Steps / authority updates | 1,803 / 902 | 1,805 / 903 |
| Step mean µs | 5,483.97 | 4,590.99 |
| Step median / p95 / p99 / max µs | 5,250 / 7,346 / 8,839 / 15,272 | 4,310 / 6,852 / 8,676 / 13,678 |
| Host + bodies median / p95 / p99 / max µs | 3,891 / 5,475 / 6,662 / 10,268 | 3,019 / 4,994 / 6,350 / 9,712 |
| Remainder median / p95 / p99 / max µs | 1,181 / 1,784 / 2,389 / 5,281 | 1,115 / 1,833 / 2,275 / 3,666 |
| Steps over 3 ms | 1,786 | 1,776 |
| Host + bodies over 3 ms | 1,737 | 918 |
| Remainders over 3 ms | 7 | 5 |
| Worst step margin µs | -12,272 | -10,678 |
| Worst remaining host + bodies allowance µs | -2,281 | -666 |
| Measured callbacks / closing roster sum | 22,746 / 22,759 | 21,758 / 21,799 |
| Steps with different counts | 13 | 19 |
| Of these, remainders over 3 ms | 0 | 0 |
| Route units / probes | 15,444 / 3,242 | 4,682 / 3,103 |
| Rays / shapes / sweeps | 24,814 / 12,470 / 12,400 | 25,662 / 12,831 / 12,831 |
| Slide collision count sum | 34,565 | 33,386 |
| Callback / tail thread cycles | 20,439,270,276 / 2,835,133,345 | 16,822,329,177 / 2,661,477,689 |
| Coarse thread CPU ms for callbacks / tail | 8,468.750 / 1,265.625 | 6,546.875 / 1,281.250 |
| Private / dedicated GPU peak GiB | 4.286 / 1.668 | 4.304 / 1.664 |
| Diagnostic frames / late at 61 | 1,533 / 1,172 | 2,704 / 206 |

| Mean wall time per step µs | Settlement | Apartments |
|---|---:|---:|
| Host | 1,799.32 | 1,115.06 |
| Resident callbacks | 2,245.87 | 2,098.28 |
| Other actors | 46.67 | 43.65 |
| Player | 223.46 | 231.97 |
| Other world code | 90.89 | 89.84 |
| Doors | 26.41 | 26.88 |
| Combat | 50.57 | 51.10 |
| Unassigned callbacks | 126.28 | 134.04 |
| Opening and closing probes | 170.66 | 167.09 |
| After callbacks | 703.85 | 633.08 |

The host plus measured resident callbacks averaged **4,045.19 µs** in
the settlement and **3,213.34 µs** at the apartments. Even with the
two probes removed, holding all other costs fixed leaves only 1,731.88
and 1,789.44 µs on average. Matching those means would require cuts of
57.19% and 44.31% respectively. Meeting **every** deadline is stricter.
The first full-step misses were tick 2718 at 3,690 µs and tick 1774 at
3,433 µs. The first negative actor allowances were ticks 2840 and 2372.

The host alone exceeded 3 ms on 32 and 3 steps. Resident callbacks
alone exceeded it on 146 and 145. In the host the mean planning times
were 804.26 and 269.95 µs. Mean body intent took 706.83 and 765.14 µs,
including 398.16 and 442.47 µs of checks. Mean animation took 514.84
and 497.96 µs. These are nested timings. Never add them to the totals
above. The work counters describe the actual route, including different
amounts of navigation. The slide count samples the last reported
collisions of processing residents and cannot establish contact parity.

Both traces had alternating 30 Hz authority updates, zero recorded
authority drops and continuous physics tick numbers. The roster held
11–13 residents. In the settlement, each of 13 ticks with different
counts had one fewer body timer than closing residents. At the apartments
the first 12 ticks had smaller counts and seven later ticks were each
short by one. Admission or suspension can change eligibility within a
tick. These counts alone cannot distinguish that from missing coverage.
Keep any such time in the unassigned interval. All twelve negative
allowances occurred with matching counts. Matching counts alone cannot
prove individual body identity or event order.

## Remaining physics costs

Each row sums the remaining wall time on **one** step. Subtract the
measured host, bodies and boundary probes once. The result holds the
rest of that step fixed. It is a test of the scope of the proposed
change. The remainder can itself change under a different simulation.

| Route and tick | Other world µs | Doors | Combat | Other actors | Player | Unassigned | After callbacks | Total µs |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Settlement 2840 | 79 | 25 | 45 | 37 | 221 | 91 | 2629 | 3127 |
| Settlement 2916 | 70 | 23 | 42 | 33 | 225 | 188 | 2469 | 3050 |
| Settlement 3734 | 90 | 25 | 47 | 45 | 287 | 216 | 2429 | 3139 |
| Settlement 4124 | 81 | 22 | 41 | 50 | 209 | 210 | 2635 | 3248 |
| Settlement 4215 | 286 | 55 | 179 | 292 | 740 | 320 | 1492 | 3364 |
| Settlement 4334 | 213 | 63 | 110 | 120 | 548 | 510 | 3717 | 5281 |
| Settlement 4421 | 126 | 35 | 70 | 64 | 396 | 355 | 2481 | 3527 |
| Apartments 2372 | 106 | 41 | 73 | 80 | 212 | 1689 | 867 | 3068 |
| Apartments 2869 | 153 | 61 | 99 | 108 | 375 | 1781 | 772 | 3349 |
| Apartments 2907 | 104 | 33 | 64 | 48 | 293 | 380 | 2230 | 3152 |
| Apartments 3136 | 138 | 55 | 84 | 60 | 285 | 849 | 1531 | 3002 |
| Apartments 3342 | 203 | 41 | 718 | 90 | 651 | 594 | 1369 | 3666 |

**Settlement.** The third retreat at tick 4124 passed within 0.17 m
of [the earlier tick 3151](RUNTIME_DECISIONS.md#m2-first-implementation-comparison)
using the recorded frame positions. Both had 12 body samples, 12 rays
and six sweeps. The new frame contained two steps and the old one had
one. The after-callback interval rose above 2.4 ms on two separate
approaches near (1154.74, 1149.20) in XZ, ticks 3734 and 4334.
Both had 12 body samples and 19 slide collisions. The worst step,
frame 5317, spent 3,717 µs after callbacks alone, with 9,214,694 main
thread cycles in that interval. Thread work is substantial there.
Tick 2840 spent 2,629 µs with only 2,077,305 cycles. These observations
cannot separate blocking, processor speed changes and execution.
Five of the seven negative allowances were on frames with multiple
steps. Two were on single-step frames.

**Apartments.** The second retreat at tick 2428 passed within 0.01 m
of the earlier tick 3126 with 12 bodies and one step. The sweep counts
were nine and eight. The new remainder was 1,536 µs, with 105 µs
unassigned. No step within 0.5 m of the old location exceeded 3 ms
outside the actor update on any leg. Elsewhere two unassigned
intervals reached 1,689 and 1,781 µs. In the worst remainder, frame
4566, combat and player callbacks together cost 1,369 µs. The interval
after callbacks also cost 1,369 µs. Four of the five negative allowances
were on single-step frames. The original unexplained spike cannot be
assigned to one callback from this trace.

## Decision and return conditions

**Stop at the controls.** The clock range divided by its minimum was
9.09% on the settlement run and 21.74% on the apartment run. The latter
exceeds the 10% limit. Three scripts also changed between the two
walking inventories. The second launch took its inventory after slot
acquisition and before the game process started at 22:37:54 UTC.
The files had changed at 22:37:08 UTC, after the outer preflight.

| File | Settlement SHA-256 prefix | Apartments SHA-256 prefix |
|---|---|---|
| `addons/structures/bridge_catalog.gd` | `3aa9b12d6266` | `3083793fd4e6` |
| `addons/structures/terrain_contact.gd` | `947ae26abd9c` | `8a1cdcc83337` |
| `addons/world_runtime/world_generation_plan.gd` | `8319eacfa410` | `7302ea1accc4` |

Save, engine, native libraries, walking test and the authored input
inventory still matched on recheck. The clock readings do not establish
a cause for any individual slow step. The source change alone also
breaks the comparison. Two of four walking controls completed. No
reverse pass, clock retry, shadow update, candidate, promotion or
second attempt. The one replacement was already used. There is no
paired estimate of an improvement or independent repeatability.

**Architecture consequence.** Keep one ordered host and resident
update as the unit of work. Moving only planning or spacing leaves
body callbacks that can already miss the deadline by themselves.
Keep contacts, wake, intent, movement and animation on their due ticks.
Preserve the [ordered fallback and application rules](RUNTIME_DECISIONS.md#m2-first-implementation-comparison).
Any future design must also address the wall time outside those owners.
The simulation owner remains responsible through the next signal,
including a deficit of 2,281 µs in the settlement and 666 µs at the
apartments **before** allowing any actor time. The engine boundary
and unassigned callbacks remain unresolved. No evidence singles out
Jolt, proves a full wait breakdown or identifies a safe reduction.

**Reopen only with changed evidence or conditions and explicit scope.**
The launch and source checks would have to share the runtime slot,
with concurrent edits to profiled sources paused and comparable clocks
under a recorded power policy. One evidence-backed correction would
need to identify and reduce the remaining cost as part of the complete
step. Reconcile main-thread running and waiting intervals with the
physics boundary and locate the unassigned callbacks before attributing
them. No qualifying correction was established here. The unused attempt
does not roll forward. M3–M5 stay blocked.

Still untested are ordered native parity, natural service equivalence,
individual wake and removal behavior, save/reload, 120 Hz vehicles,
worker costs, allocations, queue age and drain, downstream frame and
memory comparisons, matched images and unprofiled gameplay. The
ordinary game, its defaults and its binaries are unchanged by M2.

## Verification

A [compile-only check](../reports/project_script_compilation/0eebc804cfbe7b1e5639662ee4b67d3eb52d400a3f8f0b5d478333efbd92810e/run.json)
compiled 1,953 scripts without diagnostics but reported changed inputs.
The two changed files were `tests/terrain_contact_cost.gd` and
`tests/generation_earthworks_startup.gd`. The [repeat](../reports/project_script_compilation/3cd9134383074558812c4b400d5fbd62e989b717bb96cd8f8365d3178fb1c7ea/details.archive.json)
compiled all 1,953 with stable inputs on the private desktop. These
checks do not run the test bodies or add physics samples.

Rebuild all four measurement tables offline with the following
commands. The reader also checks the fixed workload, retained receipt
IDs, walking inventories, counts and clock decision. A passing check
verifies the record of a stopped comparison.

```powershell
py -3 -B tools/analyze_simulation_step.py report
py -3 -B tools/analyze_simulation_step.py check
py -3 -B tools/analyze_simulation_step.py fixed reports/checks/20261215T222859435144Z reports/checks/20261215T223228192729Z
py -3 -B tools/analyze_simulation_step.py walk reports/checks/20261215T223319534311Z reports/checks/20261215T223743277006Z
```

The two-walk command returns 2 because the apartment clock limit failed.
The larger gameplay comparison is closed. No more timed runs are
needed to check the tables.

## Control commands

Historical commands from `TerraForest` for the [bounded comparison](RUNTIME_MILESTONES.md#how-a-round-ends).
The switches depend on the local, uncommitted instrumentation in
`tests/zombie_pressure.gd`, `tests/walking_performance.gd` and
`tools/run_walking_lab.py` (launcher prefix `c37e8bdac26a`). They are
off by default. Keep the matching harness and debug libraries for
reproduction. The report and check commands need only the retained data.
The existing launchers enforce private desktop operation, runtime
exclusion, [storage admission and retention](DEVELOPMENT_RETENTION.md#simulation-step-controls-2026-12-16).
No export, duplicated project or new save is required.

```powershell
$units = py -3 -B tools/analyze_spacing.py units reports/checks/20261215T135804548606Z
if ($LASTEXITCODE -ne 0 -or $units.Length -ne 840){throw "Missing fixed schedule"}
py -3 -B tools/run_godot_check.py zombie_pressure --headless --timeout 150 --require 'CROWD_STEPS checks=1 failures=0' -- --lab-exclusive-runtime --lab-runtime-watch --crowd-steps --spacing-lab --spacing-live=reference --whole-step --spacing-clock-replay "--spacing-units=$units"
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --sample-clocks --wait-idle --tick-detail owners
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --seconds 30 --pacing uncapped --sprint-jump --sample-clocks --wait-idle --tick-detail owners
```

The [reader](../tools/analyze_simulation_step.py) operates on receipt
directories. Use `fixed` for the encounter, `walk` for individual
walks and `controls` for four walks in the registered order. Exit 1 denotes invalid
evidence. Exit 2 flags divergent fixed work or incomparable clocks.
The walk mode describes each run independently. The controls mode
requires one matching build and save across all four receipts.
Exit 0 only describes the checks performed by that mode. Performance
acceptance still requires all of M2.

Each headless row records the physics tick, the target and host update,
and the body dispatch bracket. Both intervals have wall time in µs,
thread cycles and coarse thread CPU time. The separate steering oracle
and hash construction are outside the measured intervals. Hash each
tick **after** the body callbacks, including the final tick. This
differs from the earlier spacing replay. Compare only like captures.

In a walk the host, settlement actors and player are nested inside the
world callback. The resident body timers run separately. Treat doors,
combat, the world remainder, other unassigned callbacks and the engine
tail as distinct from the host and bodies. Charge opening and closing
probes in full step time. Remove them only to calculate the
optimistic allowance for actor work. The tail spans the end of observation until
the next physics or process signal. The thread counters describe work
on the calling thread only. They cannot isolate the physics server,
worker execution or exact time waiting.


Original CC0-1.0 analysis and 0BSD measurement code, AI-assisted from
the TerraForest source and retained local receipts. No new dependencies,
external assets, native libraries or license exceptions.
