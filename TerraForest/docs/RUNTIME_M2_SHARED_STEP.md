<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2.6 · One world step across actor types

20 December 2026 · [Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap) · [Ownership](RUNTIME_DECISIONS.md#state-and-execution)

## Scope and stopping decision before timing

Give the existing world context the lifetime of one **physics tick**.
The host enters at its normal scene position. Preserve immediate effects,
session input, the authority accumulator, player movement, item physics,
resident and population batches, vehicle demand and later scene callbacks.
Each body keeps its current integrator. A client view cannot run a second
simulation. Hosts without a player use the same boundary.

1. An epoch belongs to one active host. Open on the physics signal.
   Admit at most one host turn in that interval. Keep the 60 Hz base,
   30 Hz authority, current bounded catch-up and 120 Hz vehicle demand.
   Requests expire with their owners. No scan of the scene per actor.
2. Keep the game and server callback order. The clock owns scheduling.
   Domain stores own identity, revision and movement. Stock Godot and
   Jolt own integration and internal jobs. Publish completed work only
   at the first process signal or following physics signal. Distinguish
   skipped, canceled and completed turns. No stale work after teardown.
3. Charge the full enclosing interval. A signal is an observation of
   engine completion. It gives no individual server, worker or wait
   times. Count overlapping wall time once. Keep the retained route
   residuals intact. No new custom engine, character tuning, rendering
   change, save writes, network payloads or scored route.

## Predeclared test and stop

AC, Legion Quiet Mode, protected Steam headless checks and an in-memory
floor. No saved world or input sampling. Two unchanged controls before
implementation. Then use two controls and five alternating pairs per
comparison. Require equal completed work, exact order, matching tick
and store hashes, zero incorrect publications and no cost regression.
Choose main-thread cycles per completed update as the primary clock
measure. Stop on changed work. Keep mixed paths local and disabled.
The diagnostic cannot qualify a route or consume the final M2 attempt.

## Result

**Local implementation only.** The host admitted one turn when given
two requests in a 30 Hz tick. The original host advanced authority
twice in this injected case. This is a reproduced API hazard. It does
not show that the shipped server normally calls twice. Closing during
authority or before reading a job canceled the turn. A new host rejected
a retired owner and a stale worker result. A skipped turn published
nothing. The domain still owns and joins its own job.

The shared owner missed the cost condition. A bare host paid
for two more signal handlers. Combining these with the faster demand
table increased empty-host elapsed time in all five pairs. **Keep the
combined implementation off.** Stock Godot and Jolt still own contacts,
rotation, constraints and the solver. No gameplay, replicated fields,
asset detail, collision rules or content limits changed.

### What ran

- **Shipped API.** The [clock test](../tests/world_clock.gd) uses the
  existing world context, a vehicle's exit hook and a population lifetime.
  It checks the 120 → 90 → 60 Hz handoff, three due callbacks on nine
  physics ticks, exclusivity, all 128 slots, overflow, updates at capacity,
  expiry, shutdown and returning ownership. A host makes all requests.
- **Disabled game path.** The context binds the normal world, authority
  and dedicated host entry points. One owner opens on each physics signal.
  It permits the clock once, then the original domain update at its
  scene position. Nodes and native batches still perform their own work.
  Ordinary hosts and the manually advanced clock retain their old behavior.
  No generic per-entity scheduler was added. The optional completion
  reader was exercised with a real test job. Domain save, render and
  replication consumers have not all migrated to this boundary.
- **Measured scene.** A seeded in-memory floor calls the actual world
  update. Scripted player movement, one pursuing resident, a settlement
  actor, a package actor replaced at tick 32, a physical pickup and an
  850 kg box under the vehicle client all move. The box exercises rate and
  exit-contact handling. There is no driven car, streamed terrain, full
  dedicated session, network round trip, gameplay save write or GPU pass.
  The authority-only checks use the same context at 30 and 60 Hz.
- **Parity.** Each launch covered 96 ticks, 35 authority deliveries,
  93 population updates, 518 readiness calls and 37 resident route units.
  The 48 ticks at each selected rate span 1.191667 s of integrated delta
  during rate changes. All 25 next-physics and 71 process completions
  count. Compare ordered events, movement, retirement, edit and support
  changes on every tick and six final stores byte-for-byte via SHA-256.

### Failed controls

Keep both setup failures (early assembly and an invalid spawn) outside
timing. Natural long orders first differed at tick 36. Fixing only the
resident service quota still left the two population stores sensitive
to multi-edge planning. Short direct legs with 12 resident service
units produced two exact original controls and a matching host pilot.
The next three unchanged checks disagreed at tick 36 on the replacement
actor's position alone, then its stored state. The first pair comparison
stopped before the candidate. Keep both histories. No tolerance was added.

The one diagnostic replacement moved that spawn and target from z = −5
to −11 relative to the fixture origin, outside the four-metre avoidance
radius of the other population. The original case remains available.
A matching isolated path cannot explain the earlier difference or clear
nearby crowd movement. No live navigation settings changed.

## Measurements

Steam 4.7.2, stock Jolt, AC, Legion Quiet Mode, protected headless runs.
A is the reference. Each table excludes two noise controls from the
medians. Each signed saving is A minus B, in the order AB, BA, AB, BA,
AB. The threshold is strictly greater than the larger of the two-control
difference and one counter unit for the whole case. A pass in one row
does not qualify another row.

The numbered rows use an independent context with 0, 1, 128 and 8
changing demands over 60,000, 36,000, 1,400 and 8,192 advances per
process. The first two rows are 32 actual empty host ticks and 96
populated ones. Cycles count main-thread work. Wall time includes
the intervals from before host entry through the first completion
signal. In catch-up the closing and opening handler is charged once.
The last scene callback and deferred marker partition an observation.
Neither identifies individual server returns or scheduler waits.
The sampled worker group may overlap, so never add its CPU to elapsed
time. Reported peaks are maxima over the five paired runs.

### Combined owner and demand table

B adds the host boundary and stores the requested rate by Godot object
identity. It prunes dead identities without holding a reference to the
vehicle. An erase-safe key copy is needed only on expiry. A creates a
weak reference and a record for each positive request.

| Work per tick | Main cycles A → B | Control spread | Five paired savings in cycles | Beyond spread | Wall µs A → B |
|---|---:|---:|---|---:|---:|
| empty | 24690.1 → 28217.6 | 220.2 | -3934.1 / -4074.7 / -3246.2 / -1138.5 / -2578.1 | 0/5 | 6.034 → 7.441 |
| scene | 1307326.7 → 1158349.1 | 12247.7 | +148977.5 / +303411.6 / -13748.4 / +406788.8 / -115070.1 | 3/5 | 558.578 → 574.263 |
| 0 | 3063.6 → 2674.8 | 364.4 | +19.1 / +1262.5 / +166.8 / +1343.0 / +254.4 | 2/5 | 1.302 → 1.184 |
| 1 | 3525.7 → 2375.2 | 13.2 | +861.4 / +3213.6 / +985.0 / +1482.0 / +1043.2 | 5/5 | 1.473 → 1.022 |
| 128 | 83630.2 → 15779.7 | 1471.1 | +65861.1 / +127996.6 / +68148.6 / +65585.1 / +63188.8 | 5/5 | 37.077 → 6.342 |
| 8 changing | 14228.7 → 6593.5 | 255.3 | +7146.3 / +11341.3 / +7509.6 / +7581.5 / +7792.9 | 5/5 | 6.072 → 2.715 |

| Five runs | 96 ticks ms | Main / sampled pool M cycles | Over 3 ms / 480 | Worst ms | Engine / RSS / private peak MiB |
|---|---:|---:|---:|---:|---:|
| A | 53.6235 | 125.50 / 159.33 | 4 | 5.4761 | 694.33 / 792.70 / 778.03 |
| B | 55.1292 | 111.20 / 132.31 | 2 | 3.9656 | 694.33 / 792.02 / 776.52 |

The 96-tick run took longer at the median. Two B steps missed at ticks
46 and 20 in separate runs. Each run reached the same final state.
The extra empty-host work was about 1.4 µs per tick. The observed saving
with one active rate was about 0.45 µs per update. Neither is a route fix.

### Demand table only

B uses the same identity table, with the original host order and no
completion handlers. Manual clock cases in both series execute no
additional host work.

| Work per tick | Main cycles A → B | Control spread | Five paired savings in cycles | Beyond spread | Wall µs A → B |
|---|---:|---:|---|---:|---:|
| empty | 24769.1 → 24565.6 | 139.1 | -409.1 / +895.6 / +20497.9 / +192.1 / +419.2 | 4/5 | 6.075 → 5.978 |
| scene | 1165862.5 → 1146573.2 | 126792.3 | -99428.3 / +392628.8 / +1099568.0 / +79789.9 / -26648.0 | 2/5 | 536.225 → 582.579 |
| 0 | 3481.3 → 2975.6 | 390.0 | +30.8 / +698.4 / +4964.4 / +787.8 / +162.6 | 3/5 | 1.429 → 1.194 |
| 1 | 4430.7 → 2545.7 | 491.3 | +1742.3 / +1881.4 / +8765.4 / +1255.0 / +822.1 | 5/5 | 1.986 → 1.082 |
| 128 | 86018.5 → 16088.7 | 12273.3 | +65752.0 / +100403.3 / +166547.5 / +64709.6 / +64182.4 | 5/5 | 36.047 → 6.471 |
| 8 changing | 14243.5 → 7281.7 | 765.5 | +4410.5 / +8683.8 / +7113.4 / +6925.4 / +7470.9 | 5/5 | 6.121 → 3.029 |

| Five runs | 96 ticks ms | Main / sampled pool M cycles | Over 3 ms / 480 | Worst ms | Engine / RSS / private peak MiB |
|---|---:|---:|---:|---:|---:|
| A | 51.4776 | 111.92 / 142.45 | 24 | 40.3777 | 694.33 / 792.05 / 776.10 |
| B | 55.9276 | 110.07 / 161.73 | 3 | 6.5396 | 694.33 / 791.58 / 778.14 |

Both comparisons cleared the cycle threshold on all five pairs for one,
128 and eight changing demands. Neither cleared it for an empty table.
One reference run had 970 main thread switches in the zero-demand case
and all 24 of this series' reference scene misses. Keep it in the record.
This noise and the mixed scene results prevent a gameplay cost claim.
The table stays a separate local option.

The isolated clock observed 0, 1, 128 and 8 extra live objects in A
and none in B. Positive requests numbered 0, 1, 128 and 4,104. Eliminating
one WeakRef and one nested dictionary per positive request follows from
the representation. It is not a count of total allocator calls.
Across the scene intervals the net change was 35 objects and 261,028
or 262,180 bytes. Snapshot deltas include the probes. The raw report
also gives CPU time, cycles, switches, net counts, peak and settled memory.

## Reproduce

From the project directory, the first two commands use published code.
The next two verify the retained local records and the ten historical
schedules without launching the game.

```powershell
py -3 -B tools/run_godot_check.py world_clock --headless --require "WORLD_CLOCK passed frames=9 authority=3 capacity=128" -- --lab-exclusive-runtime --lab-runtime-watch
py -3 -B tools/test_analyze_shared_simulation.py
py -3 -B tools/analyze_shared_simulation.py 20261220T111626120332Z --check
py -3 -B tools/analyze_shared_simulation.py 20261220T112239966352Z --check
```

Use `--json` instead of `--check` for the per-process data. The local
archive `world-shared-step-20261220.archive.json` retains the tested
sources and 37 records including failures. It relies on the existing
meter, engine and native dependencies. Each last receipt identifies
its ordered predecessors. Both paired series share input digest
`12050a67e0649ba4…` and state digest `ac7a1e8e90d518b0…`.
The shipped API check used the original world context, blob
`53b108b4564c`, in protected checks `20261220T112412054631Z`
and `20261220T112431747391Z`. The latter used the final test script.

Local disabled trials only, under the same protections. Keep
`--tf-shared-step` and `--tf-clock-roster` off in ordinary play.

```powershell
py -3 -B tools/run_shared_simulation.py pairs
py -3 -B tools/run_shared_simulation.py clock-pairs
py -3 -B tools/run_shared_simulation.py neighbors
py -3 -B tools/run_shared_simulation.py natural
```

## Decision and return condition

Retain the once-per-tick and stale-result rules. The next design must
reuse the host's existing boundary or show that a real reader needs a
new callback. Require repeatable nearby replacement behavior, complete
consumer retirement and no empty or populated regression. No more clock
variants are scheduled.

The [retained routes](RUNTIME_M2_INTEGRATION.md#every-retained-schedule)
still charge 2.646 ms and 3.014 ms to the server interval including
handoff at Settlement 1990 and 2360. The scene interval at Apartments
3010 alone is 2.364 ms. Removing all actor work would still miss by
1.555, 2.397 and 0.934 ms respectively. No individual engine job or
wait was isolated here. M2.6 remains partial. Do not start the last
attempt until the complete workload, collision and safety gates pass.
