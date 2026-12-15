<!-- SPDX-License-Identifier: CC0-1.0 -->
# Can the same network owner serve more content?

15 December 2026 · [Runtime architecture](RUNTIME_FRAME_PLAN.md#d-content-saves-and-connected-play) · [Session targets](GAME_SESSION_MILESTONE.md#proposed-limits-and-measurable-acceptance)

## Question and measurement plan

Keep the wire format, authority, visibility rules, family IDs,
activation, transmit limits, acknowledgement policy and tick rate.
Compare exact full packets from the same registered native owners on
the same input. A selection experiment can show whether to pursue
this boundary. It cannot certify multiplayer or the frame budget.

The [earlier controlled curve](../reports/game_session/s06_relevance_owned_output/20261204T152029Z/run.json)
used [2,048 typed records](../tests/game_session_scaling.gd). At three
peers the sparse round took 0.003 ms at p95 and the concentrated round
took 4.023 ms. At 16 peers those numbers were 0.019 and 19.241 ms.
The dense three-peer case inspected 675,840 candidates in 110 rounds.
These are archived measurements, retrieved through the [verified scratch manifest](../reports/game_session/s06_relevance_owned_output/20261204T152029Z/scratch.archive.link.json).
Re-establish control noise on this checkout. Do not compare timings
across builds.

### Screening protocol

Use the main checkout, matching template debug runtime, headless
Godot 4.7 and the existing [transport check](../tests/game_session_transport.gd).
Two separate registries and native owners receive identical deterministic
inputs. Prime once and discard that pair, then run eight pairs per
scenario. Cross which instance receives the trial and alternate which
goes first. First run the original on both sides. Use that result to
set the control spread **before** timing a candidate in the same binary.
No additional processes to supply simulated guests.

| Scenario | Peers | Families | Total records | Rounds per pair side |
|---|---:|---:|---:|---:|
| Sparse and concentrated | 3 | 1 | 2,048 | 110 |
| Concentrated, partitioned | 3 | 4 | 2,048 | 110 |
| Moving street 1×, 2× and 4× | 3 | 4 | 256, 512, 1,024 | 110 |
| More viewers in the street | 16 | 4 | 512 | 50 |

Time refresh, peer interest, collection, receipt production and
acknowledgement plus common test bridge costs with the microsecond
clock. Keep exact comparisons and generating changes outside this
interval. Include empty packets, first publication and missed receipts.
Distinguish packet selection from the transport, remote application,
saves, input, rendering and full-step costs still needed for acceptance.

For a **component lead**, require byte and state checks, at least
seven of eight faster window means and a median paired reduction
larger than the greatest absolute paired mean difference in the
corresponding control run, with a 1 µs floor. Report p95, p99 and
maximum separately. Apply the same rule to slowdowns. Keep noisy or
mixed outcomes open. No route improvement credited. The
[modding standard](MODDING_PERFORMANCE_STANDARD.md) and
[full game checks](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
remain separate gates.

## Why a bounded collector can preserve the stream

The [native registry](../addons/tf_runtime/engine/replication_records.cpp)
owns a spatial map and per-peer receipts. Each live key belongs to
one cell. The current collector builds an exact visibility set, copies
it, joins previous visibility, checks receipts, sorts all pending
records and then takes a single packet. Unacknowledged sends still
count as previously visible. Skipping those entries loses hide or
removal messages when interest changes.

The debug experiment gathers only the target family's nearby numeric
IDs from the same cells. Sort only if the cell sequences overlap in
key order. Walk that stream together with previous visibility for
this family, advancing both on a tie. Apply the same exact radius test,
including at the boundary. Visit an outside key only for a previous
recipient. Preserve deleted records, changed generations, receipt
creation even on overflow and the original send clock.

Only the first `floor(packet_limit / record_size)` entries in increasing
order of last send then entity ID can be emitted. Keep those entries
in a bounded heap. Each admitted entry beyond that count displaces the
current worst only if it comes earlier. Sorting the heap gives the same
prefix even when send times tie. Keep the existing private path. Nothing
is cached across calls and no entry holds a pointer across owner callbacks.

With the [current envelope](../addons/tf_runtime/api/replication_records.hpp),
the heap holds at most 36 records, 20 for the 56-byte typed value.
The temporary ID list has at most 8,192 entries, 64 KiB of element
data excluding capacity growth and allocator overhead. It is local to
one synchronous collection. There is still a full broad-phase visit and
a possible sort of those IDs. A native spatial rewrite, extra thread
or per-peer copy of the complete world is unnecessary for this test.

## What changed in the matched debug run

The [initial control](../reports/checks/20261215T113402329537Z/run.json)
used the preceding runtime `73648988b93f`. Repeat the
[control against itself](../reports/checks/20261215T113617689815Z/run.json)
and the [comparison](../reports/checks/20261215T113652732188Z/run.json)
with runtime `10b58097e931`, engine `12310c74bdda` and fixture
`092f7b0cf880`. Each run checked 82,260 per-family packet results
including empty calls and warm-up. Each side produced 33,432,840
payload bytes in total. Every packet compared equal at its call site.
Statistics and owner storage snapshots agreed after every window.
The paired process peaks were 534.12 and 535.18 MiB across the
two runs, each of which held both owners. These samples cannot
isolate the allocator cost of the new method.

Median window means in µs per round. Savings use paired differences,
so the median saving can differ from subtracting the first two columns.
Spread is the largest control/control difference in either direction.

| Scenario | Original | Trial | Median saving | Saving range | Control spread | Wins |
|---|---:|---:|---:|---:|---:|---:|
| Sparse | 13.61 | 13.33 | 0.25 | −0.30 to 17.47 | 1.26 | 5 |
| Concentrated | 2,315.95 | 221.45 | 2,097.51 | 2,029.93 to 2,182.10 | 98.21 | 8 |
| Partitioned | 2,567.65 | 239.83 | 2,312.56 | 2,265.47 to 2,689.55 | 283.89 | 8 |
| Street 1× | 243.23 | 158.88 | 83.75 | 79.46 to 89.85 | 18.99 | 8 |
| Street 2× | 460.16 | 254.88 | 204.35 | 196.63 to 209.02 | 8.12 | 8 |
| Street 4× | 907.34 | 435.13 | 475.38 | 462.60 to 486.08 | 20.02 | 8 |
| 16 viewers | 2,420.27 | 1,336.30 | 1,082.60 | 1,068.82 to 1,105.16 | 31.50 | 8 |

Within each window take nearest-rank p95 and p99. Report the medians
of those statistics across windows and the single largest observation
on each side, all in µs. At 50 rounds p99 equals that window's maximum.

| Scenario | p95 original → trial | p99 original → trial | Worst original → trial |
|---|---:|---:|---:|
| Sparse | 5 → 4 | 7 → 6.5 | 2,823 → 1,107 |
| Concentrated | 3,026 → 305.5 | 4,767.5 → 1,172 | 7,798 → 3,659 |
| Partitioned | 3,422.5 → 318.5 | 4,457.5 → 1,555 | 6,341 → 2,522 |
| Street 1× | 305 → 199.5 | 395.5 → 273.5 | 467 → 392 |
| Street 2× | 544 → 312 | 590 → 365.5 | 822 → 674 |
| Street 4× | 1,091 → 515 | 1,234.5 → 616.5 | 1,633 → 1,229 |
| 16 viewers | 2,695 → 1,535 | 2,799.5 → 1,819.5 | 2,885 → 1,857 |

**Keep the method local, callable only by the debug experiment.** Six
scenarios improved beyond the control spread. Sparse remains uncertain.
One partitioned control/control round reached 34.263 ms. The candidate
does not remove initial publication. The median first concentrated
round was still 1.840 ms, versus 0.169 ms for the mean of the last
six rounds. The 16-viewer case exceeds the proposed small-session p95
even before including transport and application. No claim about the
number of supported players follows.

For the stationary controls a peer received one record when sparse
and exactly 2,048 when concentrated. Partitioning changes the number
of packet opportunities, so it is a separate workload. Street tests
move viewers across cells, change a record per family each round,
occasionally retire it, omit and delay receipts, force some single-record
limits and remove then recreate peer 2. Across a 110-round moving
window both paths produced 278,040, 508,424 and 911,176 payload bytes
respectively. These are synthetic data volumes before real pacing.
The check compares collector output and the same aggregate counters
after each window, without comparing every internal receipt.

### Repeat after adding the batch method

The [fresh control](../reports/checks/20261215T120121587418Z/run.json)
and [trial](../reports/checks/20261215T120156225928Z/run.json) used
runtime `758e314a026e` and fixture `7c41243c97f4`. Both receipts
confirm a private desktop. This is a separate comparison within
that build. Each side again checked 82,260 results and 33,432,840
payload bytes. All six earlier leads repeated with eight wins each.
Sparse remained inconclusive. Its median p99 increased from 7 to
7.5 µs. No production change follows.

| Test | Original → trial mean µs | Paired saving / spread µs | Worst original → trial µs |
|---|---:|---:|---:|
| Sparse | 14.21 → 13.58 | 0.54 / 18.17 | 1,283 → 1,125 |
| Concentrated | 2,441.85 → 243.32 | 2,210.08 / 162.65 | 18,818 → 3,900 |
| Partitioned | 2,740.08 → 301.45 | 2,422.42 / 63.43 | 7,772 → 3,428 |
| Street 1× | 245.55 → 172.61 | 73.67 / 11.06 | 612 → 394 |
| Street 2× | 460.37 → 266.72 | 195.11 / 11.35 | 814 → 651 |
| Street 4× | 923.40 → 454.78 | 465.32 / 11.64 | 1,458 → 1,263 |
| 16 viewers | 2,496.95 → 1,426.79 | 1,063.67 / 38.30 | 5,670 → 2,744 |

## Next decision

The [addon lifecycle proof](RUNTIME_EXTENSION_DESIGN.md) and
ordinary regressions are recorded below. A [credit test](RUNTIME_NETWORK_CAPACITY.md)
shows why draining once per tick can change delivery even with
unchanged payloads. Next drive the collector
through the real publisher and receiver under packet pressure, with
mixed record sizes, delayed and duplicate acknowledgements, visibility
revocation, replacement and cancellation. Keep reliable operations,
connection epochs and world bootstrap independent. Check the original
source frequencies and sequence order, exact state, per-peer age of the
oldest pending change, queue drainage, allocations and complete physics
and draw tails. Compare solo, host and guest on the same saved route.
Only pursue a persistent interest list if traversal still dominates
after counting invalidations and memory. No caching of private results.

## One batch per peer

### Predeclared test

Keep the faster collector fixed on both sides. Isolate the
[existing due check](../addons/addon_game_session/session_service.gd)
and collection across families. Time the common creation of ordered,
nonempty family and body pairs using the script loop or one native
call per peer. Both sides use the same prepared family order, rates,
sources, positions and typed records. Hold refresh, view selection,
acknowledgements, transport and presentation outside this interval.
The existing publisher sends immediately. Materializing a list on
both sides is a controlled comparison, not a production saving.

Run 80 publication opportunities at three-tick intervals, eight
alternating pairs after a warm-up pair. Use 1, 3 and 16 viewers,
testing four families at one viewer and 4, 16 and 32 at three and
16 viewers. Separate quiet and changing cases. Vary rates and order
and cross the 32-bit tick boundary. Compare every emitted body,
ordinal and family, receipt state as observed by retries and final
counters. Reject any malformed plan before collecting. Apply the same
control-spread and seven-win rule as above. Treat a speedup with
different packet timing, order, loss recovery or application as an
integration failure.

### Observations

The [repeated script loop](../reports/checks/20261215T115305543375Z/run.json)
and [native comparison](../reports/checks/20261215T115332578451Z/run.json)
used debug runtime `758e314a026e`, test `7c41243c97f4` and engine
`12310c74bdda`. Both sides used the local `lab_collect` method.
The reference consulted the session's actual `_publication_due`
function. The trial accepted one list of family and frequency pairs
per peer. It validated the entire plan, then collected in order.
An invalid view returned no plan. An accepted but quiet one returned
an empty list. Rate policy and ordering came from the fixture, never
a guest. The experiment exercised the last ten publication slots
before wrap, the zero tick and the next 69 slots. Family enumeration
rotated by peer. One in nine receipt opportunities was skipped by a
deterministic rule. The changing case wrote approximately a fifth of
the families on each opportunity.

Across eight paired windows plus warm-up the trial matched all 83,520
peer views and 159,102 nonempty bodies. The ordinal, starting just
before wrap, and final statistics agreed. Invalid lengths, duplicate
or missing families, invalid rates, off-cadence ticks and an unknown
peer were refused. No socket or transport side effects were measured.

Values in µs for one round across the indicated viewers. The spread
is from the corresponding control. Every row won all eight window
means. A question mark marks a median paired saving within the
control spread. At 80 samples, nearest-rank p99 is the window maximum.
This table gives the worst single round across all eight windows.

| Viewers × families | Work | Mean script → native | Paired saving / spread | p95 script → native | Worst script → native |
|---|---|---:|---:|---:|---:|
| 1 × 4 | Quiet | 2.67 → 0.94 | 1.74 / 1 | 4 → 2 | 29 → 3 |
| 1 × 4 | Changing | 2.99 → 1.24 | 1.77 / 1 | 4 → 2 | 23 → 34 |
| 3 × 4 | Quiet | 7.77 → 2.57 | 5.20 / 14.65 ? | 10 → 3.5 | 55 → 13 |
| 3 × 4 | Changing | 8.72 → 3.39 | 5.30 / 19.69 ? | 12 → 5 | 44 → 54 |
| 3 × 16 | Quiet | 30.60 → 7.25 | 23.46 / 1.49 | 38 → 10.5 | 154 → 77 |
| 3 × 16 | Changing | 35.13 → 11.32 | 23.97 / 29.45 ? | 44 → 17 | 154 → 46 |
| 3 × 32 | Quiet | 61.47 → 13.97 | 47.34 / 8.60 | 78 → 21 | 204 → 151 |
| 3 × 32 | Changing | 70.23 → 21.59 | 48.02 / 49.70 ? | 92.5 → 34.5 | 203 → 85 |
| 16 × 4 | Quiet | 40.56 → 13.43 | 27.14 / 52.62 ? | 52 → 18 | 170 → 116 |
| 16 × 4 | Changing | 44.81 → 17.52 | 27.61 / 9.22 | 60.5 → 26 | 165 → 81 |
| 16 × 16 | Quiet | 157.10 → 39.15 | 117.30 / 37.58 | 202 → 57 | 524 → 918 |
| 16 × 16 | Changing | 190.16 → 62.33 | 127.83 / 30.40 | 255 → 89.5 | 929 → 263 |
| 16 × 32 | Quiet | 323.00 → 79.19 | 243.38 / 36.33 | 431 → 118.5 | 869 → 225 |
| 16 × 32 | Changing | 396.36 → 123.39 | 270.84 / 64.95 | 516 → 193 | 2,255 → 1,219 |

Nine leads, five inconclusive. The worst round increased in three
cases, notably the quiet 16-viewer, 16-family case. Keep this
separate from the collector result. At three viewers and four
changing families this particular script loop averaged less than
9 µs in the matched comparison. Reducing per-record work has the
stronger case at high density. Preserve both trials, then profile
the actual adapter before changing flush ordering or adding a
persistent scheduling service.

### Ordinary regression checks

The same debug library passed [227 transport assertions](../reports/checks/20261215T115404201467Z/run.json),
[63 package assertions](../reports/checks/20261215T115419731656Z/run.json)
and [60 co-op inventory assertions](../reports/checks/20261215T115429945102Z/run.json)
with both trials off. The [first player check](../reports/checks/20261215T115437378145Z/run.json)
failed three held-dig assertions after the test scene omitted
`equipped_tool`, read by the player driver. Giving the fixture its
terrain tool restored the [ordinary check](../reports/checks/20261215T115527737471Z/run.json)
with zero measured position and velocity error. The delayed replay
needed 14 integrations with an eight-step peak. These checks cover
the existing paths. Neither packet trial has a live network result.
The [final transport rerun](../reports/checks/20261215T120601502191Z/run.json)
passed all 227 assertions with the pressure harness present and off.
The [project script check](../reports/project_script_compilation/b004da39c8d1d6dcb98702dbb8aeddc3a1af3132b73bf4ddc1db0c184d34f23c/summary.archive.json)
compiled 1,947 scripts with unchanged inputs.

## Reproduce

From `TerraForest`, reuse the matching template debug build. The
method, harness and binary stay local. On changed native inputs only,
check that no other test or build is running. Use the existing main
checkout and the [incremental budget](DEVELOPMENT_RETENTION.md#network-and-addon-checks-2026-12-15).

```powershell
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from development_storage import admit; admit(report_bytes=512*1024,scratch_bytes=64*1024*1024,world_bytes=0)"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
py -3 -B tools/build_native.py --addon tf_runtime --target template_debug
```

Run the control before the candidate. Keep the two printed folders
as the analyzer arguments. The reader also verifies archived log hashes.

```powershell
$check = @('tools/run_godot_check.py','game_session_transport','--headless','--timeout','150','--require','INTEREST_OK failures=0','--','--interest-lab')
py -3 -B @check
py -3 -B @check --interest-trial
py -3 -B tools/analyze_replication_selection.py reports/checks/20261215T113617689815Z reports/checks/20261215T113652732188Z
$batch = @('tools/run_godot_check.py','game_session_transport','--headless','--timeout','150','--require','PUBLICATION_OK failures=0','--','--publication-lab')
py -3 -B @batch
py -3 -B @batch --publication-trial
py -3 -B tools/analyze_replication_selection.py --publication reports/checks/20261215T115305543375Z reports/checks/20261215T115332578451Z
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from maintain_homestead_captures import maintain; maintain(apply=True,player_logs=True,only_family='game_session_transport')"
```

Original AI-assisted analysis of TerraForest code, current recordings
and archived controls. New code uses 0BSD. No external implementation,
library, binary or asset was introduced.
