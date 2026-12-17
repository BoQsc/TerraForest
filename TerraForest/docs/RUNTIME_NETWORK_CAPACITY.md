<!-- SPDX-License-Identifier: CC0-1.0 -->
# How many updates reach the queue output?

15 December 2026 · [Extension design](RUNTIME_EXTENSION_DESIGN.md) · [Native selection](RUNTIME_NETWORK_SELECTION.md)

**Keep immediate sending.** An update can be cheap to prepare and still
be replaced before it leaves the queue. At fixed content, the number
of independently scheduled families changes the packet count. Group
compatible records within a feature. Preserve independent privacy,
authority, interest, cadence and delivery policies even if that means
more packets. This is a scheduling experiment, with no change to the
game, the transport or any limits.

## Reproduce the offered load

Use the [actual queue](../addons/tf_runtime/engine/replication.cpp)
with the two [existing session profiles](../addons/addon_game_session/session_service.gd).
The headless test injects deterministic timestamps. Four simulated
seconds contain 240 ticks and 80 complete state revisions per family.
On each revision one 56-byte typed record per changed value comes
from the actual native codec. Each peer also receives a one-byte
control message every second. All motion is replaceable by the next
complete update for the same peer and family. Never use this policy
for a reliable transaction.

| Session profile | Configured bytes/s | Peer / global burst bytes |
|---|---:|---:|
| Ordinary | 131,072 | 12,288 / 24,576 |
| Public world | 4,194,304 | 65,536 / 131,072 |

Both use the same per-peer rate setting and aggregate rate ceiling.
The [adapter](../addons/addon_network_peer/network_peer.gd) can flush
accepted motion outside polling. Model that by draining immediately
after each motion enqueue and once per simulated tick. Compare it
with just **one drain per tick**, keeping every other input fixed.
These schedules bracket two precise test cases. The engine's actual
polling frequency, real socket behavior, arrival jitter, other lanes,
receiver work and rendering are outside this model.

For these packets every frame is below 1,000 bytes. Credit per update
is the 32-byte session header plus the typed body and a 64-byte
allowance. Let P be viewers, F be families per viewer and N be values
per family. At 20 Hz the configured demand for this fixture is

```text
offered credit per second = P × (20 × F × (96 + 56 × N) + 97)
state packets per second = 20 × P × F
one drain per 60 Hz tick can release at most 60 × 32 = 1,920 packets/s
```

These are queue charges. They omit real datagram headers and retries.
A mean below either ceiling is insufficient when bursts, reservations,
other traffic, latency requirements or per-peer limits bind.

## A practical limit with the same content

The [grouping test](../reports/checks/20261215T120534097976Z/run.json)
used one sequence of **64 actual typed values**, each with its own
ID and a distinct new value on every update. One input buffer per
revision fed every case. Only the packet boundaries, profile, peer
count and drain schedule varied. Every emitted body matched the
exact original slice for its revision and family. Each logical
update covered the same 3,584 body bytes per viewer. The experiment
uses homogeneous public values to compare packet boundaries. It does
not merge live namespaces or change a negotiated codec.

At 16 viewers the public profile saw the following results. Age is
the greatest time since the revision of the latest drained state for
any viewer and family, sampled at the end of each active tick. Before
first delivery count from start. The simulation includes the time
until the next 20 Hz opportunity. A tick is 16.67 ms.

| Families × values | Credit/s | State packets offered over 4 s | Replaced, immediate / once per tick | Peak age in ticks, immediate / once per tick |
|---|---:|---:|---:|---:|
| 16 × 4 | 1,639,952 | 20,480 | 0 / 12,704 | 2 / 10 |
| 8 × 8 | 1,394,192 | 10,240 | 0 / 2,592 | 2 / 6 |
| 4 × 16 | 1,271,312 | 5,120 | 0 / 0 | 2 / 4 |

For the first row the delayed schedule cannot drain 5,120 state
packets per second. It replaced 62% of them despite ample nominal
byte credit. Four larger packets per viewer instead of 16 reduce
the offered charge by 368,640 bytes/s. At the same cadence the
delayed case still exposed data up to 66.7 ms old, compared with
33.3 ms under immediate drainage. Keep send timing separate from
the CPU cost of [selecting due families](RUNTIME_NETWORK_SELECTION.md#one-batch-per-peer).

At three viewers the ordinary profile replaced 2,101 of 3,840,
902 of 1,920 and 404 of 960 state packets with immediate draining.
Even the smallest offered charge here is 238,371 bytes/s. Changing
packet boundaries cannot make 64 updated values per viewer at 20 Hz
fit that profile. Count actual changes, reuse work and restrict
interest by authorized gameplay relevance before accepting a new
content budget. Do not silently drop events or change the profile.

## Where the queue stopped keeping up

A [36-case pressure check](../reports/checks/20261215T120404429209Z/run.json)
missed the three-second post-load drainage check in two cases.
Both had 16 viewers, 32 families and 16 values in the ordinary
profile. The [extended observation](../reports/checks/20261215T120445392698Z/run.json)
and [final rerun](../reports/checks/20261215T120617346194Z/run.json)
preserved those failures. They kept the clock running without new
traffic to see when the queue emptied. The following table uses
immediate drainage. A replacement is an older queued state superseded
by a newer one. A stale stream at stop means the final offered revision
had yet to leave that viewer and family's queue.

| Viewers × families × records | Profile | Replaced / offered | Stale streams at stop | Peak age in ticks | Extra drain ticks |
|---|---|---:|---:|---:|---:|
| 3 × 4 × 1, 2, 4 or 8 | Ordinary | 0 / 960 each | 0 | 2 | 0 |
| 3 × 4 × 16 | Ordinary | 404 / 960 | 7 | 8 | 3 |
| 16 × 4 × 4 | Ordinary | 3,381 / 5,120 | 51 | 13 | 8 |
| 16 × 16 × 4 | Ordinary | 18,549 / 20,480 | 243 | 41 | 36 |
| 16 × 32 × 4 | Public world | 2,692 / 40,960 | 448 | 7 | 14 |
| 16 × 32 × 16 | Public world | 24,841 / 40,960 | 447 | 11 | 14 |
| 16 × 32 × 16 | Ordinary | 39,908 / 40,960 | 508 | 237 | **231** |

With once-per-tick draining the last case took **230** extra ticks.
The two recoveries took about 3.85 and 3.83 seconds. Neither meets
three seconds. In the most delayed active case the maximum state age
reached 3.95 seconds. All control packets left on their offered tick.
All runs in the extended trace eventually delivered the latest state
with no rejected enqueue, repeated or backward state, missing final
revision or unexplained packet count. Queue drainage cannot prove
usable service during the load.

**Deadline check, 17 December 2026.** The [strict run](../reports/checks/20261217T175336728995Z/run.json)
again missed only those two cases. Both had drained 941 state packets
after exactly 180 extra ticks. The earlier pressure log reported 943.
A [boundary check](../reports/checks/20261217T175453009004Z/run.json)
observed 941 at 180 and 943 at 181 under both schedules. The ordinary
global burst plus credit earned through tick 419, less 64 control frames
at 97 bytes each, covers 941 full 992-byte charges. Counting the next
drain would credit service after the deadline. The [recovery rows](../reports/checks/20261217T175251437918Z/run.json)
and all [24 grouping rows](../reports/checks/20261217T175152073450Z/run.json)
matched the earlier runs exactly.

At three viewers and eight values per family the ordinary profile
had only 221 bytes/s of nominal credit left. At 16 viewers and
32 families of four, even the public profile with immediate drainage
replaced updates. Average demand was 3,278,352 bytes/s, below its
rate. A single synchronized motion wave wanted 163,840 credits
against a 131,072-byte global burst. Instrument real flushes, credit
availability, delivery gaps and coalescing before changing scheduling.
The queue limits remain unchanged.

## Reproduce

From `TerraForest`, run the [in-memory queue checks](../tests/game_session_transport.gd)
with the existing debug runtime. These use the ordinary queue and typed
codec. The first command deliberately overloads the queue. Expect exit 1
only for the two 16 × 32 × 16 cases above. The second keeps the original
three-second deadline and observes both queues emptying after 231 and 230
extra ticks respectively. The third checks all 24 packet groupings
against the same 80 input revisions.
The [headless retention rules](DEVELOPMENT_RETENTION.md#network-and-addon-checks-2026-12-15)
apply after exit, including failed cases.

```powershell
$check = @('tools/run_godot_check.py','game_session_transport','--headless','--timeout','150','--require')
py -3 -B @check 'CREDIT_PROOF cases=36 failures=0' -- --credit-lab
py -3 -B @check 'CREDIT_RECOVERY cases=36 incomplete_at_3s=2 errors=0' -- --credit-lab --credit-recovery
py -3 -B @check 'GROUP_PROOF cases=24 failures=0 data_sha256=cd3a3b5f76a6be4c2a863d846b0b83e0d7a12ab8eb33d73e7624d3e1e47a79cc' -- --credit-lab --credit-grouping
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from maintain_homestead_captures import maintain; maintain(apply=True,player_logs=True,only_family='game_session_transport')"
```

Each log row records the workload triple, public profile flag,
immediate drain flag, offered and drained state counts, replacements,
queued bytes at stop, peak queued bytes, stale stream count, peak age,
maximum service gap, extra drain ticks, control lag and final integrity
result. A negative drain count means the observation ended first.
The 80 grouped inputs hashed to
`cd3a3b5f76a6be4c2a863d846b0b83e0d7a12ab8eb33d73e7624d3e1e47a79cc`.

Original AI-assisted tests and analysis based on the project's existing
native queue and codecs. New code uses 0BSD. No external material,
dependency or change to inherited terms.
